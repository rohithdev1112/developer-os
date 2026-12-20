<#
.SYNOPSIS
    Prepares and tags a Semantic Versioning release for Developer OS.
.DESCRIPTION
    Validates repository integrity, updates package.json (if present) and promotes
    the [Unreleased] section in CHANGELOG.md, commits the release bump, and creates
    an annotated Git tag (vX.Y.Z). Never pushes unless -Push is explicitly supplied.
    Supports -WhatIf and is compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/cut-release.ps1 -Version 1.1.0 -WhatIf
    ./scripts/cut-release.ps1 -Version 1.1.0
    ./scripts/cut-release.ps1 -Version 1.1.0 -Push
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$')]
    [string]$Version,

    [Parameter()]
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),

    [Parameter()]
    [switch]$SkipValidation,

    [Parameter()]
    [switch]$AllowDirty,

    [Parameter()]
    [switch]$Push
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$resolvedRoot = (Resolve-Path -LiteralPath $RepoRoot).Path
$tagName = "v$Version"
$today = (Get-Date).ToString('yyyy-MM-dd')

$gitCmd = Get-Command -Name 'git' -ErrorAction SilentlyContinue
if ($null -eq $gitCmd) {
    throw 'git is required on PATH to cut a release.'
}

# Verify clean working tree unless overridden
$statusLines = & $gitCmd.Source -C $resolvedRoot status --porcelain
if ($LASTEXITCODE -ne 0) {
    throw "Failed to inspect git status in $resolvedRoot"
}
if (-not $AllowDirty -and $statusLines) {
    throw 'Working tree has uncommitted changes. Commit or stash changes first, or pass -AllowDirty.'
}

# Prevent duplicate tags
$existingTag = & $gitCmd.Source -C $resolvedRoot tag -l $tagName
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to list git tags.'
}
if ($existingTag) {
    throw "Tag '$tagName' already exists. Choose a new Semantic Version."
}

# Run repository validation unless skipped
if (-not $SkipValidation) {
    $validateScript = Join-Path -Path $PSScriptRoot -ChildPath 'validate-repo.ps1'
    if (Test-Path -LiteralPath $validateScript -PathType Leaf) {
        Write-Host 'Running repository validation before release...'
        & $validateScript -Root $resolvedRoot
        if ($LASTEXITCODE -ne 0) {
            throw 'Repository validation failed. Aborting release.'
        }
    }
}

$filesToStage = New-Object System.Collections.Generic.List[string]
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# 1. Update package.json version if present
$pkgPath = Join-Path -Path $resolvedRoot -ChildPath 'package.json'
if (Test-Path -LiteralPath $pkgPath -PathType Leaf) {
    if ($PSCmdlet.ShouldProcess($pkgPath, "Update version to $Version")) {
        $pkgRaw = [System.IO.File]::ReadAllText($pkgPath, [System.Text.Encoding]::UTF8)
        $updatedPkg = [regex]::Replace(
            $pkgRaw,
            '("version"\s*:\s*")[^"]+(")',
            ('${1}' + $Version + '${2}'),
            1
        )
        if ($updatedPkg -eq $pkgRaw) {
            Write-Warning 'Could not locate "version" field in package.json; skipping update.'
        } else {
            [System.IO.File]::WriteAllText($pkgPath, ($updatedPkg -replace "`r`n", "`n"), $utf8NoBom)
            $filesToStage.Add('package.json')
            Write-Host "Updated package.json version -> $Version" -ForegroundColor Green
        }
    }
}

# 2. Promote [Unreleased] in CHANGELOG.md if present
$changelogPath = Join-Path -Path $resolvedRoot -ChildPath 'CHANGELOG.md'
if (Test-Path -LiteralPath $changelogPath -PathType Leaf) {
    $changelogRaw = [System.IO.File]::ReadAllText($changelogPath, [System.Text.Encoding]::UTF8)
    $releaseHeader = "## [$Version] - $today"
    if ($changelogRaw -match [regex]::Escape("## [$Version]")) {
        Write-Warning "CHANGELOG.md already contains a section for [$Version]; leaving unchanged."
    } elseif ($changelogRaw -match '## \[Unreleased\]') {
        if ($PSCmdlet.ShouldProcess($changelogPath, "Promote [Unreleased] to [$Version] - $today")) {
            $updatedChangelog = [regex]::Replace(
                $changelogRaw,
                '## \[Unreleased\]',
                "## [Unreleased]`n`n$releaseHeader",
                1
            )
            [System.IO.File]::WriteAllText($changelogPath, ($updatedChangelog -replace "`r`n", "`n"), $utf8NoBom)
            $filesToStage.Add('CHANGELOG.md')
            Write-Host "Updated CHANGELOG.md with section $releaseHeader" -ForegroundColor Green
        }
    } else {
        Write-Warning 'No ## [Unreleased] heading found in CHANGELOG.md; skipping update.'
    }
}

# 3. Commit release bump if any file changed
if ($filesToStage.Count -gt 0) {
    if ($PSCmdlet.ShouldProcess($resolvedRoot, "Stage and commit release bump for $tagName")) {
        & $gitCmd.Source -C $resolvedRoot add -- @filesToStage
        if ($LASTEXITCODE -ne 0) { throw 'git add failed.' }
        & $gitCmd.Source -C $resolvedRoot commit -m "chore(release): $tagName"
        if ($LASTEXITCODE -ne 0) { throw 'git commit failed.' }
    }
}

# 4. Create annotated tag
if ($PSCmdlet.ShouldProcess($resolvedRoot, "Create annotated git tag $tagName")) {
    & $gitCmd.Source -C $resolvedRoot tag -a $tagName -m "Release $tagName ($today)"
    if ($LASTEXITCODE -ne 0) { throw "git tag failed for $tagName." }
    Write-Host "Created annotated tag: $tagName" -ForegroundColor Green
}

# 5. Push only when explicitly requested
if ($Push) {
    if ($PSCmdlet.ShouldProcess('origin', "Push current branch and tag $tagName")) {
        & $gitCmd.Source -C $resolvedRoot push --follow-tags
        if ($LASTEXITCODE -ne 0) { throw 'git push --follow-tags failed.' }
        Write-Host "Pushed commit and tag $tagName to origin." -ForegroundColor Green
    }
} else {
    Write-Host ''
    Write-Host "Release prepared locally. Review and push when ready:" -ForegroundColor Cyan
    Write-Host "  git show $tagName"
    Write-Host '  git push --follow-tags'
}

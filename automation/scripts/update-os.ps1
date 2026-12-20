<#
.SYNOPSIS
    Safely checks, optionally fast-forward pulls, and validates the Developer OS repository.
.DESCRIPTION
    Checks for a clean git working tree, fetches upstream metadata, displays branch status,
    optionally runs git pull --ff-only, and invokes scripts/validate-repo.mjs.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/update-os.ps1
    ./automation/scripts/update-os.ps1 -Pull -WhatIf
    ./automation/scripts/update-os.ps1 -Pull
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [string]$RepoPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    [Parameter()]
    [string]$Remote = 'origin',

    [Parameter()]
    [string]$Branch = '',

    [Parameter()]
    [switch]$Pull,

    [Parameter()]
    [switch]$SkipValidate,

    [Parameter()]
    [switch]$AllowDirty
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$gitCmd = Get-Command -Name 'git' -ErrorAction SilentlyContinue
if ($null -eq $gitCmd) {
    Write-Error 'git is required but was not found on PATH.'
    exit 1
}

if ([string]::IsNullOrWhiteSpace($RepoPath) -or -not (Test-Path -LiteralPath $RepoPath -PathType Container)) {
    Write-Error "Repository path does not exist: $RepoPath"
    exit 1
}

$resolvedRepo = (Resolve-Path -LiteralPath $RepoPath).Path

$insideWorkTree = & $gitCmd.Source -C $resolvedRepo rev-parse --is-inside-work-tree 2>$null
if ($LASTEXITCODE -ne 0 -or $insideWorkTree -ne 'true') {
    Write-Error "Not a git repository: $resolvedRepo"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($Branch)) {
    $currentBranch = (& $gitCmd.Source -C $resolvedRepo rev-parse --abbrev-ref HEAD).Trim()
    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Failed to determine current git branch.'
        exit 1
    }
    $Branch = $currentBranch
}

Write-Host "Repository: $resolvedRepo"
Write-Host "Branch:     $Branch (remote: $Remote)"

$dirtyStatus = & $gitCmd.Source -C $resolvedRepo status --porcelain
if ($LASTEXITCODE -ne 0) {
    Write-Error 'Failed to inspect git working tree status.'
    exit 1
}

if ($dirtyStatus) {
    if ($AllowDirty) {
        Write-Warning 'Working tree has uncommitted changes (continuing because -AllowDirty was specified).'
    } else {
        Write-Error 'Working tree is not clean. Commit or stash changes, or pass -AllowDirty.'
        exit 1
    }
} else {
    Write-Host 'Working tree is clean.' -ForegroundColor Green
}

if ($PSCmdlet.ShouldProcess("$Remote/$Branch", 'git fetch')) {
    & $gitCmd.Source -C $resolvedRepo fetch --prune $Remote
    if ($LASTEXITCODE -ne 0) {
        Write-Error "git fetch failed for remote '$Remote'."
        exit 1
    }
}

Write-Host '--- Git Status ---'
& $gitCmd.Source -C $resolvedRepo status --short --branch
if ($LASTEXITCODE -ne 0) {
    Write-Error 'Failed to display git status.'
    exit 1
}

$upstreamRef = "$Remote/$Branch"
$remoteExists = $true
& $gitCmd.Source -C $resolvedRepo rev-parse --verify --quiet $upstreamRef *> $null
if ($LASTEXITCODE -ne 0) {
    $remoteExists = $false
    Write-Warning "Remote ref '$upstreamRef' not found; skipping behind/ahead comparison."
} else {
    $counts = (& $gitCmd.Source -C $resolvedRepo rev-list --left-right --count "HEAD...$upstreamRef").Trim()
    if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($counts)) {
        Write-Host "Ahead/Behind (HEAD vs $upstreamRef): $counts"
    }
}

if ($Pull) {
    if (-not $remoteExists) {
        Write-Error "Cannot pull: remote ref '$upstreamRef' does not exist."
        exit 1
    }
    if ($Branch -eq 'HEAD') {
        Write-Error 'Cannot pull in detached HEAD state.'
        exit 1
    }
    if ($PSCmdlet.ShouldProcess("$resolvedRepo ($upstreamRef)", 'git pull --ff-only')) {
        & $gitCmd.Source -C $resolvedRepo pull --ff-only $Remote $Branch
        if ($LASTEXITCODE -ne 0) {
            Write-Error 'Fast-forward pull failed. Resolve diverged history manually.'
            exit 1
        }
        Write-Host 'Fast-forward pull completed.' -ForegroundColor Green
    }
}

if (-not $SkipValidate) {
    $validatorPath = Join-Path -Path (Join-Path -Path $resolvedRepo -ChildPath 'scripts') -ChildPath 'validate-repo.mjs'
    if (Test-Path -LiteralPath $validatorPath -PathType Leaf) {
        $nodeCmd = Get-Command -Name 'node' -ErrorAction SilentlyContinue
        if ($null -eq $nodeCmd) {
            Write-Warning 'node not found on PATH; skipping scripts/validate-repo.mjs.'
        } else {
            if ($PSCmdlet.ShouldProcess($validatorPath, 'Run repository validator')) {
                Write-Host 'Running scripts/validate-repo.mjs...'
                & $nodeCmd.Source $validatorPath
                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Repository validation failed (exit code $LASTEXITCODE)."
                    exit $LASTEXITCODE
                }
            }
        }
    } else {
        Write-Warning "Validator not found at $validatorPath; skipping validation."
    }
}

Write-Host 'update-os completed.' -ForegroundColor Green
exit 0

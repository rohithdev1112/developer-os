<#
.SYNOPSIS
    Configures VS Code extensions and snippets for Enterprise Developer OS.
.DESCRIPTION
    Reads recommended extensions from .vscode/extensions.json and installs them via
    the VS Code CLI (`code`). Optionally installs workspace snippets into the user's
    VS Code snippets directory. Safe by default with -WhatIf support.
    Compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/setup-vscode.ps1
    ./scripts/setup-vscode.ps1 -InstallSnippets
    ./scripts/setup-vscode.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),

    [Parameter()]
    [switch]$SkipExtensions,

    [Parameter()]
    [switch]$InstallSnippets,

    [Parameter()]
    [switch]$ListOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$resolvedRoot = (Resolve-Path -LiteralPath $RepoRoot).Path
$vscodeDir = Join-Path -Path $resolvedRoot -ChildPath '.vscode'
$extensionsPath = Join-Path -Path $vscodeDir -ChildPath 'extensions.json'
$snippetsPath = Join-Path -Path $vscodeDir -ChildPath 'snippets.code-snippets'

if (-not (Test-Path -LiteralPath $extensionsPath -PathType Leaf)) {
    throw "Missing extensions manifest: $extensionsPath"
}

$manifestRaw = [System.IO.File]::ReadAllText($extensionsPath, [System.Text.Encoding]::UTF8)
$manifest = $manifestRaw | ConvertFrom-Json
$recommendations = @($manifest.recommendations)

Write-Host '=== Enterprise Developer OS - VS Code Setup ==='
Write-Host "Extensions in manifest: $($recommendations.Count)"

if ($ListOnly) {
    foreach ($ext in $recommendations) {
        Write-Host "  - $ext"
    }
    exit 0
}

if (-not $SkipExtensions) {
    $codeCmd = Get-Command -Name 'code' -ErrorAction SilentlyContinue
    if ($null -eq $codeCmd) {
        Write-Warning 'VS Code CLI (`code`) not found on PATH. Enable "Shell Command: Install code command in PATH" in VS Code, or use -ListOnly.'
    } else {
        $installedOutput = & $codeCmd.Source --list-extensions
        $installed = @()
        if ($LASTEXITCODE -eq 0 -and $null -ne $installedOutput) {
            $installed = @($installedOutput | ForEach-Object { $_.Trim().ToLowerInvariant() })
        }

        $installedCount = 0
        $skippedCount = 0
        $failedCount = 0

        foreach ($ext in $recommendations) {
            if ([string]::IsNullOrWhiteSpace($ext)) { continue }
            if ($installed -contains $ext.ToLowerInvariant()) {
                $skippedCount++
                continue
            }

            if ($PSCmdlet.ShouldProcess($ext, 'Install VS Code extension')) {
                Write-Host "Installing $ext..."
                & $codeCmd.Source --install-extension $ext --force | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    $installedCount++
                } else {
                    Write-Warning "Failed to install extension: $ext"
                    $failedCount++
                }
            }
        }

        Write-Host "Extensions summary: installed=$installedCount already_present=$skippedCount failed=$failedCount"
    }
}

if ($InstallSnippets) {
    if (-not (Test-Path -LiteralPath $snippetsPath -PathType Leaf)) {
        Write-Warning "Snippets file not found: $snippetsPath"
    } else {
        $userSnippetsDir = if ($env:APPDATA) {
            Join-Path -Path $env:APPDATA -ChildPath 'Code\User\snippets'
        } elseif ($env:HOME) {
            Join-Path -Path $env:HOME -ChildPath '.config/Code/User/snippets'
        } else {
            ''
        }

        if ([string]::IsNullOrWhiteSpace($userSnippetsDir)) {
            Write-Warning 'Could not determine VS Code user snippets directory.'
        } else {
            $dest = Join-Path -Path $userSnippetsDir -ChildPath 'developer-os.code-snippets'
            if ($PSCmdlet.ShouldProcess($dest, 'Copy Developer OS snippets')) {
                if (-not (Test-Path -LiteralPath $userSnippetsDir -PathType Container)) {
                    $null = New-Item -ItemType Directory -Path $userSnippetsDir -Force
                }
                Copy-Item -LiteralPath $snippetsPath -Destination $dest -Force
                Write-Host "Installed snippets to: $dest" -ForegroundColor Green
            }
        }
    }
}

Write-Host ''
Write-Host 'Next steps:' -ForegroundColor Cyan
Write-Host "  Open workspace: code `"$(Join-Path -Path $resolvedRoot -ChildPath 'developer-os.code-workspace')`""

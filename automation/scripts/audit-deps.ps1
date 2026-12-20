<#
.SYNOPSIS
    Auto-detects project lockfiles and runs dependency vulnerability audits.
.DESCRIPTION
    Checks for pnpm-lock.yaml, package-lock.json, and composer.lock in the target
    directory and runs the corresponding audit command. Skips missing lockfiles cleanly.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/audit-deps.ps1
    ./automation/scripts/audit-deps.ps1 -ProjectPath ./apps/api -AuditLevel moderate
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$ProjectPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    [Parameter()]
    [ValidateSet('low', 'moderate', 'high', 'critical')]
    [string]$AuditLevel = 'high',

    [Parameter()]
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($ProjectPath) -or -not (Test-Path -LiteralPath $ProjectPath -PathType Container)) {
    Write-Error "Project path does not exist: $ProjectPath"
    exit 2
}

$resolvedPath = (Resolve-Path -LiteralPath $ProjectPath).Path
$detected = 0
$failures = 0

Write-Host "Dependency audit target: $resolvedPath (level: $AuditLevel)"

$pnpmLock = Join-Path -Path $resolvedPath -ChildPath 'pnpm-lock.yaml'
$npmLock = Join-Path -Path $resolvedPath -ChildPath 'package-lock.json'
$composerLock = Join-Path -Path $resolvedPath -ChildPath 'composer.lock'

Push-Location -LiteralPath $resolvedPath
try {
    if (Test-Path -LiteralPath $pnpmLock -PathType Leaf) {
        $detected += 1
        $pnpmCmd = Get-Command -Name 'pnpm' -ErrorAction SilentlyContinue
        if ($null -eq $pnpmCmd) {
            Write-Warning 'Found pnpm-lock.yaml, but pnpm is not installed on PATH; skipping.'
        } elseif ($DryRun) {
            Write-Host "[dry-run] Would run: pnpm audit --audit-level=$AuditLevel"
        } else {
            Write-Host '==> Auditing pnpm dependencies...'
            & $pnpmCmd.Source audit "--audit-level=$AuditLevel"
            if ($LASTEXITCODE -ne 0) {
                Write-Host "pnpm audit FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'pnpm audit PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping pnpm audit (pnpm-lock.yaml not found).'
    }

    if (Test-Path -LiteralPath $npmLock -PathType Leaf) {
        $detected += 1
        $npmCmd = Get-Command -Name 'npm' -ErrorAction SilentlyContinue
        if ($null -eq $npmCmd) {
            Write-Warning 'Found package-lock.json, but npm is not installed on PATH; skipping.'
        } elseif ($DryRun) {
            Write-Host "[dry-run] Would run: npm audit --audit-level=$AuditLevel"
        } else {
            Write-Host '==> Auditing npm dependencies...'
            & $npmCmd.Source audit "--audit-level=$AuditLevel"
            if ($LASTEXITCODE -ne 0) {
                Write-Host "npm audit FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'npm audit PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping npm audit (package-lock.json not found).'
    }

    if (Test-Path -LiteralPath $composerLock -PathType Leaf) {
        $detected += 1
        $composerCmd = Get-Command -Name 'composer' -ErrorAction SilentlyContinue
        if ($null -eq $composerCmd) {
            Write-Warning 'Found composer.lock, but composer is not installed on PATH; skipping.'
        } elseif ($DryRun) {
            Write-Host '[dry-run] Would run: composer audit --no-interaction'
        } else {
            Write-Host '==> Auditing Composer dependencies...'
            & $composerCmd.Source audit --no-interaction
            if ($LASTEXITCODE -ne 0) {
                Write-Host "composer audit FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'composer audit PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Composer audit (composer.lock not found).'
    }
} finally {
    Pop-Location
}

if ($detected -eq 0) {
    Write-Host 'No supported lockfiles detected (pnpm-lock.yaml, package-lock.json, composer.lock). Nothing to audit.' -ForegroundColor Yellow
    exit 0
}

if ($failures -gt 0) {
    Write-Host "Dependency audit FAILED with $failures failing ecosystem(s)." -ForegroundColor Red
    exit 1
}

Write-Host 'Dependency audit PASSED.' -ForegroundColor Green
exit 0

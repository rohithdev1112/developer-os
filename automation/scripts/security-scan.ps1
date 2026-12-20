<#
.SYNOPSIS
    Runs repository security scanners (gitleaks, semgrep, trivy) with clean fallbacks.
.DESCRIPTION
    Executes gitleaks, semgrep, and trivy when available on PATH.
    Falls back cleanly to scripts/check-secrets.ps1 and scripts/validate-repo.mjs
    when external scanners are absent.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/security-scan.ps1
    ./automation/scripts/security-scan.ps1 -Staged
    ./automation/scripts/security-scan.ps1 -FailOnMissingScanner
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$TargetPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    [Parameter()]
    [switch]$Staged,

    [Parameter()]
    [switch]$FailOnMissingScanner,

    [Parameter()]
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($TargetPath) -or -not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
    Write-Error "Target path does not exist: $TargetPath"
    exit 2
}

$resolvedPath = (Resolve-Path -LiteralPath $TargetPath).Path
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$failures = 0
$missing = New-Object System.Collections.Generic.List[string]
$ranAnyExternal = $false

Write-Host "Security scan target: $resolvedPath"

# 1. gitleaks (secret detection)
$gitleaksCmd = Get-Command -Name 'gitleaks' -ErrorAction SilentlyContinue
if ($null -ne $gitleaksCmd) {
    $ranAnyExternal = $true
    $gitleaksConfig = Join-Path -Path $resolvedPath -ChildPath '.gitleaks.toml'
    $gitleaksArgs = @()
    if ($Staged) {
        $gitleaksArgs += @('protect', '--staged', '--source', $resolvedPath, '--redact', '--no-banner')
    } else {
        $gitleaksArgs += @('detect', '--source', $resolvedPath, '--redact', '--no-banner')
    }
    if (Test-Path -LiteralPath $gitleaksConfig -PathType Leaf) {
        $gitleaksArgs += @('--config', $gitleaksConfig)
    }
    if ($DryRun) {
        Write-Host "[dry-run] Would run: gitleaks $($gitleaksArgs -join ' ')"
    } else {
        Write-Host '==> Running gitleaks...'
        & $gitleaksCmd.Source @gitleaksArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "gitleaks FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
            $failures += 1
        } else {
            Write-Host 'gitleaks PASSED.' -ForegroundColor Green
        }
    }
} else {
    $missing.Add('gitleaks')
    Write-Warning 'gitleaks not installed; will run fallback secret scan.'
}

# 2. semgrep (SAST)
$semgrepCmd = Get-Command -Name 'semgrep' -ErrorAction SilentlyContinue
if ($null -ne $semgrepCmd) {
    $ranAnyExternal = $true
    $semgrepArgs = @('scan', '--config', 'auto', '--error', '--quiet', $resolvedPath)
    if ($DryRun) {
        Write-Host "[dry-run] Would run: semgrep $($semgrepArgs -join ' ')"
    } else {
        Write-Host '==> Running semgrep...'
        & $semgrepCmd.Source @semgrepArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "semgrep FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
            $failures += 1
        } else {
            Write-Host 'semgrep PASSED.' -ForegroundColor Green
        }
    }
} else {
    $missing.Add('semgrep')
    Write-Warning 'semgrep not installed; skipping SAST scan.'
}

# 3. trivy (SCA / misconfig / secrets)
$trivyCmd = Get-Command -Name 'trivy' -ErrorAction SilentlyContinue
if ($null -ne $trivyCmd) {
    $ranAnyExternal = $true
    $trivyArgs = @('fs', '--severity', 'HIGH,CRITICAL', '--exit-code', '1', '--no-progress', $resolvedPath)
    if ($DryRun) {
        Write-Host "[dry-run] Would run: trivy $($trivyArgs -join ' ')"
    } else {
        Write-Host '==> Running trivy...'
        & $trivyCmd.Source @trivyArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "trivy FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
            $failures += 1
        } else {
            Write-Host 'trivy PASSED.' -ForegroundColor Green
        }
    }
} else {
    $missing.Add('trivy')
    Write-Warning 'trivy not installed; skipping filesystem vulnerability scan.'
}

# Fallbacks when gitleaks or external scanners are absent
if ($null -eq $gitleaksCmd) {
    $checkSecretsPath = Join-Path -Path (Join-Path -Path $repoRoot -ChildPath 'scripts') -ChildPath 'check-secrets.ps1'
    $validateRepoPath = Join-Path -Path (Join-Path -Path $repoRoot -ChildPath 'scripts') -ChildPath 'validate-repo.mjs'
    if (Test-Path -LiteralPath $checkSecretsPath -PathType Leaf) {
        if ($DryRun) {
            Write-Host "[dry-run] Would run fallback: $checkSecretsPath -Path $resolvedPath"
        } else {
            Write-Host '==> Running fallback scripts/check-secrets.ps1...'
            if ($Staged) {
                & $checkSecretsPath -Path $resolvedPath -Staged
            } else {
                & $checkSecretsPath -Path $resolvedPath
            }
            if ($LASTEXITCODE -ne 0) {
                Write-Host "check-secrets.ps1 FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'check-secrets.ps1 PASSED.' -ForegroundColor Green
            }
        }
    } elseif (Test-Path -LiteralPath $validateRepoPath -PathType Leaf) {
        $nodeCmd = Get-Command -Name 'node' -ErrorAction SilentlyContinue
        if ($null -ne $nodeCmd) {
            if ($DryRun) {
                Write-Host "[dry-run] Would run fallback: node $validateRepoPath --root $resolvedPath"
            } else {
                Write-Host '==> Running fallback scripts/validate-repo.mjs...'
                & $nodeCmd.Source $validateRepoPath --root $resolvedPath
                if ($LASTEXITCODE -ne 0) {
                    $failures += 1
                }
            }
        }
    }
}

if ($FailOnMissingScanner -and $missing.Count -gt 0) {
    Write-Error "Missing required scanner(s): $($missing -join ', ')"
    exit 1
}

if ($failures -gt 0) {
    Write-Host "Security scan FAILED with $failures failing check(s)." -ForegroundColor Red
    exit 1
}

if (-not $ranAnyExternal) {
    Write-Host 'Security scan PASSED via fallback validator (install gitleaks/semgrep/trivy for full coverage).' -ForegroundColor Yellow
} else {
    Write-Host 'Security scan PASSED.' -ForegroundColor Green
}
exit 0

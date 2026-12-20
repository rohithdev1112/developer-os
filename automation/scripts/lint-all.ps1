<#
.SYNOPSIS
    Runs configured linters and repository validators (ESLint, Biome, PHPStan, validate-repo.mjs).
.DESCRIPTION
    Auto-detects ESLint, Biome, PHPStan, and scripts/validate-repo.mjs in the target
    repository and runs each configured check, aggregating failures.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/lint-all.ps1
    ./automation/scripts/lint-all.ps1 -ProjectPath ./apps/api -DryRun
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$ProjectPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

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
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ranCount = 0
$failures = 0

function Find-LocalTool {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$FallbackName
    )
    $localFull = Join-Path -Path $BaseDir -ChildPath $RelativePath
    if (Test-Path -LiteralPath $localFull -PathType Leaf) {
        return $localFull
    }
    $cmd = Get-Command -Name $FallbackName -ErrorAction SilentlyContinue
    if ($null -ne $cmd) {
        return $cmd.Source
    }
    return ''
}

Write-Host "Lint target: $resolvedPath"

Push-Location -LiteralPath $resolvedPath
try {
    # 1. ESLint
    $eslintBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\eslint.cmd' -FallbackName 'eslint'
    $hasEslintConfig = $false
    foreach ($cfg in @('eslint.config.js', 'eslint.config.mjs', 'eslint.config.cjs', '.eslintrc.json', '.eslintrc.js', '.eslintrc.yml', '.eslintrc.yaml')) {
        if (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath $cfg) -PathType Leaf) {
            $hasEslintConfig = $true
            break
        }
    }
    if ($hasEslintConfig -and -not [string]::IsNullOrWhiteSpace($eslintBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $eslintBin ."
        } else {
            Write-Host '==> Running ESLint...'
            & $eslintBin .
            if ($LASTEXITCODE -ne 0) {
                Write-Host "ESLint FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'ESLint PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping ESLint (config or binary not found).'
    }

    # 2. Biome
    $biomeBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\biome.cmd' -FallbackName 'biome'
    $hasBiomeConfig = (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'biome.json') -PathType Leaf) -or
                      (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'biome.jsonc') -PathType Leaf)
    if ($hasBiomeConfig -and -not [string]::IsNullOrWhiteSpace($biomeBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $biomeBin lint ."
        } else {
            Write-Host '==> Running Biome lint...'
            & $biomeBin lint .
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Biome lint FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Biome lint PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Biome lint (config or binary not found).'
    }

    # 3. PHPStan
    $phpstanBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'vendor\bin\phpstan.bat' -FallbackName 'phpstan'
    $hasPhpstanConfig = (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'phpstan.neon') -PathType Leaf) -or
                        (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'phpstan.neon.dist') -PathType Leaf)
    if ($hasPhpstanConfig -and -not [string]::IsNullOrWhiteSpace($phpstanBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $phpstanBin analyse --no-progress"
        } else {
            Write-Host '==> Running PHPStan...'
            & $phpstanBin analyse --no-progress
            if ($LASTEXITCODE -ne 0) {
                Write-Host "PHPStan FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'PHPStan PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping PHPStan (config or binary not found).'
    }

    # 4. Repository validator (validate-repo.mjs)
    $validatorLocal = Join-Path -Path (Join-Path -Path $resolvedPath -ChildPath 'scripts') -ChildPath 'validate-repo.mjs'
    $validatorRoot = Join-Path -Path (Join-Path -Path $repoRoot -ChildPath 'scripts') -ChildPath 'validate-repo.mjs'
    $validatorPath = ''
    if (Test-Path -LiteralPath $validatorLocal -PathType Leaf) {
        $validatorPath = $validatorLocal
    } elseif (($resolvedPath -eq $repoRoot) -and (Test-Path -LiteralPath $validatorRoot -PathType Leaf)) {
        $validatorPath = $validatorRoot
    }

    if (-not [string]::IsNullOrWhiteSpace($validatorPath)) {
        $nodeCmd = Get-Command -Name 'node' -ErrorAction SilentlyContinue
        if ($null -ne $nodeCmd) {
            $ranCount += 1
            if ($DryRun) {
                Write-Host "[dry-run] Would run: node $validatorPath --root $resolvedPath"
            } else {
                Write-Host '==> Running scripts/validate-repo.mjs...'
                & $nodeCmd.Source $validatorPath --root $resolvedPath
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "validate-repo.mjs FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                    $failures += 1
                } else {
                    Write-Host 'validate-repo.mjs PASSED.' -ForegroundColor Green
                }
            }
        } else {
            Write-Warning 'node not found on PATH; skipping validate-repo.mjs.'
        }
    } else {
        Write-Host 'Skipping validate-repo.mjs (not present in target).'
    }
} finally {
    Pop-Location
}

if ($ranCount -eq 0) {
    Write-Host 'No configured linters detected.' -ForegroundColor Yellow
    exit 0
}

if ($failures -gt 0) {
    Write-Host "Linting FAILED with $failures failing check(s)." -ForegroundColor Red
    exit 1
}

Write-Host 'Linting PASSED.' -ForegroundColor Green
exit 0

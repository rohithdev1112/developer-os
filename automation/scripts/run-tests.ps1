<#
.SYNOPSIS
    Detects and runs configured test suites (Vitest, Jest, Playwright, PHPUnit, Pest, Maestro).
.DESCRIPTION
    Auto-detects installed/configured test runners in the target directory and executes
    them safely in non-interactive CI mode. Reports skipped runners cleanly.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/run-tests.ps1
    ./automation/scripts/run-tests.ps1 -ProjectPath ./apps/web -IncludeE2E
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$ProjectPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    [Parameter()]
    [switch]$IncludeE2E,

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

function Has-AnyFile {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [Parameter(Mandatory = $true)][string[]]$Names
    )
    foreach ($name in $Names) {
        if (Test-Path -LiteralPath (Join-Path -Path $BaseDir -ChildPath $name) -PathType Leaf) {
            return $true
        }
    }
    return $false
}

Write-Host "Test runner target: $resolvedPath"

Push-Location -LiteralPath $resolvedPath
try {
    # 1. Vitest
    $hasVitestCfg = Has-AnyFile -BaseDir $resolvedPath -Names @('vitest.config.ts', 'vitest.config.js', 'vitest.config.mjs', 'vitest.config.mts')
    $vitestBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\vitest.cmd' -FallbackName 'vitest'
    if ($hasVitestCfg -and -not [string]::IsNullOrWhiteSpace($vitestBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $vitestBin run"
        } else {
            Write-Host '==> Running Vitest...'
            & $vitestBin run
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Vitest FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Vitest PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Vitest (config or binary not found).'
    }

    # 2. Jest
    $hasJestCfg = Has-AnyFile -BaseDir $resolvedPath -Names @('jest.config.ts', 'jest.config.js', 'jest.config.cjs', 'jest.config.mjs', 'jest.config.json')
    $jestBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\jest.cmd' -FallbackName 'jest'
    if ($hasJestCfg -and -not [string]::IsNullOrWhiteSpace($jestBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $jestBin --ci"
        } else {
            Write-Host '==> Running Jest...'
            & $jestBin --ci
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Jest FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Jest PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Jest (config or binary not found).'
    }

    # 3. Pest / PHPUnit
    $pestBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'vendor\bin\pest.bat' -FallbackName 'pest'
    $phpunitBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'vendor\bin\phpunit.bat' -FallbackName 'phpunit'
    $hasPhpUnitCfg = Has-AnyFile -BaseDir $resolvedPath -Names @('phpunit.xml', 'phpunit.xml.dist')
    if ($hasPhpUnitCfg -and -not [string]::IsNullOrWhiteSpace($pestBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $pestBin --no-interaction"
        } else {
            Write-Host '==> Running Pest...'
            & $pestBin --no-interaction
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Pest FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Pest PASSED.' -ForegroundColor Green
            }
        }
    } elseif ($hasPhpUnitCfg -and -not [string]::IsNullOrWhiteSpace($phpunitBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $phpunitBin"
        } else {
            Write-Host '==> Running PHPUnit...'
            & $phpunitBin
            if ($LASTEXITCODE -ne 0) {
                Write-Host "PHPUnit FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'PHPUnit PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Pest/PHPUnit (phpunit.xml or binary not found).'
    }

    # 4. Playwright (E2E)
    $hasPlaywrightCfg = Has-AnyFile -BaseDir $resolvedPath -Names @('playwright.config.ts', 'playwright.config.js', 'playwright.config.mjs')
    $playwrightBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\playwright.cmd' -FallbackName 'playwright'
    if ($hasPlaywrightCfg -and $IncludeE2E -and -not [string]::IsNullOrWhiteSpace($playwrightBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $playwrightBin test"
        } else {
            Write-Host '==> Running Playwright...'
            & $playwrightBin test
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Playwright FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Playwright PASSED.' -ForegroundColor Green
            }
        }
    } elseif ($hasPlaywrightCfg -and -not $IncludeE2E) {
        Write-Host 'Skipping Playwright E2E (pass -IncludeE2E to enable).'
    } else {
        Write-Host 'Skipping Playwright (config or binary not found).'
    }

    # 5. Maestro (Mobile E2E)
    $maestroDir = Join-Path -Path $resolvedPath -ChildPath '.maestro'
    $maestroCmd = Get-Command -Name 'maestro' -ErrorAction SilentlyContinue
    if ((Test-Path -LiteralPath $maestroDir -PathType Container) -and $IncludeE2E -and ($null -ne $maestroCmd)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: maestro test $maestroDir"
        } else {
            Write-Host '==> Running Maestro...'
            & $maestroCmd.Source test $maestroDir
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Maestro FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Maestro PASSED.' -ForegroundColor Green
            }
        }
    } elseif ((Test-Path -LiteralPath $maestroDir -PathType Container) -and -not $IncludeE2E) {
        Write-Host 'Skipping Maestro mobile E2E (pass -IncludeE2E to enable).'
    } else {
        Write-Host 'Skipping Maestro (.maestro directory or binary not found).'
    }
} finally {
    Pop-Location
}

if ($ranCount -eq 0) {
    Write-Host 'No test suites configured or installed (all skipped).' -ForegroundColor Yellow
    exit 0
}

if ($failures -gt 0) {
    Write-Host "Tests FAILED with $failures failing runner(s)." -ForegroundColor Red
    exit 1
}

Write-Host 'All detected test suites PASSED.' -ForegroundColor Green
exit 0

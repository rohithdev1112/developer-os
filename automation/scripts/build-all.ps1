<#
.SYNOPSIS
    Detects and runs build/typecheck/config checks for Node, TypeScript, Next.js, Composer, and Docker.
.DESCRIPTION
    Auto-detects package.json build scripts, tsconfig.json, next.config.*, composer.json,
    and Docker Compose files, running safe validation/build checks for each detected stack.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/build-all.ps1
    ./automation/scripts/build-all.ps1 -ProjectPath ./apps/web -DryRun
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

Write-Host "Build check target: $resolvedPath"

Push-Location -LiteralPath $resolvedPath
try {
    # 1. Node / Next.js build script from package.json
    $pkgPath = Join-Path -Path $resolvedPath -ChildPath 'package.json'
    if (Test-Path -LiteralPath $pkgPath -PathType Leaf) {
        $pkgJson = Get-Content -LiteralPath $pkgPath -Raw | ConvertFrom-Json
        $hasBuildScript = $false
        if ($pkgJson.PSObject.Properties.Name -contains 'scripts' -and $null -ne $pkgJson.scripts) {
            if ($pkgJson.scripts.PSObject.Properties.Name -contains 'build') {
                $hasBuildScript = $true
            }
        }
        if ($hasBuildScript) {
            $pm = ''
            if (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'pnpm-lock.yaml') -PathType Leaf) {
                $pm = 'pnpm'
            } elseif (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'package-lock.json') -PathType Leaf) {
                $pm = 'npm'
            } else {
                $pm = 'npm'
            }
            $pmCmd = Get-Command -Name $pm -ErrorAction SilentlyContinue
            if ($null -ne $pmCmd) {
                $ranCount += 1
                if ($DryRun) {
                    Write-Host "[dry-run] Would run: $pm run build"
                } else {
                    Write-Host "==> Running $pm run build..."
                    & $pmCmd.Source run build
                    if ($LASTEXITCODE -ne 0) {
                        Write-Host "$pm build FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                        $failures += 1
                    } else {
                        Write-Host "$pm build PASSED." -ForegroundColor Green
                    }
                }
            } else {
                Write-Warning "Build script found, but '$pm' is not installed on PATH; skipping."
            }
        } else {
            Write-Host 'Skipping Node build (no "build" script in package.json).'
        }
    }

    # 2. TypeScript typecheck
    $tsconfigPath = Join-Path -Path $resolvedPath -ChildPath 'tsconfig.json'
    $tscBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\tsc.cmd' -FallbackName 'tsc'
    if ((Test-Path -LiteralPath $tsconfigPath -PathType Leaf) -and -not [string]::IsNullOrWhiteSpace($tscBin)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $tscBin --noEmit -p $tsconfigPath"
        } else {
            Write-Host '==> Running TypeScript check (tsc --noEmit)...'
            & $tscBin --noEmit -p $tsconfigPath
            if ($LASTEXITCODE -ne 0) {
                Write-Host "TypeScript check FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'TypeScript check PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping TypeScript check (tsconfig.json or tsc binary not found).'
    }

    # 3. Composer validation (PHP)
    $composerJson = Join-Path -Path $resolvedPath -ChildPath 'composer.json'
    $composerCmd = Get-Command -Name 'composer' -ErrorAction SilentlyContinue
    if ((Test-Path -LiteralPath $composerJson -PathType Leaf) -and ($null -ne $composerCmd)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host '[dry-run] Would run: composer validate --no-check-publish --no-interaction'
        } else {
            Write-Host '==> Running Composer manifest validation...'
            & $composerCmd.Source validate --no-check-publish --no-interaction
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Composer validate FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Composer validate PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Composer validation (composer.json or composer not found).'
    }

    # 4. Docker Compose config validation
    $dockerCmd = Get-Command -Name 'docker' -ErrorAction SilentlyContinue
    $composeFiles = @('docker-compose.yml', 'docker-compose.yaml', 'compose.yml', 'compose.yaml')
    $foundCompose = ''
    foreach ($cf in $composeFiles) {
        $candidate = Join-Path -Path $resolvedPath -ChildPath $cf
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $foundCompose = $candidate
            break
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($foundCompose) -and ($null -ne $dockerCmd)) {
        $ranCount += 1
        if ($DryRun) {
            Write-Host "[dry-run] Would run: docker compose -f $foundCompose config -q"
        } else {
            Write-Host "==> Validating Docker Compose config ($foundCompose)..."
            & $dockerCmd.Source compose -f $foundCompose config -q
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Docker Compose config check FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Docker Compose config check PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Docker Compose config check (compose file or docker not found).'
    }
} finally {
    Pop-Location
}

if ($ranCount -eq 0) {
    Write-Host 'No build or config checks detected.' -ForegroundColor Yellow
    exit 0
}

if ($failures -gt 0) {
    Write-Host "Build checks FAILED with $failures failing step(s)." -ForegroundColor Red
    exit 1
}

Write-Host 'All detected build checks PASSED.' -ForegroundColor Green
exit 0

<#
.SYNOPSIS
    Runs configured code formatters (Prettier, Biome, Laravel Pint) in check or write mode.
.DESCRIPTION
    Auto-detects Prettier, Biome, and Pint configurations/binaries and executes
    them in check mode (-Check) or write mode (default).
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/format-all.ps1 -Check
    ./automation/scripts/format-all.ps1 -ProjectPath ./apps/web
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$ProjectPath = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    [Parameter()]
    [switch]$Check,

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

Write-Host "Format target: $resolvedPath (mode: $(if ($Check) { 'check' } else { 'write' }))"

Push-Location -LiteralPath $resolvedPath
try {
    # 1. Prettier
    $prettierBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\prettier.cmd' -FallbackName 'prettier'
    $hasPrettierConfig = $false
    foreach ($cfg in @('.prettierrc', '.prettierrc.json', '.prettierrc.yml', '.prettierrc.yaml', '.prettierrc.js', '.prettierrc.cjs', '.prettierrc.mjs', 'prettier.config.js', 'prettier.config.mjs')) {
        if (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath $cfg) -PathType Leaf) {
            $hasPrettierConfig = $true
            break
        }
    }
    if ($hasPrettierConfig -and -not [string]::IsNullOrWhiteSpace($prettierBin)) {
        $ranCount += 1
        $modeFlag = '--write'
        if ($Check) { $modeFlag = '--check' }
        $prettierArgs = @($modeFlag, '**/*.{json,md,yml,yaml,js,mjs,ts,tsx,jsx,css}')
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $prettierBin $($prettierArgs -join ' ')"
        } else {
            Write-Host '==> Running Prettier...'
            & $prettierBin @prettierArgs
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Prettier FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Prettier PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Prettier (config or binary not found).'
    }

    # 2. Biome
    $biomeBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'node_modules\.bin\biome.cmd' -FallbackName 'biome'
    $hasBiomeConfig = (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'biome.json') -PathType Leaf) -or
                      (Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'biome.jsonc') -PathType Leaf)
    if ($hasBiomeConfig -and -not [string]::IsNullOrWhiteSpace($biomeBin)) {
        $ranCount += 1
        $biomeArgs = @('format', '.')
        if (-not $Check) { $biomeArgs += '--write' }
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $biomeBin $($biomeArgs -join ' ')"
        } else {
            Write-Host '==> Running Biome format...'
            & $biomeBin @biomeArgs
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Biome format FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Biome format PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Biome format (config or binary not found).'
    }

    # 3. Laravel Pint (PHP)
    $pintBin = Find-LocalTool -BaseDir $resolvedPath -RelativePath 'vendor\bin\pint.bat' -FallbackName 'pint'
    $hasComposer = Test-Path -LiteralPath (Join-Path -Path $resolvedPath -ChildPath 'composer.json') -PathType Leaf
    if ($hasComposer -and -not [string]::IsNullOrWhiteSpace($pintBin)) {
        $ranCount += 1
        $pintArgs = @()
        if ($Check) { $pintArgs += '--test' }
        if ($DryRun) {
            Write-Host "[dry-run] Would run: $pintBin $($pintArgs -join ' ')"
        } else {
            Write-Host '==> Running Laravel Pint...'
            & $pintBin @pintArgs
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Pint FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
                $failures += 1
            } else {
                Write-Host 'Pint PASSED.' -ForegroundColor Green
            }
        }
    } else {
        Write-Host 'Skipping Laravel Pint (composer.json or pint binary not found).'
    }
} finally {
    Pop-Location
}

if ($ranCount -eq 0) {
    Write-Host 'No configured formatters detected.' -ForegroundColor Yellow
    exit 0
}

if ($failures -gt 0) {
    Write-Host "Formatting FAILED with $failures failing tool(s)." -ForegroundColor Red
    exit 1
}

Write-Host 'Formatting PASSED.' -ForegroundColor Green
exit 0

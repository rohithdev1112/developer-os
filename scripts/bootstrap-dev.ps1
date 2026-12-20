<#
.SYNOPSIS
    Bootstraps and verifies a local workstation for Enterprise Developer OS.
.DESCRIPTION
    Audits installed toolchains (Git, Node.js, pnpm, PHP, Composer, Docker,
    Gitleaks, VS Code, GitHub CLI), optionally configures Git line endings and
    installs dev dependencies/hooks, and runs repository validation.
    Compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/bootstrap-dev.ps1
    ./scripts/bootstrap-dev.ps1 -ConfigureGit -InstallDeps
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),

    [Parameter()]
    [switch]$ConfigureGit,

    [Parameter()]
    [switch]$InstallDeps,

    [Parameter()]
    [switch]$SkipValidation
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$resolvedRoot = (Resolve-Path -LiteralPath $RepoRoot).Path

function Test-Tool {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$VersionArg,
        [Parameter()][bool]$Required = $false
    )

    $cmd = Get-Command -Name $Name -ErrorAction SilentlyContinue
    if ($null -eq $cmd) {
        $label = if ($Required) { 'MISSING (required)' } else { 'not found (optional)' }
        $color = if ($Required) { 'Red' } else { 'DarkGray' }
        Write-Host ("  [ ] {0,-12} {1}" -f $Name, $label) -ForegroundColor $color
        return [pscustomobject]@{ Name = $Name; Present = $false; Required = $Required; Version = '' }
    }

    $ver = ''
    try {
        $raw = & $cmd.Source $VersionArg 2>&1
        if ($raw) {
            $firstLine = ($raw | Select-Object -First 1).ToString().Trim()
            $ver = $firstLine
        }
    } catch {
        $ver = 'detected (version check failed)'
    }

    Write-Host ("  [x] {0,-12} {1}" -f $Name, $ver) -ForegroundColor Green
    return [pscustomobject]@{ Name = $Name; Present = $true; Required = $Required; Version = $ver }
}

Write-Host '=== Enterprise Developer OS - Workstation Bootstrap ==='
Write-Host "Repository: $resolvedRoot"
Write-Host ''
Write-Host 'Checking installed toolchains:'

$checks = @(
    (Test-Tool -Name 'git'      -VersionArg '--version' -Required $true),
    (Test-Tool -Name 'node'     -VersionArg '-v'        -Required $true),
    (Test-Tool -Name 'pnpm'     -VersionArg '-v'        -Required $false),
    (Test-Tool -Name 'npm'      -VersionArg '-v'        -Required $false),
    (Test-Tool -Name 'php'      -VersionArg '-v'        -Required $false),
    (Test-Tool -Name 'composer' -VersionArg '--version' -Required $false),
    (Test-Tool -Name 'docker'   -VersionArg '--version' -Required $false),
    (Test-Tool -Name 'gitleaks' -VersionArg 'version'   -Required $false),
    (Test-Tool -Name 'code'     -VersionArg '--version' -Required $false),
    (Test-Tool -Name 'gh'       -VersionArg '--version' -Required $false)
)

$missingRequired = @($checks | Where-Object { $_.Required -and -not $_.Present })

# Warn if Node major < 22 (package.json engines specifies >=22.0.0)
$nodeInfo = $checks | Where-Object { $_.Name -eq 'node' } | Select-Object -First 1
if ($nodeInfo -and $nodeInfo.Present -and $nodeInfo.Version -match '^v(\d+)\.') {
    $nodeMajor = [int]$matches[1]
    if ($nodeMajor -lt 22) {
        Write-Warning "Detected Node.js $($nodeInfo.Version). package.json recommends Node.js >= 22.0.0 (see .nvmrc)."
    }
}

if ($ConfigureGit) {
    $gitCmd = Get-Command -Name 'git' -ErrorAction SilentlyContinue
    if ($null -eq $gitCmd) {
        Write-Warning 'Skipping Git configuration because git is not installed.'
    } else {
        Write-Host ''
        Write-Host 'Applying local Git line-ending & hook conventions:'
        if ($PSCmdlet.ShouldProcess($resolvedRoot, 'Set git core.autocrlf=false and core.eol=lf')) {
            & $gitCmd.Source -C $resolvedRoot config --local core.autocrlf false
            & $gitCmd.Source -C $resolvedRoot config --local core.eol lf
            & $gitCmd.Source -C $resolvedRoot config --local pull.rebase true
            Write-Host '  Configured core.autocrlf=false, core.eol=lf, pull.rebase=true' -ForegroundColor Green
        }
    }
}

if ($InstallDeps) {
    $pnpmCmd = Get-Command -Name 'pnpm' -ErrorAction SilentlyContinue
    $pkgJson = Join-Path -Path $resolvedRoot -ChildPath 'package.json'
    if ($null -ne $pnpmCmd -and (Test-Path -LiteralPath $pkgJson -PathType Leaf)) {
        Write-Host ''
        if ($PSCmdlet.ShouldProcess($resolvedRoot, 'Run pnpm install --frozen-lockfile (or pnpm install)')) {
            $lockfile = Join-Path -Path $resolvedRoot -ChildPath 'pnpm-lock.yaml'
            if (Test-Path -LiteralPath $lockfile -PathType Leaf) {
                & $pnpmCmd.Source --dir $resolvedRoot install --frozen-lockfile
            } else {
                & $pnpmCmd.Source --dir $resolvedRoot install
            }
            if ($LASTEXITCODE -ne 0) {
                throw 'pnpm install failed.'
            }
        }
    } else {
        Write-Warning 'Skipping dependency install (pnpm or package.json not available).'
    }
}

if (-not $SkipValidation) {
    Write-Host ''
    $validateScript = Join-Path -Path $PSScriptRoot -ChildPath 'validate-repo.ps1'
    if (Test-Path -LiteralPath $validateScript -PathType Leaf) {
        & $validateScript -Root $resolvedRoot
        if ($LASTEXITCODE -ne 0) {
            throw 'Repository validation failed.'
        }
    }
}

if ($missingRequired.Count -gt 0) {
    Write-Host ''
    Write-Warning ("Missing required tool(s): " + (($missingRequired | ForEach-Object { $_.Name }) -join ', '))
    exit 1
}

Write-Host ''
Write-Host 'Workstation bootstrap check completed.' -ForegroundColor Green
exit 0

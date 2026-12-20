<#
.SYNOPSIS
    Syncs Developer OS AI agent contracts and stack contexts into an existing project.
.DESCRIPTION
    Copies AGENTS.md, CLAUDE.md, GEMINI.md, COPILOT.md, .github/copilot-instructions.md,
    and the selected stack context file into a target repository. Optionally includes
    baseline config files (.editorconfig, .gitleaks.toml, forbidden-patterns.md, owasp-top10.md).
    Refuses to overwrite existing files unless -Force is specified.
    Compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/sync-ai-config.ps1 -TargetPath ../existing-repo -Stack nextjs
    ./scripts/sync-ai-config.ps1 -TargetPath ../existing-repo -Stack php -IncludeBaseline -Force
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$TargetPath,

    [Parameter()]
    [ValidateSet('enterprise-saas', 'mern', 'mern-api', 'nextjs', 'php', 'laravel', 'react-native', 'rn', 'three-d', '3d', 'saas')]
    [string]$Stack = 'nextjs',

    [Parameter()]
    [switch]$IncludeBaseline,

    [Parameter()]
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
    throw "Target directory does not exist: $TargetPath"
}
$resolvedTarget = (Resolve-Path -LiteralPath $TargetPath).Path

$contextMap = @{
    'enterprise-saas' = 'enterprise-saas.md'
    'saas'            = 'enterprise-saas.md'
    'mern'            = 'mern.md'
    'mern-api'        = 'mern.md'
    'nextjs'          = 'nextjs.md'
    'php'             = 'php.md'
    'laravel'         = 'php.md'
    'react-native'    = 'react-native.md'
    'rn'              = 'react-native.md'
    'three-d'         = 'three-d.md'
    '3d'              = 'three-d.md'
}

$contextFile = $contextMap[$Stack]
$filesToSync = @(
    @{ Src = 'AGENTS.md'; Dst = 'AGENTS.md' },
    @{ Src = 'CLAUDE.md'; Dst = 'CLAUDE.md' },
    @{ Src = 'GEMINI.md'; Dst = 'GEMINI.md' },
    @{ Src = 'COPILOT.md'; Dst = 'COPILOT.md' },
    @{ Src = '.github/copilot-instructions.md'; Dst = '.github/copilot-instructions.md' },
    @{ Src = ".ai/contexts/$contextFile"; Dst = ".ai/contexts/$contextFile" }
)

if ($IncludeBaseline) {
    $filesToSync += @(
        @{ Src = '.editorconfig'; Dst = '.editorconfig' },
        @{ Src = '.gitleaks.toml'; Dst = '.gitleaks.toml' },
        @{ Src = '.ai/memory/forbidden-patterns.md'; Dst = '.ai/memory/forbidden-patterns.md' },
        @{ Src = '.ai/memory/project-standards.md'; Dst = '.ai/memory/project-standards.md' },
        @{ Src = '.ai/security/owasp-top10.md'; Dst = '.ai/security/owasp-top10.md' },
        @{ Src = '.ai/security/owasp-api-top10.md'; Dst = '.ai/security/owasp-api-top10.md' }
    )
}

Write-Host '=== Enterprise Developer OS - AI Config Sync ==='
Write-Host "Source: $repoRoot"
Write-Host "Target: $resolvedTarget"
Write-Host "Stack:  $Stack (.ai/contexts/$contextFile)"
Write-Host ''

$copied = 0
$skipped = 0
$missing = 0

foreach ($item in $filesToSync) {
    $srcPath = Join-Path -Path $repoRoot -ChildPath ($item.Src.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    $dstPath = Join-Path -Path $resolvedTarget -ChildPath ($item.Dst.Replace('/', [System.IO.Path]::DirectorySeparatorChar))

    if (-not (Test-Path -LiteralPath $srcPath -PathType Leaf)) {
        Write-Warning "Source file missing, skipping: $($item.Src)"
        $missing++
        continue
    }

    if ((Test-Path -LiteralPath $dstPath -PathType Leaf) -and -not $Force) {
        Write-Host "  [skip] $($item.Dst) (already exists; pass -Force to overwrite)" -ForegroundColor DarkGray
        $skipped++
        continue
    }

    if ($PSCmdlet.ShouldProcess($dstPath, "Copy from $($item.Src)")) {
        $parentDir = Split-Path -Parent $dstPath
        if (-not (Test-Path -LiteralPath $parentDir -PathType Container)) {
            $null = New-Item -ItemType Directory -Path $parentDir -Force
        }
        Copy-Item -LiteralPath $srcPath -Destination $dstPath -Force
        Write-Host "  [copy] $($item.Dst)" -ForegroundColor Green
        $copied++
    }
}

Write-Host ''
Write-Host "Sync summary: copied=$copied skipped=$skipped missing=$missing"

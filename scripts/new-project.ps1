<#
.SYNOPSIS
    Bootstraps a new production-ready project from Enterprise Developer OS baselines.
.DESCRIPTION
    Creates the target directory structure for the chosen stack, copies root configs,
    VS Code templates, matching Docker/CI blueprints, and syncs AI agent contracts.
    Refuses to scaffold into a non-empty directory unless -Force is supplied.
    Supports -WhatIf and is compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/new-project.ps1 -Stack nextjs -TargetPath ../my-saas-app -Name my-saas-app
    ./scripts/new-project.ps1 -Stack mern-api -TargetPath ../my-api -InitGit
    ./scripts/new-project.ps1 -Stack php -TargetPath ../billing-api -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('enterprise-saas', 'saas', 'mern', 'mern-api', 'nextjs', 'php', 'laravel', 'react-native', 'rn', 'three-d', '3d')]
    [string]$Stack,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$TargetPath,

    [Parameter()]
    [string]$Name = '',

    [Parameter()]
    [switch]$InitGit,

    [Parameter()]
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$canonicalMap = @{
    'enterprise-saas' = 'enterprise-saas'
    'saas'            = 'enterprise-saas'
    'mern'            = 'mern'
    'mern-api'        = 'mern'
    'nextjs'          = 'nextjs'
    'php'             = 'php'
    'laravel'         = 'php'
    'react-native'    = 'react-native'
    'rn'              = 'react-native'
    'three-d'         = 'three-d'
    '3d'              = 'three-d'
}
$canonical = $canonicalMap[$Stack]

$fullTarget = [System.IO.Path]::GetFullPath($TargetPath)
if ([string]::IsNullOrWhiteSpace($Name)) {
    $Name = Split-Path -Leaf $fullTarget
}
if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
    throw "Project name '$Name' contains unsupported characters. Use letters, numbers, '.', '_', or '-'."
}

if (Test-Path -LiteralPath $fullTarget -PathType Container) {
    $existingItems = @(Get-ChildItem -LiteralPath $fullTarget -Force)
    if ($existingItems.Count -gt 0 -and -not $Force) {
        throw "Target directory is not empty: $fullTarget. Use a new path or pass -Force."
    }
}

$stackDirs = switch ($canonical) {
    'php' { @('app/Domain', 'app/Application', 'app/Infrastructure', 'app/Http', 'config', 'database/migrations', 'routes', 'tests/Unit', 'tests/Feature', 'docs', 'architecture/adr') }
    'react-native' { @('src/app', 'src/features', 'src/components', 'src/services', 'src/hooks', 'src/theme', 'src/types', 'tests', 'docs', 'architecture/adr') }
    'three-d' { @('src/scenes', 'src/components', 'src/shaders', 'src/hooks', 'src/lib', 'public/models', 'tests', 'docs', 'architecture/adr') }
    'nextjs' { @('src/app', 'src/features', 'src/components', 'src/lib', 'src/server', 'src/types', 'tests/unit', 'tests/e2e', 'docs', 'architecture/adr') }
    default { @('src/domain', 'src/application', 'src/infrastructure', 'src/interfaces', 'src/shared', 'tests/unit', 'tests/integration', 'docs', 'architecture/adr') }
}

$copyPairs = New-Object System.Collections.Generic.List[hashtable]
$copyPairs.Add(@{ Src = '.editorconfig'; Dst = '.editorconfig' })
$copyPairs.Add(@{ Src = '.gitignore'; Dst = '.gitignore' })
$copyPairs.Add(@{ Src = '.gitattributes'; Dst = '.gitattributes' })
$copyPairs.Add(@{ Src = '.gitleaks.toml'; Dst = '.gitleaks.toml' })
$copyPairs.Add(@{ Src = 'templates/.vscode/settings.json'; Dst = '.vscode/settings.json' })
$copyPairs.Add(@{ Src = 'templates/.vscode/extensions.json'; Dst = '.vscode/extensions.json' })
$copyPairs.Add(@{ Src = 'templates/.vscode/tasks.json'; Dst = '.vscode/tasks.json' })
$copyPairs.Add(@{ Src = '.github/dependabot.yml'; Dst = '.github/dependabot.yml' })
$copyPairs.Add(@{ Src = '.github/PULL_REQUEST_TEMPLATE.md'; Dst = '.github/PULL_REQUEST_TEMPLATE.md' })

if ($canonical -ne 'php') {
    $copyPairs.Add(@{ Src = '.nvmrc'; Dst = '.nvmrc' })
    $copyPairs.Add(@{ Src = '.prettierrc'; Dst = '.prettierrc' })
    $copyPairs.Add(@{ Src = '.prettierignore'; Dst = '.prettierignore' })
    $copyPairs.Add(@{ Src = 'tsconfig.base.json'; Dst = 'tsconfig.base.json' })
    $copyPairs.Add(@{ Src = 'biome.json'; Dst = 'biome.json' })
}

switch ($canonical) {
    'nextjs' {
        $copyPairs.Add(@{ Src = 'docker/nextjs.Dockerfile'; Dst = 'Dockerfile' })
        $copyPairs.Add(@{ Src = 'docker/docker-compose.nextjs.yml'; Dst = 'docker-compose.yml' })
        $copyPairs.Add(@{ Src = 'docker/dockerignore.node'; Dst = '.dockerignore' })
        $copyPairs.Add(@{ Src = '.github/workflows/ci-nextjs.yml'; Dst = '.github/workflows/ci.yml' })
    }
    'mern' {
        $copyPairs.Add(@{ Src = 'docker/node-api.Dockerfile'; Dst = 'Dockerfile' })
        $copyPairs.Add(@{ Src = 'docker/docker-compose.mern.yml'; Dst = 'docker-compose.yml' })
        $copyPairs.Add(@{ Src = 'docker/dockerignore.node'; Dst = '.dockerignore' })
        $copyPairs.Add(@{ Src = '.github/workflows/ci-node.yml'; Dst = '.github/workflows/ci.yml' })
    }
    'enterprise-saas' {
        $copyPairs.Add(@{ Src = 'docker/nextjs.Dockerfile'; Dst = 'Dockerfile' })
        $copyPairs.Add(@{ Src = 'docker/docker-compose.postgres.yml'; Dst = 'docker-compose.yml' })
        $copyPairs.Add(@{ Src = 'docker/dockerignore.node'; Dst = '.dockerignore' })
        $copyPairs.Add(@{ Src = '.github/workflows/ci-nextjs.yml'; Dst = '.github/workflows/ci.yml' })
    }
    'php' {
        $copyPairs.Add(@{ Src = 'docker/php-fpm.Dockerfile'; Dst = 'Dockerfile' })
        $copyPairs.Add(@{ Src = 'docker/docker-compose.php.yml'; Dst = 'docker-compose.yml' })
        $copyPairs.Add(@{ Src = 'docker/nginx.conf'; Dst = 'docker/nginx.conf' })
        $copyPairs.Add(@{ Src = 'docker/dockerignore.php'; Dst = '.dockerignore' })
        $copyPairs.Add(@{ Src = '.github/workflows/ci-php.yml'; Dst = '.github/workflows/ci.yml' })
    }
    'react-native' {
        $copyPairs.Add(@{ Src = '.github/workflows/ci-react-native.yml'; Dst = '.github/workflows/ci.yml' })
    }
    'three-d' {
        $copyPairs.Add(@{ Src = '.github/workflows/ci-nextjs.yml'; Dst = '.github/workflows/ci.yml' })
    }
}

Write-Host '=== Enterprise Developer OS - New Project Bootstrap ==='
Write-Host "Project: $Name"
Write-Host "Stack:   $Stack (baseline: $canonical)"
Write-Host "Target:  $fullTarget"
Write-Host ''

if ($PSCmdlet.ShouldProcess($fullTarget, "Create directory structure for $Name")) {
    if (-not (Test-Path -LiteralPath $fullTarget -PathType Container)) {
        $null = New-Item -ItemType Directory -Path $fullTarget -Force
    }
    foreach ($dir in $stackDirs) {
        $dirPath = Join-Path -Path $fullTarget -ChildPath ($dir.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
        if (-not (Test-Path -LiteralPath $dirPath -PathType Container)) {
            $null = New-Item -ItemType Directory -Path $dirPath -Force
        }
    }
}

$copiedCount = 0
foreach ($pair in $copyPairs) {
    $srcPath = Join-Path -Path $repoRoot -ChildPath ($pair.Src.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    $dstPath = Join-Path -Path $fullTarget -ChildPath ($pair.Dst.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    if (-not (Test-Path -LiteralPath $srcPath -PathType Leaf)) {
        Write-Warning "Skipping missing template file: $($pair.Src)"
        continue
    }
    if ((Test-Path -LiteralPath $dstPath -PathType Leaf) -and -not $Force) {
        continue
    }
    if ($PSCmdlet.ShouldProcess($dstPath, "Copy $($pair.Src)")) {
        $parentDir = Split-Path -Parent $dstPath
        if (-not (Test-Path -LiteralPath $parentDir -PathType Container)) {
            $null = New-Item -ItemType Directory -Path $parentDir -Force
        }
        Copy-Item -LiteralPath $srcPath -Destination $dstPath -Force
        $copiedCount++
    }
}

# Sync AI contracts and baseline rules
$syncScript = Join-Path -Path $PSScriptRoot -ChildPath 'sync-ai-config.ps1'
if ((Test-Path -LiteralPath $syncScript -PathType Leaf) -and (Test-Path -LiteralPath $fullTarget -PathType Container)) {
    & $syncScript -TargetPath $fullTarget -Stack $canonical -IncludeBaseline -Force:$Force -WhatIf:$WhatIfPreference
}

# Generate starter README.md
$readmePath = Join-Path -Path $fullTarget -ChildPath 'README.md'
if ((-not (Test-Path -LiteralPath $readmePath -PathType Leaf)) -or $Force) {
    $readmeContent = @"
# $Name

Bootstrapped from **Enterprise Developer OS** using the ``$canonical`` stack baseline.

## Engineering Baseline

- **AI Contract:** [AGENTS.md](./AGENTS.md)
- **Stack Context:** [.ai/contexts/$canonical.md](./.ai/contexts/$canonical.md)
- **Forbidden Patterns:** [.ai/memory/forbidden-patterns.md](./.ai/memory/forbidden-patterns.md)
- **Security Baseline:** [.ai/security/owasp-top10.md](./.ai/security/owasp-top10.md)
- **Secret Scanning:** ``.gitleaks.toml``

## Next Steps

1. Review and customize ``.github/workflows/ci.yml`` and ``docker-compose.yml`` (if present).
2. Create an environment example file (``.env.example``) with placeholder values only.
3. Enable branch protection, Dependabot, and secret scanning on your Git remote.
4. Record architectural choices as ADRs under ``architecture/adr/``.
"@
    if ($PSCmdlet.ShouldProcess($readmePath, 'Write starter README.md')) {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($readmePath, ($readmeContent -replace "`r`n", "`n") + "`n", $utf8NoBom)
    }
}

if ($InitGit) {
    $gitCmd = Get-Command -Name 'git' -ErrorAction SilentlyContinue
    if ($null -eq $gitCmd) {
        Write-Warning 'git not found on PATH; skipping repository initialization.'
    } elseif ($PSCmdlet.ShouldProcess($fullTarget, 'Initialize git repository on branch main')) {
        & $gitCmd.Source -C $fullTarget init -b main | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'git init -b main failed; falling back to git init.'
            & $gitCmd.Source -C $fullTarget init | Out-Null
        }
    }
}

Write-Host ''
Write-Host "Project '$Name' scaffolded ($copiedCount template files copied) at: $fullTarget" -ForegroundColor Green

<#
.SYNOPSIS
    Scans the repository (or staged Git changes) for committed secrets and credentials.
.DESCRIPTION
    Uses gitleaks with .gitleaks.toml when installed. Falls back to a built-in
    PowerShell regex scanner (aligned with .gitleaks.toml rules and allowlists)
    if gitleaks is unavailable. Compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/check-secrets.ps1
    ./scripts/check-secrets.ps1 -Staged
    ./scripts/check-secrets.ps1 -Path ./src -FailOnMissingGitleaks
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$Path = (Split-Path -Parent $PSScriptRoot),

    [Parameter()]
    [string]$ConfigPath = '',

    [Parameter()]
    [switch]$Staged,

    [Parameter()]
    [switch]$FailOnMissingGitleaks
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$resolvedPath = (Resolve-Path -LiteralPath $Path).Path
if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
    $ConfigPath = Join-Path -Path $resolvedPath -ChildPath '.gitleaks.toml'
}

$gitleaksCmd = Get-Command -Name 'gitleaks' -ErrorAction SilentlyContinue
if ($null -ne $gitleaksCmd) {
    $gitleaksArgs = @()
    if ($Staged) {
        $gitleaksArgs += @('protect', '--staged', '--source', $resolvedPath, '--redact', '--no-banner')
    } else {
        $gitleaksArgs += @('detect', '--source', $resolvedPath, '--redact', '--no-banner')
    }
    if (Test-Path -LiteralPath $ConfigPath -PathType Leaf) {
        $gitleaksArgs += @('--config', (Resolve-Path -LiteralPath $ConfigPath).Path)
    }

    Write-Host "Running gitleaks ($($gitleaksArgs -join ' '))..."
    & $gitleaksCmd.Source @gitleaksArgs
    $exitCode = $LASTEXITCODE
    if ($exitCode -eq 0) {
        Write-Host 'Secret scan PASSED (0 leaks detected by gitleaks).' -ForegroundColor Green
    } else {
        Write-Host "Secret scan FAILED (gitleaks exited with code $exitCode)." -ForegroundColor Red
    }
    exit $exitCode
}

if ($FailOnMissingGitleaks) {
    Write-Error 'gitleaks is required but was not found on PATH. Install from https://github.com/gitleaks/gitleaks'
    exit 1
}

Write-Warning 'gitleaks not found on PATH; running native regex fallback scanner (install gitleaks for full entropy/history scanning).'

$ignoredDirs = @('.git', 'node_modules', 'vendor', 'dist', 'build', '.next', 'coverage', '.turbo', '.cache')
$textExts = @(
    '.md', '.txt', '.json', '.code-workspace', '.code-snippets', '.yml', '.yaml', '.toml',
    '.js', '.mjs', '.cjs', '.ts', '.tsx', '.jsx', '.php', '.sql', '.env', '.ini', '.conf',
    '.ps1', '.psm1', '.sh', '.bash', '.xml', '.html', '.css', '.scss', '.Dockerfile'
)

$allowlistPathPatterns = @(
    '\.env\.example$',
    '\.env\..*\.example$',
    '(^|[/\\])\.gitleaks\.toml$',
    '(^|[/\\])\.ai[/\\]security[/\\]secrets\.md$',
    '(^|[/\\])scripts[/\\]validate-repo\.mjs$',
    '(^|[/\\])scripts[/\\]validate-repo\.ps1$',
    '(^|[/\\])scripts[/\\]check-secrets\.ps1$'
)

$allowlistLinePatterns = @(
    '(?i)CHANGE_ME',
    '(?i)REPLACE_WITH_',
    'YOUR_[A-Z0-9_]+',
    '(?i)example\.com',
    '<[^>]+>',
    '\$\{[A-Z0-9_]+\}'
)

$rules = @(
    @{ Id = 'private-key'; Pattern = '-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----'; Desc = 'Private key material' },
    @{ Id = 'aws-access-key'; Pattern = '\b(?:AKIA|ASIA)[0-9A-Z]{16}\b'; Desc = 'AWS Access Key ID' },
    @{ Id = 'github-token'; Pattern = '\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36,}\b'; Desc = 'GitHub token' },
    @{ Id = 'github-fine-grained-token'; Pattern = '\bgithub_pat_[A-Za-z0-9_]{22,}\b'; Desc = 'GitHub fine-grained PAT' },
    @{ Id = 'slack-token'; Pattern = '\bxox[baprs]-[0-9A-Za-z-]{10,}\b'; Desc = 'Slack token' },
    @{ Id = 'stripe-live-key'; Pattern = '\b(?:sk|rk)_live_[0-9A-Za-z]{20,}\b'; Desc = 'Stripe live key' },
    @{ Id = 'generic-env-secret'; Pattern = '(?i)(api_key|apikey|secret_key|private_key|access_token|auth_token|db_password|jwt_secret)\s*[:=]\s*["'']([A-Za-z0-9+/=_\-]{20,})["'']'; Desc = 'Generic secret assignment' },
    @{ Id = 'postgres-uri'; Pattern = 'postgres(ql)?:\/\/[^:\s]+:[^@\s<>{}$]+@[^/\s]+\/[^\s"'']+'; Desc = 'PostgreSQL URI with embedded password' },
    @{ Id = 'mysql-uri'; Pattern = 'mysql:\/\/[^:\s]+:[^@\s<>{}$]+@[^/\s]+\/[^\s"'']+'; Desc = 'MySQL URI with embedded password' },
    @{ Id = 'mongodb-uri'; Pattern = 'mongodb(\+srv)?:\/\/[^:\s]+:[^@\s<>{}$]+@[^\s"'']+'; Desc = 'MongoDB URI with embedded password' }
)

$targetFiles = New-Object System.Collections.Generic.List[string]
if ($Staged) {
    $gitCmd = Get-Command -Name 'git' -ErrorAction SilentlyContinue
    if ($null -eq $gitCmd) {
        Write-Error 'git is required when using -Staged.'
        exit 1
    }
    $stagedOutput = & $gitCmd.Source -C $resolvedPath diff --cached --name-only --diff-filter=ACMR
    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Failed to list staged files from git.'
        exit 1
    }
    foreach ($rel in $stagedOutput) {
        if (-not [string]::IsNullOrWhiteSpace($rel)) {
            $full = Join-Path -Path $resolvedPath -ChildPath ($rel.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
            if (Test-Path -LiteralPath $full -PathType Leaf) {
                $targetFiles.Add($full)
            }
        }
    }
} else {
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($resolvedPath)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($entry in (Get-ChildItem -LiteralPath $dir -Force)) {
            if ($entry.PSIsContainer) {
                if ($ignoredDirs -notcontains $entry.Name) {
                    $stack.Push($entry.FullName)
                }
            } elseif ($entry.Length -le 2MB) {
                $ext = $entry.Extension.ToLowerInvariant()
                if ($textExts -contains $ext -or $entry.Name -match '^(\.env|Dockerfile)') {
                    $targetFiles.Add($entry.FullName)
                }
            }
        }
    }
}

$findings = New-Object System.Collections.Generic.List[string]
foreach ($filePath in $targetFiles) {
    $relPath = $filePath.Substring($resolvedPath.Length).TrimStart('\', '/').Replace('\', '/')
    $isAllowlistedPath = $false
    foreach ($ap in $allowlistPathPatterns) {
        if ($relPath -match $ap) { $isAllowlistedPath = $true; break }
    }
    if ($isAllowlistedPath) { continue }

    $lines = [System.IO.File]::ReadAllLines($filePath, [System.Text.Encoding]::UTF8)
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]
        $skip = $false
        foreach ($rp in $allowlistLinePatterns) {
            if ($line -match $rp) { $skip = $true; break }
        }
        if ($skip) { continue }

        foreach ($rule in $rules) {
            if ($line -match $rule.Pattern) {
                $findings.Add("[$($rule.Id)] ${relPath}:$($i + 1) - $($rule.Desc)")
            }
        }
    }
}

Write-Host "Scanned $($targetFiles.Count) file(s) with fallback regex rules."
if ($findings.Count -gt 0) {
    Write-Host "Secret scan FAILED with $($findings.Count) potential finding(s) (values redacted):" -ForegroundColor Red
    foreach ($f in $findings) {
        Write-Host "  - $f" -ForegroundColor Red
    }
    exit 1
}

Write-Host 'Secret scan PASSED (0 potential secrets detected).' -ForegroundColor Green
exit 0

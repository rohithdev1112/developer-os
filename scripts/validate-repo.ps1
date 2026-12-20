<#
.SYNOPSIS
    Validates Enterprise Developer OS repository integrity.
.DESCRIPTION
    Invokes scripts/validate-repo.mjs via Node.js when available, and falls back
    to a native PowerShell validator (compatible with Windows PowerShell 5.1 and 7+)
    if Node.js is not installed.
.EXAMPLE
    pwsh -File ./scripts/validate-repo.ps1
    ./scripts/validate-repo.ps1 -Links
    ./scripts/validate-repo.ps1 -JsonOnly
    ./scripts/validate-repo.ps1 -MinBytes 200
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$Root = (Split-Path -Parent $PSScriptRoot),

    [Parameter()]
    [ValidateRange(0, 1000000)]
    [int]$MinBytes = 200,

    [Parameter()]
    [switch]$JsonOnly,

    [Parameter()]
    [switch]$Links,

    [Parameter()]
    [switch]$NoLinks,

    [Parameter()]
    [switch]$NoSecrets
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$resolvedRoot = (Resolve-Path -LiteralPath $Root).Path
$nodeValidator = Join-Path -Path $PSScriptRoot -ChildPath 'validate-repo.mjs'
$nodeCmd = Get-Command -Name 'node' -ErrorAction SilentlyContinue

if ($null -ne $nodeCmd -and (Test-Path -LiteralPath $nodeValidator -PathType Leaf)) {
    $nodeArgs = @($nodeValidator, '--root', $resolvedRoot, '--min-bytes', $MinBytes.ToString())
    if ($JsonOnly) { $nodeArgs += '--json' }
    if ($Links) { $nodeArgs += '--links' }
    if ($NoLinks) { $nodeArgs += '--no-links' }
    if ($NoSecrets) { $nodeArgs += '--no-secrets' }

    & $nodeCmd.Source @nodeArgs
    exit $LASTEXITCODE
}

Write-Warning 'Node.js not found (or validate-repo.mjs missing); running native PowerShell fallback validator.'

$ignoredDirs = @('.git', 'node_modules', 'vendor', 'dist', 'build', '.next', 'coverage', '.turbo', '.cache')
$jsonExts = @('.json', '.code-workspace', '.code-snippets')
$yamlExts = @('.yml', '.yaml')
$scriptExts = @('.ps1', '.psm1', '.sh', '.bash', '.mjs', '.cjs', '.js')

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
    '(?i)EXAMPLE',
    '(?i)example\.com',
    '(?i)placeholder',
    '<[^>]+>',
    '\$\{[A-Z0-9_]+\}',
    '\$[A-Z_][A-Z0-9_]*'
)

$secretRules = @(
    @{ Id = 'private-key'; Pattern = '-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----'; Desc = 'Private key header detected' },
    @{ Id = 'aws-access-key'; Pattern = '\b(?:AKIA|ASIA)[0-9A-Z]{16}\b'; Desc = 'AWS access key ID detected' },
    @{ Id = 'github-token'; Pattern = '\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36,}\b'; Desc = 'GitHub token detected' },
    @{ Id = 'github-fine-grained-token'; Pattern = '\bgithub_pat_[A-Za-z0-9_]{22,}\b'; Desc = 'GitHub fine-grained PAT detected' },
    @{ Id = 'slack-token'; Pattern = '\bxox[baprs]-[0-9A-Za-z-]{10,}\b'; Desc = 'Slack token detected' },
    @{ Id = 'stripe-live-key'; Pattern = '\b(?:sk|rk)_live_[0-9A-Za-z]{20,}\b'; Desc = 'Stripe live key detected' }
)

$runFiltered = $JsonOnly.IsPresent -or $Links.IsPresent
$checkJson = if ($runFiltered) { $JsonOnly.IsPresent } else { $true }
$checkLinks = if ($runFiltered) { $Links.IsPresent } else { -not $NoLinks.IsPresent }
$checkMdSize = -not $runFiltered
$checkSecrets = (-not $runFiltered) -and (-not $NoSecrets.IsPresent)

$files = New-Object System.Collections.Generic.List[System.IO.FileInfo]
$stack = New-Object System.Collections.Generic.Stack[string]
$stack.Push($resolvedRoot)

while ($stack.Count -gt 0) {
    $currentDir = $stack.Pop()
    foreach ($entry in (Get-ChildItem -LiteralPath $currentDir -Force)) {
        if ($entry.PSIsContainer) {
            if ($ignoredDirs -notcontains $entry.Name) {
                $stack.Push($entry.FullName)
            }
        } else {
            $files.Add($entry)
        }
    }
}

$mdCount = 0
$jsonCount = 0
$yamlCount = 0
$scriptCount = 0
[int64]$totalBytes = 0
$errors = New-Object System.Collections.Generic.List[string]

foreach ($file in ($files | Sort-Object -Property FullName)) {
    $relPath = $file.FullName.Substring($resolvedRoot.Length).TrimStart('\', '/').Replace('\', '/')
    $ext = $file.Extension.ToLowerInvariant()
    $totalBytes += $file.Length

    $isMd = $ext -eq '.md'
    $isJson = $jsonExts -contains $ext
    $isYaml = $yamlExts -contains $ext
    $isScript = $scriptExts -contains $ext

    if ($isMd) { $mdCount++ }
    if ($isJson) { $jsonCount++ }
    if ($isYaml) { $yamlCount++ }
    if ($isScript) { $scriptCount++ }

    if ($checkJson -and $isJson) {
        try {
            $raw = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
            $null = $raw | ConvertFrom-Json
        } catch {
            $errors.Add("[JSON] ${relPath}: $($_.Exception.Message)")
        }
    }

    if ($checkMdSize -and $isMd -and $file.Length -lt $MinBytes) {
        $errors.Add("[MD-STUB] ${relPath}: $($file.Length) bytes (minimum required: $MinBytes bytes)")
    }

    if ($checkLinks -and $isMd) {
        $lines = [System.IO.File]::ReadAllLines($file.FullName, [System.Text.Encoding]::UTF8)
        $inFence = $false
        $fenceToken = ''
        for ($idx = 0; $idx -lt $lines.Length; $idx++) {
            $line = $lines[$idx]
            if (-not $inFence -and $line -match '^\s{0,3}(`{3,}|~{3,})') {
                $inFence = $true
                $fenceToken = $matches[1].Substring(0, 1) * $matches[1].Length
                continue
            }
            if ($inFence) {
                if ($line -match ('^\s{0,3}' + [regex]::Escape($fenceToken) + '+\s*$')) {
                    $inFence = $false
                    $fenceToken = ''
                }
                continue
            }

            $cleanLine = [regex]::Replace($line, '`[^`]*`', '')
            $linkMatches = [regex]::Matches($cleanLine, '!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)')
            foreach ($m in $linkMatches) {
                $target = $m.Groups[1].Value.Trim()
                if (-not $target -or $target.StartsWith('#') -or $target -match '^(?i)(https?|mailto|tel|ftp|data|file|conversation|vscode):' -or $target -match '[<>{}]') {
                    continue
                }
                $withoutAnchor = ($target -split '#')[0]
                $withoutQuery = ($withoutAnchor -split '\?')[0]
                if (-not $withoutQuery) { continue }
                $decoded = [System.Uri]::UnescapeDataString($withoutQuery)
                if ($decoded.StartsWith('/')) {
                    $candidate = Join-Path -Path $resolvedRoot -ChildPath ($decoded.TrimStart('/').Replace('/', [System.IO.Path]::DirectorySeparatorChar))
                } else {
                    $candidate = Join-Path -Path $file.DirectoryName -ChildPath ($decoded.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
                }
                if (-not (Test-Path -LiteralPath $candidate)) {
                    $errors.Add("[LINK] ${relPath}:$($idx + 1): broken relative link `"$target`"")
                }
            }
        }
    }

    if ($checkSecrets -and $file.Length -le 2MB -and ($ext -in @('.md', '.json', '.yml', '.yaml', '.toml', '.ts', '.tsx', '.js', '.mjs', '.cjs', '.php', '.sql', '.ps1', '.sh', '.env', '.txt', '.conf'))) {
        $isAllowedPath = $false
        foreach ($p in $allowlistPathPatterns) {
            if ($relPath -match $p) { $isAllowedPath = $true; break }
        }
        if (-not $isAllowedPath) {
            $lines = [System.IO.File]::ReadAllLines($file.FullName, [System.Text.Encoding]::UTF8)
            for ($idx = 0; $idx -lt $lines.Length; $idx++) {
                $line = $lines[$idx]
                $skipLine = $false
                foreach ($ap in $allowlistLinePatterns) {
                    if ($line -match $ap) { $skipLine = $true; break }
                }
                if ($skipLine) { continue }
                foreach ($rule in $secretRules) {
                    if ($line -match $rule.Pattern) {
                        $errors.Add("[SECRET:$($rule.Id)] ${relPath}:$($idx + 1): $($rule.Desc)")
                    }
                }
            }
        }
    }
}

Write-Host '=== Enterprise Developer OS Validation Summary (PowerShell fallback) ==='
Write-Host "Root:       $resolvedRoot"
Write-Host "Files:      $($files.Count)"
Write-Host "Markdown:   $mdCount"
Write-Host "JSON:       $jsonCount"
Write-Host "YAML:       $yamlCount"
Write-Host "Scripts:    $scriptCount"
Write-Host "Total Size: $totalBytes bytes"
Write-Host "Checks:     mdSize=$checkMdSize json=$checkJson links=$checkLinks secrets=$checkSecrets"
Write-Host ''

if ($errors.Count -gt 0) {
    Write-Host "Validation FAILED with $($errors.Count) issue(s):" -ForegroundColor Red
    foreach ($err in $errors) {
        Write-Host "  - $err" -ForegroundColor Red
    }
    exit 1
}

Write-Host 'Validation PASSED with 0 issues.' -ForegroundColor Green
exit 0

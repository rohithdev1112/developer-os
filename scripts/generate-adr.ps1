<#
.SYNOPSIS
    Generates a numbered Architecture Decision Record (ADR) Markdown file.
.DESCRIPTION
    Creates the next sequential ADR (e.g., 0001-use-postgresql-rls.md) using the
    Enterprise Developer OS ADR structure. Safe by default with -WhatIf support.
    Compatible with Windows PowerShell 5.1 and 7+.
.EXAMPLE
    ./scripts/generate-adr.ps1 -Title "Use PostgreSQL Row-Level Security"
    ./scripts/generate-adr.ps1 -Title "Adopt Outbox Pattern for Billing Events" -Status Accepted -Deciders "Platform Team"
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Title,

    [Parameter()]
    [ValidateSet('Proposed', 'Accepted', 'Deprecated', 'Superseded')]
    [string]$Status = 'Proposed',

    [Parameter()]
    [string]$Deciders = 'Engineering Lead, Security Owner',

    [Parameter()]
    [string]$OutputDir = '',

    [Parameter()]
    [string]$Supersedes = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path -Path (Join-Path -Path $repoRoot -ChildPath 'architecture') -ChildPath 'adr'
}

function ConvertTo-Slug {
    param([Parameter(Mandatory = $true)][string]$Text)
    $slug = $Text.ToLowerInvariant()
    $slug = [regex]::Replace($slug, '[^a-z0-9\s-]', '')
    $slug = [regex]::Replace($slug, '[\s_-]+', '-')
    $slug = $slug.Trim('-')
    if ([string]::IsNullOrWhiteSpace($slug)) {
        throw "Title '$Text' produced an empty slug. Provide alphanumeric characters."
    }
    return $slug
}

$nextNumber = 1
if (Test-Path -LiteralPath $OutputDir -PathType Container) {
    $existingAdrs = Get-ChildItem -LiteralPath $OutputDir -Filter '*.md' -File
    foreach ($file in $existingAdrs) {
        if ($file.Name -match '^(\d{4})-') {
            $num = [int]$matches[1]
            if ($num -ge $nextNumber) {
                $nextNumber = $num + 1
            }
        }
    }
}

$paddedNumber = $nextNumber.ToString('0000')
$slug = ConvertTo-Slug -Text $Title
$fileName = "$paddedNumber-$slug.md"
$targetPath = Join-Path -Path $OutputDir -ChildPath $fileName
$today = (Get-Date).ToString('yyyy-MM-dd')

if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
    throw "Refusing to overwrite existing ADR: $targetPath"
}

$supersedesLine = if ([string]::IsNullOrWhiteSpace($Supersedes)) { 'None' } else { $Supersedes }

$content = @"
# ADR-${paddedNumber}: $Title

- **Status:** $Status
- **Date:** $today
- **Deciders:** $Deciders
- **Supersedes:** $supersedesLine

---

## 1. Context & Problem Statement

Describe the technical, business, security, or operational problem motivating this decision. Include concrete constraints (latency, compliance, multi-tenancy, cost, team skills).

## 2. Decision Drivers

- Security & compliance requirements (OWASP ASVS L2, tenant isolation, auditability)
- Reliability, maintainability, and operational simplicity
- Performance & scalability targets
- Migration cost and reversibility

## 3. Considered Options

### Option A: <Option Name>
- **Pros:**
- **Cons:**
- **Security / Risk Notes:**

### Option B: <Option Name>
- **Pros:**
- **Cons:**
- **Security / Risk Notes:**

## 4. Decision

State the chosen option clearly and explain why it best satisfies the decision drivers.

## 5. Consequences

### Positive
-

### Negative / Trade-offs
-

### Follow-Up Actions
- [ ] Update affected documentation / diagrams
- [ ] Add automated tests or policy checks
- [ ] Schedule post-rollout review

## 6. Security, Data & Migration Impact

- **Authentication / Authorization:**
- **Tenant Isolation / PII:**
- **Database / Schema Changes:**
- **Rollback Strategy:**

## 7. Verification Plan

Specify the exact metrics, tests, and runbook checks required to validate this decision in staging and production.

## 8. References

- Related ADRs:
- Related rules/docs:
"@

if ($PSCmdlet.ShouldProcess($targetPath, "Create ADR-$paddedNumber")) {
    if (-not (Test-Path -LiteralPath $OutputDir -PathType Container)) {
        $null = New-Item -ItemType Directory -Path $OutputDir -Force
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $lfContent = ($content -replace "`r`n", "`n") + "`n"
    [System.IO.File]::WriteAllText($targetPath, $lfContent, $utf8NoBom)
    Write-Host "Created ADR: $targetPath" -ForegroundColor Green
}

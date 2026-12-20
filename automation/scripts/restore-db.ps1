<#
.SYNOPSIS
    Restores a database backup after verifying its SHA-256 checksum and confirmation gate.
.DESCRIPTION
    Supports postgres (pg_restore), mysql (mysql), and mongo (mongorestore).
    Enforces two mandatory safety gates:
      1. SHA-256 checksum verification against <BackupFile>.sha256 (or -ChecksumFile).
      2. Explicit -ConfirmRestore switch before mutating any database.
    Reads connection settings and credentials strictly from environment variables.
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/restore-db.ps1 -Engine postgres -BackupFile ./backups/postgres-20260101T000000Z.dump -WhatIf
    ./automation/scripts/restore-db.ps1 -Engine postgres -BackupFile ./backups/postgres-20260101T000000Z.dump -ConfirmRestore
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('postgres', 'mysql', 'mongo')]
    [string]$Engine,

    [Parameter(Mandatory = $true)]
    [string]$BackupFile,

    [Parameter()]
    [string]$ChecksumFile = '',

    [Parameter()]
    [switch]$ConfirmRestore
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-EnvValue {
    param([Parameter(Mandatory = $true)][string]$Name)
    $value = [System.Environment]::GetEnvironmentVariable($Name)
    if ($null -eq $value) { return '' }
    return $value
}

if ([string]::IsNullOrWhiteSpace($BackupFile) -or -not (Test-Path -LiteralPath $BackupFile -PathType Leaf)) {
    Write-Error "Backup file not found: $BackupFile"
    exit 2
}

$resolvedBackup = (Resolve-Path -LiteralPath $BackupFile).Path
if ([string]::IsNullOrWhiteSpace($ChecksumFile)) {
    $ChecksumFile = "${resolvedBackup}.sha256"
}

if (-not (Test-Path -LiteralPath $ChecksumFile -PathType Leaf)) {
    Write-Error "Checksum file not found: $ChecksumFile. Refusing to restore unverified backup."
    exit 1
}

$rawChecksumLine = (Get-Content -LiteralPath $ChecksumFile -TotalCount 1).Trim()
if ($rawChecksumLine -notmatch '^([0-9a-fA-F]{64})\s+') {
    Write-Error "Invalid SHA-256 checksum format in: $ChecksumFile"
    exit 1
}
$expectedHash = $matches[1].ToLowerInvariant()
$actualHash = (Get-FileHash -LiteralPath $resolvedBackup -Algorithm SHA256).Hash.ToLowerInvariant()

if ($actualHash -ne $expectedHash) {
    Write-Error "SHA-256 checksum MISMATCH for $resolvedBackup! Expected $expectedHash, got $actualHash."
    exit 1
}

Write-Host "Checksum VERIFIED (SHA-256: $actualHash)." -ForegroundColor Green
Write-Host "Engine:      $Engine"
Write-Host "Backup file: $resolvedBackup"

if (-not $ConfirmRestore) {
    if ($WhatIfPreference) {
        Write-Host '[WhatIf] Checksum verified. Would require -ConfirmRestore to execute actual restore.'
        exit 0
    }
    Write-Error 'Refusing to restore without explicit -ConfirmRestore switch.'
    exit 2
}

if (-not $PSCmdlet.ShouldProcess($resolvedBackup, "Restore $Engine database from verified backup")) {
    Write-Host "[WhatIf] Would restore $Engine database from $resolvedBackup."
    exit 0
}

switch ($Engine) {
    'postgres' {
        $toolCmd = Get-Command -Name 'pg_restore' -ErrorAction SilentlyContinue
        if ($null -eq $toolCmd) {
            Write-Error 'pg_restore not found on PATH.'
            exit 1
        }
        $pgEnvKeys = @('PGHOST', 'PGPORT', 'PGUSER', 'PGPASSWORD', 'PGDATABASE')
        $savedPgEnv = @{}
        $dbUrl = Get-EnvValue -Name 'DATABASE_URL'
        $argsList = @('--clean', '--if-exists', '--no-owner', '--no-privileges')
        try {
            if (-not [string]::IsNullOrWhiteSpace($dbUrl)) {
                $uri = [System.Uri]$dbUrl
                if ($uri.Scheme -notin @('postgres', 'postgresql')) {
                    Write-Error "Unsupported DATABASE_URL scheme '$($uri.Scheme)'."
                    exit 2
                }
                foreach ($k in $pgEnvKeys) {
                    $savedPgEnv[$k] = [System.Environment]::GetEnvironmentVariable($k, 'Process')
                }
                if (-not [string]::IsNullOrWhiteSpace($uri.Host)) { [System.Environment]::SetEnvironmentVariable('PGHOST', $uri.Host, 'Process') }
                if ($uri.Port -gt 0) { [System.Environment]::SetEnvironmentVariable('PGPORT', [string]$uri.Port, 'Process') }
                $dbName = $uri.AbsolutePath.TrimStart('/')
                if (-not [string]::IsNullOrWhiteSpace($dbName)) { [System.Environment]::SetEnvironmentVariable('PGDATABASE', [System.Uri]::UnescapeDataString($dbName), 'Process') }
                if (-not [string]::IsNullOrWhiteSpace($uri.UserInfo)) {
                    $userParts = $uri.UserInfo.Split(':', 2)
                    [System.Environment]::SetEnvironmentVariable('PGUSER', [System.Uri]::UnescapeDataString($userParts[0]), 'Process')
                    if ($userParts.Length -gt 1) { [System.Environment]::SetEnvironmentVariable('PGPASSWORD', [System.Uri]::UnescapeDataString($userParts[1]), 'Process') }
                }
                $argsList += @('--dbname', [System.Environment]::GetEnvironmentVariable('PGDATABASE', 'Process'), $resolvedBackup)
            } else {
                $pgHost = Get-EnvValue -Name 'PGHOST'
                $pgPort = Get-EnvValue -Name 'PGPORT'
                $pgUser = Get-EnvValue -Name 'PGUSER'
                $pgDb = Get-EnvValue -Name 'PGDATABASE'
                if (-not [string]::IsNullOrWhiteSpace($pgHost)) { $argsList += @('-h', $pgHost) }
                if (-not [string]::IsNullOrWhiteSpace($pgPort)) { $argsList += @('-p', $pgPort) }
                if (-not [string]::IsNullOrWhiteSpace($pgUser)) { $argsList += @('-U', $pgUser) }
                if (-not [string]::IsNullOrWhiteSpace($pgDb)) { $argsList += @('-d', $pgDb) }
                $argsList += $resolvedBackup
            }
            & $toolCmd.Source @argsList
            if ($LASTEXITCODE -ne 0) {
                Write-Error "pg_restore failed with exit code $LASTEXITCODE."
                exit $LASTEXITCODE
            }
        } finally {
            foreach ($k in $savedPgEnv.Keys) {
                [System.Environment]::SetEnvironmentVariable($k, $savedPgEnv[$k], 'Process')
            }
        }
    }
    'mysql' {
        $toolCmd = Get-Command -Name 'mysql' -ErrorAction SilentlyContinue
        if ($null -eq $toolCmd) {
            Write-Error 'mysql client not found on PATH.'
            exit 1
        }
        $mysqlDb = Get-EnvValue -Name 'MYSQL_DATABASE'
        if ([string]::IsNullOrWhiteSpace($mysqlDb)) {
            Write-Error 'MYSQL_DATABASE environment variable is required for mysql restore.'
            exit 2
        }
        $mysqlHost = Get-EnvValue -Name 'MYSQL_HOST'
        $mysqlPort = Get-EnvValue -Name 'MYSQL_PORT'
        $mysqlUser = Get-EnvValue -Name 'MYSQL_USER'
        $argsList = @()
        if (-not [string]::IsNullOrWhiteSpace($mysqlHost)) { $argsList += @("-h$mysqlHost") }
        if (-not [string]::IsNullOrWhiteSpace($mysqlPort)) { $argsList += @("-P$mysqlPort") }
        if (-not [string]::IsNullOrWhiteSpace($mysqlUser)) { $argsList += @("-u$mysqlUser") }
        $argsList += $mysqlDb
        Get-Content -LiteralPath $resolvedBackup -Raw | & $toolCmd.Source @argsList
        if ($LASTEXITCODE -ne 0) {
            Write-Error "mysql restore failed with exit code $LASTEXITCODE."
            exit $LASTEXITCODE
        }
    }
    'mongo' {
        $toolCmd = Get-Command -Name 'mongorestore' -ErrorAction SilentlyContinue
        if ($null -eq $toolCmd) {
            Write-Error 'mongorestore not found on PATH.'
            exit 1
        }
        $mongoUri = Get-EnvValue -Name 'MONGODB_URI'
        if ([string]::IsNullOrWhiteSpace($mongoUri)) {
            Write-Error 'MONGODB_URI environment variable is required for mongo restore.'
            exit 2
        }
        $tempMongoConfig = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("mongorestore-" + [System.Guid]::NewGuid().ToString('N') + '.yml')
        try {
            $escapedUri = $mongoUri.Replace("'", "''")
            [System.IO.File]::WriteAllText($tempMongoConfig, "uri: '$escapedUri'`n", [System.Text.Encoding]::UTF8)
            $argsList = @("--config=$tempMongoConfig", '--gzip', "--archive=$resolvedBackup", '--drop')
            & $toolCmd.Source @argsList
            if ($LASTEXITCODE -ne 0) {
                Write-Error "mongorestore failed with exit code $LASTEXITCODE."
                exit $LASTEXITCODE
            }
        } finally {
            if (Test-Path -LiteralPath $tempMongoConfig -PathType Leaf) {
                Remove-Item -LiteralPath $tempMongoConfig -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

Write-Host "Restore PASSED for $Engine from $resolvedBackup." -ForegroundColor Green
exit 0

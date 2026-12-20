<#
.SYNOPSIS
    Creates a timestamped database backup with a SHA-256 checksum file.
.DESCRIPTION
    Supports postgres (pg_dump), mysql (mysqldump), and mongo (mongodump).
    Reads connection settings and credentials strictly from environment variables
    (NEVER passes passwords on command-line arguments).
    Compatible with Windows PowerShell 5.1 and PowerShell 7+.
.EXAMPLE
    ./automation/scripts/backup-db.ps1 -Engine postgres -OutputDir ./backups -WhatIf
    ./automation/scripts/backup-db.ps1 -Engine mysql -OutputDir ./backups -Prefix billing
    ./automation/scripts/backup-db.ps1 -Engine mongo -OutputDir ./backups
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('postgres', 'mysql', 'mongo')]
    [string]$Engine,

    [Parameter()]
    [string]$OutputDir = './backups',

    [Parameter()]
    [string]$Prefix = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-EnvValue {
    param([Parameter(Mandatory = $true)][string]$Name)
    $value = [System.Environment]::GetEnvironmentVariable($Name)
    if ($null -eq $value) { return '' }
    return $value
}

if ([string]::IsNullOrWhiteSpace($Prefix)) {
    $Prefix = $Engine
}

if ($Prefix -notmatch '^[A-Za-z0-9._-]+$') {
    Write-Error "Invalid -Prefix '$Prefix'. Use only letters, digits, dot, underscore, or hyphen."
    exit 2
}

$timestamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')

$ext = '.dump'
if ($Engine -eq 'mysql') { $ext = '.sql' }
if ($Engine -eq 'mongo') { $ext = '.archive.gz' }

$resolvedOutDir = [System.IO.Path]::GetFullPath($OutputDir)
$backupFileName = "${Prefix}-${timestamp}${ext}"
$backupPath = Join-Path -Path $resolvedOutDir -ChildPath $backupFileName
$checksumPath = "${backupPath}.sha256"

if (-not (Test-Path -LiteralPath $resolvedOutDir -PathType Container)) {
    if ($PSCmdlet.ShouldProcess($resolvedOutDir, 'Create backup directory')) {
        New-Item -ItemType Directory -Path $resolvedOutDir -Force | Out-Null
    }
}

Write-Host "Engine:      $Engine"
Write-Host "Backup file: $backupPath"
Write-Host "Checksum:    $checksumPath"

$toolName = ''
$toolArgs = @()
$tempMongoConfig = ''
$savedPgEnv = @{}
$pgEnvKeys = @('PGHOST', 'PGPORT', 'PGUSER', 'PGPASSWORD', 'PGDATABASE')

function Parse-PostgresUrlToEnv {
    param([Parameter(Mandatory = $true)][string]$Url)
    $uri = [System.Uri]$Url
    if ($uri.Scheme -notin @('postgres', 'postgresql')) {
        throw "Unsupported DATABASE_URL scheme '$($uri.Scheme)'. Expected postgres:// or postgresql://."
    }
    foreach ($k in $pgEnvKeys) {
        $savedPgEnv[$k] = [System.Environment]::GetEnvironmentVariable($k, 'Process')
    }
    if (-not [string]::IsNullOrWhiteSpace($uri.Host)) {
        [System.Environment]::SetEnvironmentVariable('PGHOST', $uri.Host, 'Process')
    }
    if ($uri.Port -gt 0) {
        [System.Environment]::SetEnvironmentVariable('PGPORT', [string]$uri.Port, 'Process')
    }
    $dbName = $uri.AbsolutePath.TrimStart('/')
    if (-not [string]::IsNullOrWhiteSpace($dbName)) {
        [System.Environment]::SetEnvironmentVariable('PGDATABASE', [System.Uri]::UnescapeDataString($dbName), 'Process')
    }
    if (-not [string]::IsNullOrWhiteSpace($uri.UserInfo)) {
        $userParts = $uri.UserInfo.Split(':', 2)
        [System.Environment]::SetEnvironmentVariable('PGUSER', [System.Uri]::UnescapeDataString($userParts[0]), 'Process')
        if ($userParts.Length -gt 1) {
            [System.Environment]::SetEnvironmentVariable('PGPASSWORD', [System.Uri]::UnescapeDataString($userParts[1]), 'Process')
        }
    }
}

function Restore-PostgresEnv {
    foreach ($k in $savedPgEnv.Keys) {
        [System.Environment]::SetEnvironmentVariable($k, $savedPgEnv[$k], 'Process')
    }
}

switch ($Engine) {
    'postgres' {
        $toolName = 'pg_dump'
        $dbUrl = Get-EnvValue -Name 'DATABASE_URL'
        $toolArgs = @('--format=custom', '--no-owner', '--no-privileges', "--file=$backupPath")
        if (-not [string]::IsNullOrWhiteSpace($dbUrl)) {
            Write-Host 'Connection:  using DATABASE_URL parsed into PG* process env vars (never passed on CLI).'
        } else {
            $pgHost = Get-EnvValue -Name 'PGHOST'
            $pgPort = Get-EnvValue -Name 'PGPORT'
            $pgUser = Get-EnvValue -Name 'PGUSER'
            $pgDb = Get-EnvValue -Name 'PGDATABASE'
            if (-not [string]::IsNullOrWhiteSpace($pgHost)) { $toolArgs += @('-h', $pgHost) }
            if (-not [string]::IsNullOrWhiteSpace($pgPort)) { $toolArgs += @('-p', $pgPort) }
            if (-not [string]::IsNullOrWhiteSpace($pgUser)) { $toolArgs += @('-U', $pgUser) }
            if (-not [string]::IsNullOrWhiteSpace($pgDb)) { $toolArgs += @('-d', $pgDb) }
            Write-Host 'Connection:  using PG* environment variables (PGPASSWORD inherited if set).'
        }
    }
    'mysql' {
        $toolName = 'mysqldump'
        $mysqlHost = Get-EnvValue -Name 'MYSQL_HOST'
        $mysqlPort = Get-EnvValue -Name 'MYSQL_PORT'
        $mysqlUser = Get-EnvValue -Name 'MYSQL_USER'
        $mysqlDb = Get-EnvValue -Name 'MYSQL_DATABASE'
        if ([string]::IsNullOrWhiteSpace($mysqlDb)) {
            Write-Error 'MYSQL_DATABASE environment variable is required for mysql backups.'
            exit 2
        }
        $toolArgs = @('--single-transaction', '--routines', '--triggers', "--result-file=$backupPath")
        if (-not [string]::IsNullOrWhiteSpace($mysqlHost)) { $toolArgs += @("-h$mysqlHost") }
        if (-not [string]::IsNullOrWhiteSpace($mysqlPort)) { $toolArgs += @("-P$mysqlPort") }
        if (-not [string]::IsNullOrWhiteSpace($mysqlUser)) { $toolArgs += @("-u$mysqlUser") }
        $toolArgs += $mysqlDb
        Write-Host 'Connection:  using MYSQL_* environment variables (MYSQL_PWD inherited if set; never on CLI).'
    }
    'mongo' {
        $toolName = 'mongodump'
        $mongoUri = Get-EnvValue -Name 'MONGODB_URI'
        $mongoDb = Get-EnvValue -Name 'MONGO_DATABASE'
        if ([string]::IsNullOrWhiteSpace($mongoUri)) {
            Write-Error 'MONGODB_URI environment variable is required for mongo backups.'
            exit 2
        }
        $toolArgs = @('--gzip', "--archive=$backupPath")
        if (-not [string]::IsNullOrWhiteSpace($mongoDb)) {
            $toolArgs += @("--db=$mongoDb")
        }
        Write-Host 'Connection:  using MONGODB_URI via ephemeral config file (never passed on CLI).'
    }
}

if (-not $PSCmdlet.ShouldProcess($backupPath, "Run $toolName backup and generate SHA-256 checksum")) {
    Write-Host "[WhatIf] Tool: $toolName (arguments sanitized; passwords never passed on CLI)."
    exit 0
}

$toolCmd = Get-Command -Name $toolName -ErrorAction SilentlyContinue
if ($null -eq $toolCmd) {
    Write-Error "Required backup binary '$toolName' was not found on PATH."
    exit 1
}

try {
    if ($Engine -eq 'postgres') {
        $dbUrlVal = Get-EnvValue -Name 'DATABASE_URL'
        if (-not [string]::IsNullOrWhiteSpace($dbUrlVal)) {
            Parse-PostgresUrlToEnv -Url $dbUrlVal
        }
        & $toolCmd.Source @toolArgs
    } elseif ($Engine -eq 'mongo') {
        $mongoUriVal = Get-EnvValue -Name 'MONGODB_URI'
        $tempMongoConfig = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("mongodump-" + [System.Guid]::NewGuid().ToString('N') + '.yml')
        $escapedUri = $mongoUriVal.Replace("'", "''")
        [System.IO.File]::WriteAllText($tempMongoConfig, "uri: '$escapedUri'`n", [System.Text.Encoding]::UTF8)
        & $toolCmd.Source "--config=$tempMongoConfig" @toolArgs
    } else {
        & $toolCmd.Source @toolArgs
    }
} finally {
    if ($Engine -eq 'postgres' -and $savedPgEnv.Count -gt 0) {
        Restore-PostgresEnv
    }
    if (-not [string]::IsNullOrWhiteSpace($tempMongoConfig) -and (Test-Path -LiteralPath $tempMongoConfig -PathType Leaf)) {
        Remove-Item -LiteralPath $tempMongoConfig -Force -ErrorAction SilentlyContinue
    }
}

if ($LASTEXITCODE -ne 0) {
    Write-Error "$toolName failed with exit code $LASTEXITCODE."
    exit $LASTEXITCODE
}

if (-not (Test-Path -LiteralPath $backupPath -PathType Leaf)) {
    Write-Error "Expected backup file was not created: $backupPath"
    exit 1
}

$hashObj = Get-FileHash -LiteralPath $backupPath -Algorithm SHA256
$hashHex = $hashObj.Hash.ToLowerInvariant()
$checksumLine = "$hashHex  $backupFileName`n"
[System.IO.File]::WriteAllText($checksumPath, $checksumLine, [System.Text.Encoding]::ASCII)

$sizeBytes = (Get-Item -LiteralPath $backupPath).Length
Write-Host "Backup PASSED: $backupPath ($sizeBytes bytes)" -ForegroundColor Green
Write-Host "SHA-256:       $hashHex"
Write-Host "Checksum file: $checksumPath"
exit 0

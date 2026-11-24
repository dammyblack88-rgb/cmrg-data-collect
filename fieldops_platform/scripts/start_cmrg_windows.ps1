param(
    [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"
$PlatformDir = Split-Path -Parent $PSScriptRoot
Set-Location $PlatformDir

if (-not (Test-Path ".env")) {
    Write-Host "No .env exists. Creating one with cryptographically random local secrets."
    $bytes = New-Object byte[] 32
    [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $postgresPassword = ([Convert]::ToHexString($bytes)).ToLowerInvariant()
    [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $secretKey = ([Convert]::ToHexString($bytes)).ToLowerInvariant()
    [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $sessionSecret = ([Convert]::ToHexString($bytes)).ToLowerInvariant()
    [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $backupKey = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')

    $template = Get-Content ".env.example" -Raw
    $template = $template.Replace("REPLACE_WITH_A_64_CHARACTER_RANDOM_HEX_PASSWORD", $postgresPassword)
    $template = $template.Replace("REPLACE_WITH_AT_LEAST_64_RANDOM_CHARACTERS", $secretKey)
    $template = $template.Replace("REPLACE_WITH_A_SEPARATE_ONE_TIME_BOOTSTRAP_SECRET", $sessionSecret)
    $template = $template.Replace("REPLACE_WITH_URLSAFE_BASE64_32_BYTE_KEY", $backupKey)
    Set-Content -Path ".env" -Value $template -Encoding ASCII
}

python scripts/validate_env.py
if ($LASTEXITCODE -ne 0) {
    throw "Environment validation failed. Edit .env and replace every CMRG-approved placeholder."
}

docker info *> $null
if ($LASTEXITCODE -ne 0) {
    throw "Docker Desktop/Linux engine is unavailable. Start Docker Desktop and retry."
}

if ($SkipBuild) {
    docker compose --env-file .env up -d
} else {
    docker compose --env-file .env up -d --build
}

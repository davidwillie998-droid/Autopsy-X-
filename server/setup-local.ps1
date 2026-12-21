$ErrorActionPreference = 'Stop'

$serverDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$envPath = Join-Path $serverDir '.env'
$examplePath = Join-Path $serverDir '.env.example'

if (-not (Test-Path $envPath)) { Copy-Item $examplePath $envPath }
$envText = Get-Content -Raw -Path $envPath
function Set-EnvValue([string]$Text, [string]$Name, [string]$Value) {
    $pattern = "(?m)^$([regex]::Escape($Name))=.*$"
    $replacement = "$Name=$Value"
    if ([regex]::IsMatch($Text, $pattern)) {
        return [regex]::Replace($Text, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($match) $replacement })
    }
    return $Text.TrimEnd() + [Environment]::NewLine + $replacement + [Environment]::NewLine
}

$existingKey = [regex]::Match($envText, '(?m)^BRIDGE_KEY=(.*)$')
$bridgeKey = if ($existingKey.Success) { $existingKey.Groups[1].Value.Trim() } else { '' }
if ($bridgeKey.Length -lt 32) {
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $bridgeKey = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

$envText = Set-EnvValue $envText 'LOCAL_ONLY_MODE' 'true'
$envText = Set-EnvValue $envText 'HOST' '127.0.0.1'
$envText = Set-EnvValue $envText 'PORT' '8787'
$envText = Set-EnvValue $envText 'ANTHROPIC_API_KEY' ''
$envText = Set-EnvValue $envText 'BRIDGE_KEY' $bridgeKey
Set-Content -Path $envPath -Value $envText -Encoding ascii

Write-Host ''
Write-Host 'AUTOPSY X local-only configuration created.' -ForegroundColor Green
Write-Host 'External Anthropic analysis is disabled. No API key is required.'
Write-Host 'Dashboard: http://127.0.0.1:8787'
Write-Host 'Use this same BRIDGE_KEY in the dashboard and EA input InpMacroBridgeKey:'
Write-Host $bridgeKey -ForegroundColor Yellow
Write-Host ''
Write-Host 'Keep server/.env private. Never commit or share it.'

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

function New-LocalSecret {
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

$existingKey = [regex]::Match($envText, '(?m)^BRIDGE_KEY=(.*)

$envText = Set-EnvValue $envText 'LOCAL_ONLY_MODE' 'true'
$envText = Set-EnvValue $envText 'HOST' '127.0.0.1'
$envText = Set-EnvValue $envText 'PORT' '8787'
$envText = Set-EnvValue $envText 'ANTHROPIC_API_KEY' ''
$envText = Set-EnvValue $envText 'BRIDGE_KEY' $bridgeKey
$envText = Set-EnvValue $envText 'RISK_COORDINATOR_KEY' $riskKey
$envText = Set-EnvValue $envText 'RISK_LEDGER_PATH' $ledgerPath
Set-Content -Path $envPath -Value $envText -Encoding ascii

Write-Host ''
Write-Host 'AUTOPSY X local-only configuration created.' -ForegroundColor Green
Write-Host 'External Anthropic analysis is disabled. No API key is required.'
Write-Host 'Dashboard: http://127.0.0.1:8787'
Write-Host 'BRIDGE_KEY, use in the dashboard and EA input InpMacroBridgeKey:'
Write-Host $bridgeKey -ForegroundColor Yellow
Write-Host 'RISK_COORDINATOR_KEY, use in EA input InpRiskCoordinatorKey:'
Write-Host $riskKey -ForegroundColor Yellow
Write-Host 'RISK_LEDGER_PATH:'
Write-Host $ledgerPath
Write-Host 'RISK_LEDGER_PERSISTENCE_ACK is intentionally NOT enabled.'
Write-Host 'Verify the C: drive is persistent across VPS restarts, then set RISK_LEDGER_PERSISTENCE_ACK=CONFIRMED in .env.'
Write-Host ''
Write-Host 'Keep server/.env private. Never commit or share it.'
)
$bridgeKey = if ($existingKey.Success) { $existingKey.Groups[1].Value.Trim() } else { '' }
if ($bridgeKey.Length -lt 32) { $bridgeKey = New-LocalSecret }

$existingRiskKey = [regex]::Match($envText, '(?m)^RISK_COORDINATOR_KEY=(.*)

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
)
$riskKey = if ($existingRiskKey.Success) { $existingRiskKey.Groups[1].Value.Trim() } else { '' }
if ($riskKey.Length -lt 32) { $riskKey = New-LocalSecret }

$existingLedgerPath = [regex]::Match($envText, '(?m)^RISK_LEDGER_PATH=(.*)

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
)
$ledgerPath = if ($existingLedgerPath.Success) { $existingLedgerPath.Groups[1].Value.Trim() } else { '' }
if ([string]::IsNullOrWhiteSpace($ledgerPath)) {
    $ledgerPath = 'C:/ProgramData/AUTOPSYX/data/flipdemon-risk.sqlite'
}
$ledgerDirectory = Split-Path -Parent $ledgerPath
if (-not (Test-Path $ledgerDirectory)) { New-Item -ItemType Directory -Path $ledgerDirectory -Force | Out-Null }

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

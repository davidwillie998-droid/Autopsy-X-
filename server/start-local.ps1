$ErrorActionPreference = 'Stop'
$serverDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$envPath = Join-Path $serverDir '.env'

& (Join-Path $serverDir 'setup-local.ps1')
if (-not (Test-Path $envPath)) { throw 'Local environment file was not created.' }

$nodeVersionText = (& node --version).Trim().TrimStart('v')
if ($LASTEXITCODE -ne 0) { throw 'Node.js is not installed or is not available on PATH.' }
try { $nodeVersion = [version]$nodeVersionText } catch { throw "Could not parse Node.js version: $nodeVersionText" }
if ($nodeVersion -lt [version]'26.15.1') { throw "Node.js 26.15.1 or later is required. Found $nodeVersionText." }

Push-Location $serverDir
try {
    npm ci
    if ($LASTEXITCODE -ne 0) { throw 'npm ci failed.' }
    npm start
    if ($LASTEXITCODE -ne 0) { throw 'AUTOPSY X local bridge stopped with an error.' }
} finally {
    Pop-Location
}

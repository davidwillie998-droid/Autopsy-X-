[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RepositoryRoot,

    [Parameter(Mandatory = $true)]
    [string]$Mql5DataPath,

    [string]$MetaEditorPath,

    [string]$ArtifactPath = (Join-Path $RepositoryRoot "artifacts/native-mt5")
)

$ErrorActionPreference = "Stop"

function Write-Result {
    param([string]$Name, [bool]$Passed, [string]$Detail)
    $status = if ($Passed) { "PASS" } else { "FAIL" }
    Write-Host ("[{0}] {1}: {2}" -f $status, $Name, $Detail)
}

$RepositoryRoot = (Resolve-Path $RepositoryRoot).Path
$Mql5DataPath = [System.IO.Path]::GetFullPath($Mql5DataPath)
$sourceRoot = Join-Path $RepositoryRoot "MQL5"
$expertSource = Join-Path $sourceRoot "Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
$expertTarget = Join-Path $Mql5DataPath "Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"

if (-not (Test-Path $sourceRoot -PathType Container)) {
    throw "Repository MQL5 directory not found: $sourceRoot"
}
if (-not (Test-Path $expertSource -PathType Leaf)) {
    throw "Primary EA source not found: $expertSource"
}
if (-not (Test-Path $Mql5DataPath -PathType Container)) {
    throw "Mql5DataPath must be the existing MQL5 directory inside the terminal data folder: $Mql5DataPath"
}
if (-not $MetaEditorPath) {
    $terminal = Get-ChildItem "C:\Program Files" -Filter "metaeditor64.exe" -Recurse -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (-not $terminal) {
        $terminal = Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Filter "metaeditor64.exe" -Recurse -ErrorAction SilentlyContinue |
            Select-Object -First 1
    }
    if (-not $terminal) {
        throw "MetaEditor not found. Supply -MetaEditorPath with the full path to metaeditor64.exe."
    }
    $MetaEditorPath = $terminal.FullName
}
if (-not (Test-Path $MetaEditorPath -PathType Leaf)) {
    throw "MetaEditor executable not found: $MetaEditorPath"
}

New-Item -ItemType Directory -Path $ArtifactPath -Force | Out-Null
$ArtifactPath = (Resolve-Path $ArtifactPath).Path

Write-Host "Copying the repository MQL5 tree into the selected terminal data folder."
Copy-Item -Path (Join-Path $sourceRoot "*") -Destination $Mql5DataPath -Recurse -Force

$compileTargets = @($expertTarget)
$scriptRoot = Join-Path $Mql5DataPath "Scripts/AutopsyX"
if (Test-Path $scriptRoot -PathType Container) {
    $compileTargets += Get-ChildItem $scriptRoot -Filter "*.mq5" -File |
        Select-Object -ExpandProperty FullName
}

$results = @()
foreach ($source in $compileTargets) {
    $logPath = [System.IO.Path]::ChangeExtension($source, ".log")
    $outputPath = [System.IO.Path]::ChangeExtension($source, ".ex5")
    Remove-Item $logPath -Force -ErrorAction SilentlyContinue
    Remove-Item $outputPath -Force -ErrorAction SilentlyContinue

    $arguments = "/compile:`"$source`" /log"
    $process = Start-Process -FilePath $MetaEditorPath -ArgumentList $arguments -Wait -PassThru
    if (-not (Test-Path $logPath -PathType Leaf)) {
        $alternateLog = "$source.log"
        if (Test-Path $alternateLog -PathType Leaf) {
            $logPath = $alternateLog
        }
    }

    $logText = if (Test-Path $logPath -PathType Leaf) {
        Get-Content $logPath -Raw
    } else {
        ""
    }
    $countMatch = [regex]::Match($logText, "(?i)(\d+)\s+errors?,\s*(\d+)\s+warnings?")
    $hasBinary = Test-Path $outputPath -PathType Leaf
    $hasCounts = $countMatch.Success
    $errors = if ($hasCounts) { [int]$countMatch.Groups[1].Value } else { -1 }
    $warnings = if ($hasCounts) { [int]$countMatch.Groups[2].Value } else { -1 }
    $passed = $hasCounts -and $hasBinary -and $errors -eq 0 -and $warnings -eq 0

    $safeName = [System.IO.Path]::GetFileNameWithoutExtension($source)
    $destinationLog = Join-Path $ArtifactPath ($safeName + ".compile.log")
    if (Test-Path $logPath -PathType Leaf) {
        Copy-Item $logPath $destinationLog -Force
    }
    if ($hasBinary) {
        Copy-Item $outputPath (Join-Path $ArtifactPath ($safeName + ".ex5")) -Force
    }

    $detail = if ($hasCounts) {
        "$errors errors, $warnings warnings; EX5 present=$hasBinary; MetaEditor exit=$($process.ExitCode)"
    } else {
        "Compiler summary missing; EX5 present=$hasBinary; MetaEditor exit=$($process.ExitCode)"
    }
    Write-Result -Name $safeName -Passed $passed -Detail $detail
    $results += [pscustomobject]@{
        Source = $source
        Passed = $passed
        Errors = $errors
        Warnings = $warnings
        Ex5Created = $hasBinary
        MetaEditorExitCode = $process.ExitCode
        Log = $destinationLog
    }
}

$summaryPath = Join-Path $ArtifactPath "native-mt5-build-summary.json"
$results | ConvertTo-Json -Depth 4 | Set-Content -Path $summaryPath -Encoding UTF8
$failed = @($results | Where-Object { -not $_.Passed })
Write-Host ("Native MetaEditor compile targets: {0}; passed: {1}; failed: {2}" -f $results.Count, ($results.Count - $failed.Count), $failed.Count)
Write-Host "Logs and EX5 outputs: $ArtifactPath"

if ($failed.Count -gt 0) {
    exit 1
}
exit 0

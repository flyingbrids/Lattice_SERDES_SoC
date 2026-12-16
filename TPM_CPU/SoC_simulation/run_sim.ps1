[CmdletBinding()]
param(
    [switch]$CleanOnly
)
$ErrorActionPreference = 'Stop'
$simDir     = $PSScriptRoot
$qrunOutDir = Join-Path $simDir 'qrun.out'
$fFile      = (Join-Path $simDir 'SOC_simulation.f') -replace '\\', '/'
$qrunExe    = 'C:\lscc\radiant\2025.2\questasim\win64\qrun.exe'
$questaProcs = @(
    'vopt', 'voptk', 'voptk2', 'voptk2ACE', 'voptclassic',
    'qrun', 'questa_qrun', 'questasim',
    'vsim', 'vsimk', 'vish', 'vcom', 'vlog'
)
Write-Host 'Stopping any lingering QuestaSim processes...'
Get-Process -Name $questaProcs -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host "  Stopping $($_.ProcessName) (PID $($_.Id))"
    Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
}
# Wait briefly for Windows file handles to close
Start-Sleep -Milliseconds 500
if (Test-Path $qrunOutDir) {
    Write-Host "Removing $qrunOutDir..."
    $removed = $false
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            Remove-Item -Path $qrunOutDir -Recurse -Force -ErrorAction Stop
            $removed = $true
            break
        } catch {
            if ($attempt -eq 5) {
                throw "Failed to remove '$qrunOutDir': $($_.Exception.Message)"
            }
            Start-Sleep -Milliseconds 500
        }
    }
    if ($removed) {
        Write-Host '  Removed qrun.out.'
    }
} else {
    Write-Host 'No qrun.out directory found.'
}
if ($CleanOnly) {
    Write-Host 'Cleanup complete (-CleanOnly).'
    exit 0
}
if (-not (Test-Path $qrunExe)) {
    throw "QuestaSim qrun.exe not found at: $qrunExe"
}
Write-Host "Launching QuestaSim simulation: $qrunExe -clean -f `"$fFile`""
Push-Location $simDir
try {
    & $qrunExe -clean -f $fFile
} finally {
    Pop-Location
}
# Starts the IT display (Godot) and then MPF on the real CobraPin hardware.
# The desktop shortcut "IT Pinball" runs this. Closing the MPF window also closes the display.
# Usage: .\tools\run_it.ps1 [-Virtual]   (-Virtual = mpf game -x, no hardware)
param(
    [switch]$Virtual,
    [string]$Godot = "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
)

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$host.UI.RawUI.WindowTitle = "IT launcher"

# Only look for the listening socket: GMC quits when any client connects and then
# disconnects, so a test connection would close the display.
function Test-Port5050 {
    $l = Get-NetTCPConnection -LocalPort 5050 -State Listen -ErrorAction SilentlyContinue
    return [bool]$l
}

if (-not (Test-Path $Godot)) { Write-Host "Godot not found: $Godot"; Read-Host "Press Enter to close"; exit 1 }
$mpf = Join-Path $root ".venv\Scripts\mpf.exe"
if (-not (Test-Path $mpf)) { Write-Host "MPF not found: $mpf"; Read-Host "Press Enter to close"; exit 1 }

# 1. Display first: MPF connects to it on port 5050.
Write-Host "Starting display..."
$display = Start-Process -FilePath $Godot -ArgumentList "--path", "`"$root`"" -WorkingDirectory $root -PassThru

$deadline = (Get-Date).AddSeconds(30)
while (-not (Test-Port5050)) {
    if ($display.HasExited -or (Get-Date) -gt $deadline) {
        Write-Host "Display didn't start listening on port 5050."
        Read-Host "Press Enter to close"
        exit 1
    }
    Start-Sleep -Milliseconds 500
}

# 2. MPF in its own console window.
$mpfArgs = @("game")
if ($Virtual) { $mpfArgs += "-x" }
Write-Host "Starting MPF ($($mpfArgs -join ' '))..."
$game = Start-Process -FilePath $mpf -ArgumentList $mpfArgs -WorkingDirectory $root -PassThru

# 3. When MPF closes, close the display too.
$game.WaitForExit()
if (-not $display.HasExited) {
    Stop-Process -Id $display.Id -ErrorAction SilentlyContinue
}

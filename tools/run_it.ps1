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


function Stop-WithMessage([string]$msg) {
    $host.UI.RawUI.WindowTitle = "IT launcher - problem"
    Write-Host ""
    Write-Host $msg -ForegroundColor Yellow
    Read-Host "Press Enter to close"
    exit 1
}

if (-not (Test-Path $Godot)) { Stop-WithMessage "Godot not found: $Godot" }
$mpf = Join-Path $root ".venv\Scripts\mpf.exe"
if (-not (Test-Path $mpf)) { Stop-WithMessage "MPF not found: $mpf" }

# 0. Real hardware: the CobraPin must show up as COM3 and COM4 (USB plugged in, board powered).
if (-not $Virtual) {
    $ports = [System.IO.Ports.SerialPort]::GetPortNames()
    $missing = @("COM3", "COM4") | Where-Object { $ports -notcontains $_ }
    if ($missing) {
        Stop-WithMessage ("CobraPin not found: missing {0} (found: {1}).`nCheck the board's USB cable and logic power, then try again." -f ($missing -join ", "), $(if ($ports) { $ports -join ", " } else { "no COM ports" }))
    }
}

# 1. Display first: MPF connects to it on port 5050.
Write-Host "Starting display..."
$display = Start-Process -FilePath $Godot -ArgumentList "--path", "`"$root`"" -WorkingDirectory $root -PassThru

$deadline = (Get-Date).AddSeconds(30)
while (-not (Test-Port5050)) {
    if ($display.HasExited -or (Get-Date) -gt $deadline) {
        Stop-WithMessage "The display didn't start (nothing listening on port 5050)."
    }
    Start-Sleep -Milliseconds 500
}

# 2. MPF in its own console window.
$mpfArgs = @("game")
if ($Virtual) { $mpfArgs += "-x" }
Write-Host "Starting MPF ($($mpfArgs -join ' '))..."
$started = Get-Date
$game = Start-Process -FilePath $mpf -ArgumentList $mpfArgs -WorkingDirectory $root -PassThru

# 3. When MPF closes, close the display too.
$game.WaitForExit()
if (-not $display.HasExited) {
    Stop-Process -Id $display.Id -ErrorAction SilentlyContinue
}

# MPF quitting within a few seconds means it failed to start: show why instead of vanishing.
if (((Get-Date) - $started).TotalSeconds -lt 15) {
    $log = Get-ChildItem (Join-Path $root "logs") -Filter *.log | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $why = ""
    if ($log) { $why = (Select-String -Path $log.FullName -Pattern "Exception|ERROR" | Select-Object -Last 3 | ForEach-Object { $_.Line }) -join "`n" }
    Stop-WithMessage "MPF stopped right after starting.`n$why`nFull log: $($log.FullName)"
}

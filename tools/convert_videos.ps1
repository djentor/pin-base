# Convert .mp4/.mov clips to Ogg Theora (.ogv), the only video format Godot plays.
# Output names are lower_snake_case, e.g. "Hi Georgie.mov" -> videos\hi_georgie.ogv.
# The display looks for: trailer, boat_start, hi_georgie, pw_teeth.
#
#   .\tools\convert_videos.ps1 -Source "\\server\share\PINBALL\IT\UI\Videos"
#   .\tools\convert_videos.ps1 -Source <folder> -Quality 9 -Width 1920 -Force
param(
    [Parameter(Mandatory)] [string] $Source,
    [string] $Dest = "",                         # default: the repo's videos folder
    [ValidateRange(0, 10)] [int] $Quality = 8,   # Theora quality, 10 = best/biggest
    [int] $Width = 1920,
    [switch] $Force
)
$ErrorActionPreference = "Stop"
# $PSScriptRoot is empty inside param() defaults on Windows PowerShell 5.1, so set it here.
if (-not $Dest) { $Dest = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "..\videos" }
$ffmpeg = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ffmpeg) {
    $ffmpeg = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $ffmpeg) { throw "ffmpeg not found. Install it with: winget install Gyan.FFmpeg" }
New-Item -ItemType Directory -Force $Dest | Out-Null

Get-ChildItem -LiteralPath $Source -File | Where-Object { $_.Extension -in ".mp4", ".mov", ".m4v" } | ForEach-Object {
    $name = ($_.BaseName.ToLower() -replace "[^a-z0-9]+", "_").Trim("_")
    $out = Join-Path $Dest "$name.ogv"
    if ((Test-Path $out) -and -not $Force) { Write-Host "skip  $name.ogv (exists, use -Force)"; return }
    Write-Host "convert  $($_.Name) -> $name.ogv"
    & $ffmpeg -hide_banner -loglevel error -stats -y -i $_.FullName `
        -vf "scale='min($Width,iw)':-2" -c:v libtheora -q:v $Quality `
        -c:a libvorbis -q:a 5 -ar 44100 $out
    if ($LASTEXITCODE -ne 0) { Write-Warning "ffmpeg failed on $($_.Name)" }
}

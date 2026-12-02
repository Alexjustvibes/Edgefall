# Rebuild the double-clickable Windows build of EDGEFALL into .\build\
#   build\EDGEFALL.pck  = the whole game (scripts, scene, settings), about 60 KB
#   build\EDGEFALL.exe  = a copy of the Godot runner; it auto-loads the .pck with its own name
# Usage (from this folder):  .\build_windows.ps1
# Later: install Godot's official export templates to get a smaller .exe without the editor inside.

$ErrorActionPreference = "Stop"
$godot = Join-Path $HOME "OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe"
$console = Join-Path $HOME "OneDrive\Desktop\Godot_v4.7.2-stable_win64_console.exe"
$here = $PSScriptRoot
New-Item -ItemType Directory -Force (Join-Path $here "build") | Out-Null

& $console --headless --path $here --export-pack "Windows Desktop" (Join-Path $here "build\EDGEFALL.pck")
Copy-Item $godot (Join-Path $here "build\EDGEFALL.exe") -Force

Write-Host "Built: $(Join-Path $here 'build\EDGEFALL.exe')  (keep EDGEFALL.pck next to it)"

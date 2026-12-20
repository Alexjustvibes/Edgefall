# Rebuild the universal macOS build (Apple Silicon + Intel) of EDGEFALL into .\build\EDGEFALL-macos.zip
# Requires the official Godot 4.7.2 macOS export template in %APPDATA%\Godot\export_templates\4.7.2.stable\macos.zip
# Usage (from this folder):  .\build_macos.ps1

$ErrorActionPreference = "Stop"
$console = Join-Path $HOME "OneDrive\Desktop\Godot_v4.7.2-stable_win64_console.exe"
$here = $PSScriptRoot
$outZip = Join-Path $here "build\EDGEFALL-macos.zip"
New-Item -ItemType Directory -Force (Join-Path $here "build") | Out-Null

& $console --headless --path $here --export-release "macOS" $outZip
if ($LASTEXITCODE -ne 0) {
    throw "Godot macOS export failed with exit code $LASTEXITCODE"
}

Write-Host "Built: $outZip (universal Apple Silicon + Intel EDGEFALL.app)"

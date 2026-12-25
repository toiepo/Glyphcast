param()
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$pkgDir = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "GodotEngine.GodotEngine*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
$godotExe = $null

if ($pkgDir) {
    $godotExe = Get-ChildItem $pkgDir.FullName -Filter "*.exe" -Recurse | Where-Object { $_.Name -notlike "*_console.exe" } | Select-Object -First 1
}
if (-not $godotExe) {
    $cmd = Get-Command godot4, godot -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $godotExe = Get-Item $cmd.Source }
}
if (-not $godotExe) {
    throw "Khong tim thay Godot 4 executable. Hay kiem tra cai dat winget GodotEngine.GodotEngine."
}

Write-Host "Running Glyphcast with $($godotExe.FullName)..."
Start-Process -FilePath $godotExe.FullName -ArgumentList @("--path", $root)

param(
    [switch]$Install
)
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$pkgDir = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "GodotEngine.GodotEngine*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
$godotConsole = $null

if ($pkgDir) {
    $godotConsole = Get-ChildItem $pkgDir.FullName -Filter "*_console.exe" -Recurse | Select-Object -First 1
    if (-not $godotConsole) {
        $godotConsole = Get-ChildItem $pkgDir.FullName -Filter "*.exe" -Recurse | Select-Object -First 1
    }
}
if (-not $godotConsole) {
    $cmd = Get-Command godot4_console, godot_console, godot4, godot -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $godotConsole = Get-Item $cmd.Source }
}
if (-not $godotConsole) {
    throw "Khong tim thay Godot 4 console executable."
}

$buildDir = Join-Path $root "build"
if (-not (Test-Path $buildDir)) {
    New-Item -ItemType Directory -Path $buildDir | Out-Null
}
$apkPath = Join-Path $buildDir "glyphcast-debug.apk"

Write-Host "Exporting Android debug APK..."
& $godotConsole.FullName --headless --path $root --export-debug "Android" "build/glyphcast-debug.apk"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $apkPath)) {
    throw "Export APK that bai (exit code $LASTEXITCODE)."
}

$sizeMb = [math]::Round((Get-Item $apkPath).Length / 1MB, 2)
Write-Host "OK: $apkPath ($sizeMb MB)"

if ($Install) {
    $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
    if (-not (Test-Path $adb)) {
        $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
        if ($adbCmd) { $adb = $adbCmd.Source } else { throw "Khong tim thay adb.exe" }
    }
    Write-Host "Installing APK via adb..."
    & $adb install -r $apkPath
}

$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$capSrc = Join-Path $PSScriptRoot "tests\capture_screenshots.gd"
if (-not (Test-Path $capSrc)) {
    throw "Khong tim thay $capSrc"
}

$pkgDir = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "GodotEngine.GodotEngine*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
$godot = $null
if ($pkgDir) {
    $godot = Get-ChildItem $pkgDir.FullName -Filter "*_console.exe" -Recurse | Select-Object -First 1
    if (-not $godot) {
        $godot = Get-ChildItem $pkgDir.FullName -Filter "*.exe" -Recurse | Select-Object -First 1
    }
}
if (-not $godot) {
    $cmd = Get-Command godot4_console, godot_console, godot4, godot -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $godot = Get-Item $cmd.Source }
}
if (-not $godot) {
    throw "Khong tim thay Godot 4 console executable."
}

$snapDir = Join-Path $root "build\review_snapshots"
if (-not (Test-Path $snapDir)) {
    New-Item -ItemType Directory -Path $snapDir -Force | Out-Null
}

$expected = @(
    "01_hall.png",
    "02_modal_heroes.png",
    "03_modal_shop.png",
    "04_modal_gate.png",
    "05_combat.png",
    "06_modal_quests.png",
    "07_modal_inventory.png"
)

foreach ($name in $expected) {
    $oldFile = Join-Path $snapDir $name
    if (Test-Path $oldFile) {
        Remove-Item $oldFile -Force -ErrorAction SilentlyContinue
    }
}

$tmpGd = Join-Path $root "_cap_runner.gd"
$tmpTscn = Join-Path $root "_cap_runner.tscn"
$exitCode = 1
$errorLines = @()
$captureDone = $false

try {
    Copy-Item $capSrc $tmpGd -Force
    @"
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://_cap_runner.gd" id="1_cap"]

[node name="CapRunner" type="Node"]
script = ExtResource("1_cap")
"@ | Set-Content -Path $tmpTscn -Encoding UTF8

    Write-Host "Capturing Glyphcast 960x540 review snapshots..."
    $output = & $godot.FullName --audio-driver Dummy --path $root --resolution 960x540 --quit-after 300 "res://_cap_runner.tscn" 2>&1
    $exitCode = $LASTEXITCODE
    foreach ($line in $output) {
        $s = "$line"
        Write-Host $s
        if ($s -match 'CAPTURE_DONE:') {
            $captureDone = $true
        }
        if ($s -match 'SCRIPT ERROR|Parse Error|^ERROR:|^\s*ERROR:') {
            $errorLines += $s
        }
    }
}
finally {
    Remove-Item $tmpGd, "$tmpGd.uid", $tmpTscn -ErrorAction SilentlyContinue
}

$missing = @()
foreach ($name in $expected) {
    $path = Join-Path $snapDir $name
    if (-not (Test-Path $path) -or (Get-Item $path).Length -eq 0) {
        $missing += $name
    }
}

Write-Host ""
$isBenignDriverTeardown = ($exitCode -eq -1073741819 -and $captureDone -and $errorLines.Count -eq 0 -and $missing.Count -eq 0)
if ($isBenignDriverTeardown) {
    Write-Host "Note: Godot exited with driver teardown code -1073741819 after CAPTURE_DONE" -ForegroundColor Yellow
}

if ((-not $captureDone) -or ($exitCode -ne 0 -and -not $isBenignDriverTeardown) -or $errorLines.Count -gt 0 -or $missing.Count -gt 0) {
    Write-Host "CAPTURE RESULT: FAILED (exit=$exitCode, done=$captureDone, engine_errors=$($errorLines.Count), missing=$($missing.Count))" -ForegroundColor Red
    if ($errorLines.Count -gt 0) {
        Write-Host "Detected Engine/Script Errors:" -ForegroundColor Red
        $errorLines | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    }
    if ($missing.Count -gt 0) {
        Write-Host "Missing or empty snapshots:" -ForegroundColor Red
        $missing | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    }
    exit 1
}

Write-Host "CAPTURE RESULT: PASSED (7 snapshots in $snapDir)" -ForegroundColor Green
exit 0

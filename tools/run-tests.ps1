$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$suiteSrc = Join-Path $PSScriptRoot "tests\auto_qa_suite.gd"
if (-not (Test-Path $suiteSrc)) {
    throw "Khong tim thay $suiteSrc"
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

$tmpGd = Join-Path $root "_qa_runner.gd"
$tmpTscn = Join-Path $root "_qa_runner.tscn"
$exitCode = 1
$errorLines = @()

try {
    Copy-Item $suiteSrc $tmpGd -Force
    @"
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://_qa_runner.gd" id="1_qa"]

[node name="QaRunner" type="Node"]
script = ExtResource("1_qa")
"@ | Set-Content -Path $tmpTscn -Encoding UTF8

    Write-Host "Running Glyphcast Automated QA Suite..."
    $output = & $godot.FullName --headless --path $root "res://_qa_runner.tscn" 2>&1
    $exitCode = $LASTEXITCODE
    foreach ($line in $output) {
        $s = "$line"
        Write-Host $s
        if ($s -match 'SCRIPT ERROR|Parse Error|^ERROR:|^\s*ERROR:') {
            $errorLines += $s
        }
    }
}
finally {
    Remove-Item $tmpGd, "$tmpGd.uid", $tmpTscn -ErrorAction SilentlyContinue
}

Write-Host ""
if ($exitCode -ne 0 -or $errorLines.Count -gt 0) {
    Write-Host "QA RESULT: FAILED (exit=$exitCode, engine_errors=$($errorLines.Count))" -ForegroundColor Red
    if ($errorLines.Count -gt 0) {
        Write-Host "Detected Engine/Script Errors:" -ForegroundColor Red
        $errorLines | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    }
    exit 1
} else {
    Write-Host "QA RESULT: PASSED (exit=0, engine_errors=0)" -ForegroundColor Green
    exit 0
}

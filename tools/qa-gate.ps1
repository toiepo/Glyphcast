param(
    [switch]$SkipScreenshots,
    [switch]$BuildApk
)
$ErrorActionPreference = "Continue"

$testScript = Join-Path $PSScriptRoot "run-tests.ps1"
$capScript = Join-Path $PSScriptRoot "capture-screenshots.ps1"
$buildScript = Join-Path $PSScriptRoot "build-android.ps1"
$snapDir = Join-Path (Split-Path -Parent $PSScriptRoot) "build\review_snapshots"

Write-Host "=== [1/3] Automated QA Suite ===" -ForegroundColor Cyan
powershell -ExecutionPolicy Bypass -File $testScript
if ($LASTEXITCODE -ne 0) {
    Write-Host "QA_GATE: FAILED (run-tests.ps1 exit=$LASTEXITCODE)" -ForegroundColor Red
    exit 1
}
$testStatus = "PASSED"

if ($SkipScreenshots) {
    Write-Host ""
    Write-Host "=== [2/3] Review Snapshots: SKIPPED ===" -ForegroundColor Yellow
    $snapStatus = "SKIPPED"
} else {
    Write-Host ""
    Write-Host "=== [2/3] Review Snapshots (960x540) ===" -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File $capScript
    if ($LASTEXITCODE -ne 0) {
        Write-Host "QA_GATE: FAILED (capture-screenshots.ps1 exit=$LASTEXITCODE)" -ForegroundColor Red
        exit 1
    }
    $snapStatus = "PASSED ($snapDir)"
}

if ($BuildApk) {
    Write-Host ""
    Write-Host "=== [3/3] Android Debug APK Build ===" -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File $buildScript
    if ($LASTEXITCODE -ne 0) {
        Write-Host "QA_GATE: FAILED (build-android.ps1 exit=$LASTEXITCODE)" -ForegroundColor Red
        exit 1
    }
    $apkStatus = "BUILT (build\glyphcast-debug.apk)"
} else {
    Write-Host ""
    Write-Host "=== [3/3] Android Debug APK Build: SKIPPED (use -BuildApk) ===" -ForegroundColor Yellow
    $apkStatus = "SKIPPED"
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "QA_GATE: PASSED" -ForegroundColor Green
Write-Host "  Tests     : $testStatus"
Write-Host "  Snapshots : $snapStatus"
Write-Host "  APK Build : $apkStatus"
Write-Host "========================================" -ForegroundColor Green
exit 0

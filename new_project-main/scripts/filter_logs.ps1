# PowerShell script to filter Flutter logs and reduce noise
# Usage: .\filter_logs.ps1

Write-Host "Starting Flutter app with filtered logs..." -ForegroundColor Green
Write-Host "Filtering out noisy Android system logs..." -ForegroundColor Yellow

# Run Flutter with comprehensive log filtering
flutter run --verbose 2>&1 | Where-Object {
    # Filter out noisy Android logs
    $_ -notmatch "gralloc4" -and
    $_ -notmatch "ANDR-VIVO-PERF" -and
    $_ -notmatch "WindowOnBackDispatcher" -and
    $_ -notmatch "InputConnectionAdaptor" -and
    $_ -notmatch "InsetsController" -and
    $_ -notmatch "ImeTracker" -and
    $_ -notmatch "ApkAssets" -and
    $_ -notmatch "AssistStructure" -and
    $_ -notmatch "ScrollIdentify" -and
    $_ -notmatch "TRuntime\.CctTransportBackend" -and
    # Keep important Firebase logs but filter some App Check warnings
    ($_ -notmatch "App attestation failed" -or $_ -match "FirebaseAuth" -or $_ -match "Firebase.*initialized") -and
    ($_ -notmatch "Too many attempts" -or $_ -match "FirebaseAuth" -or $_ -match "Firebase.*initialized")
} 
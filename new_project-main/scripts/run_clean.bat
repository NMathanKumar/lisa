@echo off
echo Starting Flutter app with clean logs...
echo Filtering out noisy Android system logs...
echo.

flutter run --verbose 2>&1 | findstr /V /C:"gralloc4" /C:"ANDR-VIVO-PERF" /C:"ImeTracker" /C:"InputConnectionAdaptor" /C:"InsetsController" /C:"WindowOnBackDispatcher" /C:"ApkAssets" /C:"AssistStructure" /C:"ScrollIdentify" /C:"TRuntime.CctTransportBackend"

pause 
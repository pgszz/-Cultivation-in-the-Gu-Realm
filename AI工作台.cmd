@echo off
setlocal
pushd "%~dp0" || exit /b 1
python -X utf8 tools\ai.py desk
if errorlevel 1 (
    echo Failed to build the local AI desk. Check Python 3.10+ and the message above.
    pause
    popd
    exit /b 1
)
if /I not "%~1"=="--no-open" start "" "%~dp0.test-runs\ai\desk\index.html"
popd
endlocal

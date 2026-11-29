@echo off
chcp 65001 >nul
cd /d "%~dp0"
setlocal
set "SOURCE=%CD%\Yanyun_Redeemer.ahk"
set "OUT=%CD%\Yanyun_Redeemer.exe"
set "ENGINE=%CD%\tools\AutoHotkey\AutoHotkeyU64.exe"
set "COMPILER=%CD%\tools\AutoHotkey\Compiler\Ahk2Exe.ahk"
set "BASE=%CD%\tools\AutoHotkey\AutoHotkey64.exe"
for %%F in ("%SOURCE%" "%ENGINE%" "%COMPILER%" "%BASE%") do (
    if not exist "%%~F" (
        echo [ERROR] Missing: %%~F
        pause
        exit /b 1
    )
)
"%ENGINE%" "%COMPILER%" /in "%SOURCE%" /out "%OUT%" /base "%BASE%"
if errorlevel 1 (
    echo [ERROR] Build failed.
    pause
    exit /b 1
)
if not exist "%OUT%" (
    echo [ERROR] Output missing.
    pause
    exit /b 1
)
echo [OK] %OUT%
pause

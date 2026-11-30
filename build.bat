@echo off
chcp 65001 >nul
cd /d "%~dp0"
setlocal
set "SOURCE=%CD%\Yanyun_Redeemer.ahk"
set "OUT=%CD%\Yanyun_Redeemer.exe"
set "ENGINE=%CD%\tools\AutoHotkey\AutoHotkeyU64.exe"
set "COMPILER=%CD%\tools\AutoHotkey\Compiler\Ahk2Exe.ahk"
set "BASE=%CD%\tools\AutoHotkey\AutoHotkey64.exe"

echo ========================================
echo     燕雲兌換助手 編譯器
echo     Yanyun Redeemer Compiler
echo ========================================
echo.
echo [1/2] 檢查編譯環境...
for %%F in ("%SOURCE%" "%ENGINE%" "%COMPILER%" "%BASE%") do (
    if not exist "%%~F" (
        echo [ERROR] Missing: %%~F
        pause
        exit /b 1
    )
)
if exist "%OUT%" (
    del "%OUT%"
    if exist "%OUT%" (
        echo [ERROR] Cannot remove old EXE. Close it first.
        pause
        exit /b 1
    )
)
echo.
echo [2/2] 編譯中...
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
powershell -NoProfile -Command "Start-Sleep -Milliseconds 500"
echo.
echo ========================================
echo     編譯成功! 產出 Yanyun_Redeemer.exe
echo     Build successful!
echo ========================================
echo.
pause
exit /b 0

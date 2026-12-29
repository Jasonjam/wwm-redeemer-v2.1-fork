@echo off
chcp 65001 >nul
cd /d "%~dp0"
setlocal
set "SOURCE=%CD%\Yanyun_Redeemer.ahk"
set "OUT=%CD%\Yanyun_Redeemer.exe"
set "ENGINE=%CD%\tools\AutoHotkey\AutoHotkeyU64.exe"
set "COMPILER=%CD%\tools\AutoHotkey\Compiler\Ahk2Exe.ahk"
set "BASE=%CD%\tools\AutoHotkey\AutoHotkey64.exe"
set "ICON=%CD%\assets\icon.ico"

echo ========================================
echo     燕雲兌換助手 編譯器
echo     Yanyun Redeemer Compiler
echo ========================================
echo.
echo 編譯中... Compiling...
"%ENGINE%" "%COMPILER%" /in "%SOURCE%" /out "%OUT%" /base "%BASE%" /icon "%ICON%"
if errorlevel 1 (
    echo.
    echo [ERROR] 編譯失敗. Build failed.
    call :wait_key
    exit /b 1
)
echo.
echo ========================================
echo     編譯成功! 產出 Yanyun_Redeemer.exe
echo     Build successful!
echo ========================================
echo.
call :wait_key
exit /b 0

:wait_key
echo 請按任意鍵繼續 . . .
echo Press any key to continue . . .
pause >nul
exit /b

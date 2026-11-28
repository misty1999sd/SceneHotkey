@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul
cd /d "%~dp0\.."

echo ============================================
echo  场景热键  —  用 Ahk2Exe 编译 64 位 exe
echo ============================================
echo.

set "AHK2EXE="
set "BASE="

for %%P in (
    "%LOCALAPPDATA%\Programs\AutoHotkey\Compiler\Ahk2Exe.exe"
    "%ProgramFiles%\AutoHotkey\Compiler\Ahk2Exe.exe"
    "%ProgramFiles(x86)%\AutoHotkey\Compiler\Ahk2Exe.exe"
    "%LOCALAPPDATA%\Programs\AutoHotkey\v2\Compiler\Ahk2Exe.exe"
    "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe"
    "C:\Program Files\AutoHotkey\v2\Compiler\Ahk2Exe.exe"
) do (
    if exist %%~P (
        if not defined AHK2EXE set "AHK2EXE=%%~P"
    )
)

for %%P in (
    "%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
    "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
    "%ProgramFiles%\AutoHotkey\AutoHotkey64.exe"
    "%LOCALAPPDATA%\Programs\AutoHotkey\AutoHotkey64.exe"
    "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
    "C:\Program Files\AutoHotkey\AutoHotkey64.exe"
) do (
    if exist %%~P (
        if not defined BASE set "BASE=%%~P"
    )
)

if not defined AHK2EXE (
    echo 找不到 Ahk2Exe.exe。
    echo 请先安装 AutoHotkey v2： https://www.autohotkey.com/
    echo 安装时勾选「Compiler」/ Ahk2Exe。
    exit /b 1
)

if not defined BASE (
    echo 找不到 AutoHotkey64.exe，无法作为编译基座。
    exit /b 1
)

if not exist "SceneHotkey.ahk" (
    echo 当前目录没有 SceneHotkey.ahk。
    exit /b 1
)

if not exist "bin" mkdir bin

echo 使用编译器: %AHK2EXE%
echo 使用基座:   %BASE%
echo.

"%AHK2EXE%" /in "SceneHotkey.ahk" /out "bin\SceneHotkey.exe" /icon "assets\icon.ico" /base "%BASE%" /compress 1
if errorlevel 1 (
    echo 编译失败。
    exit /b 1
)

echo.
echo 已生成: %cd%\bin\SceneHotkey.exe
echo 把 exe 拷到任意目录即可运行。配置会写到 %%AppData%%\SceneHotkey\
exit /b 0

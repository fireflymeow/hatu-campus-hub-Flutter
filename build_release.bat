@echo off
rem ============================================================
rem  Hatu Campus Hub - one click release build entry
rem  Double click this file. All Chinese UI comes from PowerShell.
rem  Optional args are forwarded to tool\release_build.ps1, e.g.:
rem     -Branch dev      build another branch
rem     -SkipTests       skip format/analyze/test gates (emergency)
rem     -SkipBuild       run everything except the APK build
rem     -NoMirror        official sources only
rem     -NoPause         do not wait for a key at the end
rem ============================================================
setlocal EnableExtensions
chcp 65001 >nul 2>nul
title Hatu Campus Hub - Release Build

set "SCRIPT_DIR=%~dp0"
set "PS_SCRIPT=%SCRIPT_DIR%tool\release_build.ps1"
if not defined HATU_BUILD_ROOT (
    for /f "delims=" %%I in ('git -C "%SCRIPT_DIR%." config --local --get hatu.buildRoot 2^>nul') do set "HATU_BUILD_ROOT=%%I"
)
rem Only reuse a prepared temp directory. The PowerShell entry validates and initializes the root.
if defined HATU_BUILD_ROOT if exist "%HATU_BUILD_ROOT%\tmp\" (
    set "TMP=%HATU_BUILD_ROOT%\tmp"
    set "TEMP=%HATU_BUILD_ROOT%\tmp"
)

if not exist "%PS_SCRIPT%" (
    echo [ERROR] Missing script: tool\release_build.ps1
    echo [ERROR] Make sure this file sits in the repository root.
    pause
    exit /b 1
)

set "NO_PAUSE="
for %%A in (%*) do if /i "%%~A"=="-NoPause" set "NO_PAUSE=1"

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" (
    echo ============================================================
    echo  BUILD FAILED  ^(exit code %RC%^)
    echo  See the build root's output\logs for details.
    echo ============================================================
) else (
    echo ============================================================
    echo  BUILD FINISHED
    echo  See the build root's output\dist for the APK.
    echo ============================================================
)

if not defined NO_PAUSE pause
endlocal & exit /b %RC%

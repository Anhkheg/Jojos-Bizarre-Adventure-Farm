@echo off
setlocal
cd /d "%~dp0"
title Studio Agents
where py >nul 2>&1
if errorlevel 1 goto trypython
py -3 "%~dp0dashboard\server.py"
if errorlevel 1 goto failed
exit /b 0

:trypython
where python >nul 2>&1
if errorlevel 1 goto nopython
for /f "delims=" %%P in ('where python') do (
  echo %%P | find /i "\WindowsApps\" >nul
  if errorlevel 1 (
    "%%P" "%~dp0dashboard\server.py"
    if errorlevel 1 goto failed
    exit /b 0
  )
)
echo The python command on this PC is the Microsoft Store shortcut, not Python itself.
echo Install Python from https://www.python.org/downloads/ and turn on "Add python.exe to PATH".
pause
exit /b 1

:nopython
echo Python was not found. Install Python 3, then open Dashboard.bat again.
pause
exit /b 1

:failed
echo.
echo The dashboard did not start.
pause
exit /b 1

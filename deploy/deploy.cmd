@echo off
setlocal
REM mutastic deployment (supersedes finish-setup.cmd.legacy).
REM Usage: deploy.cmd [source-repo-root]
REM Default source = this script's parent dir (the repo checkout).

set "SRC=%~dp0.."
if not "%~1"=="" set "SRC=%~1"
set "DEST=C:\Users\dan\code\mutastic-deploy"
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "ODPLUGDIR=%APPDATA%\opendeck\plugins\com.danshapiro.mutastic.sdPlugin"
set "OPENDECK_EXE=C:\Users\dan\AppData\Local\OpenDeck\opendeck.exe"

echo == Stopping running instances ==
taskkill /F /IM opendeck.exe >nul 2>&1
taskkill /F /IM mutastic.exe >nul 2>&1
ping -n 3 127.0.0.1 >nul
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='AutoHotkeyU64.exe'\" | Where-Object { $_.CommandLine -like '*MuteAllMeetings*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>&1

echo == Copying files from %SRC% ==
if not exist "%DEST%" mkdir "%DEST%"
copy /Y "%SRC%\bin\mutastic.exe" "%DEST%\mutastic.exe" >nul || goto :fail
copy /Y "%SRC%\deploy\mutastic-daemon.vbs" "%DEST%\mutastic-daemon.vbs" >nul || goto :fail

echo == Removing retired meeting-sync files ==
for %%F in (MuteAllMeetings.ahk SendF24.ahk mute-everything.cmd zoom-mute.exe) do if exist "%DEST%\%%F" del /F "%DEST%\%%F" >nul 2>&1

echo == Installing OpenDeck plugin ==
if not exist "%ODPLUGDIR%\icons" mkdir "%ODPLUGDIR%\icons"
copy /Y "%SRC%\deck\com.danshapiro.mutastic.sdPlugin\manifest.json" "%ODPLUGDIR%\manifest.json" >nul || goto :fail
copy /Y "%SRC%\deck\icons\mutastic-mic.png" "%ODPLUGDIR%\icons\mutastic-mic.png" >nul || goto :fail
copy /Y "%SRC%\deck\icons\mutastic-mic-muted.png" "%ODPLUGDIR%\icons\mutastic-mic-muted.png" >nul || goto :fail
copy /Y "%SRC%\deck\icons\mutastic-light-on.png" "%ODPLUGDIR%\icons\mutastic-light-on.png" >nul || goto :fail
copy /Y "%SRC%\deck\icons\mutastic-light-off.png" "%ODPLUGDIR%\icons\mutastic-light-off.png" >nul || goto :fail
set /a PLUGCOPYTRIES=0
:copyplugexe
copy /Y "%SRC%\bin\mutastic.exe" "%ODPLUGDIR%\mutastic.exe" >nul && goto :plugexeok
set /a PLUGCOPYTRIES+=1
if %PLUGCOPYTRIES% geq 5 goto :fail
echo plugin exe still locked, retrying %PLUGCOPYTRIES%/5 ...
ping -n 3 127.0.0.1 >nul
goto :copyplugexe
:plugexeok
copy /Y "%SRC%\deploy\set-mute-key.ps1" "%DEST%\set-mute-key.ps1" >nul || goto :fail
copy /Y "%SRC%\deploy\set-light-key.ps1" "%DEST%\set-light-key.ps1" >nul || goto :fail

echo == Pointing profile keys[5]+keys[2] at the plugin ==
powershell -NoProfile -ExecutionPolicy Bypass -File "%DEST%\set-mute-key.ps1" || goto :fail
powershell -NoProfile -ExecutionPolicy Bypass -File "%DEST%\set-light-key.ps1" || goto :fail

echo == Replacing startup shortcuts ==
if exist "%STARTUP%\MuteAllMeetings.lnk" del /F "%STARTUP%\MuteAllMeetings.lnk"
powershell -NoProfile -Command "$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; if (Test-Path -LiteralPath $key) { Remove-ItemProperty -LiteralPath $key -Name 'MuteAllMeetings.lnk' -ErrorAction SilentlyContinue }" >nul 2>&1
powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%STARTUP%\Mutastic Daemon.lnk'); $s.TargetPath = 'C:\Windows\System32\wscript.exe'; $s.Arguments = '"%DEST%\mutastic-daemon.vbs"'; $s.WorkingDirectory = '%DEST%'; $s.Save()" || goto :fail
powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%STARTUP%\OpenDeck.lnk'); $s.TargetPath = '%OPENDECK_EXE%'; $s.WorkingDirectory = '%LOCALAPPDATA%\OpenDeck'; $s.Save()" || goto :fail
powershell -NoProfile -Command "$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; if (Test-Path -LiteralPath $key) { Remove-ItemProperty -LiteralPath $key -Name 'Mutastic Daemon.lnk' -ErrorAction SilentlyContinue; if ((Get-Item -LiteralPath $key -ErrorAction Stop).Property -contains 'Mutastic Daemon.lnk') { Write-Error 'StartupApproved still contains Mutastic Daemon.lnk'; exit 1 } }" || goto :fail

echo == Relaunching ==
start "" wscript.exe "%DEST%\mutastic-daemon.vbs"
explorer.exe "%OPENDECK_EXE%"

echo Deploy complete.
exit /b 0

:fail
echo DEPLOY FAILED
exit /b 1

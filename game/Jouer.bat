@echo off
setlocal
set "options="
if /i "%~1"=="window" set "options=--rendering-method mobile --rendering-driver d3d12 -- --sync --window"
if /i "%~1"=="window" (
    for /d %%G in ("%APPDATA%\Godot\app_userdata\Betalab ? Le verger") do if exist "%%G\renderer.cfg" set "options=-- --sync --window"
)
if exist "%~dp0.godot-bin\Godot_v4.8-stable_win64.exe" (
    "%~dp0.godot-bin\Godot_v4.8-stable_win64.exe" --path "%~dp0." %options%
) else (
    godot --path "%~dp0." %options%
)
if errorlevel 1 pause

@echo off
REM Launches Orebound. Any extra arguments are forwarded to Godot,
REM e.g.  play.bat -- --selftest
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1" %*

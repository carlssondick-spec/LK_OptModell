@echo off
powershell.exe -ExecutionPolicy Bypass -NonInteractive -File "%~dp0generate_ifs_packages.ps1" 2>&1
echo Exit code: %errorlevel%

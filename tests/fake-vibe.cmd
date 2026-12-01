@echo off
rem Programme a part : arguments, variables, stderr et code passent comme avec la vraie CLI.
powershell.exe -NoProfile -File "%~dp0fake-vibe.ps1" %*
exit /b %ERRORLEVEL%

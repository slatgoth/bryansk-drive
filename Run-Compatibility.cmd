@echo off
cd /d "%~dp0"
start "" "%~dp0build\BryanskDrive-1.1.exe" --rendering-method gl_compatibility --rendering-driver opengl3

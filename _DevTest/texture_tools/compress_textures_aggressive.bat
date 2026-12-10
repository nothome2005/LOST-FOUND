@echo off
cd /d "%~dp0\..\.."
python _DevTest\texture_tools\optimize_textures.py --aggressive
pause

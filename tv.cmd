@echo off
setlocal
set "PYTHONUTF8=1"
where py.exe >nul 2>nul
if errorlevel 1 goto pyfallback
py -3 "%~dp0tools\tv\tv.py" %*
exit /b %errorlevel%
:pyfallback
python "%~dp0tools\tv\tv.py" %*
exit /b %errorlevel%

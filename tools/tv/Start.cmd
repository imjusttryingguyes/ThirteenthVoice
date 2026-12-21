@echo off
setlocal
cd /d "%~dp0"
set "PYTHONUTF8=1"
where git.exe >nul 2>nul || (echo Install Git for Windows, then retry. & pause & exit /b 1)
where py.exe >nul 2>nul
if errorlevel 1 (
  python start.py
) else (
  py -3 start.py
)
if errorlevel 1 (
  echo Setup failed. Check the message above and Python 3.10+.
  pause
  exit /b 1
)
echo Open ThirteenthVoice in Codex or run tv.cmd run from that folder.
pause

"""Первый запуск в новой папке. Существующие Git-копии не меняются."""
import os, sys, subprocess
from pathlib import Path

branch="art/cabinet-3d-light"
repo="https://github.com/imjusttryingguyes/ThirteenthVoice.git"
dest=Path(__file__).resolve().parent/"ThirteenthVoice"
if sys.version_info<(3,10):
    raise SystemExit("Python 3.10+ required.")
if not dest.exists():
    subprocess.run(["git","clone","--single-branch","--branch",branch,"--filter=blob:none",repo,str(dest)],
                   env=dict(os.environ,GIT_LFS_SKIP_SMUDGE="1"),check=True)
elif not (dest/".git").is_dir():
    raise SystemExit("Folder already exists. Extract the starter into a new folder.")
elif subprocess.check_output(["git","remote","get-url","origin"],cwd=dest,text=True).strip()!=repo:
    raise SystemExit("Unexpected Git remote. Use a new folder.")
os.chdir(dest)
for task in [["tools/tv/setup_windows.py"],["tools/tv/tv.py","status"],["tools/tv/tv.py","test"]]:
    subprocess.run([sys.executable,*task],check=True)
print("\nReady. Open this folder in Codex:\n"+str(dest))

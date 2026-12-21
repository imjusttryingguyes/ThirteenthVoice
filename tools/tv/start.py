"""Первый запуск в новой папке. Существующие Git-копии не меняются."""
import hashlib, os, sys, subprocess, shutil
from pathlib import Path

branch="art/cabinet-3d-light"
repo="https://github.com/imjusttryingguyes/ThirteenthVoice.git"
base=Path(__file__).resolve().parent
in_repo=(base/"tv.py").exists() and (base.parent.parent/"tv.cmd").is_file()
dest=base.parent.parent if in_repo else base/"ThirteenthVoice"
if sys.version_info<(3,10):
    raise SystemExit("Python 3.10+ required.")
if in_repo:
    pass
elif not dest.exists():
    subprocess.run(["git","clone","--single-branch","--branch",branch,"--filter=blob:none",repo,str(dest)],
                   env=dict(os.environ,GIT_LFS_SKIP_SMUDGE="1"),check=True)
elif not (dest/".git").is_dir():
    raise SystemExit("Folder already exists. Extract the starter into a new folder.")
elif subprocess.check_output(["git","remote","get-url","origin"],cwd=dest,text=True).strip()!=repo:
    raise SystemExit("Unexpected Git remote. Use a new folder.")
os.chdir(dest)
source=base/"Marta.blend"
target=dest/".tv"/"private"/"Marta.blend"
if source.is_file() and not target.exists():
    if hashlib.sha256(source.read_bytes()).hexdigest()!="0494cf65fb2ffb2c8bb30cd7c7ce25ceacbef2bd268016105a7ea4166d529d8c":
        raise SystemExit("Marta.blend checksum mismatch")
    subprocess.run(["git","check-ignore","-q",".tv/private/Marta.blend"],check=True)
    target.parent.mkdir(parents=True,exist_ok=True)
    with source.open("rb") as src,target.open("xb") as dst:
        shutil.copyfileobj(src,dst)
for task in [["tools/tv/setup_windows.py"],["tools/tv/tv.py","status"],["tools/tv/tv.py","test"]]:
    subprocess.run([sys.executable,*task],check=True)
print("\nReady. Open this folder in Codex:\n"+str(dest))

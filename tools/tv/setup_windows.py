"""Устанавливает Godot только в .tv проекта, без изменения PATH и реестра."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import urllib.request
import zipfile

ROOT=Path(__file__).resolve().parents[2]
CACHE=ROOT/".tv"
BIN=CACHE/"bin"
TAG="4.8-stable"
PREFIX="Godot_v"+TAG
EDITOR=PREFIX+"_win64"
TEMPLATES=BIN/"editor_data"/"export_templates"/"4.8.stable"


def request(url, api=False):
    headers={"User-Agent":"ThirteenthVoice-setup"}
    if api and os.getenv("GITHUB_ACTIONS")=="true" and os.getenv("GH_TOKEN"):
        headers["Authorization"]="Bearer "+os.environ["GH_TOKEN"]
    return urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=120)


def install(assets, filename, mapping):
    asset=assets[filename]
    expected=asset.get("digest") or ""
    if not expected.startswith("sha256:"):
        raise ValueError("Нет SHA-256 от GitHub: "+filename)
    print("Godot ·",filename,round(asset["size"]/1048576),"MiB",flush=True)
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        archive=Path(tmp)/"payload.zip"
        h=hashlib.sha256()
        url="https://github.com/godotengine/godot-builds/releases/download/"+TAG+"/"+filename
        with request(url) as r,archive.open("wb") as f:
            while chunk:=r.read(1<<20):
                h.update(chunk)
                f.write(chunk)
        if "sha256:"+h.hexdigest()!=expected:
            raise ValueError("Неверная контрольная сумма "+filename)
        with zipfile.ZipFile(archive) as z:
            for member,path in mapping.items():
                path.parent.mkdir(parents=True,exist_ok=True)
                stage=Path(tmp)/path.name
                with z.open(member) as src,stage.open("wb") as dst:
                    shutil.copyfileobj(src,dst)
                stage.replace(path)
                path.with_suffix(".sha256").write_text(digest(path))


def digest(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        while chunk:=f.read(1<<20):
            h.update(chunk)
    return h.hexdigest()


def present(path):
    stamp=path.with_suffix(".sha256")
    return path.is_file() and stamp.is_file() and digest(path)==stamp.read_text()


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--templates",action="store_true")
    args=parser.parse_args()
    if sys.platform!="win32":
        raise SystemExit("Для Windows x64. На Linux используйте TV_GODOT.")
    BIN.mkdir(parents=True,exist_ok=True)
    (CACHE/".gdignore").touch()
    (BIN/"_sc_").touch()
    exe=EDITOR+".exe"
    console=EDITOR+"_console.exe"
    needed={EDITOR+".exe.zip":{exe:BIN/exe,console:BIN/console}}
    if args.templates:
        name="windows_release_x86_64.exe"
        needed[PREFIX+"_export_templates.tpz"]={"templates/"+name:TEMPLATES/name}
    assets=None
    for filename,mapping in needed.items():
        if all(present(p) for p in mapping.values()):
            continue
        if assets is None:
            with request("https://api.github.com/repos/godotengine/godot-builds/releases/tags/"+TAG,True) as r:
                assets={a["name"]:a for a in json.load(r)["assets"]}
        install(assets,filename,mapping)
    print("Godot OK",BIN)


if __name__=="__main__":
    main()

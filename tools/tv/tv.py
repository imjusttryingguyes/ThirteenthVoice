"""Локальные команды кабинета. Python 3.10+, без дополнительных пакетов."""
from pathlib import Path
from datetime import datetime
import argparse, hashlib, json, os, re, shutil, subprocess, sys, tempfile, time, zipfile

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art/experiments/cabinet_3d"
GAME = ART / "game"
HERE = Path(__file__).resolve().parent
OUT = ROOT / ".tv"
LOG = OUT / "logs"
BUILD = OUT / "build"
VIEWS = OUT / "views"
FRAMES = ("room", "dialog", "near")
os.environ["PYTHONUTF8"] = "1"
os.environ["GODOT_SILENCE_ROOT_WARNING"] = "1"
for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, "reconfigure"):
        stream.reconfigure(encoding="utf-8", errors="replace")


def settings():
    path = OUT / "config.json"
    return json.loads(path.read_text(encoding="utf-8-sig")) if path.exists() else {}


def tool(name, optional=False):
    value = os.getenv("TV_" + name.upper()) or settings().get(name)
    if value:
        p = Path(os.path.expandvars(value)).expanduser()
        if not p.is_absolute():
            p = ROOT / p
        if p.is_file():
            return str(p)
        if optional:
            return None
        raise ValueError(f"Проверьте путь {name} в .tv/config.json или TV_{name.upper()}")
    if name == "godot":
        for p in (OUT / "bin").glob("Godot_v4.8-stable_win64_console.exe"):
            return str(p)
    for cmd in (["godot4", "godot"] if name == "godot" else [name]):
        if shutil.which(cmd):
            return shutil.which(cmd)
    if os.name == "nt" and name == "blender":
        paths = Path(os.getenv("ProgramFiles", "C:/Program Files")) / "Blender Foundation"
        for p in sorted(paths.glob("Blender */blender.exe"), reverse=True):
            return str(p)
    if optional:
        return None
    raise ValueError(f"Не найден {name}. Задайте TV_{name.upper()} или .tv/config.json")


def brief(cmd):
    try:
        r = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           encoding="utf-8", errors="replace", timeout=25)
        return r.stdout.strip() if not r.returncode else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def run(tag, cmd, *, env=None, marker=None, timeout=300):
    path = LOG / (tag + ".log")
    start = time.monotonic()
    with path.open("wb") as log:
        proc = subprocess.run(list(map(str, cmd)), cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                              timeout=timeout, env=env)
    data = path.read_text(encoding="utf-8", errors="replace")
    errors = [s for s in data.splitlines() if re.search(
        r"(^|\s)(?:SCRIPT ERROR|SHADER ERROR|ERROR):|Traceback \(most recent call last\)",s)]
    if proc.returncode or errors or (marker and marker not in data):
        print("\n".join(s[:260] for s in (errors or data.splitlines()[-4:])[:5]))
        raise RuntimeError(f"{tag} · см. {path.relative_to(ROOT)}")
    print(f"OK {tag} · {time.monotonic()-start:.1f} с")
    return data


def godot():
    exe = tool("godot")
    version = brief([exe, "--version"])
    if not version.startswith("4.8.stable"):
        raise ValueError(f"Для кабинета нужен Godot 4.8 stable. Найден {version[:70]}")
    return exe


def status():
    print("Git", brief(["git","branch","--show-current"]) or "—",
          brief(["git","rev-parse","--short","HEAD"]) or "—")
    for n in ["godot","blender","codex","git"]:
        exe = tool(n, True)
        print(n, (brief([exe,"--version"]).splitlines() or ["проверьте запуск"])[0] if exe else "не найден")
    config=Path(os.getenv("CODEX_HOME",Path.home()/".codex"))/"config.toml"
    if config.exists():
        names=re.findall(r'^\s*\[mcp_servers\.([^.\]]+)\]',config.read_text(encoding="utf-8"),re.M)
        print("MCP · записи в config.toml:", ", ".join(names) or "нет", "(без проверки связи)")
    print("LFS",brief(["git","lfs","version"]) or "не найден")
    print("Мастер Марты", "есть" if master().is_file() else "не подключён (для игры не требуется)")
    print("Кабинет", GAME)


def story():
    if sys.flags.optimize:
        raise ValueError("Отключите PYTHONOPTIMIZE для проверок assert")
    run("story",[sys.executable,ROOT/"tests/check_story.py"],marker="STORY DATA OK")
    data = json.loads((GAME/"marta.json").read_text(encoding="utf-8"))
    if data != json.loads((ROOT/"story/marta_b7.json").read_text(encoding="utf-8")):
        raise ValueError("Расхождение game/marta.json и story/marta_b7.json")
    if len(data["options"])!=2 or not all(o["question"].strip() and o["reply"].strip() for o in data["options"]):
        raise ValueError("Проверьте варианты ответа в marta.json")


def check():
    godot()
    for name in ["housekeeper.glb","study.glb","varen.glb","portrait.png"]:
        with (GAME/name).open("rb") as f:
            if f.read(4) != (b"glTF" if name.endswith("glb") else b"\x89PNG"):
                raise ValueError("Проверьте ресурс или Git LFS: "+name)
    story()


def prepare():
    check()
    # Cache the input manifest only after a successful import. Missing caches force a rebuild.
    editor = godot()
    def signature():
        files = sorted(f for f in GAME.rglob("*") if f.is_file() and ".godot" not in f.relative_to(GAME).parts)
        state = [(str(f.relative_to(GAME)), f.stat().st_size, f.stat().st_mtime_ns) for f in files]
        return hashlib.sha256(str((editor, Path(editor).stat().st_mtime_ns, state)).encode()).hexdigest()
    stamp = OUT/"import.sha"
    if stamp.is_file() and stamp.read_text()==signature() and all(any((GAME/".godot/imported").glob(n+"-*.scn")) for n in ("study.glb","housekeeper.glb","varen.glb")):
        print("OK import · кеш")
        return
    run("import",[editor,"--headless","--path",GAME,"--import"])
    stamp.write_text(signature())


def tests(pack=None):
    if not pack:
        prepare()
    prefix = [godot(),"--headless","--fixed-fps","60"]
    prefix += ["--main-pack",pack] if pack else ["--path",GAME]
    tag = "packed-" if pack else ""
    run(tag+"route",prefix+["--","--test"],marker="OK Стол",timeout=55)
    run(tag+"controls",prefix+["-s",ART/"test_controls.gd"],marker="CONTROLS OK",timeout=55)


def capture():
    prepare()
    VIEWS.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        run("capture",[godot(),"--path",GAME,"--audio-driver","Dummy","--resolution","1280x720",
                       "--","--capture"],env=dict(os.environ,TV_VIEWS=str(Path(tmp).resolve())))
        for n in FRAMES:
            f=Path(tmp)/(n+".png")
            if not f.is_file() or f.stat().st_size<1000:
                raise ValueError(f"Нет кадра {n}")
        for n in FRAMES:
            (Path(tmp)/(n+".png")).replace(VIEWS/(n+".png"))
    print(VIEWS)


def compare():
    report=run("compare",[godot(),"--headless","--path",GAME,"-s",HERE/"compare.gd","--",ART,VIEWS],
               marker="COMPARE OK")
    print("\n".join(s for s in report.splitlines() if s.startswith("Δ ")))
    print(VIEWS/"compare.png")


def build(pack_only=False):
    if not pack_only and os.name=="nt" and Path(godot()).parent==OUT/"bin":
        template=OUT/"bin/editor_data/export_templates/4.8.stable/windows_release_x86_64.exe"
        if not template.is_file():
            raise ValueError("Сначала выполните tv.cmd templates (скачивание архива ≈1,3 ГиБ). Для тестов достаточно tv.cmd pack.")
    tests()
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as temp:
        target=Path(temp)
        pck=target/"Cabinet.pck"
        exe=target/"Cabinet.exe"
        run("export",[godot(),"--headless","--path",GAME,
                      "--export-pack" if pack_only else "--export-release","Windows",pck if pack_only else exe])
        if not pack_only:
            with exe.open("rb") as f:
                if f.read(2)!=b"MZ":
                    raise ValueError("Не найден Windows EXE")
        tests(pck)
        if pack_only:
            pck.replace(BUILD/"preview.pck")
            return
        files=[exe,pck,HERE/"README.txt",HERE/"Godot.txt"]
        archive=target/"Cabinet-Win64.zip"
        with zipfile.ZipFile(archive,"w",zipfile.ZIP_DEFLATED,compresslevel=4) as z:
            for f in files:
                z.write(f,f.name)
        with zipfile.ZipFile(archive) as z:
            if z.testzip():
                raise ValueError("Архив повреждён")
        for f in [exe,pck,archive]:
            f.replace(BUILD/f.name)
        print(BUILD/archive.name)


def master():
    p=Path(os.environ.get("TV_MARTA") or settings().get("marta",".tv/private/Marta.blend"))
    return ROOT/p


def export(asset, apply):
    blender=tool("blender")
    if asset=="hero":
        script,names="heir.py",["game/varen.glb","Varen.blend"]
        src=[]
    else:
        script,names="export.py",["game/housekeeper.glb","game/study.glb"]
        if not master().is_file():
            raise ValueError("Укажите TV_MARTA или положите постановку в .tv/private/Marta.blend")
        src=[master()]
    dst=OUT/"preview"/asset
    dst.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as temp:
        work=Path(temp)
        (work/"game").mkdir()
        shutil.copy2(ART/script,work/script)
        run(asset,[blender,"-b",*src,"--python-exit-code","1","-P",work/script],timeout=900)
        for name in names:
            with (work/name).open("rb") as f:
                if f.read(4)!=(b"glTF" if name.endswith(".glb") else b"BLEN"):
                    if name.endswith(".glb") or (work/name).stat().st_size<2048:
                        raise ValueError("Неверный экспорт "+name)
        for name in names:
            (work/name).replace(dst/Path(name).name)
    if not apply:
        print(f"Просмотр {dst} · для замены добавьте --apply")
        return
    backup=OUT/"backups"/datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    backup.mkdir(parents=True)
    for name in names:
        shutil.copy2(ART/name,backup/Path(name).name)
    try:
        for name in names:
            shutil.copy2(dst/Path(name).name,ART/name)
        tests()
    except BaseException:
        for name in names:
            shutil.copy2(backup/Path(name).name,ART/name)
        print("Возвращены прежние файлы. Повторите импорт.")
        raise
    print("Копия",backup)


def main():
    parser=argparse.ArgumentParser(description="Тринадцатый голос · локальная разработка")
    parser.add_argument("command",choices="status check story codex templates run editor test capture visual-test compare build pack export".split())
    parser.add_argument("asset",nargs="?",choices=["hero","cabinet"])
    parser.add_argument("--apply",action="store_true")
    a=parser.parse_args()
    LOG.mkdir(parents=True,exist_ok=True)
    (OUT/".gdignore").touch()
    if a.command=="export":
        if not a.asset: parser.error("export hero | cabinet")
        export(a.asset,a.apply)
    elif a.apply or a.asset: parser.error("Лишний аргумент")
    elif a.command=="templates":
        subprocess.run([sys.executable,str(HERE/"setup_windows.py"),"--templates"],check=True)
    elif a.command=="codex":
        # Interactive only. Don't send tasks, grant permissions or alter global configuration.
        sys.exit(subprocess.call([tool("codex"),"--cd",str(ROOT)],cwd=ROOT))
    elif a.command in ("run","editor"):
        prepare()
        subprocess.Popen([godot(),"--path",str(GAME)]+(["--editor"] if a.command=="editor" else []),
                         cwd=GAME)
    elif a.command=="visual-test":
        capture()
        compare()
    elif a.command=="pack": build(True)
    else:
        {"status":status,"check":check,"story":story,"test":tests,"build":build,
         "capture":capture,"compare":compare}[a.command]()


if __name__=="__main__":
    try: main()
    except (OSError,ValueError,KeyError,RuntimeError,subprocess.SubprocessError) as exc:
        print("ОШИБКА",exc,file=sys.stderr)
        sys.exit(1)

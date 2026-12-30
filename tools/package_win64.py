"""Windows x86_64 local build. Run with Python 3.10+ from the repository root.

python -X utf8 tools/package_win64.py freeze
python -X utf8 tools/package_win64.py build --snapshot <snapshot directory>
python -X utf8 tools/package_win64.py repack --run <verified build directory>
All mutable inputs and results stay under build/gudao-win64/. No installation.
"""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess as sp
import uuid
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "build/gudao-win64"
CACHE = BASE / "cache"
VERSION = "4.3.stable.official.77dcf97d8"
DEFAULT = Path(os.environ.get("LOCALAPPDATA", "")) / (
    "Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/"
    "Godot_v4.3-stable_win64_console.exe")
ATLAS = "assets/painted_world/ATLAS.json"
FX_SOURCE = "assets/fx/attacks/SOURCE.json"
WEATHER_ICONS = "assets/ui/weather"
SHANGHAI = dt.timezone(dt.timedelta(hours=8))


def digest(path, algorithm="sha256"):
    h = hashlib.new(algorithm)
    with path.open("rb") as f:
        for block in iter(lambda: f.read(2**20), b""):
            h.update(block)
    return h.hexdigest()


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def require(ok, detail):
    if not ok:
        raise RuntimeError(detail)


def inputs(source):
    paths = [source / x for x in ("project.godot", "main.tscn", ATLAS)]
    # Only ship runtime modules. Development scenes and suites live under tests/.
    paths.extend(p for p in (source / "scripts").rglob("*.gd")
                 if re.fullmatch(r"[A-Z][A-Za-z0-9_]+\.gd", p.name))
    fx = source / "assets/fx"
    extras = []
    if (source / "assets/regions").is_dir():
        extras.append("regions")
    if (source / "assets/living").is_dir():
        extras.append("living")
    if (source / "assets/landscape").is_dir():
        extras.append("landscape")
        if (source / "assets/landscape/maps").is_dir():
            extras.append("landscape/maps")
    if fx.is_dir():
        extras.append("fx")
    if (fx / "attacks").is_dir():
        extras.append("fx/attacks")
        paths.extend(fx / "attacks" / name for name in ("SOURCE.json", "REEBOO-LICENSE.txt"))
    icons = source / WEATHER_ICONS
    if icons.is_dir():
        notice = icons / "SOURCE.json"
        manifest = json.loads(notice.read_text(encoding="utf-8"))
        paths.append(notice)
        require(manifest["license"] == "MIT" and "MIT.txt" in manifest["files"], "Missing icon license")
        for name, entry in manifest["files"].items():
            require(name == "MIT.txt" or re.fullmatch(r"[a-z0-9_]+\.svg", name), name)
            require(digest(icons / name) == entry["sha256"], f"Changed icon or license: {name}")
            paths.append(icons / name)
            if name.endswith(".svg"):
                paths.append(icons / (name + ".import"))
    for folder in (*extras, "character_library", "gu/painted", "items/painted", "painted_world",
                   "people", "people/canon", "shang_city", "ui", "wildlife", "wildlife/painted"):
        for p in (source / "assets" / folder).iterdir():
            if re.fullmatch(r"[a-z0-9_]+\.(png|jpg|gdshader)", p.name):
                paths.append(p)
                if p.suffix in (".png", ".jpg"):
                    paths.append(p.with_suffix(p.suffix + ".import"))
    for p in paths:
        require(p.is_file() and p.resolve() == p.absolute(), f"Missing or redirected input {p}")
    names = {p.relative_to(source).as_posix() for p in paths}
    for p in paths:
        if p.suffix not in {".gd", ".tscn", ".godot"}:
            continue
        for asset in re.findall(r'["\']res://(assets/[A-Za-z0-9_./-]+\.(?:png|jpg|svg|gdshader))["\']',
                                p.read_text(encoding="utf-8")):
            require(asset in names, f"Missing runtime asset {asset} referenced by {p.name}")
    return sorted(names)


def freeze():
    source = ROOT / "godot"
    now = dt.datetime.now(SHANGHAI)
    out = BASE / "snapshots" / now.strftime("%Y%m%d-%H%M%S-%f")
    project = out / "project"
    names = inputs(source)
    hashes = {}
    for name in names:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / name, target)
        hashes[name] = digest(target)
    require(names == inputs(source) and all(digest(source / k) == v for k, v in hashes.items()),
            "Inputs changed while copying. Run freeze again.")
    manifest = out / "files.sha256"
    manifest.write_bytes("".join(f"{v}  {k}\n" for k, v in hashes.items()).encode())
    meta = dict(start=now.isoformat(), verified=dt.datetime.now(SHANGHAI).isoformat(),
                git_base=sp.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
                source="working tree including uncommitted changes", files=len(hashes),
                sha256=digest(manifest))
    write_json(out / "snapshot.json", meta)
    print(out, meta, flush=True)
    return out

TPZ = "Godot_v4.3-stable_export_templates.tpz"
DOWNLOAD = "https://github.com/godotengine/godot-builds/releases/download/4.3-stable/"
TPZ_SHA512 = ("476366caf0fd45a8f24136cf9cf1dc0bc2b96f7c82d53e5f82200b55aefd07b2"
              "86d283fd6f1ce29e0de70648c5a51d3b12f96c6d4fafd4e8c4878ecda6406d6a")
TRIAL_DIR = "Godot/app_userdata/Gudao-Win64-Trial"
EXE = "Gudao.exe"
PRESET = """[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="assets/painted_world/ATLAS.json"
exclude_filter=""
export_path=""
script_export_mode=2
[preset.0.options]
custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
application/export_angle=2
application/export_d3d12=2
"""

# Pull full attributions with license bodies from this exact engine, including bundled libraries.
NOTICES = r'''extends SceneTree
func _initialize():
    var out := OS.get_cmdline_user_args()[0]
    var file := FileAccess.open(out, FileAccess.WRITE)
    file.store_line(Engine.get_license_text())
    for item in Engine.get_copyright_info():
        file.store_line("\n=== " + item.name + " ===")
        for part in item.parts:
            for line in part.copyright:
                file.store_line("Copyright " + line)
            file.store_line("License: " + part.license)
            file.store_line("Files: " + ", ".join(part.files))
    var licenses := Engine.get_license_info()
    for name in licenses:
        file.store_line("\n=== " + name + " ===\n" + licenses[name])
    file.close()
    quit()
'''


def isolated(folder):
    folder.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        env[key] = str(folder)
    for key in list(env):
        if key.startswith("GODOT_"):
            del env[key]
    return env


def execute(log, args, env):
    print(log.name, flush=True)
    with log.open("wb") as f:
        rc = sp.run([str(a) for a in args], cwd=log.parent, stdout=f, stderr=sp.STDOUT,
                    timeout=360, env=env, creationflags=sp.CREATE_NO_WINDOW).returncode
    output = log.read_text(encoding="utf-8", errors="replace")
    require(not rc and not re.search(r"(?im)(?:SCRIPT ERROR|Parse Error|^ERROR:|^FATAL:|failed to load)", output),
            f"{log} (exit {rc})\n{output[-1800:]}")
    return output


def prepare(run, editor, tpz):
    engine = run / "engine"
    engine.mkdir()
    app = editor.with_name(editor.name.removesuffix("_console.exe") + ".exe")
    require(editor.name.endswith("_console.exe"), "Use the 4.3 Win64 console executable")
    for src in (editor, app):
        shutil.copyfile(src, engine / src.name)
    (engine / "_sc_").touch()
    env = isolated(run / "appdata")
    console = engine / editor.name
    version = execute(run / "version.log", [console, "--version"], env).strip()
    require(version == VERSION, version)
    require(digest(tpz, "sha512") == TPZ_SHA512, "Godot 4.3-stable template SHA-512 mismatch")
    dest = engine / "editor_data/export_templates/4.3.stable"
    dest.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(tpz) as z:
        for name in ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe", "version.txt"):
            (dest / name).write_bytes(z.read("templates/" + name))
    require((dest / "version.txt").read_text().strip() == "4.3.stable", "Wrong template version")
    return console, env, dest / "windows_release_x86_64.exe"


def stage(snapshot, run):
    manifest = snapshot / "files.sha256"
    meta = json.loads((snapshot / "snapshot.json").read_text(encoding="utf-8"))
    require(digest(manifest) == meta["sha256"], "Snapshot manifest changed")
    hashes = {k: v for v, k in (line.split("  ", 1) for line in manifest.read_text().splitlines())}
    source = snapshot / "project"
    require(list(hashes) == inputs(source) and meta["files"] == len(hashes), "Snapshot file set changed")
    project = run / "project"
    for k, v in hashes.items():
        target = project / k
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / k, target)
        require(digest(target) == v, f"Snapshot changed: {k}")
    # Scope only this staged build's user:// to the local trial, including legacy import.
    config = project / "project.godot"
    text = re.sub(r"(?m)^config/(use_custom_user_dir|custom_user_dir_name)(\.[^=\n]+)?=.*\n?", "",
                  config.read_text(encoding="utf-8"))
    require(text.count("[application]") == 1, "Cannot isolate trial saves")
    config.write_text(text.replace("[application]", '[application]\nconfig/use_custom_user_dir=true\n'
                                   f'config/custom_user_dir_name="{TRIAL_DIR}"'), encoding="utf-8")
    (project / "export_presets.cfg").write_text(PRESET, encoding="utf-8")
    return project, meta, hashes


def audit(run, folder, hashes, template):
    """Read the Godot 4.3 unencrypted PCK directory, including dynamically loaded resources."""
    exe = folder / EXE
    require(digest(exe) == digest(template), "Unexpected template executable")
    with exe.open("rb") as f:
        f.seek(60)
        f.seek(struct.unpack("<I", f.read(4))[0])
        require(f.read(6) == b"PE\0\0\x64\x86", "Not AMD64 PE")
    required = {"main.tscn.remap", "project.binary", ".godot/global_script_class_cache.cfg",
                ".godot/uid_cache.bin", ATLAS}
    for k in hashes:
        if k.endswith(".gd"):
            required.update((k + "c", k + ".remap"))
        if k in (FX_SOURCE, WEATHER_ICONS + "/SOURCE.json") or k.endswith((".gdshader", ".png.import", ".jpg.import", ".svg.import")):
            required.add(k)
    with (folder / "Gudao.pck").open("rb") as f:
        sig, fmt, major, minor, patch, flags, base = struct.unpack("<4s5IQ", f.read(32))
        require((sig, fmt, major, minor, patch, flags) == (b"GDPC", 2, 4, 3, 0, 0), "PCK header")
        f.seek(96)
        files = {}
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            raw = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode()
            name = raw.removeprefix("res://")
            offset, size, md5, mode = struct.unpack("<QQ16sI", f.read(36))
            require(raw.startswith("res://") and name not in files and mode == 0, raw)
            files[name] = (base + offset, size, md5)
        for name, (offset, size, md5) in files.items():
            f.seek(offset)
            content = f.read(size)
            require(len(content) == size and hashlib.md5(content).digest() == md5, name)
            if name in (ATLAS, FX_SOURCE, WEATHER_ICONS + "/SOURCE.json"):
                require(hashlib.sha256(content).hexdigest() == hashes[name], f"{name} differs")
            if name.endswith((".png.import", ".jpg.import", ".svg.import")):
                path = re.search(rb'path="res://(\.godot/imported/[a-z0-9_]+\.(?:png|jpg|svg)-[a-f0-9]+\.ctex)"', content)
                require(path, name)
                required.add(path[1].decode())
            if name == "main.tscn.remap":
                path = re.search(rb'path="res://(\.godot/exported/\d+/export-[a-f0-9]+-main\.scn)"', content)
                require(path, name)
                required.add(path[1].decode())
        require(required == files.keys(), f"Unexpected or missing PCK paths: {required ^ files.keys()}")
    (run / "pck-entries.txt").write_text("\n".join(sorted(files)) + "\n", encoding="utf-8")
    return len(files)


def zip_trial(run, folder, meta):
    guide = f"""蛊道修仙    |    Windows x86_64 本地试玩
快照 {meta['start'][:19].replace('T', ' ')}（北京时间）    {meta['sha256'][:12]}

解压整个文件夹，双击 Gudao.exe。请让 Gudao.pck 与它保持同名、同目录。
无需安装 Godot 或 Python。请使用支持 OpenGL 3.3 的显卡驱动和可显示中文的系统字体。

点击「新建角色」，从十二套形貌中挑选一套，输入 1 至 16 字的名字，创建后点击「开始游戏」。
按 C 看人物、气脉和身体状态。形貌不影响资质或装备。
点「街坊往来」查看亲身经历的相遇，点街区可在五域全图中查访旧识。
你从凡人起步，最高可修至五转巅峰。按 Q 查看开窍指引，前往地下溶洞花海。
WASD 或方向键移动，E 交互，I 打开背包，M 查看山志，Esc 返回或暂停。
按 T 或点击左上角的时段和天气，查看五域预报。点任一格了解影响和避险办法，再按 T 返回。
青茅历 180 秒过一日，每 30 秒更新一档天气。恶劣天气提前 8 秒预警。遇毒雨可进屋，海啸时尽快靠岸。
可在暂停菜单保存并返回角色选择。角色陨落后无法继续，请留意气血。

按 M，选择「五域全图」。滚轮缩放、拖动移图，点地名查看行路，再标记地表目的地。
在「全部条目」下可以检索原创地点。点域名可查各域详细图志和出处。
在「街坊寻访」下输入「阿箬」或「西漠 修井匠」。选姓名后可标记当地驿站或店主的柜台。
到山南驿找驿使，按 E 问人或捎信。带信时按 C 可再找收信人。送达后可回去转告寄信人。
天晴时，早上去古月青竹作坊看林正青教徒弟收篓口，中午去青茅茶楼东侧听街坊聊天。
去青茅茶楼找桂娘，选一碗常沏、清饮或浓煎。下次进门，她还记得你的口味。
在「街坊寻访」搜何明烛，去东海听潮港问他惦记着什么。扎鱼灯、折船灯，或者留给他自己选。
等他上工做完，午后去灯影茶楼外看叶照水收灯。隔天再等他们碰面，就能听到这盏灯的后话。
在宝月绿洲，霍焰也想送徒弟弯弯一件东西。按 C 打开「街坊往来」，找回曾经相识的人。
十九处街区的茶馆可歇脚，工坊可加工猎获。受伤、遇险或店铺损毁都会影响街坊行程。
搜「归帆埠」并按回车，点「街巷」可看鱼市、船舍和草药屋。点房屋后选择「标记门前」。
搜「赌石坊」可从商量山预览「商区街图」。到达山门按 E 进城，城内按 M 选门牌引路，从南门驿站返程。
在「在售补给」中输入「月兰花瓣」，可按直线距离查找营业的店铺，查看售价和每包份量。
金色行路指引会循商路和浮标规划去向，按 WASD 自行前进。可在山川地表切换直线指引。
五域陆地相连。经过界壁会减速，进入东海未结冰的海面会自动行舟，靠岸即可下船。
在城镇靠近有门牌的房屋按 E 进屋，找柜台问路、买补给或包扎。营地首次补给按角色记录。
地图中的距离、部分方位、街市布局与资源均为游戏设计。无主线章节解锁要求。

试玩存档独立保存在 %APPDATA%\\Godot\\app_userdata\\Gudao-Win64-Trial\\characters
同一 Windows 用户下的本系列试玩包共用此目录。删除解压文件夹会保留存档。

本项目为《蛊真人》题材的非官方本地试玩。设定与人物参考原著，画面含生成式美术及程序绘制。
项目代码未指定统一开源许可。Godot 4.3 及其第三方组件的许可和署名见 Godot-LICENSES.txt。
"""
    if (run / "project/assets/regions").is_dir():
        guide += "\n五域地表采用 Poly Haven 发布的 CC0 纹理，在运行时缩放、取样和叠色。\n"
        guide += "Aerial Beach 01  Sergej Majboroda  https://polyhaven.com/a/aerial_beach_01\n"
        guide += "Sandy Gravel 02  Jarod Guest  https://polyhaven.com/a/sandy_gravel_02\n"
        if (run / "project/assets/regions/wood_planks.jpg").is_file():
            guide += "Wood Planks  Rob Tuytel  https://polyhaven.com/a/wood_planks\n"
    attacks = run / "project/assets/fx/attacks"
    if attacks.is_dir():
        source = json.loads((attacks / "SOURCE.json").read_text(encoding="utf-8"))
        guide += f"\n攻击特效序列图由 {source['author']} 提供，CC BY 4.0  {source['license']}\n"
        guide += "原始图片未修改，游戏内调整播放、颜色、缩放与旋转。\n"
        guide += "".join(f"{item['title']}  {item['source']}\n" for item in source["sheets"])
        guide += "\n电弧参考 Beider 的 Transparent lightning（CC0） https://godotshaders.com/shader/transparent-lightning/\n"
        guide += "月刃改编自 REEBOO Labs 的 fx2d_slash，修改刃缘、大小及强化内刃。\n"
        guide += (attacks / "REEBOO-LICENSE.txt").read_text(encoding="utf-8")
    icons = run / "project" / WEATHER_ICONS
    if icons.is_dir():
        source = json.loads((icons / "SOURCE.json").read_text(encoding="utf-8"))
        guide += f"\n天气图标取自 {source['title']} {source['version']}，游戏内着色和组合。{source['source']}\n"
        guide += (icons / "MIT.txt").read_text(encoding="utf-8")
    (folder / "启动说明.txt").write_text(guide, encoding="utf-8-sig")
    return archive_files(run, folder, meta)


def archive_files(run, folder, meta):
    name = "Gudao-Win64-" + meta["start"][:10].replace("-", "") + "-" + meta["sha256"][:8]
    files = sorted(folder.iterdir())
    require({p.name for p in files} == {EXE, "Gudao.pck", "Godot-LICENSES.txt", "启动说明.txt"}, files)
    licenses = (folder / "Godot-LICENSES.txt").read_text(encoding="utf-8")
    require("Godot Engine contributors" in licenses and "Permission is hereby granted" in licenses
            and len(licenses) > 50000, "Missing notices")
    archive = run / (name + ".zip")
    date = dt.datetime.fromisoformat(meta["start"]).timetuple()[:6]
    with zipfile.ZipFile(archive, "x") as z:
        for p in files:
            info = zipfile.ZipInfo(f"{folder.name}/{p.name}", date)
            info.compress_type = zipfile.ZIP_DEFLATED
            with z.open(info, "w") as dest, p.open("rb") as src:
                shutil.copyfileobj(src, dest, 2**20)
    outputs = {p.relative_to(run).as_posix(): dict(bytes=p.stat().st_size, sha256=digest(p))
               for p in [archive, *files]}
    (run / "SHA256SUMS.txt").write_text("".join(f"{v['sha256']}  {k}\n" for k,v in outputs.items()),
                                      encoding="utf-8")
    print(archive, outputs, flush=True)
    return archive, outputs


def verify(run, archive, outputs):
    qa = run / "qa"
    qa.mkdir()
    unpack = qa / "解压试玩"
    user = qa / "user"
    env = isolated(user)
    with zipfile.ZipFile(archive) as z:
        require(sorted(z.namelist()) == sorted(set(outputs) - {archive.name}), "ZIP members")
        z.extractall(unpack)
    exe = unpack / "Gudao-Win64" / EXE
    data = user / TRIAL_DIR
    def compare():
        for key, item in outputs.items():
            if key != archive.name:
                require(digest(unpack / key) == item["sha256"], f"Unpacked hash differs: {key}")
        require(len(list(exe.parent.iterdir())) == 4, "Unexpected files inside game folder")
    compare()
    weather_notice = run / "project" / WEATHER_ICONS / "MIT.txt"
    if weather_notice.is_file():
        guide = (exe.parent / "启动说明.txt").read_text(encoding="utf-8-sig")
        require("Pixelarticons" in guide and weather_notice.read_text(encoding="utf-8") in guide,
                "Extracted build is missing the weather icon notice")
    cmd = [exe, "--resolution", "1280x720"]
    boot = execute(qa / "boot.log", cmd + ["--", "--startup-report", "--exit-after-report"], env)
    require("GUDAO_STARTUP_READY" in boot and (data / "logs/godot.log").is_file(), "Menu or isolation failed")
    script = Path(__file__).with_name("package_win64_smoke.gd").resolve()
    shutil.copyfile(script, qa / script.name)
    report = {"boot": True, "isolated_user": str(data), "input": "external SceneTree, viewport and key events"}
    for phase in ("first", "restart"):
        log = execute(qa / (phase + ".log"), cmd + ["--script", qa / script.name, "--",
                                                   qa.as_posix(), data.as_posix(), phase], env)
        marker = re.search(rf"WIN64_SMOKE {phase} checked=([1-9]\d*) failures=\[\]", log)
        require(marker and "PASS release x86_64" in log and "PASS isolated user directory" in log, log)
        report[phase] = int(marker[1])
        files = list((data / "characters").glob("*.json"))
        require(len(files) == 1, "Unexpected number of characters")
        save = json.loads(files[0].read_text(encoding="utf-8"))
        require(save["version"] == 8 and save["profile"]["name"] == "青竹行客"
                and save["profile"].get("likeness") == "straw" and save["play_time"] > 0,
                "Character did not persist")
        people = save["population"]["people"]
        require(len(people) == 111 and sum(k.startswith("neighbor_") for k in people) == 76
                and "streets" in save["population"] and len(save["wildlife"]["slots"]) == 102,
                "Missing residents or ecology in saved world")
        craft = save["population"]["streets"]["keepsakes"]["neighbor_e_lantern_0"]
        require(craft.get("thanks") and craft["own"] and craft["choice"] == 0
                and 1.99999 <= craft["progress"] < 8 and craft["day"] == -1,
                "Lantern progress or reason did not persist")
        report[phase + "_lantern"] = craft
        if phase == "first":
            report["position"] = save["position"]
            report["character"] = files[0].name
        else:
            require(report["position"] == save["position"] and report["character"] == files[0].name,
                    "Wrong position or character after reload")
    for path in (data / "logs").glob("*.log"):
        require(not re.search(r"(?im)SCRIPT ERROR|Parse Error|^ERROR:|^FATAL:",
                              path.read_text(encoding="utf-8", errors="replace")), path)
    shots = sorted(qa.glob("*.png"))
    expected_shots = {
        "00-loading", "01-menu", "02-roster", "03-world", "03b-weather", "04-walk", "05-bag", "06-map",
        "06b-atlas", "06b1-painting", "06b1-city", "06b2-supplies", "06c-port", "06c1-street", "06c2-clinic",
        "06d-route", "07-restart", "08-resume", "01b-portrait", "04b-character", "06b1-visitor",
    }
    require({p.stem for p in shots} == expected_shots, "Missing or unexpected screenshot")
    for shot in shots:
        with shot.open("rb") as f:
            f.seek(16)
            require(struct.unpack(">II", f.read(8)) == (1280,720), shot)
    report["screenshots"] = [s.name for s in shots]
    compare()
    return report


def export_release(snapshot, editor, tpz):
    run = BASE / "runs" / (dt.datetime.now(SHANGHAI).strftime("%Y%m%d-%H%M%S-") + uuid.uuid4().hex[:6])
    run.mkdir(parents=True)
    print("BUILD", run, flush=True)
    project, meta, hashes = stage(snapshot, run)
    console, env, template = prepare(run, editor, tpz)
    folder = run / "Gudao-Win64"
    folder.mkdir()
    lic = run / "licenses.gd"
    lic.write_text(NOTICES, encoding="utf-8")
    cmd = [console, "--headless", "--path", project]
    execute(run / "import.log", cmd + ["--import"], env)
    execute(run / "export.log", cmd + ["--export-release", "Windows Desktop", folder / EXE], env)
    execute(run / "notices.log", cmd + ["--script", lic, "--", folder / "Godot-LICENSES.txt"], env)
    count = audit(run, folder, hashes, template)
    archive, outputs = zip_trial(run, folder, meta)
    report = dict(snapshot=str(snapshot), source=meta, godot=VERSION, editor_sha256=digest(console.with_name(
                  console.name.replace("_console.exe", ".exe"))), template_url=DOWNLOAD+TPZ,
                  checksum_source=DOWNLOAD+"SHA512-SUMS.txt", template_sha512=TPZ_SHA512,
                  staged_config_sha256=digest(project / "project.godot"), user_dir=TRIAL_DIR,
                  preset_sha256=digest(project / "export_presets.cfg"), pck_members=count, artifacts=outputs)
    for path in (Path(__file__), Path(__file__).with_name("package_win64_smoke.gd")):
        shutil.copyfile(path, run / path.name)
    write_json(run / "build.json", report)
    return run, archive, outputs, report


def build(snapshot, editor, tpz):
    run, archive, outputs, report = export_release(snapshot, editor, tpz)
    report["qa"] = verify(run, archive, outputs)
    write_json(run / "build.json", report)
    print("PASS", archive, report["qa"], flush=True)


def repack(original):
    """Recreate an accepted archive without reserializing any resources in the editor."""
    report = json.loads((original / "build.json").read_text(encoding="utf-8"))
    require(report["qa"]["boot"] and report["qa"]["first"] and report["qa"]["restart"], "Unverified build")
    dest = BASE / "repacks" / (dt.datetime.now(SHANGHAI).strftime("%Y%m%d-%H%M%S-") + uuid.uuid4().hex[:6])
    dest.mkdir(parents=True)
    folder = dest / "Gudao-Win64"
    folder.mkdir()
    for name in (EXE, "Gudao.pck", "启动说明.txt", "Godot-LICENSES.txt"):
        path = folder / name
        shutil.copyfile(original / folder.name / name, path)
        require(digest(path) == report["artifacts"][folder.name + "/" + name]["sha256"], name)
    archive, outputs = archive_files(dest, folder, report["source"])
    require(outputs == report["artifacts"], "ZIP hash differs, check Python and zlib versions")
    write_json(dest / "repack.json", dict(source=str(original), artifacts=outputs, identical=True))
    print("IDENTICAL", archive)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("freeze", "build", "repack"))
    parser.add_argument("--run", type=Path, help="Previously verified build directory for repack")
    parser.add_argument("--snapshot", type=Path, help="Pinned directory previously produced by freeze")
    parser.add_argument("--godot", type=Path, default=DEFAULT, help="Godot 4.3 Win64 console exe")
    parser.add_argument("--templates", type=Path, default=CACHE / ("verified-" + TPZ),
                        help="Official standard template TPZ from " + DOWNLOAD + TPZ)
    args = parser.parse_args()
    if args.action == "freeze":
        freeze()
    elif args.action == "repack":
        if not args.run:
            parser.error("Pass --run to identify a verified build.")
        repack(args.run.resolve())
    else:
        if not args.snapshot:
            parser.error("Pass --snapshot to pin the build inputs.")
        if not args.templates.is_file():
            parser.error("Supply the official 4.3 archive with --templates. Source: " + DOWNLOAD + TPZ)
        build(args.snapshot.resolve(), args.godot.resolve(), args.templates.resolve())


if __name__ == "__main__":
    main()

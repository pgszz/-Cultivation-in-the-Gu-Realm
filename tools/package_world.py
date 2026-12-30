"""Create verified offline map and Win64 bundles from matching isolated builds."""

import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import struct
import zipfile

import build_atlas
from package_win64 import ROOT, digest, inputs, require

SHEETS = {
    "world": ("五域山河全图", 6400, 5480, 206),
    "streets": ("五域街巷门牌", 6400, 5160, 130),
    "gallery": ("五域地标图鉴", 6400, 5680, 203),
    "north": ("北原山川图", 6400, 3000, 21),
    "central": ("中洲山河图", 6400, 3320, 27),
    "south": ("南疆三江图", 6400, 5560, 99),
    "west": ("西漠绿洲图", 2560, 7480, 29),
    "east": ("东海航路图", 2560, 7480, 30),
    "city": ("商家城街图", 2000, 1400, 6),
}
TRIPS = {
    "trip_first": ("01 古月山寨至归帆埠", "house:home", "e_sail", 1254),
    "trip_north": ("02 商量山经中洲至葛家营地", "shangliang", "ge_camp", 1979),
    "trip_sea": ("03 归帆埠至望鲸岬", "e_sail", "e_horn", 2130),
    "trip_coast": ("04 东海草药屋至西漠香料铺", "house:road_e_sail_clinic", "house:road_w_shalang_shop", 2446),
    "trip_street": ("05 归帆埠鱼市至船舍", "house:road_e_sail_shop", "house:road_e_sail_inn", 11),
    "city_directions": ("06 商家城行客栈至百货商楼", "inn", "market", None),
}
SCENES = {
    "five_overview": "01 五域全图", "five_painting": "02 山水画卷",
    "five_guided_chart": "03 跨域行路", "five_guided_walk": "04 古月山寨启程",
    "five_bai_hall": "05 白家寨会客楼", "five_xiong_hall": "06 熊家寨会客楼",
    "five_wanshe": "07 南疆万蛇山", "five_flow_blue": "08 赤碧交汇",
    "five_flow_yellow": "09 赤黄交汇", "five_s_trade": "10 南疆童家寨",
    "five_ge_camp": "11 北原葛家营地", "five_c_diyuan": "12 中洲地渊",
    "five_c_dijun": "13 中洲帝君城", "five_w_shalang": "14 西漠沙狼城",
    "five_e_sail": "15 东海归帆埠", "five_ship": "16 乱流海域行舟",
    "five_e_mirror": "17 照影海域", "five_e_rainbow": "18 彩虹岛",
    "five_door": "19 街巷门牌", "five_petals": "20 查全域月兰花瓣",
    "five_supply_search": "21 从货品找到店铺", "five_room_road_e_village_shop": "22 南村鱼市室内",
    "five_shop": "23 沙狼城香料铺", "shang_guide": "24 商家城指南",
    "shang_routed": "25 从行客栈到赌石坊",
    "living_choose": "26 十二套形貌", "living_letter": "27 人物与托信",
    "living_roster": "28 访古月街坊", "living_work": "29 青竹作坊",
    "living_master": "30 篾匠林正青", "living_apprentice": "31 学徒阿箬",
    "living_tea_meet": "32 茶楼外的闲谈", "living_tea_reply": "33 徒弟的回答",
    "living_station": "34 山南驿托信", "living_delivered": "35 亲手交给收信人",
    "living_reply": "36 带回口信", "living_order": "37 给小苓做药篓",
    "living_handoff": "38 茶楼交货", "living_receipt": "39 采药人的回话",
    "living_resident": "40 西漠修井匠", "ecology_deer": "41 山野鹿群",
    "ecology_alarm": "42 同伴示警", "ecology_hunt": "43 荒野追猎",
    "living_contacts": "44 街坊往来", "living_offer": "45 这回让我来",
    "living_kindness": "46 阿箬包扎伤口", "living_memories": "47 记在往来簿里",
    "living_keeper": "48 桂娘的矮凳", "living_brew": "49 选茶与试算",
    "living_tea_shop": "50 走进青茅茶楼", "living_usual": "51 记得上回的茶",
    "living_inspect": "52 林正青的行程", "living_lantern_choice": "53 何明烛的心事",
    "living_lantern_give": "54 听潮港送灯", "living_lantern_reply": "55 叶照水接过鱼灯",
    "living_lantern_memory": "56 还记得那句话", "living_lantern_night": "57 岸边的鱼灯",
    "living_glass_choice": "58 霍焰的琉璃", "living_neighbor_w_baoyue_1": "59 磨珠人弯弯",
    "living_lantern_again": "60 后来又在茶楼相遇", "living_lantern_after": "61 那条鱼游到了哪儿",
    "living_lantern_follow": "62 叶照水说起那晚的星光",
    "living_lantern_work": "63 扎灯坊的早晨", "living_lantern_pass": "64 递出鱼灯",
    "living_study": "65 近看何明烛", "living_study_close": "66 接鱼尾",
    "living_study_gift": "67 叶照水提灯", "living_study_gift_close": "68 摇尾鱼灯",
    "living_study_pupil": "69 阿箬编篓", "living_study_pupil_close": "70 跟师父学收口",
    "living_study_keeper": "71 青茅茶楼的桂娘",
}
GAME = ("Gudao.exe", "Gudao.pck", "启动说明.txt", "Godot-LICENSES.txt")
MAP_GUIDE = """蛊道修仙  ·  五域行图
青茅山前期　 /　 地图版本 11

先把文件夹完整解压。双击「五域行图.html」，以浏览器打开即可离线查图。
点「山水画卷」看方位，点「图鉴」按图找 203 处地标。输入地名或别称，按回车定位。
可拖动、滚轮或双指缩放。点「试走古月山寨至归帆埠」可先看一条跨域行程。
想找自己所在的位置，请在搜索框输入游戏小地图上的地表坐标，如「839,332」，按回车。青环标出该格。
输入「839,332 月兰花瓣」可按直线距离查附近的补给。初始货单和直线格距仅供参考。
也能先选一地设为起点，再选另一地「前往这里」，点「沿途」查看附近的补给营地和地标，或将整段行程保存成图。

「地图」中有九幅 PNG。打开行图里的「读图与导出」也可另存高清或半尺寸的单图。建议先打开「五域山河全图」，再按需要放大各域详图。
「行程示例」中有六条路。可先看南疆至东海的行程，再看途经中洲的北上商路和东海航线。
「五域街巷门牌」收录 19 幅街区近景与 130 处入口，坐标指向门前。搜索街坊姓名可查到他所在街区的驿站，实际行踪可在游戏里的驿站标记。
「五域地标图鉴」按域列出所有可踏查点的插画、用途和游戏坐标。
「商家城街图」使用城内坐标。查「赌石坊」进入商区街图可预览五座商楼与南门之间的走法，选好路线可点「保存引路图」。

离线行图采用初始地图、道路、街巷与固定货单，包含两处游戏内需要实际发现的洞口。
本文件不会读取或改变角色存档。实际营业状况、已探索范围和房屋毁损以游戏为准。

本作为《蛊真人》题材的非官方游戏。取材以正文中的地名与相对关系为限。
有原著依据的 118 个踏查点和 46 条关联记录可在图上查出处，另有 85 个游戏地点。
坐标比例、商路、各域街区、物产、界壁宽度与部分落点为本作安排。地图范围限于五域地表及商区附图。
本作含原创生成式插画与游戏内绘制。三种地表纹理采用 Poly Haven 的 CC0 资源。
Sergej Majboroda　Aerial Beach 01　https://polyhaven.com/a/aerial_beach_01
Jarod Guest　Sandy Gravel 02　https://polyhaven.com/a/sandy_gravel_02
Rob Tuytel　Wood Planks　https://polyhaven.com/a/wood_planks
"""
GAME_GUIDE = rf"""蛊道修仙  ·  Windows 64 位五域试玩

解压整个文件夹后，打开 Gudao-Win64，双击 Gudao.exe。请让 Gudao.pck 与程序保持同目录。
本地游戏无需安装 Godot。需支持 OpenGL 3.3 的显卡驱动和中文字体。
角色存档与本系列 Windows 试玩包共用，保存在
%APPDATA%\Godot\app_userdata\Gudao-Win64-Trial\characters

第一次出发
新建角色，从凡人起步。按 M 打开山志，点「五域全图」，搜索“归帆埠”并按回车。
点「街巷」，再点鱼市、船舍或草药屋，选择「标记门前」。关闭地图后沿金线走，靠近门牌按 E。
WASD 或方向键移动，滚轮缩放，过界会减速，踏入东海自动行舟，靠岸收帆。
按 M 在「在售补给」中搜索物资或蛊食。月兰花瓣一包 10 份，售价 1 元石。
搜“赌石坊”可预览商区。到商量山按 E 进城，城内按 M 点选门牌，从南门驿站返回出发地。
按 Q 看开窍指引。可自由游历，修为上限为五转巅峰。角色死亡会永久锁档，请留意气血。

走访街坊
新建时可任选十二套形貌，按 C 查看人物。按 M 进入「五域全图」，在「街坊寻访」中搜「阿箬」。
按住 Alt 用左键点街坊，在「近看」里选「拉近」查看衣饰和手上正在做的活。关闭后才恢复游戏时间。
到古月山寨的山南驿找驿使，可以标记本人行踪或接下一封信。带信时可在 C 页重新寻人。
晴天早上到青竹作坊找林正青和阿箬，中午在青茅茶楼东边听他们聊几句。
进茶楼找桂娘，说说店里的事。常沏、清饮和浓煎各一块元石，桂娘会记住她给你泡过的茶。
若你给过阿箬建议，过一天再去问问她手里的药篓，也可以找古月小苓看看她背走了哪一只。
到东海听潮港找何明烛，问问他还惦记着什么。为叶照水挑一盏鱼灯或船灯，也可以由他自己选。
早上等他到工位，午后去灯影茶楼外看两人交接。隔天再听他们碰面，或者事后找本人问起。
西漠宝月绿洲的霍焰想替弯弯留一抹光。问他那块琉璃该怎么磨，听听师徒各自怎么说。
按 C 查看「街坊往来」，点街区可找回旧识。你曾包扎过的街坊也可能在你负伤时伸出援手。
野外留意足迹和兽群动向。猎物会受惊四散，狼和赤狐也会主动捕猎。

「实机画面」收录 {len(SCENES)} 张游戏窗口截图。自动测试使用独立角色并在各处定点取景，画面中的钱款、修为和踏查进度随角色而异。
更多操作和许可见 Gudao-Win64 文件夹中的说明。

"""


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def png(path, width, height):
    with path.open("rb") as f:
        header = f.read(24)
        f.seek(-12, 2)
        tail = f.read(12)
    require(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR"
            and struct.unpack(">II", header[16:24]) == (width, height)
            and tail == b"\0\0\0\0IEND\xaeB\x60\x82", f"Unexpected PNG {path}")


def verify_file(path, info):
    require(path.is_file() and path.stat().st_size == info["bytes"]
            and digest(path) == info["sha256"], f"Changed after validation: {path}")


def same_pixels(first, second):
    from PIL import Image
    with Image.open(first) as a, Image.open(second) as b:
        require(a.size == b.size and a.convert("RGBA").tobytes() == b.convert("RGBA").tobytes(),
                f"Rendered map differs from the game: {first}")


def verify_qa(run):
    results = read(run / "report.json")
    require(all(x["passed"] for x in results), "QA report has failures")
    screens = {"atlasexporttest", "fiveregionstest", "shangtest", "livingtest", "ecologytest"}
    passed = {x["check"] for x in results if "1280x720" in x["command"]}
    require(screens <= passed and any(x["check"] == "import" for x in results),
            "Expected 1280 x 720 atlas, five regions, city, neighbours and ecology checks")


def verify_trips(browser, reports, data):
    lookup = {r["name"]: r for r in reports}
    require(len(reports) == len(lookup) and TRIPS.keys() <= lookup.keys(), "Missing or duplicated route samples")
    stops = {p["id"]: p for p in data["sites"] + data["buildings"]}
    examples = {}
    for key, (name, start, end, length) in TRIPS.items():
        item = lookup[key]
        path = browser / (key + ".png")
        verify_file(path, item)
        require((item["from"], item["to"]) == (start, end), f"Endpoints {key}")
        if length is None:
            ref = next(r for r in data["city"]["routes"] if r["from"] == start and r["to"] == end)
            require(item["kind"] == "guide" and item["points"] == ref["points"], "City directions")
            png(path, 2100, 1720)
        else:
            labels = item["labels"]
            require(item["kind"] == "trip" and item["steps"] == length and len(labels) >= 2
                    and len(labels) == len(set(labels)) and set(labels) <= stops.keys()
                    and labels[0] == start and labels[-1] == end, f"Route or stops {key}")
            for anchor, place in (("start", start), ("end", end)):
                require(item[anchor] == [stops[place][axis] + 0.5 for axis in ("x", "y")],
                        f"Wrong coordinates for {place}")
            if key == "trip_sea":
                require(item["vertical"] and item["locator"], "Sea route overview")
            if key == "trip_street":
                require(item["street"], "Street details")
            png(path, 2400, item["height"])
        examples[f"行程示例/{name}.png"] = path
    return examples


def verify_routes(results, data):
    """A basic browser run checks one tree. The bundle needs every origin."""
    count = len(data["sites"]) + len(data["buildings"])
    stats = results.get("paths", {})
    require(results["routes"] == count and stats.get("pairs") == count * count
            and stats.get("local") == count, "Run check_atlas.cjs with --all-routes")
    require(stats.get("portrait", 0) > 0 and stats.get("street", 0) > count
            and stats.get("longest", 0) >= 2500 and stats.get("maxStops", 0) >= 19
            and stats.get("steps", 0) >= count * (count - 1)
            and stats.get("stops", 0) >= count * (2 * count - 1), "Incomplete route coverage")


def verify_charts(folder, browser, project):
    chart = folder / "五域行图.html"
    sha256 = digest(chart)
    results = read(browser / "browser.json")
    require(results["passed"] and results["sha256"] == sha256 and results["errors"] == results["external"] == 0
            and results["entries"] == 379 and results["gallery"] == 203 and results["routes"] == 333,
            "Browser report does not match the chart")
    require(results.get("coordinates") == results["widths"] and {320, 960, 1440} <= set(results["widths"]),
            "Coordinate search needs narrow and wide browser checks")
    data = read(project / "atlas_data.json")
    verify_routes(results, data)
    expected = build_atlas.render(data, (project / "shot_five_surface.png").read_bytes(),
                                  (project / "assets/painted_world/atlas.png").read_bytes())
    require(chart.read_text(encoding="utf-8") == expected, "Map and QA export differ")
    maps = {chart.name: chart}
    sheets = read(folder / "sheets.json")
    require(sheets.keys() == SHEETS.keys(), "Unexpected atlas plates")
    sites = {p["id"] for p in data["sites"]}
    doors = {p["id"] for p in data["buildings"]}
    villages = {"house:home", "house:bai", "house:xiong"}
    for key, (title, width, height, count) in SHEETS.items():
        sheet = sheets[key]
        name = title + ".png"
        require(sheet["file"] == name and sheet["source_sha256"] == sha256, f"Unrelated {name}")
        path = folder / name
        verify_file(path, sheet)
        png(path, width, height)
        if key == "city":
            ids = {p["id"] for p in data["city"]["places"]}
            same_pixels(path, project / "shot_five_shang.png")
        elif key in data["regions"]:
            ids = {p["id"] for p in data["sites"] if p["region"] == key}
            if key == "south":
                ids |= villages
            require(sheet["area"] == data["regions"][key]["bounds"], f"Inconsistent projection {name}")
        else:
            ids = {"streets": doors, "world": sites | villages, "gallery": sites}[key]
        require(len(sheet["labels"]) == count and set(sheet["labels"]) == ids, f"Wrong labels {name}")
        if key == "city":
            require(sheet["routes"] == len(data["city"]["routes"]) == 30, "Commercial streets")
        elif key == "streets":
            require(sheet["buildingOverlaps"] == 0 and len(sheet["districts"]) == 19, "Street layout")
        else:
            require(sheet["pictures"] == count and (key == "gallery" or
                    (sheet["leaderConflicts"] == 0 and not sheet["unresolved"])), f"Layout {name}")
        maps["地图/" + name] = path
    maps.update(verify_trips(browser, results["downloads"], data))
    return maps


def verify_game(run, project):
    report = read(run / "build.json")
    require(all(report["qa"].get(key) for key in ("boot", "first", "restart")), "Release QA is incomplete")
    source = report["source"]
    snapshot = Path(report["snapshot"])
    files = snapshot / "files.sha256"
    require(digest(files) == source["sha256"], "Snapshot manifest mismatch")
    manifest = {k: v for v, k in (line.split("  ", 1) for line in files.read_text(encoding="utf-8").splitlines())}
    live = ROOT / "godot"
    require(list(manifest) == inputs(live), "Runtime file set changed after freezing")
    eol = 0
    for name, sha in manifest.items():
        frozen = snapshot / "project" / name
        require(digest(frozen) == sha, f"Changed snapshot file {name}")
        if name.endswith(".import"):
            # Godot rewrites CRLF import sidecars as LF on Windows. Match all three versions,
            # including IDs, texture flags and source paths. Only newline encoding may differ.
            expected = frozen.read_bytes().replace(b"\r\n", b"\n")
            for directory in (live, project):
                current = (directory / name).read_bytes()
                require(current.replace(b"\r\n", b"\n") == expected, f"Changed import {directory / name}")
                eol += int(hashlib.sha256(current).hexdigest() != sha)
            continue
        require(digest(live / name) == sha, f"Changed runtime input {name}")
        if name == "project.godot":
            def config(folder):
                return re.sub(r"(?m)^config/(?:use_custom_user_dir|custom_user_dir_name)(?:\.[^=\n]+)?=.*\n?",
                              "", (folder / name).read_text(encoding="utf-8"))
            require(config(live) == config(project), "QA project settings differ")
        else:
            require(digest(project / name) == sha, f"QA project differs from release: {name}")
    if eol:
        print(f"Matched {eol} import sidecars with LF/CRLF differences", flush=True)
    game = {"Gudao-Win64/" + name: run / "Gudao-Win64" / name for name in GAME}
    for key, path in game.items():
        verify_file(path, report["artifacts"][key])
    return game, source


def make_zip(dest, members, date):
    # Only explicit files, never an export directory containing QA saves or cache.
    hashes = {}
    require("SHA256SUMS.txt" not in members, "Reserved checksum filename")
    for name, item in sorted(members.items()):
        parts = PurePosixPath(name)
        require(parts.as_posix() == name and not parts.is_absolute() and ".." not in parts.parts
                and "\\" not in name and ":" not in name, f"Invalid member {name}")
        hashes[name] = hashlib.sha256(item).hexdigest() if isinstance(item, bytes) else digest(item)
    listing = "".join(f"{sha}  {k}\n" for k, sha in hashes.items()).encode("utf-8")
    contents = {**members, "SHA256SUMS.txt": listing}
    with zipfile.ZipFile(dest, "x") as archive:
        for name, item in sorted(contents.items()):
            info = zipfile.ZipInfo(name, date)
            info.compress_type = zipfile.ZIP_STORED if name.endswith(".png") else zipfile.ZIP_DEFLATED
            if isinstance(item, bytes):
                archive.writestr(info, item)
            else:
                with item.open("rb") as src, archive.open(info, "w") as out:
                    shutil.copyfileobj(src, out, 2**20)
    with zipfile.ZipFile(dest) as archive:
        require(archive.namelist() == sorted(contents), "Unexpected ZIP entries")
        require(archive.read("SHA256SUMS.txt") == listing, "Checksum manifest differs")
        for name, sha in hashes.items():
            with archive.open(name) as item:
                check = hashlib.sha256()
                for block in iter(lambda: item.read(2**20), b""):
                    check.update(block)
                require(check.hexdigest() == sha, f"Unpacked bytes differ: {name}")
    return {"bytes": dest.stat().st_size, "sha256": digest(dest), "members": len(contents)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--win-run", required=True, type=Path)
    parser.add_argument("--atlas", required=True, type=Path)
    parser.add_argument("--browser", required=True, type=Path)
    parser.add_argument("--take", type=Path, help="Full capture metadata from capture_lantern.gd")
    args = parser.parse_args()
    qa = ROOT / ".test-runs" / args.atlas.name
    verify_qa(qa)
    project = qa / "project"
    maps = verify_charts(args.atlas, args.browser, project)
    game, source = verify_game(args.win_run, project)
    for key, caption in SCENES.items():
        path = project / f"shot_{key}.png"
        png(path, 1280, 720)
        game["实机画面/" + caption + ".png"] = path
    stamp = dt.datetime.fromisoformat(source["start"]).timetuple()[:6]
    out = ROOT / "build/gudao-world" / args.win_run.name
    out.mkdir(parents=True, exist_ok=False)
    for name, image in maps.items():
        if not name.startswith("行程示例/"):
            continue
        target = args.atlas / name
        target.parent.mkdir(exist_ok=True)
        shutil.copyfile(image, target)
        require(digest(target) == digest(image), f"Route copy differs: {name}")
    report = {}
    for title, files, guide in (("五域行图与高清地图", maps, MAP_GUIDE),
                                ("蛊道修仙-五域整合版-Win64", {**maps, **game}, GAME_GUIDE + MAP_GUIDE)):
        name = title + "-" + source["sha256"][:8] + ".zip"
        files = {**files, "先读我.txt": guide.encode("utf-8-sig")}
        report[name] = make_zip(out / name, files, stamp)
        print(out / name, report[name], flush=True)
    (out / "artifacts.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "SHA256SUMS.txt").write_text("".join(f"{v['sha256']}  {k}\n" for k, v in report.items()), encoding="utf-8")


if __name__ == "__main__":
    main()

"""Live project index, task baselines and check selection for ai.py."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
import hashlib
from pathlib import Path
import re
import subprocess
import uuid

if __package__:
    from . import check_game, qa_snapshot as qa
else:
    import check_game
    import qa_snapshot as qa

ROOT = check_game.ROOT
TOPICS = ROOT / "docs/development/AI协作.md"
MAIN = "godot/scripts/Main.gd"
PERF = {"perftest", "perfscenes", "weatherperf"}
SKILLS = ("router", "godot-dev", "godot-check", "design-sync", "performance",
          "ui-design", "art-motion", "game-feel")
DEFINITION = re.compile(r"^(?:static\s+)?(?:class_name|class|signal|func|const|enum|var)\s+(\w+)")
LINK = re.compile(r"\[([^]]+)\]\(([^)]+)\)")


def git(*args):
    # Shared Windows sandbox users sometimes have a different SID. Restrict
    # the ownership exception to this repo and this read-only invocation.
    result = subprocess.run(["git", "--no-optional-locks", "-c", f"safe.directory={ROOT.as_posix()}",
                             "-c", "core.quotepath=false", *args], cwd=ROOT, capture_output=True,
                            encoding="utf-8", errors="replace", timeout=30)
    if result.returncode:
        raise ValueError(result.stderr.strip() or "Git 读取失败")
    return result.stdout


def status():
    records = git("status", "--porcelain=v1", "-z", "--branch", "--no-renames",
                  "--untracked-files=all").split("\0")
    return {"branch": records[0].removeprefix("## "), "remotes": git("remote").splitlines(),
            "changes": {row[3:]: row[:2] for row in records[1:] if row}}


def workspace_files():
    """Include dirty and new sources. Never collect file contents, logs or player data."""
    names = git("ls-files", "-z", "--cached", "--others", "--exclude-standard").split("\0")
    files, parents = {}, {}
    for name in names:
        if not name or not (name.startswith(("godot/", "tools/", "docs/", ".agents/skills/"))
                            or name in {"AGENTS.md", "README.md", ".gitignore", ".gitattributes", "start_game.cmd", "AI工作台.cmd"}):
            continue
        path = ROOT / name
        if {"characters", ".godot", "screenshots", "__pycache__"}.intersection(path.parts):
            continue
        if path.parent not in parents:
            parents[path.parent] = path.parent.resolve() == path.parent
        if (not parents[path.parent] or not path.is_file() or qa.ignored(path.parent, [path.name])):
            continue
        files[name] = qa.digest(path)
    return files


def main_sections(files):
    """Hash stable function blocks without persisting source or trusting mtimes."""
    if MAIN not in files:
        return {}
    raw = (ROOT / MAIN).read_bytes()
    if hashlib.sha256(raw).hexdigest() != files[MAIN]:
        return {}  # A concurrent write. Plan against the whole file.
    sections = {"<全局>": hashlib.sha256()}
    part = sections["<全局>"]
    for line in raw.decode("utf-8-sig").splitlines(keepends=True):
        match = re.match(r"^(?:static )?func\s+(\w+)\(", line)
        if match:
            if match[1] in sections:
                return {}
            part = sections[match[1]] = hashlib.sha256()
        part.update(line.encode("utf-8"))
    return {name: digest.hexdigest() for name, digest in sections.items()}


def start(info):
    folder = ROOT / ".test-runs/ai"
    if folder.resolve() != folder:
        raise ValueError("任务记录目录不能指向别处")
    folder.mkdir(parents=True, exist_ok=True)
    key = datetime.now().strftime("%Y%m%d-%H%M%S-") + uuid.uuid4().hex[:6]
    files = workspace_files()
    qa.write_json(folder / f"{key}.json", {"files": files, "main": main_sections(files),
                                         "initial": sorted(files.keys() & info["changes"].keys())})
    return key


def since(key):
    if not check_game.RUN_NAME.fullmatch(key):
        raise ValueError("请提供 start 打印的任务编号")
    path = ROOT / ".test-runs/ai" / f"{key}.json"
    if path.resolve() != path or not path.is_file():
        raise ValueError(f"找不到任务基线 {key}")
    base = qa.read_json(path)
    if (not isinstance(base, dict) or not isinstance(base.get("files"), dict)
            or not isinstance(base.get("initial"), list) or not isinstance(base.get("main", {}), dict)):
        raise ValueError("任务基线损坏，请使用有效的 start 编号")
    current = workspace_files()
    old, initial = base["files"], set(base["initial"])
    result = [{"file": name, "state": "A" if name not in old else "D" if name not in current else "M",
               "preexisting": name in initial}
              for name in sorted(old.keys() | current.keys()) if current.get(name) != old.get(name)]
    for row in result:
        if row["file"] == MAIN and base.get("main") and (new := main_sections(current)):
            prior = base["main"]
            row["functions"] = sorted(k for k in new.keys() | prior.keys() if new.get(k) != prior.get(k))
    return result


@dataclass
class Topic:
    keywords: list[str]
    modules: list[str]
    hooks: list[str]
    checks: list[str]
    shots: list[str]
    note: str
    docs: list[str]
    line: int


def topics():
    active = False
    result = []
    for number, line in enumerate(TOPICS.read_text(encoding="utf-8").splitlines(), 1):
        if line == "<!-- ai-topics -->":
            active = True
        elif line == "<!-- /ai-topics -->":
            active = False
        elif active and line.startswith("|") and not line.startswith(("| ---", "| 关键词")):
            cells = [c.strip() for c in line.strip("|").split("|")]
            if len(cells) != 6 or any(not cell for cell in cells):
                raise ValueError(f"{TOPICS.name}:{number} 需要六列，空项用短横线")
            note = cells[-1]
            docs = []
            for _, target in LINK.findall(note):
                name, anchor, section = target.partition("#")
                docs.append((TOPICS.parent / name).resolve().relative_to(ROOT).as_posix() + anchor + section)
            result.append(Topic(*[c.split() if c != "-" else [] for c in cells[:-1]],
                                LINK.sub(r"\1", note), docs, number))
    if active or not result:
        raise ValueError("主题索引缺失或没有闭合")
    return result


def scripts():
    result = {}
    for folder in ("scripts", "tests"):
        for path in sorted((ROOT / "godot" / folder).rglob("*.gd")):
            if path.resolve() != path:
                continue
            if path.stem in result:
                raise ValueError(f"两个脚本同名，请消除导航歧义 {path.name}")
            result[path.stem] = path.relative_to(ROOT).as_posix()
    return result


def lines(path):
    return (ROOT / path).read_text(encoding="utf-8-sig").splitlines()


def suite_sources():
    """Resolve test entry scripts from the runner and TestMain's actual dispatch."""
    tests = {check: Path(file).stem for check, file in check_game.SCENE_TESTS.items()}
    for line in lines("godot/tests/TestMain.gd"):
        case = re.match(r'^\s+("[a-z]+"(?:\s*,\s*"[a-z]+")*)\s*:\s*(.*)', line)
        if not case:
            continue
        suite = re.search(r"\b(\w+Tests)(?:\.gd|\.new\()", case[2])
        if suite:
            for name in re.findall(r'"([a-z]+)"', case[1]):
                if name in check_game.CHECKS:
                    tests[name] = suite[1]
    tests.update(maptest="MapTests", villagetest="SettlementTests", southterraintest="SouthernBorderTests")
    return tests


class Index:
    def __init__(self):
        self.rows = topics()
        self.scripts = scripts()
        self.tests = suite_sources()
        self.hooks = {m[1]: number for number, line in enumerate(lines(MAIN), 1)
                      if (m := re.match(r"^func\s+(\w+)\(", line))}
        self.autoload = {m[1]: Path(m[2]).stem for line in lines("godot/project.godot")
                         if (m := re.match(r'^(\w+)="\*res://([^"]+\.gd)"', line))}

    def issues(self):
        errors = []
        for row in self.rows:
            for values, valid in ((row.modules, self.scripts), (row.hooks, self.hooks),
                                  (row.checks, check_game.CHECKS), (row.shots, check_game.SHOTS)):
                for item in values:
                    if item not in valid:
                        errors.append(f"{TOPICS.name}:{row.line} 未找到 {item}")
            for target in row.docs:
                if not (ROOT / target.partition("#")[0]).exists():
                    errors.append(f"{TOPICS.name}:{row.line} 找不到文档 {target}")
        for name in check_game.CHECKS:
            if self.tests.get(name) not in self.scripts:
                errors.append(f"未解析到专项脚本 {name}")
        for role in SKILLS:
            folder = ROOT / ".agents/skills" / ("gudao-" + role)
            for path in (folder / "SKILL.md", folder / "agents/openai.yaml"):
                if not path.is_file():
                    errors.append(f"找不到 {path.relative_to(ROOT)}")
            skill = folder / "SKILL.md"
            if skill.is_file() and f"name: {folder.name}" not in lines(skill):
                errors.append(f"技能名与目录不符 {skill.relative_to(ROOT)}")
        return errors

    def unmapped(self):
        """New code can be under construction while existing routes remain usable."""
        linked = {name for row in self.rows for name in row.modules}
        suites = {name for row in self.rows for name in row.checks}
        return sorted([path for stem, path in self.scripts.items()
                       if path.startswith("godot/scripts/") and stem not in linked]
                      + list(check_game.CHECKS.keys() - suites))

    def test_checks(self, stem):
        direct = [name for name, suite in self.tests.items() if suite == stem]
        if direct:
            return direct
        if stem in {"TestMain", "test_main"}:
            return ["canontest"]
        # Helpers may be included by another suite. Look at direct references
        # only, since shared fixtures like CanonTests occur throughout the tree.
        pattern = re.compile(rf"\b{re.escape(stem)}\b")
        return [name for name, suite in self.tests.items() if suite in self.scripts
                and pattern.search((ROOT / self.scripts[suite]).read_text(encoding="utf-8"))]

    def callers(self, stem):
        """Find candidate topics for new classes from a direct reference in a known module."""
        reference = re.compile(rf"\b{re.escape(stem)}\b")
        return {module for module in {s for row in self.rows for s in row.modules}
                if module != stem and module in self.scripts and any(
                    reference.search(line) for line in lines(self.scripts[module])
                    if not line.lstrip().startswith("#"))}

    def match(self, query):
        text = query.casefold()
        exact = [row for row in self.rows if text in [key.casefold() for key in row.keywords]]
        if exact:
            return exact
        matches = []
        for row in self.rows:
            for word in row.keywords:
                pattern = re.escape(word.casefold())
                if word.isascii():
                    pattern = rf"(?<![a-z0-9_]){pattern}(?![a-z0-9_])"
                for found in re.finditer(pattern, text):
                    matches.append((*found.span(), row))
        # "天气性能" is a single topic. Prefer it over matching "天气" and "性能".
        found = [row for row in self.rows if any(row == item and not any(
            a <= start and b >= end and b-a > end-start for a, b, _ in matches)
            for start, end, item in matches)]
        # Prefer a specific sampling route to the generic opening benchmark.
        if any("perftest" in row.checks for row in found):
            target = None
            if any("weathertest" in row.checks for row in found):
                target = "weatherperf"
            elif re.search("移动|行走|缩放|地图|渲染|跨区|航海|五域|多场景", text):
                target = "perfscenes"
            if target:
                found = [row for row in found if "perftest" not in row.checks]
                found.extend(row for row in self.rows if target in row.checks and row not in found)
        return sorted(found, key=lambda row: min((text.find(k.casefold()) for k in row.keywords
                                                  if k.casefold() in text), default=len(text)))

    def describe(self, row):
        return {"topic": row.keywords[0], "entry": [f"{MAIN}:{self.hooks.get(f, '?')} {f}" for f in row.hooks],
                "scripts": [self.scripts.get(stem, stem) for stem in row.modules],
                "docs": row.docs, "focus": row.note, "checks": row.checks, "screenshots": row.shots}

    def plan(self, queries, changes=()):
        selected, checks, notes, docs, python_tests = [], [], [], False, False
        by_name = {stem.casefold(): stem for stem in self.scripts}
        files = [change["file"] for change in changes]
        changed_main = next((change.get("functions") for change in changes if change["file"] == MAIN), None)
        needs_visual = False
        roles = []
        for index, term in enumerate([*queries, *files]):
            name = term.strip().replace("\\", "/").removeprefix("./").replace("res://", "godot/", 1)
            if Path(name).is_absolute():
                name = Path(name).relative_to(ROOT).as_posix()
            if ".." in Path(name).parts:
                raise ValueError("请使用仓库内路径")
            if name in check_game.CHECKS:
                checks.append(name)
                continue
            if name.endswith((".md", ".yaml", ".yml")) or name.startswith(("docs/", ".agents/")):
                docs = True
                continue
            if name.startswith("tools/") or name in {"start_game.cmd", "AI工作台.cmd", ".gitignore", ".gitattributes"}:
                python_tests = True
                if name.startswith(("tools/ai", "tools/check_docs")):
                    docs = True
                if name.endswith((".cjs", ".js", ".html", ".ps1", ".gd", ".cmd")):
                    notes.append(f"{name} 还要按开发检查清单做对应工具的实际验收。")
                continue
            if name in ("文档", "docs", "设计文档", "技能", "skills", "原著", "核对原著", "同步文档", "检查文档"):
                docs = True
                continue
            if name in ("工具", "tools"):
                python_tests = True
                continue
            if index < len(queries) and "/" in name and not (ROOT / name).is_file():
                raise ValueError(f"找不到文件 {name}")
            if name.endswith(".import"):
                name = name.removesuffix(".import")
            stem = self.autoload.get(name, by_name.get(Path(name).stem.casefold(), Path(name).stem))
            if name.startswith("godot/tests/") or self.scripts.get(stem, "").startswith("godot/tests/"):
                test_names = self.test_checks(stem)
                if not test_names:
                    notes.append(f"未定位到 {name} 的专项，需核对 TestMain 的实际调用。")
                checks.extend(test_names or ["canontest"])
                continue
            if name.startswith("godot/assets/"):
                needs_visual = True
                roles.append("art-motion")
                name = asset_topic(name)
                stem = ""
            if stem in self.scripts:
                for folder, role in (("/ui/", "ui-design"), ("/art/", "art-motion")):
                    if folder in self.scripts[stem]:
                        roles.append(role)
                        needs_visual = True
                rows = [row for row in self.rows if stem in row.modules and not PERF.intersection(row.checks)]
                if name == MAIN and changed_main and index >= len(queries):
                    functions = set(changed_main)
                    routed = [row for row in self.rows if functions.intersection(row.hooks)
                              and not PERF.intersection(row.checks)]
                    unknown = functions - {key for row in routed for key in row.hooks}
                    if unknown:
                        notes.append("Main.gd 有未归类的变更，保留基础回归并核实 " + "、".join(sorted(unknown)))
                        routed.extend(rows)
                    rows = routed
                if not rows and stem != "Main":
                    callers = self.callers(stem)
                    rows = [row for row in self.rows if callers.intersection(row.modules)
                            and not PERF.intersection(row.checks)]
                    if rows:
                        notes.append(f"{stem} 未登记，按直接引用它的模块推测范围，请核对 " + "、".join(sorted(callers)))
            elif name in self.hooks:
                rows = [row for row in self.rows if name in row.hooks and not PERF.intersection(row.checks)]
            else:
                rows = self.match(name) if "/" not in name else []
            if not rows:
                if (index < len(queries) and stem not in self.scripts and not name.startswith("godot/")
                        and name not in self.hooks):
                    raise ValueError(f"找不到主题「{term}」，可用 find 搜索原文或用 topics 列出关键词")
                notes.append(f"{term} 未精确匹配，先跑 canontest，需人工补选相关专项。")
                checks.append("canontest")
            for row in rows:
                if row not in selected:
                    selected.append(row)
                    checks.extend(row.checks)

        if "ui-design" in roles:
            checks.append("uilayouttest")
        pending = list(dict.fromkeys(checks))
        if not selected and pending:
            # Some tests support several topics. Include only unambiguous
            # matches, without expanding the checks requested by name.
            for test in pending:
                candidates = [row for row in self.rows if test in row.checks]
                if len(candidates) == 1:
                    selected.extend(row for row in candidates if row not in selected)
        if PERF.intersection(pending):
            roles.append("performance")
        if set(pending).intersection({"uilayouttest", "statustest", "inspecttest"}):
            roles.append("ui-design")
        if set(pending).intersection({"arttest", "appearancetest", "wildlifeanimtest", "guvfxtest",
                                      "depthtest", "rendertest", "librarytest"}):
            roles.append("art-motion")
        if set(pending).intersection({"combattest", "balancetest", "dueltest", "limbtest", "controltest"}):
            roles.append("game-feel")
        if docs or any(re.search(r"原著|设计文档|核实|设定|小说", term) for term in queries):
            roles.append("design-sync")
        if pending:
            if any(term not in check_game.CHECKS for term in queries) or changes:
                roles.append("godot-dev")
            roles.append("godot-check")
        if python_tests:
            roles.append("godot-check")
        shots = list(dict.fromkeys(s for row in selected for s in row.shots))
        for check in pending:
            if check not in check_game.CHECKS:
                raise ValueError(f"专题引用了未注册专项 {check}，请运行 doctor")
        if any(shot not in check_game.SHOTS for shot in shots):
            raise ValueError("专题引用了未注册截图，请运行 doctor")
        return {"topics": [self.describe(row) for row in selected], "changes": list(changes),
                "checks": pending, "screenshots": shots, "docs": docs, "python_tests": python_tests,
                "test_scripts": {k: self.scripts.get(self.tests.get(k)) for k in pending},
                "skills": list(dict.fromkeys("gudao-" + role for role in roles)),
                "visual": bool(needs_visual or {"art-motion", "ui-design"}.intersection(roles)),
                "notes": list(dict.fromkeys(notes))}


def asset_topic(path):
    for prefix, label in (
        ("gu/", "蛊虫"), ("items/", "背包"), ("wildlife/", "动物动画"), ("people/canon/", "原著人物"),
        ("people/", "人物动画"), ("character_library/", "人物素材"), ("shang_city/", "商区"),
        ("ui/weather/", "天气"), ("fx/weather", "天气"), ("fx/", "特效"), ("ui/", "界面"),
        ("living/", "街市"), ("regions/", "五域"), ("landscape/maps/", "五域"),
        ("painted_world/", "渲染"), ("landscape/", "渲染"),
    ):
        if path.removeprefix("godot/assets/").startswith(prefix):
            return label
    return path


def find(term: str, limit: int):
    """Small, line-numbered literal search. Calls and references are evidence to inspect."""
    if not term.strip():
        raise ValueError("搜索词不能为空")
    needle = term.casefold()
    groups = {"definitions": [], "runtime": [], "tests": [], "docs": []}
    docs = [ROOT / "godot/README.md", ROOT / "godot/CANON.md", *sorted((ROOT / "docs/design").glob("*.md")),
            *sorted((ROOT / "docs/development").glob("*.md"))]
    paths = ["godot/project.godot", "godot/main.tscn", *scripts().values(),
             *(p.relative_to(ROOT).as_posix() for p in docs if p != TOPICS)]
    for path in paths:
        section = ""
        for number, line in enumerate(lines(path), 1):
            if line.startswith("#") and path.endswith(".md"):
                section = line.lstrip("# ").strip()
            if line.startswith(("func ", "static func ")):
                section = line.partition("(")[0].split()[-1]
            at = line.casefold().find(needle)
            if at == -1:
                continue
            definition = DEFINITION.match(line)
            if path.endswith(".md"):
                group = "docs"
            elif (definition and definition[1].casefold() == needle) or (
                    path == "godot/project.godot" and line.partition("=")[0].casefold() == needle):
                group = "definitions"
            else:
                group = "tests" if "/tests/" in path else "runtime"
            if len(groups[group]) < limit:
                excerpt = line[max(0, at-44):at+len(term)+80].strip()
                groups[group].append({"file": path, "line": number, "section": section, "text": excerpt})
    return groups

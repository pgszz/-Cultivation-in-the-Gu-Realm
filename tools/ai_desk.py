"""Generate the offline project desk from the same task index as the CLI."""
from __future__ import annotations

from datetime import datetime
import json
from pathlib import Path
import re
import uuid

if __package__:
    from . import ai_context as context, qa_snapshot as qa
else:
    import ai_context as context
    import qa_snapshot as qa

ROOT = context.ROOT
EXAMPLES = {
    "优化天气界面": "让天气预警更容易读，缩小窗口后仍能看清当前天气、持续时间和危险提示。",
    "提升战斗手感": "检查近战按下、起手、命中、收招之间的时序，改善响应，保留架招与反击的判定。",
    "地图移动卡顿": "定位移动、缩放地图时的慢帧。在同画质同场景下优化，保留地形、迷雾与碰撞行为。",
    "角色动画和特效": "检查转身、起手与命中帧，改善人物动作和蛊术效果的衔接，核对低画质下的方向反馈。",
    "背包喂养失败回滚": "检查同名蛊的喂食与退粮，保存失败时恢复原实例、食物数量和饥饿值。",
}
MARKER = "<!-- gudao-ai-desk -->"


def cards(root):
    result = []
    for folder in root.glob("review-*"):
        if not re.fullmatch(r"review-\d{8}-\d{6}-[0-9a-f]{6}-[0-9a-f]{6}", folder.name):
            continue
        try:
            page = folder / "index.html"
            if not page.is_file() or page.resolve() != page:
                continue
            data = qa.read_json(folder / "card.json")
            if (not isinstance(data, dict) or data.get("id") != folder.name[7:-7]
                    or not isinstance(data.get("checks"), list)
                    or any(not isinstance(k, str) for k in data["checks"])):
                continue
            result.append((page.stat().st_mtime_ns, {**data, "url": "../" + folder.name + "/index.html"}))
        except (OSError, ValueError):
            continue
    unique = {}
    for _, item in sorted(result, key=lambda pair: pair[0], reverse=True):
        unique.setdefault(item["id"], item)
    return list(unique.values())[:6]


def catalog(index):
    rows = []
    for name in [*EXAMPLES, *(row.keywords[0] for row in index.rows)]:
        # A copied PowerShell command contains only the project-maintained topic,
        # never user input, script bodies, log messages or file paths.
        if not re.fullmatch(r"[\w\u3400-\u9fff]+", name):
            raise ValueError(f"工作台主题含特殊字符 {name}")
        plan = index.plan([name])
        keywords = [word for row in index.rows if row.keywords[0] == name for word in row.keywords]
        rows.append({**plan, "name": name, "keywords": keywords, "example": EXAMPLES.get(name)})
    return rows


def build():
    index = context.Index()
    directory = ROOT / ".test-runs/ai/desk"
    if directory.resolve() != directory:
        raise ValueError("工作台目录不能指向别处")
    directory.mkdir(parents=True, exist_ok=True)
    page = directory / "index.html"
    if page.exists() and (qa.is_link(page) or not page.read_text(encoding="utf-8").startswith(MARKER)):
        raise ValueError("目标已有其他文件，未覆盖")
    skills = {}
    for role in context.SKILLS:
        name = "gudao-" + role
        path = ROOT / ".agents/skills" / name / "SKILL.md"
        if path.is_file():
            text = path.read_text(encoding="utf-8-sig")
            title = re.search(r"^# (.+)$", text, re.M)
            skills[name] = title[1].removeprefix("蛊道").strip() if title else name
    data = {"skills": skills, "catalog": catalog(index), "reviews": cards(directory.parent),
            "generated": datetime.now().strftime("%Y-%m-%d %H:%M"), "issues": index.issues(),
            "unmapped": index.unmapped(), "checks": len(context.check_game.CHECKS), "topics": len(index.rows)}
    content = (Path(__file__).parent / "ai_desk.html").read_text(encoding="utf-8")
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c")
    temp = directory / (uuid.uuid4().hex + ".tmp")
    with temp.open("x", encoding="utf-8") as out:
        out.write(MARKER + "\n" + content.replace("/*DESK_DATA*/", payload, 1))
    temp.replace(page)
    return {"html": page.relative_to(ROOT).as_posix(), "topics": data["topics"],
            "reviews": len(data["reviews"]), "issues": data["issues"]}

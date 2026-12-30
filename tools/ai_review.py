"""Read local, named check_game batches. Never assume latest.txt belongs to us."""
from __future__ import annotations

from contextlib import ExitStack
from datetime import datetime
import json
import math
from pathlib import Path
import re
import shutil
import struct
import uuid

if __package__:
    from . import check_game, qa_snapshot as qa
else:
    import check_game
    import qa_snapshot as qa

ROOT = check_game.ROOT
CAPTURE = re.compile(r"shot_([\w-]+)\.png")
LABEL = re.compile(r"[a-z][a-z0-9_]*")
PROBLEM = re.compile(r"^\s*(?:SCRIPT ERROR|Parse Error|(?:USER )?ERROR:|TIMEOUT|"
                     r"Missing or invalid screenshot|\w+TEST FAIL\b)", re.M)
CONFIG = ("engine", "device", "renderer", "window", "viewport", "vsync", "max_fps",
          "warmup_seconds", "sample_seconds", "minimum_fps", "maximum_p95_ms")
METRICS = ("fps_mean", "p95_ms", "cold_max_ms", "max_ms", "draws_median", "nodes")
COPY_LIMIT = 40 * 1024 * 1024


def safe_file(path):
    return path.is_file() and not qa.is_link(path) and path.resolve() == path


def folder_for(key):
    runs = ROOT / ".test-runs"
    if not check_game.RUN_NAME.fullmatch(key):
        raise ValueError("请使用 check_game 输出的批次编号")
    folder = runs / key
    if (not folder.is_dir() or qa.is_link(runs) or qa.is_link(folder) or folder.resolve() != folder
            or not safe_file(folder / "report.json")):
        raise ValueError(f"批次不存在、尚未完成或目录重定向 {key}")
    return folder


def changed_files(before, current):
    return sorted(name for name in before.keys() | current.keys() if before.get(name) != current.get(name))


def measure(value):
    return type(value) in (int, float) and math.isfinite(value)


def first_error(text):
    lines = text.splitlines()
    for n, line in enumerate(lines):
        if PROBLEM.match(line) and "TEST FAIL" not in line:
            location = re.search(r"res://[^()\r\n]+?:[0-9]+", "\n".join(lines[n:n + 3]))
            return line.strip()[:450] + ("  " + location[0] if location and location[0] not in line else "")
    for line in lines:
        if "TEST FAIL" in line or (" failures=[" in line and " failures=[]" not in line):
            return line[:450]
    return ""


def assertion_source(folder, text):
    """Look up a literal failure in this batch's test source, never in live code."""
    failure = re.search(r"^\w+TEST FAIL (.+)$", text, re.M)
    tests = folder / "project/tests"
    if not failure or not tests.is_dir() or tests.resolve() != tests:
        return ""
    needle = '"' + failure[1].strip() + '"'
    for script in sorted(tests.glob("*.gd")):
        if not safe_file(script):
            continue
        for line_num, line in enumerate(script.read_text(encoding="utf-8-sig", errors="replace").splitlines(), 1):
            if needle in line:
                return f"res://tests/{script.name}:{line_num}"
    return ""


def parse_perf(label, text):
    config, issues = {}, []
    lines = [s.removeprefix("PERF_CONFIG ") for s in text.splitlines() if s.startswith("PERF_CONFIG ")]
    if len(lines) == 1:
        try:
            value = json.loads(lines[0])
            if isinstance(value, dict):
                config = value
        except ValueError:
            pass
    if any(k not in config or config[k] is None for k in CONFIG):
        issues.append("缺少完整的 PERF_CONFIG")
    if not measure(config.get("sample_seconds")) or config["sample_seconds"] < 4.5:
        issues.append("采样设置不足 4.5 秒")
    passed, samples = check_game.assess_performance(text, label)
    if ({s.get("scene") for s in samples} != check_game.performance_scenes(label)
            or len({s.get("scene") for s in samples}) != len(samples)):
        issues.append("场景记录缺失或重复")
    for s in samples:
        if (s.get("full_quality") is not True or not all(measure(s.get(k)) for k in
                ("fps_mean", "p95_ms", "frames", "sample_seconds")) or s["sample_seconds"] < 4.5
                or s["frames"] <= 0 or s["fps_mean"] <= 0 or s["p95_ms"] <= 0):
            issues.append(f"{s.get('scene')} 画质或采样不满足要求")
    backend = next((line for line in text.splitlines() if "Using Device:" in line), "")
    return {"config": config, "backend": backend, "budget_passed": passed, "samples": samples, "issues": issues}


def step(folder, row):
    if not isinstance(row, dict) or not isinstance(row.get("check"), str) or not LABEL.fullmatch(row["check"]):
        raise ValueError("报告缺少有效检查名")
    label = row["check"]
    log = folder / (label + ".log")
    text = log.read_text(encoding="utf-8-sig", errors="replace") if safe_file(log) else ""
    passed = row.get("passed") is True
    problem = first_error(text)
    detail = {"check": label, "seconds": row.get("seconds"), "log": log.name if text else "",
              "warnings": len(re.findall(r"^\s*(?:USER )?WARNING:", text, re.M)), "assertions": 0}
    if not text:
        problem = "缺少可读取的日志"
    if label == "import":
        version = re.search(r"^Godot Engine v([\w.-]+)", text, re.M)
        detail.update(version=version[1] if version else None, ready_seconds=row.get("ready_seconds"))
    elif label in ("perftest", "perfscenes", "weatherperf"):
        performance = parse_perf(label, text)
        reported = row.get("performance") or {}
        performance["execution"] = reported.get("execution_passed", passed) is True and not problem
        if not performance["execution"]:
            performance["issues"].append("性能专项未成功执行")
        if not performance["budget_passed"]:
            problem = problem or "未达到当前性能预算或样本不完整"
        detail["performance"] = performance
    elif label.startswith("shot"):
        if "SHOT" not in text:
            problem = problem or "缺少截图完成标记"
    else:
        suite = "charactertest" if label == "characterrestart" else label
        marker = check_game.CHECKS.get(suite, suite.upper() + " checked=")
        count = re.search("^" + re.escape(marker) + r"([0-9]+)", text, re.M)
        detail["assertions"] = int(count[1]) if count else 0
        if not check_game.suite_passed(text, marker):
            problem = problem or "缺少唯一且成功的专项断言摘要"
    detail.update(passed=passed and not problem, error=problem or ("" if passed else "运行器判定失败，请查看日志"))
    if not detail["passed"]:
        detail["assertion_source"] = assertion_source(folder, text)
    return detail


def capture_info(path):
    if not safe_file(path):
        return None
    with path.open("rb") as stream:
        header = stream.read(24)
        if not header.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR") or len(header) < 24:
            return None
        w, h = struct.unpack(">II", header[16:])
        stream.seek(-12, 2)
        if not w or not h or stream.read() != b"\x00\x00\x00\x00IEND\xaeB\x60\x82":
            return None
    return {"width": w, "height": h, "bytes": path.stat().st_size}


def captures(folder, notes):
    images = {}
    for directory in (folder, folder / "project"):
        if not directory.is_dir() or directory.resolve() != directory or qa.is_link(directory):
            continue
        for path in sorted(directory.glob("shot_*.png")):
            name = CAPTURE.fullmatch(path.name)
            if not name or name[1] in images:
                continue
            info = capture_info(path)
            if not info:
                notes.append(f"无法读取截图 {path.name}")
                continue
            images[name[1]] = {**info, "file": path.relative_to(folder).as_posix()}
    return images


def load_batch(folder, current_files):
    data = qa.read_json(folder / "report.json")
    if not isinstance(data, list) or not data:
        raise ValueError(f"{folder.name} 缺少有效报告")
    steps = [step(folder, row) for row in data]
    labels = [s["check"] for s in steps]
    if labels[0] != "import" or len(set(labels)) != len(labels):
        raise ValueError("检查报告缺少首项导入或包含重复检查名")
    notes, errors, files, snapshot = [], [], None, {}
    if safe_file(folder / "snapshot.json"):
        snapshot = qa.read_json(folder / "snapshot.json")
        if (not isinstance(snapshot, dict) or not isinstance(snapshot.get("files"), dict)
                or qa.fingerprint(snapshot["files"]) != snapshot.get("sha256")):
            raise ValueError(f"{folder.name} 输入摘要校验失败")
        files = snapshot["files"]
        expected = [*snapshot.get("checks", []), *("shot" + key for key in snapshot.get("screenshots", []))]
        missing = [label for label in expected if label not in labels]
        if missing:
            errors.append("未执行 " + "、".join(missing))
        changes = changed_files(files, current_files)
        if changes:
            notes.append(f"与当前工作区有 {len(changes)} 个输入文件不同，结果仅代表该测试副本。")
    else:
        changes = None
        notes.append("旧批次没有输入摘要，无法核实是否对应当前工作区。")
    if any(s["check"] == "charactertest" and s["passed"] for s in steps) and "characterrestart" not in labels:
        errors.append("缺少角色重启检查")
    images = captures(folder, notes)
    for entry in steps:
        if entry["check"].startswith("shot") and entry["check"][4:] not in images:
            entry.update(passed=False, error=entry["error"] or "缺少对应截图或 PNG 不完整")
    if not (folder / "project").is_dir():
        notes.append("工程副本已清理，只能读取保留的图片和日志。")
    source = data[0].get("source_project")
    return {"id": folder.name, "steps": steps, "images": images, "notes": notes, "errors": errors,
            "passed": all(s["passed"] for s in steps) and not errors,
            "assertions": sum(s["assertions"] for s in steps), "passed_count": sum(s["passed"] for s in steps),
            "source": "工作区" if source and Path(source) == ROOT / "godot" else "指定副本" if source else "未记录",
            "resolution": snapshot.get("resolution"), "sha256": snapshot.get("sha256"),
            "reused": snapshot.get("reused_textures"), "donor": snapshot.get("donor"),
            "drift": None if changes is None else len(changes), "changed_examples": (changes or [])[:8]}, files


def compare(before, current, old_files, new_files):
    changes = changed_files(old_files, new_files) if old_files is not None and new_files is not None else None
    result = {"changed": len(changes) if changes is not None else None,
              "examples": (changes or [])[:8], "performance": {}, "ready_delta": None, "notes": []}
    previous = {item["check"]: item for item in before["steps"]}
    old, new = previous["import"], current["steps"][0]
    if (changes == [] and old["version"] and old["version"] == new["version"]
            and old["passed"] and new["passed"] and all(measure(s["ready_seconds"]) for s in (old, new))):
        result["ready_delta"] = round(new["ready_seconds"] - old["ready_seconds"], 3)
    else:
        result["notes"].append("导入条件或工程输入不同，或缺少记录，不计算准备时间差值。")
    if not before["resolution"] or before["resolution"] != current["resolution"]:
        result["notes"].append("窗口设置不同或未记录，同名画面仅供并排查看。")
    for entry in current["steps"]:
        if "performance" not in entry:
            continue
        label = entry["check"]
        a = previous.get(label, {}).get("performance")
        b = entry["performance"]
        if not a:
            result["notes"].append(f"{label} 没有同专项对照。")
            continue
        reasons = ["对照批次 " + note for note in a["issues"]] + ["本批次 " + note for note in b["issues"]]
        if old["version"] != new["version"]:
            reasons.append("引擎构建版本不同")
        if a["backend"] != b["backend"]:
            reasons.append("图形设备或驱动记录不同")
        for key in CONFIG:
            if a["config"].get(key) != b["config"].get(key):
                reasons.append(f"不同的 {key}")
        baseline = {s["scene"]: s for s in a["samples"]}
        if set(baseline) != {s["scene"] for s in b["samples"]}:
            reasons.append("场景集合不同")
        if reasons:
            result["notes"].append(f"{label} 不计算差值，" + "、".join(dict.fromkeys(reasons)) + "。")
            continue
        result["performance"][label] = {
            s["scene"]: {k: round(s[k] - baseline[s["scene"]][k], 3) for k in METRICS
                         if measure(s.get(k)) and measure(baseline[s["scene"]].get(k))}
            for s in b["samples"]}
    return result


def publish(result):
    """Store transient shots next to the report up to a bounded size per batch."""
    root = ROOT / ".test-runs/ai"
    if root.resolve() != root:
        raise ValueError("复盘目录不能指向别处")
    directory = root / ("review-" + result["current"]["id"] + "-" + uuid.uuid4().hex[:6])
    directory.mkdir(parents=True)
    for side in ("current", "before"):
        batch = result[side]
        if not batch:
            continue
        limit, skipped = COPY_LIMIT, 0
        for item in batch["images"].values():
            path = ROOT / ".test-runs" / batch["id"] / item["file"]
            # Root captures and logs already outlive the project rotation.
            if path.parent.name == "project" and item["bytes"] <= limit:
                limit -= item["bytes"]
                out = directory / (side + "-" + path.name)
                if not safe_file(path):
                    raise ValueError(f"截图不再可用 {path.name}")
                shutil.copyfile(path, out)
                item["url"] = out.name
            else:
                item["url"] = "../../" + batch["id"] + "/" + item["file"]
                skipped += int(path.parent.name == "project")
        if skipped:
            batch["notes"].append(f"{skipped} 张大批量截图仍指向工程副本。需要长期保留时请使用 --keep-project。")
    content = (Path(__file__).parent / "ai_review.html").read_text(encoding="utf-8")
    payload = json.dumps(result, ensure_ascii=False, allow_nan=False).replace("<", r"\u003c")
    output = directory / "index.html"
    output.write_text(content.replace("/*BATCH_DATA*/", payload, 1), encoding="utf-8")
    current = result["current"]
    pair = result["before"] if result.get("paired") else None
    qa.write_json(directory / "card.json", {
        "id": current["id"], "passed": current["passed"] and (not pair or pair["passed"]),
        "images": len(current["images"]) + (len(pair["images"]) if pair else 0),
        "checks": [step["check"] for step in current["steps"] if step["check"] != "import"],
        "resolution": "双窗口" if pair else current["resolution"], "before": (result.get("before") or {}).get("id")})
    return output.relative_to(ROOT).as_posix()


def review(key, before=None, html=True, *, paired=False):
    if before == key:
        raise ValueError("需要两个不同批次才能对照")
    with ExitStack() as stack:
        folders = [folder_for(name) for name in (key, before) if name]
        for folder in folders:
            project = folder / "project"
            if project.is_dir():
                if project.resolve() != project or qa.is_link(project):
                    raise ValueError("批次工程存在重定向")
                stack.enter_context(check_game.protect_source(folder.parent, project))
        live = qa.inputs(ROOT / "godot")
        current, new_files = load_batch(folders[0], live)
        old = comparison = None
        if before:
            old, old_files = load_batch(folders[1], live)
            comparison = compare(old, current, old_files, new_files)
        result = {"current": current, "before": old, "comparison": comparison, "paired": paired,
                  "generated": datetime.now().astimezone().isoformat(timespec="seconds")}
        if html:
            result["html"] = publish(result)
        return result


def display(result):
    for title, batch in (("本次", result["current"]), ("对照", result["before"])):
        if not batch:
            continue
        print(f"{title}  {batch['id']}  {batch['source']}  {batch['resolution'] or '窗口未记录'}  "
              f"通过 {batch['passed_count']}/{len(batch['steps'])} 项  断言 {batch['assertions']} 条  "
              f"截图 {len(batch['images'])} 张")
        if batch["sha256"]:
            print(f"  输入 {batch['sha256'][:16]}  复用纹理 {batch['reused']}  "
                  f"与当前工作区差异 {batch['drift']} 个文件")
        for step_data in batch["steps"]:
            timing = step_data.get("ready_seconds") or step_data.get("seconds")
            elapsed = (f"{timing:.2f} 秒" if measure(timing) else "")
            print(f"  {'通过' if step_data['passed'] else '失败'}  {step_data['check']}  {elapsed}  {step_data['error']}")
            if step_data.get("assertion_source"):
                print("    断言原文  " + step_data["assertion_source"])
            if "performance" in step_data:
                perf = step_data["performance"]
                print("    执行" + ("成功" if perf["execution"] else "失败") +
                      "  预算" + ("达标" if perf["budget_passed"] else "未达标或数据不足"))
                deltas = (result["comparison"] or {}).get("performance", {}).get(step_data["check"], {})
                for sample in perf["samples"]:
                    delta = deltas.get(sample["scene"]) if title == "本次" else None
                    info = f"  ΔFPS {delta['fps_mean']:+.2f}  ΔP95 {delta['p95_ms']:+.2f} ms" if delta else ""
                    print(f"    {sample['scene']}  FPS {sample.get('fps_mean')}  P95 {sample.get('p95_ms')} ms{info}")
        for note in batch["errors"] + batch["notes"]:
            print("  " + note)
    if result["comparison"]:
        diff = result["comparison"]
        if diff["ready_delta"] is not None:
            print(f"同输入准备时间变化 {diff['ready_delta']:+.3f} 秒")
        for note in diff["notes"]:
            print("  " + note)
    if result.get("html"):
        print("离线复盘  " + str(ROOT / result["html"]))

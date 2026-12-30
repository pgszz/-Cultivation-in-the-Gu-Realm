"""Project-local workflow for Godot development. Run from the repository root."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

if __package__:
    from . import ai_context as context, ai_review, check_game
else:
    import ai_context as context
    import ai_review
    import check_game

ROOT = context.ROOT
RESOLUTIONS = ("1280x720", "960x540")
PYTHON = [sys.executable, "-X", "utf8"]


def engine_path(explicit=None):
    if explicit or os.environ.get("GODOT_EXE"):
        return Path(explicit or os.environ["GODOT_EXE"]).expanduser().resolve()
    if check_game.DEFAULT_GODOT.is_file():
        return check_game.DEFAULT_GODOT.resolve()
    return Path(shutil.which("godot4") or shutil.which("godot") or check_game.DEFAULT_GODOT).resolve()


def summary():
    info = context.status()
    files = list(info["changes"].values())
    return {"branch": info["branch"], "remotes": info["remotes"],
            "tracked_changes": len(files) - files.count("??"), "untracked": files.count("??"),
            "scene": "godot/main.tscn", "entry": context.MAIN, "guide": "docs/development/AI协作.md",
            "godot": str(engine_path()), "topics": len(context.topics()), "checks": len(check_game.CHECKS)}


def doctor(args):
    index = context.Index()
    problems = index.issues()
    engine = engine_path(args.godot)
    version = None
    if not engine.is_file():
        problems.append("找不到 Godot，请传 --godot 或设置 GODOT_EXE")
    else:
        try:
            version = check_game.engine_version(engine)
        except (OSError, ValueError, subprocess.TimeoutExpired) as error:
            problems.append(f"无法验证 Godot 4.3 stable，{error}")
    return {"topics": len(index.rows), "scripts": len(index.scripts),
            "skills": ["gudao-" + role for role in context.SKILLS], "autoload": index.autoload,
            "checks": len(check_game.CHECKS), "screenshots": len(check_game.SHOTS),
            "godot": str(engine), "version": version, "issues": problems, "unmapped": index.unmapped()}


def commands(plan, args):
    result = []
    if plan["docs"]:
        result.append([*PYTHON, "tools/check_docs.py"])
    if plan["python_tests"]:
        result.append([*PYTHON, "-m", "unittest", "discover", "-s", "tools", "-p", "test_*.py"])
    if not plan["checks"]:
        return result
    base = [*PYTHON, "tools/check_game.py", "--godot", str(engine_path(args.godot)),
            "--timeout", str(args.timeout)]
    if not args.cold:
        base.append("--reuse-imports")
    if args.keep_project or "atlasexporttest" in plan["checks"]:
        base.append("--keep-project")
    if args.source_project:
        base += ["--source-project", str(args.source_project.resolve())]
    regular = [name for name in plan["checks"] if name not in context.PERF]
    performance = [name for name in plan["checks"] if name in context.PERF]
    visual = args.visual or (args.command != "check" and plan["visual"])
    if regular:
        for resolution in RESOLUTIONS if visual else RESOLUTIONS[:1]:
            game = [*base, "--resolution", resolution, "--checks", *regular]
            if visual and plan["screenshots"]:
                game += ["--screenshots", *plan["screenshots"]]
            result.append(game)
    if performance:
        result.append([*base, "--resolution", RESOLUTIONS[0], "--checks", *performance])
    return result


def prepare(args):
    changes = []
    if args.since:
        changes = context.since(args.since)
    elif args.changed:
        changes = [{"file": path, "state": status} for path, status in context.status()["changes"].items()]
    elif not args.terms and args.command != "start":
        raise ValueError("请选择主题、文件、专项、--since 任务编号或 --changed")
    result = context.Index().plan(args.terms, changes)
    if args.command == "start":
        result["baseline"] = context.start(context.status())
    if result["visual"] and args.command == "check" and not args.visual:
        result["notes"].append("本轮只跑一档窗口，界面或美术验收请加 --visual。")
    if not changes and (args.changed or args.since):
        result["notes"].append("所选范围没有发现内容变化。")
    result["commands"] = commands(result, args)
    return result


def run(command, silent):
    """Keep the child's own batch id, even if another task updates latest.txt."""
    run_id = report = None
    tail = []
    with subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          encoding="utf-8", errors="replace") as child:
        for raw in child.stdout:
            line = raw.rstrip()
            if not silent:
                print(line, flush=True)
            tail = [*tail[-11:], line]
            if line.startswith("RUN "):
                folder = Path(line[4:])
                if folder.parent == ROOT / ".test-runs" and check_game.RUN_NAME.fullmatch(folder.name):
                    run_id = folder.name
            if run_id and line.startswith("REPORT "):
                path = Path(line[7:])
                if path == ROOT / ".test-runs" / run_id / "report.json":
                    report = path.relative_to(ROOT).as_posix()
        code = child.wait()
    result = {"exit_code": code, "run": run_id, "report": report}
    if code:
        result["output_tail"] = tail
    return result


def execute(plan, args):
    with ExitStack() as readers:
        return run_plan(plan, args, readers)


def run_plan(plan, args, readers):
    plan["results"] = []
    status = 0
    runs = ROOT / ".test-runs"
    if args.source_project and args.source_project.is_dir() and plan["checks"]:
        readers.enter_context(check_game.protect_source(runs, args.source_project))
    for command in plan["commands"]:
        result = run(command, args.json)
        plan["results"].append(result)
        status = status or result["exit_code"]
        if result["report"] and not args.json and not args.report:
            print(f"复盘  python -X utf8 tools/ai.py review {result['run']}", flush=True)
        if result["report"] and args.report:
            # A busy shared workspace can rotate several QA projects while
            # another resolution is running. Retain these until publication.
            project = runs / result["run"] / "project"
            if project.is_dir():
                readers.enter_context(check_game.protect_source(runs, project))
        if "tools/check_game.py" in command and not result["report"]:
            status = status or 1
            break  # Repeating a missing engine or unusable project cannot add evidence.
    if args.report:
        plan["reviews"] = []
        windows, samples = [], []
        for command, result in zip(plan["commands"], plan["results"]):
            if result["report"]:
                target = samples if context.PERF.intersection(command) else windows
                target.append(result["run"])
        for group in (windows, samples):
            if not group:
                continue
            pair = len(group) == 2
            result = ai_review.review(group[-1], group[0] if pair else None, paired=pair)
            outcome = {"html": result["html"], "runs": group, "passed": result["current"]["passed"]
                       and (not pair or result["before"]["passed"])}
            if pair and result["comparison"]["changed"] != 0:
                outcome["warning"] = "两档窗口的输入不同或无法核实，请用固定副本复测。"
            plan["reviews"].append(outcome)
            if not outcome["passed"]:
                status = status or 1
            if not args.json:
                ai_review.display(result)
                if outcome.get("warning"):
                    print(outcome["warning"])
    return status


def print_plan(plan):
    if plan.get("baseline"):
        print(f"任务编号  {plan['baseline']}\n复核范围  python -X utf8 tools/ai.py plan --since {plan['baseline']}")
    if plan["changes"]:
        print(f"变动 {len(plan['changes'])} 个文件，可能包含其他任务的改动。")
        for row in plan["changes"][:30]:
            print(f"  {row['state']}  {row['file']}" + ("  开工前已有改动" if row.get("preexisting") else ""))
            if row.get("functions"):
                print("     " + "  ".join(row["functions"]))
        if len(plan["changes"]) > 30:
            print("  更多文件见 --json。")
    if plan["skills"]:
        print("按需读取  " + "  ".join(plan["skills"]))
    for topic in plan["topics"][:8]:
        print(f"\n【{topic['topic']}】{topic['focus']}")
        if topic["entry"]:
            print("  " + "  ".join(topic["entry"]))
        print("  " + "  ".join(topic["scripts"]))
        print("  " + "  ".join(topic["docs"]))
    if len(plan["topics"]) > 8:
        print(f"  共 {len(plan['topics'])} 个主题，完整清单见 --json。")
    if plan["checks"]:
        print("\n建议专项  " + " ".join(plan["checks"]))
        for suite, script in plan["test_scripts"].items():
            print(f"  {suite}  {script or '需核实入口'}")
    for note in plan["notes"]:
        print("提示  " + note)
    if plan["commands"]:
        print("\n验证命令")
        for command in plan["commands"]:
            print("  " + subprocess.list2cmdline(["python", *command[1:]]))


def display(command, result):
    if command is None:
        print(f"蛊道修仙  {result['branch']}  远程 {' '.join(result['remotes']) or '无'}")
        print(f"已跟踪文件变更 {result['tracked_changes']}  未跟踪 {result['untracked']}")
        print(f"{result['scene']} → {result['entry']}\n{result['guide']}  "
              f"{result['topics']} 个主题 · {result['checks']} 个专项\n引擎候选  {result['godot']}")
        print("\n从根目录使用 python -X utf8 tools/ai.py 加以下命令")
        print("  desk                   生成可搜索的离线工作台\n"
              "  doctor                 检查项目导航、技能与引擎版本\n"
              "  topics                 列出关键词和专项\n"
              "  start 天气             记录开工时的文件摘要，输出任务编号\n"
              "  plan 优化天气界面      定位代码、技能、文档和检查命令\n"
              "  plan --since 任务编号   按开工后的实际变化选检查\n"
              "  find open_weather      查看当前定义、调用和测试行号\n"
              "  check 天气 --visual    启动两档隔离窗口检查，--dry-run 只看命令\n"
              "  review 批次号          复盘日志和画面，--before 旧批次号 可对照")
    elif command == "doctor":
        print(f"{len(result['skills'])} 个技能 · {result['topics']} 个主题 · {result['scripts']} 个脚本 · "
              f"{result['checks']} 个专项 · {result['screenshots']} 个通用截图入口")
        print(f"Godot {result['version'] or '版本未确认'}  {result['godot']}")
        print("  ".join(f"{alias} → {name}" for alias, name in result["autoload"].items()))
        print("\n".join("需处理  " + error for error in result["issues"]) or "项目导航与引擎检查通过。")
        for item in result["unmapped"]:
            print("提示  主题表尚未登记 " + item)
    elif command == "topics":
        for topic in result:
            print(" ".join(topic["keywords"]) + "  →  " + " ".join(topic["checks"]))
    elif command == "find":
        for group, title in (("definitions", "定义"), ("runtime", "运行引用"), ("tests", "测试"), ("docs", "文档")):
            if result[group]:
                print(f"【{title}】")
                for row in result[group]:
                    print(f"{row['file']}:{row['line']}  {row['section']}  {row['text']}")
        if not any(result.values()):
            print("没有找到匹配文本。")
    else:
        print_plan(result)


def positive(value):
    number = int(value)
    if number <= 0:
        raise argparse.ArgumentTypeError("请输入正整数")
    return number


def parser():
    cli = argparse.ArgumentParser(description="蛊道修仙 · 任务导航与隔离验证", allow_abbrev=False)
    cli.add_argument("--json", action="store_true", help="机器可读输出")
    group = cli.add_subparsers(dest="command", title="工作流")
    for name, help_text in (
        ("desk", "生成本地离线工作台"), ("doctor", "检查引擎与项目导航"), ("topics", "列出中文主题"),
        ("start", "记录任务基线"), ("find", "在代码、测试和文档中搜索原文"),
        ("plan", "列出实现入口与验证建议"), ("check", "运行所选检查"),
        ("review", "检查批次日志、画面与性能")):
        sub = group.add_parser(name, help=help_text, description=help_text, allow_abbrev=False)
        sub.add_argument("--json", action="store_true", default=argparse.SUPPRESS, help="机器可读输出")
        if name in ("doctor", "start", "plan", "check"):
            sub.add_argument("--godot", type=Path, help="Godot 4.3 stable 可执行文件")
        if name in ("start", "plan", "check"):
            sub.add_argument("terms", nargs="*", help="中文需求、脚本名、路径、专项名或文档、工具")
            sub.set_defaults(since=None, changed=False)
            if name != "start":
                source = sub.add_mutually_exclusive_group()
                source.add_argument("--since", metavar="编号", help="开工后发生变化的文件")
                source.add_argument("--changed", action="store_true", help="全部未提交文件，可能涉及很多专项")
            sub.add_argument("--visual", action="store_true", help="普通专项用两档窗口并补充推荐截图")
            sub.add_argument("--source-project", type=Path, help="隔离前使用的固定工程目录")
            sub.add_argument("--cold", action="store_true", help="不复用已导入纹理")
            sub.add_argument("--keep-project", action="store_true", help="保留隔离工程与专项图片")
            sub.add_argument("--timeout", type=positive, default=420, help="每个引擎进程超时秒数")
            if name == "check":
                sub.add_argument("--dry-run", action="store_true", help="只展示待执行命令")
                sub.add_argument("--report", action="store_true", help="保存离线复盘并对照本次两档窗口")
        if name == "find":
            sub.add_argument("term")
            sub.add_argument("--limit", type=positive, default=6, help="每类最多返回多少条")
        if name == "review":
            sub.add_argument("run")
            sub.add_argument("--before", help="同一任务的旧批次编号")
            sub.add_argument("--no-html", action="store_true", help="只读检查，不另存画面报告")
    return cli


def main(argv=None):
    args = parser().parse_args(argv)
    status = 0
    try:
        if args.command is None:
            result = summary()
        elif args.command == "desk":
            if __package__:
                from . import ai_desk
            else:
                import ai_desk
            result = ai_desk.build()
            if not args.json:
                print("AI 工作台  " + str(ROOT / result["html"]))
                return 0
        elif args.command == "doctor":
            result = doctor(args)
            status = int(bool(result["issues"]))
        elif args.command == "topics":
            result = [{"keywords": row.keywords, "checks": row.checks} for row in context.topics()]
        elif args.command == "find":
            result = context.find(args.term, args.limit)
            status = int(not any(result.values()))
        elif args.command == "review":
            result = ai_review.review(args.run, args.before, not args.no_html)
            status = int(not result["current"]["passed"])
            if not args.json:
                ai_review.display(result)
                return status
        else:
            result = prepare(args)
        if not args.json:
            display(args.command, result)
        if args.command == "check" and not args.dry_run:
            status = execute(result, args)
        if args.json:
            print(json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False))
        return status
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as error:
        if args.json:
            print(json.dumps({"error": str(error)}, ensure_ascii=False))
        else:
            print(f"无法完成  {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())

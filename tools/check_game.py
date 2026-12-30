"""Run isolated Godot checks; keep logs and screenshots outside the game project."""
from __future__ import annotations
import argparse, datetime, json, math, os, re, shutil, subprocess, sys, time, uuid
from contextlib import closing, contextmanager
from pathlib import Path
if __package__:
    from . import qa_snapshot
else:
    import qa_snapshot

is_link = qa_snapshot.is_link

ROOT=Path(__file__).resolve().parents[1]
DEFAULT_GODOT=Path(os.environ.get("LOCALAPPDATA",""))/"Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.3-stable_win64_console.exe"

RUN_NAME = re.compile(r"[0-9]{8}-[0-9]{6}-[0-9a-f]{6}")
KEEP_PROJECTS = {"passed": 3, "failed": 1}
READY = ".check-game-complete"


def engine_version(engine):
    result = subprocess.run([str(engine), "--version"], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=15,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    version = result.stdout.strip()
    if result.returncode or not re.fullmatch(r"4\.3\.stable(?:\.[\w.-]+)?", version):
        raise ValueError(f"Expected Godot 4.3 stable, found {version or result.stderr.strip()}")
    return version


@contextmanager
def protect_source(runs, source):
    """Pin a borrowed project for the whole run, including concurrent cleanups."""
    source = source.resolve()
    if not source.is_relative_to(runs) or source == runs:
        yield
        return
    name = source.relative_to(runs).parts[0]
    if not RUN_NAME.fullmatch(name):
        yield
        return
    # Publish the reader before checking the writer. A writer does the reverse.
    reader = runs / f".reading-{name}-{uuid.uuid4().hex}"
    reader.touch(exist_ok=False)
    try:
        if (runs / name / ".pruning").exists() or not source.is_dir():
            raise ValueError(f"Test snapshot is being cleaned or has expired: {source}")
        yield
    finally:
        reader.unlink(missing_ok=True)


def cached_runs(runs):
    for run in sorted(runs.iterdir(), reverse=True):
        try:
            if (not RUN_NAME.fullmatch(run.name) or is_link(run)
                    or not (run / "report.json").is_file() or not (run / "textures.json").is_file()
                    or not (run / "project").is_dir() or is_link(run / "project")):
                continue
            report = qa_snapshot.read_json(run / "report.json")
            if not (isinstance(report, list) and report and isinstance(report[0], dict)
                    and report[0].get("check") == "import" and report[0].get("passed") is True):
                continue
            with protect_source(runs, run / "project"):
                yield run
        except (OSError, ValueError):
            continue  # A concurrent cleanup may have won the claim.


def remove_old_project(run):
    """Only remove this runner's project, never the report directory or source."""
    if (run.parent != ROOT / ".test-runs" or not RUN_NAME.fullmatch(run.name)
            or is_link(run) or run.resolve() != run):
        return False
    project = run / "project"
    claim = run / ".pruning"
    try:
        claim.touch(exist_ok=False)
    except FileExistsError:
        return False
    try:
        if (any(run.parent.glob(f".reading-{run.name}-*"))
                or not (run / READY).is_file() or not (run / "report.json").is_file()):
            return False
        config = project / "project.godot"
        if (is_link(project) or project.resolve() != project
                or not config.is_file() or is_link(config)):
            return False
        namespace = f'config/custom_user_dir_name="Godot/app_userdata/Gudao-QA-{run.name}-'
        if not any(line.startswith(namespace) for line in config.read_text(encoding="utf-8").splitlines()):
            return False
        # Do not follow links, even inside a generated project.
        pending = [project]
        while pending:
            for child in pending.pop().iterdir():
                if is_link(child) or child.name == ".git":
                    return False
                if child.is_dir():
                    pending.append(child)
        shutil.rmtree(project)
        (run / READY).unlink()
        return True
    finally:
        claim.unlink(missing_ok=True)


def cleanup_projects(runs):
    """Rotate only completed, opted-in snapshots. Leave all evidence outside project/."""
    if runs != ROOT / ".test-runs" or is_link(runs) or runs.resolve() != runs:
        return
    finished = {key: [] for key in KEEP_PROJECTS}
    for run in runs.iterdir():
        if not RUN_NAME.fullmatch(run.name):
            continue
        try:
            marker = run / READY
            if (is_link(run) or not marker.is_file() or is_link(marker)
                    or not (run / "project").is_dir() or is_link(run / "project")
                    or not (run / "report.json").is_file()):
                continue
            status = marker.read_text(encoding="utf-8")
            if status in finished:
                finished[status].append((marker.stat().st_mtime_ns, run))
        except (OSError, UnicodeError) as error:
            print(f"WARNING inspecting {run}: {error}", file=sys.stderr)
    for status, entries in finished.items():
        for _, run in sorted(entries, reverse=True)[KEEP_PROJECTS[status]:]:
            try:
                if remove_old_project(run):
                    print(f"CLEANED {run / 'project'}", flush=True)
            except (OSError, UnicodeError) as error:
                print(f"WARNING cleaning {run}: {error}", file=sys.stderr)


SHOTS = {
    "aperture", "atlasfull", "bag", "baidistrict", "baishop",
    "baivillage", "bandits", "blockimpact", "blockmountain", "body",
    "camp", "caravan", "caravantrade", "cave", "character",
    "clanspring", "commissions", "comp", "damageinterior", "deepcave",
    "destruction", "drops", "elements", "exploration", "fog",
    "gublack", "gucombat", "gucricket", "gudefense", "gujade",
    "gulight", "guliquor", "gushop", "gutraining", "guwave2",
    "guwave2food", "guwave2shop", "guwhite", "interior", "itembandage",
    "itembear_meat", "itemboar_meat", "itemcurrency", "itemdeer_meat", "itempheasant_meat",
    "itempork_ration", "itemrabbit_meat", "itemtimber", "itemwolf_meat", "journal",
    "layermap", "map", "maparrival", "mapexit", "mapfrontier",
    "mapguide", "mapzoom", "meditation", "menu", "minimal",
    "notes", "npcdead", "npcinspect", "npcitems", "npcloot",
    "npcrelations", "npcsell", "npcstatus", "occlusion", "population",
    "populationmotion", "reaction", "refine", "repair", "shop",
    "underground", "village", "villagedirections", "villagemap", "vitals",
    "vitalswide", "waterfall", "wildlife", "wildlifebeasts", "wildlifecultivate",
    "wildlifefield", "wildlifemotion", "worldmap", "xiongclinic", "xiongdistrict",
    "xiongvillage",
}

# SceneTree suites instantiate the real main scene. Other suites use its test subclass.
MAIN_TESTS = (
    "depthtest",
    "adventuretest", "appearancetest", "arttest", "awakeningtest", "balancetest", "bodygutest",
    "canonpeopletest", "canontest", "centraltest", "charactertest", "combattest", "controltest",
    "consoletest", "droptest", "dueltest", "eastseatest", "exchangetest", "fiveregionstest", "guupgradetest", "guvfxtest", "hundredgutest",
    "inspecttest", "journeytest", "librarytest", "livingtest", "limbtest", "maptest", "northplainstest", "pilgrimagetest",
    "multigutest", "populationtest", "rendertest", "shangtest", "sixtygutest", "socialtest",
    "southterraintest", "southwildstest", "statustest", "terraintest", "uilayouttest", "utilitygutest",
    "villagetest", "weathertest", "westdeserttest", "wildlifeanimtest", "wildlifetest", "ecologytest", "zoomtest",
)
SCENE_TESTS = {
    "atlasexporttest": "AtlasExportTests.gd",
    "feedingsavetest": "FeedingSaveTests.gd",
    "gulocationsavetest": "GuLocationSaveTests.gd",
    "inventorystonetest": "InventoryStoneTests.gd",
    "refinesavetest": "RefineSaveTests.gd",
    "southapproachtest": "SouthApproachTests.gd",
    "southcamptest": "SouthCampDirectionsTests.gd",
    "southlandmarktest": "SouthLandmarkTests.gd",
    "southordertest": "SouthOrderTests.gd",
    "southwayposttest": "SouthWaypostTests.gd",
    "stonesavetest": "StoneSaveTests.gd",
    "treatmentsavetest": "TreatmentSaveTests.gd",
    "worldquerytest": "WorldQueryTests.gd",
}
CHECKS = {name: f"{name.upper()} checked=" for name in (*MAIN_TESTS, *SCENE_TESTS)}
CHECKS.update(perftest="PERF fps=", perfscenes="PERF_SUMMARY ", weatherperf="PERF_SUMMARY ")


def resolve_suite_entry(project):
    if (project / "tests/test_main.tscn").is_file():
        return ["res://tests/test_main.tscn"], "tests"
    if (project / "scripts/CanonTests.gd").is_file():
        return [], "scripts"  # Legacy snapshots dispatched tests from Main.gd.
    raise ValueError("This project has no test entry point. Use a development source tree instead of a release snapshot.")


def suite_passed(output, marker):
    # Match the requested suite, including restart runs and optional counters.
    summaries = [line for line in output.splitlines() if line.startswith(marker)]
    return len(summaries) == 1 and bool(re.fullmatch(
        re.escape(marker) + r"[1-9]\d*(?: \w+=\d+)* failures=\[\]", summaries[0]))


def performance_scenes(label):
    required={"opening"}
    if label=="weatherperf":
        required={"weather_"+name for name in ("clear","night","storm","hail","blizzard","sandstorm","tsunami")}
    if label=="perfscenes":
        required.update({"walk","frontier_travel","wide_view","underground","deep_cave","interior","wildlife_combat",
                         "market_s_trade","market_ge_camp","market_c_dijun","market_w_shalang","market_e_sail",
                         "eastern_voyage"})
    return required


def assess_performance(output, label):
    """Require measured budgets; a successful run is not a performance pass."""
    required=performance_scenes(label)
    samples=[]
    try:
        samples=[json.loads(line.removeprefix("PERF_SUMMARY ")) for line in output.splitlines() if line.startswith("PERF_SUMMARY ")]
        if any(not isinstance(s, dict) or not isinstance(s.get("scene"), str)
               or any(type(s.get(k)) not in (int, float) or not math.isfinite(s[k])
                      for k in ("frames", "sample_seconds", "fps_mean", "p95_ms")) for s in samples):
            return False, []
        passed=required=={s["scene"] for s in samples} and len(samples)==len(required)
        for s in samples:
            passed=passed and s["passed"] is True and s["full_quality"] is True and s["frames"]>0 and s["sample_seconds"]>=4.5 and s["fps_mean"]>=55 and 0<s["p95_ms"]<=22
    except (ValueError, KeyError, TypeError, OverflowError):
        passed=False
        samples=[]
    return bool(passed),samples

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",type=Path,default=DEFAULT_GODOT)
    parser.add_argument("--source-project",type=Path,default=ROOT/"godot",help="Source project or a pinned snapshot; user data is always isolated")
    parser.add_argument("--reuse-imports", action="store_true",
                        help="Seed matching texture imports from a completed QA run. Always re-import and run checks.")
    parser.add_argument("--keep-project",action="store_true",
                        help="Keep this project indefinitely (default: rotate the last 3 passes and 1 failure)")
    parser.add_argument("--checks",nargs="*",choices=CHECKS,default=["canontest"])
    parser.add_argument("--screenshots",nargs="*",choices=sorted(SHOTS),default=[])
    parser.add_argument("--timeout",type=int,default=240)
    parser.add_argument("--resolution",default="1280x720")
    args=parser.parse_args()
    if not args.godot.is_file(): parser.error("Godot executable not found; supply --godot")
    runs=ROOT/".test-runs"
    runs.mkdir(exist_ok=True)
    if is_link(runs) or runs.resolve()!=runs:
        parser.error("Expected a local .test-runs directory inside the repository")
    if runs.is_relative_to(args.source_project.resolve()) or not (args.source_project / "project.godot").is_file():
        parser.error("--source-project must be a Godot project directory outside its own output tree")
    if args.timeout <= 0 or not re.fullmatch("[1-9][0-9]*x[1-9][0-9]*", args.resolution):
        parser.error("Expected a positive timeout and a resolution such as 1280x720")
    args.checks = list(dict.fromkeys(args.checks))
    args.screenshots = list(dict.fromkeys(args.screenshots))
    try:
        args.version = engine_version(args.godot) if args.reuse_imports else ""
        with protect_source(runs,args.source_project):
            return run_checks(args,runs)
    except (ValueError, OSError, subprocess.TimeoutExpired) as error:
        parser.error(str(error))


def run_checks(args,runs):
    if args.checks or args.screenshots:
        test_scene, suite_dir = resolve_suite_entry(args.source_project)
    run=runs/(datetime.datetime.now().strftime("%Y%m%d-%H%M%S")+"-"+uuid.uuid4().hex[:6])
    run.mkdir()
    started = time.monotonic()
    print("RUN "+str(run),flush=True)
    project=run/"project"
    # .import sidecars contain checked-in texture options and resource UIDs.
    # Copy them with the sources. Godot rebuilds the actual .godot cache in isolation.
    shutil.copytree(args.source_project,project,ignore=qa_snapshot.ignored)
    files = qa_snapshot.inputs(project)
    donor, reused = "", 0
    if args.reuse_imports:
        with closing(cached_runs(runs)) as candidates:
            donor, reused = qa_snapshot.seed_textures(project, files, args.version, candidates)
        print(f"TEXTURES reused={reused} from={donor or 'cold'} Godot={args.version}", flush=True)
    qa_snapshot.write_json(run / "snapshot.json", {
        "files": files, "sha256": qa_snapshot.fingerprint(files), "reused_textures": reused,
        "donor": donor, "checks": args.checks, "screenshots": args.screenshots, "resolution": args.resolution,
    })
    original=(project/"project.godot").read_text(encoding="utf-8")
    # GDBox automatically registers even a headless import. Keep QA copies out of its project list.
    def without_gdbox(match):
        plugins = match[2].split(",")
        link = '"res://addons/gdbox_link/plugin.cfg"'
        if not any(p.strip() == link for p in plugins):
            return match[0]
        return match[1] + ", ".join(p.strip() for p in plugins if p.strip() != link) + ")"
    original = re.sub(r'^(enabled\s*=\s*PackedStringArray\()([^\n)]*)\)', without_gdbox, original, flags=re.M)
    report=[]
    def namespace(label):
        # Keep the real title in screenshots, but never inherit a player directory override.
        config=re.sub(r'^config/(?:use_custom_user_dir|custom_user_dir_name)(?:\.[^=\n]+)?=.*\n?', '', original, flags=re.M)
        if "[application]" not in config: raise ValueError("Cannot isolate user:// without [application]")
        directory=f'Godot/app_userdata/Gudao-QA-{run.name}-{label}'
        config=config.replace("[application]",f'[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{directory}"')
        (project/"project.godot").write_text(config,encoding="utf-8")
    def execute(label,extra,expected=None,shot=None):
        step_started = time.monotonic()
        command=[str(args.godot),"--path",str(project),*extra]
        performance=None
        if shot:
            # Other suites may already have produced a capture with the same name.
            shot.unlink(missing_ok=True)
        try:
            result=subprocess.run(command,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=args.timeout,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
            output=result.stdout+result.stderr
            passed=result.returncode==0 and not re.search(r"SCRIPT ERROR|Parse Error|^\s*(?:USER )?ERROR:",output,re.M)
            if shot:
                if shot.is_file() and shot.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
                    shutil.copy2(shot,run/shot.name)
                else:
                    output+=f"\nMissing or invalid screenshot {shot.name}\n"
                    passed=False
            if expected:
                if expected.endswith(" checked="):
                    passed=passed and suite_passed(output,expected)
                else:
                    passed=passed and expected in output
            execution_passed=bool(passed)
            if label in ("perftest","perfscenes","weatherperf"):
                budget_passed,samples=assess_performance(output,label)
                performance={"execution_passed":execution_passed,"budget_passed":budget_passed,"samples":samples,"minimum_fps":55,"maximum_p95_ms":22}
                passed=passed and budget_passed
        except subprocess.TimeoutExpired as e:
            def decoded(value):
                return value.decode("utf-8",errors="replace") if isinstance(value,bytes) else (value or "")
            output="TIMEOUT\n"+decoded(e.stdout)+decoded(e.stderr)
            passed=False
        (run/(label+".log")).write_text(output,encoding="utf-8")
        report.append({"check":label,"passed":bool(passed),"command":command,"source_project":str(args.source_project.resolve()),
                       "seconds":round(time.monotonic()-step_started, 3),
                       **({"performance":performance} if performance is not None else {})})
        print(("PASS " if passed else "FAIL ")+label,flush=True)
        if performance is not None:
            print("  execution="+("ok" if performance["execution_passed"] else "failed")+" budget="+("met" if performance["budget_passed"] else "not met / missing measurements"),flush=True)
            for s in performance["samples"]:
                print(f"  {s.get('scene')}: fps={s.get('fps_mean')} p95_ms={s.get('p95_ms')} draws={s.get('draws_median')} nodes={s.get('nodes')}",flush=True)
        if not passed: print(output[-6000:],flush=True)
        return passed
    namespace("import")
    if execute("import",["--headless","--import"]):
        version = re.search(r"^Godot Engine v([\w.-]+)", (run / "import.log").read_text(encoding="utf-8"), re.M)
        if version:
            try:
                qa_snapshot.write_json(run / "textures.json", {
                    "key": qa_snapshot.cache_key(version[1], files), "items": qa_snapshot.texture_index(project, files),
                    "editor_sha256": qa_snapshot.editor_digest(project)})
            except (OSError, ValueError) as error:
                print(f"WARNING indexing textures: {error}", file=sys.stderr)
        report[0]["ready_seconds"] = round(time.monotonic() - started, 3)
        print(f"READY {report[0]['ready_seconds']:.2f}s including copy and import", flush=True)
        for check in args.checks:
            namespace(check)
            extra=["--resolution", args.resolution]
            if check in SCENE_TESTS:
                extra+=["--script", "res://"+suite_dir+"/"+SCENE_TESTS[check]]
            else:
                extra+=[*test_scene,"--","--"+check]
            passed=execute(check,extra,CHECKS[check])
            if check=="charactertest" and passed:
                execute("characterrestart",extra,CHECKS[check])
        for shot in args.screenshots:
            namespace("shot"+shot)
            execute("shot"+shot,["--resolution",args.resolution,*test_scene,"--","--shot"+shot],
                    "SHOT",project/f"shot_{shot}.png")
    (run/"report.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf-8")
    latest=run/"latest.tmp"
    latest.write_text(str(run),encoding="utf-8")
    latest.replace(runs/"latest.txt")
    passed=all(x["passed"] for x in report)
    try:
        if not args.keep_project:
            (run/READY).write_text("passed" if passed else "failed",encoding="utf-8")
        cleanup_projects(runs)
    except OSError as error:
        print(f"WARNING automatic cleanup: {error}",file=sys.stderr)
    print("REPORT "+str(run/"report.json"),flush=True)
    return 0 if passed else 1

if __name__=="__main__": raise SystemExit(main())

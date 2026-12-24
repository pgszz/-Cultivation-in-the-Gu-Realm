"""Run isolated Godot checks; keep logs and screenshots outside the game project."""
from __future__ import annotations
import argparse, datetime, json, os, re, shutil, subprocess, uuid
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
DEFAULT_GODOT=Path(os.environ.get("LOCALAPPDATA",""))/"Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.3-stable_win64_console.exe"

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
    "adventuretest", "appearancetest", "arttest", "awakeningtest", "bodygutest",
    "canonpeopletest", "canontest", "charactertest", "controltest", "customizetest",
    "droptest", "exchangetest", "guupgradetest", "guvfxtest", "hundredgutest",
    "inspecttest", "journeytest", "librarytest", "maptest", "pilgrimagetest",
    "populationtest", "rendertest", "shangtest", "sixtygutest", "socialtest",
    "southwildstest", "statustest", "terraintest", "uilayouttest", "utilitygutest",
    "villagetest", "wildlifeanimtest", "wildlifetest",
)
SCENE_TESTS = {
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
CHECKS.update(perftest="PERF fps=", perfscenes="PERF_SUMMARY ")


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


def assess_performance(output, label):
    """Require measured budgets; a successful run is not a performance pass."""
    required={"opening"}
    if label=="perfscenes": required.update({"walk","frontier_travel","wide_view","underground","deep_cave","interior","wildlife_combat"})
    samples=[]
    try:
        samples=[json.loads(line.removeprefix("PERF_SUMMARY ")) for line in output.splitlines() if line.startswith("PERF_SUMMARY ")]
        passed=required=={s["scene"] for s in samples} and len(samples)==len(required)
        for s in samples:
            passed=passed and s["passed"] is True and s["full_quality"] is True and s["frames"]>0 and s["sample_seconds"]>=4.5 and s["fps_mean"]>=55 and 0<s["p95_ms"]<=22
    except (ValueError, KeyError, TypeError):
        passed=False
        samples=[]
    return bool(passed),samples

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",type=Path,default=DEFAULT_GODOT)
    parser.add_argument("--source-project",type=Path,default=ROOT/"godot",help="Source project or a pinned snapshot; user data is always isolated")
    parser.add_argument("--checks",nargs="*",choices=CHECKS,default=["canontest"])
    parser.add_argument("--screenshots",nargs="*",choices=sorted(SHOTS),default=[])
    parser.add_argument("--timeout",type=int,default=240)
    parser.add_argument("--resolution",default="1280x720")
    args=parser.parse_args()
    if not args.godot.is_file(): parser.error("Godot executable not found; supply --godot")
    if args.checks or args.screenshots:
        try:
            test_scene, suite_dir = resolve_suite_entry(args.source_project)
        except ValueError as error:
            parser.error(str(error))
    run=ROOT/".test-runs"/(datetime.datetime.now().strftime("%Y%m%d-%H%M%S")+"-"+uuid.uuid4().hex[:6])
    project=run/"project"
    shutil.copytree(args.source_project,project,ignore=shutil.ignore_patterns(".godot","screenshots","shot_*.png","*.import"))
    original=(project/"project.godot").read_text(encoding="utf-8")
    report=[]
    def namespace(label):
        # Keep the real title in screenshots, but never inherit a player directory override.
        config=re.sub(r'^config/(?:use_custom_user_dir|custom_user_dir_name)(?:\.[^=\n]+)?=.*\n?', '', original, flags=re.M)
        if "[application]" not in config: raise ValueError("Cannot isolate user:// without [application]")
        directory=f'Godot/app_userdata/Gudao-QA-{run.name}-{label}'
        config=config.replace("[application]",f'[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{directory}"')
        (project/"project.godot").write_text(config,encoding="utf-8")
    def execute(label,extra,expected=None,shot=None):
        command=[str(args.godot),"--path",str(project),*extra]
        performance=None
        if shot:
            # Other suites may already have produced a capture with the same name.
            shot.unlink(missing_ok=True)
        try:
            result=subprocess.run(command,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=args.timeout,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
            output=result.stdout+result.stderr
            passed=result.returncode==0 and not re.search(r"SCRIPT ERROR|Parse Error|(^|\n)ERROR:",output)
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
            if label in ("perftest","perfscenes"):
                budget_passed,samples=assess_performance(output,label)
                performance={"execution_passed":execution_passed,"budget_passed":budget_passed,"samples":samples,"minimum_fps":55,"maximum_p95_ms":22}
                passed=passed and budget_passed
        except subprocess.TimeoutExpired as e:
            def decoded(value):
                return value.decode("utf-8",errors="replace") if isinstance(value,bytes) else (value or "")
            output="TIMEOUT\n"+decoded(e.stdout)+decoded(e.stderr)
            passed=False
        (run/(label+".log")).write_text(output,encoding="utf-8")
        report.append({"check":label,"passed":bool(passed),"command":command,"source_project":str(args.source_project.resolve()),**({"performance":performance} if performance is not None else {})})
        print(("PASS " if passed else "FAIL ")+label,flush=True)
        if performance is not None:
            print("  execution="+("ok" if performance["execution_passed"] else "failed")+" budget="+("met" if performance["budget_passed"] else "not met / missing measurements"),flush=True)
            for s in performance["samples"]:
                print(f"  {s.get('scene')}: fps={s.get('fps_mean')} p95_ms={s.get('p95_ms')} draws={s.get('draws_median')} nodes={s.get('nodes')}",flush=True)
        if not passed: print(output[-6000:],flush=True)
        return passed
    namespace("import")
    print("RUN "+str(run),flush=True)
    if execute("import",["--headless","--import"]):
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
            if check=="customizetest" and passed:
                execute("customizerestart",extra,CHECKS[check])
        for shot in args.screenshots:
            namespace("shot"+shot)
            execute("shot"+shot,["--resolution",args.resolution,*test_scene,"--","--shot"+shot],
                    "SHOT",project/f"shot_{shot}.png")
    (run/"report.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf-8")
    (ROOT/".test-runs/latest.txt").write_text(str(run),encoding="utf-8")
    print("REPORT "+str(run/"report.json"),flush=True)
    return 0 if all(x["passed"] for x in report) else 1

if __name__=="__main__": raise SystemExit(main())

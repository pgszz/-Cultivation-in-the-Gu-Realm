"""Check test dispatch, runtime packaging and Godot result markers."""
from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import check_game
from check_game import ROOT, MAIN_TESTS, SCENE_TESTS, assess_performance, resolve_suite_entry, suite_passed
from package_win64 import inputs


class SuiteTests(unittest.TestCase):
    def test_exact_result(self):
        marker = "POPULATIONTEST checked="
        valid = marker + "287 moved=33 routes=56 failures=[]"
        self.assertTrue(suite_passed(valid, marker))
        for invalid in (valid.replace("287", "0"), valid.replace("[]", "[failure]"),
                        "OTHERTEST checked=1 failures=[]", valid + "\n" + valid):
            self.assertFalse(suite_passed(invalid, marker))

    def test_project_layout(self):
        self.assertEqual(resolve_suite_entry(ROOT / "godot"), (["res://tests/test_main.tscn"], "tests"))
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            (project / "scripts").mkdir()
            (project / "scripts/Main.gd").touch()
            with self.assertRaisesRegex(ValueError, "no test entry point"):
                resolve_suite_entry(project)
            (project / "scripts/CanonTests.gd").touch()
            self.assertEqual(resolve_suite_entry(project), ([], "scripts"))

    def test_entry_points(self):
        tests = ROOT / "godot/tests"
        source = (tests / "TestMain.gd").read_text(encoding="utf8")
        cases = set(re.findall(r'"([a-z]+test)"', source))
        self.assertEqual(cases, set(MAIN_TESTS) | {"perftest"})
        for script in SCENE_TESTS.values():
            self.assertTrue((tests / script).is_file(), script)

    def test_release_scripts(self):
        project = ROOT / "godot"
        runtime = {p.relative_to(project).as_posix() for p in (project / "scripts").rglob("*.gd")}
        packed = {name for name in inputs(project) if name.endswith(".gd")}
        self.assertEqual(runtime, packed)
        self.assertFalse(any(name.endswith("Tests.gd") for name in packed))
        for name in runtime:
            text = (project / name).read_text(encoding="utf8")
            self.assertNotIn("res://tests/", text, name)
            self.assertNotRegex(text, r"\b\w+Tests\.new\(", name)

    def test_weather_assets_in_release(self):
        project = ROOT / "godot"
        packed = set(inputs(project))
        icons = "assets/ui/weather/"
        script = (project / "scripts/ui/WeatherIcon.gd").read_text(encoding="utf8")
        symbols = re.findall(r'preload\("res://(assets/ui/weather/[a-z_]+\.svg)"\)', script)
        self.assertEqual(len(set(symbols)), 9)
        for path in symbols:
            self.assertIn(path, packed)
            self.assertIn(path + ".import", packed)
        self.assertIn(icons + "MIT.txt", packed)
        self.assertIn(icons + "SOURCE.json", packed)
        for kind in ("sky", "ground", "particles"):
            self.assertIn(f"assets/fx/weather_{kind}.gdshader", packed)


class CleanupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.runs = self.root / ".test-runs"
        self.runs.mkdir()
        self.source = self.root / "godot"
        (self.source / "tests").mkdir(parents=True)
        (self.source / "tests/test_main.tscn").touch()
        (self.source / "project.godot").write_text("[application]\n", encoding="utf-8")
        root = patch.object(check_game, "ROOT", self.root)
        root.start()
        self.addCleanup(root.stop)
        self.output = io.StringIO()

    def run_check(self, *flags, passed=True):
        def engine(command, **kwargs):
            project = Path(command[command.index("--path") + 1])
            (project / ".godot").mkdir(exist_ok=True)
            (project / ".godot/cache").write_bytes(b"imported")
            if command[-1] == "--shotmenu":
                (project / "shot_menu.png").write_bytes(b"\x89PNG\r\n\x1a\nimage")
            return subprocess.CompletedProcess(command, 0 if passed else 1, "SHOT", "")

        argv = ["check_game.py", "--godot", sys.executable, "--checks", *flags]
        with patch.object(sys, "argv", argv), patch.object(subprocess, "run", engine), \
                redirect_stdout(self.output), redirect_stderr(self.output):
            self.assertEqual(check_game.main(), 0 if passed else 1)
        run = Path((self.runs / "latest.txt").read_text(encoding="utf-8"))
        self.assertEqual(json.loads((run / "report.json").read_text(encoding="utf-8"))[0]["passed"], passed)
        return run

    def oldest(self, run):
        os.utime(run / check_game.READY, (1_600_000_000, 1_600_000_000))

    def test_rollover_keeps_evidence_latest_failure_and_pinned_project(self):
        first = self.run_check("--screenshots", "menu")
        self.oldest(first)
        pinned = self.run_check("--keep-project")
        failed = self.run_check(passed=False)
        self.oldest(failed)
        recent = [self.run_check() for _ in range(3)]
        self.assertTrue((failed / "project").is_dir())
        last_failure = self.run_check(passed=False)
        for old in (first, failed):
            self.assertFalse((old / "project").exists())
            self.assertTrue((old / "report.json").is_file())
            self.assertTrue((old / "import.log").is_file())
        self.assertTrue((first / "shot_menu.png").is_file())
        for run in [*recent, pinned, last_failure]:
            self.assertTrue((run / "project/.godot/cache").is_file())
        self.assertTrue((self.source / "project.godot").is_file())
        self.assertIn("CLEANED", self.output.getvalue())

    def test_source_pinned_during_reuse_and_parallel_cleanup(self):
        first = self.run_check()
        self.oldest(first)
        source = first / "project"
        with check_game.protect_source(self.runs, source):
            for _ in range(3):
                self.run_check()
            self.assertTrue(source.is_dir())
        self.run_check("--source-project", str(source))
        self.assertTrue(source.is_dir())
        (first / ".pruning").touch()
        with self.assertRaisesRegex(ValueError, "being cleaned"):
            with check_game.protect_source(self.runs, source):
                self.fail("reader entered during cleanup")
        self.assertFalse(list(self.runs.glob(".reading-*")))
        (first / ".pruning").unlink()
        self.run_check()
        self.assertFalse(source.exists())

    def test_unowned_incomplete_and_changed_projects_are_skipped(self):
        legacy = self.run_check()
        (legacy / check_game.READY).unlink()
        incomplete = self.run_check()
        (incomplete / "report.json").unlink()
        changed = self.run_check()
        self.oldest(changed)
        (changed / "project/project.godot").write_text("[application]\n", encoding="utf-8")
        custom = self.run_check().rename(self.runs / "manual-snapshot")
        for _ in range(4):
            self.run_check()
        for run in (legacy, incomplete, changed, custom):
            self.assertTrue((run / "project/project.godot").is_file())

    def test_reparse_point_never_traversed(self):
        first = self.run_check()
        self.oldest(first)
        cache = first / "project/.godot"
        original = check_game.is_link
        with patch.object(check_game, "is_link", lambda path: path == cache or original(path)):
            for _ in range(3):
                self.run_check()
        self.assertTrue((cache / "cache").is_file())

    def test_moved_run_and_unrelated_roots_cannot_be_cleaned(self):
        run = self.run_check()
        archive = self.root / "archive"
        archive.mkdir()
        moved = run.rename(archive / run.name)
        self.assertFalse(check_game.remove_old_project(moved))
        check_game.cleanup_projects(archive)
        self.assertTrue((moved / "project/project.godot").is_file())

    def test_failed_cleanup_warns_without_changing_results_and_retries(self):
        old = self.run_check(passed=False)
        self.oldest(old)
        with patch.object(check_game.shutil, "rmtree", side_effect=PermissionError("in use")):
            self.run_check(passed=False)
            self.run_check()
        self.assertIn("WARNING cleaning", self.output.getvalue())
        self.assertFalse((old / ".pruning").exists())
        self.assertTrue((old / "project").is_dir())
        self.run_check()
        self.assertFalse((old / "project").exists())


class PerformanceGateTests(unittest.TestCase):
    def sample(self, **overrides):
        data=dict(scene="opening",passed=True,full_quality=True,frames=300,
                  sample_seconds=5.0,fps_mean=60.0,p95_ms=16.8)
        data.update(overrides)
        return "PERF_SUMMARY "+json.dumps(data)

    def test_old_marker_does_not_pass(self):
        output="\n".join(f"PERF fps={fps} draws=745 objects=19765 nodes=11458" for fps in (17,29,29,29,27))
        self.assertFalse(assess_performance(output,"perftest")[0])

    def test_runner_rechecks_budget(self):
        for data in (dict(fps_mean=29),dict(p95_ms=34),dict(full_quality=False),
                     dict(sample_seconds=0.5),dict(frames=0),dict(passed=False)):
            self.assertFalse(assess_performance(self.sample(**data),"perftest")[0])
        self.assertTrue(assess_performance(self.sample(),"perftest")[0])

    def test_full_performance_includes_active_routes_and_voyage(self):
        baseline = ("opening", "walk", "frontier_travel", "wide_view", "underground", "deep_cave",
                    "interior", "wildlife_combat")
        markets = ("market_s_trade", "market_ge_camp", "market_c_dijun", "market_w_shalang", "market_e_sail")
        regions = "\n".join(self.sample(scene=name) for name in baseline + markets)
        self.assertFalse(assess_performance(regions, "perfscenes")[0])
        self.assertTrue(assess_performance(regions + "\n" + self.sample(scene="eastern_voyage"), "perfscenes")[0])

    def test_weather_performance_checks_the_full_set(self):
        names = ("clear", "night", "storm", "hail", "blizzard", "sandstorm", "tsunami")
        samples = [self.sample(scene="weather_" + name) for name in names]
        self.assertTrue(assess_performance("\n".join(samples), "weatherperf")[0])
        self.assertFalse(assess_performance("\n".join(samples[:-1]), "weatherperf")[0])
        samples[2] = self.sample(scene="weather_storm", p95_ms=23.6)
        self.assertFalse(assess_performance("\n".join(samples), "weatherperf")[0])

    def test_missing_duplicate_or_malformed_results_fail(self):
        for output in (self.sample(),"PERF_SUMMARY {","PERF_SUMMARY []"):
            self.assertFalse(assess_performance(output,"perfscenes")[0])
        self.assertFalse(assess_performance(self.sample()+"\n"+self.sample(),"perftest")[0])


if __name__=="__main__":
    unittest.main()

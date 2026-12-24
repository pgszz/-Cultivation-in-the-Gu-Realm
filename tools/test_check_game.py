"""Check test dispatch, runtime packaging and Godot result markers."""
import json
from pathlib import Path
import re
import tempfile
import unittest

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

    def test_missing_duplicate_or_malformed_results_fail(self):
        for output in (self.sample(),"PERF_SUMMARY {","PERF_SUMMARY []"):
            self.assertFalse(assess_performance(output,"perfscenes")[0])
        self.assertFalse(assess_performance(self.sample()+"\n"+self.sample(),"perftest")[0])


if __name__=="__main__":
    unittest.main()

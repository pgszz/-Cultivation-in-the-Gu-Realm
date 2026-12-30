"""Recheck local evidence without starting Godot or depending on old user runs."""
from base64 import b64decode
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import ai
import ai_desk
import ai_review as review
import check_game
import qa_snapshot as qa


PIXEL = b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")


class TestReview(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        override = patch.object(review, "ROOT", self.root)
        override.start()
        self.addCleanup(override.stop)
        self.live = self.root / "godot"
        self.live.mkdir()
        (self.live / "project.godot").write_text("[application]",encoding="utf-8")
        self.runs = self.root / ".test-runs"
        self.key = "20261229-120001-0000ab"
        self.prev = "20261229-120000-0000aa"

    def batch(self, key, label=None, output="", *, passed=True, snapshot=True, ready=20.0):
        folder = self.runs / key
        (folder / "project/tests").mkdir(parents=True)
        rows = [{"check":"import","passed":True,"ready_seconds":ready,"source_project":str(self.live)}]
        (folder / "import.log").write_text("Godot Engine v4.3.stable.official.example\n",encoding="utf-8")
        if label:
            row = {"check":label, "passed":passed}
            if label == "perftest":
                row["performance"] = {"execution_passed":True}
            rows.append(row)
            (folder / (label+".log")).write_text(output,encoding="utf-8")
        qa.write_json(folder / "report.json",rows)
        if snapshot:
            files = qa.inputs(self.live)
            qa.write_json(folder / "snapshot.json",{"files":files,"sha256":qa.fingerprint(files),
                          "resolution":"1280x720","checks":[label] if label else [],"reused_textures":0})
        return folder

    def test_reads_named_batch_and_rejects_newer_source_as_current(self):
        folder = self.batch(self.key,"uilayouttest","UILAYOUTTEST checked=19 failures=[]\n")
        (folder / "project/shot_ui_body.png").write_bytes(PIXEL)
        (self.runs / "latest.txt").write_text("another task",encoding="utf-8")
        (self.live / "main.gd").touch()
        result = review.review(self.key)
        data = result["current"]
        self.assertTrue(data["passed"])
        self.assertEqual(data["assertions"],19)
        self.assertEqual(data["changed_examples"],["main.gd"])
        self.assertEqual(data["drift"],1)
        self.assertEqual(data["images"]["ui_body"]["width"],1)
        page = self.root / result["html"]
        self.assertTrue(page.is_file())
        self.assertEqual((page.parent / data["images"]["ui_body"]["url"]).read_bytes(),PIXEL)
        self.assertFalse(list(self.runs.glob(".reading-*")))
        self.assertNotIn("/*BATCH_DATA*/",page.read_text(encoding="utf-8"))
        self.assertEqual(ai_desk.cards(page.parent.parent)[0]["id"],self.key)
        with patch.object(review,"COPY_LIMIT",0):
            large = review.review(self.key)["current"]
            self.assertTrue(large["images"]["ui_body"]["url"].startswith("../../"+self.key+"/project/"))
            self.assertIn("--keep-project",large["notes"][-1])

    def test_missing_empty_logs_wrong_marker_missing_restart_or_screenshot_fail(self):
        folder = self.batch(self.key,"charactertest","CHARACTERTEST checked=4 failures=[]")
        current = review.review(self.key,html=False)["current"]
        self.assertFalse(current["passed"])
        self.assertIn("角色重启",current["errors"][0])
        log = folder / "charactertest.log"
        for text in ("","TIMEOUT\n","OTHERTEST checked=3 failures=[]",
                     "USER ERROR: stale\nCHARACTERTEST checked=4 failures=[]"):
            log.write_text(text,encoding="utf-8")
            self.assertFalse(review.review(self.key,html=False)["current"]["steps"][1]["passed"])
        log.unlink()
        self.assertFalse(review.review(self.key,html=False)["current"]["steps"][1]["passed"])
        folder = self.batch(self.prev,"shotmenu","SHOT menu")
        for payload in (b"wrong",PIXEL[:24],PIXEL[:-1]):
            (folder / "shot_menu.png").write_bytes(payload)
            self.assertFalse(review.review(self.prev,html=False)["current"]["passed"])
        (folder / "shot_menu.png").write_bytes(PIXEL)
        self.assertTrue(review.review(self.prev,html=False)["current"]["passed"])

    def test_script_error_location_old_snapshot_and_html_escaping(self):
        folder = self.batch(self.key,snapshot=False)
        bad = "</script><script>throw Error('bad')</script>"
        (folder / "import.log").write_text("SCRIPT ERROR: Parse Error: "+bad+
                 "\n    at: GDScript::reload (res://main.gd:2)\nERROR: secondary\n",encoding="utf-8")
        result = review.review(self.key)
        self.assertIsNone(result["current"]["drift"])
        self.assertFalse(result["current"]["passed"])
        self.assertIn("res://main.gd:2",result["current"]["steps"][0]["error"])
        self.assertNotIn(bad, (self.root/result["html"]).read_text(encoding="utf-8"))
        with redirect_stdout(io.StringIO()) as output:
            self.assertEqual(ai.main(["review",self.key,"--no-html","--json"]),1)
        self.assertFalse(json.loads(output.getvalue())["current"]["passed"])

    def test_maps_literal_failure_in_the_right_copy_and_protects_snapshots(self):
        folder = self.batch(self.key,"canontest",'CANONTEST FAIL 长文本\nCANONTEST checked=5 failures=["长文本"]',passed=False)
        (folder / "project/tests/MapTests.gd").write_text('extends Node\n\ttest.expect(false,"长文本")\n',encoding="utf-8")
        result = review.review(self.key,html=False)["current"]
        self.assertEqual(result["steps"][1]["assertion_source"],"res://tests/MapTests.gd:2")
        (folder / ".pruning").touch()
        with self.assertRaises(ValueError):
            review.review(self.key,html=False)
        self.assertFalse(list(self.runs.glob(".reading-*")))

    def test_path_checks_missing_summary_and_tampered_inputs(self):
        folder = self.batch(self.key)
        for key in ("../"+self.key, self.key+"/project", "latest", self.prev):
            with self.assertRaises(ValueError):
                review.review(key)
        with self.assertRaises(ValueError):
            review.review(self.key,self.key)
        real = qa.is_link
        with patch.object(qa,"is_link",lambda p: p==folder or real(p)):
            with self.assertRaises(ValueError):
                review.review(self.key)
        snapshot = folder / "snapshot.json"
        info = qa.read_json(snapshot)
        info["checks"]=["weathertest"]
        snapshot.write_text(json.dumps(info),encoding="utf-8")
        self.assertFalse(review.review(self.key,html=False)["current"]["passed"])
        info["files"]["x.gd"]="corrupt"
        snapshot.write_text(json.dumps(info),encoding="utf-8")
        with self.assertRaisesRegex(ValueError,"摘要"):
            review.review(self.key)
        (folder / "report.json").write_text('[{"check":"../../outside"}]',encoding="utf-8")
        with self.assertRaises(ValueError):
            review.review(self.key)

    def perf(self, fps=60, config=None, sample=None):
        params=dict(engine="4.3",renderer="gl_compatibility",device="GPU1",window="(1280, 720)",
                    viewport="(1280, 720)",vsync=1,max_fps=0,warmup_seconds=3,sample_seconds=5,
                    minimum_fps=55,maximum_p95_ms=22)
        params.update(config or {})
        data=dict(scene="opening",fps_mean=fps,p95_ms=16.7,cold_max_ms=1800,frames=300,
                  draws_median=1010,sample_seconds=5,full_quality=True,passed=fps>=55)
        data.update(sample or {})
        return "PERF_CONFIG "+json.dumps(params)+"\nPERF_SUMMARY "+json.dumps(data)+"\n"

    def test_compare_requires_same_conditions_not_same_budget_verdict(self):
        old = self.batch(self.prev,"perftest",self.perf(52),passed=False,ready=40.5)
        self.batch(self.key,"perftest",self.perf(),ready=29)
        data = review.review(self.key,self.prev,html=False)
        self.assertFalse(data["before"]["passed"])
        self.assertTrue(data["current"]["passed"])
        delta = data["comparison"]
        self.assertEqual(delta["ready_delta"],-11.5)
        self.assertEqual(delta["performance"]["perftest"]["opening"]["fps_mean"],8)
        for key in review.CONFIG:
            (old / "perftest.log").write_text(self.perf(config={key:"other"}),encoding="utf-8")
            self.assertFalse(review.review(self.key,self.prev,html=False)["comparison"]["performance"],key)
        for change in ({"sample_seconds":2},{"frames":0},{"scene":"walk"},{"full_quality":False}):
            (old / "perftest.log").write_text(self.perf(sample=change),encoding="utf-8")
            self.assertFalse(review.review(self.key,self.prev,html=False)["comparison"]["performance"])
        for change in ({"fps_mean":float("inf")},{"p95_ms":True},{"scene":{}},{"fps_mean":float("nan")}):
            self.assertFalse(check_game.assess_performance(self.perf(sample=change),"perftest")[0])

    def test_cannot_compare_missing_configs_or_different_inputs_for_import(self):
        log = self.perf()
        self.batch(self.prev,"perftest",log.splitlines()[-1])
        (self.live/"change.gd").touch()
        self.batch(self.key,"perftest",log)
        delta = review.review(self.key,self.prev,html=False)["comparison"]
        self.assertFalse(delta["performance"])
        self.assertIsNone(delta["ready_delta"])
        self.assertEqual(delta["changed"],1)
        self.assertTrue(any("PERF_CONFIG" in note for note in delta["notes"]))


if __name__=="__main__":
    unittest.main()

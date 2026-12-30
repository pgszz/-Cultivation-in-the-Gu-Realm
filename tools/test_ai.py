"""Project routing, task-scoped changes, CLI dispatch and offline desk tests."""
from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import ai
import ai_context as context
import ai_desk
import check_game


class ProjectIndexTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.index = context.Index()

    def test_index_links_scripts_skills_hooks_and_registered_checks(self):
        self.assertEqual(self.index.issues(), [])
        self.assertEqual(set(self.index.tests), set(check_game.CHECKS))
        self.assertEqual(self.index.autoload["Gus"], "GuManager")
        self.assertEqual(self.index.tests["weatherperf"], "PerformanceTests")
        for name in ("maptest", "villagetest", "southterraintest", "feedingsavetest"):
            self.assertTrue(self.index.scripts[self.index.tests[name]].startswith("godot/tests/"))

    def test_phrases_and_targeted_skills(self):
        cases = (
            ("优化天气界面", {"weathertest","uilayouttest"}, "ui-design"),
            ("提升战斗手感", {"combattest","balancetest"}, "game-feel"),
            ("角色动画和特效", {"arttest","appearancetest","guvfxtest"}, "art-motion"),
            ("地图移动卡顿", {"perfscenes","maptest","worldquerytest","controltest","zoomtest"}, "performance"),
            ("暴雨时掉帧", {"weathertest","weatherperf"}, "performance"),
            ("背包喂养失败回滚", {"inventorystonetest","stonesavetest","feedingsavetest","canontest"}, "godot-dev"),
            ("天气性能", {"weatherperf"}, "performance"),
            ("原著人物", {"canonpeopletest"}, "design-sync"))
        for phrase, checks, skill in cases:
            with self.subTest(phrase=phrase):
                plan = self.index.plan([phrase])
                self.assertEqual(set(plan["checks"]), checks)
                self.assertIn("gudao-"+skill, plan["skills"])
                self.assertEqual(len(plan["checks"]), len(checks))
                self.assertTrue(all(plan["test_scripts"].values()))
        self.assertNotIn("gudao-performance", self.index.plan(["优化界面"])["skills"])

    def test_live_paths_autoload_and_tests(self):
        for term in ("WeatherUI", r"godot\scripts\ui\WeatherUI.gd", "res://scripts/ui/WeatherUI.gd",
                     str(context.ROOT / "godot/scripts/ui/WeatherUI.gd")):
            plan = self.index.plan([term])
            self.assertTrue(plan["visual"])
            self.assertEqual(plan["checks"], ["weathertest", "uilayouttest"])
        self.assertEqual(self.index.plan(["Gus"])["checks"], ["feedingsavetest","canontest"])
        self.assertEqual(self.index.plan(["open_weather"])["checks"], ["weathertest"])
        self.assertEqual(self.index.plan(["godot/tests/UiLayoutTests.gd"])["checks"], ["uilayouttest"])
        self.assertEqual(self.index.plan(["godot/assets/wildlife/wildlife_motion.gdshader"])["checks"], ["wildlifeanimtest"])
        self.assertEqual(self.index.plan(["合炼"])["checks"], self.index.plan(["GuRefinement"])["checks"])
        self.assertEqual(self.index.plan(["GuProgression"])["checks"], ["guupgradetest"])
        self.assertEqual(self.index.plan(["maptest","maptest"])["checks"], ["maptest"])
        self.assertNotIn("perftest", self.index.plan(["World"])["checks"])
        for term in ("../x.gd", "godot/scripts/MissingThing.gd", "不存在的项目关键字XYZ"):
            with self.assertRaises(ValueError):
                self.index.plan([term])

    def test_new_module_uses_callers_and_reports_its_inferred_status(self):
        index = context.Index()
        index.scripts["NewModule"] = "godot/scripts/world/NewModule.gd"
        self.assertIn(index.scripts["NewModule"], index.unmapped())
        with patch.object(context, "lines", lambda path: ["# NewModule"] if "WeatherSystem" not in path
                          else ["var helper := NewModule.new()"]):
            route = index.plan(["NewModule"])
        self.assertEqual(route["checks"], ["weathertest"])
        self.assertIn("WeatherSystem",route["notes"][0])

    def test_search_is_literal_and_line_numbers_are_current(self):
        found = context.find("basic_attack", 2)
        self.assertTrue(found["definitions"] and found["runtime"] and found["tests"])
        for results in found.values():
            self.assertLessEqual(len(results), 2)
            for row in results:
                self.assertIn("basic_attack", context.lines(row["file"])[row["line"]-1].casefold())
        self.assertFalse(any(context.find("x.[foo]|unmatched(", 1).values()))
        with self.assertRaises(ValueError):
            context.find("  ", 4)

    def test_topic_format_and_coverage_checks(self):
        with TemporaryDirectory() as tmp:
            topic_file = Path(tmp) / "topics.md"
            with patch.object(context,"TOPICS",topic_file):
                for text in ("", "<!-- ai-topics -->\n| A | B |\n<!-- /ai-topics -->",
                             "<!-- ai-topics -->\n| A | B | C | D | E | F |"):
                    topic_file.write_text(text, encoding="utf-8")
                    with self.assertRaises(ValueError):
                        context.topics()

    def test_desk_is_generated_from_every_topic_and_safe_to_refresh(self):
        with TemporaryDirectory() as tmp, patch.object(ai_desk,"ROOT",Path(tmp).resolve()):
            result = ai_desk.build()
            path = ai_desk.ROOT / result["html"]
            self.assertEqual(result["topics"], len(self.index.rows))
            first = path.read_text(encoding="utf-8")
            self.assertTrue(first.startswith(ai_desk.MARKER))
            self.assertNotIn("/*DESK_DATA*/", first)
            for row in self.index.rows:
                self.assertIn('"name":"'+row.keywords[0]+'"',first)
            ai_desk.build()
            path.write_text("unrelated",encoding="utf-8")
            with self.assertRaises(ValueError):
                ai_desk.build()
            self.assertEqual(path.read_text(encoding="utf-8"), "unrelated")


class BaselineTests(unittest.TestCase):
    def test_main_function_hashes_include_changes_to_already_dirty_source(self):
        index = context.Index()
        with TemporaryDirectory() as tmp, patch.object(context,"ROOT",Path(tmp).resolve()), \
                patch.object(context,"git",return_value=context.MAIN+"\0"):
            main = context.ROOT / context.MAIN
            main.parent.mkdir(parents=True)
            before = "extends Node\nfunc open_weather():\n\tpass\nfunc custom():\n\tpass\n"
            main.write_text(before,encoding="utf-8")
            key = context.start({"changes":{context.MAIN:" M"}})
            main.write_text(before.replace("pass","return",1),encoding="utf-8")
            changes = context.since(key)
            self.assertEqual(changes[0]["functions"], ["open_weather"])
            self.assertTrue(changes[0]["preexisting"])
            self.assertEqual(index.plan([],changes)["checks"],["weathertest"])
            main.write_text(before.replace("extends Node","extends Node2D").replace("pass","return"), encoding="utf-8")
            plan = index.plan([],context.since(key))
            self.assertEqual(set(plan["checks"]),{"weathertest","canontest"})
            self.assertIn("custom",plan["notes"][0])
            main.write_text(before,encoding="utf-8")
            self.assertEqual(context.since(key),[])

    def test_existing_dirty_added_deleted_unchanged_and_private_files(self):
        with TemporaryDirectory() as tmp, patch.object(context, "ROOT", Path(tmp).resolve()):
            names = ["godot/old.gd", "godot/new.gd", "godot/gone.gd", "godot/untouched.gd",
                     "godot/.env", "godot/.godot/editor/tmp", "godot/characters/id.json",
                     "tools/.env.private", "godot/shot_random.png","outside/private.txt"]
            def path(name):
                return context.ROOT / name
            for name in names:
                path(name).parent.mkdir(parents=True, exist_ok=True)
                path(name).write_bytes(b"original")
            with patch.object(context, "git", return_value="\0".join(names)):
                info = {"changes": {names[0]:" M", names[1]:"??", "tools/.env.private":"??"}}
                key = context.start(info)
                self.assertEqual(context.since(key), [])
                record = (context.ROOT / ".test-runs/ai" / (key+".json")).read_text(encoding="utf-8")
                for bad in ("original", "private", "characters", ".godot", ".env", "shot_"):
                    self.assertNotIn(bad, record)
                for name in names[:2]:
                    old = path(name).stat()
                    path(name).write_bytes(b"modified")
                    os.utime(path(name), ns=(old.st_atime_ns, old.st_mtime_ns))
                path(names[2]).unlink()
                path(names[3]).touch()
                path("godot/add.gd").touch()
            with patch.object(context,"git",return_value="\0".join(names+["godot/add.gd"])):
                self.assertEqual([(v["file"], v["state"], v["preexisting"]) for v in context.since(key)],
                                 [("godot/add.gd","A",False),("godot/gone.gd","D",False),
                                  ("godot/new.gd","M",True),("godot/old.gd","M",True)])
            with self.assertRaises(ValueError):
                context.since("../x")


class CliTests(unittest.TestCase):
    def plan(self, *argv):
        return ai.prepare(ai.parser().parse_args(argv))

    def test_only_launch_relevant_checks(self):
        self.assertEqual(self.plan("check","文档")["commands"],[[*ai.PYTHON,"tools/check_docs.py"]])
        self.assertIn("unittest", self.plan("check","工具")["commands"][0])
        self.assertEqual(len(self.plan("check","tools/ai.py")["commands"]),2)
        self.assertEqual(self.plan("check","weatherperf","--visual")["checks"],["weatherperf"])
        self.assertIn("--keep-project",self.plan("check","atlasexporttest")["commands"][0])
        self.assertNotIn("--reuse-imports",self.plan("check","天气","--cold")["commands"][0])
        with self.assertRaises(ValueError):
            self.plan("check")
        with patch.object(context,"since",return_value=[]):
            self.assertEqual(self.plan("check","--since","id")["commands"],[])

    def test_visual_runs_are_serial_with_separate_performance_pass(self):
        commands = self.plan("check","界面","天气性能","--visual","--keep-project",
                             "--source-project","some folder","--timeout","600")["commands"]
        self.assertEqual(len(commands),3)
        for cmd, res in zip(commands, (*ai.RESOLUTIONS, ai.RESOLUTIONS[0])):
            self.assertEqual(cmd[cmd.index("--resolution")+1],res)
            self.assertIn("--reuse-imports",cmd)
            self.assertIn("--keep-project",cmd)
            self.assertIn(str(Path("some folder").resolve()), cmd)
            self.assertIn("600",cmd)
        self.assertIn("--screenshots",commands[0])
        self.assertIn("journal",commands[1])
        self.assertNotIn("weatherperf",commands[1])
        self.assertIn("weatherperf",commands[2])
        self.assertNotIn("--screenshots",commands[2])

    def test_captures_own_batch_and_propagates_exit(self):
        key = "20261231-123456-aabbcc"
        folder = ai.ROOT / ".test-runs" / key
        command = [sys.executable, "-X", "utf8", "-c",
                   f"print('RUN ' + {str(folder)!r});print('REPORT ' + {str(folder/'report.json')!r});exit(7)"]
        result = ai.run(command, True)
        self.assertEqual(result["exit_code"], 7)
        self.assertEqual(result["run"], key)
        self.assertEqual(result["report"], f".test-runs/{key}/report.json")
        output = io.StringIO()
        with patch.object(ai, "run", return_value=result), redirect_stdout(output):
            self.assertEqual(ai.main(["check","weatherperf","--json"]),7)
        self.assertEqual(json.loads(output.getvalue())["results"],[result])

    def test_json_and_dry_run_never_launch_game(self):
        with patch.object(ai,"run",side_effect=AssertionError),redirect_stdout(io.StringIO()) as output:
            self.assertEqual(ai.main(["--json","check","地图移动卡顿","--dry-run"]),0)
        self.assertEqual(len(json.loads(output.getvalue())["commands"]),2)
        with redirect_stdout(io.StringIO()) as output:
            self.assertEqual(ai.main(["check","no_route_assigned","--json"]),2)
        self.assertIn("error", json.loads(output.getvalue()))

    def test_automatic_reports_pair_windows_and_pin_them_until_published(self):
        with TemporaryDirectory() as tmp, patch.object(ai,"ROOT",Path(tmp).resolve()):
            runs = ai.ROOT / ".test-runs"
            keys = ["20261229-123456-00000" + str(i) for i in range(3)]
            for key in keys:
                (runs / key / "project").mkdir(parents=True)
            outcomes = [{"run":key, "report":key+"/report.json", "exit_code":0} for key in keys]
            def review(key, prior, *, paired):
                self.assertEqual(len(list(runs.glob(".reading-*"))),3)
                self.assertEqual(prior,keys[0] if paired else None)
                self.assertEqual(key,keys[1] if paired else keys[2])
                return {"current":{"passed":True},"before":{"passed":False},"comparison":{"changed":2},"html":"test"}
            args = ai.parser().parse_args(["check","界面","weatherperf","--visual","--report","--json"])
            plan = ai.prepare(args)
            with patch.object(ai,"run",side_effect=outcomes),patch.object(ai.ai_review,"review",side_effect=review):
                self.assertEqual(ai.execute(plan,args),1)
            self.assertEqual(len(plan["reviews"]),2)
            self.assertIn("warning",plan["reviews"][0])
            self.assertFalse(list(runs.glob(".reading-*")))


if __name__ == "__main__":
    unittest.main()

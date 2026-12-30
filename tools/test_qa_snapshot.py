"""Regression tests for input snapshots, texture reuse and the Godot boundary."""
from contextlib import closing, redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import check_game
import qa_snapshot as qa


class ImportedTextures(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.project = self.root / "godot"
        self.project.mkdir()
        (self.project / "project.godot").write_text("[application]\n", encoding="utf-8")
        (self.project / "tests").mkdir()
        (self.project / "tests/test_main.tscn").touch()
        self.script = self.project / "tests/TestMain.gd"
        self.script.write_text("extends Node\n", encoding="utf-8")
        self.runs = self.root / ".test-runs"
        self.run = self.runs / "20261119-000000-123abc"
        self.cache = self.run / "project/.godot/imported"
        self.cache.mkdir(parents=True)
        self.version = "4.3.stable.official.77dcf97d8"
        self.stem = "青山.png-" + "e" * 32
        self.asset = self.project / "assets/青山.png"
        self.asset.parent.mkdir()
        self.asset.write_bytes(b"png")
        self.options = self.asset.with_suffix(".png.import")
        self.options.write_text('importer="texture"\nsource_file="res://assets/青山.png"\n'
                                f'path="res://.godot/imported/{self.stem}.ctex"\n', encoding="utf-8")
        self.ctex = self.cache / (self.stem + ".ctex")
        self.md5 = self.cache / (self.stem + ".md5")
        self.ctex.write_bytes(b"texture")
        self.md5.write_bytes(b"signature")
        self.files = qa.inputs(self.project)
        # Use a disposable donor with the same inputs and the actual cache above.
        index = qa.texture_index(self.run / "project", {})
        self.assertEqual(index, {})
        self.index = self.run / "project" / qa.EDITOR_INDEX
        self.index.parent.mkdir()
        self.index.write_text("a" * 32 + "\n::res://::2\n::res://assets/::1\n"
                              "other.gd::GDScript::-1::1::0::1::::<><>::\n"
                              "青山.png::CompressedTexture2D::420::3::4::1::::<><>::\n"
                              "::res://assets/unused/::1\n"
                              "old.png::CompressedTexture2D::421::3::4::1::::<><>::\n", encoding="utf-8")
        self.meta = {"key": qa.cache_key(self.version, self.files), "editor_sha256": qa.digest(self.index), "items": {
            self.stem: [qa.digest(p) for p in (self.asset, self.options, self.ctex, self.md5)]}}
        qa.write_json(self.run / "textures.json", self.meta)
        qa.write_json(self.run / "report.json", [{"check": "import", "passed": True}])

    def seed(self, version=None):
        with closing(check_game.cached_runs(self.runs)) as candidates:
            return qa.seed_textures(self.project, qa.inputs(self.project), version or self.version, candidates)

    def test_scripts_change_snapshot_but_reuse_textures_and_release_reader(self):
        self.script.write_text("extends Node\n# changed", encoding="utf-8")
        self.assertNotEqual(qa.fingerprint(self.files), qa.fingerprint(qa.inputs(self.project)))
        self.assertEqual(self.seed(), (self.run.name, 1))
        self.assertFalse(list(self.runs.glob(".reading-*")))
        self.assertEqual(qa.texture_index(self.project, self.files), self.meta["items"])
        target = self.project / ".godot/imported" / self.ctex.name
        target.write_bytes(b"copy")
        self.assertEqual(self.ctex.read_bytes(), b"texture")
        self.assertFalse((self.project / ".godot/global_script_class_cache.cfg").exists())
        rows = (self.project / qa.EDITOR_INDEX).read_text(encoding="utf-8").splitlines()
        self.assertEqual(len(rows), 4)
        self.assertEqual(rows[-1], f"青山.png::CompressedTexture2D::420::{int(self.asset.stat().st_mtime)}::"
                                   f"{int(self.options.stat().st_mtime)}::1::::<><>::")
        self.assertNotIn("other.gd", "".join(rows))
        self.assertNotIn("unused", "".join(rows))

    def test_skip_changed_or_unknown_editor_index_and_failed_import(self):
        original = self.index.read_text(encoding="utf-8")
        self.index.write_text(original.replace("420", "428"), encoding="utf-8")
        self.assertEqual(self.seed(), ("", 0))
        for data in ("unknown\n" + original, original.replace("::420::", "::-1::"),
                     original.replace("assets/", "assets/../../"), original.replace("::420::", "::9223372036854775808::")):
            self.index.write_text(data, encoding="utf-8")
            self.meta["editor_sha256"] = qa.digest(self.index)
            (self.run / "textures.json").write_text(json.dumps(self.meta), encoding="utf-8")
            self.assertEqual(self.seed(), ("", 0))
        self.index.write_text(original, encoding="utf-8")
        self.meta["editor_sha256"] = qa.digest(self.index)
        (self.run / "textures.json").write_text(json.dumps(self.meta), encoding="utf-8")
        (self.run / "report.json").write_text('[{"check":"import","passed":false}]', encoding="utf-8")
        self.assertEqual(self.seed(), ("", 0))
        self.assertFalse((self.project / ".godot").exists())

    def test_redirected_project_input_fails_instead_of_silently_skipping(self):
        with patch.object(qa, "is_link", lambda p: p == self.asset):
            with self.assertRaisesRegex(ValueError, "Redirected"):
                qa.inputs(self.project)

    def test_reuse_unchanged_neighbor_but_reimport_new_bytes_at_same_path_and_time(self):
        neighbor = self.asset.with_name("old.png")
        neighbor.write_bytes(b"old")
        options = neighbor.with_suffix(".png.import")
        stem = neighbor.name + "-" + "0"*32
        options.write_text(self.options.read_text(encoding="utf-8").replace(self.stem, stem)
                           .replace("青山.png", neighbor.name), encoding="utf-8")
        cached = [self.cache / (stem+suffix) for suffix in (".ctex", ".md5")]
        for path in cached:
            path.write_bytes(b"cached")
        self.meta["items"][stem] = [qa.digest(p) for p in [neighbor,options,*cached]]
        self.index.write_text(self.index.read_text(encoding="utf-8").replace("assets/unused/", "assets/"),
                              encoding="utf-8")
        self.meta["editor_sha256"] = qa.digest(self.index)
        (self.run / "textures.json").write_text(json.dumps(self.meta),encoding="utf-8")
        stamp = neighbor.stat().st_mtime_ns
        neighbor.write_bytes(b"new")
        os.utime(neighbor, ns=(stamp,stamp))
        self.assertEqual(self.seed(), (self.run.name,1))
        for path in cached:
            self.assertFalse((self.project / ".godot/imported" / path.name).exists())
        output = (self.project / qa.EDITOR_INDEX).read_text(encoding="utf-8")
        self.assertNotIn("old.png",output)
        self.assertIn("青山.png",output)

    def test_parent_of_run_directory_cannot_be_copied_into_itself(self):
        (self.root / "project.godot").touch()
        argv = ["check_game.py", "--godot", sys.executable, "--checks", "--source-project", str(self.root)]
        with patch.object(check_game, "ROOT", self.root), patch.object(sys, "argv", argv), \
                patch.object(check_game.shutil, "copytree", side_effect=AssertionError), \
                redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as failure:
            check_game.main()
        self.assertEqual(failure.exception.code,2)

    def test_miss_on_modified_input_import_setting_addon_engine_or_cache(self):
        for path in (self.asset, self.options, self.project / "project.godot", self.ctex, self.md5):
            with self.subTest(path=path):
                payload = path.read_bytes()
                path.write_bytes(payload + b"\n")
                self.assertEqual(self.seed(), ("", 0))
                path.write_bytes(payload)
        self.assertEqual(self.seed(self.version + ".other"), ("", 0))
        (self.project / "addons").mkdir()
        (self.project / "addons/import.gd").touch()
        self.assertEqual(self.seed(), ("", 0))
        self.assertFalse((self.project / ".godot").exists())

    def test_incomplete_redirected_and_untrusted_cache(self):
        (self.run / ".pruning").touch()
        self.assertEqual(self.seed(), ("", 0))
        (self.run / ".pruning").unlink()
        link_check = qa.is_link
        with patch.object(qa, "is_link", lambda p: p == self.ctex or link_check(p)):
            self.assertEqual(self.seed(), ("", 0))
        for data in ("{", "[]", '{"items":{}}'):
            (self.run / "textures.json").write_text(data, encoding="utf-8")
            self.assertEqual(self.seed(), ("", 0))
        self.options.write_text(self.options.read_text(encoding="utf-8").replace(self.stem, "../" + self.stem),
                                encoding="utf-8")
        self.assertEqual(dict(qa.textures(self.project, qa.inputs(self.project))), {})

    def test_ignore_caches_secrets_and_captures_but_keep_texture_options(self):
        for name in ("characters/id.json", ".godot/imported/test.ctex", "shot_temp.png",
                     "shot_temp.png.import", "save.json", "canon_save.json", ".env", "README.md"):
            path = self.project / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        self.assertEqual(qa.inputs(self.project), self.files)
        self.assertIn("assets/青山.png.import", self.files)

    def test_warm_run_still_imports_and_rejects_script_error(self):
        calls = []
        def engine(command, **kwargs):
            calls.append(command)
            if "--version" in command:
                return subprocess.CompletedProcess(command, 0, self.version, "")
            project = Path(command[command.index("--path") + 1])
            self.assertIn("Gudao-QA-", (project / "project.godot").read_text(encoding="utf-8"))
            self.assertTrue((project / ".godot/imported" / self.ctex.name).is_file())
            return subprocess.CompletedProcess(command, 0, "SCRIPT ERROR: Parse Error: new error", "")

        argv = ["check_game.py", "--godot", sys.executable, "--checks", "canontest", "--reuse-imports"]
        with patch.object(check_game, "ROOT", self.root), patch.object(sys, "argv", argv), \
                patch.object(subprocess, "run", engine), redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            self.assertEqual(check_game.main(), 1)
        self.assertEqual(len(calls), 2)
        self.assertIn("--import", calls[1])
        run = Path((self.runs / "latest.txt").read_text(encoding="utf-8"))
        meta = json.loads((run / "snapshot.json").read_text(encoding="utf-8"))
        self.assertEqual(meta["reused_textures"], 1)
        self.assertEqual(meta["files"], self.files)
        self.assertFalse((self.project / ".godot").exists())

    def test_engine_version_rejects_different_minor_and_nonzero_exit(self):
        for code, version in ((0, "4.4.stable"), (0, "4.3.rc"), (1, self.version)):
            with patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], code, version, "")):
                with self.assertRaises(ValueError):
                    check_game.engine_version("placeholder")


if __name__ == "__main__":
    unittest.main()

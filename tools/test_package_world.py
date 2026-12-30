"""Packaging safeguards for local maps. Run without touching a game profile."""

import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from package_world import digest, make_zip, png, same_pixels, verify_file, verify_qa, verify_routes
from test_build_atlas import surface


class BundleTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.date = (2026, 12, 29, 22, 15, 30)

    def test_png_dimensions_and_truncation(self):
        path = self.folder / "测试.png"
        path.write_bytes(surface(12, 9))
        png(path, 12, 9)
        info = dict(sha256=digest(path), bytes=path.stat().st_size)
        verify_file(path, info)
        with self.assertRaises(RuntimeError):
            png(path, 9, 12)
        path.write_bytes(surface(12, 9)[:-1])
        with self.assertRaises(RuntimeError):
            png(path, 12, 9)
        with self.assertRaises(RuntimeError):
            verify_file(path, info)

    def test_compare_pixels_independent_of_png_encoding(self):
        from PIL import Image
        a, b = self.folder / "原图.png", self.folder / "附图.png"
        pixels = Image.new("RGB", (58, 33), (23, 55, 78))
        pixels.save(a, compress_level=0)
        pixels.convert("RGBA").save(b, compress_level=9)
        self.assertNotEqual(digest(a), digest(b))
        same_pixels(a, b)
        pixels.putpixel((32, 22), (43, 75, 98))
        pixels.save(b)
        with self.assertRaises(RuntimeError):
            same_pixels(a, b)

    def test_reproducible_utf8_members_and_no_profiles(self):
        capture = self.folder / "图.png"
        capture.write_bytes(surface(12, 9))
        (self.folder / "角色存档.json").write_bytes(b"{}")
        members = {"地图/全图.png": capture, "先读我.txt": "行路".encode("utf-8-sig")}
        path = self.folder / "合集.zip"
        first = make_zip(path, members, self.date)
        second = make_zip(self.folder / "再打包.zip", members, self.date)
        self.assertEqual(first, second)
        self.assertEqual(first["sha256"], digest(path))
        with ZipFile(path) as archive:
            self.assertIsNone(archive.testzip())
            self.assertEqual(set(archive.namelist()), {"地图/全图.png", "先读我.txt", "SHA256SUMS.txt"})
            self.assertEqual(archive.read("地图/全图.png"), capture.read_bytes())
            self.assertIn(digest(capture), archive.read("SHA256SUMS.txt").decode())

    def test_unsafe_names(self):
        for name in ("../x", "data/../x", "x\\a", "//server", "C:/x", "/test", "a//b", "", "SHA256SUMS.txt"):
            with self.subTest(name=name), self.assertRaises(RuntimeError):
                make_zip(self.folder / "invalid.zip", {name: b""}, self.date)
        self.assertFalse((self.folder / "invalid.zip").exists())

    def test_routes_require_every_origin_and_layout(self):
        data = {"sites": list(range(203)), "buildings": list(range(130))}
        paths = dict(pairs=333 * 333, local=333, portrait=18429, street=502, longest=4224,
                     maxStops=24, steps=117963338, stops=723346)
        verify_routes(dict(routes=333, paths=paths), data)
        with self.assertRaises(RuntimeError):
            verify_routes(dict(routes=333), data)
        for key, value in (("pairs", 110888), ("local", 332), ("portrait", 0), ("street", 333),
                           ("longest", 2446), ("maxStops", 18), ("steps", 0), ("stops", 0)):
            with self.subTest(key=key), self.assertRaises(RuntimeError):
                verify_routes(dict(routes=333, paths={**paths, key: value}), data)

    def test_reports_reject_failed_and_missing_or_mismatched_screens(self):
        file = self.folder / "report.json"
        def save(checks):
            file.write_text(json.dumps(checks), encoding="utf-8")
        checks = [dict(check=k, passed=True, command=["--resolution", "1280x720"])
                  for k in ("import", "fiveregionstest", "shangtest", "atlasexporttest", "livingtest", "ecologytest")]
        save(checks)
        verify_qa(self.folder)
        for missing in checks:
            save([check for check in checks if check is not missing])
            with self.assertRaises(RuntimeError):
                verify_qa(self.folder)
        save(checks + [dict(check="maptest", passed=False, command=[])])
        with self.assertRaises(RuntimeError):
            verify_qa(self.folder)
        checks[-1]["command"][-1] = "960x540"
        save(checks)
        with self.assertRaises(RuntimeError):
            verify_qa(self.folder)


if __name__ == "__main__":
    unittest.main()

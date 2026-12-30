"""Fast offline checks for geometry, provenance and embedding, independent of saves."""

import base64
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
import zlib

import build_atlas


def encode(raw):
    return base64.b64encode(raw).decode("ascii")


def surface(width, height):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(bytes((width + 1) * height))) + chunk(b"IEND", b""))


def mask(*indexes):
    return encode(sum(1 << i for i in indexes).to_bytes(6, "little"))


def picture(index):
    # Distinguish fixture payloads with a RIFF metadata chunk, without a codec dependency.
    raw = base64.b64decode("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA")
    extra = b"JUNK" + struct.pack("<II", 4, index)
    return encode(raw[:4] + struct.pack("<I", len(raw) + len(extra) - 8) + raw[8:] + extra)


class AtlasTests(unittest.TestCase):
    def setUp(self):
        self.png = surface(8, 6)
        self.data = {
            "origin": [-3, -2], "version": 11, "width": 8, "height": 6,
            "regions": {"south": {"bounds": [-3, -2, 8, 6]}},
            "sites": [{"id": "ford", "name": "渡口", "region": "south", "x": -2, "y": 0,
                       "kind": "camp", "icon": 0, "text": "旅店", "book": False, "source": "游戏地点"}],
            "buildings": [{"id": "house:flower_cave", "name": "洞口", "clan": "village",
                           "region": "south", "x": 1, "y": 0, "icon": 1, "hidden": True,
                           "counter": -1, "supplies": []}],
            "records": [{"id": "record:mountain", "name": "山岭", "region": "south", "kind": "record",
                         "source": "章节", "text": "山中有渡口", "links": ["ford"]}],
            "land": [[[-2, 0], [1, 0]]], "sea": [], "network": mask(17, 18, 19, 20),
            "icons": [picture(0), picture(1)], "streets": {"village": {"bounds": [0, 0, 3, 2], "src": picture(2)}},
        }

    def reject(self, message):
        with self.assertRaisesRegex(ValueError, message):
            build_atlas.validate(self.data, self.png)

    def test_connected_negative_world_coordinates(self):
        self.assertEqual(build_atlas.validate(self.data, self.png), 4)
        self.data["network"] = mask(17, 19, 20)
        self.reject("Disconnected")
        self.data["network"] = mask(17, 18, 19)
        self.reject("Unreachable")
        self.data["network"] = mask(16, 17, 18, 19, 20)
        self.reject("boundary")
        self.data["network"] = mask(17)[:-4]
        self.reject("mask size")

    def test_invalid_physical_location(self):
        site = self.data["sites"][0]
        site["x"] = -4
        self.reject("outside region")
        site["x"] = -1.25
        self.reject("outside region")
        site["x"] = -2
        self.data["regions"]["south"]["bounds"][0] = -4
        self.reject("Region outside")
        self.data["regions"]["south"]["bounds"][0] = -3
        self.data["sea"] = [[[-2, 0], [5, 0]]]
        self.reject("Unplaced")

    def test_no_spurious_geography(self):
        note = self.data["records"][0]
        note["x"] = 1
        self.reject("invented")
        del note["x"]
        for links in [["missing"], [note["id"]], ["ford", "ford"]]:
            note["links"] = links
            self.reject("invalid destination")
        note["links"] = []
        self.assertEqual(build_atlas.validate(self.data, self.png), 4)
        note["source"] = ""
        self.reject("without a region or source")
        note["source"] = "章节"
        self.data["sites"][0]["source"] = ""
        self.reject("provenance")
        note["id"] = "ford"
        self.reject("Duplicate")

    def test_street_bounds_and_hidden_flag(self):
        door = self.data["buildings"][0]
        door["hidden"] = False
        self.reject("hidden entrance")
        door["hidden"] = True
        door["x"] = -1
        self.reject("Door outside")
        door["clan"] = "bad"
        self.reject("Missing street")

    def test_quoted_supplies(self):
        door = self.data["buildings"][0]
        self.data["icons"].append(picture(3))
        door["counter"] = 2
        self.reject("counter picture")
        door["supplies"] = [{"id": "medicine", "name": "绷带", "price": 1, "count": 1}]
        door["counter"] = 0
        self.reject("counter picture")
        door["counter"] = 2
        self.assertEqual(build_atlas.validate(self.data, self.png), 4)
        door["supplies"][0]["price"] = 0
        self.reject("supply data")
        door["supplies"] *= 2
        self.reject("Duplicate supplies")

    def test_pictures_are_in_bounds(self):
        self.data["sites"][0]["icon"] = 2
        self.reject("image number")
        self.data["sites"][0]["icon"] = 0
        self.data["streets"]["village"]["src"] = encode(b"corrupt")
        self.reject("street illustration")
        self.data["icons"][0] = encode(b"not-valid-WEBP")
        self.reject("atlas illustration")
        for self.png in [surface(6, 8), self.png[:-20], self.png[:15]]:
            self.reject("one-pixel")

    def test_html_is_self_contained(self):
        marker = "</script><script>alert(1)</script>"
        self.data["sites"][0]["name"] = marker
        html = build_atlas.render(self.data, self.png)
        self.assertNotIn(marker, html)
        self.assertNotIn("__ATLAS_DATA__", html)
        payload = html.split('<script id="data" type="application/json">')[1].split("</script>")[0]
        exported = json.loads(payload)
        self.assertEqual(exported["sites"][0]["name"], marker)
        self.assertEqual(exported["roadCount"], 4)
        self.assertEqual(base64.b64decode(exported["surface"]), self.png)
        self.assertNotIn("surface", self.data)
        with patch.object(Path, "read_text", return_value="__ATLAS_DATA__ __ATLAS_DATA__"):
            with self.assertRaisesRegex(ValueError, "template slot"):
                build_atlas.render(self.data, self.png)

    def test_illustrations_not_shared_across_doors(self):
        door = self.data["buildings"][0]
        self.data["buildings"].append(dict(door, id="house:second", hidden=False))
        self.reject("Duplicate location illustration")

    def test_site_and_door_have_distinct_pictures(self):
        self.data["sites"][0]["icon"] = 1
        self.reject("Duplicate location illustration")
        self.data["sites"][0]["icon"] = 0
        self.data["icons"][1] = self.data["icons"][0]
        self.reject("Duplicate atlas picture data")

    def test_commercial_map(self):
        self.data["sites"][0]["kind"] = "city"
        self.reject("Missing city")
        icons = self.data["icons"]
        places = []
        for i, key in enumerate(("gate", "inn", "arena", "stones", "market", "guild")):
            icons.append(picture(i + 2))
            places.append({"id": key, "name": key, "service": key, "icon": i + 2, "bounds": [100 * i, 0, 95, 80],
                           "x": 100 * i + 50, "y": 110})
        routes = [{"from": a["id"], "to": b["id"], "points": [[a["x"], a["y"]], [b["x"], b["y"]]]}
                  for a in places for b in places if a != b]
        self.data["city"] = {"entry": "ford", "places": places, "width": 2000, "height": 1400,
                             "src": icons[0], "routes": routes}
        self.assertEqual(build_atlas.validate(self.data, self.png), 4)
        places[1]["x"] = 2020
        self.reject("outside the preview")
        places[1]["x"] = 150
        routes[0]["points"][0][0] += 2
        self.reject("Invalid path")
        routes[0]["points"][0][0] -= 2
        routes.pop()
        self.reject("Incomplete city")

    def test_plate_template_and_safe_script(self):
        self.assertNotIn("__ATLAS_PLATES__", build_atlas.render(self.data, self.png))
        marker, slot = "__ATLAS_DATA__", "__ATLAS_PLATES__"
        for code in ("", slot + slot):
            with patch.object(Path, "read_text", return_value=marker + code):
                with self.assertRaisesRegex(ValueError, "map template slot"):
                    build_atlas.render(self.data, self.png)
        for script in ("</SCRIPT >", marker, slot):
            with patch.object(Path, "read_text", side_effect=[marker + slot, script]):
                with self.assertRaisesRegex(ValueError, "Unexpected markup"):
                    build_atlas.render(self.data, self.png)

    def test_reject_missing_or_failed_export(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp)
            for report in [[], [{"check": "import", "passed": True}, {"check": "atlasexporttest", "passed": False}]]:
                (run / "report.json").write_text(json.dumps(report), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "Missing passing"):
                    build_atlas.build(run, run / "map.html")
                self.assertFalse((run / "map.html").exists())


if __name__ == "__main__":
    unittest.main()

"""Build the standalone five-region chart from an isolated Godot atlas export."""

import argparse
import base64
from collections import deque
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "tools" / "atlas.html"


def valid_webp(source):
    raw = base64.b64decode(source, validate=True)
    return (len(raw) > 20 and raw[:4] == b"RIFF" and raw[8:12] == b"WEBP"
            and raw[12:16] in (b"VP8 ", b"VP8L", b"VP8X")
            and int.from_bytes(raw[4:8], "little") == len(raw) - 8)


def validate_city(data):
    city = data.get("city")
    approaches = {p["id"] for p in data["sites"] if p["kind"] == "city"}
    if not approaches and city is None:
        return
    if not city or approaches != {city["entry"]} or not valid_webp(city["src"]):
        raise ValueError("Missing city preview or city approach")
    width, height = city["width"], city["height"]
    if (width, height) != (2000, 1400):
        raise ValueError("Unexpected city dimensions")
    positions = {}
    for item in city["places"]:
        x, y = item["x"], item["y"]
        left, top, w, h = item["bounds"]
        if not (0 < x < width and 0 < y < height
                and 0 < w <= width and 0 < h <= height
                and 0 <= left <= width - w and 0 <= top <= height - h):
            raise ValueError("City location outside the preview")
        if (item["id"] in positions or [x, y] in positions.values() or not item["name"]
                or not item["service"] or type(item["icon"]) is not int
                or not 0 <= item["icon"] < len(data["icons"])):
            raise ValueError("Invalid city venue")
        positions[item["id"]] = [x, y]
    if set(positions) != {"gate", "arena", "stones", "market", "inn", "guild"}:
        raise ValueError("Missing district entrance")
    remaining = {(a, b) for a in positions for b in positions if a != b}
    for route in city["routes"]:
        key = route["from"], route["to"]
        path = route["points"]
        if (key not in remaining or len(path) < 2 or path[0] != positions[key[0]]
                or path[-1] != positions[key[1]] or any(not (0 < x < width and 0 < y < height) for x, y in path)):
            raise ValueError("Invalid path through city streets")
        remaining.remove(key)
    if remaining:
        raise ValueError("Incomplete city connections")


def validate(data, png):
    width, height = data["width"], data["height"]
    x0, y0 = data["origin"]
    if (len(png) < 45 or png[:8] != b"\x89PNG\r\n\x1a\n" or png[12:16] != b"IHDR"
            or png[-8:-4] != b"IEND" or struct.unpack(">II", png[16:24]) != (width, height)):
        raise ValueError("Expected the full one-pixel-per-cell surface map")
    def inside(bounds):
        x, y, w, h = bounds
        return (w > 0 and h > 0 and x0 <= x <= x0 + width - w and y0 <= y <= y0 + height - h)

    for region, info in data["regions"].items():
        if not inside(info["bounds"]):
            raise ValueError(f"Region outside surface: {region}")
    points = data["sites"] + data["buildings"]
    records = data["records"]
    ids = {p["id"] for p in points + records}
    if len(ids) != len(points) + len(records):
        raise ValueError("Duplicate location or reference id")
    for item in records:
        if item["kind"] != "record" or {"x", "y"} & item.keys():
            raise ValueError(f"Reference has an invented coordinate: {item['name']}")
        if item["region"] not in data["regions"] or not item["source"] or not item["text"]:
            raise ValueError(f"Reference without a region or source: {item['name']}")
        if (set(item["links"]) - ids or item["id"] in item["links"]
                or len(set(item["links"])) != len(item["links"])):
            raise ValueError(f"Reference with an invalid destination: {item['name']}")
    for site in data["sites"]:
        if not site["source"] or not site["text"] or type(site["book"]) is not bool:
            raise ValueError(f"Missing location provenance: {site['name']}")
    icons = data["icons"]
    for source in icons:
        if not valid_webp(source):
            raise ValueError("Invalid atlas illustration")
    validate_city(data)
    locations = points + data.get("city", {}).get("places", [])
    if len({p["icon"] for p in locations}) != len(locations):
        raise ValueError("Duplicate location illustration")
    if len(set(icons)) != len(icons):
        raise ValueError("Duplicate atlas picture data")
    tiles = data["streets"]
    for key, info in tiles.items():
        if not inside(info["bounds"]) or not valid_webp(info["src"]):
            raise ValueError(f"Invalid street illustration: {key}")
    location_icons = {p["icon"] for p in locations}
    for p in data["buildings"]:
        if p["clan"] not in tiles:
            raise ValueError(f"Missing street for door: {p['name']}")
        if p["hidden"] != (p["id"] in ("house:flower_cave", "house:spring_cave")):
            raise ValueError(f"Invalid hidden entrance: {p['name']}")
        goods = p["supplies"]
        if len({item["id"] for item in goods}) != len(goods):
            raise ValueError(f"Duplicate supplies: {p['name']}")
        if any(not item["name"] or any(type(item[k]) is not int or item[k] <= 0
                                        for k in ("count", "price")) for item in goods):
            raise ValueError(f"Invalid supply data: {p['name']}")
        service = p.get("street_service", "")
        if service:
            roles = {"tea": "茶叙", "atelier": "加工", "post": "驿务"}
            if (service not in roles or p.get("service") != roles[service]
                    or p["id"] != f"house:road_{p['clan']}_{service}" or goods
                    or not p.get("service_note") or p["counter"] == -1):
                raise ValueError(f"Invalid street service: {p['name']}")
            people = p.get("neighbours", [])
            if service == "post" and (len(people) != 4 or len({item["name"] for item in people}) != 4
                                      or any(not item["name"] or not item["job"] for item in people)):
                raise ValueError(f"Incomplete neighbourhood: {p['name']}")
        if (type(p["counter"]) is not int or not -1 <= p["counter"] < len(icons)
                or p["counter"] in location_icons or (not goods and not service and p["counter"] != -1)):
            raise ValueError(f"Invalid counter picture: {p['name']}")
        left, top, cols, rows = tiles[p["clan"]]["bounds"]
        if not (left <= p["x"] < left + cols and top <= p["y"] < top + rows):
            raise ValueError(f"Door outside street image: {p['name']}")
    network = base64.b64decode(data["network"], validate=True)
    if len(network) != (width * height + 7) // 8:
        raise ValueError("Invalid road mask size")
    cells = set()
    for index, byte in enumerate(network):
        while byte:
            digit = byte & -byte
            cells.add(8 * index + digit.bit_length() - 1)
            byte -= digit
    if not cells or any(i % width in (0, width - 1) or i < width or i >= width * (height - 1) for i in cells):
        raise ValueError("Roads touch or exceed the map boundary")
    network_size = len(cells)
    seen = set()
    queue = deque([cells.pop()])
    while queue:
        i = queue.popleft()
        seen.add(i)
        for j in (i - 1, i + 1, i - width, i + width):
            if j in cells:
                queue.append(j)
                cells.remove(j)
    if cells:
        raise ValueError("Disconnected road mask")
    x0, y0 = data["origin"]
    for p in points:
        x, y = p["x"], p["y"]
        left, top, columns, rows = data["regions"][p["region"]]["bounds"]
        if (type(x) is not int or type(y) is not int
                or not (left <= x < left + columns and top <= y < top + rows)):
            raise ValueError(f"Location outside region: {p['name']}")
        if (y - y0) * width + (x - x0) not in seen:
            raise ValueError(f"Unreachable location: {p['name']}")
        if type(p["icon"]) is not int or not 0 <= p["icon"] < len(icons):
            raise ValueError(f"Invalid image number: {p['name']}")
    for line in data["land"] + data["sea"]:
        if len(line) < 2 or any(not (x0 <= x < x0 + width and y0 <= y < y0 + height) for x, y in line):
            raise ValueError("Unplaced path in atlas")
    return network_size


def render(data, png, painting=None):
    data = data.copy()
    data["roadCount"] = validate(data, png)
    data["surface"] = base64.b64encode(png).decode("ascii")
    if painting is not None:
        if (len(painting) < 45 or painting[:8] != b"\x89PNG\r\n\x1a\n"
                or painting[-8:-4] != b"IEND" or struct.unpack(">II", painting[16:24]) != (1536, 1024)):
            raise ValueError("Expected the 1536x1024 illustrated overview")
        data["painting"] = base64.b64encode(painting).decode("ascii")
    source = TEMPLATE.read_text(encoding="utf-8")
    marker = "__ATLAS_DATA__"
    if source.count(marker) != 1:
        raise ValueError("Missing atlas template slot")
    raw = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    slot = "__ATLAS_PLATES__"
    if source.count(slot) != 1:
        raise ValueError("Missing high-resolution map template slot")
    script = TEMPLATE.with_name("atlas_print.js").read_text(encoding="utf-8")
    if "</script" in script.lower() or marker in script or slot in script:
        raise ValueError("Unexpected markup in plate script")
    return source.replace(slot, script).replace(marker, raw)


def build(run, output):
    report = json.loads((run / "report.json").read_text(encoding="utf-8"))
    for check in ("import", "atlasexporttest"):
        if not any(item["check"] == check and item["passed"] for item in report):
            raise ValueError(f"Missing passing {check} in QA report")
    project = run / "project"
    data = json.loads((project / "atlas_data.json").read_text(encoding="utf-8"))
    png = (project / "shot_five_surface.png").read_bytes()
    page = render(data, png, (project / "assets" / "painted_world" / "atlas.png").read_bytes())
    roads = sum(byte.bit_count() for byte in base64.b64decode(data["network"]))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(page, encoding="utf-8")
    print(f"Map v{data['version']} · {data['width']}x{data['height']} · "
          f"{len(data['sites'])} sites · {len(data['buildings'])} doors · "
          f"{len(data['records'])} related records · "
          f"{roads} connected road cells · {len(data['icons'])} pictures · "
          f"{len(data['streets'])} street maps")
    print(f"{output.resolve()} ({output.stat().st_size:,} bytes)")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path, help="QA run directory from check_game.py --checks atlasexporttest --keep-project")
    parser.add_argument("--output", type=Path, help="Single-file HTML output")
    args = parser.parse_args()
    build(args.run, args.output or ROOT / "build" / "gudao-atlas" / args.run.name / "五域行图.html")


if __name__ == "__main__":
    main()

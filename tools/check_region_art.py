"""Check original regional art and runtime atlas slices without starting Godot. Requires Pillow."""

import hashlib
import json
from pathlib import Path
import re
from PIL import Image


ROOT = Path(__file__).resolve().parents[1] / "godot"
DIRECTORY = Path("assets/regions")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def frame_rects(script):
    match = re.search(r"const FRAMES\s*:=\s*\[([^\]]*)\]", script)
    require(match, "RegionArt lacks FRAMES")
    raw = re.findall(r"Rect2\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", match[1])
    require(len(raw) == match[1].count("Rect2("), "Unexpected frame syntax")
    return [tuple(map(int, rect)) for rect in raw]


def check_frame(alpha, index, rect):
    x, y, w, h = rect
    require(0 <= x < x + w <= alpha.width and 0 <= y < y + h <= alpha.height,
            f"Frame {index} crosses the edge of the sheet")
    values = alpha.crop((x, y, x + w, y + h)).histogram()
    # Reject accidental blank areas and opaque backgrounds, allowing antialiasing.
    require(sum(values[:32]) and sum(values[224:]) and 0.05 < sum(values[32:]) / (w * h) < 0.99,
            f"Frame {index} lacks distinct subject and background")


def validate(root=ROOT):
    images = root / DIRECTORY
    record = json.loads((images / "SOURCE.json").read_text(encoding="utf-8"))
    files = record["generated"] + record["textures"]
    names = {item["file"] for item in files}
    require(len(names) == len(files), "Repeated regional asset name")
    present = {f.name for f in images.iterdir() if f.suffix.lower() in (".png", ".jpg")}
    require(names == present, f"Files differ from SOURCE.json: {names ^ present}")
    scripts = "\n".join(f.read_text(encoding="utf-8") for f in (root / "scripts").rglob("*.gd"))
    atlas = (root / "scripts/art/RegionArt.gd").read_text(encoding="utf-8")
    rects = frame_rects(atlas)
    used, positions, uids = set(), set(), set()
    groups = 0
    for item in files:
        name = item["file"]
        path = images / name
        resource = "res://" + (DIRECTORY / name).as_posix()
        require(resource in scripts, f"Unreferenced resource {name}")
        meta = path.with_suffix(path.suffix + ".import").read_text(encoding="utf-8")
        uid = re.search(r'^uid="(uid://[^"]+)"', meta, re.M)
        require(uid and uid[1] not in uids and f'source_file="{resource}"' in meta, f"Import descriptor {name}")
        uids.add(uid[1])
        raw = path.read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        require(digest == item["sha256"] and digest not in used, f"Changed or repeated original {name}")
        used.add(digest)
        if name.endswith(".jpg"):
            require(item["license"] == "CC0 1.0" and item["source"] and item["author"] and item["url"],
                    f"Texture provenance {name}")
            require(hashlib.md5(raw).hexdigest() == item["source_md5"], f"Upstream MD5 mismatch {name}")
        else:
            require(item["prompt"] and item["original"] and item["use"], f"Missing generation notes {name}")
        with Image.open(path) as image:
            image.load()
            require(list(image.size) == item["size"] and image.mode == item["mode"], f"Image metadata {name}")
            if image.mode != "RGBA":
                require("frames" not in item, f"Non-atlas with frames {name}")
                continue
            groups += 1
            require(resource in atlas, f"Unreferenced sheet {name}")
            start, end = item["frames"]
            require(0 <= start <= end < len(rects), f"Frame bounds {name}")
            if "order" in item:
                require(len(item["order"]) == end - start + 1, f"Incorrect frame order count {name}")
            seen = set()
            alpha = image.getchannel("A")
            for i in range(start, end + 1):
                require(i not in positions and rects[i] not in seen, f"Repeated frame {i} in {name}")
                check_frame(alpha, i, rects[i])
                seen.add(rects[i])
                positions.add(i)
    require(positions == set(range(len(rects))), "Frame manifest has gaps")
    return dict(images=len(files), generated=len(record["generated"]), cc0=len(record["textures"]),
                atlases=groups, frames=len(rects), imports=len(uids))


if __name__ == "__main__":
    print("REGION ART", validate())

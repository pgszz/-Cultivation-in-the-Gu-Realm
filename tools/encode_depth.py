"""Encode the isolated Godot depth capture, with original game audio and optional side-by-side footage.

Example from the repository root (requires FFmpeg, ffprobe, NumPy and Pillow)
    python tools/encode_depth.py .test-runs/<run>/project --baseline .test-runs/<old>/project

The two projects must contain depth_frames, recorded by tools/capture_depth.gd at
1280x720 with --fixed-fps 60. The current project needs a sibling sound.avi from
--write-movie. The CSV is the actual Godot draw index of each saved JPEG.
"""
from __future__ import annotations

import argparse
import csv
import json
import os
import shutil
import subprocess
import tempfile
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
FPS = 60
RATE = 48000
SECTIONS = {
    "grove": (222, "穿行竹林", "步态、树冠与日影"),
    "gate": (164, "过山门", "前后遮挡与视差"),
    "ridge": (228, "上山凿岩", "坡度、洞口与碎石"),
    "village": (246, "古月山寨", "晨昏与灯火"),
    "market": (196, "帝君城", "街市与暮色"),
    "breach": (200, "学堂破壁", "墙段遮光与破口透光"),
    "guard": (258, "玉皮与月刃", "护体、受击与破裂"),
    "fire": (176, "日烬金龟蛊", "火焰与地面反光"),
    "water": (142, "溪流蛊", "水柱与冷色反光"),
    "atlas": (302, "五域山河", "卷轴、检索与实地行图"),
}
HEADER = (1920, 64)
PANEL = (960, 540)


def probe(path: Path, *, count: bool = False) -> dict:
    return json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", *(["-count_frames"] if count else []),
        "-show_format", "-show_streams", "-show_chapters", "-of", "json", str(path),
    ]))


def schedule(folder: Path, sections: list[str]) -> list[tuple[str, int, int]]:
    with (folder / "frames.csv").open(encoding="utf-8", newline="") as src:
        rows = [(r["section"], int(r["frame"]), int(r["draw"])) for r in csv.DictReader(src)]
    expected = [(key, i) for key in sections for i in range(SECTIONS[key][0])]
    if [(key, i) for key, i, _ in rows] != expected:
        raise ValueError("Frame list is incomplete, out of order or contains a proof capture.")
    if rows[0][2] < 0 or any(b[2] <= a[2] for a, b in zip(rows, rows[1:])):
        raise ValueError("Godot draw indices must be nonnegative and strictly increasing.")
    return rows


def align(samples: np.ndarray, rows: list[tuple[str, int, int]]) -> np.ndarray:
    """Select exactly 800 stereo sample pairs per actual draw, discarding waiting frames."""
    ids = np.array([row[2] for row in rows])
    if ids[-1] >= len(samples):
        raise ValueError("Recording ended before the last saved image.")
    pcm = samples[ids].copy()
    ramp = np.sin(np.linspace(0.0, np.pi / 2, 192, dtype=np.float32))[:, None] ** 2
    for i, row in enumerate(rows):
        if i == 0 or row[0] != rows[i - 1][0] or ids[i] != ids[i - 1] + 1:
            if i:
                pcm[i - 1, -len(ramp):] *= ramp[::-1]
            pcm[i, :len(ramp)] *= ramp
    pcm[-1, -len(ramp):] *= ramp[::-1]
    return pcm


def audio(movie: Path, target: Path, rows: list[tuple[str, int, int]]) -> None:
    streams = probe(movie)["streams"]
    video = next(s for s in streams if s["codec_type"] == "video")
    sound = next(s for s in streams if s["codec_type"] == "audio")
    if (video["width"], video["height"], video["avg_frame_rate"]) != (1280, 720, "60/1"):
        raise ValueError("Expected a Godot 1280x720 60 fps recording.")
    if int(sound["sample_rate"]) != RATE or sound["channels"] != 2:
        raise ValueError("The movie must use 48000 Hz stereo audio.")
    data = subprocess.check_output(["ffmpeg", "-v", "error", "-i", str(movie), "-vn", "-f", "f32le", "pipe:1"])
    source = np.frombuffer(data, dtype="<f4").reshape(-1, RATE // FPS, 2)
    if len(source) != int(video["nb_frames"]):
        raise ValueError("Godot sound and video lengths disagree.")
    track = align(source, rows)
    if not np.isfinite(track).all() or np.max(np.abs(track)) < 1e-5:
        raise ValueError("Silent or invalid recording.")
    pos = 0
    for key, n in Counter(row[0] for row in rows).items():
        rms = float(np.sqrt(np.mean(track[pos:pos + n] ** 2)))
        if key in ("guard", "grove", "fire", "water", "ridge") and rms < 0.0002:
            raise ValueError(f"Missing sound in {key}")
        print(f"{key:10} frames={n:3} start={pos / FPS:6.2f}s rms={rms:.5f}")
        pos += n
    track.astype("<f4").tofile(target)


def place(original: Path, dest: Path) -> None:
    if original.stat().st_size < 512:
        raise ValueError(f"Invalid capture {original}")
    try:
        os.link(original, dest)
    except OSError:
        shutil.copyfile(original, dest)


def header(key: str, path: Path, font: Path) -> None:
    """Place captions outside of the game views so they never hide an effect or label."""
    strip = Image.new("RGB", HEADER, "#0d2223")
    pen = ImageDraw.Draw(strip)
    large = ImageFont.truetype(str(font), 26)
    small = ImageFont.truetype(str(font), 21)
    number = list(SECTIONS).index(key) + 1
    _, title, detail = SECTIONS[key]
    pen.rectangle((0, 62, 1919, 63), fill="#856f48")
    for half, label, accent in [(0, "改动前", "#aec9c2"), (960, "改动后", "#f0d193")]:
        pen.rectangle((half + 24, 19, half + 27, 43), fill=accent)
        pen.text((half + 44, 29), label, font=large, fill=accent, anchor="lm")
        pen.text((half + 925, 29), f"{number:02d}   {title}    /    {detail}",
                 font=small, fill="#e4e8db", anchor="rm")
    pen.line((959, 11, 959, 49), fill="#49625b", width=2)
    strip.save(path)


def chapters(path: Path, sections: list[str]) -> None:
    lines = [";FFMETADATA1"]
    pos = 0
    for key in sections:
        n, title, detail = SECTIONS[key]
        lines.extend(("[CHAPTER]", "TIMEBASE=1/60", f"START={pos}", f"END={pos + n}",
                      f"title={title} · {detail}"))
        pos += n
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def verify(path: Path, frames: int, size: tuple[int, int], sections: list[str]) -> None:
    info = probe(path, count=True)
    video = next(s for s in info["streams"] if s["codec_type"] == "video")
    sound = next(s for s in info["streams"] if s["codec_type"] == "audio")
    if (video["width"], video["height"]) != size or video["avg_frame_rate"] != "60/1":
        raise ValueError(f"Unexpected picture dimensions or rate in {path}")
    if int(video["nb_read_frames"]) != frames or len(info["chapters"]) != len(sections):
        raise ValueError(f"Incomplete footage or chapter markers in {path}")
    if sound["codec_name"] != "aac" or abs(float(sound["duration"]) - frames / FPS) > 1 / FPS:
        raise ValueError(f"Misaligned audio in {path}")
    subprocess.run(["ffmpeg", "-v", "error", "-xerror", "-i", str(path),
                    "-map", "0:v:0", "-map", "0:a:0", "-f", "null", "-"], check=True)
    print(f"{path.name}  {frames} frames  {size}  {frames / FPS:.3f}s  {path.stat().st_size / 1e6:.2f} MB")


def encode(current: Path, before: Path | None, output: Path, font: Path, sections: list[str]) -> None:
    rows = schedule(current / "depth_frames", sections)
    output.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=current.parent, prefix="depth-mux-") as tmp:
        work = Path(tmp)
        for prefix in ("after", "before", "captions"):
            (work / prefix).mkdir()
        chapters(work / "chapters.txt", sections)
        audio(current.parent / "sound.avi", work / "mix.f32", rows)
        if before:
            for key in sections:
                header(key, work / f"{key}.png", font)
        for n, (key, frame, _) in enumerate(rows):
            src = f"{key}_{frame:04d}.jpg"
            place(current / "depth_frames" / src, work / "after" / f"{n:05d}.jpg")
            if before:
                place(before / "depth_frames" / src, work / "before" / f"{n:05d}.jpg")
                place(work / f"{key}.png", work / "captions" / f"{n:05d}.png")

        old = ["-framerate", "60", "-i", "before/%05d.jpg", "-framerate", "60", "-i", "captions/%05d.png"]
        cmd = ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-xerror",
               "-framerate", "60", "-i", "after/%05d.jpg", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
               "-i", "mix.f32", "-f", "ffmetadata", "-i", "chapters.txt"]
        if before:
            cmd.extend(old)
        scale = "flags=lanczos:in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p"
        filters = [f"[0:v]scale=1280:720:{scale}[master]"]
        if before:
            filters = ["[0:v]split=2[show][new]", f"[show]scale=1280:720:{scale}[master]",
                       f"[new]scale=960:540:{scale}[r]", f"[3:v]scale=960:540:{scale}[l]",
                       "[4:v]scale=1920:64:out_range=tv:out_color_matrix=bt709,format=yuv420p[caption]",
                       "[l][r]hstack=2[pair]", "[caption][pair]vstack=2,setsar=1[splitview]"]
        cmd.extend(["-filter_complex", ";".join(filters)])
        products = [("master", "landscape_depth.mp4", (1280, 720))]
        if before:
            products.append(("splitview", "landscape_comparison.mp4", (2 * PANEL[0], PANEL[1] + HEADER[1])))
        for label, filename, _ in products:
            cmd.extend(["-map", f"[{label}]", "-map", "1:a:0", "-map_chapters", "2",
                        "-c:v", "libx264", "-threads", "5", "-preset", "medium", "-crf", "16.5",
                        "-pix_fmt", "yuv420p", "-color_primaries", "bt709", "-color_trc", "bt709",
                        "-colorspace", "bt709", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
                        filename])
        subprocess.run(cmd, cwd=work, check=True)
        for _, filename, expected in products:
            verify(work / filename, len(rows), expected, sections)
        for _, filename, _ in products:
            shutil.move(work / filename, output / filename)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--output", type=Path, default=ROOT / "docs/screenshots")
    parser.add_argument("--font", type=Path, default=Path("C:/Windows/Fonts/msyhbd.ttc"))
    parser.add_argument("--sections", nargs="+", choices=SECTIONS, default=list(SECTIONS))
    args = parser.parse_args()
    encode(args.project.resolve(), args.baseline.resolve() if args.baseline else None,
           args.output.resolve(), args.font, args.sections)

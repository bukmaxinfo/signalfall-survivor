#!/usr/bin/env python3
"""Generate original Signalfall Survivor art and audio assets.

The project should stay buildable without external art tooling, so this script
uses only Python's standard library to write PNG and WAV files.
"""

from __future__ import annotations

import json
import math
import random
import struct
import wave
import zlib
from pathlib import Path


PROJECT_DIR = Path(__file__).resolve().parents[1]
APP_DIR = PROJECT_DIR / "StormlineSurvivor"
ASSET_DIR = APP_DIR / "Assets.xcassets"
AUDIO_DIR = APP_DIR / "Audio"

INFO = {"author": "xcode", "version": 1}
RNG = random.Random(1776)


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def mkdir(path: Path) -> None:
    path.mkdir(parents=True, exist_ok=True)


def write_json(path: Path, payload: dict) -> None:
    mkdir(path.parent)
    path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


def png_chunk(tag: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def save_png(path: Path, width: int, height: int, pixels: bytearray) -> None:
    mkdir(path.parent)
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    data = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + png_chunk(b"IEND", b"")
    )
    path.write_bytes(data)


def save_png_rgb(path: Path, width: int, height: int, pixels: bytearray) -> None:
    mkdir(path.parent)
    raw = bytearray()
    rgba_stride = width * 4
    for y in range(height):
        raw.append(0)
        row = pixels[y * rgba_stride : (y + 1) * rgba_stride]
        for x in range(width):
            raw.extend(row[x * 4 : x * 4 + 3])

    data = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + png_chunk(b"IEND", b"")
    )
    path.write_bytes(data)


class Canvas:
    def __init__(self, width: int, height: int, background: tuple[int, int, int, int] = (0, 0, 0, 0)):
        self.width = width
        self.height = height
        self.pixels = bytearray(width * height * 4)
        if background[3] > 0:
            self.rect(0, 0, width, height, background)

    def save(self, path: Path) -> None:
        save_png(path, self.width, self.height, self.pixels)

    def save_rgb(self, path: Path) -> None:
        save_png_rgb(path, self.width, self.height, self.pixels)

    def blend(self, x: int, y: int, color: tuple[int, int, int, int]) -> None:
        if x < 0 or y < 0 or x >= self.width or y >= self.height:
            return

        src_a = color[3] / 255.0
        if src_a <= 0:
            return

        offset = (y * self.width + x) * 4
        dst_a = self.pixels[offset + 3] / 255.0
        out_a = src_a + dst_a * (1 - src_a)
        if out_a <= 0:
            return

        for channel in range(3):
            src = color[channel] / 255.0
            dst = self.pixels[offset + channel] / 255.0
            out = (src * src_a + dst * dst_a * (1 - src_a)) / out_a
            self.pixels[offset + channel] = int(clamp(out * 255, 0, 255))
        self.pixels[offset + 3] = int(clamp(out_a * 255, 0, 255))

    def rect(self, x0: float, y0: float, x1: float, y1: float, color: tuple[int, int, int, int]) -> None:
        for y in range(max(0, int(y0)), min(self.height, int(math.ceil(y1)))):
            for x in range(max(0, int(x0)), min(self.width, int(math.ceil(x1)))):
                self.blend(x, y, color)

    def gradient_rect(
        self,
        top: tuple[int, int, int, int],
        bottom: tuple[int, int, int, int],
        noise: int = 0,
    ) -> None:
        denom = max(1, self.height - 1)
        for y in range(self.height):
            t = y / denom
            color = []
            for channel in range(4):
                value = top[channel] * (1 - t) + bottom[channel] * t
                if channel < 3 and noise:
                    value += RNG.uniform(-noise, noise)
                color.append(int(clamp(value, 0, 255)))
            self.rect(0, y, self.width, y + 1, tuple(color))  # type: ignore[arg-type]

    def circle(self, cx: float, cy: float, radius: float, color: tuple[int, int, int, int]) -> None:
        self.ellipse(cx, cy, radius, radius, color)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, color: tuple[int, int, int, int]) -> None:
        x0 = max(0, int(cx - rx - 1))
        x1 = min(self.width, int(cx + rx + 2))
        y0 = max(0, int(cy - ry - 1))
        y1 = min(self.height, int(cy + ry + 2))
        for y in range(y0, y1):
            for x in range(x0, x1):
                nx = (x + 0.5 - cx) / max(0.001, rx)
                ny = (y + 0.5 - cy) / max(0.001, ry)
                if nx * nx + ny * ny <= 1:
                    self.blend(x, y, color)

    def polygon(self, points: list[tuple[float, float]], color: tuple[int, int, int, int]) -> None:
        if len(points) < 3:
            return
        min_x = max(0, int(min(p[0] for p in points)))
        max_x = min(self.width, int(math.ceil(max(p[0] for p in points))))
        min_y = max(0, int(min(p[1] for p in points)))
        max_y = min(self.height, int(math.ceil(max(p[1] for p in points))))

        for y in range(min_y, max_y):
            scan_y = y + 0.5
            intersections: list[float] = []
            for i, p1 in enumerate(points):
                p2 = points[(i + 1) % len(points)]
                if (p1[1] <= scan_y < p2[1]) or (p2[1] <= scan_y < p1[1]):
                    x = p1[0] + (scan_y - p1[1]) * (p2[0] - p1[0]) / (p2[1] - p1[1])
                    intersections.append(x)
            intersections.sort()
            for start, end in zip(intersections[0::2], intersections[1::2]):
                for x in range(max(min_x, int(start)), min(max_x, int(math.ceil(end)))):
                    self.blend(x, y, color)

    def line(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        width: float,
        color: tuple[int, int, int, int],
    ) -> None:
        half = width / 2
        min_x = max(0, int(min(x0, x1) - half - 1))
        max_x = min(self.width, int(max(x0, x1) + half + 2))
        min_y = max(0, int(min(y0, y1) - half - 1))
        max_y = min(self.height, int(max(y0, y1) + half + 2))
        vx = x1 - x0
        vy = y1 - y0
        length_sq = vx * vx + vy * vy

        for y in range(min_y, max_y):
            for x in range(min_x, max_x):
                if length_sq == 0:
                    dist = math.hypot(x + 0.5 - x0, y + 0.5 - y0)
                else:
                    t = clamp(((x + 0.5 - x0) * vx + (y + 0.5 - y0) * vy) / length_sq, 0, 1)
                    px = x0 + t * vx
                    py = y0 + t * vy
                    dist = math.hypot(x + 0.5 - px, y + 0.5 - py)
                if dist <= half:
                    self.blend(x, y, color)

    def glow(self, cx: float, cy: float, radius: float, color: tuple[int, int, int], strength: int = 80) -> None:
        for step in range(5, 0, -1):
            alpha = int(strength * (step / 5) ** 2)
            self.circle(cx, cy, radius * step / 5, (color[0], color[1], color[2], alpha))


def add_signal_arcs(canvas: Canvas, cx: float, cy: float, scale: float) -> None:
    for radius, alpha in [(34, 100), (55, 72), (78, 48)]:
        r = radius * scale
        canvas.line(cx - r * 0.76, cy - r * 0.12, cx - r * 0.42, cy - r * 0.58, 4 * scale, (143, 242, 79, alpha))
        canvas.line(cx + r * 0.76, cy - r * 0.12, cx + r * 0.42, cy - r * 0.58, 4 * scale, (143, 242, 79, alpha))
        canvas.line(cx - r * 0.42, cy - r * 0.58, cx, cy - r * 0.74, 4 * scale, (143, 242, 79, alpha))
        canvas.line(cx + r * 0.42, cy - r * 0.58, cx, cy - r * 0.74, 4 * scale, (143, 242, 79, alpha))


def render_icon(size: int) -> Canvas:
    c = Canvas(size, size, (8, 13, 18, 255))
    cx = size / 2
    cy = size / 2
    c.gradient_rect((5, 12, 18, 255), (17, 32, 36, 255), noise=max(1, size // 140))

    for _ in range(size // 8):
        x = RNG.randrange(size)
        y = RNG.randrange(size)
        alpha = RNG.randrange(12, 40)
        c.rect(x, y, min(size, x + RNG.randrange(1, max(2, size // 90))), y + 1, (143, 242, 79, alpha))

    c.glow(cx, cy, size * 0.42, (143, 242, 79), 54)
    c.circle(cx, cy, size * 0.35, (11, 35, 35, 170))
    c.circle(cx, cy, size * 0.29, (10, 18, 25, 220))

    mast_w = size * 0.055
    c.rect(cx - mast_w / 2, cy - size * 0.21, cx + mast_w / 2, cy + size * 0.25, (214, 239, 246, 255))
    c.polygon(
        [
            (cx - size * 0.16, cy + size * 0.26),
            (cx + size * 0.16, cy + size * 0.26),
            (cx + size * 0.10, cy + size * 0.34),
            (cx - size * 0.10, cy + size * 0.34),
        ],
        (33, 55, 66, 255),
    )
    c.line(cx - size * 0.21, cy + size * 0.32, cx + size * 0.21, cy + size * 0.32, size * 0.035, (255, 202, 82, 255))
    c.circle(cx, cy - size * 0.25, size * 0.055, (255, 202, 82, 255))
    c.glow(cx, cy - size * 0.25, size * 0.14, (255, 202, 82), 120)
    add_signal_arcs(c, cx, cy - size * 0.04, size / 220)

    bolt = [
        (cx + size * 0.18, cy - size * 0.36),
        (cx + size * 0.07, cy - size * 0.06),
        (cx + size * 0.18, cy - size * 0.04),
        (cx - size * 0.04, cy + size * 0.34),
        (cx + size * 0.02, cy + size * 0.08),
        (cx - size * 0.10, cy + size * 0.06),
    ]
    c.polygon(bolt, (255, 202, 82, 220))
    return c


def render_backdrop(width: int, height: int) -> Canvas:
    c = Canvas(width, height, (8, 13, 18, 255))
    c.gradient_rect((7, 15, 25, 255), (12, 33, 35, 255), noise=5)

    horizon = int(height * 0.72)
    for band in range(8):
        y = int(height * (0.18 + band * 0.07))
        points = [(0, height)]
        for x in range(0, width + 80, 80):
            wave = math.sin((x * 0.02) + band * 0.9) * 18
            points.append((x, y + wave))
        points.append((width, height))
        shade = 16 + band * 4
        c.polygon(points, (14, shade + 24, shade + 27, 30))

    for _ in range(170):
        x = RNG.randrange(width)
        y = RNG.randrange(height)
        length = RNG.randrange(18, 84)
        c.line(x, y, x - length * 0.23, y + length, 1, (143, 242, 79, RNG.randrange(10, 45)))

    for _ in range(42):
        x = RNG.randrange(width)
        y = RNG.randrange(int(height * 0.12), int(height * 0.75))
        c.rect(x, y, min(width, x + RNG.randrange(12, 92)), y + 1, (64, 217, 255, RNG.randrange(16, 48)))

    c.rect(0, horizon, width, height, (9, 14, 18, 90))
    c.glow(width * 0.5, height * 0.74, width * 0.24, (143, 242, 79), 38)
    c.line(width * 0.5, height * 0.74, width * 0.5, height * 0.42, 3, (143, 242, 79, 40))
    return c


def render_commander(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    sx = width / 96
    sy = height / 128
    s = min(sx, sy)
    cx = width / 2

    c.ellipse(cx, height * 0.83, 35 * sx, 10 * sy, (143, 242, 79, 42))
    c.glow(cx, height * 0.55, 42 * s, (64, 217, 255), 42)

    c.polygon(
        [
            (cx - 22 * sx, height * 0.58),
            (cx + 22 * sx, height * 0.58),
            (cx + 17 * sx, height * 0.80),
            (cx - 17 * sx, height * 0.80),
        ],
        (28, 42, 52, 255),
    )
    c.polygon(
        [
            (cx - 18 * sx, height * 0.57),
            (cx + 18 * sx, height * 0.57),
            (cx + 11 * sx, height * 0.73),
            (cx - 11 * sx, height * 0.73),
        ],
        (50, 82, 92, 255),
    )
    c.rect(cx - 21 * sx, height * 0.70, cx - 9 * sx, height * 0.93, (21, 33, 42, 255))
    c.rect(cx + 9 * sx, height * 0.70, cx + 21 * sx, height * 0.93, (21, 33, 42, 255))
    c.rect(cx - 29 * sx, height * 0.59, cx - 20 * sx, height * 0.78, (34, 55, 66, 255))
    c.rect(cx + 20 * sx, height * 0.59, cx + 29 * sx, height * 0.78, (34, 55, 66, 255))

    c.ellipse(cx, height * 0.39, 18 * sx, 16 * sy, (220, 242, 247, 255))
    c.rect(cx - 15 * sx, height * 0.37, cx + 15 * sx, height * 0.43, (25, 39, 48, 255))
    c.rect(cx - 11 * sx, height * 0.385, cx + 11 * sx, height * 0.415, (64, 217, 255, 255))
    c.glow(cx, height * 0.40, 18 * s, (64, 217, 255), 70)

    c.rect(cx - 5 * sx, height * 0.13, cx + 5 * sx, height * 0.58, (9, 14, 20, 255))
    c.rect(cx - 11 * sx, height * 0.11, cx + 11 * sx, height * 0.18, (255, 202, 82, 255))
    c.glow(cx, height * 0.14, 18 * s, (255, 202, 82), 70)
    return c


def render_walker(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 96
    c.glow(cx, cy, 40 * s, (143, 242, 79), 62)
    c.ellipse(cx, cy + 4 * s, 31 * s, 24 * s, (92, 171, 77, 235))
    c.ellipse(cx - 5 * s, cy - 6 * s, 23 * s, 18 * s, (120, 228, 86, 255))
    for angle in [0.65, 1.2, 1.95, 2.5]:
        x0 = cx + math.cos(angle) * 14 * s
        y0 = cy + math.sin(angle) * 9 * s
        x1 = cx + math.cos(angle) * 41 * s
        y1 = cy + math.sin(angle) * 29 * s
        c.line(x0, y0, x1, y1, 5 * s, (71, 128, 73, 230))
    c.circle(cx - 11 * s, cy - 6 * s, 5 * s, (5, 10, 12, 230))
    c.circle(cx + 10 * s, cy - 7 * s, 5 * s, (5, 10, 12, 230))
    c.rect(cx - 12 * s, cy + 11 * s, cx + 14 * s, cy + 15 * s, (9, 19, 20, 180))
    return c


def render_skitter(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 96
    c.glow(cx, cy, 38 * s, (64, 217, 255), 58)
    c.polygon(
        [
            (cx, cy - 31 * s),
            (cx + 31 * s, cy - 3 * s),
            (cx + 12 * s, cy + 30 * s),
            (cx - 27 * s, cy + 18 * s),
            (cx - 20 * s, cy - 17 * s),
        ],
        (48, 174, 214, 238),
    )
    c.polygon(
        [
            (cx, cy - 20 * s),
            (cx + 17 * s, cy - 2 * s),
            (cx + 5 * s, cy + 16 * s),
            (cx - 15 * s, cy + 11 * s),
            (cx - 10 * s, cy - 10 * s),
        ],
        (135, 240, 255, 255),
    )
    for side in [-1, 1]:
        c.line(cx + side * 12 * s, cy + 4 * s, cx + side * 42 * s, cy + 28 * s, 4 * s, (43, 143, 177, 220))
        c.line(cx + side * 12 * s, cy - 5 * s, cx + side * 43 * s, cy - 24 * s, 4 * s, (43, 143, 177, 220))
    c.circle(cx - 7 * s, cy - 5 * s, 4 * s, (5, 10, 12, 235))
    c.circle(cx + 9 * s, cy - 4 * s, 4 * s, (5, 10, 12, 235))
    return c


def render_brute(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 112
    c.glow(cx, cy, 48 * s, (255, 125, 76), 68)
    c.polygon(
        [
            (cx - 38 * s, cy - 16 * s),
            (cx - 21 * s, cy - 43 * s),
            (cx + 25 * s, cy - 39 * s),
            (cx + 41 * s, cy - 10 * s),
            (cx + 26 * s, cy + 37 * s),
            (cx - 29 * s, cy + 34 * s),
        ],
        (156, 73, 58, 255),
    )
    c.polygon(
        [
            (cx - 25 * s, cy - 14 * s),
            (cx - 11 * s, cy - 29 * s),
            (cx + 16 * s, cy - 27 * s),
            (cx + 28 * s, cy - 8 * s),
            (cx + 17 * s, cy + 23 * s),
            (cx - 19 * s, cy + 22 * s),
        ],
        (255, 130, 78, 255),
    )
    c.line(cx - 30 * s, cy - 3 * s, cx + 31 * s, cy + 7 * s, 5 * s, (255, 202, 82, 230))
    c.circle(cx - 12 * s, cy - 9 * s, 5 * s, (9, 10, 12, 230))
    c.circle(cx + 12 * s, cy - 6 * s, 5 * s, (9, 10, 12, 230))
    return c


def render_bulwark(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 120
    c.glow(cx, cy, 50 * s, (255, 202, 82), 62)
    c.polygon(
        [
            (cx - 42 * s, cy - 32 * s),
            (cx + 42 * s, cy - 32 * s),
            (cx + 34 * s, cy + 35 * s),
            (cx, cy + 48 * s),
            (cx - 34 * s, cy + 35 * s),
        ],
        (122, 96, 54, 255),
    )
    c.polygon(
        [
            (cx - 29 * s, cy - 22 * s),
            (cx + 29 * s, cy - 22 * s),
            (cx + 22 * s, cy + 23 * s),
            (cx, cy + 32 * s),
            (cx - 22 * s, cy + 23 * s),
        ],
        (255, 202, 82, 238),
    )
    c.line(cx - 35 * s, cy - 2 * s, cx + 35 * s, cy - 2 * s, 5 * s, (64, 217, 255, 190))
    c.line(cx, cy - 31 * s, cx, cy + 38 * s, 5 * s, (64, 217, 255, 175))
    c.circle(cx - 12 * s, cy - 9 * s, 5 * s, (7, 10, 13, 240))
    c.circle(cx + 12 * s, cy - 9 * s, 5 * s, (7, 10, 13, 240))
    return c


def render_wisp(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 104
    c.glow(cx, cy, 47 * s, (170, 192, 255), 76)
    for angle in [0.4, 1.4, 2.4, 3.45, 4.65, 5.55]:
        x0 = cx + math.cos(angle) * 13 * s
        y0 = cy + math.sin(angle) * 10 * s
        x1 = cx + math.cos(angle) * 43 * s
        y1 = cy + math.sin(angle) * 39 * s
        c.line(x0, y0, x1, y1, 4 * s, (170, 192, 255, 150))
    c.ellipse(cx, cy, 25 * s, 32 * s, (96, 124, 224, 170))
    c.ellipse(cx, cy - 8 * s, 17 * s, 20 * s, (224, 240, 255, 210))
    c.circle(cx - 8 * s, cy - 8 * s, 4 * s, (8, 13, 24, 230))
    c.circle(cx + 8 * s, cy - 8 * s, 4 * s, (8, 13, 24, 230))
    c.line(cx - 9 * s, cy + 13 * s, cx + 10 * s, cy + 10 * s, 3 * s, (255, 202, 82, 180))
    return c


def render_boss(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 160
    tan = (225, 146, 67)
    shadow = (156, 78, 45)
    cream = (255, 229, 178)
    dark = (42, 27, 22)
    static_red = (255, 75, 92)
    signal_green = (143, 242, 79)

    c.glow(cx, cy + 6 * s, 76 * s, static_red, 74)
    c.glow(cx, cy - 18 * s, 54 * s, signal_green, 38)

    for angle in [0.08, 0.74, 1.36, 2.02, 2.72, 3.44, 4.2, 5.08, 5.82]:
        x0 = cx + math.cos(angle) * 31 * s
        y0 = cy + math.sin(angle) * 25 * s
        x1 = cx + math.cos(angle) * 80 * s
        y1 = cy + math.sin(angle) * 67 * s
        color = static_red if int(angle * 10) % 2 == 0 else signal_green
        c.line(x0, y0, x1, y1, 6 * s, (color[0], color[1], color[2], 150))

    c.line(cx, cy - 64 * s, cx, cy - 88 * s, 4 * s, (224, 240, 255, 210))
    c.circle(cx, cy - 93 * s, 8 * s, (255, 202, 82, 245))
    c.glow(cx, cy - 93 * s, 19 * s, (255, 202, 82), 90)

    c.polygon(
        [
            (cx - 55 * s, cy - 31 * s),
            (cx - 76 * s, cy - 82 * s),
            (cx - 26 * s, cy - 59 * s),
        ],
        (dark[0], dark[1], dark[2], 240),
    )
    c.polygon(
        [
            (cx + 55 * s, cy - 31 * s),
            (cx + 76 * s, cy - 82 * s),
            (cx + 26 * s, cy - 59 * s),
        ],
        (dark[0], dark[1], dark[2], 240),
    )
    c.polygon([(cx - 52 * s, cy - 34 * s), (cx - 65 * s, cy - 67 * s), (cx - 31 * s, cy - 53 * s)], (tan[0], tan[1], tan[2], 255))
    c.polygon([(cx + 52 * s, cy - 34 * s), (cx + 65 * s, cy - 67 * s), (cx + 31 * s, cy - 53 * s)], (tan[0], tan[1], tan[2], 255))
    c.polygon([(cx - 48 * s, cy - 37 * s), (cx - 57 * s, cy - 58 * s), (cx - 35 * s, cy - 50 * s)], (255, 196, 136, 230))
    c.polygon([(cx + 48 * s, cy - 37 * s), (cx + 57 * s, cy - 58 * s), (cx + 35 * s, cy - 50 * s)], (255, 196, 136, 230))

    c.ellipse(cx, cy - 5 * s, 58 * s, 52 * s, (dark[0], dark[1], dark[2], 235))
    c.ellipse(cx, cy - 7 * s, 52 * s, 47 * s, (tan[0], tan[1], tan[2], 255))
    c.ellipse(cx, cy + 16 * s, 48 * s, 35 * s, (cream[0], cream[1], cream[2], 245))
    c.ellipse(cx - 42 * s, cy + 10 * s, 17 * s, 19 * s, (cream[0], cream[1], cream[2], 206))
    c.ellipse(cx + 42 * s, cy + 10 * s, 17 * s, 19 * s, (cream[0], cream[1], cream[2], 206))

    c.ellipse(cx - 20 * s, cy - 9 * s, 8 * s, 10 * s, (dark[0], dark[1], dark[2], 245))
    c.ellipse(cx + 20 * s, cy - 9 * s, 8 * s, 10 * s, (dark[0], dark[1], dark[2], 245))
    c.circle(cx - 23 * s, cy - 13 * s, 2.5 * s, (255, 255, 255, 230))
    c.circle(cx + 17 * s, cy - 13 * s, 2.5 * s, (255, 255, 255, 230))
    c.line(cx - 33 * s, cy - 25 * s, cx - 12 * s, cy - 28 * s, 4 * s, (122, 65, 38, 190))
    c.line(cx + 33 * s, cy - 25 * s, cx + 12 * s, cy - 28 * s, 4 * s, (122, 65, 38, 190))

    c.ellipse(cx, cy + 19 * s, 25 * s, 19 * s, (255, 236, 194, 255))
    c.ellipse(cx, cy + 7 * s, 9 * s, 7 * s, (dark[0], dark[1], dark[2], 250))
    c.line(cx, cy + 13 * s, cx, cy + 26 * s, 3 * s, (dark[0], dark[1], dark[2], 210))
    c.line(cx, cy + 26 * s, cx - 13 * s, cy + 33 * s, 3 * s, (dark[0], dark[1], dark[2], 210))
    c.line(cx, cy + 26 * s, cx + 13 * s, cy + 33 * s, 3 * s, (dark[0], dark[1], dark[2], 210))
    c.ellipse(cx - 28 * s, cy + 17 * s, 8 * s, 5 * s, (255, 116, 118, 100))
    c.ellipse(cx + 28 * s, cy + 17 * s, 8 * s, 5 * s, (255, 116, 118, 100))

    c.rect(cx - 39 * s, cy + 44 * s, cx + 39 * s, cy + 56 * s, (32, 46, 55, 240))
    c.line(cx - 35 * s, cy + 50 * s, cx + 35 * s, cy + 50 * s, 4 * s, (64, 217, 255, 180))
    c.circle(cx, cy + 50 * s, 11 * s, (255, 202, 82, 245))
    c.circle(cx, cy + 50 * s, 5 * s, (143, 242, 79, 245))

    for offset in [-31, -12, 13, 34]:
        c.line(cx + offset * s, cy - 46 * s, cx + (offset + 9) * s, cy - 37 * s, 3 * s, (224, 240, 255, 90))
    c.line(cx - 53 * s, cy - 2 * s, cx - 73 * s, cy - 9 * s, 4 * s, (255, 202, 82, 120))
    c.line(cx + 53 * s, cy - 2 * s, cx + 73 * s, cy - 9 * s, 4 * s, (255, 202, 82, 120))
    c.line(cx - 52 * s, cy + 18 * s, cx - 75 * s, cy + 19 * s, 4 * s, (255, 202, 82, 100))
    c.line(cx + 52 * s, cy + 18 * s, cx + 75 * s, cy + 19 * s, 4 * s, (255, 202, 82, 100))

    c.polygon(
        [
            (cx + 45 * s, cy - 55 * s),
            (cx + 33 * s, cy - 26 * s),
            (cx + 48 * s, cy - 23 * s),
            (cx + 21 * s, cy + 31 * s),
            (cx + 29 * s, cy - 8 * s),
            (cx + 13 * s, cy - 11 * s),
        ],
        (255, 202, 82, 170),
    )
    return c


def render_signal_core(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 96
    c.glow(cx, cy, 44 * s, (143, 242, 79), 96)
    c.polygon([(cx, cy - 36 * s), (cx + 31 * s, cy), (cx, cy + 36 * s), (cx - 31 * s, cy)], (143, 242, 79, 245))
    c.polygon([(cx, cy - 22 * s), (cx + 18 * s, cy), (cx, cy + 22 * s), (cx - 18 * s, cy)], (235, 255, 180, 255))
    c.line(cx - 24 * s, cy, cx + 24 * s, cy, 3 * s, (255, 202, 82, 230))
    c.line(cx, cy - 26 * s, cx, cy + 26 * s, 3 * s, (64, 217, 255, 220))
    return c


def render_hub_icon(kind: str, width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 72
    accents = {
        "shop": (255, 202, 82),
        "warden": (255, 107, 76),
        "core": (64, 217, 255),
        "battle": (143, 242, 79),
        "base": (194, 153, 255),
        "legion": (255, 138, 42),
        "field": (178, 255, 184),
    }
    accent = accents[kind]

    c.glow(cx, cy, 31 * s, accent, 62)
    c.polygon(
        [
            (cx, cy - 34 * s),
            (cx + 29 * s, cy - 17 * s),
            (cx + 29 * s, cy + 17 * s),
            (cx, cy + 34 * s),
            (cx - 29 * s, cy + 17 * s),
            (cx - 29 * s, cy - 17 * s),
        ],
        (7, 13, 18, 226),
    )
    c.polygon(
        [
            (cx, cy - 28 * s),
            (cx + 24 * s, cy - 14 * s),
            (cx + 24 * s, cy + 14 * s),
            (cx, cy + 28 * s),
            (cx - 24 * s, cy + 14 * s),
            (cx - 24 * s, cy - 14 * s),
        ],
        (accent[0], accent[1], accent[2], 54),
    )

    if kind == "shop":
        c.rect(cx - 19 * s, cy - 6 * s, cx + 19 * s, cy + 16 * s, (255, 202, 82, 238))
        c.rect(cx - 14 * s, cy - 14 * s, cx + 14 * s, cy - 5 * s, (224, 240, 255, 210))
        c.line(cx - 14 * s, cy - 14 * s, cx, cy - 24 * s, 4 * s, (255, 202, 82, 230))
        c.line(cx + 14 * s, cy - 14 * s, cx, cy - 24 * s, 4 * s, (255, 202, 82, 230))
        c.line(cx - 12 * s, cy + 4 * s, cx + 12 * s, cy + 4 * s, 3 * s, (9, 14, 20, 170))

    elif kind == "warden":
        c.ellipse(cx, cy - 5 * s, 18 * s, 16 * s, (224, 240, 255, 235))
        c.rect(cx - 20 * s, cy - 6 * s, cx + 20 * s, cy + 5 * s, (21, 33, 42, 255))
        c.rect(cx - 13 * s, cy - 3 * s, cx + 13 * s, cy + 3 * s, (64, 217, 255, 245))
        c.polygon([(cx - 19 * s, cy + 11 * s), (cx + 19 * s, cy + 11 * s), (cx + 11 * s, cy + 26 * s), (cx - 11 * s, cy + 26 * s)], (255, 107, 76, 220))

    elif kind == "core":
        c.polygon([(cx, cy - 26 * s), (cx + 20 * s, cy), (cx, cy + 26 * s), (cx - 20 * s, cy)], (64, 217, 255, 245))
        c.polygon([(cx, cy - 14 * s), (cx + 11 * s, cy), (cx, cy + 14 * s), (cx - 11 * s, cy)], (224, 240, 255, 245))
        c.line(cx - 22 * s, cy, cx + 22 * s, cy, 3 * s, (143, 242, 79, 205))

    elif kind == "battle":
        c.line(cx - 22 * s, cy + 17 * s, cx + 21 * s, cy - 19 * s, 8 * s, (224, 240, 255, 230))
        c.line(cx + 22 * s, cy + 17 * s, cx - 21 * s, cy - 19 * s, 8 * s, (143, 242, 79, 230))
        c.circle(cx - 20 * s, cy + 19 * s, 7 * s, (255, 202, 82, 235))
        c.circle(cx + 20 * s, cy + 19 * s, 7 * s, (255, 202, 82, 235))

    elif kind == "base":
        c.rect(cx - 20 * s, cy + 4 * s, cx + 20 * s, cy + 24 * s, (194, 153, 255, 215))
        c.rect(cx - 12 * s, cy - 17 * s, cx + 12 * s, cy + 24 * s, (224, 240, 255, 230))
        c.rect(cx - 6 * s, cy - 28 * s, cx + 6 * s, cy - 17 * s, (255, 202, 82, 225))
        c.line(cx - 20 * s, cy + 4 * s, cx + 20 * s, cy + 4 * s, 4 * s, (64, 217, 255, 160))

    elif kind == "legion":
        c.polygon(
            [
                (cx - 22 * s, cy - 22 * s),
                (cx + 22 * s, cy - 22 * s),
                (cx + 17 * s, cy + 14 * s),
                (cx, cy + 27 * s),
                (cx - 17 * s, cy + 14 * s),
            ],
            (255, 138, 42, 235),
        )
        c.circle(cx, cy - 4 * s, 8 * s, (224, 240, 255, 230))
        c.line(cx, cy - 19 * s, cx, cy + 16 * s, 4 * s, (7, 13, 18, 180))
        c.line(cx - 14 * s, cy - 2 * s, cx + 14 * s, cy - 2 * s, 4 * s, (7, 13, 18, 150))

    elif kind == "field":
        points = [(cx - 21 * s, cy + 16 * s), (cx - 6 * s, cy - 14 * s), (cx + 18 * s, cy + 9 * s)]
        for point in points:
            c.circle(point[0], point[1], 7 * s, (178, 255, 184, 235))
        c.line(points[0][0], points[0][1], points[1][0], points[1][1], 4 * s, (178, 255, 184, 190))
        c.line(points[1][0], points[1][1], points[2][0], points[2][1], 4 * s, (255, 202, 82, 205))
        c.polygon([(cx + 18 * s, cy + 9 * s), (cx + 26 * s, cy + 5 * s), (cx + 18 * s, cy + 21 * s)], (255, 202, 82, 230))

    return c


def render_relay_tower(width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    s = min(width / 180, height / 280)
    base_y = height * 0.86
    top_y = height * 0.18
    c.glow(cx, top_y, 70 * s, (143, 242, 79), 64)
    c.line(cx - 34 * s, base_y, cx, top_y, 6 * s, (190, 218, 226, 255))
    c.line(cx + 34 * s, base_y, cx, top_y, 6 * s, (190, 218, 226, 255))
    c.line(cx - 54 * s, base_y, cx + 54 * s, base_y, 9 * s, (44, 62, 74, 255))
    for t in [0.25, 0.42, 0.60, 0.76]:
        y = top_y * (1 - t) + base_y * t
        span = 12 * s + 42 * s * t
        c.line(cx - span, y, cx + span, y, 4 * s, (143, 242, 79, 180))
    c.rect(cx - 9 * s, top_y - 4 * s, cx + 9 * s, base_y, (220, 242, 247, 255))
    c.circle(cx, top_y - 10 * s, 10 * s, (255, 202, 82, 255))
    c.glow(cx, top_y - 10 * s, 34 * s, (255, 202, 82), 110)
    add_signal_arcs(c, cx, top_y + 6 * s, s)
    return c


def render_module_icon(kind: str, width: int, height: int) -> Canvas:
    c = Canvas(width, height)
    cx = width / 2
    cy = height / 2
    s = min(width, height) / 96

    accents = {
        "rapid_core": (143, 242, 79),
        "hard_slugs": (255, 202, 82),
        "split_barrel": (64, 217, 255),
        "rail_tips": (224, 240, 255),
        "cryo_rounds": (91, 216, 255),
        "sentry_drone": (163, 135, 255),
        "arc_mortar": (255, 125, 76),
        "chain_spark": (255, 225, 92),
        "phase_beam": (230, 247, 255),
        "plate_wall": (255, 88, 106),
        "operator_pulse": (143, 242, 79),
    }
    accent = accents[kind]

    c.glow(cx, cy, 40 * s, accent, 58)
    c.circle(cx, cy, 35 * s, (4, 8, 12, 190))
    c.circle(cx, cy, 31 * s, (17, 28, 34, 245))
    c.circle(cx, cy, 27 * s, (7, 13, 18, 235))

    if kind == "rapid_core":
        for offset in [-15, 0, 15]:
            c.line(cx - 32 * s, cy + offset * s, cx + 9 * s, cy + offset * 0.45 * s, 5 * s, (143, 242, 79, 170))
        c.circle(cx + 14 * s, cy, 13 * s, (143, 242, 79, 255))
        c.circle(cx + 14 * s, cy, 6 * s, (235, 255, 180, 255))

    elif kind == "hard_slugs":
        c.polygon(
            [
                (cx - 27 * s, cy + 10 * s),
                (cx + 9 * s, cy + 10 * s),
                (cx + 28 * s, cy),
                (cx + 9 * s, cy - 10 * s),
                (cx - 27 * s, cy - 10 * s),
            ],
            (255, 202, 82, 255),
        )
        c.rect(cx - 25 * s, cy - 5 * s, cx + 7 * s, cy + 5 * s, (144, 93, 42, 180))
        c.line(cx - 18 * s, cy - 15 * s, cx - 18 * s, cy + 15 * s, 4 * s, (235, 255, 180, 205))

    elif kind == "split_barrel":
        for x in [-17, 0, 17]:
            c.rect(cx + x * s - 5 * s, cy - 27 * s, cx + x * s + 5 * s, cy + 18 * s, (64, 217, 255, 225))
            c.circle(cx + x * s, cy + 23 * s, 8 * s, (224, 240, 255, 240))
            c.circle(cx + x * s, cy + 23 * s, 4 * s, (7, 13, 18, 235))
        c.line(cx - 25 * s, cy - 19 * s, cx + 25 * s, cy - 19 * s, 6 * s, (35, 74, 92, 255))

    elif kind == "rail_tips":
        c.line(cx - 25 * s, cy - 13 * s, cx + 25 * s, cy - 13 * s, 5 * s, (64, 217, 255, 180))
        c.line(cx - 25 * s, cy + 13 * s, cx + 25 * s, cy + 13 * s, 5 * s, (64, 217, 255, 180))
        c.polygon([(cx - 30 * s, cy), (cx + 18 * s, cy - 8 * s), (cx + 31 * s, cy), (cx + 18 * s, cy + 8 * s)], (224, 240, 255, 255))
        c.glow(cx + 24 * s, cy, 15 * s, (255, 202, 82), 72)

    elif kind == "cryo_rounds":
        for angle in [0, math.pi / 3, math.pi * 2 / 3]:
            dx = math.cos(angle) * 29 * s
            dy = math.sin(angle) * 29 * s
            c.line(cx - dx, cy - dy, cx + dx, cy + dy, 4 * s, (91, 216, 255, 210))
        c.circle(cx, cy, 13 * s, (224, 240, 255, 245))
        c.circle(cx, cy, 7 * s, (91, 216, 255, 230))

    elif kind == "sentry_drone":
        c.ellipse(cx, cy, 17 * s, 12 * s, (163, 135, 255, 255))
        c.rect(cx - 8 * s, cy - 5 * s, cx + 8 * s, cy + 5 * s, (224, 240, 255, 230))
        for x in [-25, 25]:
            c.line(cx + x * s, cy, cx + (x * 0.45) * s, cy, 4 * s, (163, 135, 255, 190))
            c.circle(cx + x * s, cy, 9 * s, (64, 217, 255, 110))
            c.line(cx + (x - 8) * s, cy, cx + (x + 8) * s, cy, 3 * s, (224, 240, 255, 210))
        c.circle(cx, cy - 2 * s, 4 * s, (255, 202, 82, 255))

    elif kind == "arc_mortar":
        for step in range(4):
            angle = math.radians(210 + step * 18)
            c.line(cx - 25 * s + step * 7 * s, cy - 18 * s, cx + math.cos(angle) * 28 * s, cy + math.sin(angle) * 28 * s, 3 * s, (255, 125, 76, 150))
        c.polygon([(cx - 24 * s, cy - 23 * s), (cx - 1 * s, cy - 13 * s), (cx - 15 * s, cy + 8 * s)], (255, 125, 76, 255))
        for angle in [0, 0.9, 1.8, 2.8, 3.8, 4.9]:
            c.line(cx + 15 * s, cy + 9 * s, cx + 15 * s + math.cos(angle) * 18 * s, cy + 9 * s + math.sin(angle) * 18 * s, 4 * s, (255, 202, 82, 225))

    elif kind == "chain_spark":
        points = [
            (cx - 15 * s, cy - 28 * s),
            (cx + 3 * s, cy - 7 * s),
            (cx - 7 * s, cy - 4 * s),
            (cx + 16 * s, cy + 28 * s),
            (cx + 5 * s, cy + 4 * s),
            (cx + 16 * s, cy + 2 * s),
        ]
        c.polygon(points, (255, 225, 92, 255))
        for x, y in [(cx - 24 * s, cy - 18 * s), (cx + 26 * s, cy + 18 * s), (cx + 26 * s, cy - 18 * s)]:
            c.circle(x, y, 5 * s, (143, 242, 79, 230))
            c.line(cx, cy, x, y, 3 * s, (255, 225, 92, 110))

    elif kind == "phase_beam":
        c.polygon([(cx - 15 * s, cy - 23 * s), (cx + 17 * s, cy), (cx - 15 * s, cy + 23 * s)], (224, 240, 255, 245))
        c.line(cx - 31 * s, cy, cx - 15 * s, cy, 6 * s, (64, 217, 255, 210))
        c.line(cx + 12 * s, cy, cx + 33 * s, cy + 11 * s, 5 * s, (143, 242, 79, 190))
        c.line(cx + 12 * s, cy, cx + 33 * s, cy, 5 * s, (255, 202, 82, 210))
        c.line(cx + 12 * s, cy, cx + 33 * s, cy - 11 * s, 5 * s, (255, 88, 106, 180))

    elif kind == "plate_wall":
        c.polygon(
            [
                (cx - 25 * s, cy - 27 * s),
                (cx + 25 * s, cy - 27 * s),
                (cx + 20 * s, cy + 17 * s),
                (cx, cy + 31 * s),
                (cx - 20 * s, cy + 17 * s),
            ],
            (255, 88, 106, 235),
        )
        c.polygon(
            [
                (cx - 15 * s, cy - 17 * s),
                (cx + 15 * s, cy - 17 * s),
                (cx + 12 * s, cy + 10 * s),
                (cx, cy + 18 * s),
                (cx - 12 * s, cy + 10 * s),
            ],
            (42, 63, 76, 255),
        )
        c.line(cx - 20 * s, cy - 1 * s, cx + 20 * s, cy - 1 * s, 5 * s, (224, 240, 255, 170))

    elif kind == "operator_pulse":
        c.rect(cx - 4 * s, cy - 23 * s, cx + 4 * s, cy + 20 * s, (224, 240, 255, 255))
        c.circle(cx, cy - 24 * s, 10 * s, (255, 202, 82, 255))
        c.circle(cx, cy + 22 * s, 7 * s, (255, 202, 82, 255))
        add_signal_arcs(c, cx, cy + 8 * s, s * 0.58)
        c.glow(cx, cy + 10 * s, 24 * s, (143, 242, 79), 100)

    return c


def write_imageset(name: str, render, sizes: list[tuple[str, int, int]]) -> None:
    folder = ASSET_DIR / f"{name}.imageset"
    mkdir(folder)
    images = []
    for scale, width, height in sizes:
        filename = f"{name.lower()}@{scale}.png"
        render(width, height).save(folder / filename)
        images.append({"idiom": "universal", "filename": filename, "scale": scale})
    write_json(folder / "Contents.json", {"images": images, "info": INFO})


def write_single_imageset(name: str, canvas: Canvas) -> None:
    folder = ASSET_DIR / f"{name}.imageset"
    mkdir(folder)
    filename = f"{name.lower()}.png"
    canvas.save(folder / filename)
    write_json(folder / "Contents.json", {"images": [{"idiom": "universal", "filename": filename, "scale": "1x"}], "info": INFO})


def generate_art() -> None:
    mkdir(ASSET_DIR)
    write_json(ASSET_DIR / "Contents.json", {"info": INFO})

    icon_entries = [
        ("iphone", "20x20", "2x", 40),
        ("iphone", "20x20", "3x", 60),
        ("iphone", "29x29", "2x", 58),
        ("iphone", "29x29", "3x", 87),
        ("iphone", "40x40", "2x", 80),
        ("iphone", "40x40", "3x", 120),
        ("iphone", "60x60", "2x", 120),
        ("iphone", "60x60", "3x", 180),
        ("ipad", "20x20", "1x", 20),
        ("ipad", "20x20", "2x", 40),
        ("ipad", "29x29", "1x", 29),
        ("ipad", "29x29", "2x", 58),
        ("ipad", "40x40", "1x", 40),
        ("ipad", "40x40", "2x", 80),
        ("ipad", "76x76", "1x", 76),
        ("ipad", "76x76", "2x", 152),
        ("ipad", "83.5x83.5", "2x", 167),
        ("ios-marketing", "1024x1024", "1x", 1024),
    ]
    appicon = ASSET_DIR / "AppIcon.appiconset"
    mkdir(appicon)
    appicon_images = []
    for idiom, point_size, scale, pixel_size in icon_entries:
        filename = f"appicon-{idiom}-{point_size.replace('.', '_')}@{scale}.png"
        render_icon(pixel_size).save_rgb(appicon / filename)
        appicon_images.append({"idiom": idiom, "size": point_size, "scale": scale, "filename": filename})
    write_json(appicon / "Contents.json", {"images": appicon_images, "info": INFO})

    write_imageset("Commander", render_commander, [("1x", 96, 128), ("2x", 192, 256), ("3x", 288, 384)])
    write_imageset("Walker", render_walker, [("1x", 96, 96), ("2x", 192, 192), ("3x", 288, 288)])
    write_imageset("Skitter", render_skitter, [("1x", 96, 96), ("2x", 192, 192), ("3x", 288, 288)])
    write_imageset("Brute", render_brute, [("1x", 112, 112), ("2x", 224, 224), ("3x", 336, 336)])
    write_imageset("Bulwark", render_bulwark, [("1x", 120, 120), ("2x", 240, 240), ("3x", 360, 360)])
    write_imageset("Wisp", render_wisp, [("1x", 104, 104), ("2x", 208, 208), ("3x", 312, 312)])
    write_imageset("Boss", render_boss, [("1x", 160, 160), ("2x", 320, 320), ("3x", 480, 480)])
    write_imageset("RelayTower", render_relay_tower, [("1x", 180, 280), ("2x", 360, 560), ("3x", 540, 840)])
    write_imageset("SignalCore", render_signal_core, [("1x", 72, 72), ("2x", 144, 144), ("3x", 216, 216)])
    module_icons = [
        ("IconRapidCore", "rapid_core"),
        ("IconHardSlugs", "hard_slugs"),
        ("IconSplitBarrel", "split_barrel"),
        ("IconRailTips", "rail_tips"),
        ("IconCryoRounds", "cryo_rounds"),
        ("IconSentryDrone", "sentry_drone"),
        ("IconArcMortar", "arc_mortar"),
        ("IconChainSpark", "chain_spark"),
        ("IconPhaseBeam", "phase_beam"),
        ("IconPlateWall", "plate_wall"),
        ("IconOperatorPulse", "operator_pulse"),
    ]
    for name, kind in module_icons:
        write_imageset(name, lambda width, height, icon_kind=kind: render_module_icon(icon_kind, width, height), [("1x", 64, 64), ("2x", 128, 128), ("3x", 192, 192)])
    write_single_imageset("Backdrop", render_backdrop(768, 1536))
    hub_icons = [
        ("HubShop", "shop"),
        ("HubWarden", "warden"),
        ("HubCore", "core"),
        ("HubBattle", "battle"),
        ("HubBase", "base"),
        ("HubLegion", "legion"),
        ("HubField", "field"),
    ]
    for name, kind in hub_icons:
        write_imageset(name, lambda width, height, icon_kind=kind: render_hub_icon(icon_kind, width, height), [("1x", 64, 64), ("2x", 128, 128), ("3x", 192, 192)])


def envelope(t: float, duration: float, attack: float = 0.01, release: float = 0.05) -> float:
    if t < attack:
        return t / max(0.0001, attack)
    if t > duration - release:
        return max(0, (duration - t) / max(0.0001, release))
    return 1


def write_wav(name: str, duration: float, synth, sample_rate: int = 44100) -> None:
    mkdir(AUDIO_DIR)
    frames = bytearray()
    peak = 0.0001
    samples: list[float] = []
    total = int(duration * sample_rate)
    for index in range(total):
        t = index / sample_rate
        sample = clamp(synth(t, duration), -1, 1)
        samples.append(sample)
        peak = max(peak, abs(sample))

    gain = min(0.92 / peak, 1.0)
    for sample in samples:
        frames.extend(struct.pack("<h", int(clamp(sample * gain, -1, 1) * 32767)))

    with wave.open(str(AUDIO_DIR / name), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(sample_rate)
        wav.writeframes(frames)


def sine(freq: float, t: float) -> float:
    return math.sin(2 * math.pi * freq * t)


def generate_audio() -> None:
    noise_rng = random.Random(421)

    write_wav(
        "ambient_static.wav",
        6.0,
        lambda t, d: (
            0.16 * sine(58, t)
            + 0.06 * sine(117, t + 0.02)
            + 0.035 * sine(231 + 18 * sine(0.09, t), t)
            + 0.05 * noise_rng.uniform(-1, 1)
        )
        * (0.75 + 0.25 * sine(0.18, t)),
    )
    write_wav(
        "shoot.wav",
        0.14,
        lambda t, d: envelope(t, d, 0.002, 0.08)
        * (0.52 * sine(1180 - 670 * t / d, t) + 0.18 * noise_rng.uniform(-1, 1)),
    )
    write_wav(
        "enemy_hit.wav",
        0.11,
        lambda t, d: envelope(t, d, 0.001, 0.07)
        * (0.36 * sine(240, t) + 0.28 * sine(520, t) + 0.22 * noise_rng.uniform(-1, 1)),
    )
    write_wav(
        "enemy_down.wav",
        0.34,
        lambda t, d: envelope(t, d, 0.006, 0.17)
        * (0.48 * sine(160 - 95 * t / d, t) + 0.25 * noise_rng.uniform(-1, 1)),
    )
    write_wav(
        "core_pickup.wav",
        0.28,
        lambda t, d: envelope(t, d, 0.004, 0.11)
        * (0.42 * sine(880 + 620 * t / d, t) + 0.16 * sine(1760 + 240 * t / d, t)),
    )
    write_wav(
        "level_up.wav",
        0.78,
        lambda t, d: envelope(t, d, 0.01, 0.20)
        * (
            0.30 * sine([523.25, 659.25, 783.99][min(2, int(t / 0.22))], t)
            + 0.12 * sine(1567.98, t)
            + 0.08 * noise_rng.uniform(-1, 1)
        ),
    )
    write_wav(
        "breach.wav",
        0.48,
        lambda t, d: envelope(t, d, 0.002, 0.26)
        * (0.62 * sine(92 - 38 * t / d, t) + 0.34 * noise_rng.uniform(-1, 1)),
    )
    write_wav(
        "boss_warning.wav",
        1.05,
        lambda t, d: envelope(t, d, 0.006, 0.26)
        * (
            0.26 * sine(138 + 20 * sine(5.0, t), t)
            + 0.22 * sine(276 + 34 * sine(3.2, t), t)
            + 0.18 * sine(740 + 240 * min(1, t / d), t)
            + 0.12 * noise_rng.uniform(-1, 1)
        )
        * (0.55 + 0.45 * max(0, sine(5.4, t))),
    )
    write_wav(
        "boss_spawn.wav",
        0.88,
        lambda t, d: envelope(t, d, 0.002, 0.34)
        * (
            0.46 * sine(112 - 72 * min(1, t / d), t)
            + 0.24 * sine(224 - 118 * min(1, t / d), t)
            + 0.20 * sine(640 + 80 * sine(9.0, t), t)
            + 0.26 * noise_rng.uniform(-1, 1)
        ),
    )
    write_wav(
        "boss_down.wav",
        1.16,
        lambda t, d: envelope(t, d, 0.01, 0.38)
        * (
            0.28 * sine([392.0, 329.63, 261.63, 196.0][min(3, int(t / 0.24))], t)
            + 0.18 * sine([783.99, 659.25, 523.25, 392.0][min(3, int(t / 0.24))], t)
            + 0.16 * sine(92 - 34 * min(1, t / d), t)
            + 0.08 * noise_rng.uniform(-1, 1)
        ),
    )
    write_wav(
        "deploy.wav",
        0.62,
        lambda t, d: envelope(t, d, 0.01, 0.18)
        * (0.36 * sine(220 + 180 * t / d, t) + 0.22 * sine(440 + 260 * t / d, t)),
    )
    write_wav(
        "victory.wav",
        1.45,
        lambda t, d: envelope(t, d, 0.02, 0.28)
        * (
            0.25 * sine([523.25, 659.25, 783.99, 1046.5][min(3, int(t / 0.32))], t)
            + 0.16 * sine([783.99, 1046.5, 1318.5, 1567.98][min(3, int(t / 0.32))], t)
        ),
    )


def main() -> None:
    generate_art()
    generate_audio()
    print(f"Generated art in {ASSET_DIR}")
    print(f"Generated audio in {AUDIO_DIR}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Generates Tideweave's modernized 45° pixel-art textures (albedo, tangent-space
normal maps, emissive maps) and Spine 4.2 pixel-art combat rigs (.json, .atlas, .png).

Pure Python 3 stdlib (zlib + struct) — deterministic, zero external dependencies.
"""

from __future__ import annotations
import json
import math
import os
import random
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
SPINE_DIR = os.path.join(ASSETS, "spine")


# --- Minimal RGBA PNG writer -------------------------------------------------

def write_png(path: str, w: int, h: int, pixels: bytearray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def hex_rgb(value: int, a: int = 255) -> tuple[int, int, int, int]:
    return ((value >> 16) & 255, (value >> 8) & 255, value & 255, a)


def lerp_c(c1: tuple[int, int, int, int], c2: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        int(c1[3] + (c2[3] - c1[3]) * t),
    )


class Canvas:
    def __init__(self, w: int, h: int, fill=(0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.px = bytearray(w * h * 4)
        self.height = [0.0] * (w * h)
        if fill != (0, 0, 0, 0):
            for y in range(h):
                for x in range(w):
                    self.put(x, y, fill)

    def put(self, x: int, y: int, col: tuple[int, int, int, int], elev: float | None = None) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            a = col[3]
            if a == 0:
                return
            i = (y * self.w + x) * 4
            if a == 255 or self.px[i + 3] == 0:
                self.px[i : i + 4] = bytes(col)
            else:
                fa = a / 255.0
                self.px[i] = int(col[0] * fa + self.px[i] * (1 - fa))
                self.px[i + 1] = int(col[1] * fa + self.px[i + 1] * (1 - fa))
                self.px[i + 2] = int(col[2] * fa + self.px[i + 2] * (1 - fa))
                self.px[i + 3] = min(255, int(a + self.px[i + 3] * (1 - fa)))
            if elev is not None:
                self.height[y * self.w + x] = elev

    def get_a(self, x: int, y: int) -> int:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[(y * self.w + x) * 4 + 3]
        return 0

    def rect(self, x0: int, y0: int, x1: int, y1: int, col, elev: float | None = None) -> None:
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.put(x, y, col, elev)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col, elev: float | None = None) -> None:
        x0, x1 = int(cx - rx - 1), int(cx + rx + 2)
        y0, y1 = int(cy - ry - 1), int(cy + ry + 2)
        for y in range(y0, y1):
            for x in range(x0, x1):
                dx = (x + 0.5 - cx) / max(rx, 0.01)
                dy = (y + 0.5 - cy) / max(ry, 0.01)
                d2 = dx * dx + dy * dy
                if d2 <= 1.0:
                    e = elev + (1.0 - d2) * 0.45 if elev is not None else None
                    self.put(x, y, col, e)

    def line(self, x0: int, y0: int, x1: int, y1: int, col, thickness: int = 1, elev: float | None = None) -> None:
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for s in range(steps + 1):
            t = s / steps
            px = int(round(x0 + (x1 - x0) * t))
            py = int(round(y0 + (y1 - y0) * t))
            if thickness <= 1:
                self.put(px, py, col, elev)
            else:
                r = thickness // 2
                for oy in range(-r, r + 1):
                    for ox in range(-r, r + 1):
                        if ox * ox + oy * oy <= r * r + 0.5:
                            self.put(px + ox, py + oy, col, elev)

    def outline(self, col=(26, 22, 42, 255)) -> None:
        to_draw = []
        for y in range(self.h):
            for x in range(self.w):
                if self.get_a(x, y) == 0:
                    if any(self.get_a(x + dx, y + dy) > 200 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                        to_draw.append((x, y))
        for x, y in to_draw:
            self.put(x, y, col, 0.1)

    def blit(self, other: "Canvas", ox: int, oy: int) -> None:
        for y in range(other.h):
            for x in range(other.w):
                i = (y * other.w + x) * 4
                a = other.px[i + 3]
                if a > 0:
                    col = (other.px[i], other.px[i + 1], other.px[i + 2], a)
                    self.put(ox + x, oy + y, col, other.height[y * other.w + x])

    def save(self, path: str) -> None:
        write_png(path, self.w, self.h, self.px)

    def save_normal(self, path: str, strength: float = 2.6, wrap: bool = False) -> None:
        out = bytearray(self.w * self.h * 4)
        for y in range(self.h):
            for x in range(self.w):
                def sample(sx: int, sy: int) -> float:
                    if wrap:
                        sx %= self.w
                        sy %= self.h
                    else:
                        sx = max(0, min(self.w - 1, sx))
                        sy = max(0, min(self.h - 1, sy))
                    return self.height[sy * self.w + sx]
                hl = sample(x - 1, y)
                hr = sample(x + 1, y)
                hu = sample(x, y - 1)
                hd = sample(x, y + 1)
                nx = (hl - hr) * strength
                ny = (hd - hu) * strength
                nz = 1.0
                inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
                i = (y * self.w + x) * 4
                out[i] = int(max(0, min(255, (nx * inv * 0.5 + 0.5) * 255)))
                out[i + 1] = int(max(0, min(255, (ny * inv * 0.5 + 0.5) * 255)))
                out[i + 2] = int(max(0, min(255, (nz * inv * 0.5 + 0.5) * 255)))
                out[i + 3] = 255
        write_png(path, self.w, self.h, out)


# --- 1. Environment Tilesets (Albedo + Tangent-Space Normal + Emissive) ------

def build_tiles() -> None:
    rng = random.Random(2026)

    # 1a. Kora-Tali Coral Sand (64x64 seamless)
    sand = Canvas(64, 64)
    c_base = [hex_rgb(0xF3DFB4), hex_rgb(0xE9CE99), hex_rgb(0xDEC086), hex_rgb(0xFAECD0)]
    for y in range(64):
        for x in range(64):
            wave = math.sin((x * 0.2 + math.sin(y * 0.19) * 1.4)) * 0.5 + 0.5
            grain = rng.uniform(-0.18, 0.18)
            h = wave * 0.55 + grain * 0.45
            idx = 3 if h > 0.62 else (0 if h > 0.36 else (1 if h > 0.16 else 2))
            # Subtle pixel dithering on wave crests
            if (x + y) % 2 == 0 and 0.52 < h < 0.65:
                idx = 3
            sand.put(x, y, c_base[idx], h)
    # Tiny coral shells & smooth pebbles
    for _ in range(18):
        sx, sy = rng.randrange(64), rng.randrange(64)
        sc = rng.choice([hex_rgb(0xFFF6E6), hex_rgb(0xF09C8B), hex_rgb(0xC99F6E)])
        sand.put(sx, sy, sc, 0.85)
        sand.put((sx + 1) % 64, sy, lerp_c(sc, hex_rgb(0xB89162), 0.4), 0.72)
    sand.save(os.path.join(ASSETS, "coral_sand.png"))
    sand.save_normal(os.path.join(ASSETS, "coral_sand_normal.png"), strength=1.8, wrap=True)

    # 1b. Kora-Tali Tropical Turf (64x64 seamless — Ghibli lush emerald + blossoms)
    grass = Canvas(64, 64)
    g_pal = [hex_rgb(0x3B7D54), hex_rgb(0x4E9958), hex_rgb(0x69B45C), hex_rgb(0x88CC64), hex_rgb(0x2D6448)]
    for y in range(64):
        for x in range(64):
            patch = math.sin(x * 0.196 + math.cos(y * 0.196)) * 0.5 + math.cos((x - y) * 0.098) * 0.5
            h = 0.4 + patch * 0.22 + rng.uniform(-0.12, 0.12)
            col = g_pal[2] if h > 0.52 else (g_pal[1] if h > 0.32 else g_pal[0])
            grass.put(x, y, col, h)
    # Hand-placed tufted grass blades
    for _ in range(95):
        bx, by = rng.randrange(64), rng.randrange(64)
        grass.put(bx, by, g_pal[4], 0.25)
        grass.put(bx, (by - 1) % 64, g_pal[2], 0.72)
        grass.put((bx + rng.choice((-1, 1))) % 64, (by - 2) % 64, g_pal[3], 0.92)
    # Tiny tropical white & hibiscus wildflowers
    for _ in range(10):
        fx, fy = rng.randrange(64), rng.randrange(64)
        fc = rng.choice([hex_rgb(0xFFF4CE), hex_rgb(0xFF7B73), hex_rgb(0xFFD25A)])
        grass.put(fx, fy, fc, 1.0)
        grass.put((fx + 1) % 64, fy, lerp_c(fc, hex_rgb(0xFFFFFF), 0.35), 0.95)
    grass.save(os.path.join(ASSETS, "tropical_grass.png"))
    grass.save_normal(os.path.join(ASSETS, "tropical_grass_normal.png"), strength=2.2, wrap=True)

    # 1c. Sun-Warmed Bamboo / Teak Dock Planks (64x64 seamless)
    plank = Canvas(64, 64)
    w_pal = [hex_rgb(0x8A5D3B), hex_rgb(0xA47148), hex_rgb(0xBD8A58), hex_rgb(0xD3A56E), hex_rgb(0x5B3B27)]
    for y in range(64):
        row = y // 8
        edge = y % 8
        seam_x = (row * 23 + 11) % 64
        for x in range(64):
            if edge == 0 or x == seam_x:
                plank.put(x, y, w_pal[4], 0.05)
            else:
                grain = math.sin(x * 0.35 + row * 1.9) * 0.2 + rng.uniform(-0.1, 0.1)
                bevel = 0.85 if edge == 1 else (0.45 if edge == 7 else 0.72)
                c = w_pal[3] if edge == 1 and grain > -0.05 else (w_pal[2] if grain > 0.02 else w_pal[1])
                if edge == 7:
                    c = w_pal[0]
                plank.put(x, y, c, bevel + grain * 0.18)
        # Rattan lashings / peg dots near board joints
        for px in ((seam_x + 2) % 64, (seam_x - 2) % 64):
            plank.put(px, row * 8 + 4, hex_rgb(0x472D1E), 0.95)
    plank.save(os.path.join(ASSETS, "bamboo_plank.png"))
    plank.save_normal(os.path.join(ASSETS, "bamboo_plank_normal.png"), strength=3.0, wrap=True)

    # 1d. Nipa Palm Thatch Roof (64x64 seamless)
    thatch = Canvas(64, 64)
    t_pal = [hex_rgb(0x7D5734), hex_rgb(0x9E7242), hex_rgb(0xBE8E52), hex_rgb(0xD9AE68), hex_rgb(0x5A3D26)]
    for y in range(64):
        tier = y // 12
        ty = y % 12
        for x in range(64):
            rib = (x + tier * 3) % 4
            fray = 1 if (x * 7 + tier * 13) % 5 == 0 else 0
            if ty == 11 and fray == 0:
                thatch.put(x, y, t_pal[4], 0.1)
            else:
                h = 0.35 + (1.0 - ty / 12.0) * 0.45 + (0.18 if rib == 1 else -0.08 if rib == 0 else 0.05)
                col = t_pal[3] if h > 0.82 else (t_pal[2] if h > 0.62 else (t_pal[1] if h > 0.42 else t_pal[0]))
                thatch.put(x, y, col, h)
    thatch.save(os.path.join(ASSETS, "nipa_thatch.png"))
    thatch.save_normal(os.path.join(ASSETS, "nipa_thatch_normal.png"), strength=3.2, wrap=True)

    # 1e. Woven Sawali Bamboo Wall + Glowing Window (64x64 + emissive)
    bwall = Canvas(64, 64)
    bwall_em = Canvas(64, 64, fill=(0, 0, 0, 255))
    for y in range(64):
        for x in range(64):
            # Vertical timber posts at edges and center
            if x < 5 or x >= 59 or 30 <= x < 34:
                shade = hex_rgb(0x6D452B) if (x % 5 in (0, 4)) else hex_rgb(0x8C5C39)
                bwall.put(x, y, shade, 0.9)
            elif y < 5 or y >= 59:
                bwall.put(x, y, hex_rgb(0x7A4F31), 0.85)
            else:
                weave = ((x // 4) + (y // 4)) % 2
                inner_x, inner_y = x % 4, y % 4
                if weave == 0:
                    col = hex_rgb(0xD9BC84) if inner_y in (1, 2) else hex_rgb(0xB9965E)
                    h = 0.65 if inner_y in (1, 2) else 0.42
                else:
                    col = hex_rgb(0xC9A76E) if inner_x in (1, 2) else hex_rgb(0xA6824C)
                    h = 0.58 if inner_x in (1, 2) else 0.36
                bwall.put(x, y, col, h)
    # Two warm shuttered windows
    for wx in (10, 39):
        bwall.rect(wx - 1, 16, wx + 16, 40, hex_rgb(0x573724), 0.95)
        for wy in range(18, 38):
            for px in range(wx + 1, wx + 14):
                glow_t = 1.0 - abs(px - (wx + 7.5)) / 9.0
                c = lerp_c(hex_rgb(0xE89238), hex_rgb(0xFFE58F), glow_t * 0.85)
                if wy == 27 or px == wx + 7:
                    bwall.put(px, wy, hex_rgb(0x5E3C26), 0.92)
                else:
                    bwall.put(px, wy, c, 0.3)
                    bwall_em.put(px, wy, lerp_c(hex_rgb(0xF59D3D), hex_rgb(0xFFF0A6), glow_t))
        # Raised bamboo sill
        bwall.rect(wx - 2, 39, wx + 17, 43, hex_rgb(0x9E6C42), 1.0)
    bwall.save(os.path.join(ASSETS, "bamboo_wall.png"))
    bwall.save_normal(os.path.join(ASSETS, "bamboo_wall_normal.png"), strength=2.8, wrap=False)
    bwall_em.save(os.path.join(ASSETS, "bamboo_wall_emissive.png"))

    # 1f. Solis-Vela Mediterranean Mosaic Limestone Plaza (64x64 seamless)
    plaza = Canvas(64, 64)
    p_light = hex_rgb(0xF2E7D2)
    p_mid = hex_rgb(0xE3D3B7)
    p_warm = hex_rgb(0xD8A377)
    p_cobalt = hex_rgb(0x3B72A8)
    p_grout = hex_rgb(0x9A8B76)
    for y in range(64):
        for x in range(64):
            tx, ty = x % 16, y % 16
            if tx == 0 or ty == 0:
                plaza.put(x, y, p_grout, 0.12)
            else:
                cx, cy = abs(x - 32), abs(y - 32)
                diamond = cx + cy
                bevel = 0.85 if (tx == 1 or ty == 1) else (0.55 if (tx == 15 or ty == 15) else 0.72)
                if 10 <= diamond <= 15:
                    col = p_cobalt if (x + y) % 2 == 0 else lerp_c(p_cobalt, hex_rgb(0x5B94C7), 0.45)
                elif diamond < 10:
                    col = p_warm if (cx % 4 == 0 or cy % 4 == 0) else hex_rgb(0xECC38E)
                else:
                    col = p_light if ((x // 16 + y // 16) % 2 == 0) else p_mid
                    if rng.random() < 0.08:
                        col = lerp_c(col, p_grout, 0.25)
                plaza.put(x, y, col, bevel + rng.uniform(-0.05, 0.05))
    plaza.save(os.path.join(ASSETS, "limestone_plaza.png"))
    plaza.save_normal(os.path.join(ASSETS, "limestone_plaza_normal.png"), strength=2.4, wrap=True)

    # 1g. Solis-Vela Whitewashed Limestone Wall + Cobalt Shutters (64x64 + emissive)
    swall = Canvas(64, 64)
    swall_em = Canvas(64, 64, fill=(0, 0, 0, 255))
    for y in range(64):
        for x in range(64):
            stucco = math.sin(x * 0.25 + y * 0.17) * 0.08 + rng.uniform(-0.06, 0.06)
            base = hex_rgb(0xF7F1E3) if y < 48 else hex_rgb(0xE8D8BC)
            if y >= 50 and ((y % 7 == 0) or ((x + (y // 7) * 7) % 14 == 0)):
                swall.put(x, y, hex_rgb(0xB9A58C), 0.25)
            else:
                c = lerp_c(base, hex_rgb(0xDFCFBA), max(0.0, -stucco * 4.0))
                swall.put(x, y, c, 0.68 + stucco)
    # Arched window with cobalt shutters & warm glow
    for wx in (11, 39):
        swall.rect(wx - 4, 16, wx, 40, hex_rgb(0x2D6499), 0.92)
        swall.rect(wx + 14, 16, wx + 18, 40, hex_rgb(0x2D6499), 0.92)
        for sy in range(18, 39, 3):
            swall.rect(wx - 3, sy, wx - 1, sy + 1, hex_rgb(0x4C88BE), 1.0)
            swall.rect(wx + 15, sy, wx + 17, sy + 1, hex_rgb(0x4C88BE), 1.0)
        for wy in range(15, 40):
            for px in range(wx, wx + 14):
                dx = (px - (wx + 6.5)) / 7.0
                dy = (wy - 21.0) / 6.5
                if wy >= 21 or dx * dx + dy * dy <= 1.0:
                    glow = 1.0 - abs(px - (wx + 6.5)) / 9.0
                    swall.put(px, wy, lerp_c(hex_rgb(0xF5B14B), hex_rgb(0xFFF3B8), glow), 0.22)
                    swall_em.put(px, wy, lerp_c(hex_rgb(0xFAAC40), hex_rgb(0xFFF0A8), glow))
        swall.rect(wx - 2, 40, wx + 16, 43, hex_rgb(0xD8764B), 0.98)
    swall.save(os.path.join(ASSETS, "whitewash_wall.png"))
    swall.save_normal(os.path.join(ASSETS, "whitewash_wall_normal.png"), strength=2.6, wrap=False)
    swall_em.save(os.path.join(ASSETS, "whitewash_wall_emissive.png"))

    # 1h. Solis-Vela Terracotta Barrel-Tile Roof (64x64 seamless)
    terra = Canvas(64, 64)
    for y in range(64):
        row = y // 10
        ry = y % 10
        for x in range(64):
            cx = (x + (row % 2) * 4) % 8
            arch = math.sin((cx / 8.0) * math.pi)
            if ry == 9:
                terra.put(x, y, hex_rgb(0x7B3220), 0.12)
            else:
                h = 0.25 + arch * 0.65 - (ry / 10.0) * 0.15
                col = lerp_c(hex_rgb(0xA4452B), hex_rgb(0xE88250), h)
                if ry == 0 and arch > 0.6:
                    col = hex_rgb(0xF5A46E)
                terra.put(x, y, col, h)
    terra.save(os.path.join(ASSETS, "terracotta_roof.png"))
    terra.save_normal(os.path.join(ASSETS, "terracotta_roof_normal.png"), strength=3.4, wrap=True)


# --- 2. World Props & Flora (Crisp Pixel Art + Normals + Emissive) -----------

def build_props() -> None:
    rng = random.Random(77)

    # 2a. Giant Banyan Tree (64x72)
    banyan = Canvas(64, 72)
    # Braided roots & gnarled trunk
    banyan.rect(25, 34, 39, 66, hex_rgb(0x6D4832), 0.6)
    banyan.rect(28, 34, 35, 65, hex_rgb(0x885C3F), 0.85)
    for rx, rdx in ((24, -10), (28, -5), (36, 5), (40, 10)):
        banyan.line(rx, 46, rx + rdx, 69, hex_rgb(0x784F37), thickness=3, elev=0.8)
        banyan.line(rx + 1, 46, rx + rdx + 1, 68, hex_rgb(0x996B4A), thickness=1, elev=0.95)
    # Hanging aerial roots
    for ax in (14, 19, 44, 50):
        banyan.line(ax, 34, ax + (1 if ax < 32 else -1), 56, hex_rgb(0x8B6042), thickness=1, elev=0.7)
    # Layered Ghibli foliage clusters
    clusters = [
        (32, 30, 25, 16, hex_rgb(0x1E5442), 0.4),
        (18, 28, 15, 12, hex_rgb(0x286B4A), 0.55),
        (46, 28, 15, 12, hex_rgb(0x286B4A), 0.55),
        (32, 22, 22, 14, hex_rgb(0x3B8B52), 0.7),
        (20, 21, 13, 10, hex_rgb(0x52A858), 0.82),
        (43, 21, 13, 10, hex_rgb(0x52A858), 0.82),
        (31, 15, 16, 10, hex_rgb(0x74C462), 0.92),
        (26, 12, 9, 6, hex_rgb(0x9BDF76), 1.0),
        (38, 14, 8, 5, hex_rgb(0x9BDF76), 0.98),
    ]
    for cx, cy, rx, ry, col, ev in clusters:
        banyan.ellipse(cx, cy, rx, ry, col, ev)
    # Pixel leaf highlights
    for _ in range(70):
        lx = int(rng.gauss(32, 13))
        ly = int(rng.gauss(22, 8))
        if banyan.get_a(lx, ly) > 0:
            banyan.put(lx, ly, rng.choice([hex_rgb(0xACE884), hex_rgb(0x215842), hex_rgb(0x5BB35A)]), 0.95)
    banyan.outline(hex_rgb(0x172A2E))
    banyan.save(os.path.join(ASSETS, "banyan_tree.png"))
    banyan.save_normal(os.path.join(ASSETS, "banyan_tree_normal.png"), strength=2.2)

    # 2b. Tropical Palm Tree (56x72)
    palm = Canvas(56, 72)
    prev = (26, 68)
    for i in range(1, 14):
        t = i / 13.0
        nx = int(26 + math.sin(t * 2.1) * 7)
        ny = int(68 - t * 44)
        palm.line(prev[0], prev[1], nx, ny, hex_rgb(0x7C5336), thickness=4, elev=0.65)
        palm.line(prev[0] + 1, prev[1], nx + 1, ny, hex_rgb(0xA4734C), thickness=2, elev=0.88)
        if i % 2 == 0:
            palm.line(nx - 2, ny, nx + 2, ny, hex_rgb(0x573724), thickness=1, elev=0.45)
        prev = (nx, ny)
    tx, ty = prev
    # Coconuts
    for cx, cy in ((tx - 2, ty + 3), (tx + 2, ty + 3), (tx, ty + 5)):
        palm.ellipse(cx, cy, 2.5, 2.5, hex_rgb(0x6C4427), 0.9)
    # Sweeping palm fronds
    for angle, length in ((-2.6, 22), (-2.1, 20), (-1.4, 17), (-0.7, 21), (-0.25, 23), (0.35, 19), (2.75, 19)):
        for s in range(length):
            u = s / length
            fx = int(tx + math.cos(angle) * s)
            fy = int(ty + math.sin(angle) * s * 0.7 + u * u * 11)
            c = hex_rgb(0x8BD262) if u < 0.55 else hex_rgb(0x47964E)
            palm.line(fx, fy, fx, fy + int(3 + (1 - u) * 3), c, thickness=2, elev=0.8 + (1 - u) * 0.2)
    palm.outline(hex_rgb(0x182C2E))
    palm.save(os.path.join(ASSETS, "palm_tree.png"))
    palm.save_normal(os.path.join(ASSETS, "palm_tree_normal.png"), strength=2.2)

    # 2c. Mediterranean Citrus Tree (44x56)
    citrus = Canvas(44, 56)
    # Terracotta planter pot
    citrus.rect(14, 42, 30, 53, hex_rgb(0xC9623B), 0.8)
    citrus.rect(13, 40, 31, 44, hex_rgb(0xE07B4E), 0.95)
    citrus.rect(16, 44, 21, 52, hex_rgb(0xDE7A4E), 0.92)
    citrus.rect(20, 26, 24, 42, hex_rgb(0x6D4933), 0.75)
    citrus.ellipse(22, 20, 15, 14, hex_rgb(0x2E7344), 0.65)
    citrus.ellipse(18, 17, 11, 10, hex_rgb(0x469650), 0.85)
    citrus.ellipse(25, 16, 10, 9, hex_rgb(0x61B057), 0.95)
    for ox, oy, oc in ((14, 18, 0xFFAE2B), (27, 14, 0xFFE047), (21, 24, 0xFF9E22), (29, 22, 0xFFAE2B), (18, 12, 0xFFE047)):
        citrus.ellipse(ox, oy, 2.2, 2.2, hex_rgb(oc), 1.0)
    citrus.outline(hex_rgb(0x23242E))
    citrus.save(os.path.join(ASSETS, "citrus_tree.png"))
    citrus.save_normal(os.path.join(ASSETS, "citrus_tree_normal.png"), strength=2.4)

    # 2d. Hanging Bamboo Reed Lantern (24x44 + emissive)
    lan = Canvas(24, 44)
    lan_em = Canvas(24, 44, fill=(0, 0, 0, 255))
    lan.rect(5, 8, 9, 42, hex_rgb(0x7E5535), 0.8)
    lan.rect(6, 8, 8, 42, hex_rgb(0xA6754B), 0.92)
    lan.rect(7, 8, 19, 11, hex_rgb(0x8A5E3B), 0.85)
    lan.line(16, 11, 16, 16, hex_rgb(0x4E3423), 1, 0.7)
    lan.ellipse(16, 22, 5.5, 6.5, hex_rgb(0xF59F3D), 0.95)
    lan.ellipse(16, 22, 3.8, 5.0, hex_rgb(0xFFE58C), 1.0)
    lan.ellipse(16, 22, 2.0, 3.0, hex_rgb(0xFFFDF0), 1.0)
    lan.rect(12, 15, 20, 17, hex_rgb(0x633E26), 0.95)
    lan.rect(12, 28, 20, 30, hex_rgb(0x633E26), 0.95)
    lan_em.ellipse(16, 22, 5.5, 6.5, hex_rgb(0xFFA842))
    lan_em.ellipse(16, 22, 3.2, 4.2, hex_rgb(0xFFF2B0))
    lan.outline(hex_rgb(0x231A26))
    lan.save(os.path.join(ASSETS, "bamboo_lantern.png"))
    lan.save_normal(os.path.join(ASSETS, "bamboo_lantern_normal.png"), strength=2.2)
    lan_em.save(os.path.join(ASSETS, "bamboo_lantern_emissive.png"))

    # 2e. Kora-Tali Outrigger Paraw Boat (72x44)
    boat = Canvas(72, 44)
    # Outrigger bamboo pontoons
    boat.line(16, 35, 56, 35, hex_rgb(0xB88C54), thickness=3, elev=0.7)
    boat.line(24, 26, 24, 35, hex_rgb(0x8C6038), thickness=2, elev=0.8)
    boat.line(48, 26, 48, 35, hex_rgb(0x8C6038), thickness=2, elev=0.8)
    # Painted hull
    for x in range(8, 64):
        u = (x - 36) / 28.0
        half_h = max(1, int((1.0 - u * u) * 9))
        for y in range(24 - half_h, 24 + half_h):
            col = hex_rgb(0xD9594C) if y < 22 else (hex_rgb(0xF2CF66) if y == 22 else hex_rgb(0x2A7E8C))
            if (x // 4) % 2 == 0 and y == 23:
                col = hex_rgb(0xFFF3D1)
            boat.put(x, y, col, 0.75 + (1.0 - abs(y - 24) / 10.0) * 0.25)
    # Mast & colorful striped sail
    boat.line(35, 22, 35, 3, hex_rgb(0x7B5030), thickness=2, elev=0.9)
    for y in range(5, 20):
        w = int(6 + (y - 5) * 1.1)
        stripe = hex_rgb(0xFFF4DC) if ((y // 3) % 2 == 0) else hex_rgb(0xE8644F)
        for x in range(36, min(62, 36 + w)):
            boat.put(x, y, stripe, 0.85)
    boat.outline(hex_rgb(0x1B2638))
    boat.save(os.path.join(ASSETS, "paraw_boat.png"))
    boat.save_normal(os.path.join(ASSETS, "paraw_boat_normal.png"), strength=2.4)

    # 2f. Tali-Cord Loom (40x40)
    loom = Canvas(40, 40)
    loom.rect(6, 6, 10, 38, hex_rgb(0x855635), 0.9)
    loom.rect(30, 6, 34, 38, hex_rgb(0x855635), 0.9)
    loom.rect(4, 6, 36, 10, hex_rgb(0xA47047), 0.95)
    loom.rect(6, 30, 34, 33, hex_rgb(0x764A2D), 0.85)
    cords = [0xE35B4C, 0x3BA6A8, 0xF2C249, 0xFFF2D6, 0x5677B8, 0xE35B4C, 0x45B075]
    for idx, col_hex in enumerate(cords):
        cx = 12 + idx * 3
        loom.line(cx, 10, cx, 30, hex_rgb(col_hex), 1, 0.85)
        for ky in (14 + (idx % 3) * 4, 24 - (idx % 2) * 3):
            loom.rect(cx - 1, ky, cx + 2, ky + 2, hex_rgb(col_hex), 1.0)
    loom.outline(hex_rgb(0x211A28))
    loom.save(os.path.join(ASSETS, "tali_loom.png"))
    loom.save_normal(os.path.join(ASSETS, "tali_loom_normal.png"), strength=2.6)

    # 2g. Solis-Vela Windmill Sails (64x64)
    mill = Canvas(64, 64)
    cx, cy = 32, 32
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        # Spar
        mill.line(cx, cy, cx + dx * 29, cy + dy * 29, hex_rgb(0x7A4F30), thickness=2, elev=0.92)
        # Triangular canvas sail
        px, py = -dy, dx
        for s in range(6, 29):
            w = int(3 + (s - 6) * 0.36)
            for k in range(1, w):
                sx = cx + dx * s + px * k
                sy = cy + dy * s + py * k
                col = hex_rgb(0xFAF2DF) if (s % 5 != 0) else hex_rgb(0xE0CFAF)
                mill.put(sx, sy, col, 0.82)
    mill.ellipse(cx, cy, 4.0, 4.0, hex_rgb(0xC97D45), 1.0)
    mill.outline(hex_rgb(0x2A2330))
    mill.save(os.path.join(ASSETS, "windmill_sail.png"))
    mill.save_normal(os.path.join(ASSETS, "windmill_sail_normal.png"), strength=2.4)

    # 2h. Field Character Sprite Sheets (Koa, Lola Maren, Nerea, Bram — 24x32 each)
    def draw_field_person(path: str, skin: int, hair: int, top: int, accent: int, bottom: int, scarf_or_cape: int | None = None, prop: str = ""):
        c = Canvas(24, 32)
        # Shadow grounding feet
        c.ellipse(12, 29, 6, 2.2, (20, 26, 40, 110), 0.1)
        # Legs
        c.rect(9, 23, 11, 29, hex_rgb(bottom), 0.7)
        c.rect(13, 23, 15, 29, hex_rgb(bottom), 0.7)
        c.rect(9, 27, 11, 29, hex_rgb(skin), 0.72)
        c.rect(13, 27, 15, 29, hex_rgb(skin), 0.72)
        # Torso
        c.rect(8, 14, 16, 23, hex_rgb(top), 0.85)
        c.rect(9, 15, 15, 22, lerp_c(hex_rgb(top), hex_rgb(0xFFFFFF), 0.15), 0.9)
        c.rect(8, 20, 16, 22, hex_rgb(accent), 0.95)
        # Scarf or cape
        if scarf_or_cape:
            c.rect(7, 13, 17, 16, hex_rgb(scarf_or_cape), 0.98)
            c.rect(15, 15, 20, 18, hex_rgb(scarf_or_cape), 0.95)
            c.rect(18, 17, 22, 20, lerp_c(hex_rgb(scarf_or_cape), hex_rgb(0xFFFFFF), 0.18), 0.9)
        # Arms
        c.rect(6, 15, 8, 22, hex_rgb(skin), 0.8)
        c.rect(16, 15, 18, 22, hex_rgb(skin), 0.8)
        # Head
        c.ellipse(12, 9, 4.5, 4.5, hex_rgb(skin), 0.95)
        # Hair
        c.ellipse(12, 6.5, 5.2, 3.6, hex_rgb(hair), 1.0)
        c.rect(7, 6, 9, 11, hex_rgb(hair), 0.95)
        # Eyes
        c.put(10, 9, hex_rgb(0x1E1B2B), 1.0)
        c.put(14, 9, hex_rgb(0x1E1B2B), 1.0)
        c.put(10, 8, hex_rgb(0xFFFFFF), 1.0)
        c.put(14, 8, hex_rgb(0xFFFFFF), 1.0)
        if prop == "spear":
            c.line(18, 28, 21, 5, hex_rgb(0x9E6F45), 1, 0.95)
            c.rect(20, 4, 23, 7, hex_rgb(0xD9A84E), 1.0)
        elif prop == "halberd":
            c.line(18, 29, 20, 3, hex_rgb(0xD8A74A), 1, 0.95)
            c.rect(18, 3, 22, 6, hex_rgb(0xFFE282), 1.0)
        elif prop == "adze":
            c.line(18, 28, 20, 9, hex_rgb(0x7A4B2E), 2, 0.95)
            c.rect(17, 8, 22, 11, hex_rgb(0xB8C7D4), 1.0)
        c.outline(hex_rgb(0x1B1829))
        c.save(path)

    draw_field_person(os.path.join(ASSETS, "field_koa.png"), 0xD99B6C, 0x262030, 0x2F8E99, 0xF2C65E, 0x5B4A3D, 0xE65C4F, "spear")
    draw_field_person(os.path.join(ASSETS, "field_maren.png"), 0xC98D62, 0xE5E0D8, 0x357E80, 0xD94E4E, 0x4A3A3A, 0xD94E4E)
    draw_field_person(os.path.join(ASSETS, "field_nerea.png"), 0xE8B48A, 0x5C3328, 0xF5EFE0, 0x2F6BA8, 0x2F6BA8, 0xD96B43, "halberd")
    draw_field_person(os.path.join(ASSETS, "field_bram.png"), 0xE3B18E, 0x8F4D32, 0x3A6B4C, 0xC99E4E, 0x423834, 0xA83A3A, "adze")


# --- 3. Spine 4.2 Pixel-Art Combat Rigs (.png + .atlas + .json) --------------

def pack_spine_atlas(name: str, parts: dict[str, Canvas]) -> dict[str, tuple[int, int, int, int]]:
    """Packs pixel-art part canvases onto one power-of-two RGBA atlas with Nearest filtering."""
    pad = 2
    # Simple shelf packer
    items = sorted(parts.items(), key=lambda kv: -kv[1].h)
    atlas_w = 256
    x, y, row_h = pad, pad, 0
    placed: dict[str, tuple[int, int, int, int]] = {}
    for pname, canvas in items:
        if x + canvas.w + pad > atlas_w:
            x = pad
            y += row_h + pad
            row_h = 0
        placed[pname] = (x, y, canvas.w, canvas.h)
        x += canvas.w + pad
        row_h = max(row_h, canvas.h)
    atlas_h = 1
    while atlas_h < y + row_h + pad:
        atlas_h *= 2

    sheet = Canvas(atlas_w, atlas_h)
    for pname, (px, py, pw, ph) in placed.items():
        sheet.blit(parts[pname], px, py)

    png_name = f"{name}.png"
    sheet.save(os.path.join(SPINE_DIR, png_name))

    lines = [
        png_name,
        f"size: {atlas_w}, {atlas_h}",
        "filter: Nearest, Nearest",
        "pma: false",
    ]
    for pname, (px, py, pw, ph) in placed.items():
        lines.append(pname)
        lines.append(f"bounds: {px}, {py}, {pw}, {ph}")
    with open(os.path.join(SPINE_DIR, f"{name}.atlas"), "w") as f:
        f.write("\n".join(lines) + "\n")
    return placed


def write_spine_json(name: str, data: dict) -> None:
    os.makedirs(SPINE_DIR, exist_ok=True)
    with open(os.path.join(SPINE_DIR, f"{name}.json"), "w") as f:
        json.dump(data, f, indent=2)


def make_part(w: int, h: int, draw_fn) -> Canvas:
    c = Canvas(w, h)
    draw_fn(c)
    c.outline(hex_rgb(0x1A1829))
    return c


def build_spine_koa() -> None:
    parts = {
        "torso": make_part(20, 24, lambda c: (
            c.rect(3, 3, 17, 21, hex_rgb(0x2D8894)),
            c.rect(5, 4, 15, 19, hex_rgb(0x41A3AD)),
            c.rect(3, 15, 17, 19, hex_rgb(0xF0C258)),  # woven sash
            c.rect(8, 3, 12, 10, hex_rgb(0xE0A070)),   # open collar
        )),
        "head": make_part(22, 22, lambda c: (
            c.ellipse(11, 12, 7.2, 7.0, hex_rgb(0xDD9E6E)),
            c.ellipse(10, 11, 5.5, 5.0, hex_rgb(0xE8AE7F)),
            c.ellipse(11, 7, 8.2, 5.2, hex_rgb(0x282136)),
            c.rect(4, 6, 8, 12, hex_rgb(0x282136)),
            c.line(15, 4, 19, 7, hex_rgb(0x3D324F), 2),  # windswept tuft
            c.rect(13, 11, 15, 14, hex_rgb(0x1D1A2B)),   # eye
            c.put(14, 11, hex_rgb(0xFFFFFF)),
            c.rect(11, 16, 15, 17, hex_rgb(0x9E5942)),   # grin
        )),
        "leg": make_part(10, 18, lambda c: (
            c.rect(2, 2, 8, 10, hex_rgb(0x5C493C)),
            c.rect(3, 10, 7, 16, hex_rgb(0xD99A6A)),
            c.rect(3, 14, 9, 16, hex_rgb(0xC9885A)),
        )),
        "arm": make_part(10, 16, lambda c: (
            c.rect(3, 2, 7, 14, hex_rgb(0xDD9E6E)),
            c.rect(2, 10, 8, 12, hex_rgb(0xF2C257)),  # wrist band
        )),
        "scarf_a": make_part(18, 10, lambda c: (
            c.rect(2, 2, 16, 8, hex_rgb(0xE3564B)),
            c.rect(3, 3, 15, 5, hex_rgb(0xF57966)),
            c.rect(6, 2, 8, 8, hex_rgb(0xF6D365)),
        )),
        "scarf_b": make_part(18, 9, lambda c: (
            c.rect(2, 2, 16, 7, hex_rgb(0xD64940)),
            c.rect(3, 3, 14, 5, hex_rgb(0xF0705E)),
            c.rect(11, 2, 13, 7, hex_rgb(0xF6D365)),
        )),
        "hook_spear": make_part(50, 16, lambda c: (
            c.rect(3, 7, 41, 10, hex_rgb(0x9E6C42)),
            c.rect(4, 7, 40, 8, hex_rgb(0xC4905E)),
            # Curved bronze drift-hook head
            c.rect(39, 4, 47, 11, hex_rgb(0xE6B555)),
            c.rect(42, 2, 46, 5, hex_rgb(0xFFF0A6)),
            c.rect(44, 10, 48, 14, hex_rgb(0xC98C36)),
        )),
        "net": make_part(22, 22, lambda c: (
            [c.line(4 + i * 4, 3, 4 + i * 4, 19, hex_rgb(0xD8C698), 1) for i in range(4)],
            [c.line(3, 4 + i * 4, 19, 4 + i * 4, hex_rgb(0xD8C698), 1) for i in range(4)],
            c.ellipse(4, 18, 2, 2, hex_rgb(0x52B8C4)),
            c.ellipse(18, 18, 2, 2, hex_rgb(0x52B8C4)),
        )),
        "smear": make_part(36, 36, lambda c: (
            c.ellipse(18, 18, 15, 13, (95, 232, 232, 195)),
            c.ellipse(15, 18, 11, 10, (255, 240, 158, 210)),
            c.ellipse(11, 18, 9, 9, (0, 0, 0, 0)),
        )),
    }
    placed = pack_spine_atlas("koa", parts)
    def att(p, x=0, y=0, rot=0):
        return {"x": x, "y": y, "rotation": rot, "width": placed[p][2], "height": placed[p][3]}

    skel = {
        "skeleton": {"spine": "4.2.22", "width": 80, "height": 80},
        "bones": [
            {"name": "root"},
            {"name": "pelvis", "parent": "root", "x": 0, "y": 18},
            {"name": "leg_back", "parent": "pelvis", "x": 4, "y": 0, "rotation": -10},
            {"name": "leg_front", "parent": "pelvis", "x": -4, "y": 0, "rotation": 10},
            {"name": "torso", "parent": "pelvis", "x": 0, "y": 4},
            {"name": "head", "parent": "torso", "x": 1, "y": 19},
            {"name": "scarf_1", "parent": "torso", "x": -6, "y": 16, "rotation": 165},
            {"name": "scarf_2", "parent": "scarf_1", "x": 13, "y": 0, "rotation": 10},
            {"name": "arm_back", "parent": "torso", "x": 7, "y": 14, "rotation": 25},
            {"name": "net_hand", "parent": "arm_back", "x": 4, "y": -9},
            {"name": "arm_front", "parent": "torso", "x": -5, "y": 13, "rotation": -20},
            {"name": "weapon_tip", "parent": "arm_front", "x": 28, "y": -6},
        ],
        "slots": [
            {"name": "scarf_2", "bone": "scarf_2", "attachment": "scarf_b"},
            {"name": "scarf_1", "bone": "scarf_1", "attachment": "scarf_a"},
            {"name": "arm_back", "bone": "arm_back", "attachment": "arm"},
            {"name": "net", "bone": "net_hand", "attachment": "net"},
            {"name": "leg_back", "bone": "leg_back", "attachment": "leg"},
            {"name": "leg_front", "bone": "leg_front", "attachment": "leg"},
            {"name": "torso", "bone": "torso", "attachment": "torso"},
            {"name": "head", "bone": "head", "attachment": "head"},
            {"name": "weapon", "bone": "arm_front", "attachment": "hook_spear"},
            {"name": "arm_front", "bone": "arm_front", "attachment": "arm"},
            {"name": "smear", "bone": "weapon_tip"},
        ],
        "skins": [{"name": "default", "attachments": {
            "scarf_1": {"scarf_a": att("scarf_a", 7, 0)},
            "scarf_2": {"scarf_b": att("scarf_b", 7, 0)},
            "arm_back": {"arm": att("arm", 0, -5)},
            "net": {"net": att("net", 0, -4)},
            "leg_back": {"leg": att("leg", 0, -7)},
            "leg_front": {"leg": att("leg", 0, -7)},
            "torso": {"torso": att("torso", 0, 9)},
            "head": {"head": att("head", 0, 8)},
            "weapon": {"hook_spear": att("hook_spear", 14, -7, -12)},
            "arm_front": {"arm": att("arm", 0, -5)},
            "smear": {"smear": att("smear", 4, 0)},
        }}],
        "events": {"hit": {"int": 1, "string": "koa_hook"}, "link": {"int": 1, "string": "weave"}},
        "animations": {
            "idle": {
                "bones": {
                    "pelvis": {"translate": [{"y": 0}, {"time": 0.45, "y": -2}, {"time": 0.9, "y": 0}]},
                    "torso": {"rotate": [{"value": 0}, {"time": 0.45, "value": -3}, {"time": 0.9, "value": 0}]},
                    "scarf_1": {"rotate": [{"value": 0}, {"time": 0.45, "value": 14}, {"time": 0.9, "value": 0}]},
                    "scarf_2": {"rotate": [{"value": 0}, {"time": 0.45, "value": -22}, {"time": 0.9, "value": 0}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.45, "value": 8}, {"time": 0.9, "value": 0}]},
                }
            },
            "attack": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0, "y": 0}, {"time": 0.16, "x": -8, "y": -3}, {"time": 0.34, "x": 28, "y": 8}, {"time": 0.52, "x": 20, "y": 0}, {"time": 0.8, "x": 0, "y": 0}]},
                    "torso": {"rotate": [{"value": 0}, {"time": 0.16, "value": 16}, {"time": 0.34, "value": -22}, {"time": 0.8, "value": 0}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.16, "value": 55}, {"time": 0.34, "value": -48}, {"time": 0.8, "value": 0}]},
                    "scarf_1": {"rotate": [{"value": 0}, {"time": 0.34, "value": 32}, {"time": 0.8, "value": 0}]},
                },
                "slots": {"smear": {"attachment": [{"time": 0.28, "name": "smear"}, {"time": 0.46, "name": None}]}},
                "events": [{"time": 0.34, "name": "hit"}],
            },
            "weave_link": {
                "bones": {
                    "pelvis": {"translate": [{"y": 0}, {"time": 0.3, "y": 5}, {"time": 0.6, "y": 0}]},
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.3, "value": 72}, {"time": 0.6, "value": 55}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.3, "value": 45}, {"time": 0.6, "value": 30}]},
                    "scarf_1": {"rotate": [{"value": 0}, {"time": 0.3, "value": 28}, {"time": 0.6, "value": 16}]},
                },
                "events": [{"time": 0.3, "name": "link"}],
            },
            "listen": {
                "bones": {
                    "torso": {"rotate": [{"value": 0}, {"time": 0.35, "value": -12}, {"time": 0.7, "value": -10}]},
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.35, "value": 35}, {"time": 0.7, "value": 32}]},
                    "head": {"rotate": [{"value": 0}, {"time": 0.35, "value": 8}, {"time": 0.7, "value": 6}]},
                }
            },
            "hurt": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0}, {"time": 0.12, "x": -10}, {"time": 0.45, "x": 0}]},
                    "torso": {"rotate": [{"value": 0}, {"time": 0.12, "value": 22}, {"time": 0.45, "value": 0}]},
                }
            },
        },
    }
    write_spine_json("koa", skel)


def build_spine_nerea() -> None:
    parts = {
        "torso": make_part(20, 26, lambda c: (
            c.rect(3, 3, 17, 23, hex_rgb(0xF6EFE0)),
            c.rect(5, 4, 15, 21, hex_rgb(0xFFF9EC)),
            c.rect(3, 14, 17, 23, hex_rgb(0x2F6CA8)),  # pleated cobalt skirt/belt
            c.rect(3, 14, 17, 16, hex_rgb(0xE8B954)),  # gold trim
        )),
        "head": make_part(22, 23, lambda c: (
            c.ellipse(11, 13, 7.0, 6.8, hex_rgb(0xEAB78E)),
            c.ellipse(11, 7, 8.2, 5.2, hex_rgb(0x5E3427)),
            c.rect(3, 7, 8, 16, hex_rgb(0x5E3427)),
            c.rect(13, 4, 17, 7, hex_rgb(0xF0C258)),   # bronze hairpin
            c.rect(13, 12, 15, 14, hex_rgb(0x1E1B2B)),
            c.put(14, 12, hex_rgb(0xFFFFFF)),
        )),
        "cape": make_part(18, 28, lambda c: (
            c.rect(3, 2, 15, 25, hex_rgb(0xD96A42)),
            c.rect(5, 3, 13, 23, hex_rgb(0xEC8254)),
            c.rect(3, 22, 15, 25, hex_rgb(0xF0C45A)),
        )),
        "leg": make_part(9, 19, lambda c: (
            c.rect(3, 2, 7, 17, hex_rgb(0xE5B088)),
            c.rect(2, 13, 8, 17, hex_rgb(0x8C5636)),
        )),
        "arm": make_part(9, 17, lambda c: (
            c.rect(3, 2, 7, 15, hex_rgb(0xEAB78E)),
            c.rect(2, 10, 8, 13, hex_rgb(0xF0C45A)),
        )),
        "prism_shield": make_part(20, 22, lambda c: (
            c.ellipse(10, 11, 8, 9, hex_rgb(0xE3B04B)),
            c.ellipse(10, 11, 5.5, 6.5, hex_rgb(0x7FE3FF)),
            c.ellipse(10, 10, 3, 3.5, hex_rgb(0xFFFDF0)),
        )),
        "halberd": make_part(56, 18, lambda c: (
            c.rect(3, 8, 44, 11, hex_rgb(0xC99842)),
            # Tuning-fork resonance head
            c.rect(42, 3, 53, 6, hex_rgb(0xFFE07D)),
            c.rect(42, 12, 53, 15, hex_rgb(0xFFE07D)),
            c.rect(42, 5, 45, 13, hex_rgb(0xE0A842)),
        )),
        "chime_ring": make_part(30, 30, lambda c: (
            c.ellipse(15, 15, 13, 13, (255, 226, 122, 200)),
            c.ellipse(15, 15, 9, 9, (0, 0, 0, 0)),
        )),
    }
    placed = pack_spine_atlas("nerea", parts)
    def att(p, x=0, y=0, rot=0):
        return {"x": x, "y": y, "rotation": rot, "width": placed[p][2], "height": placed[p][3]}

    skel = {
        "skeleton": {"spine": "4.2.22", "width": 84, "height": 84},
        "bones": [
            {"name": "root"},
            {"name": "pelvis", "parent": "root", "x": 0, "y": 19},
            {"name": "leg_back", "parent": "pelvis", "x": 4, "y": 0, "rotation": -6},
            {"name": "leg_front", "parent": "pelvis", "x": -3, "y": 0, "rotation": 6},
            {"name": "torso", "parent": "pelvis", "x": 0, "y": 4},
            {"name": "cape", "parent": "torso", "x": -6, "y": 18, "rotation": -14},
            {"name": "head", "parent": "torso", "x": 1, "y": 21},
            {"name": "arm_back", "parent": "torso", "x": 7, "y": 15, "rotation": 18},
            {"name": "prism_socket", "parent": "arm_back", "x": 6, "y": -5},
            {"name": "arm_front", "parent": "torso", "x": -4, "y": 14, "rotation": -12},
            {"name": "chime_tip", "parent": "arm_front", "x": 34, "y": -4},
        ],
        "slots": [
            {"name": "cape", "bone": "cape", "attachment": "cape"},
            {"name": "arm_back", "bone": "arm_back", "attachment": "arm"},
            {"name": "prism_shield", "bone": "prism_socket", "attachment": "prism_shield"},
            {"name": "leg_back", "bone": "leg_back", "attachment": "leg"},
            {"name": "leg_front", "bone": "leg_front", "attachment": "leg"},
            {"name": "torso", "bone": "torso", "attachment": "torso"},
            {"name": "head", "bone": "head", "attachment": "head"},
            {"name": "halberd", "bone": "arm_front", "attachment": "halberd"},
            {"name": "arm_front", "bone": "arm_front", "attachment": "arm"},
            {"name": "chime_ring", "bone": "chime_tip"},
        ],
        "skins": [{"name": "default", "attachments": {
            "cape": {"cape": att("cape", -3, -10)},
            "arm_back": {"arm": att("arm", 0, -5)},
            "prism_shield": {"prism_shield": att("prism_shield", 0, 0)},
            "leg_back": {"leg": att("leg", 0, -8)},
            "leg_front": {"leg": att("leg", 0, -8)},
            "torso": {"torso": att("torso", 0, 10)},
            "head": {"head": att("head", 0, 9)},
            "halberd": {"halberd": att("halberd", 16, -6, 8)},
            "arm_front": {"arm": att("arm", 0, -5)},
            "chime_ring": {"chime_ring": att("chime_ring", 0, 0)},
        }}],
        "events": {"chime": {"int": 1, "string": "solar_chime"}, "prism": {"int": 1, "string": "sun_prism"}},
        "animations": {
            "idle": {
                "bones": {
                    "pelvis": {"translate": [{"y": 0}, {"time": 0.55, "y": -1.5}, {"time": 1.1, "y": 0}]},
                    "cape": {"rotate": [{"value": 0}, {"time": 0.55, "value": -12}, {"time": 1.1, "value": 0}]},
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.55, "value": 7}, {"time": 1.1, "value": 0}]},
                }
            },
            "chime_strike": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0}, {"time": 0.2, "x": 16}, {"time": 0.5, "x": 18}, {"time": 0.85, "x": 0}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.2, "value": 48}, {"time": 0.42, "value": -38}, {"time": 0.85, "value": 0}]},
                    "cape": {"rotate": [{"value": 0}, {"time": 0.42, "value": -28}, {"time": 0.85, "value": 0}]},
                },
                "slots": {"chime_ring": {"attachment": [{"time": 0.36, "name": "chime_ring"}, {"time": 0.62, "name": None}]}},
                "events": [{"time": 0.4, "name": "chime"}],
            },
            "weave_link": {
                "bones": {
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.3, "value": 64}, {"time": 0.6, "value": 56}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.3, "value": 28}, {"time": 0.6, "value": 24}]},
                },
                "events": [{"time": 0.3, "name": "prism"}],
            },
            "listen": {
                "bones": {
                    "torso": {"rotate": [{"value": 0}, {"time": 0.35, "value": -8}, {"time": 0.7, "value": -8}]},
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.35, "value": 24}, {"time": 0.7, "value": 24}]},
                }
            },
            "hurt": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0}, {"time": 0.14, "x": -9}, {"time": 0.45, "x": 0}]},
                }
            },
        },
    }
    write_spine_json("nerea", skel)


def build_spine_bram() -> None:
    parts = {
        "torso": make_part(26, 28, lambda c: (
            c.rect(3, 3, 23, 25, hex_rgb(0x36664A)),
            c.rect(5, 4, 21, 22, hex_rgb(0x477E5B)),
            c.rect(3, 17, 23, 21, hex_rgb(0x52392B)),
            c.rect(10, 17, 16, 21, hex_rgb(0xD9AC4E)),  # brass buckle
        )),
        "cloak": make_part(24, 30, lambda c: (
            c.rect(3, 2, 21, 28, hex_rgb(0xA63A3A)),
            c.rect(5, 3, 19, 26, hex_rgb(0xBD4B47)),
            # Woven Vinterholm star-current border
            [c.put(5 + i * 3, 23, hex_rgb(0xF6EAD2)) for i in range(5)],
            [c.put(6 + i * 3, 24, hex_rgb(0xF6EAD2)) for i in range(5)],
            [c.put(5 + i * 3, 25, hex_rgb(0xF6EAD2)) for i in range(5)],
        )),
        "head": make_part(22, 24, lambda c: (
            c.ellipse(11, 11, 7.2, 6.8, hex_rgb(0xE0AE88)),
            c.ellipse(11, 6, 8.0, 4.5, hex_rgb(0x8C4B32)),
            # Braided beard
            c.ellipse(11, 17, 6.8, 5.5, hex_rgb(0x9C593D)),
            c.rect(9, 18, 13, 22, hex_rgb(0xD9A94E)),
            c.rect(13, 10, 15, 12, hex_rgb(0x1E1B2B)),
        )),
        "leg": make_part(12, 18, lambda c: (
            c.rect(2, 2, 10, 10, hex_rgb(0x423A36)),
            c.rect(2, 9, 10, 12, hex_rgb(0xDDD0BC)),  # fur trim
            c.rect(2, 12, 11, 16, hex_rgb(0x5C3D2E)),
        )),
        "arm": make_part(12, 18, lambda c: (
            c.rect(2, 2, 10, 16, hex_rgb(0x3D7051)),
            c.rect(2, 12, 10, 16, hex_rgb(0x5C3D2E)),
        )),
        "adze": make_part(42, 22, lambda c: (
            c.rect(3, 9, 36, 13, hex_rgb(0x7D4F30)),
            c.rect(30, 3, 39, 18, hex_rgb(0xB4C5D4)),
            c.rect(34, 4, 39, 17, hex_rgb(0xE6F2FA)),
            c.put(32, 10, hex_rgb(0x69D4F5)),  # rune glow
        )),
        "censer": make_part(16, 20, lambda c: (
            c.line(8, 2, 8, 9, hex_rgb(0x8C96A0), 2),
            c.ellipse(8, 14, 6.0, 4.5, hex_rgb(0xC98D3E)),
            c.ellipse(8, 13, 3.8, 2.5, hex_rgb(0xFF9F38)),
            c.ellipse(8, 13, 2.0, 1.4, hex_rgb(0xFFF3A8)),
        )),
    }
    placed = pack_spine_atlas("bram", parts)
    def att(p, x=0, y=0, rot=0):
        return {"x": x, "y": y, "rotation": rot, "width": placed[p][2], "height": placed[p][3]}

    skel = {
        "skeleton": {"spine": "4.2.22", "width": 90, "height": 90},
        "bones": [
            {"name": "root"},
            {"name": "pelvis", "parent": "root", "x": 0, "y": 18},
            {"name": "leg_back", "parent": "pelvis", "x": 5, "y": 0, "rotation": -5},
            {"name": "leg_front", "parent": "pelvis", "x": -5, "y": 0, "rotation": 5},
            {"name": "torso", "parent": "pelvis", "x": 0, "y": 4},
            {"name": "cloak", "parent": "torso", "x": -7, "y": 20, "rotation": -8},
            {"name": "head", "parent": "torso", "x": 1, "y": 23},
            {"name": "arm_back", "parent": "torso", "x": 9, "y": 17, "rotation": 22},
            {"name": "censer_socket", "parent": "arm_back", "x": 4, "y": -10},
            {"name": "arm_front", "parent": "torso", "x": -6, "y": 16, "rotation": -18},
        ],
        "slots": [
            {"name": "cloak", "bone": "cloak", "attachment": "cloak"},
            {"name": "arm_back", "bone": "arm_back", "attachment": "arm"},
            {"name": "censer", "bone": "censer_socket", "attachment": "censer"},
            {"name": "leg_back", "bone": "leg_back", "attachment": "leg"},
            {"name": "leg_front", "bone": "leg_front", "attachment": "leg"},
            {"name": "torso", "bone": "torso", "attachment": "torso"},
            {"name": "head", "bone": "head", "attachment": "head"},
            {"name": "adze", "bone": "arm_front", "attachment": "adze"},
            {"name": "arm_front", "bone": "arm_front", "attachment": "arm"},
        ],
        "skins": [{"name": "default", "attachments": {
            "cloak": {"cloak": att("cloak", -4, -12)},
            "arm_back": {"arm": att("arm", 0, -6)},
            "censer": {"censer": att("censer", 0, -8)},
            "leg_back": {"leg": att("leg", 0, -7)},
            "leg_front": {"leg": att("leg", 0, -7)},
            "torso": {"torso": att("torso", 0, 11)},
            "head": {"head": att("head", 0, 10)},
            "adze": {"adze": att("adze", 14, -6, 15)},
            "arm_front": {"arm": att("arm", 0, -6)},
        }}],
        "events": {"impact": {"int": 1, "string": "adze_brace"}, "ember": {"int": 1, "string": "hearth_ember"}},
        "animations": {
            "idle": {
                "bones": {
                    "pelvis": {"translate": [{"y": 0}, {"time": 0.65, "y": -1.5}, {"time": 1.3, "y": 0}]},
                    "censer_socket": {"rotate": [{"value": -14}, {"time": 0.65, "value": 16}, {"time": 1.3, "value": -14}]},
                    "cloak": {"rotate": [{"value": 0}, {"time": 0.65, "value": -6}, {"time": 1.3, "value": 0}]},
                }
            },
            "deflect": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0}, {"time": 0.22, "x": 12}, {"time": 0.6, "x": 12}, {"time": 0.9, "x": 0}]},
                    "arm_front": {"rotate": [{"value": 0}, {"time": 0.2, "value": 62}, {"time": 0.38, "value": -28}, {"time": 0.9, "value": 0}]},
                    "censer_socket": {"rotate": [{"value": 0}, {"time": 0.38, "value": 42}, {"time": 0.9, "value": 0}]},
                },
                "events": [{"time": 0.36, "name": "impact"}],
            },
            "weave_link": {
                "bones": {
                    "arm_back": {"rotate": [{"value": 0}, {"time": 0.3, "value": 68}, {"time": 0.6, "value": 60}]},
                    "censer_socket": {"rotate": [{"value": 0}, {"time": 0.3, "value": 48}, {"time": 0.6, "value": -35}]},
                },
                "events": [{"time": 0.3, "name": "ember"}],
            },
            "listen": {
                "bones": {
                    "head": {"rotate": [{"value": 0}, {"time": 0.35, "value": -10}, {"time": 0.7, "value": -10}]},
                }
            },
            "hurt": {
                "bones": {
                    "pelvis": {"translate": [{"x": 0}, {"time": 0.14, "x": -6}, {"time": 0.45, "x": 0}]},
                }
            },
        },
    }
    write_spine_json("bram", skel)


def build_spine_reef_snapper() -> None:
    parts = {
        "shell": make_part(48, 34, lambda c: (
            c.ellipse(24, 18, 20, 13, hex_rgb(0xD95B43)),
            c.ellipse(24, 15, 16, 9, hex_rgb(0xF07D54)),
            c.ellipse(24, 13, 10, 5, hex_rgb(0xF7A86E)),
            c.ellipse(14, 21, 5, 4, hex_rgb(0x3D9E9E)),  # barnacle patch
            c.ellipse(34, 20, 4, 3, hex_rgb(0x3D9E9E)),
        )),
        "coral_crown": make_part(36, 22, lambda c: (
            c.line(18, 19, 18, 5, hex_rgb(0xF26D85), 4),
            c.line(18, 14, 8, 6, hex_rgb(0xFF8FA3), 3),
            c.line(18, 13, 28, 7, hex_rgb(0xFF8FA3), 3),
            c.line(12, 10, 10, 3, hex_rgb(0xFFB3C1), 2),
            c.line(24, 10, 26, 3, hex_rgb(0xFFB3C1), 2),
        )),
        "claw": make_part(28, 22, lambda c: (
            c.ellipse(14, 11, 11, 8, hex_rgb(0xE66447)),
            c.ellipse(12, 9, 7, 5, hex_rgb(0xF59662)),
            c.rect(2, 10, 12, 14, hex_rgb(0x1A1829)),  # pincer notch
        )),
        "eye": make_part(10, 14, lambda c: (
            c.rect(4, 6, 7, 13, hex_rgb(0xD95B43)),
            c.ellipse(5, 5, 3.8, 3.8, hex_rgb(0xFFF3B0)),
            c.put(4, 5, hex_rgb(0x1E1B2B)),
        )),
        "leg": make_part(16, 14, lambda c: (
            c.line(13, 3, 5, 11, hex_rgb(0xC44938), 3),
            c.line(12, 3, 5, 10, hex_rgb(0xEB7252), 1),
        )),
        "sea_glass": make_part(14, 14, lambda c: (
            c.ellipse(7, 7, 5, 5, hex_rgb(0x5EEAD4)),
            c.ellipse(6, 6, 2.5, 2.5, hex_rgb(0xF0FDFA)),
        )),
    }
    placed = pack_spine_atlas("reef_snapper", parts)
    def att(p, x=0, y=0, rot=0):
        return {"x": x, "y": y, "rotation": rot, "width": placed[p][2], "height": placed[p][3]}

    skel = {
        "skeleton": {"spine": "4.2.22", "width": 100, "height": 80},
        "bones": [
            {"name": "root"},
            {"name": "body", "parent": "root", "x": 0, "y": 16},
            {"name": "crown", "parent": "body", "x": 0, "y": 14},
            {"name": "eye_l", "parent": "body", "x": -9, "y": 10},
            {"name": "eye_r", "parent": "body", "x": 4, "y": 11},
            {"name": "claw_l", "parent": "body", "x": -22, "y": 2, "rotation": 15},
            {"name": "claw_r", "parent": "body", "x": 18, "y": 0, "rotation": -10},
            {"name": "leg_1", "parent": "body", "x": -16, "y": -9},
            {"name": "leg_2", "parent": "body", "x": -6, "y": -11},
            {"name": "leg_3", "parent": "body", "x": 8, "y": -11},
            {"name": "leg_4", "parent": "body", "x": 18, "y": -9},
            {"name": "peace_socket", "parent": "claw_l", "x": -8, "y": 4},
        ],
        "slots": [
            {"name": "leg_1", "bone": "leg_1", "attachment": "leg"},
            {"name": "leg_2", "bone": "leg_2", "attachment": "leg"},
            {"name": "leg_3", "bone": "leg_3", "attachment": "leg"},
            {"name": "leg_4", "bone": "leg_4", "attachment": "leg"},
            {"name": "claw_r", "bone": "claw_r", "attachment": "claw"},
            {"name": "crown", "bone": "crown", "attachment": "coral_crown"},
            {"name": "body", "bone": "body", "attachment": "shell"},
            {"name": "eye_l", "bone": "eye_l", "attachment": "eye"},
            {"name": "eye_r", "bone": "eye_r", "attachment": "eye"},
            {"name": "claw_l", "bone": "claw_l", "attachment": "claw"},
            {"name": "sea_glass", "bone": "peace_socket"},
        ],
        "skins": [{"name": "default", "attachments": {
            "body": {"shell": att("shell", 0, 2)},
            "crown": {"coral_crown": att("coral_crown", 0, 8)},
            "eye_l": {"eye": att("eye", 0, 5)},
            "eye_r": {"eye": att("eye", 0, 5)},
            "claw_l": {"claw": att("claw", -6, 0)},
            "claw_r": {"claw": att("claw", 6, 0, 180)},
            "leg_1": {"leg": att("leg", -4, -3)},
            "leg_2": {"leg": att("leg", -3, -3)},
            "leg_3": {"leg": att("leg", 3, -3, 180)},
            "leg_4": {"leg": att("leg", 4, -3, 180)},
            "sea_glass": {"sea_glass": att("sea_glass", 0, 0)},
        }}],
        "events": {"hit": {"int": 1, "string": "claw_snap"}},
        "animations": {
            "idle": {
                "bones": {
                    "body": {"translate": [{"y": 0}, {"time": 0.45, "y": -2.5}, {"time": 0.9, "y": 0}]},
                    "claw_l": {"rotate": [{"value": 0}, {"time": 0.45, "value": 20}, {"time": 0.9, "value": 0}]},
                    "claw_r": {"rotate": [{"value": 0}, {"time": 0.45, "value": -16}, {"time": 0.9, "value": 0}]},
                }
            },
            "lunge": {
                "bones": {
                    "body": {"translate": [{"x": 0, "y": 0}, {"time": 0.2, "x": 10, "y": 4}, {"time": 0.38, "x": -26, "y": 2}, {"time": 0.75, "x": 0, "y": 0}]},
                    "claw_l": {"rotate": [{"value": 0}, {"time": 0.2, "value": 45}, {"time": 0.38, "value": -35}, {"time": 0.75, "value": 0}]},
                },
                "events": [{"time": 0.38, "name": "hit"}],
            },
            "sympathetic": {
                "bones": {
                    "body": {"translate": [{"y": 0}, {"time": 0.5, "y": -4}, {"time": 1.0, "y": -2}]},
                    "claw_l": {"rotate": [{"value": 0}, {"time": 0.5, "value": -30}, {"time": 1.0, "value": -26}]},
                    "claw_r": {"rotate": [{"value": 0}, {"time": 0.5, "value": 24}, {"time": 1.0, "value": 20}]},
                },
                "slots": {"sea_glass": {"attachment": [{"time": 0.2, "name": "sea_glass"}]}},
            },
        },
    }
    write_spine_json("reef_snapper", skel)


def main() -> None:
    os.makedirs(ASSETS, exist_ok=True)
    os.makedirs(SPINE_DIR, exist_ok=True)
    build_tiles()
    build_props()
    build_spine_koa()
    build_spine_nerea()
    build_spine_bram()
    build_spine_reef_snapper()
    print(f"Generated Tideweave assets in {ASSETS}")


if __name__ == "__main__":
    main()

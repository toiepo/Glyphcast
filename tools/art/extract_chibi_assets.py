"""Extract HD Anime Chibi Dark Fantasy 2D assets directly from the approved concept sheets.

Outputs:
  - assets/portraits/portrait_<id>.png  (160x160 RGBA)
  - assets/sprites/chibi/hero_<id>_sheet.png   (384x128 RGBA, 3 frames: idle/walk/attack)
  - assets/sprites/chibi/enemy_<id>_sheet.png  (256x128 RGBA, 2 frames: walk/attack)
  - assets/sprites/chibi/boss_<id>_sheet.png   (320x160 RGBA, 2 frames: walk/attack)
  - assets/sprites/chibi/merchant_npc.png      (128x128 RGBA)
  - assets/maps/arena_<id>.png                 (960x540 RGB)
  - assets/ui/{panel_*,btn_*}.png              (HD beveled 9-slice Anime Dark Fantasy UI)
  - build/chibi_extraction_preview.png         (Visual QA contact sheet on checkerboard)
"""

from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")
ROOT = Path(r"d:\Project\Game\Glyphcast")

PORTRAIT_DIR = ROOT / "assets" / "portraits"
CHIBI_DIR = ROOT / "assets" / "sprites" / "chibi"
MAP_DIR = ROOT / "assets" / "maps"
UI_DIR = ROOT / "assets" / "ui"
PREVIEW_PATH = ROOT / "build" / "chibi_extraction_preview.png"

SHEETS = {
    "rune_gob": ART_DIR / "glyphcast_chibi_concept_sheet_1798248765611.jpg",
    "pal_stalk": ART_DIR / "glyphcast_paladin_stalker_concept_sheet_v2_1798249121131.jpg",
    "swd_rng": ART_DIR / "hero_concept_sheet_chibi_dark_fantasy_1798249097593.jpg",
    "enemies4": ART_DIR / "dungeon_enemies_concept_sheet_1798249439245.jpg",
    "boss_merch": ART_DIR / "bosses_merchant_concept_sheet_1798249443431.jpg",
    "arenas": ART_DIR / "arena_concept_sheet_1798249585033.jpg",
}

PORTRAIT_BOXES = {
    "runebreaker": ("rune_gob", (239, 164, 435, 359)),
    "iron_paladin": ("pal_stalk", (206, 155, 484, 424)),
    "frost_stalker": ("pal_stalk", (859, 155, 1137, 424)),
    "sword_master": ("swd_rng", (239, 187, 453, 401)),
    "sylvan_ranger": ("swd_rng", (890, 187, 1104, 401)),
    "iron_warden": ("boss_merch", (147, 138, 318, 308)),
    "archlich": ("boss_merch", (586, 138, 757, 308)),
    "merchant": ("boss_merch", (1025, 138, 1196, 308)),
}

# Sprite crop rects: (sheet_key, (x0, y0, x1, y1), bg_thresh, erase_rects_relative)
# erase_rects are optional (rx0, ry0, rx1, ry1) inside the crop to remove nearby label plaques.
HERO_SPECS = {
    "runebreaker": ("rune_gob", [(55, 420, 232, 672, 28, []), (235, 420, 428, 672, 28, []), (430, 420, 650, 672, 28, [])]),
    "iron_paladin": ("pal_stalk", [(45, 468, 222, 682, 28, []), (225, 468, 420, 682, 28, []), (422, 468, 622, 682, 28, [(0, 40, 28, 160)])]),
    "frost_stalker": ("pal_stalk", [(706, 468, 888, 682, 28, []), (892, 468, 1085, 682, 28, []), (1088, 468, 1295, 682, 28, [])]),
    "sword_master": ("swd_rng", [(60, 438, 240, 668, 28, []), (242, 438, 422, 668, 28, []), (424, 438, 650, 668, 28, [])]),
    "sylvan_ranger": ("swd_rng", [(700, 438, 880, 668, 28, []), (882, 438, 1074, 668, 28, []), (1076, 438, 1300, 668, 28, [(0, 40, 24, 150)])]),
}

ENEMY_SPECS = {
    "goblin": ("rune_gob", [(775, 425, 975, 672, 28, []), (985, 425, 1272, 672, 28, [])]),
    "shielder": ("enemies4", [(55, 316, 305, 492, 28, []), (55, 514, 305, 686, 28, [])]),
    "sniper": ("enemies4", [(385, 316, 635, 492, 28, []), (385, 514, 655, 686, 28, [])]),
    "bomber": ("enemies4", [(720, 302, 955, 492, 28, []), (720, 502, 955, 686, 28, [])]),
    "hex_weaver": ("enemies4", [(1040, 316, 1290, 492, 28, []), (1040, 506, 1295, 686, 28, [])]),
}

BOSS_SPECS = {
    "iron_warden": ("boss_merch", [(68, 360, 290, 558, 30, []), (152, 502, 420, 704, 30, [(0, 0, 82, 118), (0, 118, 42, 202)])]),
    "archlich": ("boss_merch", [(482, 345, 672, 535, 30, [(145, 110, 190, 165)]), (626, 466, 875, 705, 30, [(0, 0, 50, 55)])]),
}

MERCHANT_SPEC = ("boss_merch", (968, 362, 1265, 622, 30))

ARENA_CROPS = {
    "arcane_archive": (36, 118, 644, 368),
    "crimson_sanctum": (700, 118, 1309, 368),
    "frost_crypt": (36, 450, 644, 720),
    "abyss_throne": (700, 450, 1309, 720),
}


def load_rgb(key: str) -> Image.Image:
    return Image.open(SHEETS[key]).convert("RGB")


def remove_bg_floodfill(crop: Image.Image, thresh: float = 28.0) -> Image.Image:
    """Remove connected exterior dark board background via border-seeded 4-way BFS."""
    arr = np.array(crop, dtype=np.float32)
    h, w, _ = arr.shape
    border = np.concatenate([arr[0, :], arr[-1, :], arr[:, 0], arr[:, -1]], axis=0)
    bg_color = np.median(border, axis=0)

    dist = np.linalg.norm(arr - bg_color, axis=2)
    # Slightly more tolerant for smooth slate-blue/indigo shadow gradients connected to exterior
    is_bg_cand = dist < thresh
    # Also tolerate dark neutral board pixels matching within per-channel max diff < thresh * 0.8
    ch_diff = np.max(np.abs(arr - bg_color), axis=2)
    is_bg_cand |= ch_diff < (thresh * 0.72)

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)

    # Remove tiny isolated foreground specks (< 32 pixels) such as stray text dots or divider bits
    fg = alpha > 0
    seen = np.zeros((h, w), dtype=bool)
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not seen[sy, sx]:
                comp = []
                cq = deque([(sy, sx)])
                seen[sy, sx] = True
                while cq:
                    py, px = cq.popleft()
                    comp.append((py, px))
                    for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((ny, nx))
                if len(comp) < 35:
                    for py, px in comp:
                        alpha[py, px] = 0

    # Soft 1px alpha feather on outer boundary to prevent jagged halo
    alpha_img = Image.fromarray(alpha, mode="L")
    eroded = alpha_img.filter(ImageFilter.MinFilter(3))
    e_arr = np.array(eroded, dtype=np.float32)
    edge = (alpha > 0) & (e_arr == 0)
    # Only feather edge pixels that are somewhat close to bg color
    soft_alpha = alpha.astype(np.float32)
    soft_mask = edge & (dist < thresh * 1.9)
    soft_alpha[soft_mask] = np.clip((dist[soft_mask] - thresh * 0.6) / (thresh * 1.3), 0.25, 1.0) * 255.0

    rgba = np.dstack([arr.astype(np.uint8), soft_alpha.astype(np.uint8)])
    return Image.fromarray(rgba, mode="RGBA")


def keep_main_cluster(img: Image.Image, min_ratio: float = 0.04) -> Image.Image:
    """Keep components that are at least min_ratio of the largest component (drops stray labels)."""
    arr = np.array(img)
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    fg = alpha > 20
    seen = np.zeros((h, w), dtype=bool)
    comps = []
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not seen[sy, sx]:
                comp = []
                cq = deque([(sy, sx)])
                seen[sy, sx] = True
                while cq:
                    py, px = cq.popleft()
                    comp.append((py, px))
                    for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((ny, nx))
                comps.append(comp)
    if not comps:
        return img
    max_sz = max(len(c) for c in comps)
    keep = np.zeros((h, w), dtype=bool)
    for c in comps:
        # Keep big parts (body, weapon, aura, detached floating runes/wisps near center)
        if len(c) >= max(45, int(max_sz * min_ratio)):
            for py, px in c:
                keep[py, px] = True
    arr[~keep, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def fit_to_cell(cutout: Image.Image, cell_w: int, cell_h: int, max_size: int, bottom_pad: int = 8) -> Image.Image:
    bbox = cutout.getbbox()
    if bbox is None:
        return Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    trimmed = cutout.crop(bbox)
    tw, th = trimmed.size
    scale = min(max_size / float(tw), max_size / float(th))
    nw, nh = max(1, int(round(tw * scale))), max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    ox = (cell_w - nw) // 2
    oy = cell_h - bottom_pad - nh
    canvas.paste(resized, (ox, max(2, oy)), resized)
    return canvas


def extract_portraits(loaded: dict) -> dict:
    PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)
    out = {}
    for pid, (skey, box) in PORTRAIT_BOXES.items():
        img = loaded[skey].crop(box).resize((160, 160), Image.LANCZOS).convert("RGBA")
        dest = PORTRAIT_DIR / f"portrait_{pid}.png"
        img.save(dest)
        out[pid] = img
        print(f"Portrait: {dest.name} (160x160)")
    return out


def _apply_erases(img: Image.Image, erases: list) -> Image.Image:
    if not erases:
        return img
    arr = np.array(img)
    for (rx0, ry0, rx1, ry1) in erases:
        arr[ry0:ry1, rx0:rx1, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def extract_strips(loaded: dict) -> dict:
    CHIBI_DIR.mkdir(parents=True, exist_ok=True)
    out = {}

    for hid, (skey, rects) in HERO_SPECS.items():
        strip = Image.new("RGBA", (128 * len(rects), 128), (0, 0, 0, 0))
        for i, (x0, y0, x1, y1, thr, erases) in enumerate(rects):
            c = remove_bg_floodfill(loaded[skey].crop((x0, y0, x1, y1)), thr)
            c = _apply_erases(c, erases)
            c = keep_main_cluster(c, min_ratio=0.015)
            strip.paste(fit_to_cell(c, 128, 128, 114, 8), (i * 128, 0))
        dest = CHIBI_DIR / f"hero_{hid}_sheet.png"
        strip.save(dest)
        out[f"hero_{hid}"] = strip
        print(f"Hero sheet: {dest.name} ({strip.size[0]}x{strip.size[1]})")

    for eid, (skey, rects) in ENEMY_SPECS.items():
        strip = Image.new("RGBA", (128 * len(rects), 128), (0, 0, 0, 0))
        for i, (x0, y0, x1, y1, thr, erases) in enumerate(rects):
            c = remove_bg_floodfill(loaded[skey].crop((x0, y0, x1, y1)), thr)
            c = _apply_erases(c, erases)
            c = keep_main_cluster(c, min_ratio=0.02)
            strip.paste(fit_to_cell(c, 128, 128, 114, 8), (i * 128, 0))
        dest = CHIBI_DIR / f"enemy_{eid}_sheet.png"
        strip.save(dest)
        out[f"enemy_{eid}"] = strip
        print(f"Enemy sheet: {dest.name} ({strip.size[0]}x{strip.size[1]})")

    for bid, (skey, rects) in BOSS_SPECS.items():
        strip = Image.new("RGBA", (160 * len(rects), 160), (0, 0, 0, 0))
        for i, (x0, y0, x1, y1, thr, erases) in enumerate(rects):
            crop = loaded[skey].crop((x0, y0, x1, y1))
            c = remove_bg_floodfill(crop, thr)
            c = _apply_erases(c, erases)
            c = keep_main_cluster(c, min_ratio=0.05)
            strip.paste(fit_to_cell(c, 160, 160, 146, 8), (i * 160, 0))
        dest = CHIBI_DIR / f"boss_{bid}_sheet.png"
        strip.save(dest)
        out[f"boss_{bid}"] = strip
        print(f"Boss sheet: {dest.name} ({strip.size[0]}x{strip.size[1]})")

    skey, (x0, y0, x1, y1, thr) = MERCHANT_SPEC
    mc = remove_bg_floodfill(loaded[skey].crop((x0, y0, x1, y1)), thr)
    mc = keep_main_cluster(mc, min_ratio=0.04)
    mcell = fit_to_cell(mc, 128, 128, 116, 6)
    mdest = CHIBI_DIR / "merchant_npc.png"
    mcell.save(mdest)
    out["merchant_npc"] = mcell
    print(f"Merchant: {mdest.name} (128x128)")
    return out


def extract_arenas(loaded: dict) -> dict:
    MAP_DIR.mkdir(parents=True, exist_ok=True)
    out = {}
    for mid, box in ARENA_CROPS.items():
        img = loaded["arenas"].crop(box).resize((960, 540), Image.LANCZOS)
        dest = MAP_DIR / f"arena_{mid}.png"
        img.save(dest)
        out[mid] = img
        print(f"Arena map: {dest.name} (960x540)")
    return out


def _draw_beveled_panel(size, fill_top, fill_bot, outer_rim, inner_rim, corner_gem, radius=6):
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Crisp thin dark contour (1px) + refined beveled gold rim (1.5px) matching the UI concept sheet
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=(10, 8, 16, 255))
    d.rounded_rectangle([1, 1, w - 2, h - 2], radius=max(2, radius - 1), fill=outer_rim)
    d.rounded_rectangle([3, 3, w - 4, h - 4], radius=max(1, radius - 2), fill=(18, 15, 26, 255))
    for y in range(4, h - 4):
        t = (y - 4) / max(1, h - 9)
        r = int(fill_top[0] * (1 - t) + fill_bot[0] * t)
        g = int(fill_top[1] * (1 - t) + fill_bot[1] * t)
        b = int(fill_top[2] * (1 - t) + fill_bot[2] * t)
        d.line([(4, y), (w - 5, y)], fill=(r, g, b, fill_top[3]))
    d.rounded_rectangle([4, 4, w - 5, h - 5], radius=max(1, radius - 3), outline=inner_rim, width=1)
    d.line([(radius, 2), (w - radius - 1, 2)], fill=corner_gem, width=1)
    for cx, cy in ((3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)):
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=corner_gem)
    return img


def generate_hd_ui() -> None:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    panels = {
        "panel_dark_gold.png": ((26, 23, 38, 242), (14, 12, 22, 248), (178, 140, 68, 255), (225, 190, 108, 180), (255, 232, 160, 255)),
        "panel_teal.png": ((20, 32, 46, 242), (12, 18, 28, 248), (74, 178, 190, 255), (120, 232, 238, 180), (195, 252, 255, 255)),
        "panel_crimson.png": ((42, 18, 26, 244), (20, 10, 16, 248), (196, 72, 78, 255), (242, 128, 118, 185), (255, 204, 178, 255)),
    }
    for fname, cols in panels.items():
        _draw_beveled_panel((64, 64), *cols, radius=5).save(UI_DIR / fname)
        print(f"UI panel: {fname} (64x64)")

    btns = {
        "btn_normal.png": ((46, 44, 62, 255), (26, 24, 38, 255), (168, 134, 68, 255), (205, 172, 98, 150), (248, 224, 152, 255)),
        "btn_hover.png": ((76, 62, 44, 255), (42, 34, 26, 255), (236, 192, 94, 255), (255, 226, 138, 210), (255, 246, 200, 255)),
        "btn_pressed.png": ((118, 74, 34, 255), (68, 40, 20, 255), (244, 176, 72, 255), (255, 212, 118, 210), (255, 234, 165, 255)),
        "btn_disabled.png": ((42, 42, 48, 240), (28, 28, 34, 240), (96, 98, 108, 255), (118, 120, 132, 130), (146, 148, 158, 255)),
    }
    for fname, cols in btns.items():
        _draw_beveled_panel((96, 40), *cols, radius=5).save(UI_DIR / fname)
        print(f"UI button: {fname} (96x40)")


def make_checker(w: int, h: int, sq: int = 16) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    mask = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[mask] = (64, 68, 82)
    arr[~mask] = (92, 98, 116)
    return Image.fromarray(arr, mode="RGB")


def build_preview(portraits: dict, strips: dict, arenas: dict) -> None:
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    pw, ph = 1520, 1320
    board = Image.new("RGB", (pw, ph), (22, 20, 32))
    draw = ImageDraw.Draw(board)

    # Row 1: Portraits
    x = 20
    for pid, im in portraits.items():
        board.paste(im.resize((120, 120), Image.LANCZOS), (x, 26), im.resize((120, 120), Image.LANCZOS))
        draw.text((x + 2, 150), pid, fill=(245, 224, 155))
        x += 136

    # Heroes on checkerboard
    y = 185
    checker_bg = make_checker(384, 128, 16)
    x = 20
    for idx, (k, im) in enumerate(strips.items()):
        if not k.startswith("hero_"):
            continue
        col = idx % 3
        row = idx // 3
        bx, by = 20 + col * 420, y + row * 155
        board.paste(checker_bg, (bx, by))
        board.paste(im, (bx, by), im)
        draw.text((bx, by + 130), k, fill=(130, 235, 230))

    # Enemies + Merchant on checkerboard
    ey = 510
    ek_list = [k for k in strips.keys() if k.startswith("enemy_") or k == "merchant_npc"]
    for idx, k in enumerate(ek_list):
        im = strips[k]
        col = idx % 4
        row = idx // 4
        bx, by = 20 + col * 300, ey + row * 155
        cb = make_checker(im.size[0], im.size[1], 16)
        board.paste(cb, (bx, by))
        board.paste(im, (bx, by), im)
        draw.text((bx, by + im.size[1] + 2), k, fill=(255, 195, 145))

    # Bosses
    by0 = 830
    for idx, k in enumerate(("boss_iron_warden", "boss_archlich")):
        im = strips[k]
        bx = 20 + idx * 360
        cb = make_checker(im.size[0], im.size[1], 16)
        board.paste(cb, (bx, by0))
        board.paste(im, (bx, by0), im)
        draw.text((bx, by0 + im.size[1] + 2), k, fill=(255, 130, 150))

    # 4 Arenas
    ay0 = 1020
    for idx, (mid, im) in enumerate(arenas.items()):
        bx = 20 + idx * 370
        thumb = im.resize((350, 197), Image.LANCZOS)
        board.paste(thumb, (bx, ay0))
        draw.text((bx, ay0 + 201), mid, fill=(195, 225, 255))

    board.save(PREVIEW_PATH)
    print(f"Preview contact sheet saved: {PREVIEW_PATH}")


def main() -> None:
    loaded = {k: load_rgb(k) for k in SHEETS}
    portraits = extract_portraits(loaded)
    strips = extract_strips(loaded)
    arenas = extract_arenas(loaded)
    generate_hd_ui()
    build_preview(portraits, strips, arenas)


if __name__ == "__main__":
    main()

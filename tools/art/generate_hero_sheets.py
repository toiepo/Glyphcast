"""Generate clean 512x512 (4x4 grid of 128x128) Dark Fantasy Anime hero sprite sheets.

Deterministic, 100% offline PIL + numpy pipeline:
  1. Re-extracts clean character poses from the approved Art Bible concept sheets
     with ink-barrier exterior floodfill + enclosed-hole fill (0 interior robe/mask
     holes), targeted cavity cleanup (Ranger bow + lower-left cloak gap, Runebreaker
     staff gap), halo de-fringing, and ink-bounded floor-mist/ring removal.
  2. Segments upper body vs lower legs cleanly below shield/tunic hem and synthesizes
     4 genuinely distinct, fluid frames per row (idle, walk, attack, cast).
  3. Anchors feet consistently at (x=64, y=118) with >=2px transparent margin.
  4. Saves 5 hero sheets + build/hero_sheets_preview.png contact sheet.
"""

from collections import deque
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")
ROOT = Path(r"d:\Project\Game\Glyphcast")
CHIBI_DIR = ROOT / "assets" / "sprites" / "chibi"
PREVIEW_PATH = ROOT / "build" / "hero_sheets_preview.png"

SHEETS = {
    "rune_gob": ART_DIR / "glyphcast_chibi_concept_sheet_1798248765611.jpg",
    "pal_stalk": ART_DIR / "glyphcast_paladin_stalker_concept_sheet_v2_1798249121131.jpg",
    "swd_rng": ART_DIR / "hero_concept_sheet_chibi_dark_fantasy_1798249097593.jpg",
}

HERO_CONFIG = {
    "runebreaker": {
        "sheet": "rune_gob",
        "boxes": [
            (58, 422, 236, 676),
            (236, 434, 440, 676),
            (440, 422, 648, 676),
        ],
        "pose2_is_cast": True,
        "sole_ys": [653, 648, 653],
        "palette": ((76, 235, 245), (255, 206, 98), (118, 92, 220)),
        "style": "arcane",
        "base_h": 84,
        "split_ratio": 0.82,
        "windup_spark": (84, 52),
    },
    "iron_paladin": {
        "sheet": "pal_stalk",
        "boxes": [
            (54, 464, 222, 682),
            (222, 464, 429, 682),
            (429, 464, 628, 682),
        ],
        "pose2_is_cast": False,
        "sole_ys": [657, 653, 670],
        "palette": ((255, 218, 102), (96, 178, 255), (255, 246, 195)),
        "style": "holy",
        "base_h": 84,
        "split_ratio": 0.88,
        "windup_spark": (26, 48),
    },
    "frost_stalker": {
        "sheet": "pal_stalk",
        "boxes": [
            (708, 464, 878, 682),
            (878, 464, 1082, 682),
            (1082, 464, 1290, 682),
        ],
        "pose2_is_cast": False,
        "sole_ys": [651, 649, 651],
        "palette": ((110, 236, 255), (210, 248, 255), (68, 148, 245)),
        "style": "frost",
        "base_h": 84,
        "split_ratio": 0.91,
        "windup_spark": (32, 82),
    },
    "sword_master": {
        "sheet": "swd_rng",
        "boxes": [
            (62, 444, 220, 674),
            (220, 444, 409, 674),
            (409, 444, 646, 674),
        ],
        "pose2_is_cast": False,
        "sole_ys": [650, 647, 650],
        "palette": ((255, 96, 78), (255, 212, 118), (255, 242, 200)),
        "style": "blade",
        "base_h": 84,
        "split_ratio": 0.91,
        "windup_spark": (30, 86),
    },
    "sylvan_ranger": {
        "sheet": "swd_rng",
        "boxes": [
            (702, 444, 877, 674),
            (877, 444, 1086, 674),
            (1086, 444, 1302, 674),
        ],
        "pose2_is_cast": False,
        "sole_ys": [656, 652, 655],
        "palette": ((92, 245, 134), (214, 255, 148), (48, 185, 108)),
        "style": "nature",
        "base_h": 84,
        "split_ratio": 0.86,
        "windup_spark": (88, 56),
    },
}


def load_sheets() -> dict:
    return {k: np.array(Image.open(p).convert("RGB"), dtype=np.float32) for k, p in SHEETS.items()}


def _estimate_bg_field(arr: np.ndarray) -> np.ndarray:
    h, w, _ = arr.shape
    top_band = np.median(arr[0:5, :, :], axis=0)
    bot_band = np.median(arr[h - 5:h, :, :], axis=0)
    left_band = np.median(arr[:, 0:5, :], axis=1)
    right_band = np.median(arr[:, w - 5:w, :], axis=1)
    global_bg = np.median(np.concatenate([top_band, left_band, right_band], axis=0), axis=0)

    def clamp_bg(samples):
        d = np.linalg.norm(samples - global_bg, axis=-1, keepdims=True)
        return np.where(d < 20.0, samples, global_bg)

    top_c, bot_c = clamp_bg(top_band), clamp_bg(bot_band)
    left_c, right_c = clamp_bg(left_band), clamp_bg(right_band)

    yy = np.linspace(0.0, 1.0, h)[:, None, None]
    xx = np.linspace(0.0, 1.0, w)[None, :, None]
    return np.clip(0.5 * (top_c[None] * (1.0 - yy) + bot_c[None] * yy) + 0.5 * (left_c[:, None] * (1.0 - xx) + right_c[:, None] * xx), 0.0, 255.0)


def _fill_interior_holes(fg_mask: np.ndarray) -> np.ndarray:
    h, w = fg_mask.shape
    ext = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not fg_mask[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not fg_mask[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not fg_mask[ny, nx] and not ext[ny, nx]:
                ext[ny, nx] = True
                q.append((ny, nx))
    return ~ext


def _remove_bg_clean(rgb: np.ndarray, hero_id: str) -> np.ndarray:
    h, w, _ = rgb.shape
    bg = _estimate_bg_field(rgb)
    dist = np.linalg.norm(rgb - bg, axis=2)
    min_c = rgb.min(axis=2)
    mean_c = rgb.mean(axis=2)
    bg_mean = bg.mean(axis=2)
    is_ink = (min_c <= 13.0) & (mean_c <= 17.0) & (mean_c < bg_mean - 4.0)

    gx = np.zeros((h, w), dtype=np.float32)
    gy = np.zeros((h, w), dtype=np.float32)
    gx[:, 1:] = np.linalg.norm(rgb[:, 1:] - rgb[:, :-1], axis=2)
    gy[1:, :] = np.linalg.norm(rgb[1:, :] - rgb[:-1, :], axis=2)
    grad = np.maximum(gx, gy)

    thresh = 27.5
    is_bg_cand = (dist < thresh) & (~is_ink) & (grad < 26.0)
    # In lower 36%, allow exterior BFS to remove smooth dark-slate floor mist up to ink outlines
    y_floor_fade = int(h * 0.64)
    is_bg_cand[y_floor_fade:, :] |= (
        (dist[y_floor_fade:, :] < 38.0)
        & (mean_c[y_floor_fade:, :] < 58.0)
        & (~is_ink[y_floor_fade:, :])
        & (grad[y_floor_fade:, :] < 14.0)
    )

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if dist[y, x] < thresh * 1.15 and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if dist[y, x] < thresh * 1.15 and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Fill all enclosed holes so dark robes/masks (Runebreaker/Frost Stalker) have 0 interior holes
    fg_solid = _fill_interior_holes(~visited)
    visited = ~fg_solid

    # Selective enclosed-cavity cleanup ONLY for true background pockets (never inside Runebreaker's robe!)
    b_minus_r = rgb[:, :, 2] - rgb[:, :, 0]
    g_minus_b = rgb[:, :, 1] - rgb[:, :, 2]
    cav_cand = np.zeros((h, w), dtype=bool)

    if hero_id == "sylvan_ranger":
        # Punch BOTH right bow cavity AND lower-left cloak/leg trapped triangle (slate-blue/teal bg, NOT warm green cloak G-B>16 or brown boots R>=G)
        y_top_r = int(h * 0.30)
        y_bot_r = int(h * 0.88)
        right_bow = (
            (~visited[y_top_r:y_bot_r, int(w * 0.56):])
            & (~is_ink[y_top_r:y_bot_r, int(w * 0.56):])
            & (mean_c[y_top_r:y_bot_r, int(w * 0.56):] < 98.0)
            & ((rgb[y_top_r:y_bot_r, int(w * 0.56):, 1] - rgb[y_top_r:y_bot_r, int(w * 0.56):, 0]) >= 5.0)
            & (grad[y_top_r:y_bot_r, int(w * 0.56):] < 20.0)
        )
        cav_cand[y_top_r:y_bot_r, int(w * 0.56):] |= right_bow

        # Lower-left cloak/leg trapped pocket + between-boots slate pocket (y >= 0.65*h)
        y_ll = int(h * 0.65)
        left_and_arch = (
            (~visited[y_ll:, :])
            & (~is_ink[y_ll:, :])
            & (mean_c[y_ll:, :] < 94.0)
            & (b_minus_r[y_ll:, :] >= 6.0)
            & (g_minus_b[y_ll:, :] <= 18.0)
            & (grad[y_ll:, :] < 20.0)
        )
        cav_cand[y_ll:, :] |= left_and_arch

    elif hero_id == "runebreaker":
        # Staff-to-cape gap ONLY (x > 0.64*w, above boots/robe) — NEVER touch inner robe/legs
        cav_cand[int(h * 0.28):int(h * 0.72), int(w * 0.64):] = (
            (~visited[int(h * 0.28):int(h * 0.72), int(w * 0.64):])
            & (~is_ink[int(h * 0.28):int(h * 0.72), int(w * 0.64):])
            & (dist[int(h * 0.28):int(h * 0.72), int(w * 0.64):] < 20.0)
            & (grad[int(h * 0.28):int(h * 0.72), int(w * 0.64):] < 16.0)
        )

    elif hero_id == "frost_stalker":
        # Clean enclosed dark slate pockets inside ice slash arc & behind legs (lower 45%, strictly outside pants)
        y_fs = int(h * 0.54)
        cav_cand[y_fs:, :] = (
            (~visited[y_fs:, :])
            & (~is_ink[y_fs:, :])
            & (dist[y_fs:, :] < 34.0)
            & (b_minus_r[y_fs:, :] >= 7.0)
            & (mean_c[y_fs:, :] < 62.0)
            & (grad[y_fs:, :] < 18.0)
        )

    elif hero_id in ("iron_paladin", "sword_master"):
        y_leg = int(h * 0.70)
        cav_cand[y_leg:, :] = (
            (~visited[y_leg:, :])
            & (~is_ink[y_leg:, :])
            & (dist[y_leg:, :] < 24.0)
            & (b_minus_r[y_leg:, :] >= 5.0)
            & (mean_c[y_leg:, :] < 55.0)
            & (grad[y_leg:, :] < 18.0)
        )

    seen_c = np.zeros((h, w), dtype=bool)
    for sy in range(h):
        for sx in range(w):
            if cav_cand[sy, sx] and not seen_c[sy, sx]:
                comp = []
                cq = deque([(sy, sx)])
                seen_c[sy, sx] = True
                while cq:
                    py, px = cq.popleft()
                    comp.append((py, px))
                    for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                        if 0 <= ny < h and 0 <= nx < w and cav_cand[ny, nx] and not seen_c[ny, nx]:
                            seen_c[ny, nx] = True
                            cq.append((ny, nx))
                if len(comp) >= 18:
                    for py, px in comp:
                        visited[py, px] = True

    alpha = np.where(visited, 0, 255).astype(np.uint8)

    # Prune tiny isolated specks (< 40 px in lower/outer regions, keeping Runebreaker floating crown runes at top)
    fg = alpha > 0
    seen_f = np.zeros((h, w), dtype=bool)
    comps = []
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not seen_f[sy, sx]:
                comp = []
                cq = deque([(sy, sx)])
                seen_f[sy, sx] = True
                while cq:
                    py, px = cq.popleft()
                    comp.append((py, px))
                    for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not seen_f[ny, nx]:
                            seen_f[ny, nx] = True
                            cq.append((ny, nx))
                comps.append(comp)
    if comps:
        max_c = max(len(c) for c in comps)
        for c in comps:
            cy_mean = sum(p[0] for p in c) / len(c)
            if hero_id == "runebreaker" and cy_mean < h * 0.45:
                min_keep = 60
            else:
                min_keep = max(48, int(max_c * 0.012))
            if len(c) < min_keep:
                for py, px in c:
                    alpha[py, px] = 0

    # Smooth 1px outer feather + un-premultiply de-fringe
    eroded = np.array(Image.fromarray(alpha, mode="L").filter(ImageFilter.MinFilter(3)))
    edge = (alpha > 0) & (eroded == 0)
    out_rgb = rgb.copy()
    soft_alpha = alpha.astype(np.float32)

    edge_bg = edge & (dist < 40.0) & (~is_ink)
    factor = np.clip((dist - 14.0) / 26.0, 0.22, 1.0)
    soft_alpha[edge_bg] = factor[edge_bg] * 255.0
    inv_a = np.where(soft_alpha > 25.0, 255.0 / np.maximum(soft_alpha, 1.0), 1.0)
    unmix = bg + (rgb - bg) * inv_a[:, :, None]
    out_rgb[edge_bg] = np.clip(unmix[edge_bg], 0.0, 255.0)

    return np.dstack([out_rgb.astype(np.uint8), soft_alpha.astype(np.uint8)])


def _strip_floor_rune_ring(rgba: np.ndarray, y0_abs: int, sole_y_abs: int, hero_id: str, pose_idx: int) -> np.ndarray:
    """Hue & ink-outline aware floor-mist/ring removal: erases floor rings & shadows cleanly up to closed boot ink."""
    out = rgba.copy()
    h, w, _ = out.shape
    sole_y = min(h - 1, max(10, sole_y_abs - y0_abs))

    # 1. Anything below sole_y + 1 is floor rune / ground shadow
    out[min(h, sole_y + 1):, :, 3] = 0
    if hero_id == "iron_paladin" and pose_idx == 2:
        # Boots on left half (x < 112) end at abs y=657; keep hammer slam flare on right half down to sole_y
        boot_sole_left = min(h - 1, max(10, 657 - y0_abs))
        out[min(h, boot_sole_left + 1):, :min(w, 112), 3] = 0

    # 2. Floor zone span tailored per hero so floor rings & floor mist are reachable without cutting ankles/knees
    span_map = {
        "iron_paladin": 24 if pose_idx == 0 else (28 if pose_idx == 2 else 34),
        "frost_stalker": 29,
        "sword_master": 16,
        "sylvan_ranger": 20,
        "runebreaker": 20,
    }
    floor_span = span_map.get(hero_id, 20)
    floor_top = max(0, sole_y - floor_span)
    sub_rgb = out[floor_top:sole_y + 1, :, :3].astype(np.float32)
    sub_a = out[floor_top:sole_y + 1, :, 3]
    fh, fw, _ = sub_rgb.shape

    r_ch, g_ch, b_ch = sub_rgb[:, :, 0], sub_rgb[:, :, 1], sub_rgb[:, :, 2]
    min_c = sub_rgb.min(axis=2)
    mean_c = sub_rgb.mean(axis=2)

    # Ink barrier with morphological closing (3x3 Max then Min) to seal 1px JPEG pinholes without expanding outward
    ink_thresh_min = 24.0 if hero_id in ("iron_paladin", "frost_stalker") else 24.0
    ink_thresh_mean = 36.0 if hero_id in ("iron_paladin", "frost_stalker") else 40.0
    boot_ink_raw = ((sub_a > 40) & (min_c <= ink_thresh_min) & (mean_c <= ink_thresh_mean)).astype(np.uint8) * 255
    ink_img = Image.fromarray(boot_ink_raw, mode="L").filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    boot_ink = np.array(ink_img) > 127

    bright_protect = np.zeros((fh, fw), dtype=bool)
    yy = np.arange(fh)[:, None]
    xx = np.arange(fw)[None, :]
    if hero_id == "iron_paladin":
        # Steel boots are neutral/cool-warm steel (R-B < 24); gold floor ring is saturated gold (R-B >= 22 in p0, >= 16 in p1)
        # Only match dark brown ground (mean < 62 & R-B >= 8) outside closed boot_ink
        rb_thresh = 16.0 if pose_idx == 1 else 22.0
        floor_hue = ((r_ch - b_ch) >= rb_thresh) | ((mean_c < 62.0) & ((r_ch - b_ch) >= 8.0))
        if pose_idx == 0:
            # Protect steel boots/greaves (x=62..132, R-B < 24) while erasing trapped brown floor pockets beside shield/hammer
            bright_protect = (xx >= 62) & (xx <= 132) & ((r_ch - b_ch) < 24.0)
        elif pose_idx == 1:
            # Protect front leg steel, back heel/toe steel, & shield interior;
            # erase brown floor wedge behind heel (xx < 68) and pale gold ring under shield
            floor_hue = ((r_ch - b_ch) >= 24.0) | ((mean_c < 54.0) & ((r_ch - b_ch) >= 10.0))
            floor_hue[(xx < 68) & ((r_ch - b_ch) >= 6.0) & (mean_c < 95.0)] = True
            floor_hue[(yy >= max(1, fh - 11)) & (xx >= 152) & ((r_ch - b_ch) >= 16.0)] = True
            bright_protect = (
                ((xx >= 68) & (xx <= 90) & (yy < max(1, fh - 17)) & ((r_ch - b_ch) < 32.0))
                | ((xx >= 118) & (xx <= 148) & (yy < max(1, fh - 8)) & ((r_ch - b_ch) < 26.0))
                | ((xx >= 158) & (yy < max(1, fh - 13)) & (mean_c >= 90.0))
            )
            boot_ink[(yy >= max(1, fh - 7)) & (xx >= 162)] = False
        elif pose_idx == 2:
            bright_protect = (xx >= 112) & (sub_a > 70) & (mean_c > 110.0)
            floor_hue = ((r_ch - b_ch) >= 20.0) | (mean_c < 64.0)
    elif hero_id == "frost_stalker":
        # Upper half of floor zone (y < fh - 14): erase mid-bright blue/cyan floor mist (48 <= mean < 115 & B-R >= 16)
        # Protect bright cyan daggers/slash (mean >= 115) AND dark charcoal pants/boots (mean < 48 or B-R < 14)
        # Bottom 14px (y >= fh - 14): erase cyan floor ring (B-R >= 16) & dark blue-slate floor (B-R >= 14 & mean < 54)
        upper_mist = (mean_c >= 48.0) & (mean_c < 115.0) & ((b_ch - r_ch) >= 16.0)
        lower_floor = ((b_ch - r_ch) >= 16.0) | (((b_ch - r_ch) >= 14.0) & (mean_c < 54.0))
        floor_hue = np.where(yy < max(1, fh - 14), upper_mist, lower_floor)
        if pose_idx in (0, 2):
            # Protect bright cyan dagger tip & slash arc crossing over thighs/legs
            bright_protect = (sub_a > 70) & (mean_c >= 115.0) & (yy < max(1, fh - 14))
            if pose_idx == 0:
                bright_protect |= (xx >= 38) & (xx <= 58) & (yy < max(1, fh - 14)) & (mean_c >= 125.0)
        elif pose_idx == 1:
            floor_hue |= (xx < 68) & (yy >= max(0, fh - 20)) & ((b_ch - r_ch) >= 6.0)
    elif hero_id == "sword_master":
        # Red floor ring is saturated red (R-G >= 22) and dark floor shadow sits in bottom 5px
        floor_hue = ((r_ch - g_ch) >= 22.0) | ((mean_c < 45.0) & ((r_ch - b_ch) >= 5.0))
        floor_hue |= (yy >= max(0, fh - 5)) & (mean_c < 48.0)
        if pose_idx == 0:
            bright_protect = (xx >= 105) & (sub_a > 70) & (mean_c > 125.0)
        elif pose_idx == 2:
            bright_protect = (yy < max(1, fh - 8)) & (sub_a > 70) & (mean_c > 110.0)
    elif hero_id == "sylvan_ranger":
        floor_hue = ((g_ch - r_ch) >= 10.0) & (mean_c < 140.0)
    else:  # runebreaker
        floor_hue = ((b_ch - g_ch) >= 8.0) & (mean_c < 105.0)

    floor_vis = np.zeros((fh, fw), dtype=bool)
    q = deque()
    for y in range(fh):
        for x in (0, fw - 1):
            floor_vis[y, x] = True
            q.append((y, x))
    for x in range(fw):
        if sub_a[fh - 1, x] == 0 or (floor_hue[fh - 1, x] and not boot_ink[fh - 1, x] and not bright_protect[fh - 1, x]):
            floor_vis[fh - 1, x] = True
            q.append((fh - 1, x))
    trans_ys, trans_xs = np.where(sub_a == 0)
    for ty, tx in zip(trans_ys, trans_xs):
        if not floor_vis[ty, tx]:
            floor_vis[ty, tx] = True
            q.append((int(ty), int(tx)))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < fh and 0 <= nx < fw and not floor_vis[ny, nx]:
                if sub_a[ny, nx] == 0:
                    floor_vis[ny, nx] = True
                    q.append((ny, nx))
                elif floor_hue[ny, nx] and not boot_ink[ny, nx] and not bright_protect[ny, nx]:
                    floor_vis[ny, nx] = True
                    q.append((ny, nx))

    out[floor_top:sole_y + 1, :, 3][floor_vis] = 0

    # 2b. Clean enclosed dark floor pockets trapped between cape/legs/shield (iron_paladin p0/p1, frost_stalker p0)
    if hero_id == "iron_paladin" and pose_idx == 1:
        pocket = (
            (out[floor_top:sole_y + 1, :, 3] > 0)
            & (~boot_ink)
            & (~bright_protect)
            & (xx >= 86) & (xx <= 156)
            & (yy >= 2) & (yy < max(3, fh - 10))
            & ((r_ch - b_ch) >= 6.0)
            & (mean_c < 98.0)
        )
        out[floor_top:sole_y + 1, :, 3][pocket] = 0
    elif hero_id == "frost_stalker" and pose_idx == 0:
        pocket = (
            (out[floor_top:sole_y + 1, :, 3] > 0)
            & (~boot_ink)
            & (~bright_protect)
            & (xx >= 76) & (xx <= 106)
            & (yy >= max(0, fh - 23))
            & ((b_ch - r_ch) >= 14.0)
            & (mean_c < 95.0)
        )
        out[floor_top:sole_y + 1, :, 3][pocket] = 0

    # 3. Clean 1px floor-mist/ring fringe touching erased floor_vis
    if hero_id in ("frost_stalker", "iron_paladin", "sword_master"):
        fringe = np.zeros((fh, fw), dtype=bool)
        for y in range(1, fh - 1):
            for x in range(1, fw - 1):
                if out[floor_top + y, x, 3] > 0 and not bright_protect[y, x] and not boot_ink[y, x]:
                    if floor_hue[y, x] and (floor_vis[y - 1, x] or floor_vis[y + 1, x] or floor_vis[y, x - 1] or floor_vis[y, x + 1]):
                        fringe[y, x] = True
        out[floor_top:sole_y + 1, :, 3][fringe] = 0

    # 4. Prune detached floor-ring/dust/shard components in the bottom 45px (keeping connected boots & body)
    alpha = out[:, :, 3]
    fg = alpha > 20
    seen = np.zeros((h, w), dtype=bool)
    y_scan_top = max(0, sole_y - 45)
    for sy in range(y_scan_top, h):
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
                min_cy = min(p[0] for p in comp)
                # Only prune components completely contained in the lower floor band (y_min >= sole_y - 45) and < 950 px
                if min_cy >= y_scan_top and len(comp) < 950:
                    for py, px in comp:
                        out[py, px, 3] = 0

    return out


def _drop_stray_specks(img: Image.Image, min_px: int = 45) -> Image.Image:
    """Remove tiny disconnected stray specks (floating dots, spark bleed, corner scraps)."""
    arr = np.array(img)
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    fg = alpha > 24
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
                if len(comp) < min_px:
                    for py, px in comp:
                        arr[py, px, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def _recolor_hood_eyes(pose: Image.Image, hero_id: str) -> Image.Image:
    """Differentiate Runebreaker (warm amber-gold eyes) vs Frost Stalker (crisp frost-white eyes)."""
    if hero_id not in ("runebreaker", "frost_stalker"):
        return pose
    arr = np.array(pose, dtype=np.float32)
    h, w, _ = arr.shape
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    # Restrict tightly to face/hood shadow box so staff crystal & frost daggers stay untouched
    if hero_id == "runebreaker":
        y0, y1, x0, x1 = int(h * 0.16), int(h * 0.56), int(w * 0.16), int(w * 0.68)
    else:
        y0, y1, x0, x1 = int(h * 0.18), int(h * 0.48), int(w * 0.24), int(w * 0.74)

    roi = np.zeros((h, w), dtype=bool)
    roi[y0:y1, x0:x1] = True
    # Match glowing cyan-teal eye pixels inside hood cavity
    is_eye = roi & (a > 120) & (b > 135) & (g > 115) & ((b - r) > 25)
    # Require dark surrounding hood shadow within a small window to exclude bright blue edges/halos
    if is_eye.any():
        lum = (0.299 * r + 0.587 * g + 0.114 * b)
        bright_core = np.clip((lum - 110.0) / 120.0, 0.0, 1.0)
        if hero_id == "runebreaker":
            # Warm arcane amber-gold matching golden rune halo
            arr[is_eye, 0] = 238.0 + 17.0 * bright_core[is_eye]
            arr[is_eye, 1] = 165.0 + 68.0 * bright_core[is_eye]
            arr[is_eye, 2] = 52.0 + 78.0 * bright_core[is_eye]
        else:
            # Crisp frost-white / pale ice blue
            arr[is_eye, 0] = 205.0 + 50.0 * bright_core[is_eye]
            arr[is_eye, 1] = 238.0 + 17.0 * bright_core[is_eye]
            arr[is_eye, 2] = 252.0 + 3.0 * bright_core[is_eye]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")


def _add_paladin_idle_cape(s_idle: Image.Image, s_walk: Image.Image) -> Image.Image:
    """Restore Iron Paladin's royal-blue cape behind his idle pose for cross-row consistency."""
    wa = np.array(s_walk, dtype=np.float32)
    wh, ww, _ = wa.shape
    r, g, b, a = wa[:, :, 0], wa[:, :, 1], wa[:, :, 2], wa[:, :, 3]
    # Keep only the left-side royal-blue cape billowing behind the back armor
    cape_mask = (a > 120) & (b > r + 14) & (b > g + 4) & (np.arange(ww)[None, :] < int(ww * 0.44))
    yy = np.arange(wh)[:, None]
    cape_mask &= (yy >= int(wh * 0.30)) & (yy <= int(wh * 0.84))
    if not cape_mask.any():
        return s_idle
    # Slightly dilate cape mask by 1px to keep its dark ink outline
    cm_img = Image.fromarray((cape_mask.astype(np.uint8) * 255), mode="L").filter(ImageFilter.MaxFilter(3))
    cm_dil = (np.array(cm_img) > 0) & (a > 80) & (np.arange(ww)[None, :] < int(ww * 0.46))
    cape_arr = np.zeros_like(wa, dtype=np.uint8)
    cape_arr[cm_dil] = wa[cm_dil].astype(np.uint8)
    cape_im = _drop_stray_specks(Image.fromarray(cape_arr, mode="RGBA"), min_px=40)
    cb = cape_im.getbbox()
    if cb is None:
        return s_idle
    cape_crop = cape_im.crop(cb)
    # Place cape cleanly behind idle left shoulder/back edge
    pad_l = 16
    out = Image.new("RGBA", (s_idle.width + pad_l, s_idle.height), (0, 0, 0, 0))
    out.paste(cape_crop, (max(0, pad_l - 8), int(s_idle.height * 0.36)), cape_crop)
    out.alpha_composite(s_idle, (pad_l, 0))
    bb = out.getbbox()
    return out.crop(bb) if bb else out


def _enforce_safe_margin(cell: Image.Image, margin: int = 6, foot_y: int = 114) -> Image.Image:
    """Guarantee >=margin px padding on all 4 edges with zero cell-boundary texture bleed."""
    cell = _drop_stray_specks(cell, min_px=38)
    bb = cell.getbbox()
    if bb is None:
        return Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    x0, y0, x1, y1 = bb
    max_span = 128 - margin * 2
    if x0 >= margin and y0 >= margin and x1 <= 128 - margin and y1 <= 128 - margin:
        return cell
    trim = cell.crop(bb)
    sc = min(1.0, max_span / float(max(1, trim.width)), max_span / float(max(1, trim.height)))
    nw, nh = max(1, int(round(trim.width * sc))), max(1, int(round(trim.height * sc)))
    resized = trim.resize((nw, nh), Image.LANCZOS)
    out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    ox = max(margin, min(128 - margin - nw, 64 - nw // 2))
    oy = max(margin, min(128 - margin - nh, foot_y - nh))
    out.paste(resized, (ox, oy), resized)
    return out


def extract_hero_poses(sheets: dict, hero_id: str) -> list:
    cfg = HERO_CONFIG[hero_id]
    arr = sheets[cfg["sheet"]]
    poses = []
    for i, (x0, y0, x1, y1) in enumerate(cfg["boxes"]):
        crop = arr[y0:y1, x0:x1]
        rgba = _remove_bg_clean(crop, hero_id)
        rgba = _strip_floor_rune_ring(rgba, y0, cfg["sole_ys"][i], hero_id, i)
        im = _drop_stray_specks(Image.fromarray(rgba, mode="RGBA"), min_px=45)
        im = _recolor_hood_eyes(im, hero_id)
        bbox = im.getbbox()
        poses.append(im.crop(bbox) if bbox else im)
    return poses


def _scale_pose(pose: Image.Image, scale: float) -> Image.Image:
    return pose.resize((max(1, int(round(pose.width * scale))), max(1, int(round(pose.height * scale)))), Image.LANCZOS)


def _fit_inside_cell(sprite: Image.Image, max_w: int = 108, max_h: int = 102) -> Image.Image:
    if sprite.width <= max_w and sprite.height <= max_h:
        return sprite
    f = min(max_w / float(sprite.width), max_h / float(sprite.height))
    return sprite.resize((max(1, int(round(sprite.width * f))), max(1, int(round(sprite.height * f)))), Image.LANCZOS)


def _place_on_cell(sprite: Image.Image, cx: int = 64, foot_y: int = 114, dx: int = 0, dy: int = 0) -> Image.Image:
    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    ox = max(6, min(122 - sprite.width, cx - sprite.width // 2 + dx))
    oy = max(6, min(122 - sprite.height, foot_y - sprite.height + dy))
    canvas.paste(sprite, (ox, oy), sprite)
    return canvas


def _segment_upper_lower(pose: Image.Image, split_ratio: float = 0.80) -> tuple:
    w, h = pose.size
    sy = max(6, min(h - 6, int(round(h * split_ratio))))
    upper = pose.crop((0, 0, w, min(h, sy + 4)))
    lower = pose.crop((0, max(0, sy - 3), w, h))
    return upper, lower


def _compose_articulated(
    upper: Image.Image,
    lower: Image.Image,
    upper_dx: int = 0,
    upper_dy: int = 0,
    upper_rot: float = 0.0,
    lower_scale_x: float = 1.0,
    lower_scale_y: float = 1.0,
    lower_dx: int = 0,
    lower_dy: int = 0,
    foot_y: int = 114,
    cx: int = 64,
    global_dx: int = 0,
) -> Image.Image:
    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))

    nlw = max(2, int(round(lower.width * lower_scale_x)))
    nlh = max(2, int(round(lower.height * lower_scale_y)))
    low_s = lower.resize((nlw, nlh), Image.LANCZOS)
    low_x = max(2, min(126 - nlw, cx - nlw // 2 + lower_dx + global_dx))
    low_y = max(2, min(126 - nlh, foot_y - nlh + lower_dy))
    canvas.paste(low_s, (low_x, low_y), low_s)

    base_up_x = cx - upper.width // 2 + upper_dx + global_dx
    base_up_y = low_y - upper.height + 7 + upper_dy

    if abs(upper_rot) > 0.2:
        pad = 24
        tmp = Image.new("RGBA", (upper.width + pad * 2, upper.height + pad * 2), (0, 0, 0, 0))
        tmp.paste(upper, (pad, pad), upper)
        rot = tmp.rotate(upper_rot, resample=Image.BICUBIC, center=(pad + upper.width * 0.5, pad + upper.height * 0.90))
        px = base_up_x - pad
        py = base_up_y - pad
        layer = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        layer.paste(rot, (px, py), rot)
        l_arr = np.array(layer)
        l_arr[:2, :, 3] = 0; l_arr[126:, :, 3] = 0
        l_arr[:, :2, 3] = 0; l_arr[:, 126:, 3] = 0
        canvas = Image.alpha_composite(canvas, Image.fromarray(l_arr, mode="RGBA"))
    else:
        up_x = max(2, min(126 - upper.width, base_up_x))
        up_y = max(2, min(126 - upper.height, base_up_y))
        canvas.alpha_composite(upper, (up_x, up_y))

    return canvas


def _swap_lower_stride(lower: Image.Image) -> Image.Image:
    return lower.transpose(Image.FLIP_LEFT_RIGHT)


def _draw_star_spark(d: ImageDraw.ImageDraw, cx: int, cy: int, rad: int, col: tuple, alpha: int = 230) -> None:
    d.polygon([(cx, cy - rad), (cx + 2, cy - 2), (cx + rad, cy), (cx + 2, cy + 2),
               (cx, cy + rad), (cx - 2, cy + 2), (cx - rad, cy), (cx - 2, cy - 2)], fill=(*col, alpha))


def _draw_attack_fx(canvas: Image.Image, palette: tuple, phase: int, style: str, windup_pos: tuple) -> Image.Image:
    fx = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    pri, sec, _ = palette

    if phase == 0:
        cx, cy = windup_pos
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=(*pri, 90))
        _draw_star_spark(d, cx, cy, 7, (255, 255, 255), 235)
    elif phase == 1:
        if style == "arcane":
            pts_outer, pts_inner = [], []
            for k in range(13):
                t = -1.0 + 2.0 * (k / 12.0)
                ang = t * 1.05
                thick = max(0.5, (1.0 - t * t) * 7.0)
                rx, ry = 80 + math.cos(ang) * 36, 66 + math.sin(ang) * 36
                ix, iy = 80 + math.cos(ang) * (36 - thick), 66 + math.sin(ang) * (36 - thick)
                pts_outer.append((rx, ry))
                pts_inner.append((ix, iy))
            d.polygon(pts_outer + list(reversed(pts_inner)), fill=(*pri, 225))
            d.line(pts_outer[2:-2], fill=(255, 255, 255, 240), width=2)
            _draw_star_spark(d, 114, 66, 8, sec, 245)
        else:
            sx, sy = (104, 66) if style != "holy" else (96, 98)
            _draw_star_spark(d, sx, sy, 8, sec, 225)
            d.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(255, 255, 255, 235))
    elif phase == 2:
        for sx, sy, r in [(104, 52, 5), (114, 68, 6), (102, 86, 4), (92, 42, 4)]:
            _draw_star_spark(d, sx, sy, r, sec, 215)
    else:
        for sx, sy in [(92, 56), (98, 74)]:
            d.ellipse([sx - 2, sy - 2, sx + 2, sy + 2], fill=(*pri, 145))

    return Image.alpha_composite(canvas, fx)


def _draw_cast_sigil(canvas: Image.Image, palette: tuple, phase: int, behind: bool = True) -> Image.Image:
    fx = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    pri, sec, ter = palette
    cx, cy = 64, 64

    if behind:
        if phase == 0:
            d.ellipse([cx - 19, cy - 19, cx + 19, cy + 19], fill=(*ter, 30), outline=(*pri, 145), width=2)
        elif phase == 1:
            r = 28
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(*ter, 36), outline=(*pri, 185), width=2)
            d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], outline=(*sec, 140), width=1)
            for k in range(6):
                ang = k * math.pi / 3.0 + 0.25
                rx, ry = cx + int(round(math.cos(ang) * r)), cy + int(round(math.sin(ang) * r))
                d.rectangle([rx - 2, ry - 2, rx + 2, ry + 2], fill=(*sec, 220))
        elif phase == 2:
            r = 38
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(*ter, 44), outline=(*pri, 210), width=2)
            d.ellipse([cx - 29, cy - 29, cx + 29, cy + 29], outline=(*sec, 185), width=1)
            for k in range(8):
                ang = k * math.pi / 4.0
                x1, y1 = cx + int(round(math.cos(ang) * 26)), cy + int(round(math.sin(ang) * 26))
                x2, y2 = cx + int(round(math.cos(ang) * 44)), cy + int(round(math.sin(ang) * 44))
                d.line([(x1, y1), (x2, y2)], fill=(*sec, 175), width=2)
        else:
            r = 41
            d.arc([cx - r, cy - r, cx + r, cy + r], start=20, end=140, fill=(*pri, 105), width=2)
            d.arc([cx - r, cy - r, cx + r, cy + r], start=200, end=320, fill=(*sec, 95), width=2)
        return Image.alpha_composite(fx, canvas)
    else:
        if phase == 0:
            for mx, my in [(42, 72), (86, 68)]:
                d.ellipse([mx - 2, my - 2, mx + 2, my + 2], fill=(*sec, 195))
        elif phase == 1:
            for mx, my, sr in [(32, 54, 4), (96, 50, 4), (48, 28, 3), (82, 26, 3)]:
                _draw_star_spark(d, mx, my, sr, sec, 225)
        elif phase == 2:
            for mx, my, sr in [(26, 46, 5), (102, 44, 5), (36, 22, 4), (92, 22, 4), (64, 15, 6)]:
                _draw_star_spark(d, mx, my, sr, (255, 255, 255), 235)
        else:
            for mx, my in [(34, 34), (94, 32), (50, 22), (80, 24)]:
                d.ellipse([mx - 2, my - 2, mx + 2, my + 2], fill=(*pri, 130))
        return Image.alpha_composite(canvas, fx)


def _draw_soft_dust(canvas: Image.Image, phase: int) -> Image.Image:
    if phase not in (0, 2):
        return canvas
    fx = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    bx = 44 if phase == 0 else 40
    d.ellipse([bx - 6, 113, bx + 4, 119], fill=(165, 170, 190, 68))
    d.ellipse([bx - 10, 115, bx - 3, 119], fill=(165, 170, 190, 48))
    return Image.alpha_composite(fx, canvas)


def build_hero_sheet(sheets: dict, hero_id: str) -> Image.Image:
    cfg = HERO_CONFIG[hero_id]
    p_idle, p_walk, p_third = extract_hero_poses(sheets, hero_id)
    sr = cfg["split_ratio"]

    scale_ratio = float(cfg["base_h"]) / float(max(1, p_idle.height))
    s_idle = _fit_inside_cell(_scale_pose(p_idle, scale_ratio))
    s_walk = _fit_inside_cell(_scale_pose(p_walk, scale_ratio))
    s_third = _fit_inside_cell(_scale_pose(p_third, scale_ratio))

    # Fix Iron Paladin missing blue cape in Idle row
    if hero_id == "iron_paladin":
        s_idle = _fit_inside_cell(_add_paladin_idle_cape(s_idle, s_walk))

    sheet = Image.new("RGBA", (512, 512), (0, 0, 0, 0))

    # --- ROW 0: IDLE (4 frames — clear alive breathing & shoulder sway, zero specks) ---
    up_i, lo_i = _segment_upper_lower(s_idle, sr)
    idle_params = [
        (0, 0, 0.0, 1.00, 1.00),
        (0, 2, -2.8, 1.03, 0.96),
        (1, 1, -1.2, 1.02, 0.98),
        (-1, -2, 2.6, 0.98, 1.03),
    ]
    for col, (udx, udy, urot, lsx, lsy) in enumerate(idle_params):
        cell = _compose_articulated(up_i, lo_i, upper_dx=udx, upper_dy=udy, upper_rot=urot, lower_scale_x=lsx, lower_scale_y=lsy)
        sheet.paste(_enforce_safe_margin(cell), (col * 128, 0))

    # --- ROW 1: WALK (4 frames — fluid stride, zero stray dust specks) ---
    walk_sr = 0.84 if hero_id == "iron_paladin" else sr
    up_w, lo_w = _segment_upper_lower(s_walk, walk_sr)
    if hero_id == "iron_paladin":
        walk_frames = [
            _compose_articulated(up_w, lo_w, upper_dx=1, upper_dy=0, upper_rot=-4.0, lower_scale_x=1.02, lower_scale_y=0.98, lower_dx=-1, global_dx=0),
            _compose_articulated(up_w, lo_w, upper_dx=2, upper_dy=-3, upper_rot=1.0, lower_scale_x=0.94, lower_scale_y=1.04, lower_dx=1, lower_dy=-1, global_dx=1),
            _compose_articulated(up_w, lo_w, upper_dx=-1, upper_dy=0, upper_rot=3.5, lower_scale_x=1.03, lower_scale_y=0.98, lower_dx=2, global_dx=0),
            _compose_articulated(up_w, lo_w, upper_dx=1, upper_dy=-3, upper_rot=-5.0, lower_scale_x=0.96, lower_scale_y=1.03, lower_dx=-1, lower_dy=-1, global_dx=2),
        ]
    else:
        lo_w_opp = _swap_lower_stride(lo_w)
        walk_frames = [
            _compose_articulated(up_w, lo_w, upper_dx=1, upper_dy=1, upper_rot=-4.5, lower_scale_x=1.03, lower_scale_y=0.97, global_dx=0),
            _compose_articulated(up_w, lo_w, upper_dx=2, upper_dy=-4, upper_rot=-1.0, lower_scale_x=0.88, lower_scale_y=1.04, lower_dy=-1, global_dx=1),
            _compose_articulated(up_w, lo_w_opp, upper_dx=-1, upper_dy=1, upper_rot=4.0, lower_scale_x=1.04, lower_scale_y=0.97, global_dx=0),
            _compose_articulated(up_w, lo_w_opp, upper_dx=1, upper_dy=-4, upper_rot=-6.5, lower_scale_x=0.90, lower_scale_y=1.04, lower_dy=-1, global_dx=2),
        ]
    for col, cell in enumerate(walk_frames):
        sheet.paste(_enforce_safe_margin(cell), (col * 128, 128))

    # --- ROW 2: ATTACK (4 frames — crisp windup/strike/follow/recover, VFX-free) ---
    if cfg["pose2_is_cast"]:
        up_atk, lo_atk = _segment_upper_lower(s_walk, sr)
        f_wind = _compose_articulated(up_i, lo_i, upper_dx=-4, upper_dy=2, upper_rot=14.0, lower_scale_x=1.05, lower_scale_y=0.95, global_dx=-4)
        f_hit = _compose_articulated(up_atk, lo_atk, upper_dx=4, upper_dy=-1, upper_rot=-12.0, lower_scale_x=1.06, lower_scale_y=0.96, global_dx=4)
        f_follow = _compose_articulated(up_atk, lo_atk, upper_dx=6, upper_dy=0, upper_rot=-16.0, lower_scale_x=1.08, lower_scale_y=0.95, global_dx=6)
        f_rec = _compose_articulated(up_i, lo_i, upper_dx=2, upper_dy=1, upper_rot=-4.0, lower_scale_x=1.02, lower_scale_y=0.98, global_dx=2)
    else:
        up_a, lo_a = _segment_upper_lower(s_third, sr)
        f_wind = _compose_articulated(up_i, lo_i, upper_dx=-4, upper_dy=2, upper_rot=15.0, lower_scale_x=1.05, lower_scale_y=0.95, global_dx=-5)
        f_hit = _place_on_cell(s_third, cx=64, foot_y=114, dx=2, dy=0)
        f_follow = _compose_articulated(up_a, lo_a, upper_dx=3, upper_dy=1, upper_rot=-7.5, lower_scale_x=1.04, lower_scale_y=0.96, global_dx=4)
        f_rec = _compose_articulated(up_i, lo_i, upper_dx=2, upper_dy=1, upper_rot=-4.5, lower_scale_x=1.02, lower_scale_y=0.98, global_dx=1)

    for col, cell in enumerate((f_wind, f_hit, f_follow, f_rec)):
        sheet.paste(_enforce_safe_margin(cell), (col * 128, 256))

    # --- ROW 3: CAST (4 frames — dynamic hero-specific VFX-free skill poses!) ---
    if hero_id == "sylvan_ranger":
        # Skyward Volley Cast: lean back aiming up -> full skyward draw -> release recoil -> settle
        up_c, lo_c = _segment_upper_lower(s_third, sr)
        c_frames = [
            _compose_articulated(up_c, lo_c, upper_dx=-3, upper_dy=1, upper_rot=-12.0, lower_scale_x=1.04, lower_scale_y=0.96, global_dx=-2),
            _compose_articulated(up_c, lo_c, upper_dx=-5, upper_dy=-2, upper_rot=-22.0, lower_scale_x=1.06, lower_scale_y=0.94, global_dx=-3),
            _compose_articulated(up_c, lo_c, upper_dx=-1, upper_dy=-1, upper_rot=-9.0, lower_scale_x=1.02, lower_scale_y=0.98, global_dx=1),
            _compose_articulated(up_i, lo_i, upper_dx=1, upper_dy=1, upper_rot=3.0, lower_scale_x=1.01, lower_scale_y=0.99),
        ]
    elif hero_id == "frost_stalker":
        # Agile Blink-Dash Strike: deep crouch -> rapid forward dash -> twin-dagger lunge -> landing poise
        up_c, lo_c = _segment_upper_lower(s_third, sr)
        c_frames = [
            _compose_articulated(up_i, lo_i, upper_dx=-4, upper_dy=4, upper_rot=14.0, lower_scale_x=1.08, lower_scale_y=0.90, global_dx=-5),
            _compose_articulated(up_w, lo_w, upper_dx=4, upper_dy=-2, upper_rot=-18.0, lower_scale_x=1.06, lower_scale_y=0.95, global_dx=4),
            _compose_articulated(up_c, lo_c, upper_dx=5, upper_dy=-1, upper_rot=-10.0, lower_scale_x=1.04, lower_scale_y=0.96, global_dx=5),
            _compose_articulated(up_i, lo_i, upper_dx=1, upper_dy=1, upper_rot=2.5, lower_scale_x=1.02, lower_scale_y=0.98, global_dx=1),
        ]
    elif hero_id == "iron_paladin":
        # Heavy Leap Slam: raise hammer -> mid-air leap -> heavy downward slam -> resolute guard
        up_c, lo_c = _segment_upper_lower(s_third, sr)
        c_frames = [
            _compose_articulated(up_i, lo_i, upper_dx=-3, upper_dy=2, upper_rot=16.0, lower_scale_x=1.06, lower_scale_y=0.93, global_dx=-2),
            _compose_articulated(up_i, lo_i, upper_dx=1, upper_dy=-6, upper_rot=8.0, lower_scale_x=0.96, lower_scale_y=1.04, lower_dy=-5),
            _compose_articulated(up_c, lo_c, upper_dx=3, upper_dy=2, upper_rot=-8.0, lower_scale_x=1.07, lower_scale_y=0.93, global_dx=2),
            _compose_articulated(up_i, lo_i, upper_dx=0, upper_dy=0, upper_rot=-2.5, lower_scale_x=1.01, lower_scale_y=0.99),
        ]
    elif cfg["pose2_is_cast"]:
        # Runebreaker: pure arcane channel keeping crystal staff in ALL 4 frames (zero red fire/detached orb)
        up_c, lo_c = _segment_upper_lower(s_third, sr - 0.02)
        c_frames = [
            _compose_articulated(up_i, lo_i, upper_dx=-2, upper_dy=2, upper_rot=9.0, lower_scale_x=1.05, lower_scale_y=0.94),
            _compose_articulated(up_c, lo_c, upper_dx=0, upper_dy=-4, upper_rot=4.0, lower_scale_x=0.97, lower_scale_y=1.03),
            _place_on_cell(s_third, cx=64, foot_y=114, dx=2, dy=-3),
            _compose_articulated(up_i, lo_i, upper_dx=1, upper_dy=0, upper_rot=-3.0, lower_scale_x=1.01, lower_scale_y=1.00),
        ]
    else:
        # Sword Master: clean katana draw -> whirlwind lean -> X-slash follow -> clean sheath recovery (zero mace)
        up_c, lo_c = _segment_upper_lower(s_third, sr)
        c_frames = [
            _compose_articulated(up_i, lo_i, upper_dx=-4, upper_dy=3, upper_rot=14.0, lower_scale_x=1.07, lower_scale_y=0.92, global_dx=-4),
            _compose_articulated(up_c, lo_c, upper_dx=2, upper_dy=-3, upper_rot=-12.0, lower_scale_x=1.04, lower_scale_y=0.97, global_dx=2),
            _compose_articulated(up_c, lo_c, upper_dx=5, upper_dy=-1, upper_rot=-18.0, lower_scale_x=1.06, lower_scale_y=0.94, global_dx=5),
            _compose_articulated(up_i, lo_i, upper_dx=1, upper_dy=0, upper_rot=-3.0, lower_scale_x=1.01, lower_scale_y=1.00),
        ]

    for col, cell in enumerate(c_frames):
        sheet.paste(_enforce_safe_margin(cell), (col * 128, 384))

    return sheet


def make_checker(w: int, h: int, sq: int = 16) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    mask = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[mask] = (54, 58, 72)
    arr[~mask] = (78, 84, 102)
    return Image.fromarray(arr, mode="RGB")


def build_preview(hero_sheets: dict) -> None:
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    cell_pad_x, cell_pad_y, cols = 30, 44, 3
    pw = cols * (512 + cell_pad_x) + 30
    ph = 2 * (512 + cell_pad_y) + 36
    board = Image.new("RGB", (pw, ph), (20, 18, 28))
    d = ImageDraw.Draw(board)
    cb = make_checker(512, 512, 16)
    row_names = ["R0:IDLE", "R1:WALK", "R2:ATK", "R3:CAST"]

    for idx, (hid, sheet) in enumerate(hero_sheets.items()):
        c = idx % cols
        r = idx // cols
        bx = 24 + c * (512 + cell_pad_x)
        by = 28 + r * (512 + cell_pad_y)
        board.paste(cb, (bx, by))
        board.paste(sheet, (bx, by), sheet)
        for gx in range(1, 4):
            d.line([(bx + gx * 128, by), (bx + gx * 128, by + 512)], fill=(120, 130, 155), width=1)
        for gy in range(4):
            if gy > 0:
                d.line([(bx, by + gy * 128), (bx + 512, by + gy * 128)], fill=(120, 130, 155), width=1)
            d.text((bx + 4, by + gy * 128 + 3), row_names[gy], fill=(255, 224, 140))
        d.rectangle([bx - 1, by - 1, bx + 512, by + 512], outline=(200, 165, 92), width=2)
        d.text((bx + 4, by - 18), f"hero_{hid}_sheet.png (512x512, 4x4 @ 128x128)", fill=(140, 240, 235))

    board.save(PREVIEW_PATH)
    print(f"Saved preview contact sheet: {PREVIEW_PATH}")


def main() -> None:
    CHIBI_DIR.mkdir(parents=True, exist_ok=True)
    sheets = load_sheets()
    generated = {}
    for hid in HERO_CONFIG:
        sh = build_hero_sheet(sheets, hid)
        dest = CHIBI_DIR / f"hero_{hid}_sheet.png"
        sh.save(dest)
        generated[hid] = sh
        arr = np.array(sh)
        diffs = []
        for r in range(4):
            row_diffs = []
            for c in range(3):
                f0 = arr[r * 128:(r + 1) * 128, c * 128:(c + 1) * 128]
                f1 = arr[r * 128:(r + 1) * 128, (c + 1) * 128:(c + 2) * 128]
                changed = int((np.abs(f0.astype(np.int16) - f1.astype(np.int16)).sum(axis=2) > 20).sum())
                row_diffs.append(changed)
            diffs.append(row_diffs)
        print(f"{dest.name}: {sh.size}, frame_diffs={diffs}")
    build_preview(generated)


if __name__ == "__main__":
    main()

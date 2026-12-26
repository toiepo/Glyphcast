"""Generate clean multi-frame Dark Fantasy Anime Enemy (512x256) & Boss (640x320) sprite sheets.

Deterministic, 100% offline PIL + numpy pipeline:
  1. Re-extracts clean enemy & boss poses from the approved Art Bible concept sheets
     with ink-barrier exterior floodfill + enclosed-hole fill (0 Sniper hood holes,
     0 Bomber bomb holes, 0 Hex Weaver neck holes, 0 Goblin torso holes, intact
     Archlich crown/shoulders), neighbor-pose/plaque erase masks, and hue-aware
     floor-ring/shadow stripping.
  2. Uses per-unit intact upper-body preservation (shield/tail/loincloth/hammer
     never sliced) + independent left/right leg articulation for legged units, and
     whole-body hover/sway + spectral wisps for floating casters (0 horizontal slits).
  3. Anchors enemies at (x=64, y=118) in 128x128 cells (512x256, 4x2) and bosses at
     (x=80, y=148) in 160x160 cells (640x320, 4x2) with >=2px transparent outer margin.
  4. Saves 5 enemy sheets + 2 boss sheets + build/enemy_boss_sheets_preview.png.
"""

from collections import deque
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")
ROOT = Path(r"d:\Project\Game\Glyphcast")
CHIBI_DIR = ROOT / "assets" / "sprites" / "chibi"
PREVIEW_PATH = ROOT / "build" / "enemy_boss_sheets_preview.png"

SHEETS = {
    "rune_gob": ART_DIR / "glyphcast_chibi_concept_sheet_1798248765611.jpg",
    "enemies4": ART_DIR / "dungeon_enemies_concept_sheet_1798249439245.jpg",
    "boss_merch": ART_DIR / "bosses_merchant_concept_sheet_1798249443431.jpg",
}

ENEMY_CONFIG = {
    "goblin": {
        "sheet": "rune_gob",
        "poses": [
            (788, 438, 965, 672, []),
            (992, 438, 1265, 672, []),
        ],
        "sole_ys": [650, 651],
        "floor_kind": "purple_ring",
        "base_h": 84,
        "palette": ((255, 118, 68), (255, 224, 132), (218, 52, 48)),
        "style": "goblin",
        "windup_spark": (42, 66),
        "mode": "legged",
        "leg_y": 0.78,
        "waist_y": 0.85,
        "leg_mid": 0.48,
        "keep_x_right": 1.0,
        "keep_x_left": 0.0,
    },
    "shielder": {
        "sheet": "enemies4",
        "poses": [
            (68, 304, 288, 485, []),
            (64, 502, 298, 685, []),
        ],
        "sole_ys": [472, 671],
        "floor_kind": "dark_shadow",
        "base_h": 90,
        "palette": ((255, 206, 98), (255, 132, 62), (255, 245, 205)),
        "style": "shielder",
        "windup_spark": (78, 68),
        "mode": "legged",
        "leg_y": 0.78,
        "waist_y": 0.90,
        "leg_mid": 0.44,
        # Keep entire right-side shield (x >= 0.76*w) 100% intact on upper body without slicing front boot!
        "keep_x_right": 0.76,
        "keep_x_left": 0.0,
    },
    "sniper": {
        "sheet": "enemies4",
        "poses": [
            # Extra top padding (y0=294) so hood peak ink outline never touches crop edge
            (395, 294, 632, 485, []),
            (392, 502, 662, 685, []),
        ],
        "sole_ys": [472, 671],
        "floor_kind": "dark_shadow",
        "base_h": 88,
        "palette": ((255, 68, 92), (255, 195, 165), (185, 28, 62)),
        "style": "sniper",
        "windup_spark": (92, 70),
        "mode": "legged",
        "leg_y": 0.78,
        "waist_y": 0.86,
        "leg_mid": 0.48,
        "keep_x_right": 0.72,
        "keep_x_left": 0.0,
    },
    "bomber": {
        "sheet": "enemies4",
        "poses": [
            (728, 292, 932, 485, []),
            # Start at y0=502 to exclude the clipped "RUN" label above the ignite flame (abs_y<=498)
            (712, 502, 932, 685, []),
        ],
        "sole_ys": [473, 673],
        "floor_kind": "dark_shadow",
        "base_h": 92,
        "palette": ((255, 148, 52), (255, 228, 125), (235, 62, 34)),
        "style": "bomber",
        "windup_spark": (56, 36),
        "mode": "legged",
        "leg_y": 0.76,
        "waist_y": 0.87,
        "leg_mid": 0.48,
        "keep_x_right": 1.0,
        # Keep tail (x <= 0.28*w) intact on upper body!
        "keep_x_left": 0.26,
    },
    "hex_weaver": {
        "sheet": "enemies4",
        "poses": [
            (1050, 304, 1272, 486, []),
            # Start at y0=502 to exclude the clipped "FLOAT" label above the staff flame (abs_y<=498)
            (1045, 502, 1292, 685, []),
        ],
        "sole_ys": [473, 671],
        "floor_kind": "purple_mist",
        "base_h": 90,
        "palette": ((205, 96, 255), (242, 192, 255), (126, 48, 196)),
        "style": "hex_weaver",
        "windup_spark": (92, 48),
        "mode": "floating",
    },
}

BOSS_CONFIG = {
    "iron_warden": {
        "sheet": "boss_merch",
        "poses": [
            (66, 352, 292, 558, [(132, 158, 226, 206), (196, 150, 226, 206), (209, 44, 226, 94)]),
            (200, 502, 422, 706, [(0, 0, 14, 56)]),
        ],
        "sole_ys": [548, 688],
        "floor_kind": "warden_slam",
        "base_h": 120,
        "palette": ((255, 138, 54), (255, 224, 128), (222, 56, 36)),
        "style": "iron_warden",
        "windup_spark": (118, 48),
        "mode": "legged",
        "leg_y": 0.78,
        "waist_y": 0.87,
        "leg_mid": 0.44,
        # Keep hammer (x >= 0.65*w) & center loincloth intact on upper body!
        "keep_x_right": 0.65,
        "keep_x_left": 0.0,
        "loincloth_x": (0.39, 0.50),
    },
    "archlich": {
        "sheet": "boss_merch",
        "poses": [
            (474, 340, 658, 556, [(165, 165, 184, 216)]),
            # Erase top-left HOVER staff, far-left stray robe scraps, and left SOUL NOVA plaque
            (604, 458, 888, 708, [(0, 0, 40, 62), (0, 60, 26, 160), (0, 158, 48, 200)]),
        ],
        "sole_ys": [551, 693],
        "floor_kind": "archlich_mist",
        "base_h": 124,
        "palette": ((118, 212, 255), (198, 132, 255), (84, 72, 212)),
        "style": "archlich",
        "windup_spark": (114, 42),
        "mode": "floating",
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


def _remove_bg_clean(rgb: np.ndarray, unit_id: str, erases: list) -> np.ndarray:
    h, w, _ = rgb.shape
    bg = _estimate_bg_field(rgb)
    dist = np.linalg.norm(rgb - bg, axis=2)
    min_c = rgb.min(axis=2)
    mean_c = rgb.mean(axis=2)
    bg_mean = bg.mean(axis=2)
    # Anti-aliased dark ink barrier (catches sniper hood outline cleanly without catching flat bg)
    is_ink = (min_c <= 18.0) & (mean_c <= 25.0) & (mean_c < bg_mean - 6.5)

    gx = np.zeros((h, w), dtype=np.float32)
    gy = np.zeros((h, w), dtype=np.float32)
    gx[:, 1:] = np.linalg.norm(rgb[:, 1:] - rgb[:, :-1], axis=2)
    gy[1:, :] = np.linalg.norm(rgb[1:, :] - rgb[:-1, :], axis=2)
    grad = np.maximum(gx, gy)

    thresh = 22.0 if unit_id == "sniper" else 25.5
    grad_lim = 14.0 if unit_id == "sniper" else 22.0
    is_bg_cand = (dist < thresh) & (~is_ink) & (grad < grad_lim)

    # Lower floor shadow / mist fade zone
    y_floor_fade = int(h * (0.82 if unit_id in BOSS_CONFIG else 0.78))
    is_bg_cand[y_floor_fade:, :] |= (
        (dist[y_floor_fade:, :] < 34.0)
        & (mean_c[y_floor_fade:, :] < 54.0)
        & (~is_ink[y_floor_fade:, :])
        & (grad[y_floor_fade:, :] < 14.0)
    )

    erase_mask = np.zeros((h, w), dtype=bool)
    for (rx0, ry0, rx1, ry1) in erases:
        erase_mask[max(0, ry0):min(h, ry1), max(0, rx0):min(w, rx1)] = True

    visited = erase_mask.copy()
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if (dist[y, x] < thresh * 1.15 or erase_mask[y, x]) and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if (dist[y, x] < thresh * 1.15 or erase_mask[y, x]) and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    ey, ex = np.where(erase_mask)
    for py, px in zip(ey, ex):
        q.append((int(py), int(px)))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Fill ALL enclosed interior holes (0 holes in Sniper hood, Bomber bomb, Hex Weaver neck, Archlich crown)
    fg_solid = _fill_interior_holes(~visited)
    visited = ~fg_solid

    # Targeted geometric cavity punch ONLY in leg/spear gap (never touching Bomber bomb or Sniper hood!)
    b_minus_r = rgb[:, :, 2] - rgb[:, :, 0]
    cav_cand = np.zeros((h, w), dtype=bool)
    y_leg = int(h * 0.74)
    cav_cand[y_leg:, :] |= (
        (~visited[y_leg:, :])
        & (~is_ink[y_leg:, :])
        & (dist[y_leg:, :] < 18.0)
        & (b_minus_r[y_leg:, :] >= 5.0)
        & (mean_c[y_leg:, :] < 50.0)
        & (grad[y_leg:, :] < 15.0)
    )
    if unit_id == "shielder":
        cav_cand[int(h * 0.48):int(h * 0.86), :int(w * 0.54)] |= (
            (~visited[int(h * 0.48):int(h * 0.86), :int(w * 0.54)])
            & (~is_ink[int(h * 0.48):int(h * 0.86), :int(w * 0.54)])
            & (dist[int(h * 0.48):int(h * 0.86), :int(w * 0.54)] < 17.0)
            & (grad[int(h * 0.48):int(h * 0.86), :int(w * 0.54)] < 14.0)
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
                if len(comp) >= 24:
                    for py, px in comp:
                        visited[py, px] = True

    alpha = np.where(visited, 0, 255).astype(np.uint8)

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
        min_keep = 24 if unit_id in ("archlich", "hex_weaver", "bomber") else max(28, int(max_c * 0.006))
        for c in comps:
            if len(c) < min_keep:
                for py, px in c:
                    alpha[py, px] = 0

    eroded = np.array(Image.fromarray(alpha, mode="L").filter(ImageFilter.MinFilter(3)))
    edge = (alpha > 0) & (eroded == 0)
    out_rgb = rgb.copy()
    soft_alpha = alpha.astype(np.float32)

    edge_bg = edge & (dist < 36.0) & (~is_ink)
    factor = np.clip((dist - 14.0) / 22.0, 0.24, 1.0)
    soft_alpha[edge_bg] = factor[edge_bg] * 255.0
    inv_a = np.where(soft_alpha > 25.0, 255.0 / np.maximum(soft_alpha, 1.0), 1.0)
    unmix = bg + (rgb - bg) * inv_a[:, :, None]
    out_rgb[edge_bg] = np.clip(unmix[edge_bg], 0.0, 255.0)

    return np.dstack([out_rgb.astype(np.uint8), soft_alpha.astype(np.uint8)])


def _strip_floor_ring(rgba: np.ndarray, y0_abs: int, sole_y_abs: int, floor_kind: str, pose_idx: int) -> np.ndarray:
    out = rgba.copy()
    h, w, _ = out.shape
    sole_y = min(h - 1, max(10, sole_y_abs - y0_abs))

    if floor_kind == "warden_slam" and pose_idx == 1:
        out[min(h, sole_y + 12):, :, 3] = 0
        return out
    if floor_kind == "archlich_mist" and pose_idx == 1:
        out[min(h, sole_y + 8):, :, 3] = 0
        return out

    if floor_kind == "purple_mist" and pose_idx == 1:
        # Preserve the dark purple jagged robe hem intact above sole_y; only trim bottom shadow/specks
        out[min(h, sole_y + 1):, :, 3] = 0
        span = 6
    else:
        out[min(h, sole_y + 1):, :, 3] = 0
        span = 24 if floor_kind == "purple_ring" else (18 if floor_kind == "purple_mist" else 12)
    floor_top = max(0, sole_y - span)
    sub_rgb = out[floor_top:sole_y + 1, :, :3].astype(np.float32)
    sub_a = out[floor_top:sole_y + 1, :, 3]
    fh, fw, _ = sub_rgb.shape
    r_ch, g_ch, b_ch = sub_rgb[:, :, 0], sub_rgb[:, :, 1], sub_rgb[:, :, 2]
    min_c = sub_rgb.min(axis=2)
    mean_c = sub_rgb.mean(axis=2)
    boot_ink = (sub_a > 50) & (min_c <= 16.0) & (mean_c <= 22.0)

    if floor_kind == "purple_ring":
        floor_hue = (((b_ch - g_ch) >= 5.0) & (mean_c < 112.0)) | ((mean_c < 45.0) & (~boot_ink))
    elif floor_kind == "purple_mist":
        if pose_idx == 1:
            floor_hue = (mean_c < 32.0) & ((b_ch - g_ch) < 6.0) & (~boot_ink)
        else:
            floor_hue = ((b_ch - g_ch) >= 8.0) & (mean_c < 80.0)
    else:
        floor_hue = (mean_c < 46.0) & ((b_ch - r_ch) >= 2.0)

    floor_vis = np.zeros((fh, fw), dtype=bool)
    q = deque()
    for y in range(fh):
        for x in (0, fw - 1):
            floor_vis[y, x] = True
            q.append((y, x))
    for x in range(fw):
        if sub_a[fh - 1, x] == 0 or floor_hue[fh - 1, x]:
            floor_vis[fh - 1, x] = True
            q.append((fh - 1, x))
    tys, txs = np.where(sub_a == 0)
    for ty, tx in zip(tys, txs):
        if not floor_vis[ty, tx]:
            floor_vis[ty, tx] = True
            q.append((int(ty), int(tx)))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < fh and 0 <= nx < fw and not floor_vis[ny, nx]:
                if sub_a[ny, nx] == 0 or (ny >= 2 and floor_hue[ny, nx] and not boot_ink[ny, nx]):
                    floor_vis[ny, nx] = True
                    q.append((ny, nx))

    out[floor_top:sole_y + 1, :, 3][floor_vis] = 0

    alpha = out[:, :, 3]
    fg = alpha > 20
    seen = np.zeros((h, w), dtype=bool)
    for sy in range(max(0, sole_y - 22), h):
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
                if len(comp) < 42:
                    for py, px in comp:
                        out[py, px, 3] = 0
    return out


def extract_unit_poses(sheets: dict, unit_id: str, cfg: dict) -> list:
    arr = sheets[cfg["sheet"]]
    poses = []
    for i, (x0, y0, x1, y1, erases) in enumerate(cfg["poses"]):
        crop = arr[y0:y1, x0:x1]
        rgba = _remove_bg_clean(crop, unit_id, erases)
        rgba = _strip_floor_ring(rgba, y0, cfg["sole_ys"][i], cfg["floor_kind"], i)
        im = Image.fromarray(rgba, mode="RGBA")
        bbox = im.getbbox()
        poses.append(im.crop(bbox) if bbox else im)
    return poses


def _scale_pose(pose: Image.Image, scale: float) -> Image.Image:
    return pose.resize((max(1, int(round(pose.width * scale))), max(1, int(round(pose.height * scale)))), Image.LANCZOS)


def _fit_inside_cell(sprite: Image.Image, cell_size: int, margin: int = 4) -> Image.Image:
    max_dim = cell_size - margin * 2
    if sprite.width <= max_dim and sprite.height <= max_dim:
        return sprite
    f = min(max_dim / float(sprite.width), max_dim / float(sprite.height))
    return sprite.resize((max(1, int(round(sprite.width * f))), max(1, int(round(sprite.height * f)))), Image.LANCZOS)


def _enforce_outer_margin(canvas: Image.Image, margin: int = 2) -> Image.Image:
    arr = np.array(canvas)
    arr[:margin, :, 3] = 0
    arr[-margin:, :, 3] = 0
    arr[:, :margin, 3] = 0
    arr[:, -margin:, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def _place_whole_pose(
    pose: Image.Image,
    cell_size: int,
    cx: int,
    foot_y: int,
    dx: int = 0,
    dy: int = 0,
    rot: float = 0.0,
    scale: float = 1.0,
) -> Image.Image:
    sp = pose if abs(scale - 1.0) < 0.01 else _scale_pose(pose, scale)
    sp = _fit_inside_cell(sp, cell_size, margin=4)
    ox = max(3, min(cell_size - 3 - sp.width, cx - sp.width // 2 + dx))
    oy = max(3, min(cell_size - 3 - sp.height, foot_y - sp.height + dy))

    canvas = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    if abs(rot) > 0.2:
        pad = 24
        tmp = Image.new("RGBA", (sp.width + pad * 2, sp.height + pad * 2), (0, 0, 0, 0))
        tmp.paste(sp, (pad, pad), sp)
        r_im = tmp.rotate(rot, resample=Image.BICUBIC, center=(pad + sp.width * 0.5, pad + sp.height * 0.60))
        canvas.paste(r_im, (ox - pad, oy - pad), r_im)
    else:
        canvas.paste(sp, (ox, oy), sp)
    return _enforce_outer_margin(canvas, 2)


def _split_upper_and_legs(pose: Image.Image, cfg: dict) -> tuple:
    """Segment intact upper body (shield/tail/hammer/loincloth preserved) + independent left/right legs."""
    arr = np.array(pose)
    h, w, _ = arr.shape
    leg_y = int(round(h * cfg["leg_y"]))
    waist_y = int(round(h * cfg["waist_y"]))
    leg_mid = int(round(w * cfg["leg_mid"]))
    kx_r = int(round(w * cfg.get("keep_x_right", 1.0)))
    kx_l = int(round(w * cfg.get("keep_x_left", 0.0)))
    loin = cfg.get("loincloth_x", None)

    # Upper layer: keeps 0..waist_y everywhere, PLUS full-height shield/hammer/tail regions!
    up_arr = arr.copy()
    cut_mask = np.zeros((h, w), dtype=bool)
    cut_mask[waist_y:, kx_l:kx_r] = True
    if loin is not None:
        lx0, lx1 = int(round(w * loin[0])), int(round(w * loin[1]))
        cut_mask[waist_y:min(h, int(round(h * 0.92))), lx0:lx1] = False
    up_arr[cut_mask, 3] = 0
    upper = Image.fromarray(up_arr, mode="RGBA")

    # Left & Right leg layers: start well above waist_y (at leg_y) so they tuck cleanly behind upper!
    # Exclude shield/hammer/tail regions so those never duplicate in the leg layers.
    leg_base = np.zeros_like(arr)
    leg_base[leg_y:, kx_l:kx_r] = arr[leg_y:, kx_l:kx_r]
    if loin is not None:
        lx0, lx1 = int(round(w * loin[0])), int(round(w * loin[1]))
        leg_base[leg_y:, lx0:lx1, 3] = 0

    l_arr = leg_base.copy()
    l_arr[:, leg_mid:, 3] = 0
    r_arr = leg_base.copy()
    r_arr[:, :leg_mid, 3] = 0
    return upper, Image.fromarray(l_arr, mode="RGBA"), Image.fromarray(r_arr, mode="RGBA")


def _compose_legged_pose(
    upper: Image.Image,
    left_leg: Image.Image,
    right_leg: Image.Image,
    cell_size: int,
    cx: int,
    foot_y: int,
    upper_dx: int = 0,
    upper_dy: int = 0,
    upper_rot: float = 0.0,
    l_dx: int = 0,
    l_dy: int = 0,
    r_dx: int = 0,
    r_dy: int = 0,
    global_dx: int = 0,
) -> Image.Image:
    canvas = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    w, h = upper.size
    base_ox = max(3, min(cell_size - 3 - w, cx - w // 2 + global_dx))
    base_oy = max(3, min(cell_size - 3 - h, foot_y - h))

    # Draw left & right legs behind upper body (already aligned to (w, h) frame!)
    for leg, lx, ly in ((left_leg, l_dx, l_dy), (right_leg, r_dx, r_dy)):
        px = max(2 - base_ox, min(cell_size - 2 - w - base_ox, lx))
        py = min(cell_size - 2 - h - base_oy, ly)
        layer = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
        layer.paste(leg, (base_ox + px, base_oy + py), leg)
        canvas = Image.alpha_composite(canvas, layer)

    # Draw upper body cleanly on top (with generous overlap so zero waist slits can ever form!)
    up_x = base_ox + upper_dx
    up_y = base_oy + upper_dy
    if abs(upper_rot) > 0.2:
        pad = 28
        tmp = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
        tmp.paste(upper, (pad, pad), upper)
        rot = tmp.rotate(upper_rot, resample=Image.BICUBIC, center=(pad + w * 0.5, pad + h * 0.84))
        layer = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
        layer.paste(rot, (up_x - pad, up_y - pad), rot)
        canvas = Image.alpha_composite(canvas, layer)
    else:
        layer = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
        layer.paste(upper, (max(2, min(cell_size - 2 - w, up_x)), max(2, min(cell_size - 2 - h, up_y))), upper)
        canvas = Image.alpha_composite(canvas, layer)

    return _enforce_outer_margin(canvas, 2)


def _draw_star_spark(d: ImageDraw.ImageDraw, cx: int, cy: int, rad: int, col: tuple, alpha: int = 230) -> None:
    d.polygon([
        (cx, cy - rad), (cx + 2, cy - 2), (cx + rad, cy), (cx + 2, cy + 2),
        (cx, cy + rad), (cx - 2, cy + 2), (cx - rad, cy), (cx - 2, cy - 2),
    ], fill=(*col, alpha))


def _draw_dust(canvas: Image.Image, cell_size: int, foot_y: int, phase: int, tint: tuple = (155, 162, 185)) -> Image.Image:
    if phase not in (0, 2):
        return canvas
    fx = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    bx = int(cell_size * 0.34) if phase == 0 else int(cell_size * 0.30)
    d.ellipse([bx - 6, foot_y - 5, bx + 5, foot_y + 1], fill=(*tint, 75))
    d.ellipse([bx - 11, foot_y - 3, bx - 3, foot_y + 1], fill=(*tint, 52))
    return Image.alpha_composite(fx, canvas)


def _draw_float_wisps(canvas: Image.Image, cfg: dict, phase: int, cell_size: int) -> Image.Image:
    fx = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    pri, sec, _ = cfg["palette"]
    pts_by_phase = [
        [(26, 86, 3), (cell_size - 24, 62, 3)],
        [(22, 68, 4), (cell_size - 20, 44, 4), (cell_size // 2, 16, 3)],
        [(30, 50, 4), (cell_size - 26, 78, 4), (cell_size // 2 - 14, 18, 3)],
        [(24, 74, 3), (cell_size - 22, 54, 3)],
    ]
    for sx, sy, sr in pts_by_phase[phase]:
        _draw_star_spark(d, sx, sy, sr, pri if sr == 3 else sec, 190)
    return Image.alpha_composite(canvas, _enforce_outer_margin(fx, 2))


def _draw_enemy_attack_fx(canvas: Image.Image, cfg: dict, phase: int, cell_size: int) -> Image.Image:
    fx = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    pri, sec, ter = cfg["palette"]
    style = cfg["style"]
    cx, cy = cfg["windup_spark"]

    if phase == 0:
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(*pri, 95))
        _draw_star_spark(d, cx, cy, 8, (255, 255, 255), 240)
        if style == "sniper":
            d.line([(cx, cy), (cell_size - 8, cy)], fill=(*pri, 175), width=2)
        elif style in ("hex_weaver", "archlich"):
            d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], outline=(*pri, 175), width=2)
    elif phase == 1:
        if style == "goblin":
            _draw_star_spark(d, cell_size - 16, 74, 8, sec, 235)
        elif style == "shielder":
            _draw_star_spark(d, cell_size - 22, 100, 9, sec, 235)
        elif style == "sniper":
            d.line([(84, 72), (cell_size - 6, 72)], fill=(*pri, 230), width=3)
            _draw_star_spark(d, cell_size - 14, 72, 9, (255, 255, 255), 240)
        elif style == "bomber":
            for sx, sy, r in [(36, 24, 7), (90, 26, 6), (64, 14, 8), (44, 42, 5)]:
                _draw_star_spark(d, sx, sy, r, pri, 220)
                _draw_star_spark(d, sx, sy, max(2, r - 3), sec, 240)
        elif style == "hex_weaver":
            d.ellipse([26, 26, 102, 102], outline=(*pri, 140), width=2)
            _draw_star_spark(d, 96, 34, 8, sec, 235)
        elif style == "iron_warden":
            d.arc([24, 88, 146, 152], start=10, end=170, fill=(*pri, 210), width=3)
            _draw_star_spark(d, 122, 134, 10, sec, 245)
        elif style == "archlich":
            d.ellipse([22, 22, 138, 138], outline=(*pri, 150), width=2)
            _draw_star_spark(d, 126, 46, 10, (255, 255, 255), 245)
    elif phase == 2:
        if style == "goblin":
            for sx, sy, r in [(104, 52, 5), (114, 68, 6), (104, 86, 5)]:
                _draw_star_spark(d, sx, sy, r, sec, 225)
        elif style == "shielder":
            for sx, sy, r in [(98, 92, 6), (112, 102, 7), (90, 108, 5)]:
                _draw_star_spark(d, sx, sy, r, sec, 230)
        elif style == "sniper":
            d.line([(68, 70), (116, 70)], fill=(*pri, 135), width=2)
            _draw_star_spark(d, 114, 70, 5, sec, 210)
        elif style == "bomber":
            for sx, sy, r in [(28, 30, 7), (98, 28, 7), (64, 12, 9), (42, 16, 6), (86, 16, 6)]:
                _draw_star_spark(d, sx, sy, r, pri, 225)
                _draw_star_spark(d, sx, sy, max(3, r - 3), (255, 245, 195), 240)
        elif style == "hex_weaver":
            d.ellipse([18, 18, 110, 110], outline=(*sec, 165), width=2)
            d.ellipse([28, 28, 100, 100], outline=(*pri, 120), width=1)
            for sx, sy, r in [(26, 42, 5), (104, 42, 5), (64, 18, 6)]:
                _draw_star_spark(d, sx, sy, r, (255, 240, 255), 235)
        elif style == "iron_warden":
            d.arc([14, 78, 152, 154], start=5, end=175, fill=(*sec, 215), width=3)
            for sx, sy, r in [(36, 136, 7), (132, 132, 8), (116, 116, 6)]:
                _draw_star_spark(d, sx, sy, r, (255, 240, 185), 235)
        elif style == "archlich":
            d.ellipse([14, 14, 146, 146], outline=(*sec, 165), width=2)
            d.ellipse([26, 26, 134, 134], outline=(*pri, 125), width=1)
            for sx, sy, r in [(26, 46, 6), (134, 44, 6), (80, 16, 8), (34, 118, 5)]:
                _draw_star_spark(d, sx, sy, r, (255, 255, 255), 240)
    else:
        for sx, sy in [(int(cell_size * 0.72), int(cell_size * 0.42)), (int(cell_size * 0.78), int(cell_size * 0.56))]:
            d.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(*pri, 145))

    return Image.alpha_composite(canvas, _enforce_outer_margin(fx, 2))


def build_unit_sheet(sheets: dict, unit_id: str, cfg: dict, cell_size: int, foot_y: int) -> Image.Image:
    p_walk, p_atk = extract_unit_poses(sheets, unit_id, cfg)
    cx = cell_size // 2

    scale_ratio = float(cfg["base_h"]) / float(max(1, p_walk.height))
    s_walk = _fit_inside_cell(_scale_pose(p_walk, scale_ratio), cell_size, margin=5)
    s_atk = _fit_inside_cell(_scale_pose(p_atk, scale_ratio), cell_size, margin=5)

    sheet = Image.new("RGBA", (cell_size * 4, cell_size * 2), (0, 0, 0, 0))

    if cfg["mode"] == "floating":
        # Whole-body hover/sway + wisps -> 0 horizontal robe slits ever!
        hover_specs = [
            (0, 0, 0.0, 1.00),
            (2, -4, -3.5, 1.01),
            (0, -7, 3.0, 0.99),
            (-2, -3, 4.0, 1.00),
        ]
        for col, (dx, dy, rot, sc) in enumerate(hover_specs):
            cell = _place_whole_pose(s_walk, cell_size, cx, foot_y, dx=dx, dy=dy, rot=rot, scale=sc)
            cell = _draw_float_wisps(cell, cfg, col, cell_size)
            sheet.paste(cell, (col * cell_size, 0))

        atk_specs = [
            (s_walk, -2, -2, 7.0, 1.00),
            (s_atk, 0, -1, 0.0, 1.00),
            (s_atk, 2, -5, -5.0, 1.03),
            (s_walk, 1, -1, -2.5, 1.00),
        ]
        for col, (pose_im, dx, dy, rot, sc) in enumerate(atk_specs):
            cell = _place_whole_pose(pose_im, cell_size, cx, foot_y + 1, dx=dx, dy=dy, rot=rot, scale=sc)
            cell = _draw_enemy_attack_fx(cell, cfg, col, cell_size)
            sheet.paste(cell, (col * cell_size, cell_size))
        return sheet

    # Legged units: intact upper body + independent left/right leg articulation behind upper!
    up_w, ll_w, rl_w = _split_upper_and_legs(s_walk, cfg)
    up_a, ll_a, rl_a = _split_upper_and_legs(s_atk, cfg)

    walk_specs = [
        # (upper_dx, upper_dy, upper_rot, l_dx, l_dy, r_dx, r_dy, global_dx)
        (1, 1, -3.0, -3, 0, 3, 0, 0),
        (1, -3, 1.0, 2, -5, 0, 0, 1),
        (-1, 1, 3.5, 4, 0, -4, 0, 0),
        (0, -3, -4.0, 0, 0, -2, -5, 1),
    ]
    for col, (udx, udy, urot, ldx, ldy, rdx, rdy, gdx) in enumerate(walk_specs):
        cell = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, udx, udy, urot, ldx, ldy, rdx, rdy, gdx)
        cell = _draw_dust(cell, cell_size, foot_y, col)
        sheet.paste(cell, (col * cell_size, 0))

    # Row 1: Attack (frame 0 = windup, frames 1..3 = strike/shot/ignite + follow-through + recover)
    if unit_id == "iron_warden":
        f0 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, -3, -1, 11.0, -2, 0, 2, 0, -4)
        f1 = _place_whole_pose(s_atk, cell_size, cx, foot_y + 1, dx=3, dy=0)
        f2 = _place_whole_pose(s_atk, cell_size, cx, foot_y + 2, dx=5, dy=-1, rot=-5.0, scale=1.02)
        f3 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, 2, 1, -3.5, 0, 0, 0, 0, 1)
    elif unit_id == "bomber":
        f0 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, -1, 2, 6.0, 0, 0, 0, 0, -1)
        f1 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=0, dy=-3)
        f2 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=1, dy=-4, rot=-4.0, scale=1.05)
        f3 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, 1, 1, -4.0, 0, 0, 0, 0, 1)
    elif unit_id == "sniper":
        f0 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, -2, 2, 4.0, -1, 0, 1, 0, -2)
        f1 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=2, dy=0)
        f2 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=-3, dy=-1, rot=6.0)
        f3 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, 1, 0, -2.5, 0, 0, 0, 0, 1)
    elif unit_id == "shielder":
        f0 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, -3, 1, 8.0, -2, 0, 2, 0, -3)
        f1 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=2, dy=0)
        f2 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=4, dy=-2, rot=-5.0, scale=1.03)
        f3 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, 1, 1, -3.5, 0, 0, 0, 0, 1)
    else:  # goblin
        f0 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, -3, 1, 10.0, -2, 0, 2, 0, -3)
        f1 = _place_whole_pose(s_atk, cell_size, cx, foot_y, dx=2, dy=0)
        f2 = _compose_legged_pose(up_a, ll_a, rl_a, cell_size, cx, foot_y, 2, -1, -6.5, 0, 0, 2, 0, 3)
        f3 = _compose_legged_pose(up_w, ll_w, rl_w, cell_size, cx, foot_y, 1, 1, -3.5, 0, 0, 0, 0, 1)

    for col, cell in enumerate((f0, f1, f2, f3)):
        cell = _draw_enemy_attack_fx(cell, cfg, col, cell_size)
        sheet.paste(cell, (col * cell_size, cell_size))

    return sheet


def make_checker(w: int, h: int, sq: int = 16) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    mask = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[mask] = (54, 58, 72)
    arr[~mask] = (78, 84, 102)
    return Image.fromarray(arr, mode="RGB")


def verify_sheet_metrics(name: str, sh: Image.Image, cell_size: int) -> None:
    arr = np.array(sh)
    rows = arr.shape[0] // cell_size
    cols = arr.shape[1] // cell_size
    min_diff = 10**9
    for r in range(rows):
        for c in range(cols):
            cell = arr[r * cell_size:(r + 1) * cell_size, c * cell_size:(c + 1) * cell_size]
            edge_alpha = int(cell[:2, :, 3].max()) + int(cell[-2:, :, 3].max()) + int(cell[:, :2, 3].max()) + int(cell[:, -2:, 3].max())
            if edge_alpha > 0:
                raise AssertionError(f"{name} r={r} c={c} violates >=2px transparent outer margin!")
            if c < cols - 1:
                nxt = arr[r * cell_size:(r + 1) * cell_size, (c + 1) * cell_size:(c + 2) * cell_size]
                diff = int((np.abs(cell.astype(np.int16) - nxt.astype(np.int16)).sum(axis=2) > 20).sum())
                min_diff = min(min_diff, diff)
    print(f"{name}: size={sh.size}, min_frame_diff={min_diff} px")
    if min_diff <= 1500:
        raise AssertionError(f"{name} min_frame_diff={min_diff} <= 1500!")


def build_preview(enemy_sheets: dict, boss_sheets: dict) -> None:
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    pw = 3 * (512 + 30) + 30
    ph = 2 * (256 + 46) + (320 + 56) + 36
    board = Image.new("RGB", (pw, ph), (20, 18, 28))
    d = ImageDraw.Draw(board)

    cb_e = make_checker(512, 256, 16)
    for idx, (eid, sh) in enumerate(enemy_sheets.items()):
        c = idx % 3
        r = idx // 3
        bx = 24 + c * (512 + 30)
        by = 28 + r * (256 + 46)
        board.paste(cb_e, (bx, by))
        board.paste(sh, (bx, by), sh)
        for gx in range(1, 4):
            d.line([(bx + gx * 128, by), (bx + gx * 128, by + 256)], fill=(120, 130, 155), width=1)
        d.line([(bx, by + 128), (bx + 512, by + 128)], fill=(120, 130, 155), width=1)
        d.text((bx + 4, by + 3), "R0:WALK", fill=(255, 224, 140))
        d.text((bx + 4, by + 131), "R1:ATK", fill=(255, 224, 140))
        d.rectangle([bx - 1, by - 1, bx + 512, by + 256], outline=(200, 165, 92), width=2)
        d.text((bx + 4, by - 18), f"enemy_{eid}_sheet.png (512x256, 4x2 @ 128x128)", fill=(140, 240, 235))

    cb_b = make_checker(640, 320, 16)
    by_b = 28 + 2 * (256 + 46) + 10
    for idx, (bid, sh) in enumerate(boss_sheets.items()):
        bx = 24 + idx * (640 + 40)
        board.paste(cb_b, (bx, by_b))
        board.paste(sh, (bx, by_b), sh)
        for gx in range(1, 4):
            d.line([(bx + gx * 160, by_b), (bx + gx * 160, by_b + 320)], fill=(120, 130, 155), width=1)
        d.line([(bx, by_b + 160), (bx + 640, by_b + 160)], fill=(120, 130, 155), width=1)
        d.text((bx + 4, by_b + 3), "R0:WALK", fill=(255, 224, 140))
        d.text((bx + 4, by_b + 163), "R1:ATK", fill=(255, 224, 140))
        d.rectangle([bx - 1, by_b - 1, bx + 640, by_b + 320], outline=(225, 110, 118), width=2)
        d.text((bx + 4, by_b - 18), f"boss_{bid}_sheet.png (640x320, 4x2 @ 160x160)", fill=(255, 165, 175))

    board.save(PREVIEW_PATH)
    print(f"Saved preview contact sheet: {PREVIEW_PATH}")


def main() -> None:
    CHIBI_DIR.mkdir(parents=True, exist_ok=True)
    sheets = load_sheets()
    enemy_sheets = {}
    for eid, cfg in ENEMY_CONFIG.items():
        sh = build_unit_sheet(sheets, eid, cfg, cell_size=128, foot_y=118)
        dest = CHIBI_DIR / f"enemy_{eid}_sheet.png"
        sh.save(dest)
        verify_sheet_metrics(dest.name, sh, 128)
        enemy_sheets[eid] = sh

    boss_sheets = {}
    for bid, cfg in BOSS_CONFIG.items():
        sh = build_unit_sheet(sheets, bid, cfg, cell_size=160, foot_y=148)
        dest = CHIBI_DIR / f"boss_{bid}_sheet.png"
        sh.save(dest)
        verify_sheet_metrics(dest.name, sh, 160)
        boss_sheets[bid] = sh

    build_preview(enemy_sheets, boss_sheets)


if __name__ == "__main__":
    main()

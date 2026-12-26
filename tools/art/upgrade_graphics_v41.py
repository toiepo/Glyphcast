"""Glyphcast v4.1 — 100% Offline & Deterministic HD Asset Pipeline.

Uses Pillow (12.2.0) + NumPy (2.4.4) and existing project concept sheets & assets.
Zero external API calls or network requests.

Generates:
  - assets/maps/hall_sanctuary.png          (960x540 RGB)
  - assets/maps/arena_courtyard_ruins.png   (960x540 RGB)
  - assets/sprites/skill_<id>.png           (13 missing 64x64 RGBA medallions)
  - assets/sprites/equip_<cls>_<slot>.png   (15 64x64 RGBA equipment icons)
  - build/v41_assets_preview.png            (Contact sheet on checkerboard)
"""

from collections import deque
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(r"d:\Project\Game\Glyphcast")
ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")

MAP_DIR = ROOT / "assets" / "maps"
SPRITE_DIR = ROOT / "assets" / "sprites"
PREVIEW_PATH = ROOT / "build" / "v41_assets_preview.png"


# ---------------------------------------------------------------------------
# Generic deterministic NumPy/Pillow helpers
# ---------------------------------------------------------------------------

def feathered_paste(dst: Image.Image, patch: Image.Image, pos: tuple[int, int],
                    feather: int = 12, ellipse_mask: bool = False) -> None:
    """Paste RGB patch onto RGB dst with smooth edge feathering."""
    pw, ph = patch.size
    if ellipse_mask:
        mask_img = Image.new("L", (pw, ph), 0)
        pad = max(2, feather // 2)
        ImageDraw.Draw(mask_img).ellipse((pad, pad, pw - pad, ph - pad), fill=255)
        mask_img = mask_img.filter(ImageFilter.GaussianBlur(max(2, feather // 2)))
    else:
        mask = np.ones((ph, pw), dtype=np.float32)
        f = min(feather, pw // 2, ph // 2)
        if f > 0:
            ramp = np.linspace(0.0, 1.0, f, dtype=np.float32)
            mask[:f, :] *= ramp[:, None]
            mask[-f:, :] *= ramp[::-1, None]
            mask[:, :f] *= ramp[None, :]
            mask[:, -f:] *= ramp[::-1][None, :]
        mask_img = Image.fromarray((mask * 255.0).astype(np.uint8), mode="L")
    dst.paste(patch, pos, mask_img)


def clone_from_ref(dst: Image.Image, ref: Image.Image, src_box: tuple[int, int, int, int],
                   dst_pos: tuple[int, int], feather: int = 12, flip_x: bool = False,
                   flip_y: bool = False, brightness: float = 1.0,
                   target_size: tuple[int, int] | None = None,
                   ellipse_mask: bool = False) -> None:
    """Always sample from untouched reference image so edits never bleed into subsequent clones."""
    patch = ref.crop(src_box)
    if flip_x:
        patch = patch.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if flip_y:
        patch = patch.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    if target_size is not None and patch.size != target_size:
        patch = patch.resize(target_size, Image.Resampling.LANCZOS)
    if abs(brightness - 1.0) > 1e-3:
        patch = ImageEnhance.Brightness(patch).enhance(brightness)
    feathered_paste(dst, patch, dst_pos, feather=feather, ellipse_mask=ellipse_mask)


def cutout_floodfill(crop: Image.Image, thresh: float = 28.0) -> Image.Image:
    """Remove exterior dark backdrop via border-seeded 4-way BFS."""
    arr = np.array(crop.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape
    border = np.concatenate([arr[0, :], arr[-1, :], arr[:, 0], arr[:, -1]], axis=0)
    bg = np.median(border, axis=0)
    dist = np.linalg.norm(arr - bg, axis=2)
    ch_diff = np.max(np.abs(arr - bg), axis=2)
    is_bg = (dist < thresh) | (ch_diff < thresh * 0.72)
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    alpha = np.where(visited, 0, 255).astype(np.float32)
    a_img = Image.fromarray(alpha.astype(np.uint8), mode="L")
    eroded = np.array(a_img.filter(ImageFilter.MinFilter(3)))
    edge = (alpha > 0) & (eroded == 0)
    soft = edge & (dist < thresh * 1.8)
    alpha[soft] = np.clip((dist[soft] - thresh * 0.5) / (thresh * 1.3), 0.2, 1.0) * 255.0
    rgba = np.dstack([arr.astype(np.uint8), alpha.astype(np.uint8)])
    return Image.fromarray(rgba, mode="RGBA")


def keep_largest_components(img: Image.Image, min_ratio: float = 0.04) -> Image.Image:
    arr = np.array(img)
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    fg = alpha > 24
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
    mx = max(len(c) for c in comps)
    keep = np.zeros((h, w), dtype=bool)
    for c in comps:
        if len(c) >= max(30, int(mx * min_ratio)):
            for py, px in c:
                keep[py, px] = True
    arr[~keep, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def make_radial_glow(size: int, center: tuple[int, int], radius: float,
                     color: tuple[int, int, int], alpha_max: int = 160) -> Image.Image:
    yy, xx = np.indices((size, size), dtype=np.float32)
    dist = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2)
    t = np.clip(1.0 - dist / max(1.0, radius), 0.0, 1.0) ** 2.2
    arr = np.zeros((size, size, 4), dtype=np.uint8)
    arr[:, :, 0] = color[0]
    arr[:, :, 1] = color[1]
    arr[:, :, 2] = color[2]
    arr[:, :, 3] = (t * alpha_max).astype(np.uint8)
    return Image.fromarray(arr, mode="RGBA")


def tint_shift_rgba(img: Image.Image, target_hue_deg: float, sat_mult: float = 1.0,
                    val_mult: float = 1.0) -> Image.Image:
    arr = np.array(img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    a = arr[:, :, 3:4]
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    diff = mx - mn
    hp = (target_hue_deg / 60.0) % 6.0
    x = 1.0 - abs(hp % 2.0 - 1.0)
    if 0 <= hp < 1:
        tr, tg, tb = 1.0, x, 0.0
    elif 1 <= hp < 2:
        tr, tg, tb = x, 1.0, 0.0
    elif 2 <= hp < 3:
        tr, tg, tb = 0.0, 1.0, x
    elif 3 <= hp < 4:
        tr, tg, tb = 0.0, x, 1.0
    elif 4 <= hp < 5:
        tr, tg, tb = x, 0.0, 1.0
    else:
        tr, tg, tb = 1.0, 0.0, x
    target_rgb = np.array([tr, tg, tb], dtype=np.float32)[None, None, :]
    lum = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2])[:, :, None]
    sat = np.where(mx > 1e-4, diff / np.maximum(mx, 1e-4), 0.0)[:, :, None]
    new_sat = np.clip(sat * sat_mult, 0.0, 1.0)
    tinted = lum * (1.0 - new_sat * 0.76) + (lum * target_rgb * 1.48) * (new_sat * 0.76)
    tinted = np.clip(tinted * val_mult, 0.0, 1.0)
    out = np.concatenate([tinted, a], axis=2)
    return Image.fromarray((out * 255.0).astype(np.uint8), mode="RGBA")


def _build_opaque_mosaic(canvas_size: tuple[int, int], tiles: list[tuple[int, int, tuple[int, int, int, int], bool, float, tuple[int, int]]],
                         ref: Image.Image, feather: int = 18) -> Image.Image:
    """Build a 100% opaque seamless patch layer from overlapping tiles so zero underlying pixels bleed through."""
    w, h = canvas_size
    acc = np.zeros((h, w, 3), dtype=np.float32)
    wsum = np.zeros((h, w, 1), dtype=np.float32)
    for dx, dy, sbox, fx, br, tsz in tiles:
        p = ref.crop(sbox)
        if fx:
            p = p.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if p.size != tsz:
            p = p.resize(tsz, Image.Resampling.LANCZOS)
        if abs(br - 1.0) > 1e-3:
            p = ImageEnhance.Brightness(p).enhance(br)
        pw, ph = p.size
        m = np.ones((ph, pw), dtype=np.float32)
        f = min(feather, pw // 2, ph // 2)
        if f > 0:
            ramp = np.linspace(0.05, 1.0, f, dtype=np.float32)
            m[:f, :] *= ramp[:, None]
            m[-f:, :] *= ramp[::-1, None]
            m[:, :f] *= ramp[None, :]
            m[:, -f:] *= ramp[::-1][None, :]
        # Clip to canvas
        x0, y0 = max(0, dx), max(0, dy)
        x1, y1 = min(w, dx + pw), min(h, dy + ph)
        if x1 <= x0 or y1 <= y0:
            continue
        sx0, sy0 = x0 - dx, y0 - dy
        sx1, sy1 = sx0 + (x1 - x0), sy0 + (y1 - y0)
        pa = np.array(p, dtype=np.float32)[sy0:sy1, sx0:sx1, :]
        ma = m[sy0:sy1, sx0:sx1, None]
        acc[y0:y1, x0:x1, :] += pa * ma
        wsum[y0:y1, x0:x1, :] += ma
    valid = wsum[:, :, 0] > 1e-4
    out = np.zeros((h, w, 3), dtype=np.uint8)
    out[valid] = np.clip(acc[valid] / wsum[valid], 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGB")


def _paste_with_box_mask(dst: Image.Image, src_layer: Image.Image, box: tuple[int, int, int, int],
                         blur: int = 8) -> None:
    """Paste an opaque src_layer into dst inside box with soft feather only on interior edges."""
    w, h = dst.size
    x0, y0, x1, y1 = box
    ix0 = 0 if x0 <= 0 else x0 + blur
    iy0 = 0 if y0 <= 0 else y0 + blur
    ix1 = w if x1 >= w else x1 - blur
    iy1 = h if y1 >= h else y1 - blur
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rectangle((ix0, iy0, ix1, iy1), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(blur))
    s_arr = np.array(src_layer)
    has_cov = np.any(s_arr > 0, axis=2)
    m_arr = np.array(mask)
    m_arr[~has_cov] = 0
    dst.paste(src_layer, (0, 0), Image.fromarray(m_arr, mode="L"))


# ---------------------------------------------------------------------------
# 1. Hall Sanctuary (960x540 RGB) — verified clean patch coordinates from ref
# ---------------------------------------------------------------------------

def build_hall_sanctuary() -> Image.Image:
    ref = Image.open(ART_DIR / "glyphcast_sanctuary_hall_lobby_1798249948088.jpg").convert("RGB")
    ref = ref.resize((960, 540), Image.Resampling.LANCZOS)
    img = ref.copy()

    # 1. Top HUD removal (y=0..98) via 100% opaque overlapping clean ceiling/wall mosaic
    top_tiles = []
    for dx in range(-10, 290, 52):
        top_tiles.append((dx, 0, (282, 0, 374, 104), (dx // 52) % 2 == 1, 0.96, (92, 104)))
    for dx in range(366, 560, 48):
        top_tiles.append((dx, 0, (284, 0, 374, 68), (dx // 48) % 2 == 1, 0.96, (90, 68)))
    for dx in range(690, 930, 52):
        top_tiles.append((dx, 0, (586, 0, 678, 98), (dx // 52) % 2 == 1, 0.96, (92, 98)))
    top_layer = _build_opaque_mosaic((960, 540), top_tiles, ref, feather=14)
    _paste_with_box_mask(img, top_layer, (0, 0, 298, 98), blur=6)
    _paste_with_box_mask(img, top_layer, (370, 0, 590, 62), blur=6)
    _paste_with_box_mask(img, top_layer, (696, 0, 960, 92), blur=6)

    # 2. Remove baked wall torches so HallRenderer's 4 live torches shine cleanly
    clone_from_ref(img, ref, (130, 88, 176, 152), (296, 126), feather=8)
    clone_from_ref(img, ref, (130, 88, 176, 152), (296, 168), feather=8)
    clone_from_ref(img, ref, (656, 128, 694, 224), (618, 128), feather=8, flip_x=True)
    clone_from_ref(img, ref, (0, 100, 48, 196), (12, 172), feather=8)
    clone_from_ref(img, ref, (912, 100, 960, 196), (898, 172), feather=8)

    # 3. Remove plaques ("KHU ANH HÙNG", "CỬA HÀNG", "CỔNG HẦM NGỤC") using opaque wall layers
    plaque_l_tiles = [
        (78, 146, (124, 92, 186, 158), False, 0.98, (76, 88)),
        (134, 146, (124, 92, 186, 158), True, 0.98, (76, 88)),
        (182, 144, (176, 84, 232, 160), False, 1.0, (70, 90)),
        (232, 146, (260, 88, 308, 158), False, 1.0, (82, 88)),
    ]
    plaque_l_layer = _build_opaque_mosaic((960, 540), plaque_l_tiles, ref, feather=14)
    _paste_with_box_mask(img, plaque_l_layer, (82, 148, 308, 228), blur=6)

    plaque_r_tiles = [
        (676, 146, (648, 92, 706, 158), False, 1.0, (72, 88)),
        (730, 146, (774, 92, 836, 158), False, 0.98, (76, 88)),
        (786, 146, (774, 92, 836, 158), True, 0.98, (76, 88)),
        (838, 144, (830, 84, 888, 160), False, 1.0, (68, 90)),
    ]
    plaque_r_layer = _build_opaque_mosaic((960, 540), plaque_r_tiles, ref, feather=14)
    _paste_with_box_mask(img, plaque_r_layer, (680, 148, 902, 228), blur=6)

    # CỔNG HẦM NGỤC plaque + shift gate arch up so cavity aligns to (480, 124)
    clone_from_ref(img, ref, (286, 46, 376, 118), (372, 48), feather=10)
    clone_from_ref(img, ref, (584, 46, 674, 118), (496, 48), feather=10)
    arch_body = ref.crop((372, 112, 588, 256))
    feathered_paste(img, arch_body, (372, 84), feather=8)
    arch_top = ref.crop((404, 114, 556, 138))
    feathered_paste(img, arch_top, (404, 72), feather=6)
    clone_from_ref(img, ref, (414, 248, 546, 304), (414, 208), feather=10)

    # Dark recessed portal cavity inside arch (ZERO static vortex)
    arch_mask = Image.new("L", (960, 540), 0)
    amd = ImageDraw.Draw(arch_mask)
    amd.ellipse((414, 78, 546, 186), fill=255)
    amd.rectangle((414, 130, 546, 212), fill=255)
    arch_mask = arch_mask.filter(ImageFilter.GaussianBlur(5))
    void_layer = Image.new("RGB", (960, 540), (11, 13, 28))
    vd = ImageDraw.Draw(void_layer)
    for r in range(66, 4, -3):
        t = 1.0 - r / 66.0
        vd.ellipse((480 - r, 128 - r, 480 + r, 128 + r),
                   fill=(int(11 + 14 * t), int(13 + 22 * t), int(28 + 38 * t)))
    img.paste(void_layer, (0, 0), arch_mask)

    # 4. Remove Center Runebreaker (x=415..545, y=306..464) with opaque overlapping carpet layer
    carpet_tiles = [
        (398, 286, (406, 256, 554, 308), False, 1.0, (164, 74)),
        (388, 336, (374, 464, 586, 532), False, 0.96, (184, 78)),
        (376, 390, (370, 464, 590, 536), True, 0.98, (208, 84)),
        (366, 444, (368, 464, 592, 538), False, 1.0, (228, 92)),
    ]
    carpet_layer = _build_opaque_mosaic((960, 540), carpet_tiles, ref, feather=14)
    _paste_with_box_mask(img, carpet_layer, (404, 294, 556, 482), blur=8)

    # 5. Remove Left Heroes & Joystick completely using 100% opaque stone floor mosaic
    left_floor_tiles = []
    rows = [
        (220, 0.82, 108),
        (292, 0.88, 110),
        (368, 0.95, 112),
        (438, 1.00, 114),
    ]
    for ry, br, th in rows:
        for cx_i, dx in enumerate(range(-10, 290, 95)):
            use_r = (cx_i + int(ry)) % 2 == 0
            sbox = (654, 428, 840, 534) if use_r else (170, 426, 312, 534)
            left_floor_tiles.append((dx, ry, sbox, (cx_i % 2 == 1), br, (150, th)))
    left_floor_layer = _build_opaque_mosaic((960, 540), left_floor_tiles, ref, feather=20)
    lmask = Image.new("L", (960, 540), 0)
    lmd = ImageDraw.Draw(lmask)
    lmd.polygon([(0, 232), (384, 232), (376, 310), (350, 420), (322, 540), (0, 540)], fill=255)
    lmask = lmask.filter(ImageFilter.GaussianBlur(7))
    img.paste(left_floor_layer, (0, 0), lmask)

    dais = Image.new("RGBA", (960, 540), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dais)
    dd.ellipse((86, 198, 246, 294), fill=(26, 28, 44, 145), outline=(72, 116, 152, 125), width=2)
    dd.ellipse((98, 206, 234, 286), outline=(48, 66, 98, 110), width=2)
    dais = dais.filter(ImageFilter.GaussianBlur(0.8))
    img = Image.alpha_composite(img.convert("RGBA"), dais).convert("RGB")

    # 6. Remove Right Baked Merchant NPC (x=720..820, y=220..324) using clean wall (y=96..152 & y=220..274)
    merch_tiles = [
        (712, 214, (648, 218, 720, 274), True, 1.0, (74, 62)),
        (762, 214, (774, 96, 836, 156), False, 0.96, (70, 62)),
        (714, 260, (648, 218, 720, 276), True, 0.94, (74, 62)),
        (764, 260, (774, 96, 836, 156), False, 0.92, (70, 62)),
    ]
    merch_wall_layer = _build_opaque_mosaic((960, 540), merch_tiles, ref, feather=12)
    _paste_with_box_mask(img, merch_wall_layer, (720, 220, 824, 316), blur=5)
    # Clean wooden counter back edge (y=304..316) + flat red cloth (y=314..342)
    cloth_tiles = [
        (722, 304, (720, 310, 750, 352), False, 1.0, (48, 44)),
        (754, 304, (720, 310, 750, 352), True, 1.0, (48, 44)),
        (782, 304, (720, 310, 750, 352), False, 0.98, (42, 44)),
    ]
    cloth_layer = _build_opaque_mosaic((960, 540), cloth_tiles, ref, feather=8)
    _paste_with_box_mask(img, cloth_layer, (726, 306, 818, 344), blur=4)

    # Bottom-right icon cleanup
    br_tiles = [
        (800, 428, (654, 428, 840, 536), True, 1.0, (176, 112)),
    ]
    br_layer = _build_opaque_mosaic((960, 540), br_tiles, ref, feather=16)
    _paste_with_box_mask(img, br_layer, (852, 444, 960, 540), blur=8)

    # 7. Dark stone framing gradient at top (y=0..62) & bottom (y=480..540)
    v_arr = np.zeros((540, 960, 4), dtype=np.uint8)
    for y in range(66):
        t = 1.0 - (y / 66.0)
        v_arr[y, :, 0], v_arr[y, :, 1], v_arr[y, :, 2] = 11, 10, 19
        v_arr[y, :, 3] = int(185 * (t ** 1.15))
    for y in range(476, 540):
        t = (y - 476) / 64.0
        v_arr[y, :, 0], v_arr[y, :, 1], v_arr[y, :, 2] = 10, 9, 17
        v_arr[y, :, 3] = int(195 * (t ** 1.1))
    for x in range(56):
        t = 1.0 - x / 56.0
        v_arr[:, x, 3] = np.maximum(v_arr[:, x, 3], int(145 * (t ** 1.4)))
    for x in range(904, 960):
        t = (x - 904) / 56.0
        v_arr[:, x, 3] = np.maximum(v_arr[:, x, 3], int(145 * (t ** 1.4)))
    img = Image.alpha_composite(img.convert("RGBA"), Image.fromarray(v_arr, mode="RGBA")).convert("RGB")
    img = ImageEnhance.Contrast(img).enhance(1.06)
    img.save(MAP_DIR / "hall_sanctuary.png")
    print("Saved:", MAP_DIR / "hall_sanctuary.png")
    return img


# ---------------------------------------------------------------------------
# 2. Arena Courtyard Ruins (960x540 RGB) — opaque mosaic reconstruction
# ---------------------------------------------------------------------------

def build_arena_courtyard_ruins() -> Image.Image:
    ref = Image.open(ART_DIR / "glyphcast_combat_mockup_1798248764664.jpg").convert("RGB")
    ref = ref.resize((960, 540), Image.Resampling.LANCZOS)
    img = ref.copy()

    # 1. Clean Top HUD (y=0..102 on left, y=0..72 center/right) — 100% covered inside box
    top_l_tiles = [
        (0, 0, (785, 72, 958, 152), True, 1.0, (174, 88)),
        (120, 0, (680, 72, 800, 148), True, 1.0, (132, 88)),
        (186, 0, (206, 84, 306, 144), True, 0.94, (112, 108)),
        (0, 44, (740, 80, 860, 148), True, 0.96, (150, 66)),
        (100, 44, (680, 78, 800, 146), True, 0.96, (140, 66)),
    ]
    top_l_layer = _build_opaque_mosaic((960, 540), top_l_tiles, ref, feather=14)
    _paste_with_box_mask(img, top_l_layer, (0, 0, 290, 102), blur=7)

    top_cr_tiles = [
        (366, 0, (356, 72, 466, 138), False, 1.0, (112, 72)),
        (442, 0, (428, 72, 532, 136), False, 1.0, (104, 72)),
        (500, 0, (494, 72, 604, 138), False, 1.0, (110, 72)),
        (654, 0, (652, 72, 764, 138), False, 1.0, (118, 72)),
        (742, 0, (764, 72, 958, 150), False, 1.0, (224, 78)),
    ]
    top_cr_layer = _build_opaque_mosaic((960, 540), top_cr_tiles, ref, feather=14)
    _paste_with_box_mask(img, top_cr_layer, (374, 0, 588, 68), blur=6)
    _paste_with_box_mask(img, top_cr_layer, (662, 0, 960, 70), blur=6)

    # 2. 100% Opaque Courtyard Playfield Mosaic (x=190..835, y=150..470) — ONLY pure stone flagstones!
    clean_pool = [
        ((134, 256, 234, 360), False),  # A
        ((246, 426, 384, 504), False),  # B
        ((412, 430, 556, 504), False),  # C
        ((356, 118, 468, 170), False),  # D
        ((472, 114, 556, 156), False),  # E (strictly above fireball)
        ((564, 434, 656, 502), False),  # F
    ]
    play_tiles = []
    idx = 0
    for gy in range(140, 434, 58):
        for gx in range(168, 785, 72):
            sbox, _ = clean_pool[idx % len(clean_pool)]
            fx = (idx // len(clean_pool) + gx) % 2 == 1
            br = 0.94 if gy < 220 else (0.98 if gy < 320 else 1.02)
            play_tiles.append((gx, gy, sbox, fx, br, (132, 104)))
            idx += 1
    play_layer = _build_opaque_mosaic((960, 540), play_tiles, ref, feather=22)
    pmask = Image.new("L", (960, 540), 0)
    ImageDraw.Draw(pmask).ellipse((186, 148, 836, 472), fill=255)
    pmask = pmask.filter(ImageFilter.GaussianBlur(12))
    img.paste(play_layer, (0, 0), pmask)

    # 3. Clean Left Joystick (box expanded to y=336 so y>=355 is 100% opaque)
    joy_tiles = [
        (0, 324, (12, 262, 110, 354), False, 0.98, (116, 110)),
        (78, 326, (134, 256, 234, 360), False, 0.98, (148, 116)),
        (0, 404, (246, 426, 384, 504), True, 0.96, (136, 98)),
        (96, 404, (246, 426, 384, 504), False, 1.0, (132, 98)),
        (0, 466, (206, 478, 366, 540), True, 1.0, (148, 74)),
        (106, 466, (206, 478, 366, 540), False, 1.0, (120, 74)),
    ]
    joy_layer = _build_opaque_mosaic((960, 540), joy_tiles, ref, feather=16)
    _paste_with_box_mask(img, joy_layer, (6, 336, 218, 540), blur=6)

    # Clean Right Skill Buttons (x=680..960, y=310..540) — strictly pure patches
    skill_tiles = [
        (680, 304, (808, 252, 886, 320), True, 1.0, (130, 114)),
        (774, 304, (808, 252, 886, 320), False, 1.0, (122, 114)),
        (854, 300, (852, 224, 960, 316), False, 0.96, (110, 114)),
        (680, 386, (412, 430, 556, 504), False, 1.0, (148, 98)),
        (786, 386, (564, 434, 656, 502), True, 1.0, (132, 98)),
        (860, 382, (852, 224, 960, 316), False, 0.94, (104, 110)),
        (680, 464, (208, 478, 380, 540), True, 1.0, (162, 76)),
        (794, 464, (496, 478, 668, 540), False, 0.98, (172, 76)),
    ]
    skill_layer = _build_opaque_mosaic((960, 540), skill_tiles, ref, feather=18)
    _paste_with_box_mask(img, skill_layer, (682, 310, 960, 540), blur=7)

    # 4. Subtle weathered ash-slate center rune inlay
    inlay = Image.new("RGBA", (960, 540), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(inlay)
    cx, cy = 480, 292
    idraw.ellipse((cx - 108, cy - 78, cx + 108, cy + 78), outline=(92, 112, 134, 52), width=3)
    idraw.ellipse((cx - 80, cy - 58, cx + 80, cy + 58), outline=(72, 96, 118, 46), width=2)
    inlay = inlay.filter(ImageFilter.GaussianBlur(0.8))
    img = Image.alpha_composite(img.convert("RGBA"), inlay).convert("RGB")

    # 5. Subtle dark-fantasy framing vignette (top/bottom)
    vign = np.zeros((540, 960, 4), dtype=np.uint8)
    for y in range(44):
        t = 1.0 - y / 44.0
        vign[y, :, 0], vign[y, :, 1], vign[y, :, 2] = 10, 11, 18
        vign[y, :, 3] = int(150 * (t ** 1.2))
    for y in range(504, 540):
        t = (y - 504) / 36.0
        vign[y, :, 0], vign[y, :, 1], vign[y, :, 2] = 10, 11, 18
        vign[y, :, 3] = int(150 * (t ** 1.2))
    img = Image.alpha_composite(img.convert("RGBA"), Image.fromarray(vign, mode="RGBA")).convert("RGB")
    img = ImageEnhance.Contrast(img).enhance(1.07)
    img.save(MAP_DIR / "arena_courtyard_ruins.png")
    print("Saved:", MAP_DIR / "arena_courtyard_ruins.png")
    return img


# ---------------------------------------------------------------------------
# 3. 13 Missing Skill Medallions (256x256 -> 64x64 LANCZOS circular RGBA)
# ---------------------------------------------------------------------------

def _extract_bezel_template(sheet_path: Path, box: tuple[int, int, int, int],
                            inner_r: float = 95.0, outer_r: float = 123.0) -> Image.Image:
    """Extract an ornate circular bezel ring cleanly with ZERO exterior label text."""
    im = Image.open(sheet_path).convert("RGBA").crop(box).resize((256, 256), Image.Resampling.LANCZOS)
    yy, xx = np.indices((256, 256), dtype=np.float32)
    dist = np.sqrt((xx - 127.5) ** 2 + (yy - 127.5) ** 2)
    arr = np.array(im)
    alpha = np.zeros((256, 256), dtype=np.float32)
    ring = (dist >= inner_r) & (dist <= outer_r)
    alpha[ring] = 255.0
    in_fade = (dist >= inner_r - 6.0) & (dist < inner_r)
    alpha[in_fade] = ((dist[in_fade] - (inner_r - 6.0)) / 6.0) * 255.0
    out_fade = (dist > outer_r) & (dist <= outer_r + 3.0)
    alpha[out_fade] = ((outer_r + 3.0 - dist[out_fade]) / 3.0) * 255.0
    arr[:, :, 3] = np.minimum(arr[:, :, 3], alpha.astype(np.uint8))
    return Image.fromarray(arr, mode="RGBA")


def _medallion_base(bg_inner: tuple[int, int, int], bg_outer: tuple[int, int, int],
                    glow_col: tuple[int, int, int]) -> Image.Image:
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    yy, xx = np.indices((256, 256), dtype=np.float32)
    dist = np.sqrt((xx - 127.5) ** 2 + (yy - 127.5) ** 2)
    t = np.clip(dist / 98.0, 0.0, 1.0)
    bg = np.zeros((256, 256, 4), dtype=np.uint8)
    for ch in range(3):
        bg[:, :, ch] = np.clip(bg_inner[ch] * (1.0 - t ** 1.4) + bg_outer[ch] * (t ** 1.4), 0, 255).astype(np.uint8)
    bg[:, :, 3] = np.where(dist <= 104.0, 255, 0).astype(np.uint8)
    canvas = Image.alpha_composite(canvas, Image.fromarray(bg, mode="RGBA"))
    canvas = Image.alpha_composite(canvas, make_radial_glow(256, (128, 128), 84.0, glow_col, 125))
    return canvas


def _finalize_medallion(canvas: Image.Image, bezel: Image.Image) -> Image.Image:
    yy, xx = np.indices((256, 256), dtype=np.float32)
    dist = np.sqrt((xx - 127.5) ** 2 + (yy - 127.5) ** 2)
    arr = np.array(canvas)
    arr[dist > 103.0, 3] = 0
    clipped = Image.fromarray(arr, mode="RGBA")
    combined = Image.alpha_composite(clipped, bezel)
    small = combined.resize((64, 64), Image.Resampling.LANCZOS)
    mask = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(mask).ellipse((1, 1, 62, 62), fill=255)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    out.paste(small, (0, 0), mask)
    return out


def _draw_thick_blade(d: ImageDraw.ImageDraw, p0: tuple[float, float], p1: tuple[float, float],
                      w_base: float, w_tip: float, body_col, edge_col, outline_col, hilt_col=None):
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    ln = max(1.0, math.hypot(dx, dy))
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    tip = (p1[0] + ux * 18, p1[1] + uy * 18)
    poly = [
        (p0[0] + nx * w_base, p0[1] + ny * w_base),
        (p1[0] + nx * w_tip, p1[1] + ny * w_tip),
        tip,
        (p1[0] - nx * w_tip, p1[1] - ny * w_tip),
        (p0[0] - nx * w_base, p0[1] - ny * w_base),
    ]
    d.polygon(poly, fill=body_col, outline=outline_col, width=4)
    edge_poly = [p0, p1, tip, (p1[0] + nx * (w_tip * 0.85), p1[1] + ny * (w_tip * 0.85)),
                 (p0[0] + nx * (w_base * 0.85), p0[1] + ny * (w_base * 0.85))]
    d.polygon(edge_poly, fill=edge_col)
    d.line([p0, tip], fill=outline_col, width=2)
    if hilt_col is not None:
        g0 = (p0[0] + nx * (w_base * 2.2), p0[1] + ny * (w_base * 2.2))
        g1 = (p0[0] - nx * (w_base * 2.2), p0[1] - ny * (w_base * 2.2))
        d.line([g0, g1], fill=outline_col, width=14)
        d.line([g0, g1], fill=hilt_col, width=9)
        h_end = (p0[0] - ux * 26, p0[1] - uy * 26)
        d.line([p0, h_end], fill=(82, 46, 28, 255), width=8)
        d.ellipse((h_end[0] - 7, h_end[1] - 7, h_end[0] + 7, h_end[1] + 7),
                  fill=hilt_col, outline=outline_col, width=2)


def _draw_slash_arc(canvas: Image.Image, center: tuple[int, int], rx: int, ry: int,
                    a0: float, a1: float, thickness: float, rot_deg: float,
                    core_col, glow_col) -> None:
    layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    pts_out, pts_in = [], []
    steps = 30
    rad_r = math.radians(rot_deg)
    cr, sr = math.cos(rad_r), math.sin(rad_r)
    for i in range(steps + 1):
        t = i / steps
        ang = math.radians(a0 + (a1 - a0) * t)
        w = thickness * math.sin(math.pi * t) ** 0.72
        ox, oy = (rx + w * 0.5) * math.cos(ang), (ry + w * 0.5) * math.sin(ang)
        ix, iy = (rx - w * 0.5) * math.cos(ang), (ry - w * 0.5) * math.sin(ang)
        pts_out.append((center[0] + ox * cr - oy * sr, center[1] + ox * sr + oy * cr))
        pts_in.append((center[0] + ix * cr - iy * sr, center[1] + ix * sr + iy * cr))
    poly = pts_out + pts_in[::-1]
    ld.polygon(poly, fill=glow_col)
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(7)))
    ImageDraw.Draw(canvas).polygon(poly, fill=core_col)


def _draw_sparks(d: ImageDraw.ImageDraw, pts: list[tuple[int, int, int]], col, core=(255, 255, 240, 255)):
    for cx, cy, sz in pts:
        d.polygon([(cx, cy - sz), (cx + sz * 0.38, cy), (cx, cy + sz), (cx - sz * 0.38, cy)], fill=col)
        d.polygon([(cx - sz, cy), (cx, cy + sz * 0.38), (cx + sz, cy), (cx, cy - sz * 0.38)], fill=col)
        r = max(2, sz // 4)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=core)


def _draw_emerald_arrow(d: ImageDraw.ImageDraw, p0: tuple[float, float], p1: tuple[float, float],
                        shaft_w: int = 6, head_len: float = 28, head_w: float = 15,
                        shaft_col=(185, 255, 210, 255), head_col=(105, 245, 160, 255),
                        fletch_col=(42, 195, 108, 255), outline=(14, 34, 24, 255)):
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    ln = max(1.0, math.hypot(dx, dy))
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    d.line([p0, p1], fill=outline, width=shaft_w + 5)
    d.line([p0, p1], fill=shaft_col, width=shaft_w)
    tip = (p1[0] + ux * head_len, p1[1] + uy * head_len)
    b1 = (p1[0] - ux * 4 + nx * head_w, p1[1] - uy * 4 + ny * head_w)
    b2 = (p1[0] - ux * 4 - nx * head_w, p1[1] - uy * 4 - ny * head_w)
    d.polygon([tip, b1, (p1[0] + ux * 4, p1[1] + uy * 4), b2], fill=head_col, outline=outline, width=3)
    d.polygon([tip, b1, (p1[0] + ux * 4, p1[1] + uy * 4)], fill=(215, 255, 228, 255))
    for sign in (-1, 1):
        f_pts = [
            p0,
            (p0[0] + ux * 18, p0[1] + uy * 18),
            (p0[0] + ux * 8 + sign * nx * 13, p0[1] + uy * 8 + sign * ny * 13),
            (p0[0] - ux * 10 + sign * nx * 13, p0[1] - uy * 10 + sign * ny * 13),
        ]
        d.polygon(f_pts, fill=fletch_col, outline=outline, width=2)


def generate_13_skill_medallions() -> dict[str, Image.Image]:
    rb_sheet = ART_DIR / "runebreaker_skill_sheet_1798196574204.jpg"
    ip_sheet = ART_DIR / "iron_paladin_sheet_1798196576010.jpg"
    fs_sheet = ART_DIR / "frost_stalker_sheet_1798196573163.jpg"

    # Tight square boxes centered strictly on each circular medallion (NO bottom label text!)
    raw_fire_bez = _extract_bezel_template(rb_sheet, (996, 134, 1236, 374), inner_r=94.0, outer_r=122.0)
    raw_arcane_bez = _extract_bezel_template(rb_sheet, (718, 134, 958, 374), inner_r=94.0, outer_r=122.0)
    raw_gold_bez = _extract_bezel_template(ip_sheet, (1002, 106, 1238, 342), inner_r=94.0, outer_r=121.0)
    raw_holy_bez = _extract_bezel_template(ip_sheet, (722, 384, 958, 620), inner_r=94.0, outer_r=121.0)
    raw_frost_bez = _extract_bezel_template(fs_sheet, (714, 96, 958, 340), inner_r=94.0, outer_r=122.0)

    bez_sword = tint_shift_rgba(raw_fire_bez, 14.0, 1.15, 1.05)
    bez_ranger = tint_shift_rgba(raw_arcane_bez, 142.0, 1.2, 1.02)
    bez_hid_sword = tint_shift_rgba(raw_gold_bez, 26.0, 1.25, 1.12)
    bez_hid_ranger = tint_shift_rgba(raw_gold_bez, 120.0, 1.05, 1.08)
    bez_hid_mage = tint_shift_rgba(raw_holy_bez, 248.0, 1.12, 1.06)
    bez_hid_pal = tint_shift_rgba(raw_holy_bez, 44.0, 1.18, 1.12)
    bez_hid_assn = tint_shift_rgba(raw_frost_bez, 208.0, 1.15, 1.10)

    out = {}

    # 1. skill_crescent_parry
    c = _medallion_base((84, 34, 24), (22, 10, 14), (255, 168, 62))
    _draw_slash_arc(c, (132, 124), 68, 68, -60, 105, 24, 0, (255, 224, 125, 240), (255, 105, 36, 220))
    _draw_thick_blade(ImageDraw.Draw(c), (72, 178), (174, 76), 11, 6, (165, 182, 208, 255),
                      (255, 240, 195, 255), (28, 14, 18, 255), (235, 178, 68, 255))
    c.alpha_composite(make_radial_glow(256, (152, 102), 54, (255, 220, 125), 180))
    _draw_sparks(ImageDraw.Draw(c), [(152, 102, 24), (112, 76, 12), (184, 146, 14)], (255, 205, 85, 255))
    out["crescent_parry"] = _finalize_medallion(c, bez_sword)

    # 2. skill_tempest_iaido
    c = _medallion_base((68, 42, 20), (18, 12, 18), (255, 195, 82))
    _draw_slash_arc(c, (124, 134), 84, 42, -165, -15, 26, -24, (255, 232, 165, 245), (255, 132, 46, 215))
    _draw_slash_arc(c, (132, 144), 64, 30, 15, 165, 16, -24, (255, 184, 92, 215), (225, 72, 44, 190))
    _draw_thick_blade(ImageDraw.Draw(c), (58, 158), (192, 92), 10, 5, (186, 202, 228, 255),
                      (255, 248, 215, 255), (26, 14, 18, 255), (242, 188, 68, 255))
    _draw_sparks(ImageDraw.Draw(c), [(196, 90, 22), (82, 102, 12), (168, 162, 11)], (255, 215, 110, 255))
    out["tempest_iaido"] = _finalize_medallion(c, bez_sword)

    # 3. skill_whirlwind_blade
    c = _medallion_base((86, 24, 28), (22, 10, 16), (255, 88, 64))
    _draw_slash_arc(c, (128, 128), 72, 68, 0, 175, 26, 18, (255, 138, 86, 245), (235, 48, 44, 220))
    _draw_slash_arc(c, (128, 128), 72, 68, 180, 355, 26, 18, (255, 210, 112, 245), (255, 98, 38, 220))
    d = ImageDraw.Draw(c)
    _draw_thick_blade(d, (88, 176), (176, 80), 9, 4, (180, 195, 218, 255), (255, 226, 198, 255), (28, 12, 16, 255), (225, 168, 62, 255))
    _draw_thick_blade(d, (168, 176), (80, 80), 9, 4, (180, 195, 218, 255), (255, 226, 198, 255), (28, 12, 16, 255), (225, 168, 62, 255))
    c.alpha_composite(make_radial_glow(256, (128, 128), 42, (255, 210, 135), 165))
    out["whirlwind_blade"] = _finalize_medallion(c, bez_sword)

    # 4. skill_heaven_cleave
    c = _medallion_base((92, 54, 18), (24, 12, 14), (255, 188, 68))
    c.alpha_composite(make_radial_glow(256, (128, 172), 68, (255, 155, 48), 185))
    d = ImageDraw.Draw(c)
    d.polygon([(114, 48), (142, 48), (156, 182), (100, 182)], fill=(255, 212, 108, 145))
    _draw_thick_blade(d, (128, 62), (128, 172), 14, 8, (218, 188, 124, 255), (255, 248, 212, 255),
                      (30, 16, 14, 255), (244, 192, 68, 255))
    _draw_slash_arc(c, (128, 176), 74, 26, 10, 170, 18, 0, (255, 224, 125, 245), (255, 108, 36, 215))
    _draw_sparks(ImageDraw.Draw(c), [(86, 156, 14), (170, 156, 14), (128, 188, 18)], (255, 228, 135, 255))
    out["heaven_cleave"] = _finalize_medallion(c, bez_sword)

    # 5. skill_phantom_nine_slashes ([ẨN])
    c = _medallion_base((98, 26, 28), (22, 8, 14), (255, 158, 52))
    for ang_d, col_c, col_g in [
        (-38, (255, 236, 165, 240), (255, 82, 44, 210)),
        (24, (255, 192, 98, 235), (240, 58, 52, 210)),
        (78, (255, 222, 145, 235), (245, 118, 38, 200)),
    ]:
        _draw_slash_arc(c, (128, 128), 78, 34, -150, -10, 18, ang_d, col_c, col_g)
        _draw_slash_arc(c, (128, 128), 78, 34, 30, 170, 16, ang_d, col_c, col_g)
    c.alpha_composite(make_radial_glow(256, (128, 128), 54, (255, 215, 135), 185))
    _draw_sparks(ImageDraw.Draw(c), [(128, 128, 26), (74, 88, 14), (182, 168, 14), (176, 84, 12)], (255, 235, 165, 255))
    out["phantom_nine_slashes"] = _finalize_medallion(c, bez_hid_sword)

    # 6. skill_thorn_snare
    c = _medallion_base((14, 62, 34), (8, 22, 16), (72, 235, 130))
    d = ImageDraw.Draw(c)
    d.ellipse((62, 62, 194, 194), outline=(88, 245, 148, 175), width=4)
    for k in range(3):
        ang0 = k * 120
        _draw_slash_arc(c, (128, 128), 64, 52, ang0, ang0 + 135, 14, k * 25, (72, 215, 112, 240), (26, 125, 64, 210))
    d = ImageDraw.Draw(c)
    for i in range(10):
        a = i * (2 * math.pi / 10.0)
        bx, by = 128 + math.cos(a) * 58, 128 + math.sin(a) * 58
        tx, ty = 128 + math.cos(a + 0.16) * 80, 128 + math.sin(a + 0.16) * 80
        bx2, by2 = 128 + math.cos(a + 0.28) * 56, 128 + math.sin(a + 0.28) * 56
        d.polygon([(bx, by), (tx, ty), (bx2, by2)], fill=(135, 245, 160, 255), outline=(14, 48, 26, 255), width=2)
    c.alpha_composite(make_radial_glow(256, (128, 128), 44, (125, 250, 170), 170))
    _draw_sparks(ImageDraw.Draw(c), [(128, 128, 22)], (175, 255, 195, 255))
    out["thorn_snare"] = _finalize_medallion(c, bez_ranger)

    # 7. skill_piercing_gale_arrow
    c = _medallion_base((18, 72, 56), (8, 22, 22), (105, 245, 185))
    _draw_slash_arc(c, (128, 128), 76, 44, -155, -20, 18, -42, (145, 250, 195, 220), (48, 205, 138, 195))
    _draw_slash_arc(c, (128, 128), 76, 44, 25, 160, 18, -42, (145, 250, 195, 220), (48, 205, 138, 195))
    _draw_emerald_arrow(ImageDraw.Draw(c), (66, 186), (176, 76), shaft_w=7, head_len=34, head_w=17)
    c.alpha_composite(make_radial_glow(256, (176, 76), 44, (185, 255, 210), 185))
    _draw_sparks(ImageDraw.Draw(c), [(178, 74, 18), (94, 106, 11), (156, 164, 11)], (195, 255, 215, 255))
    out["piercing_gale_arrow"] = _finalize_medallion(c, bez_ranger)

    # 8. skill_emerald_arrow_rain
    c = _medallion_base((14, 58, 42), (7, 20, 18), (88, 238, 150))
    d = ImageDraw.Draw(c)
    for (x0, y0, x1, y1, sw, hl, hw) in [
        (76, 72, 124, 140, 5, 22, 11),
        (124, 54, 174, 124, 5, 22, 11),
        (60, 124, 108, 190, 5, 20, 10),
        (108, 92, 162, 168, 7, 26, 14),
        (146, 112, 188, 172, 5, 20, 10),
    ]:
        _draw_emerald_arrow(d, (x0, y0), (x1, y1), shaft_w=sw, head_len=hl, head_w=hw)
    c.alpha_composite(make_radial_glow(256, (142, 142), 62, (115, 248, 165), 140))
    _draw_sparks(ImageDraw.Draw(c), [(162, 168, 16), (92, 96, 10), (174, 124, 10)], (195, 255, 210, 255))
    out["emerald_arrow_rain"] = _finalize_medallion(c, bez_ranger)

    # 9. skill_spirit_wind_step
    c = _medallion_base((22, 78, 62), (10, 26, 26), (135, 245, 195))
    _draw_slash_arc(c, (128, 134), 76, 56, 140, 345, 20, -18, (165, 250, 205, 235), (58, 218, 155, 205))
    _draw_slash_arc(c, (128, 128), 54, 40, -40, 145, 15, 15, (195, 255, 220, 220), (78, 235, 175, 195))
    d = ImageDraw.Draw(c)
    d.polygon([(128, 68), (156, 112), (146, 162), (128, 178), (110, 162), (100, 112)],
              fill=(88, 232, 148, 255), outline=(14, 46, 28, 255), width=3)
    d.polygon([(128, 68), (156, 112), (146, 162), (128, 178)], fill=(145, 250, 185, 255))
    d.line([(128, 78), (128, 172)], fill=(235, 255, 242, 255), width=4)
    _draw_sparks(d, [(128, 122, 20), (80, 92, 12), (176, 154, 12)], (210, 255, 225, 255))
    out["spirit_wind_step"] = _finalize_medallion(c, bez_ranger)

    # 10. skill_verdant_skyfall ([ẨN])
    c = _medallion_base((24, 84, 52), (8, 24, 18), (155, 248, 155))
    d = ImageDraw.Draw(c)
    d.polygon([(112, 32), (144, 32), (158, 218), (98, 218)], fill=(115, 245, 155, 155))
    d.polygon([(120, 32), (136, 32), (142, 218), (114, 218)], fill=(225, 255, 205, 220))
    _draw_slash_arc(c, (128, 122), 78, 66, -155, -25, 18, 0, (240, 240, 150, 245), (85, 225, 122, 215))
    _draw_emerald_arrow(ImageDraw.Draw(c), (128, 180), (128, 72), shaft_w=8, head_len=32, head_w=18,
                        shaft_col=(255, 246, 182, 255), head_col=(165, 248, 155, 255))
    c.alpha_composite(make_radial_glow(256, (128, 128), 60, (195, 255, 165), 175))
    _draw_sparks(ImageDraw.Draw(c), [(78, 108, 14), (178, 108, 14), (128, 188, 18)], (255, 248, 165, 255))
    out["verdant_skyfall"] = _finalize_medallion(c, bez_hid_ranger)

    # 11. skill_arcane_cataclysm ([ẨN] Mage)
    c = _medallion_base((68, 32, 118), (14, 10, 32), (135, 225, 255))
    d = ImageDraw.Draw(c)
    for rot_off in (0, 30):
        pts = [(128 + math.cos(math.radians(a + rot_off)) * 74, 128 + math.sin(math.radians(a + rot_off)) * 74)
               for a in range(0, 360, 60)]
        d.polygon(pts, outline=(120, 232, 255, 210), width=4)
    _draw_slash_arc(c, (128, 128), 66, 66, 0, 260, 14, 20, (215, 145, 255, 225), (120, 80, 255, 205))
    c.alpha_composite(make_radial_glow(256, (128, 128), 66, (145, 240, 255), 215))
    _draw_sparks(ImageDraw.Draw(c), [(128, 128, 42), (76, 86, 14), (180, 170, 14), (82, 172, 12), (176, 84, 12)],
                 (165, 245, 255, 255), (255, 255, 255, 255))
    out["arcane_cataclysm"] = _finalize_medallion(c, bez_hid_mage)

    # 12. skill_divine_judgment ([ẨN] Paladin)
    c = _medallion_base((108, 76, 22), (24, 16, 12), (255, 220, 112))
    d = ImageDraw.Draw(c)
    d.polygon([(104, 30), (152, 30), (168, 220), (88, 220)], fill=(255, 218, 112, 145))
    d.polygon([(118, 30), (138, 30), (144, 220), (112, 220)], fill=(255, 248, 205, 210))
    for s in (-1, 1):
        d.polygon([(128, 108), (128 + s * 68, 78), (128 + s * 56, 114), (128 + s * 22, 124)],
                  fill=(255, 224, 138, 245), outline=(66, 42, 14, 255), width=3)
    _draw_thick_blade(d, (128, 74), (128, 182), 13, 7, (242, 224, 168, 255), (255, 252, 225, 255),
                      (58, 36, 12, 255), (255, 202, 72, 255))
    c.alpha_composite(make_radial_glow(256, (128, 118), 54, (255, 240, 175), 175))
    _draw_sparks(ImageDraw.Draw(c), [(128, 186, 20), (76, 150, 12), (180, 150, 12)], (255, 242, 170, 255))
    out["divine_judgment"] = _finalize_medallion(c, bez_hid_pal)

    # 13. skill_absolute_zero ([ẨN] Assassin)
    c = _medallion_base((22, 68, 112), (10, 18, 36), (135, 232, 255))
    _draw_slash_arc(c, (128, 128), 76, 76, 0, 280, 16, 10, (185, 245, 255, 230), (78, 185, 255, 210))
    d = ImageDraw.Draw(c)
    for i in range(6):
        a = math.radians(i * 60 + 30)
        ux, uy = math.cos(a), math.sin(a)
        nx, ny = -uy, ux
        tip = (128 + ux * 78, 128 + uy * 78)
        m1 = (128 + ux * 40 + nx * 13, 128 + uy * 40 + ny * 13)
        m2 = (128 + ux * 40 - nx * 13, 128 + uy * 40 - ny * 13)
        d.polygon([(128, 128), m1, tip, m2], fill=(145, 228, 255, 245), outline=(18, 42, 72, 255), width=3)
        d.polygon([(128, 128), m1, tip], fill=(225, 250, 255, 255))
    c.alpha_composite(make_radial_glow(256, (128, 128), 50, (210, 250, 255), 215))
    _draw_sparks(ImageDraw.Draw(c), [(128, 128, 30), (74, 76, 12), (182, 180, 12)], (215, 252, 255, 255))
    out["absolute_zero"] = _finalize_medallion(c, bez_hid_assn)

    for sid, icon in out.items():
        icon.save(SPRITE_DIR / f"skill_{sid}.png")
    print(f"Saved {len(out)} skill medallions -> {SPRITE_DIR}")
    return out


# ---------------------------------------------------------------------------
# 4. 15 Equipment Icons (256x256 -> 64x64 LANCZOS, neutral dark-slate card, NO rarity border)
# ---------------------------------------------------------------------------

def _equip_card_backdrop(glow_col: tuple[int, int, int]) -> Image.Image:
    yy, xx = np.indices((256, 256), dtype=np.float32)
    dist = np.sqrt((xx - 127.5) ** 2 + (yy - 127.5) ** 2)
    t = np.clip(dist / 165.0, 0.0, 1.0)
    arr = np.zeros((256, 256, 4), dtype=np.uint8)
    arr[:, :, 0] = np.clip(38 * (1.0 - t) + 22 * t, 0, 255).astype(np.uint8)
    arr[:, :, 1] = np.clip(34 * (1.0 - t) + 20 * t, 0, 255).astype(np.uint8)
    arr[:, :, 2] = np.clip(58 * (1.0 - t) + 34 * t, 0, 255).astype(np.uint8)
    arr[:, :, 3] = 255
    base = Image.fromarray(arr, mode="RGBA")
    return Image.alpha_composite(base, make_radial_glow(256, (128, 128), 104.0, glow_col, 76))


def _apply_soft_edge_vignette(img: Image.Image) -> Image.Image:
    """Fade out outer square perimeter of extracted card cutouts so zero frame lines remain."""
    arr = np.array(img, dtype=np.float32)
    h, w, _ = arr.shape
    yy, xx = np.indices((h, w), dtype=np.float32)
    nx = np.abs(xx - (w - 1) * 0.5) / max(1.0, w * 0.5)
    ny = np.abs(yy - (h - 1) * 0.5) / max(1.0, h * 0.5)
    d = np.maximum(nx, ny)
    fade = np.clip((0.88 - d) / 0.22, 0.0, 1.0)
    arr[:, :, 3] *= fade
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def _place_cutout_on_card(cutout: Image.Image, glow_col: tuple[int, int, int],
                          max_dim: int = 196, add_shadow: bool = True) -> Image.Image:
    card = _equip_card_backdrop(glow_col)
    bbox = cutout.getbbox()
    if bbox is None:
        return card.resize((64, 64), Image.Resampling.LANCZOS)
    trimmed = cutout.crop(bbox)
    tw, th = trimmed.size
    sc = min(max_dim / float(tw), max_dim / float(th))
    nw, nh = max(1, int(round(tw * sc))), max(1, int(round(th * sc)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    ox, oy = (256 - nw) // 2, (256 - nh) // 2
    if add_shadow:
        sh = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        a = resized.split()[3]
        sh_fill = Image.new("RGBA", resized.size, (8, 6, 14, 150))
        sh.paste(sh_fill, (ox + 6, oy + 10), a)
        sh = sh.filter(ImageFilter.GaussianBlur(7))
        card = Image.alpha_composite(card, sh)
    card.paste(resized, (ox, oy), resized)
    return card.resize((64, 64), Image.Resampling.LANCZOS)


def _draw_armor_silhouette(body_col, body_dk, trim_col, hi_col, gem_col,
                           outline=(14, 12, 22, 255), robe_style: bool = False) -> Image.Image:
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Pauldrons with shaded underside & rim highlight
    for s in (-1, 1):
        px = 128 + s * 56
        d.polygon([(128 + s * 22, 60), (px + s * 30, 76), (px + s * 20, 122), (128 + s * 26, 112)],
                  fill=body_dk, outline=outline, width=5)
        d.polygon([(128 + s * 24, 64), (px + s * 22, 78), (px + s * 10, 102), (128 + s * 26, 98)],
                  fill=hi_col if s == -1 else body_col)
        d.line([(128 + s * 24, 66), (px + s * 24, 80)], fill=trim_col, width=6)

    if robe_style:
        # Outer flowing mantle
        d.polygon([(88, 62), (168, 62), (192, 210), (64, 210)], fill=body_dk, outline=outline, width=5)
        d.polygon([(92, 66), (144, 66), (130, 204), (72, 204)], fill=body_col)
        # Center ornamental stole & sash
        d.polygon([(112, 64), (144, 64), (140, 206), (116, 206)], fill=trim_col, outline=outline, width=3)
        d.polygon([(94, 134), (162, 134), (168, 154), (88, 154)], fill=hi_col, outline=outline, width=3)
    else:
        # Cuirass with left-to-right metallic bevel
        d.polygon([(82, 64), (174, 64), (164, 170), (128, 204), (92, 170)], fill=body_dk, outline=outline, width=5)
        d.polygon([(88, 70), (132, 70), (132, 194), (98, 164)], fill=hi_col)
        d.polygon([(132, 70), (168, 70), (158, 164), (132, 194)], fill=body_col)
        d.line([(88, 146), (168, 146)], fill=trim_col, width=10)
        d.line([(128, 70), (128, 194)], fill=trim_col, width=7)

    # Gorget collar
    d.polygon([(98, 48), (158, 48), (150, 76), (106, 76)], fill=trim_col, outline=outline, width=4)
    # Gem medallion
    d.polygon([(128, 86), (144, 108), (128, 130), (112, 108)], fill=gem_col, outline=outline, width=4)
    d.polygon([(128, 92), (138, 108), (128, 120)], fill=(255, 255, 255, 215))
    return im


def generate_15_equipment_icons() -> dict[str, Image.Image]:
    forge = Image.open(ART_DIR / "glyphcast_ui_kit_forge_sheet_1798249948496.jpg").convert("RGB")
    ip_sheet = Image.open(ART_DIR / "iron_paladin_sheet_1798196576010.jpg").convert("RGB")
    fs_sheet = Image.open(ART_DIR / "frost_stalker_sheet_1798196573163.jpg").convert("RGB")

    out = {}

    # 1. Extracted strictly inside inner frame of forge sheet (ZERO baked rarity border)
    # mage_weapon (Common interior: 112..198, 566..652)
    c = _apply_soft_edge_vignette(keep_largest_components(cutout_floodfill(forge.crop((112, 566, 198, 652)), thresh=28.0), 0.03))
    out["mage_weapon"] = _place_cutout_on_card(c, (140, 175, 225), max_dim=196)

    # paladin_accessory (Rare interior: 298..386, 566..650)
    c = _apply_soft_edge_vignette(keep_largest_components(cutout_floodfill(forge.crop((298, 566, 386, 650)), thresh=32.0), 0.03))
    out["paladin_accessory"] = _place_cutout_on_card(c, (95, 185, 255), max_dim=190)

    # swordmaster_weapon (Epic interior: 482..568, 562..648)
    c = _apply_soft_edge_vignette(keep_largest_components(cutout_floodfill(forge.crop((484, 564, 568, 646)), thresh=38.0), 0.04))
    out["swordmaster_weapon"] = _place_cutout_on_card(c, (235, 95, 185), max_dim=198)

    # ranger_weapon (Legendary interior: 666..752, 564..648)
    c = _apply_soft_edge_vignette(keep_largest_components(cutout_floodfill(forge.crop((666, 564, 752, 648)), thresh=42.0), 0.04))
    out["ranger_weapon"] = _place_cutout_on_card(c, (255, 205, 85), max_dim=198)

    # 2. paladin_weapon: Warhammer from Iron Paladin sheet
    wh_cut = keep_largest_components(cutout_floodfill(ip_sheet.crop((112, 424, 260, 558)), thresh=34.0), 0.05)
    out["paladin_weapon"] = _place_cutout_on_card(wh_cut, (255, 195, 80), max_dim=204)

    # 3. assassin_weapon: Twin Frost Daggers from Frost Stalker sheet
    dag_l = keep_largest_components(cutout_floodfill(fs_sheet.crop((228, 368, 386, 488)), thresh=30.0), 0.05)
    dag_r = dag_l.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    twin = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    dl_r = dag_l.resize((175, 134), Image.Resampling.LANCZOS).rotate(22, resample=Image.Resampling.BICUBIC, expand=True)
    dr_r = dag_r.resize((175, 134), Image.Resampling.LANCZOS).rotate(-22, resample=Image.Resampling.BICUBIC, expand=True)
    twin.paste(dl_r, (24, 48), dl_r)
    twin.paste(dr_r, (58, 52), dr_r)
    out["assassin_weapon"] = _place_cutout_on_card(twin, (95, 225, 255), max_dim=208)

    # 4. Five Armors with rich multi-tone Dark Fantasy shading
    armors = {
        "mage_armor": ((96, 62, 158, 255), (54, 34, 98, 255), (76, 214, 206, 255), (132, 92, 205, 255), (135, 248, 255, 255), True, (110, 195, 255)),
        "paladin_armor": ((156, 174, 198, 255), (96, 112, 138, 255), (226, 176, 68, 255), (214, 228, 244, 255), (72, 206, 255, 255), False, (235, 195, 95)),
        "assassin_armor": ((52, 66, 98, 255), (28, 36, 58, 255), (108, 202, 255, 255), (82, 104, 146, 255), (185, 245, 255, 255), True, (105, 215, 255)),
        "swordmaster_armor": ((64, 48, 66, 255), (34, 26, 38, 255), (222, 170, 66, 255), (176, 52, 62, 255), (255, 198, 86, 255), True, (240, 110, 88)),
        "ranger_armor": ((54, 108, 72, 255), (30, 64, 42, 255), (196, 156, 76, 255), (84, 154, 102, 255), (120, 255, 165, 255), True, (95, 235, 145)),
    }
    for k, (bc, bdk, tc, hc, gc, rstyle, glow) in armors.items():
        art = _draw_armor_silhouette(bc, bdk, tc, hc, gc, robe_style=rstyle)
        out[k] = _place_cutout_on_card(art, glow, max_dim=196)

    # 5. Remaining 4 Accessories
    # mage_accessory: Ngọc Ấn Ma Pháp
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((54, 54, 202, 202), outline=(14, 12, 22, 255), width=22)
    d.ellipse((56, 56, 200, 200), outline=(228, 178, 72, 255), width=14)
    d.ellipse((62, 62, 194, 194), outline=(255, 234, 145, 255), width=4)
    d.polygon([(128, 46), (174, 128), (128, 210), (82, 128)], fill=(48, 202, 224, 255), outline=(14, 24, 40, 255), width=5)
    d.polygon([(128, 56), (162, 128), (128, 198)], fill=(175, 252, 255, 255))
    out["mage_accessory"] = _place_cutout_on_card(im, (95, 235, 255), max_dim=190)

    # assassin_accessory: Bùa Hàn Phong
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(80, 44), (176, 44), (176, 178), (128, 216), (80, 178)], fill=(42, 66, 112, 255), outline=(14, 20, 36, 255), width=6)
    d.polygon([(92, 56), (128, 56), (128, 200), (92, 170)], fill=(62, 92, 146, 255))
    d.polygon([(90, 54), (166, 54), (166, 172), (128, 202), (90, 172)], outline=(156, 225, 255, 255), width=4)
    d.polygon([(128, 72), (156, 124), (128, 176), (100, 124)], fill=(115, 224, 255, 255), outline=(18, 30, 52, 255), width=4)
    d.polygon([(128, 84), (146, 124), (128, 164)], fill=(235, 252, 255, 255))
    out["assassin_accessory"] = _place_cutout_on_card(im, (125, 230, 255), max_dim=190)

    # swordmaster_accessory: Kiếm Tuệ Ngọc Bội
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((60, 60, 196, 196), fill=(156, 36, 46, 255), outline=(228, 180, 68, 255), width=14)
    d.ellipse((72, 72, 184, 184), outline=(255, 234, 148, 255), width=4)
    _draw_thick_blade(d, (128, 178), (128, 72), 10, 5, (206, 218, 238, 255), (255, 250, 220, 255),
                      (32, 14, 18, 255), (242, 192, 68, 255))
    out["swordmaster_accessory"] = _place_cutout_on_card(im, (255, 125, 78), max_dim=190)

    # ranger_accessory: Tên Lông Linh Phong
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(82, 196), (146, 86), (178, 108), (114, 212)], fill=(122, 82, 46, 255), outline=(22, 16, 12, 255), width=5)
    d.line([(88, 184), (118, 202)], fill=(216, 172, 72, 255), width=8)
    _draw_emerald_arrow(d, (132, 142), (186, 62), shaft_w=7, head_len=28, head_w=15)
    _draw_emerald_arrow(d, (112, 132), (154, 58), shaft_w=6, head_len=24, head_w=12)
    out["ranger_accessory"] = _place_cutout_on_card(im, (95, 245, 155), max_dim=192)

    for key, icon in out.items():
        icon.save(SPRITE_DIR / f"equip_{key}.png")
    print(f"Saved {len(out)} equipment icons -> {SPRITE_DIR}")
    return out


# ---------------------------------------------------------------------------
# 5. Preview Contact Sheet (build/v41_assets_preview.png)
# ---------------------------------------------------------------------------

def _make_checker(w: int, h: int, sq: int = 8) -> Image.Image:
    yy, xx = np.indices((h, w))
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    m = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[m] = (54, 58, 74)
    arr[~m] = (82, 88, 108)
    return Image.fromarray(arr, mode="RGB")


def build_preview(hall: Image.Image, arena: Image.Image, skills: dict, equips: dict) -> None:
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    W, H = 1440, 1020
    board = Image.new("RGB", (W, H), (18, 16, 28))
    d = ImageDraw.Draw(board)
    try:
        f_title = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 22)
        f_sub = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 14)
        f_sm = ImageFont.truetype(r"C:\Windows\Fonts\segoeui.ttf", 11)
    except OSError:
        f_title = f_sub = f_sm = ImageFont.load_default()

    d.text((24, 14), "GLYPHCAST v4.1 — OFFLINE HD ASSET PIPELINE PREVIEW", font=f_title, fill=(255, 218, 120))

    d.text((24, 50), "1. HD MAPS (960x540 RGB)", font=f_sub, fill=(102, 232, 224))
    board.paste(hall.resize((580, 326), Image.Resampling.LANCZOS), (24, 74))
    d.text((24, 404), "hall_sanctuary.png", font=f_sm, fill=(230, 234, 248))
    board.paste(arena.resize((580, 326), Image.Resampling.LANCZOS), (628, 74))
    d.text((628, 404), "arena_courtyard_ruins.png", font=f_sm, fill=(230, 234, 248))

    d.text((24, 434), "2. 13 NEW SKILL MEDALLIONS (64x64 RGBA on checkerboard)", font=f_sub, fill=(255, 200, 110))
    cb80 = _make_checker(80, 80, 8)
    for idx, (sid, im) in enumerate(skills.items()):
        bx = 24 + idx * 106
        by = 460
        board.paste(cb80, (bx, by))
        scaled = im.resize((80, 80), Image.Resampling.NEAREST)
        board.paste(scaled, (bx, by), scaled)
        d.text((bx, by + 84), sid[:14], font=f_sm, fill=(220, 228, 245))
        if len(sid) > 14:
            d.text((bx, by + 96), sid[14:], font=f_sm, fill=(220, 228, 245))

    d.text((24, 588), "3. 15 EQUIPMENT ICONS (64x64 RGBA — Neutral Slate Card, NO baked rarity border)", font=f_sub, fill=(140, 235, 175))
    classes = ["mage", "paladin", "assassin", "swordmaster", "ranger"]
    slots = ["weapon", "armor", "accessory"]
    for ci, cls in enumerate(classes):
        for si, sl in enumerate(slots):
            key = f"{cls}_{sl}"
            im = equips[key]
            bx = 24 + ci * 276 + si * 88
            by = 620
            board.paste(cb80, (bx, by))
            scaled = im.resize((80, 80), Image.Resampling.NEAREST)
            board.paste(scaled, (bx, by), scaled)
            d.text((bx, by + 84), f"{cls[:5]}_{sl[:3]}", font=f_sm, fill=(215, 225, 242))

    d.text((24, 744), "4. NATIVE 1:1 (64x64) VERIFICATION STRIP", font=f_sub, fill=(195, 185, 255))
    cb64 = _make_checker(64, 64, 8)
    for idx, im in enumerate(skills.values()):
        bx = 24 + idx * 72
        board.paste(cb64, (bx, 772))
        board.paste(im, (bx, 772), im)
    for idx, im in enumerate(equips.values()):
        bx = 24 + idx * 72
        board.paste(cb64, (bx, 852))
        board.paste(im, (bx, 852), im)

    board.save(PREVIEW_PATH)
    print("Saved preview:", PREVIEW_PATH)


def main() -> None:
    MAP_DIR.mkdir(parents=True, exist_ok=True)
    SPRITE_DIR.mkdir(parents=True, exist_ok=True)
    hall = build_hall_sanctuary()
    arena = build_arena_courtyard_ruins()
    skills = generate_13_skill_medallions()
    equips = generate_15_equipment_icons()
    build_preview(hall, arena, skills, equips)


if __name__ == "__main__":
    main()

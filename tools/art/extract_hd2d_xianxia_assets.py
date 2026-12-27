"""Extract HD-2D Xianxia assets:
- assets/sprites/chibi/boss_sword_saint_sheet.png (640x640 RGBA, 4x4 grid, Row 0 flipped right)
- assets/sprites/portraits/portrait_sword_saint.png (128x128 RGBA)
- assets/maps/combat_xianxia_temple.png (960x540 RGB cleaned temple bridge arena)
- assets/maps/hall_sanctuary.png (960x540 RGB cleaned frosted-glass hall)
- assets/ui/diorama_{summon,forge,shop,chapters}.png
"""
from __future__ import annotations

from collections import deque
from pathlib import Path

import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFilter

ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")
UP_DIR = ART_DIR / ".user_uploaded"
HALL_SRC = UP_DIR / "media_1798303848934_25853ca4.webp"
SHOP_SRC = UP_DIR / "media_1798304261192_de3c55cc.webp"
SUMMON_SRC = UP_DIR / "media_1798300043913_c885a445.webp"
FORGE_SRC = UP_DIR / "media_1798300046211_fc5a544c.webp"
BOSS_SRC = UP_DIR / "media_1798300048341_a8a6974d.webp"
COMBAT_SRC = ART_DIR / "glyphcast_gameplay_screenshot_1798299527944.jpg"

ROOT = Path(r"d:\Project\Game\Glyphcast")
OUT_BOSS_SHEET = ROOT / "assets/sprites/chibi/boss_sword_saint_sheet.png"
OUT_BOSS_PORTRAIT = ROOT / "assets/portraits/portrait_sword_saint.png"
OUT_COMBAT_BG = ROOT / "assets/maps/combat_xianxia_temple.png"
OUT_HALL_BG = ROOT / "assets/maps/hall_sanctuary.png"
OUT_UI = ROOT / "assets/ui"
OUT_SHOP_ICONS = OUT_UI / "shop_icons"
OUT_PREVIEW = ROOT / "build/hd2d_extraction_preview.png"


def _blend_patch(base: np.ndarray, patch: np.ndarray, mask: np.ndarray, x0: int, y0: int) -> None:
    ph, pw = patch.shape[:2]
    m = mask[:, :, None]
    region = base[y0 : y0 + ph, x0 : x0 + pw].astype(np.float32)
    base[y0 : y0 + ph, x0 : x0 + pw] = np.clip(region * (1.0 - m) + patch.astype(np.float32) * m, 0, 255).astype(np.uint8)


def _flood_remove_flat_bg(cell_rgba: np.ndarray, tol: float = 26.0) -> np.ndarray:
    """Flood-fill flat dark slate (#202731) from all 4 borders into alpha=0."""
    h, w = cell_rgba.shape[:2]
    rgb = cell_rgba[:, :, :3].astype(np.float32)
    # Robust median background sample from 4 corners
    samples = [rgb[2, 2], rgb[2, w - 3], rgb[h - 3, 2], rgb[h - 3, w - 3]]
    bg_ref = np.median(np.array(samples, dtype=np.float32), axis=0)
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            visited[y, x] = True
            q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y, x]:
                visited[y, x] = True
                q.append((x, y))
    while q:
        x, y = q.popleft()
        px = rgb[y, x]
        # Match flat slate background closely (don't eat bright jade mask, cyan swords, or warm steel/gold)
        if float(np.linalg.norm(px - bg_ref)) <= tol and max(px[0], px[1], px[2]) < 86.0:
            cell_rgba[y, x, 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((nx, ny))
    return cell_rgba


def _extract_boss_sheet() -> tuple[Image.Image, Image.Image]:
    src = Image.open(BOSS_SRC).convert("RGBA")
    cw, ch = src.width // 4, src.height // 4  # 256x256 per cell
    out_cell = 160
    sheet = Image.new("RGBA", (out_cell * 4, out_cell * 4), (0, 0, 0, 0))
    foot_y = 148
    target_h = 122

    # First pass: clean each cell & flip Row 0 horizontally so all 4 rows face RIGHT
    cleaned_cells = []
    for r in range(4):
        for c in range(4):
            crop = np.array(src.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)), dtype=np.uint8)
            crop = _flood_remove_flat_bg(crop, tol=25.0)
            img_c = Image.fromarray(crop)
            if r == 0:
                img_c = img_c.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            arr_c = np.array(img_c)
            alpha = arr_c[:, :, 3]
            ys, xs = np.where(alpha > 20)
            if len(xs) == 0:
                cleaned_cells.append((r, c, img_c))
                continue
            bbox = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
            cropped = img_c.crop(bbox)
            # Fit cleanly within 146x122 leaving >= 7px padding on every side
            scale = min(144.0 / float(cropped.width), float(target_h) / float(cropped.height))
            nw = max(1, int(round(cropped.width * scale)))
            nh = max(1, int(round(cropped.height * scale)))
            resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
            cell_out = Image.new("RGBA", (out_cell, out_cell), (0, 0, 0, 0))
            px = (out_cell - nw) // 2
            py = max(6, foot_y - nh)
            cell_out.paste(resized, (px, py), resized)
            sheet.paste(cell_out, (c * out_cell, r * out_cell))
            cleaned_cells.append((r, c, cell_out))

    OUT_BOSS_SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_BOSS_SHEET, "PNG")

    # Build 128x128 dramatic portrait from Row 0 Col 0 (crisp mask & shoulders) over indigo-cyan radial bg
    portrait = Image.new("RGBA", (128, 128), (18, 22, 42, 255))
    dr = ImageDraw.Draw(portrait)
    for rad in range(72, 8, -4):
        t = (72 - rad) / 64.0
        col = (int(18 + 38 * t), int(24 + 80 * t), int(48 + 92 * t), 255)
        dr.ellipse([64 - rad, 56 - rad, 64 + rad, 56 + rad], fill=col)
    # Grab head/jade mask/shoulders directly from Row 3 Col 0 (proud upright front-3/4 pose)
    ref_cell = [im for (rr, cc, im) in cleaned_cells if rr == 0 and cc == 0][0]
    head_crop = ref_cell.crop((34, 18, 130, 114)).resize((116, 116), Image.Resampling.LANCZOS)
    portrait.paste(head_crop, (6, 10), head_crop)
    OUT_BOSS_PORTRAIT.parent.mkdir(parents=True, exist_ok=True)
    portrait.save(OUT_BOSS_PORTRAIT, "PNG")
    return sheet, portrait


def _clean_combat_bg() -> Image.Image:
    """Clean top HUD, center fighting characters, and bottom controls cleanly (no horizontal streaks)."""
    src = Image.open(COMBAT_SRC).convert("RGB")
    arr = np.array(src, dtype=np.uint8)
    rng = np.random.default_rng(101)

    # 1) Top HUD strip (y=0..136): smooth starry night sky erasing italic subtitle too, keeping moon
    ref = arr[134:150, :, :].mean(axis=0).astype(np.float32)
    sky = np.zeros((144, arr.shape[1], 3), dtype=np.float32)
    for y in range(144):
        t = y / 143.0
        row_c = ref * (0.44 + 0.56 * t)
        k = np.ones(61, dtype=np.float32) / 61.0
        for ch in range(3):
            row_c[:, ch] = np.convolve(np.pad(row_c[:, ch], 30, mode="edge"), k, mode="valid")
        sky[y, :, :] = row_c
    m_top = np.ones((144, arr.shape[1]), dtype=np.float32)
    for y in range(114, 144):
        t = (143 - y) / 29.0
        m_top[y, :] = t * t * (3.0 - 2.0 * t)
    # Keep full moon + astrolabe glow around (965, 165)
    yg, xg = np.ogrid[0:144, 0:arr.shape[1]]
    mdist = np.sqrt(((xg - 965.0) / 118.0) ** 2 + ((yg - 165.0) / 86.0) ** 2)
    m_top *= np.where(yg >= 84, np.clip((mdist - 0.80) / 0.30, 0.0, 1.0), 1.0)
    _blend_patch(arr, np.clip(sky, 0, 255).astype(np.uint8), m_top, 0, 0)

    # 2) Rebuild misty moonlit valley cleanly behind center fighters (x=330..1100, y=242..538)
    cx0, cy0, cx1, cy1 = 330, 242, 1100, 538
    cw, ch = cx1 - cx0, cy1 - cy0
    # Base smooth vertical atmospheric gradient matching temple night fog (top dark teal -> bottom misty cyan-slate)
    top_col = np.array([28.0, 44.0, 58.0], dtype=np.float32)
    mid_col = np.array([44.0, 68.0, 82.0], dtype=np.float32)
    bot_col = np.array([66.0, 92.0, 104.0], dtype=np.float32)
    val_img = Image.new("RGB", (cw, ch), (28, 44, 58))
    dr = ImageDraw.Draw(val_img)
    for y in range(ch):
        t = y / float(ch - 1)
        c = top_col * (1.0 - t * 2.0) + mid_col * (t * 2.0) if t < 0.5 else mid_col * (1.0 - (t - 0.5) * 2.0) + bot_col * ((t - 0.5) * 2.0)
        dr.line([(0, y), (cw, y)], fill=(int(c[0]), int(c[1]), int(c[2])))
    # Layer 1: distant jagged mountain peaks silhouette
    far_peaks = [(0, ch), (0, 130), (68, 72), (140, 118), (225, 48), (310, 112), (390, 68), (470, 128), (558, 74), (642, 116), (cw, 88), (cw, ch)]
    dr.polygon(far_peaks, fill=(24, 38, 52))
    # Layer 2: mid-ground misty pagoda spire silhouette on left-mid & ridge on right
    mid_ridge = [(0, ch), (0, 185), (120, 152), (240, 192), (370, 166), (510, 198), (640, 160), (cw, 188), (cw, ch)]
    dr.polygon(mid_ridge, fill=(32, 48, 62))
    # Distant ruined wall/pagoda hint
    dr.rectangle([175, 132, 222, 188], fill=(26, 40, 52))
    dr.polygon([(165, 132), (198, 108), (232, 132)], fill=(26, 40, 52))
    dr.polygon([(172, 116), (198, 96), (225, 116)], fill=(22, 34, 46))
    # Soft drifting mist clouds layered over lower valley
    val_arr = np.array(val_img.filter(ImageFilter.GaussianBlur(radius=3)), dtype=np.float32)
    yy_f = np.linspace(0.0, 1.0, ch, dtype=np.float32)[:, None, None]
    mist_band = np.clip((yy_f - 0.45) / 0.55, 0.0, 1.0)
    mist_col = np.array([76.0, 102.0, 112.0], dtype=np.float32)[None, None, :]
    val_arr = val_arr * (1.0 - mist_band * 0.42) + mist_col * (mist_band * 0.42)
    # Soft moon backlight tint around right-top of patch
    yg_m, xg_m = np.ogrid[0:ch, 0:cw]
    moon_glow = np.exp(-(((xg_m - 635.0) / 210.0) ** 2 + ((yg_m + 55.0) / 160.0) ** 2))[:, :, None]
    val_arr += moon_glow * np.array([34.0, 52.0, 68.0], dtype=np.float32)
    val_arr += rng.normal(0.0, 2.0, (ch, cw, 1)).astype(np.float32)

    # Feathered soft mist veil covering fighters/slashes/swords without a hard rectangle edge
    mask_img = Image.new("L", (cw, ch), 0)
    mdr = ImageDraw.Draw(mask_img)
    mdr.rounded_rectangle([36, 42, cw - 36, ch], radius=72, fill=255)
    mask_mid = np.array(mask_img.filter(ImageFilter.GaussianBlur(radius=32)), dtype=np.float32) / 255.0
    # Exclude upper-right moon & astrolabe glow (centered at image 965, 165 -> rel 635, -77)
    moon_keep = np.sqrt(((xg_m - 635.0) / 172.0) ** 2 + ((yg_m + 77.0) / 155.0) ** 2)
    mask_mid *= np.clip((moon_keep - 0.85) / 0.25, 0.0, 1.0)
    # Also softly cover bottom-most cyan sword peeking at moon bottom (x=945, y=260 -> rel 615, 18)
    _blend_patch(arr, np.clip(val_arr, 0, 255).astype(np.uint8), mask_mid, cx0, cy0)

    # 3) Clean stone bridge surface (y=536..598, x=318..1034): tile clean bridge slab from x=212..318
    bx0, by0, bx1, by1 = 318, 536, 1034, 598
    bw, bh = bx1 - bx0, by1 - by0
    bridge_tile = arr[536:598, 212:318, :]
    mir = np.concatenate([bridge_tile, bridge_tile[:, ::-1, :]], axis=1)
    reps = int(np.ceil(bw / mir.shape[1]))
    bridge_patch = np.tile(mir, (1, reps, 1))[:, :bw, :].astype(np.float32)
    m_br = np.ones((bh, bw), dtype=np.float32)
    for c in range(18):
        t = (c + 1) / 18.0
        m_br[:, c] = t; m_br[:, -1 - c] = t
    _blend_patch(arr, np.clip(bridge_patch, 0, 255).astype(np.uint8), m_br, bx0, by0)

    # 4) Clean bottom-left joystick & bottom-right mini buttons using clean lower dark stone
    stone_sample = arr[620:700, 220:320, :].mean(axis=(0, 1)).astype(np.float32)
    def _clean_stone_box(x0: int, y0: int, x1: int, y1: int) -> None:
        pw, ph = x1 - x0, y1 - y0
        p = np.broadcast_to(stone_sample * 0.92, (ph, pw, 3)).copy()
        p += rng.normal(0.0, 2.4, (ph, pw, 1)).astype(np.float32)
        for ry in range(32, ph, 36):
            p[ry, :, :] *= 0.72
        m = np.ones((ph, pw), dtype=np.float32)
        for r in range(10):
            m[r, :] = (r + 1) / 10.0
        for c in range(10):
            t = (c + 1) / 10.0
            m[:, c] = np.minimum(m[:, c], t)
            m[:, -1 - c] = np.minimum(m[:, -1 - c], t)
        _blend_patch(arr, np.clip(p, 0, 255).astype(np.uint8), m, x0, y0)

    _clean_stone_box(26, 600, 162, 728)
    _clean_stone_box(952, 578, 1340, 750)

    out = Image.fromarray(arr).resize((960, 540), Image.Resampling.LANCZOS)
    OUT_COMBAT_BG.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT_COMBAT_BG, "PNG")
    return out


def _clean_hall_bg() -> Image.Image:
    """Clean dynamic overlays from the moonlit Xianxia Sanctuary Hall (1344x756) while keeping the full moon and all 5 plaques."""
    src = Image.open(HALL_SRC).convert("RGB")
    arr = np.array(src, dtype=np.uint8)
    rng = np.random.default_rng(7)

    # 1) Top-left avatar badge (x=14..348, y=12..106) and 3 resource pills (x=348..668, y=34..92)
    sky_tl = np.zeros((108, 672, 3), dtype=np.float32)
    bot_ref = arr[106:120, 0:672, :].mean(axis=0).astype(np.float32)
    sky_side = arr[24:96, 676:716, :].mean(axis=1).astype(np.float32)
    k = np.ones(45, dtype=np.float32) / 45.0
    for c in range(3):
        bot_ref[:, c] = np.convolve(np.pad(bot_ref[:, c], 22, mode="edge"), k, mode="valid")
    for y in range(108):
        ty = y / 107.0
        sy = int(np.clip((y - 24) * 71.0 / 83.0, 0, 71))
        for x in range(672):
            if x >= 340:
                tx = (x - 340.0) / 331.0
                sky_tl[y, x] = bot_ref[x] * (0.48 + 0.52 * ty) * (1.0 - tx * 0.35) + sky_side[sy] * (tx * 0.35)
            else:
                sky_tl[y, x] = bot_ref[x] * (0.36 + 0.64 * ty)
    m_tl_img = Image.new("L", (672, 108), 0)
    mdr = ImageDraw.Draw(m_tl_img)
    mdr.rounded_rectangle([12, 10, 346, 102], radius=12, fill=255)
    mdr.rounded_rectangle([344, 30, 666, 92], radius=24, fill=255)
    m_tl = np.array(m_tl_img.filter(ImageFilter.GaussianBlur(radius=6)), dtype=np.float32) / 255.0
    _blend_patch(arr, np.clip(sky_tl + rng.normal(0.0, 1.5, (108, 672, 1)), 0, 255).astype(np.uint8), m_tl, 0, 0)

    # 2) Top-right 5 global utility buttons (x=904..1332, y=14..116) — preserve full moon at x<=902!
    rx0, ry0, rx1, ry1 = 904, 14, 1334, 116
    rw, rh = rx1 - rx0, ry1 - ry0
    r_bot = arr[116:132, rx0:rx1, :].mean(axis=0).astype(np.float32)
    k_r = np.ones(35, dtype=np.float32) / 35.0
    for c in range(3):
        r_bot[:, c] = np.convolve(np.pad(r_bot[:, c], 17, mode="edge"), k_r, mode="valid")
    tr_patch = np.zeros((rh, rw, 3), dtype=np.float32)
    for y in range(rh):
        t = y / float(rh - 1)
        tr_patch[y, :, :] = r_bot * (0.34 + 0.66 * (t ** 1.05))
    tr_img = Image.new("L", (rw, rh), 0)
    tdr = ImageDraw.Draw(tr_img)
    tdr.rounded_rectangle([6, 4, rw - 4, rh - 4], radius=10, fill=255)
    m_tr = np.array(tr_img.filter(ImageFilter.GaussianBlur(radius=5)), dtype=np.float32) / 255.0
    yg_r, xg_r = np.ogrid[ry0:ry1, rx0:rx1]
    moon_dist = np.sqrt((xg_r - 865.0) ** 2 + (yg_r - 64.0) ** 2)
    m_tr *= np.clip((moon_dist - 47.0) / 8.0, 0.0, 1.0)
    _blend_patch(arr, np.clip(tr_patch + rng.normal(0.0, 1.4, (rh, rw, 1)), 0, 255).astype(np.uint8), m_tr, rx0, ry0)

    # 3) Clean left pavilion 4 heroes using mirrored clean railing/mist/floor profile from x=410..444
    # Keep wooden pillar at x<=90 and golden rune rings along floor y>=384 untouched!
    dx0, dy0, dx1, dy1 = 94, 224, 398, 388
    dw, dh = dx1 - dx0, dy1 - dy0
    ref_strip = arr[dy0:dy1, 410:444, :]
    mir_strip = np.concatenate([ref_strip, ref_strip[:, ::-1, :]], axis=1)
    reps = int(np.ceil(dw / mir_strip.shape[1]))
    pav_patch = np.tile(mir_strip, (1, reps, 1))[:, :dw, :].astype(np.float32)
    # Darken slightly on left inside pavilion shade for natural lighting match
    shade_x = np.linspace(0.76, 1.00, dw, dtype=np.float32)[None, :, None]
    pav_patch = pav_patch * shade_x + rng.normal(0.0, 1.6, (dh, dw, 1)).astype(np.float32)
    m_pav = np.ones((dh, dw), dtype=np.float32)
    m_pav_img = Image.new("L", (dw, dh), 0)
    pdr = ImageDraw.Draw(m_pav_img)
    pdr.rounded_rectangle([4, 6, dw - 4, dh - 2], radius=16, fill=255)
    m_pav = np.array(m_pav_img.filter(ImageFilter.GaussianBlur(radius=6)), dtype=np.float32) / 255.0
    _blend_patch(arr, np.clip(pav_patch, 0, 255).astype(np.uint8), m_pav, dx0, dy0)

    # Clean the tiny boot tips & robe hems peeking at y=386..406 over the golden rune rings
    m_boots = np.zeros((arr.shape[0], arr.shape[1]), dtype=np.uint8)
    cv2.rectangle(m_boots, (118, 384), (178, 404), 255, -1)
    cv2.rectangle(m_boots, (238, 384), (288, 408), 255, -1)
    inpainted_b = cv2.inpaint(arr, m_boots, inpaintRadius=8, flags=cv2.INPAINT_TELEA)
    mb_f = cv2.GaussianBlur(m_boots.astype(np.float32) / 255.0, (0, 0), sigmaX=1.5)[:, :, None]
    arr = np.clip(arr.astype(np.float32) * (1.0 - mb_f) + inpainted_b.astype(np.float32) * mb_f, 0, 255).astype(np.uint8)

    # Snapshot unmodified source before Step 4A so the true widest equator of the medallion (y=577) stays intact!
    orig_med = arr.copy()

    # 4A) Clean entire center walkway + old medallion (y=438..646, x=572..772) with real cracked blue-slate stone
    sx0, sy0, sx1, sy1 = 572, 438, 772, 646
    sw, sh = sx1 - sx0, sy1 - sy0
    src_tile = orig_med[650:708, 598:746, :].astype(np.float32)  # genuine cracked stone grain from clean lower walkway
    mir_v = np.concatenate([src_tile, src_tile[::-1, :, :]], axis=0)
    reps_v = int(np.ceil(sh / mir_v.shape[0]))
    mir_h = np.concatenate([mir_v, mir_v[:, ::-1, :]], axis=1)
    reps_h = int(np.ceil(sw / mir_h.shape[1]))
    stone_tex = np.tile(mir_h, (reps_v, reps_h, 1))[:sh, :sw, :]
    # Match smooth row luminance from clean side strips just inside the golden rune rails
    left_strip = np.array([orig_med[y, int(586 - (y - 438) * 0.22):int(596 - (y - 438) * 0.22), :].mean(axis=0) for y in range(sy0, sy1)], dtype=np.float32)
    right_strip = np.array([orig_med[y, int(748 + (y - 438) * 0.22):int(758 + (y - 438) * 0.22), :].mean(axis=0) for y in range(sy0, sy1)], dtype=np.float32)
    tx_s = np.linspace(0.0, 1.0, sw, dtype=np.float32)[None, :, None]
    target_lum = left_strip[:, None, :] * (1.0 - tx_s) + right_strip[:, None, :] * tx_s
    k_l = np.ones(25, dtype=np.float32) / 25.0
    for c in range(3):
        t_col = target_lum[:, :, c]
        mean_r = t_col.mean(axis=1)
        mean_sm = np.convolve(np.pad(mean_r, 12, mode="edge"), k_l, mode="valid")
        target_lum[:, :, c] = t_col * (mean_sm / np.maximum(mean_r, 1.0))[:, None]
    stone_detail = (stone_tex - stone_tex.mean(axis=(0, 1), keepdims=True)) * 0.75
    stone_patch = np.clip(target_lum + stone_detail, 0, 255).astype(np.uint8)
    # Build walkway-rail-aware trapezoidal mask so golden side rune rails are NEVER touched!
    m_up_img = Image.new("L", (sw, sh), 0)
    udr = ImageDraw.Draw(m_up_img)
    udr.polygon([(22, 0), (sw - 22, 0), (sw - 4, sh), (4, sh)], fill=255)
    m_up = np.array(m_up_img.filter(ImageFilter.GaussianBlur(radius=6)), dtype=np.float32) / 255.0
    # Fade top & bottom softly into existing cracked stone
    for r in range(12):
        m_up[r, :] *= (r + 1) / 12.0
        m_up[sh - 1 - r, :] *= (r + 1) / 12.0
    _blend_patch(arr, stone_patch, m_up, sx0, sy0)

    # 4B) Render ONE single true geometric perspective circular medallion at (671, 577) — zero mirror seam!
    mcx, mcy = 671, 577
    med_layer = arr.copy()
    # 1) Outer carved stone bevel ring (rx=96, ry=62) + dark recessed outline
    cv2.ellipse(med_layer, (mcx, mcy), (98, 64), 0, 0, 360, (24, 31, 40), -1, cv2.LINE_AA)
    cv2.ellipse(med_layer, (mcx, mcy), (95, 61), 0, 0, 360, (60, 71, 82), -1, cv2.LINE_AA)
    # Subtle stone rim highlight along outer ellipse upper edge
    cv2.ellipse(med_layer, (mcx, mcy), (94, 60), 0, 195, 345, (82, 96, 108), 2, cv2.LINE_AA)
    # 2) 16 true radial stone block joints evenly around 360 degrees (no horizontal mirror crease!)
    for idx in range(16):
        ang = np.deg2rad(idx * 22.5 + 11.25)
        p_in = (int(round(mcx + np.cos(ang) * 76.0)), int(round(mcy + np.sin(ang) * 48.0)))
        p_out = (int(round(mcx + np.cos(ang) * 96.0)), int(round(mcy + np.sin(ang) * 62.0)))
        cv2.line(med_layer, p_in, p_out, (26, 33, 42), 2, cv2.LINE_AA)
        p_in_hi = (int(round(mcx + np.cos(ang + 0.03) * 77.0)), int(round(mcy + np.sin(ang + 0.03) * 49.0)))
        p_out_hi = (int(round(mcx + np.cos(ang + 0.03) * 94.0)), int(round(mcy + np.sin(ang + 0.03) * 60.0)))
        cv2.line(med_layer, p_in_hi, p_out_hi, (76, 89, 100), 1, cv2.LINE_AA)
    # 3) Recessed dark rune channel (rx=76, ry=48 -> rx=56, ry=34) + double golden ellipse borders
    cv2.ellipse(med_layer, (mcx, mcy), (77, 49), 0, 0, 360, (24, 31, 40), -1, cv2.LINE_AA)
    cv2.ellipse(med_layer, (mcx, mcy), (75, 47), 0, 0, 360, (43, 51, 60), -1, cv2.LINE_AA)
    cv2.ellipse(med_layer, (mcx, mcy), (74, 46), 0, 0, 360, (156, 141, 92), 2, cv2.LINE_AA)
    cv2.ellipse(med_layer, (mcx, mcy), (57, 35), 0, 0, 360, (156, 141, 92), 2, cv2.LINE_AA)
    # 4) 12 small distinct geometric golden rune glyphs evenly spaced around 360 degrees
    for g_i in range(12):
        ang = np.deg2rad(g_i * 30.0)
        gx = int(round(mcx + np.cos(ang) * 65.5))
        gy = int(round(mcy + np.sin(ang) * 40.5))
        gc = (162, 146, 94)
        if g_i % 3 == 0:
            pts = np.array([[gx, gy - 4], [gx + 5, gy], [gx, gy + 4], [gx - 5, gy]], np.int32)
            cv2.polylines(med_layer, [pts], True, gc, 1, cv2.LINE_AA)
            cv2.circle(med_layer, (gx, gy), 1, (190, 174, 118), -1, cv2.LINE_AA)
        elif g_i % 3 == 1:
            cv2.line(med_layer, (gx - 4, gy - 2), (gx + 4, gy - 2), gc, 1, cv2.LINE_AA)
            cv2.line(med_layer, (gx, gy - 4), (gx, gy + 4), gc, 1, cv2.LINE_AA)
            cv2.line(med_layer, (gx - 3, gy + 3), (gx + 3, gy + 3), gc, 1, cv2.LINE_AA)
        else:
            cv2.line(med_layer, (gx - 4, gy - 3), (gx + 4, gy + 3), gc, 1, cv2.LINE_AA)
            cv2.line(med_layer, (gx + 4, gy - 3), (gx - 4, gy + 3), gc, 1, cv2.LINE_AA)
            cv2.line(med_layer, (gx - 5, gy), (gx + 5, gy), (138, 124, 80), 1, cv2.LINE_AA)
    # 5) Inner cracked slate stone disk (rx=55, ry=33) with genuine texture & subtle portal top glow
    cv2.ellipse(med_layer, (mcx, mcy), (55, 33), 0, 0, 360, (24, 31, 40), -1, cv2.LINE_AA)
    in_x0, in_y0, in_x1, in_y1 = mcx - 54, mcy - 32, mcx + 54, mcy + 32
    in_src = orig_med[650:714, 616:724, :].astype(np.float32)
    in_base = np.array([58.0, 68.0, 78.0], dtype=np.float32)
    in_det = (in_src - in_src.mean(axis=(0, 1), keepdims=True)) * 0.65
    in_grad = np.linspace(1.10, 0.90, in_y1 - in_y0, dtype=np.float32)[:, None, None]
    in_patch = np.clip(in_base[None, None, :] * in_grad + in_det, 0, 255).astype(np.uint8)
    yy_i, xx_i = np.ogrid[0 : in_y1 - in_y0, 0 : in_x1 - in_x0]
    ell_i = ((xx_i - 54.0) / 53.0) ** 2 + ((yy_i - 32.0) / 31.0) ** 2
    _blend_patch(med_layer, in_patch, np.clip((1.02 - ell_i) / 0.08, 0.0, 1.0), in_x0, in_y0)

    # Blend subtle authentic stone grain across the medallion rings so it matches the surrounding pixel-art temple
    noise = rng.normal(0.0, 2.2, (med_layer.shape[0], med_layer.shape[1], 1)).astype(np.float32)
    med_layer = np.clip(med_layer.astype(np.float32) + noise, 0, 255).astype(np.uint8)
    # Apply subtle vertical lighting gradient (cooler/brighter near portal stairs)
    m_med_mask = np.zeros((arr.shape[0], arr.shape[1]), dtype=np.float32)
    cv2.ellipse(m_med_mask, (mcx, mcy), (98, 64), 0, 0, 360, 1.0, -1, cv2.LINE_AA)
    m_med_3 = m_med_mask[:, :, None]
    arr = np.clip(arr.astype(np.float32) * (1.0 - m_med_3) + med_layer.astype(np.float32) * m_med_3, 0, 255).astype(np.uint8)

    # 5) Bottom-left joystick (tight circle covering outer bevel ring)
    mask_js = np.zeros((arr.shape[0], arr.shape[1]), dtype=np.uint8)
    cv2.circle(mask_js, (124, 636), 96, 255, -1)
    mask_js[:, 222:] = 0
    inpainted_js = cv2.inpaint(arr, mask_js, inpaintRadius=14, flags=cv2.INPAINT_TELEA)
    m_js = cv2.GaussianBlur(mask_js.astype(np.float32) / 255.0, (0, 0), sigmaX=2.5)[:, :, None]
    js_grain = inpainted_js.astype(np.float32) + rng.normal(0.0, 1.6, (arr.shape[0], arr.shape[1], 1)).astype(np.float32)
    arr = np.clip(arr.astype(np.float32) * (1.0 - m_js) + js_grain * m_js, 0, 255).astype(np.uint8)

    # 6) Bottom-center hint bar (x=432..912, y=706..756) via clean Telea inpaint
    mask_hb = np.zeros((arr.shape[0], arr.shape[1]), dtype=np.uint8)
    cv2.rectangle(mask_hb, (432, 706), (912, 755), 255, -1)
    inpainted_hb = cv2.inpaint(arr, mask_hb, inpaintRadius=12, flags=cv2.INPAINT_TELEA)
    m_hb = cv2.GaussianBlur(mask_hb.astype(np.float32) / 255.0, (0, 0), sigmaX=2.0)[:, :, None]
    arr = np.clip(arr.astype(np.float32) * (1.0 - m_hb) + inpainted_hb.astype(np.float32) * m_hb, 0, 255).astype(np.uint8)

    out = Image.fromarray(arr).resize((960, 540), Image.Resampling.LANCZOS)
    OUT_HALL_BG.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT_HALL_BG, "PNG")
    return out


def _flood_remove_shop_bg(cell_rgba: np.ndarray, tol: float = 34.0, max_luma: float = 115.0, strip_low_sat: bool = True) -> np.ndarray:
    """Flood-fill dark blue-slate shop card bg from borders into alpha=0 while keeping bright potion/stone/ticket colors."""
    h, w = cell_rgba.shape[:2]
    rgb = cell_rgba[:, :, :3].astype(np.float32)
    samples = [rgb[2, 2], rgb[2, w - 3], rgb[h - 3, 2], rgb[h - 3, w - 3]]
    bg_ref = np.median(np.array(samples, dtype=np.float32), axis=0)
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            visited[y, x] = True
            q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y, x]:
                visited[y, x] = True
                q.append((x, y))
    while q:
        x, y = q.popleft()
        px = rgb[y, x]
        luma = float(max(px[0], px[1], px[2]))
        sat = float(max(px[0], px[1], px[2]) - min(px[0], px[1], px[2]))
        if (float(np.linalg.norm(px - bg_ref)) <= tol and luma < max_luma) or (strip_low_sat and luma < 86.0 and sat < 36.0):
            cell_rgba[y, x, 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((nx, ny))
    return cell_rgba


def _extract_shop_icons() -> Image.Image:
    src = Image.open(SHOP_SRC).convert("RGBA")
    OUT_SHOP_ICONS.mkdir(parents=True, exist_ok=True)
    specs = [
        ("shop_hp_potion.png", (672, 174, 794, 294), 48.0, 128.0, True),
        ("shop_mp_elixir.png", (894, 174, 1016, 294), 38.0, 118.0, True),
        ("shop_forge_stones.png", (1114, 174, 1236, 294), 32.0, 96.0, False),
        ("shop_summon_ticket.png", (672, 410, 794, 512), 38.0, 112.0, True),
        ("shop_glyph_shard.png", (894, 410, 1016, 512), 38.0, 116.0, True),
        ("shop_stamina_vial.png", (1114, 410, 1236, 512), 38.0, 112.0, True),
    ]
    sheet = Image.new("RGB", (6 * 56, 56), (22, 30, 44))
    for i, (fname, box, tol, ml, sls) in enumerate(specs):
        crop = np.array(src.crop(box), dtype=np.uint8)
        crop = _flood_remove_shop_bg(crop, tol=tol, max_luma=ml, strip_low_sat=sls)
        im_c = Image.fromarray(crop)
        alpha = np.array(im_c)[:, :, 3]
        ys, xs = np.where(alpha > 20)
        if len(xs) > 0:
            im_c = im_c.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        scale = min(44.0 / float(max(1, im_c.width)), 44.0 / float(max(1, im_c.height)))
        nw, nh = max(1, int(round(im_c.width * scale))), max(1, int(round(im_c.height * scale)))
        resized = im_c.resize((nw, nh), Image.Resampling.LANCZOS)
        out_ic = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        out_ic.paste(resized, ((48 - nw) // 2, (48 - nh) // 2), resized)
        out_ic.save(OUT_SHOP_ICONS / fname, "PNG")
        sheet.paste(out_ic, (i * 56 + 4, 4), out_ic)
        print(f"Saved shop icon: {OUT_SHOP_ICONS / fname}")
    sheet.save(ROOT / "build/shop_icons_preview.png", "PNG")
    return sheet


def _extract_dioramas() -> dict[str, Image.Image]:
    OUT_UI.mkdir(parents=True, exist_ok=True)
    d_summon = Image.open(SUMMON_SRC).convert("RGB").crop((235, 110, 985, 650)).resize((320, 224), Image.Resampling.LANCZOS)
    d_forge = Image.open(FORGE_SRC).convert("RGB").crop((52, 128, 542, 668)).resize((220, 240), Image.Resampling.LANCZOS)
    d_shop = Image.open(SHOP_SRC).convert("RGB").crop((44, 134, 558, 592)).resize((200, 240), Image.Resampling.LANCZOS)
    d_chapters = Image.open(COMBAT_SRC).convert("RGB").crop((190, 112, 1288, 608)).resize((320, 144), Image.Resampling.LANCZOS)

    out = {
        "diorama_summon.png": d_summon,
        "diorama_forge.png": d_forge,
        "diorama_shop.png": d_shop,
        "diorama_chapters.png": d_chapters,
    }
    for name, img in out.items():
        img.save(OUT_UI / name, "PNG")
        print(f"Saved diorama: {OUT_UI / name} {img.size}")
    return out


def main() -> None:
    boss_sheet, boss_portrait = _extract_boss_sheet()
    print(f"Saved boss sheet: {OUT_BOSS_SHEET} {boss_sheet.size}")
    print(f"Saved boss portrait: {OUT_BOSS_PORTRAIT} {boss_portrait.size}")
    combat_bg = _clean_combat_bg()
    print(f"Saved combat bg: {OUT_COMBAT_BG} {combat_bg.size}")
    hall_bg = _clean_hall_bg()
    print(f"Saved hall bg: {OUT_HALL_BG} {hall_bg.size}")
    dioramas = _extract_dioramas()
    _extract_shop_icons()

    # Build combined visual QA preview sheet (960x720)
    prev = Image.new("RGB", (960, 720), (16, 18, 28))
    prev.paste(hall_bg.resize((476, 268), Image.Resampling.LANCZOS), (4, 4))
    prev.paste(combat_bg.resize((476, 268), Image.Resampling.LANCZOS), (484, 4))
    # Boss 4x4 sheet on dark slate
    sheet_bg = Image.new("RGBA", (320, 320), (30, 36, 52, 255))
    sheet_small = boss_sheet.resize((320, 320), Image.Resampling.LANCZOS)
    sheet_bg.paste(sheet_small, (0, 0), sheet_small)
    prev.paste(sheet_bg.convert("RGB"), (4, 278))
    prev.paste(boss_portrait.convert("RGB"), (332, 278))
    prev.paste(dioramas["diorama_chapters.png"], (468, 278))
    prev.paste(dioramas["diorama_shop.png"], (468, 428))
    prev.paste(dioramas["diorama_summon.png"].resize((210, 147), Image.Resampling.LANCZOS), (674, 428))
    prev.paste(dioramas["diorama_forge.png"].resize((130, 142), Image.Resampling.LANCZOS), (332, 428))
    OUT_PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    prev.save(OUT_PREVIEW, "PNG")
    print(f"Saved preview: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()

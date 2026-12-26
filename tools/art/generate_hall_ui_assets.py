"""Glyphcast Milestone 3 — Offline Deterministic Hall & UI Asset Generator.

Uses Pillow + NumPy only (zero external APIs / network calls).
Outputs:
  - assets/sprites/chibi/merchant_npc.png  (128x128 RGBA clean merchant only, NO shelf)
  - assets/ui/portal_vortex.png            (128x128 RGBA Dark Fantasy arcane vortex)
  - assets/ui/pedestal_rune.png            (96x96 RGBA etched Dark Fantasy floor rune sigil)
  - assets/ui/plaque_frame.png             (64x24 RGBA ornate beveled 9-slice nameplate crest)
  - assets/ui/panel_dark_gold.png          (48x48 RGBA 9-slice panel)
  - assets/ui/panel_teal.png               (48x48 RGBA 9-slice panel)
  - assets/ui/panel_crimson.png            (48x48 RGBA 9-slice panel)
  - assets/ui/panel_sub.png                (32x32 RGBA inset sub-panel card)
  - assets/ui/btn_normal.png               (32x24 RGBA 9-slice button)
  - assets/ui/btn_hover.png                (32x24 RGBA 9-slice button)
  - assets/ui/btn_pressed.png              (32x24 RGBA 9-slice button)
  - assets/ui/btn_disabled.png             (32x24 RGBA 9-slice button)
  - assets/ui/btn_gold.png                 (32x24 RGBA 9-slice gold action/active button)
  - assets/ui/btn_teal.png                 (32x24 RGBA 9-slice teal action button)
  - assets/ui/btn_green.png                (32x24 RGBA 9-slice emerald confirm/claim button)
  - assets/ui/btn_crimson.png              (32x24 RGBA 9-slice crimson/epic button)
  - assets/ui/bar_frame.png                (24x12 RGBA progress bar casing)
  - assets/ui/progress_bg.png              (16x12 RGBA 9-slice progress bar track)
  - assets/ui/progress_fill_gold.png       (16x12 RGBA 9-slice gold progress fill)
  - assets/ui/progress_fill_teal.png       (16x12 RGBA 9-slice teal progress fill)
  - build/hall_ui_preview.png              (Visual QA contact sheet)
"""

from collections import deque
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\Project\Game\Glyphcast")
ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")

CHIBI_DIR = ROOT / "assets" / "sprites" / "chibi"
UI_DIR = ROOT / "assets" / "ui"
PREVIEW_PATH = ROOT / "build" / "hall_ui_preview.png"


def _extract_clean_merchant() -> Image.Image:
    """Extract ONLY the hooded merchant from bosses_merchant_concept_sheet, removing shelf & glow blob."""
    sheet_path = ART_DIR / "bosses_merchant_concept_sheet_1798249443431.jpg"
    sheet = Image.open(sheet_path).convert("RGB")
    # Crop centered around merchant + margin: (950, 355, 1275, 625) -> 325x270
    crop = sheet.crop((950, 355, 1275, 625))
    arr = np.array(crop, dtype=np.float32)
    h, w, _ = arr.shape

    # Sample pure dark slate background from top-left corner of crop
    bg_patch = arr[4:36, 4:48].reshape(-1, 3)
    bg_col = np.median(bg_patch, axis=0)
    dist = np.linalg.norm(arr - bg_col, axis=2)

    # Polygon mask isolating the merchant character strictly from the wooden shelf & floor shadow
    # Coordinates verified in 325x270 crop:
    # - Left side includes potion bottle (x~44..88, y~95..165)
    # - Top hood peak (x~140, y~40) -> hood tip (x~180, y~65)
    # - Right separation along hood/shoulder/cloak edge before wooden shelf posts
    # - Bottom trims floor ellipse shadow cleanly below boots (y~252)
    poly_mask = Image.new("L", (w, h), 0)
    pd = ImageDraw.Draw(poly_mask)
    merchant_poly = [
        (36, 92),
        (78, 72),
        (96, 44),
        (132, 34),
        (168, 42),
        (182, 62),
        (178, 72),
        (162, 82),
        (167, 105),
        (164, 132),
        (171, 166),
        (178, 202),
        (184, 244),
        (172, 253),
        (152, 255),
        (132, 252),
        (114, 252),
        (82, 252),
        (68, 242),
        (74, 198),
        (56, 164),
        (40, 146),
    ]
    pd.polygon(merchant_poly, fill=255)
    # Soft 1px feather at polygon boundary so cape/shelf cut never looks aliased
    poly_arr = np.array(poly_mask, dtype=np.float32) / 255.0

    # Exterior floodfill on background + teal glow halo around potion bottle
    # Note: merchant face interior is pitch black (~14,12,16), whereas bg is (~36,38,48) -> dist ~28
    # Border-seeded floodfill only enters from exterior and stops at dark hood outline!
    is_bg_cand = (dist < 25.0) | (poly_arr < 0.5)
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

    alpha = np.where(visited, 0.0, 255.0)
    alpha *= poly_arr

    # Also clean the faint teal glow halo around the potion on the left (x=36..86, y=88..162):
    # Only keep the solid bottle glass/cork/hand, feathering out the misty background halo
    yy, xx = np.indices((h, w), dtype=np.float32)
    glow_zone = (xx < 92) & (yy > 84) & (yy < 168) & (alpha > 0)
    # In the glow zone, pixels that are mostly desaturated/teal-gray ambient glow have low brightness or high G/B diff vs bg
    # Bottle rim & green liquid are bright (lum > 110) or dark ink outline (< 48)
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    # Background glow halo has lum ~45..95 and green-teal hue without ink outline
    halo_like = glow_zone & (dist < 62.0) & (lum > 38.0) & (lum < 105.0) & (arr[:, :, 1] > arr[:, :, 0] + 10.0)
    # Soft fade on halo rather than hard circle
    fade_t = np.clip((dist - 24.0) / 36.0, 0.0, 1.0)
    alpha[halo_like] = np.minimum(alpha[halo_like], fade_t[halo_like] * 130.0)

    # Remove tiny isolated specks (< 85 px) and stray halo dots around potion
    fg = alpha > 24.0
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
    max_comp = max((len(c) for c in comps), default=0)
    for comp in comps:
        if len(comp) < max(90, int(max_comp * 0.012)):
            for py, px in comp:
                alpha[py, px] = 0.0

    # Slight 1px outer edge anti-halo feather
    a_u8 = np.clip(alpha, 0, 255).astype(np.uint8)
    eroded = np.array(Image.fromarray(a_u8, mode="L").filter(ImageFilter.MinFilter(3)))
    edge = (a_u8 > 0) & (eroded == 0)
    soft = edge & (dist < 52.0)
    alpha_f = a_u8.astype(np.float32)
    alpha_f[soft] = np.minimum(alpha_f[soft], np.clip((dist[soft] - 18.0) / 34.0, 0.35, 1.0) * 255.0)

    # Add a subtle crisp dark contour along the cut right cloak edge where shelf wood touched
    rgba = np.dstack([arr.astype(np.uint8), np.clip(alpha_f, 0, 255).astype(np.uint8)])
    cutout = Image.fromarray(rgba, mode="RGBA")
    bbox = cutout.getbbox()
    if bbox is None:
        return Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    trimmed = cutout.crop(bbox)
    tw, th = trimmed.size
    # Fit into 128x128 with feet anchored near y=122 (bottom_pad=6)
    max_sz = 114
    sc = min(max_sz / float(tw), max_sz / float(th))
    nw, nh = max(1, int(round(tw * sc))), max(1, int(round(th * sc)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    ox = (128 - nw) // 2
    oy = 128 - 6 - nh
    out.paste(resized, (ox, max(4, oy)), resized)
    return out


def _generate_portal_vortex() -> Image.Image:
    """128x128 RGBA Dark Fantasy swirling arcane portal vortex (matches sanctuary lobby bible)."""
    size = 128
    yy, xx = np.indices((size, size), dtype=np.float32)
    cx, cy = (size - 1) * 0.5, (size - 1) * 0.5
    dx = (xx - cx) / 56.0
    dy = (yy - cy) / 56.0
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Multi-arm logarithmic spiral interference
    swirl1 = np.sin(3.0 * ang - 9.5 * r + 0.6 * np.sin(5.0 * r))
    swirl2 = np.cos(2.0 * ang - 13.0 * r + 0.8 * np.sin(2.0 * ang + 4.0 * r))
    swirl3 = np.sin(5.0 * ang - 6.0 * r)
    wisp = 0.5 + 0.28 * swirl1 + 0.16 * swirl2 + 0.08 * swirl3
    wisp = np.clip(wisp, 0.0, 1.0)

    # Radial envelope: bright mystical core fading softly to 0 at r=1.0
    radial = np.clip(1.0 - r, 0.0, 1.0) ** 1.35
    core = np.exp(-(r * r) / 0.12)
    mid_ring = np.exp(-((r - 0.48) ** 2) / 0.08)

    # Palette: deep indigo-violet shadows -> glowing cyan-teal arms -> pale starlight core
    col_deep = np.array([28.0, 34.0, 92.0], dtype=np.float32)
    col_violet = np.array([124.0, 76.0, 232.0], dtype=np.float32)
    col_cyan = np.array([72.0, 224.0, 245.0], dtype=np.float32)
    col_core = np.array([218.0, 250.0, 255.0], dtype=np.float32)

    rgb = np.zeros((size, size, 3), dtype=np.float32)
    t_arm = np.clip((wisp - 0.25) / 0.65, 0.0, 1.0)[:, :, None]
    t_v = np.clip(0.5 + 0.5 * swirl2, 0.0, 1.0)[:, :, None]
    base_col = col_deep[None, None, :] * (1.0 - t_v) + col_violet[None, None, :] * t_v
    rgb = base_col * (1.0 - t_arm) + col_cyan[None, None, :] * t_arm
    rgb = rgb * (1.0 - core[:, :, None] * 0.78) + col_core[None, None, :] * (core[:, :, None] * 0.78)

    # Subtle glowing rune flecks along spiral arms
    alpha = (radial * (0.45 + 0.55 * wisp) + core * 0.45 + mid_ring * 0.22 * wisp)
    alpha = np.clip(alpha, 0.0, 1.0) * 235.0
    alpha[r >= 0.98] = 0.0

    rgba = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)])
    img = Image.fromarray(rgba, mode="RGBA")
    # Add a few crisp arcane star sparkles inside core/arms
    d = ImageDraw.Draw(img)
    for sx, sy, sr, col in [
        (44, 46, 2, (195, 252, 255, 210)),
        (84, 52, 2, (205, 175, 255, 200)),
        (52, 84, 2, (150, 245, 255, 190)),
        (78, 82, 2, (220, 245, 255, 210)),
        (64, 34, 1, (220, 255, 255, 180)),
        (36, 66, 1, (185, 165, 255, 175)),
    ]:
        d.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=col)
    return img


def _generate_pedestal_rune() -> Image.Image:
    """96x96 RGBA subtle Dark Fantasy floor rune sigil (supersampled 2x for smooth curves)."""
    size = 192
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cx, cy = 96, 96

    # Soft inner ambient glow
    yy, xx = np.indices((size, size), dtype=np.float32)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    glow = np.exp(-(dist * dist) / (56.0 ** 2))
    g_arr = np.zeros((size, size, 4), dtype=np.uint8)
    g_arr[:, :, 0] = 90
    g_arr[:, :, 1] = 200
    g_arr[:, :, 2] = 240
    g_arr[:, :, 3] = (glow * 78.0).astype(np.uint8)
    img = Image.alpha_composite(img, Image.fromarray(g_arr, mode="RGBA"))
    d = ImageDraw.Draw(img)

    # Concentric etched rune rings
    d.ellipse((16, 16, 176, 176), outline=(145, 225, 250, 185), width=3)
    d.ellipse((28, 28, 164, 164), outline=(95, 175, 215, 130), width=2)
    d.ellipse((48, 48, 144, 144), outline=(155, 232, 255, 155), width=2)

    # 8 radial rune ticks + diamond nodes
    for i in range(8):
        ang = i * (math.pi / 4.0)
        x0 = cx + math.cos(ang) * 52.0
        y0 = cy + math.sin(ang) * 52.0
        x1 = cx + math.cos(ang) * 76.0
        y1 = cy + math.sin(ang) * 76.0
        d.line([(x0, y0), (x1, y1)], fill=(175, 238, 255, 165), width=2)
        nx = cx + math.cos(ang + math.pi / 8.0) * 68.0
        ny = cy + math.sin(ang + math.pi / 8.0) * 68.0
        d.polygon([(nx, ny - 4), (nx + 4, ny), (nx, ny + 4), (nx - 4, ny)], fill=(205, 248, 255, 185))

    # Subtle inscribed square geometry
    pts1 = [(cx + math.cos(math.radians(a)) * 48.0, cy + math.sin(math.radians(a)) * 48.0) for a in range(0, 360, 90)]
    pts2 = [(cx + math.cos(math.radians(a + 45)) * 48.0, cy + math.sin(math.radians(a + 45)) * 48.0) for a in range(0, 360, 90)]
    d.polygon(pts1, outline=(145, 222, 248, 125), width=2)
    d.polygon(pts2, outline=(145, 222, 248, 125), width=2)
    return img.resize((96, 96), Image.Resampling.LANCZOS)


def _generate_plaque_frame() -> Image.Image:
    """64x24 RGBA ornate beveled Dark Fantasy plaque crest for 9-slice / area nameplates."""
    w, h = 64, 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Outer dark silhouette with pointed side tabs
    pts_outer = [
        (5, 1), (w - 6, 1),
        (w - 3, 4), (w - 1, h // 2), (w - 3, h - 5),
        (w - 6, h - 2), (5, h - 2),
        (2, h - 5), (0, h // 2), (2, 4),
    ]
    d.polygon(pts_outer, fill=(10, 8, 16, 248))

    # Antique bronze-gold beveled outer rim
    pts_gold = [
        (6, 2), (w - 7, 2),
        (w - 4, 5), (w - 2, h // 2), (w - 4, h - 6),
        (w - 7, h - 3), (6, h - 3),
        (3, h - 6), (1, h // 2), (3, 5),
    ]
    d.polygon(pts_gold, fill=(168, 132, 62, 255))

    # Inner dark obsidian gradient fill
    pts_inner = [
        (7, 4), (w - 8, 4),
        (w - 5, 6), (w - 4, h // 2), (w - 5, h - 7),
        (w - 8, h - 5), (7, h - 5),
        (4, h - 7), (3, h // 2), (4, 6),
    ]
    d.polygon(pts_inner, fill=(19, 17, 30, 246))

    # Top inner highlight & bottom shadow line
    d.line([(8, 2), (w - 9, 2)], fill=(252, 226, 146, 255), width=1)
    d.line([(8, h - 3), (w - 9, h - 3)], fill=(86, 62, 24, 255), width=1)
    d.line([(8, 4), (w - 9, 4)], fill=(122, 96, 46, 190), width=1)

    # Left & right diamond gems
    for gx in (5, w - 6):
        gy = h // 2
        d.polygon([(gx, gy - 3), (gx + 3, gy), (gx, gy + 3), (gx - 3, gy)], fill=(246, 210, 112, 255))
        d.point((gx, gy), fill=(255, 250, 225, 255))
    return img


def _draw_crisp_9slice(size: tuple[int, int], fill_top, fill_bot, outer_rim, hi_rim,
                       sh_rim, gem_col, radius: int = 3) -> Image.Image:
    """Crisp 9-slice Dark Fantasy panel/button with clean 4px border margin so 18-24px controls never bloat."""
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 1px dark contour
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=(10, 8, 16, 255))
    # 1px main metallic bevel border
    d.rounded_rectangle([1, 1, w - 2, h - 2], radius=max(1, radius - 1), fill=outer_rim)
    # 1px inner dark recess
    d.rounded_rectangle([2, 2, w - 3, h - 3], radius=max(1, radius - 2), fill=(16, 14, 24, 255))

    # Smooth vertical gradient interior (x=3..w-4, y=3..h-4)
    for y in range(3, h - 3):
        t = (y - 3) / max(1, h - 7)
        r = int(fill_top[0] * (1.0 - t) + fill_bot[0] * t)
        g = int(fill_top[1] * (1.0 - t) + fill_bot[1] * t)
        b = int(fill_top[2] * (1.0 - t) + fill_bot[2] * t)
        a = int(fill_top[3] * (1.0 - t) + fill_bot[3] * t)
        d.line([(3, y), (w - 4, y)], fill=(r, g, b, a))

    # Crisp top highlight & bottom shadow bevel
    d.line([(radius, 1), (w - radius - 1, 1)], fill=hi_rim, width=1)
    d.line([(radius, h - 2), (w - radius - 1, h - 2)], fill=sh_rim, width=1)
    # Inner top gloss line
    d.line([(3, 3), (w - 4, 3)], fill=(min(255, fill_top[0] + 22), min(255, fill_top[1] + 22), min(255, fill_top[2] + 28), 220), width=1)

    # Corner rivets (2x2)
    for cx, cy in ((2, 2), (w - 4, 2), (2, h - 4), (w - 4, h - 4)):
        d.rectangle([cx, cy, cx + 1, cy + 1], fill=gem_col)
    return img


def _generate_ui_kit() -> dict[str, Image.Image]:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    generated: dict[str, Image.Image] = {}

    # Panels (48x48, tex_margin=5) — high-contrast dark obsidian interiors (>= 7:1 vs #FFF8E8)
    panels = {
        "panel_dark_gold.png": ((24, 20, 34, 246), (14, 12, 22, 250), (182, 144, 66, 255), (250, 224, 142, 255), (98, 72, 28, 255), (255, 236, 168, 255)),
        "panel_teal.png": ((18, 28, 40, 246), (11, 17, 26, 250), (68, 178, 188, 255), (168, 246, 252, 255), (28, 92, 104, 255), (205, 252, 255, 255)),
        "panel_crimson.png": ((36, 16, 24, 246), (18, 10, 16, 250), (196, 68, 82, 255), (255, 182, 172, 255), (104, 28, 38, 255), (255, 214, 168, 255)),
        "panel_sub.png": ((20, 18, 30, 238), (13, 12, 21, 244), (102, 92, 132, 255), (156, 144, 194, 255), (48, 42, 68, 255), (196, 178, 122, 255)),
    }
    for name, cols in panels.items():
        sz = (32, 32) if name == "panel_sub.png" else (48, 48)
        im = _draw_crisp_9slice(sz, *cols, radius=3)
        im.save(UI_DIR / name)
        generated[name] = im

    # Buttons (32x24, tex_margin=4) — clean dark-to-mid fills so #FFF8E8 text stays crisp without modulate!
    btns = {
        "btn_normal.png": ((44, 40, 60, 255), (24, 22, 36, 255), (156, 126, 62, 255), (228, 198, 118, 255), (76, 58, 26, 255), (246, 218, 140, 255)),
        "btn_hover.png": ((68, 56, 48, 255), (38, 30, 28, 255), (228, 184, 82, 255), (255, 244, 192, 255), (118, 86, 32, 255), (255, 246, 200, 255)),
        "btn_pressed.png": ((30, 24, 42, 255), (18, 15, 28, 255), (198, 156, 68, 255), (120, 92, 42, 255), (238, 204, 118, 255), (242, 208, 122, 255)),
        "btn_disabled.png": ((32, 32, 40, 235), (22, 22, 28, 235), (82, 84, 96, 255), (110, 112, 126, 255), (42, 44, 52, 255), (128, 130, 142, 255)),
        "btn_gold.png": ((74, 52, 24, 255), (40, 28, 14, 255), (232, 186, 72, 255), (255, 246, 188, 255), (122, 82, 24, 255), (255, 242, 178, 255)),
        "btn_teal.png": ((22, 54, 64, 255), (12, 32, 42, 255), (72, 198, 204, 255), (182, 252, 255, 255), (28, 96, 108, 255), (204, 254, 255, 255)),
        "btn_green.png": ((24, 66, 40, 255), (14, 38, 24, 255), (76, 198, 116, 255), (174, 252, 196, 255), (28, 96, 52, 255), (196, 255, 212, 255)),
        "btn_crimson.png": ((68, 26, 36, 255), (38, 14, 22, 255), (208, 78, 96, 255), (255, 190, 192, 255), (108, 32, 44, 255), (255, 214, 196, 255)),
    }
    for name, cols in btns.items():
        im = _draw_crisp_9slice((32, 24), *cols, radius=3)
        im.save(UI_DIR / name)
        generated[name] = im

    # Progress bar casing + track + fills (16x12, tex_margin=3)
    bar_frame = _draw_crisp_9slice(
        (24, 12), (18, 16, 28, 255), (12, 10, 20, 255),
        (178, 142, 66, 255), (244, 216, 134, 255), (86, 62, 24, 255), (255, 232, 158, 255), radius=2
    )
    bar_frame.save(UI_DIR / "bar_frame.png")
    generated["bar_frame.png"] = bar_frame

    prog_bg = _draw_crisp_9slice(
        (16, 12), (14, 14, 24, 255), (10, 10, 18, 255),
        (76, 82, 108, 255), (108, 114, 142, 255), (38, 40, 56, 255), (118, 124, 152, 255), radius=2
    )
    prog_bg.save(UI_DIR / "progress_bg.png")
    generated["progress_bg.png"] = prog_bg

    prog_gold = _draw_crisp_9slice(
        (16, 12), (246, 202, 74, 255), (192, 136, 34, 255),
        (255, 236, 152, 255), (255, 250, 210, 255), (138, 92, 18, 255), (255, 250, 210, 255), radius=2
    )
    prog_gold.save(UI_DIR / "progress_fill_gold.png")
    generated["progress_fill_gold.png"] = prog_gold

    prog_teal = _draw_crisp_9slice(
        (16, 12), (82, 232, 212, 255), (38, 168, 162, 255),
        (178, 255, 246, 255), (222, 255, 252, 255), (24, 104, 108, 255), (222, 255, 252, 255), radius=2
    )
    prog_teal.save(UI_DIR / "progress_fill_teal.png")
    generated["progress_fill_teal.png"] = prog_teal

    # Hall overlays
    vortex = _generate_portal_vortex()
    vortex.save(UI_DIR / "portal_vortex.png")
    generated["portal_vortex.png"] = vortex

    ped_rune = _generate_pedestal_rune()
    ped_rune.save(UI_DIR / "pedestal_rune.png")
    generated["pedestal_rune.png"] = ped_rune

    plaque = _generate_plaque_frame()
    plaque.save(UI_DIR / "plaque_frame.png")
    generated["plaque_frame.png"] = plaque

    return generated


def _make_checker(w: int, h: int, sq: int = 12) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    mask = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[mask] = (54, 58, 72)
    arr[~mask] = (76, 82, 100)
    return Image.fromarray(arr, mode="RGB")


def _render_9slice(src: Image.Image, target_size: tuple[int, int], margin: int) -> Image.Image:
    """Preview helper matching Godot StyleBoxTexture 9-slice stretching."""
    tw, th = target_size
    sw, sh = src.size
    m = margin
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    # Corners
    out.paste(src.crop((0, 0, m, m)), (0, 0))
    out.paste(src.crop((sw - m, 0, sw, m)), (tw - m, 0))
    out.paste(src.crop((0, sh - m, m, sh)), (0, th - m))
    out.paste(src.crop((sw - m, sh - m, sw, sh)), (tw - m, th - m))
    # Edges
    if tw > 2 * m:
        out.paste(src.crop((m, 0, sw - m, m)).resize((tw - 2 * m, m), Image.Resampling.NEAREST), (m, 0))
        out.paste(src.crop((m, sh - m, sw - m, sh)).resize((tw - 2 * m, m), Image.Resampling.NEAREST), (m, th - m))
    if th > 2 * m:
        out.paste(src.crop((0, m, m, sh - m)).resize((m, th - 2 * m), Image.Resampling.NEAREST), (0, m))
        out.paste(src.crop((sw - m, m, sw, sh - m)).resize((m, th - 2 * m), Image.Resampling.NEAREST), (tw - m, m))
    # Center
    if tw > 2 * m and th > 2 * m:
        out.paste(src.crop((m, m, sw - m, sh - m)).resize((tw - 2 * m, th - 2 * m), Image.Resampling.NEAREST), (m, m))
    return out


def _build_preview(merchant: Image.Image, ui_assets: dict[str, Image.Image]) -> None:
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    pw, ph = 980, 620
    board = Image.new("RGB", (pw, ph), (20, 18, 30))
    d = ImageDraw.Draw(board)
    try:
        ft = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 18)
        fs = ImageFont.truetype(r"C:\Windows\Fonts\segoeui.ttf", 12)
    except OSError:
        ft = fs = ImageFont.load_default()

    d.text((20, 14), "GLYPHCAST M3 — CLEAN MERCHANT CUTOUT, HALL OVERLAYS & 9-SLICE UI KIT", font=ft, fill=(255, 224, 130))

    # Row 1: Merchant (1x & 1.5x on checkerboard) + Portal Vortex + Pedestal Rune + Plaque
    y0 = 56
    cb_m = _make_checker(160, 160)
    m_big = merchant.resize((160, 160), Image.Resampling.LANCZOS)
    board.paste(cb_m, (20, y0))
    board.paste(m_big, (20, y0), m_big)
    d.text((20, y0 + 166), "merchant_npc (no shelf)", font=fs, fill=(255, 225, 165))

    # Portal vortex on dark arch void
    arch_bg = Image.new("RGB", (160, 160), (11, 13, 28))
    vx = ui_assets["portal_vortex.png"].resize((148, 148), Image.Resampling.LANCZOS)
    arch_bg.paste(vx, (6, 6), vx)
    board.paste(arch_bg, (205, y0))
    d.text((205, y0 + 166), "portal_vortex.png", font=fs, fill=(135, 238, 250))

    # Pedestal rune on stone floor tone
    stone_bg = Image.new("RGB", (140, 140), (46, 48, 60))
    rn = ui_assets["pedestal_rune.png"].resize((128, 128), Image.Resampling.LANCZOS)
    stone_bg.paste(rn, (6, 6), rn)
    board.paste(stone_bg, (390, y0 + 10))
    d.text((390, y0 + 166), "pedestal_rune.png", font=fs, fill=(165, 230, 255))

    # Plaque frame 2x
    pq = ui_assets["plaque_frame.png"].resize((192, 72), Image.Resampling.NEAREST)
    cb_pq = _make_checker(208, 88)
    board.paste(cb_pq, (555, y0 + 36))
    board.paste(pq, (563, y0 + 44), pq)
    d.text((555, y0 + 166), "plaque_frame.png (3x)", font=fs, fill=(255, 224, 140))

    # Row 2: Panels & Progress Bars
    y1 = 262
    x = 20
    for name in ["panel_dark_gold.png", "panel_teal.png", "panel_crimson.png", "panel_sub.png"]:
        im = ui_assets[name].resize((88, 88), Image.Resampling.NEAREST)
        board.paste(im, (x, y1), im)
        d.text((x, y1 + 94), name.replace(".png", ""), font=fs, fill=(210, 222, 245))
        x += 130

    for idx, name in enumerate(["bar_frame.png", "progress_bg.png", "progress_fill_gold.png", "progress_fill_teal.png"]):
        im = ui_assets[name].resize((96, 28), Image.Resampling.NEAREST)
        bx = 560 + (idx % 2) * 190
        by = y1 + (idx // 2) * 54
        board.paste(im, (bx, by), im)
        d.text((bx, by + 32), name.replace(".png", ""), font=fs, fill=(210, 222, 245))

    # Row 3: Buttons (9-slice stretched 2x viewport scale: 180x44 with margin=8)
    y2 = 408
    btn_names = [
        "btn_normal.png", "btn_hover.png", "btn_pressed.png", "btn_disabled.png",
        "btn_gold.png", "btn_teal.png", "btn_green.png", "btn_crimson.png",
    ]
    for i, name in enumerate(btn_names):
        col = i % 4
        row = i // 4
        bx = 20 + col * 235
        by = y2 + row * 96
        im2x = ui_assets[name].resize((64, 48), Image.Resampling.NEAREST)
        im = _render_9slice(im2x, (180, 44), 8)
        board.paste(im, (bx, by), im)
        d.text((bx + 26, by + 14), "CHỌN / NHẬN", font=fs, fill=(255, 248, 232))
        d.text((bx, by + 50), name.replace(".png", ""), font=fs, fill=(190, 204, 230))

    board.save(PREVIEW_PATH)
    print(f"Saved preview -> {PREVIEW_PATH}")


def main() -> None:
    CHIBI_DIR.mkdir(parents=True, exist_ok=True)
    merchant = _extract_clean_merchant()
    merchant.save(CHIBI_DIR / "merchant_npc.png")
    print(f"Saved clean merchant -> {CHIBI_DIR / 'merchant_npc.png'} ({merchant.size})")

    ui_assets = _generate_ui_kit()
    print(f"Generated {len(ui_assets)} UI assets -> {UI_DIR}")
    _build_preview(merchant, ui_assets)


if __name__ == "__main__":
    main()

"""Extract cleaned Sanctuary Hall background (960x540) and 32x32 HUD icons
from the approved user mockup image (1344x756).
"""
from __future__ import annotations

import os
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC_PATH = Path(
    r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3"
    r"\.user_uploaded\media_1798282108088_ca09e5b4.jpg"
)
OUT_BG = Path(r"d:\Project\Game\Glyphcast\assets\maps\hall_sanctuary.png")
OUT_ICONS = Path(r"d:\Project\Game\Glyphcast\assets\ui\hall_icons")
OUT_PREVIEW = Path(r"d:\Project\Game\Glyphcast\build\new_hall_extraction_preview.png")


def _blend_patch(base: np.ndarray, patch: np.ndarray, mask: np.ndarray, x0: int, y0: int) -> None:
    """Alpha-blend patch into base at (x0, y0) using float mask in [0, 1]."""
    ph, pw = patch.shape[:2]
    m = mask[:, :, None]
    region = base[y0 : y0 + ph, x0 : x0 + pw].astype(np.float32)
    out = region * (1.0 - m) + patch.astype(np.float32) * m
    base[y0 : y0 + ph, x0 : x0 + pw] = np.clip(out, 0, 255).astype(np.uint8)


def _feathered_rect_mask(h: int, w: int, feather: int = 10) -> np.ndarray:
    m = np.ones((h, w), dtype=np.float32)
    if feather <= 0:
        return m
    yy = np.minimum(np.arange(h), np.arange(h - 1, -1, -1))
    xx = np.minimum(np.arange(w), np.arange(w - 1, -1, -1))
    fy = np.clip((yy + 1) / float(feather), 0.0, 1.0)
    fx = np.clip((xx + 1) / float(feather), 0.0, 1.0)
    # smoothstep
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    return fy[:, None] * fx[None, :]


def _clean_top_hud(arr: np.ndarray) -> None:
    """Fill y=0..108 with dark vaulted stone ceiling tone while keeping portal arch rim."""
    h, w = arr.shape[:2]
    ref = arr[108:124, :, :].mean(axis=0).astype(np.float32)
    ceiling = np.zeros((122, w, 3), dtype=np.float32)
    for y in range(122):
        t = y / 121.0
        dark_scale = 0.28 + 0.72 * (t ** 1.15)
        row_col = ref * dark_scale
        kernel = np.ones(41, dtype=np.float32) / 41.0
        for c in range(3):
            smoothed = np.convolve(np.pad(row_col[:, c], 20, mode="edge"), kernel, mode="valid")
            row_col[:, c] = smoothed * 0.75 + row_col[:, c] * 0.25
        ceiling[y, :, :] = row_col

    mask = np.ones((122, w), dtype=np.float32)
    for y in range(96, 122):
        t = (121 - y) / 25.0
        mask[y, :] = t * t * (3.0 - 2.0 * t)
    # Keep top-left corner down to y=120 to erase hero portrait bottom bevel
    mask[96:116, :118] = 1.0
    for y in range(114, 122):
        t = (121 - y) / 7.0
        mask[y, :118] = t * t * (3.0 - 2.0 * t)
    # Preserve portal arch rim right below top HUD
    arch_y, arch_x = np.ogrid[0:122, 0:w]
    dist = np.sqrt(((arch_x - 672.0) / 86.0) ** 2 + ((arch_y - 112.0) / 28.0) ** 2)
    keep_arch = np.clip((dist - 0.75) / 0.35, 0.0, 1.0)
    portal_zone = np.where(arch_y >= 82, keep_arch, 1.0)
    mask *= portal_zone

    _blend_patch(arr, np.clip(ceiling, 0, 255).astype(np.uint8), mask, 0, 0)


def _clean_center_ranger(arr: np.ndarray) -> None:
    """Erase the baked Sylvan Ranger by interpolating clean red carpet rows horizontally."""
    x0, y0, x1, y1 = 598, 444, 760, 622
    pw, ph = x1 - x0, y1 - y0
    left_strip = arr[y0:y1, 560:590, :].mean(axis=1).astype(np.float32)
    right_strip = arr[y0:y1, 766:794, :].mean(axis=1).astype(np.float32)
    tx = np.linspace(0.0, 1.0, pw, dtype=np.float32)[None, :, None]
    patch = left_strip[:, None, :] * (1.0 - tx) + right_strip[:, None, :] * tx
    rng = np.random.default_rng(42)
    patch += rng.normal(0.0, 2.5, (ph, pw, 1)).astype(np.float32)
    cx = (np.arange(pw, dtype=np.float32) - pw * 0.5) / (pw * 0.5)
    patch *= 1.0 + 0.04 * (1.0 - cx * cx)[None, :, None]
    yy, xx = np.ogrid[0:ph, 0:pw]
    ell = ((xx - pw * 0.48) / (pw * 0.47)) ** 2 + ((yy - ph * 0.52) / (ph * 0.48)) ** 2
    mask = np.clip((1.05 - ell) / 0.25, 0.0, 1.0)
    _blend_patch(arr, np.clip(patch, 0, 255).astype(np.uint8), mask, x0, y0)


def _clean_dais_heroes(arr: np.ndarray) -> None:
    """Erase the 4 baked chibi heroes on the left dais using sampled cool dark slate stone."""
    rng = np.random.default_rng(7)
    dx0, dy0, dx1, dy1 = 64, 212, 412, 416
    dw, dh = dx1 - dx0, dy1 - dy0

    # Sample cool dark stone wall directly below KHU ANH HUNG left/mid & floor slab right below dais
    wall_mean = arr[236:258, 92:136, :].mean(axis=(0, 1)).astype(np.float32)
    floor_mean = arr[380:406, 396:428, :].mean(axis=(0, 1)).astype(np.float32)
    wall_base = np.broadcast_to(wall_mean * 0.88, (dh, dw, 3)).copy()
    floor_base = np.broadcast_to(floor_mean * 0.86, (dh, dw, 3)).copy()

    wy = np.linspace(0.76, 1.00, dh, dtype=np.float32)[:, None, None]
    wall_base *= wy
    fx = np.linspace(0.78, 1.02, dw, dtype=np.float32)[None, :, None]
    fy = np.linspace(0.86, 1.00, dh, dtype=np.float32)[:, None, None]
    floor_base *= fx * fy

    bg = np.where((np.arange(dh) < 92)[:, None, None], wall_base, floor_base)
    bg += rng.normal(0.0, 3.2, (dh, dw, 1)).astype(np.float32)

    for sy in [32, 62, 90]:
        bg[sy, :, :] *= 0.68
        if sy + 1 < dh:
            bg[sy + 1, :, :] *= 1.09
    for sy in [126, 162, 194]:
        if sy < dh:
            bg[sy, :, :] *= 0.74
            if sy + 1 < dh:
                bg[sy + 1, :, :] *= 1.07
    for row_idx, (r0, r1) in enumerate([(92, 126), (126, 162), (162, 194)]):
        offset = 44 if (row_idx % 2 == 0) else 0
        for vx in range(offset, dw, 88):
            bg[r0:r1, vx : vx + 2, :] *= 0.76

    mask_img = Image.new("L", (dw, dh), 0)
    dr = ImageDraw.Draw(mask_img)
    boxes = [
        (146 - dx0, 224 - dy0, 246 - dx0, 356 - dy0),
        (280 - dx0, 214 - dy0, 404 - dx0, 362 - dy0),
        (72 - dx0, 286 - dy0, 206 - dx0, 408 - dy0),
        (206 - dx0, 288 - dy0, 326 - dx0, 412 - dy0),
    ]
    for box in boxes:
        dr.ellipse(box, fill=255)
    mask_img = mask_img.filter(ImageFilter.GaussianBlur(radius=9))
    mask = np.array(mask_img, dtype=np.float32) / 255.0
    _blend_patch(arr, np.clip(bg, 0, 255).astype(np.uint8), mask, dx0, dy0)


def _clean_joystick(arr: np.ndarray) -> None:
    """Erase bottom-left baked joystick with matching dark cool slate floor tiles."""
    rng = np.random.default_rng(19)
    x0, y0, x1, y1 = 26, 534, 242, 744
    pw, ph = x1 - x0, y1 - y0
    # Sample exact dark floor right next to joystick edge (x=218..248, y=700..742)
    floor_mean = arr[700:742, 220:250, :].mean(axis=(0, 1)).astype(np.float32)
    patch = np.broadcast_to(floor_mean * 0.94, (ph, pw, 3)).copy()
    yy = np.linspace(1.12, 0.80, ph, dtype=np.float32)[:, None, None]
    xx = np.linspace(0.84, 1.06, pw, dtype=np.float32)[None, :, None]
    patch *= yy * xx
    patch += rng.normal(0.0, 2.8, (ph, pw, 1)).astype(np.float32)
    for sy in [58, 122, 184]:
        patch[sy, :, :] *= 0.72
        if sy + 1 < ph:
            patch[sy + 1, :, :] *= 1.08
    patch[:58, 96:98, :] *= 0.74
    patch[58:122, 152:154, :] *= 0.74
    patch[122:184, 62:64, :] *= 0.74

    cy, cx = 637 - y0, 134 - x0
    yg, xg = np.ogrid[0:ph, 0:pw]
    dist = np.sqrt((xg - cx) ** 2 + (yg - cy) ** 2)
    mask = np.clip((104.0 - dist) / 14.0, 0.0, 1.0)
    _blend_patch(arr, np.clip(patch, 0, 255).astype(np.uint8), mask, x0, y0)


def _clean_bottom_hint(arr: np.ndarray) -> None:
    """Erase bottom-center hint ribbon cleanly without reflecting the MỞ THẺ glow circle."""
    # Red carpet section + gold borders (x=456..894)
    x0, y0, x1, y1 = 362, 682, 1004, 756
    ph = y1 - y0
    src_strip = arr[624:682, x0:x1, :][::-1, :, :]
    patch = np.array(
        Image.fromarray(src_strip).resize((x1 - x0, ph), Image.Resampling.BICUBIC),
        dtype=np.float32,
    )
    # Replace the two outer wings (x=362..460 and x=890..1004) with matching dark slate stone
    # so the MỞ THẺ gold ring glow isn't mirrored onto the bottom floor!
    floor_l = arr[680:720, 240:268, :].mean(axis=(0, 1)).astype(np.float32)
    floor_r = arr[680:720, 995:1035, :].mean(axis=(0, 1)).astype(np.float32)
    patch[:, :102, :] = floor_l[None, None, :] * 0.88
    patch[:, -114:, :] = floor_r[None, None, :] * 0.92
    grad = np.linspace(1.0, 0.82, ph, dtype=np.float32)[:, None, None]
    patch = np.clip(patch * grad, 0, 255).astype(np.uint8)

    mask = np.ones((ph, x1 - x0), dtype=np.float32)
    for r in range(10):
        t = (r + 1) / 10.0
        mask[r, :] = t * t * (3.0 - 2.0 * t)
    for c in range(14):
        t = (c + 1) / 14.0
        t = t * t * (3.0 - 2.0 * t)
        mask[:, c] = np.minimum(mask[:, c], t)
        mask[:, -1 - c] = np.minimum(mask[:, -1 - c], t)
    _blend_patch(arr, patch, mask, x0, y0)


def _remove_bg_floodfill(crop_rgba: np.ndarray, tol: float = 18.0, seed_pts=None) -> np.ndarray:
    """Strictly flood-fill ONLY the dark blue-slate button background (#19293a), keeping gray steel/gold intact."""
    h, w = crop_rgba.shape[:2]
    rgb = crop_rgba[:, :, :3].astype(np.float32)
    if seed_pts is None:
        seed_pts = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (1, h // 2), (w - 2, h // 2), (w // 2, 0), (w // 2, h - 1)]
    # Measure exact button background color from corners (median to ignore outliers)
    bg_samples = np.array([rgb[sy, sx] for (sx, sy) in seed_pts], dtype=np.float32)
    bg_ref = np.median(bg_samples, axis=0)
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for sx, sy in seed_pts:
        if not visited[sy, sx]:
            visited[sy, sx] = True
            q.append((sx, sy))

    def _is_bg(px: np.ndarray) -> bool:
        r, g, b = px[0], px[1], px[2]
        # Protect warm tones (gold, bronze, leather, red plume) AND neutral bright gray (anvil, helmet, gate)
        if max(r, g, b) > 74.0:
            return False
        if r > b - 2.0:
            return False
        # Must closely match the dark blue-slate panel fill (#132130 .. #283b4e)
        return float(np.linalg.norm(px - bg_ref)) <= tol or (b - r >= 10.0 and b <= 74.0 and r <= 48.0)

    while q:
        x, y = q.popleft()
        crop_rgba[y, x, 3] = 0
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                if _is_bg(rgb[ny, nx]):
                    visited[ny, nx] = True
                    q.append((nx, ny))
    return crop_rgba


def _fit_icon_rgba(crop: Image.Image, out_size: int = 32, strip_badge_tr: bool = False) -> Image.Image:
    rgba = np.array(crop.convert("RGBA"), dtype=np.uint8)
    if strip_badge_tr:
        # Remove the red '!' notification dot peeking into top-right of the quest scroll icon
        h, w = rgba.shape[:2]
        for y in range(min(22, h)):
            for x in range(max(0, w - 22), w):
                r, g, b = int(rgba[y, x, 0]), int(rgba[y, x, 1]), int(rgba[y, x, 2])
                if r > 120 and r > g * 1.4 and r > b * 1.4:
                    rgba[y, x, 3] = 0
                # white '!' center inside red dot
                elif y < 14 and x > w - 16 and r > 170 and g > 170 and b > 170:
                    rgba[y, x, 3] = 0
    rgba = _remove_bg_floodfill(rgba, tol=20.0)
    # Trim transparent margins and center onto square canvas with 2px padding
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0:
        return Image.fromarray(rgba).resize((out_size, out_size), Image.Resampling.LANCZOS)
    trimmed = Image.fromarray(rgba[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1])
    inner = out_size - 4
    scale = min(inner / float(trimmed.width), inner / float(trimmed.height))
    nw = max(1, int(round(trimmed.width * scale)))
    nh = max(1, int(round(trimmed.height * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    canvas.paste(resized, ((out_size - nw) // 2, (out_size - nh) // 2), resized)
    return canvas


def _extract_coin_or_stage(src: Image.Image, box: tuple[int, int, int, int], out_size: int = 32) -> Image.Image:
    crop = np.array(src.crop(box).convert("RGBA"), dtype=np.uint8)
    # Flood-fill dark bezel / brown stone around circular coin or potion flask
    h, w = crop.shape[:2]
    rgb = crop[:, :, :3].astype(np.float32)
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
        r, g, b = rgb[y, x]
        lum = (r + g + b) / 3.0
        # Keep bright gold, white glass/cork highlights; erase dark bar/stone background
        if lum < 92.0 and not (r > 130 and g > 90 and b < 80):
            crop[y, x, 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((nx, ny))
    alpha = crop[:, :, 3]
    ys, xs = np.where(alpha > 20)
    if len(xs) == 0:
        return Image.fromarray(crop).resize((out_size, out_size), Image.Resampling.LANCZOS)
    trimmed = Image.fromarray(crop[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1])
    inner = out_size - 2
    scale = min(inner / float(trimmed.width), inner / float(trimmed.height))
    nw = max(1, int(round(trimmed.width * scale)))
    nh = max(1, int(round(trimmed.height * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    canvas.paste(resized, ((out_size - nw) // 2, (out_size - nh) // 2), resized)
    return canvas


def main() -> None:
    if not SRC_PATH.exists():
        raise FileNotFoundError(f"Mockup not found: {SRC_PATH}")
    src = Image.open(SRC_PATH).convert("RGB")
    arr = np.array(src, dtype=np.uint8)

    # 1) Clean dynamic overlays from Sanctuary Hall background
    _clean_top_hud(arr)
    _clean_center_ranger(arr)
    _clean_dais_heroes(arr)
    _clean_joystick(arr)
    _clean_bottom_hint(arr)

    bg_clean = Image.fromarray(arr).resize((960, 540), Image.Resampling.LANCZOS)
    OUT_BG.parent.mkdir(parents=True, exist_ok=True)
    bg_clean.save(OUT_BG, "PNG")
    print(f"Saved cleaned background: {OUT_BG} ({bg_clean.size})")

    # 2) Extract 9 crisp 32x32 RGBA HUD icons
    OUT_ICONS.mkdir(parents=True, exist_ok=True)
    btn_crops = {
        "icon_heroes.png": ((742, 31, 800, 74), False),
        "icon_bag.png": ((826, 31, 884, 74), False),
        "icon_quest.png": ((910, 31, 966, 74), True),
        "icon_shop.png": ((994, 31, 1050, 74), False),
        "icon_forge.png": ((1078, 31, 1134, 74), False),
        "icon_gate.png": ((1162, 31, 1218, 74), False),
        "icon_audio.png": ((1249, 31, 1296, 74), False),
    }
    icon_imgs = {}
    for fname, (box, strip_badge) in btn_crops.items():
        ic = _fit_icon_rgba(src.crop(box), 32, strip_badge_tr=strip_badge)
        ic.save(OUT_ICONS / fname, "PNG")
        icon_imgs[fname] = ic
        print(f"Saved icon: {OUT_ICONS / fname}")

    coin_ic = _extract_coin_or_stage(src, (345, 37, 389, 83), 32)
    coin_ic.save(OUT_ICONS / "icon_coin.png", "PNG")
    icon_imgs["icon_coin.png"] = coin_ic
    print(f"Saved icon: {OUT_ICONS / 'icon_coin.png'}")

    stage_ic = _extract_coin_or_stage(src, (492, 33, 537, 79), 32)
    stage_ic.save(OUT_ICONS / "icon_stage.png", "PNG")
    icon_imgs["icon_stage.png"] = stage_ic
    print(f"Saved icon: {OUT_ICONS / 'icon_stage.png'}")

    # 3) Save combined preview sheet for visual QA
    OUT_PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    prev = Image.new("RGB", (960, 620), (24, 22, 34))
    prev.paste(bg_clean, (0, 0))
    draw = ImageDraw.Draw(prev)
    draw.rectangle([0, 540, 960, 620], fill=(32, 38, 52))
    x_cur = 24
    for fname, ic in icon_imgs.items():
        # Checkerboard/dark slate box behind icon so alpha looks crystal clear
        draw.rectangle([x_cur - 6, 554, x_cur + 54, 610], fill=(22, 34, 48), outline=(185, 152, 82))
        scaled = ic.resize((48, 48), Image.Resampling.NEAREST)
        prev.paste(scaled, (x_cur, 558), scaled)
        x_cur += 102
    prev.save(OUT_PREVIEW, "PNG")
    print(f"Saved preview: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()

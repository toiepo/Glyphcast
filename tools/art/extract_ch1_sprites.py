"""Extract Chapter 1 (Bỉ Ngạn Lâm) 4x4 sprite sheets + Boss portrait from uploaded sheets."""
from __future__ import annotations

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

UP_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3\.user_uploaded")
ROOT = Path(r"d:\Project\Game\Glyphcast")

SHEETS = [
    ("boss_bone_fox_sheet.png", UP_DIR / "media_1798333597313_b6d3ffca.webp", 160, 128, 148, 28.0, 92.0),
    ("enemy_ho_anh_sheet.png", UP_DIR / "media_1798333599874_4a1fe752.webp", 128, 102, 118, 28.0, 90.0),
    ("enemy_mo_binh_sheet.png", UP_DIR / "media_1798333602541_072c737b.webp", 128, 104, 118, 28.0, 90.0),
]
OUT_SPR = ROOT / "assets/sprites/chibi"
OUT_PORTRAIT = ROOT / "assets/portraits/portrait_bone_fox.png"
OUT_PREVIEW = ROOT / "build/ch1_sprites_preview.png"


def _flood_remove_bg(cell_rgba: np.ndarray, tol: float, max_luma: float) -> np.ndarray:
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
        if float(np.linalg.norm(px - bg_ref)) <= tol and luma < max_luma:
            cell_rgba[y, x, 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((nx, ny))
    return cell_rgba


def _extract_sheet(out_name: str, src_path: Path, out_cell: int, target_h: int, foot_y: int, tol: float, max_luma: float) -> tuple[Image.Image, Image.Image | None]:
    src = Image.open(src_path).convert("RGBA")
    cw, ch = src.width // 4, src.height // 4
    sheet = Image.new("RGBA", (out_cell * 4, out_cell * 4), (0, 0, 0, 0))
    first_cell: Image.Image | None = None
    for r in range(4):
        for c in range(4):
            crop = np.array(src.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)), dtype=np.uint8)
            crop = _flood_remove_bg(crop, tol, max_luma)
            img_c = Image.fromarray(crop)
            alpha = np.array(img_c)[:, :, 3]
            ys, xs = np.where(alpha > 20)
            if len(xs) == 0:
                continue
            cropped = img_c.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
            max_w = out_cell - 10
            scale = min(float(max_w) / float(cropped.width), float(target_h) / float(cropped.height))
            nw = max(1, int(round(cropped.width * scale)))
            nh = max(1, int(round(cropped.height * scale)))
            resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
            cell_out = Image.new("RGBA", (out_cell, out_cell), (0, 0, 0, 0))
            px = (out_cell - nw) // 2
            py = max(4, foot_y - nh)
            cell_out.paste(resized, (px, py), resized)
            sheet.paste(cell_out, (c * out_cell, r * out_cell))
            if r == 0 and c == 0:
                first_cell = cell_out
    OUT_SPR.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_SPR / out_name, "PNG")
    print(f"Saved: {OUT_SPR / out_name} {sheet.size}")
    return sheet, first_cell


def _build_portrait(fox_cell: Image.Image) -> Image.Image:
    portrait = Image.new("RGBA", (128, 128), (20, 14, 34, 255))
    dr = ImageDraw.Draw(portrait)
    for rad in range(72, 8, -4):
        t = (72 - rad) / 64.0
        col = (int(22 + 54 * t), int(16 + 24 * t), int(40 + 88 * t), 255)
        dr.ellipse([64 - rad, 56 - rad, 64 + rad, 56 + rad], fill=col)
    head_crop = fox_cell.crop((54, 18, 154, 118)).resize((116, 116), Image.Resampling.LANCZOS)
    portrait.paste(head_crop, (6, 8), head_crop)
    OUT_PORTRAIT.parent.mkdir(parents=True, exist_ok=True)
    portrait.save(OUT_PORTRAIT, "PNG")
    print(f"Saved: {OUT_PORTRAIT} {portrait.size}")
    return portrait


def main() -> None:
    prev = Image.new("RGB", (980, 340), (24, 28, 40))
    fox_cell: Image.Image | None = None
    for i, spec in enumerate(SHEETS):
        sh, fc = _extract_sheet(*spec)
        bg = Image.new("RGBA", (260, 260), (30, 36, 52, 255))
        sm = sh.resize((260, 260), Image.Resampling.LANCZOS)
        bg.paste(sm, (0, 0), sm)
        prev.paste(bg.convert("RGB"), (10 + i * 270, 10))
        if i == 0 and fc is not None:
            fox_cell = fc
    if fox_cell is not None:
        port = _build_portrait(fox_cell)
        prev.paste(port.convert("RGB"), (830, 10))
    OUT_PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    prev.save(OUT_PREVIEW, "PNG")
    print(f"Saved preview: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()

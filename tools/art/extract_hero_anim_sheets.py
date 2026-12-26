"""Extract 12-keyframe Hero Animation Review Sheets into 512x512 (4x4 @ 128x128) preview sheets
and bundle them as base64 data URLs in build/anim_preview/sheets_data.js for zero-CORS testing
in tools/hero-animation-tester.html.

Does NOT overwrite assets/sprites/chibi/ — live game assets remain untouched until approved.
"""

from collections import deque
from pathlib import Path
import base64
import io
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART_DIR = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3")
ROOT = Path(r"d:\Project\Game\Glyphcast")
OUT_DIR = ROOT / "build" / "anim_preview"
CHIBI_DIR = ROOT / "assets" / "sprites" / "chibi"
ARENA_BG_PATH = ROOT / "assets" / "maps" / "arena_courtyard_ruins.png"

HERO_META = [
    ("runebreaker", "Runebreaker"),
    ("iron_paladin", "Iron Paladin"),
    ("frost_stalker", "Frost Stalker"),
    ("sword_master", "Sword Master"),
    ("sylvan_ranger", "Sylvan Ranger"),
]

# Optional 12-keyframe review sheets:
# (filename, row_y_ranges[(y0,y1) for walk,attack,cast], col_x_ranges[(x0,x1) x4], bg_thresh)
REVIEW_SHEETS = {
    "runebreaker": (
        "runebreaker_hero_animation_skill_sheet_v2_1798274212352.jpg",
        [(142, 286), (344, 480), (548, 682)],
        [(64, 354), (372, 662), (682, 972), (992, 1280)],
        26.0,
    ),
    "iron_paladin": (
        "iron_paladin_animation_sheet_v3_1798274237582.jpg",
        [(154, 286), (350, 482), (558, 694)],
        [(234, 452), (470, 700), (716, 948), (964, 1190)],
        28.0,
    ),
    "sword_master": (
        "sword_master_animation_sheet_1798274426487.jpg",
        [(142, 282), (346, 466), (550, 690)],
        [(62, 352), (372, 662), (682, 972), (992, 1280)],
        26.0,
    ),
}


def remove_bg_floodfill(crop: Image.Image, thresh: float = 28.0) -> Image.Image:
    arr = np.array(crop, dtype=np.float32)
    h, w, _ = arr.shape
    border = np.concatenate([arr[0, :], arr[-1, :], arr[:, 0], arr[:, -1]], axis=0)
    bg_color = np.median(border, axis=0)

    dist = np.linalg.norm(arr - bg_color, axis=2)
    ch_diff = np.max(np.abs(arr - bg_color), axis=2)
    is_bg_cand = (dist < thresh) | (ch_diff < (thresh * 0.72))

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
                if len(comp) < 40:
                    for py, px in comp:
                        alpha[py, px] = 0

    # Keep only meaningful clusters relative to largest body cluster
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
    if comps:
        max_sz = max(len(c) for c in comps)
        min_keep = max(45, int(max_sz * 0.015))
        keep = np.zeros((h, w), dtype=bool)
        for c in comps:
            # Drop small corner index numbers ("01", "02", "03", "04") near far right bottom
            ys = [p[0] for p in c]
            xs = [p[1] for p in c]
            is_corner_num = (min(xs) > w * 0.80 and min(ys) > h * 0.72 and len(c) < 260)
            if len(c) >= min_keep and not is_corner_num:
                for py, px in c:
                    keep[py, px] = True
        alpha[~keep] = 0

    alpha_img = Image.fromarray(alpha, mode="L")
    eroded = np.array(alpha_img.filter(ImageFilter.MinFilter(3)), dtype=np.float32)
    edge = (alpha > 0) & (eroded == 0)
    soft_alpha = alpha.astype(np.float32)
    soft_mask = edge & (dist < thresh * 1.9)
    soft_alpha[soft_mask] = np.clip((dist[soft_mask] - thresh * 0.6) / (thresh * 1.3), 0.25, 1.0) * 255.0
    rgba = np.dstack([arr.astype(np.uint8), soft_alpha.astype(np.uint8)])
    return Image.fromarray(rgba, mode="RGBA")


def strip_border_lines(img: Image.Image) -> Image.Image:
    """Clear stray horizontal/vertical divider bars along the outer 6px margins of a crop."""
    arr = np.array(img)
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    for y in range(min(6, h)):
        if (alpha[y, :] > 0).mean() > 0.35:
            alpha[y, :] = 0
    for x in range(min(6, w)):
        if (alpha[:, x] > 0).mean() > 0.35:
            alpha[:, x] = 0
    # Drop narrow flat strips disconnected from body
    fg = alpha > 20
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
                ys = [p[0] for p in comp]
                xs = [p[1] for p in comp]
                bh, bw = max(ys) - min(ys) + 1, max(xs) - min(xs) + 1
                if (bh <= 5 and bw > 20) or (bw <= 5 and bh > 20) or (max(xs) < 42 and max(ys) < 48 and len(comp) < 550):
                    for py, px in comp:
                        alpha[py, px] = 0
    arr[:, :, 3] = alpha
    return Image.fromarray(arr, mode="RGBA")


def fit_to_cell(cutout: Image.Image, cell: int = 128, max_sz: int = 112, bottom_pad: int = 8, fixed_scale: float = 0.0) -> Image.Image:
    bbox = cutout.getbbox()
    if bbox is None:
        return Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    trimmed = cutout.crop(bbox)
    tw, th = trimmed.size
    if fixed_scale > 0.0:
        # Use uniform hero scale so character height stays consistent across frames, clamping only huge VFX bursts
        scale = min(fixed_scale, (cell - 6) / float(tw), (cell - 10) / float(th))
    else:
        scale = min(max_sz / float(tw), max_sz / float(th))
    nw, nh = max(1, int(round(tw * scale))), max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    ox = (cell - nw) // 2
    oy = cell - bottom_pad - nh
    canvas.paste(resized, (ox, max(2, oy)), resized)
    return canvas


def make_idle_row(base_cell: Image.Image) -> list[Image.Image]:
    """Generate 4 subtle breathing frames from the clean recovery stance."""
    bbox = base_cell.getbbox()
    if bbox is None:
        return [base_cell] * 4
    trimmed = base_cell.crop(bbox)
    tw, th = trimmed.size
    frames = []
    for sx, sy in ((1.0, 1.0), (1.018, 0.982), (1.0, 1.0), (0.988, 1.016)):
        nw, nh = max(1, int(round(tw * sx))), max(1, int(round(th * sy)))
        r = trimmed.resize((nw, nh), Image.LANCZOS)
        c = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        ox = (128 - nw) // 2
        oy = 128 - 8 - nh
        c.paste(r, (ox, max(2, oy)), r)
        frames.append(c)
    return frames


def img_to_data_url(im: Image.Image, fmt: str = "PNG") -> str:
    buf = io.BytesIO()
    if fmt == "JPEG":
        im.convert("RGB").save(buf, format="JPEG", quality=82)
        mime = "image/jpeg"
    else:
        im.save(buf, format="PNG")
        mime = "image/png"
    b64 = base64.b64encode(buf.getvalue()).decode("ascii")
    return f"data:{mime};base64,{b64}"


def make_checker(w: int, h: int, sq: int = 16) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    mask = ((xx // sq) + (yy // sq)) % 2 == 0
    arr[mask] = (54, 58, 72)
    arr[~mask] = (78, 84, 102)
    return Image.fromarray(arr, mode="RGB")


def extract_review_sheet(hid: str, spec: tuple) -> tuple[Image.Image, str]:
    fname, row_ranges, col_ranges, thresh = spec
    src = Image.open(ART_DIR / fname).convert("RGB")
    raw_cutouts = []
    for r_idx, (y0, y1) in enumerate(row_ranges):
        row_list = []
        for c_idx, (x0, x1) in enumerate(col_ranges):
            raw = src.crop((x0, y0, x1, y1))
            cut = remove_bg_floodfill(raw, thresh)
            cut = strip_border_lines(cut)
            row_list.append(cut)
        raw_cutouts.append(row_list)
    # Calibrate one uniform scale from the median Walk Cycle frame height
    walk_heights = []
    for cut in raw_cutouts[0]:
        bb = cut.getbbox()
        if bb is not None:
            walk_heights.append(bb[3] - bb[1])
    target_h = 84.0
    fixed_scale = target_h / float(np.median(walk_heights)) if walk_heights else 0.72

    sheet = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    rows_cells = []
    for r_idx in range(len(raw_cutouts)):
        row_cells = []
        for c_idx, cut in enumerate(raw_cutouts[r_idx]):
            cell = fit_to_cell(cut, 128, 112, 8, fixed_scale=fixed_scale)
            row_cells.append(cell)
            sheet.paste(cell, (c_idx * 128, (r_idx + 1) * 128))
        rows_cells.append(row_cells)
    idle_frames = make_idle_row(rows_cells[1][3])
    for c_idx, ic in enumerate(idle_frames):
        sheet.paste(ic, (c_idx * 128, 0))
    return sheet, fname


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bundle = {}
    contact_items = []

    for hid, display_name in HERO_META:
        out_png = OUT_DIR / f"hero_{hid}_anim.png"
        src_path = CHIBI_DIR / f"hero_{hid}_sheet.png"
        sheet = Image.open(src_path).convert("RGBA")
        src_label = f"assets/sprites/chibi/{src_path.name} (Đã sửa sạch)"
        is_new = True
        sheet.save(out_png)
        bundle[hid] = {
            "name": display_name,
            "source": src_label,
            "isNew": is_new,
            "dataUrl": img_to_data_url(sheet, "PNG"),
        }
        contact_items.append((hid, display_name, is_new, sheet))
        print(f"Prepared {out_png.name} (isNew={is_new})")

    arena_url = ""
    if ARENA_BG_PATH.exists():
        bg = Image.open(ARENA_BG_PATH).resize((660, 371), Image.LANCZOS)
        arena_url = img_to_data_url(bg, "JPEG")

    js_path = OUT_DIR / "sheets_data.js"
    js_content = (
        "window.GLYPHCAST_ANIM_SHEETS = "
        + json.dumps(bundle, ensure_ascii=False)
        + ";\nwindow.GLYPHCAST_ARENA_BG = "
        + json.dumps(arena_url)
        + ";\n"
    )
    js_path.write_text(js_content, encoding="utf-8")
    print(f"Bundled JS: {js_path} ({js_path.stat().st_size // 1024} KB)")

    # Build visual QA contact sheet for newly extracted sheets
    cw, ch = 512, 512
    cols = 3
    rows = 2
    board = Image.new("RGB", (cols * (cw + 24) + 24, rows * (ch + 44) + 24), (20, 18, 28))
    draw = ImageDraw.Draw(board)
    chk = make_checker(cw, ch, 16)
    for idx, (hid, dname, is_new, im) in enumerate(contact_items):
        gx = 24 + (idx % cols) * (cw + 24)
        gy = 24 + (idx // cols) * (ch + 44)
        board.paste(chk, (gx, gy + 20))
        board.paste(im, (gx, gy + 20), im)
        tag = f"{dname} ({'MOI 12F' if is_new else 'BAN CU'})"
        draw.text((gx + 4, gy + 2), tag, fill=(246, 220, 142) if is_new else (175, 175, 195))
    contact_path = OUT_DIR / "extracted_contact_sheet.png"
    board.save(contact_path)
    print(f"Contact sheet: {contact_path}")


if __name__ == "__main__":
    main()

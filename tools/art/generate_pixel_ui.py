"""Generate authentic Dark Fantasy 9-slice Pixel Art UI assets (TEXTURE_FILTER_NEAREST)."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"d:\Project\Game\Glyphcast")
UI_DIR = ROOT / "assets" / "ui"
UI_DIR.mkdir(parents=True, exist_ok=True)
PREVIEW = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3\v28_pixel_ui_preview.png")

TRANSP = (0, 0, 0, 0)
OUTLINE = (10, 8, 16, 255)


def make_notched_panel(fill, border, hi, sh, rivet):
    """24x24 notched pixel-art 9-slice panel (safe margin: 6px)."""
    w, h = 24, 24
    im = Image.new("RGBA", (w, h), TRANSP)
    px = im.load()

    # Fill inner body with 2px corner notches
    for y in range(h):
        for x in range(w):
            # Notch outer 2x2 corners
            if (x + y < 2) or ((w - 1 - x) + y < 2) or (x + (h - 1 - y) < 2) or ((w - 1 - x) + (h - 1 - y) < 2):
                continue
            px[x, y] = fill

    # Outer dark outline
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0:
                if x == 0 or y == 0 or x == w - 1 or y == h - 1:
                    px[x, y] = OUTLINE
                elif (x + y == 2) or ((w - 1 - x) + y == 2) or (x + (h - 1 - y) == 2) or ((w - 1 - x) + (h - 1 - y) == 2):
                    px[x, y] = OUTLINE

    # Main border ring (inset 1px)
    d = ImageDraw.Draw(im)
    d.line([(2, 1), (w - 3, 1)], fill=hi)        # top highlight
    d.line([(1, 2), (1, h - 3)], fill=border)    # left border
    d.line([(2, h - 2), (w - 3, h - 2)], fill=sh)  # bottom shadow
    d.line([(w - 2, 2), (w - 2, h - 3)], fill=sh)  # right shadow

    # Inner stepped metallic trim (inset 2px)
    d.rectangle([2, 2, w - 3, h - 3], outline=border)
    d.line([(3, 2), (w - 4, 2)], fill=hi)
    d.line([(3, h - 3), (w - 4, h - 3)], fill=sh)
    d.rectangle([3, 3, w - 4, h - 4], outline=(fill[0] + 10, fill[1] + 9, fill[2] + 16, 255))

    # Corner 2x2 rivets
    for rx, ry in [(2, 2), (w - 4, 2), (2, h - 4), (w - 4, h - 4)]:
        d.rectangle([rx, ry, rx + 1, ry + 1], fill=rivet)
        px[rx, ry] = hi

    return im


def make_pixel_btn(fill, border, hi, sh, inset_press=False):
    """24x24 notched pixel-art bevelled button (safe margin: 6px)."""
    w, h = 24, 24
    im = Image.new("RGBA", (w, h), TRANSP)
    px = im.load()

    for y in range(h):
        for x in range(w):
            if (x == 0 and y == 0) or (x == w - 1 and y == 0) or (x == 0 and y == h - 1) or (x == w - 1 and y == h - 1):
                continue
            px[x, y] = fill

    d = ImageDraw.Draw(im)
    # 1px crisp dark outline
    d.line([(1, 0), (w - 2, 0)], fill=OUTLINE)
    d.line([(1, h - 1), (w - 2, h - 1)], fill=OUTLINE)
    d.line([(0, 1), (0, h - 2)], fill=OUTLINE)
    d.line([(w - 1, 1), (w - 1, h - 2)], fill=OUTLINE)
    px[1, 1] = OUTLINE
    px[w - 2, 1] = OUTLINE
    px[1, h - 2] = OUTLINE
    px[w - 2, h - 2] = OUTLINE

    if not inset_press:
        # Raised button: bright top/left bevel, thick bottom shadow
        d.line([(2, 1), (w - 3, 1)], fill=hi)
        d.line([(1, 2), (1, h - 3)], fill=border)
        d.line([(2, h - 2), (w - 3, h - 2)], fill=sh)
        d.line([(2, h - 3), (w - 3, h - 3)], fill=sh)
        d.line([(w - 2, 2), (w - 2, h - 3)], fill=sh)
        # subtle top inner gloss
        d.line([(3, 2), (w - 4, 2)], fill=(min(255, fill[0] + 24), min(255, fill[1] + 22), min(255, fill[2] + 30), 255))
    else:
        # Pressed button: dark top bevel, shifted look
        d.line([(2, 1), (w - 3, 1)], fill=sh)
        d.line([(1, 2), (1, h - 3)], fill=sh)
        d.line([(2, h - 2), (w - 3, h - 2)], fill=border)
        d.line([(w - 2, 2), (w - 2, h - 3)], fill=border)

    return im


def make_bar_frame():
    """24x12 crisp stepped metallic bar casing (margin: 4px)."""
    w, h = 24, 12
    im = Image.new("RGBA", (w, h), TRANSP)
    d = ImageDraw.Draw(im)
    d.rectangle([1, 0, w - 2, h - 1], fill=(22, 18, 34, 255), outline=OUTLINE)
    d.rectangle([0, 1, w - 1, h - 2], fill=(22, 18, 34, 255), outline=OUTLINE)
    d.rectangle([1, 1, w - 2, h - 2], outline=(188, 152, 68, 255))
    d.line([(2, 1), (w - 3, 1)], fill=(255, 238, 168, 255))
    d.line([(2, h - 2), (w - 3, h - 2)], fill=(96, 72, 28, 255))
    d.rectangle([2, 2, w - 3, h - 3], fill=(16, 12, 26, 255))
    return im


def main():
    assets = {
        "panel_dark_gold.png": make_notched_panel(
            (22, 19, 36, 245), (196, 156, 68, 255), (255, 238, 168, 255), (92, 66, 24, 255), (232, 186, 76, 255)
        ),
        "panel_teal.png": make_notched_panel(
            (16, 26, 38, 245), (62, 192, 182, 255), (186, 255, 248, 255), (24, 92, 98, 255), (92, 234, 224, 255)
        ),
        "panel_crimson.png": make_notched_panel(
            (32, 16, 26, 245), (218, 66, 86, 255), (255, 196, 168, 255), (108, 26, 38, 255), (245, 206, 92, 255)
        ),
        "btn_normal.png": make_pixel_btn(
            (40, 34, 62, 255), (172, 136, 58, 255), (242, 214, 126, 255), (18, 14, 30, 255), False
        ),
        "btn_hover.png": make_pixel_btn(
            (62, 50, 88, 255), (238, 194, 86, 255), (255, 248, 196, 255), (30, 22, 46, 255), False
        ),
        "btn_pressed.png": make_pixel_btn(
            (28, 24, 44, 255), (196, 156, 68, 255), (255, 236, 156, 255), (12, 10, 20, 255), True
        ),
        "btn_disabled.png": make_pixel_btn(
            (28, 26, 38, 235), (76, 74, 92, 255), (112, 110, 128, 255), (16, 14, 22, 255), False
        ),
        "bar_frame.png": make_bar_frame(),
    }
    for name, img in assets.items():
        img.save(UI_DIR / name)
    print(f"Generated {len(assets)} 9-slice pixel UI textures -> {UI_DIR}")

    # Build 4x Nearest preview sheet
    W, H = 980, 420
    canvas = Image.new("RGBA", (W, H), (18, 15, 28, 255))
    d = ImageDraw.Draw(canvas)
    try:
        ft = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 22)
        fs = ImageFont.truetype(r"C:\Windows\Fonts\segoeui.ttf", 13)
    except OSError:
        ft = fs = ImageFont.load_default()
    d.text((28, 20), "GLYPHCAST v2.8 — PIXEL ART UI KIT (9-SLICE, 4x ZOOM)", font=ft, fill=(255, 220, 115, 255))

    x, y = 28, 72
    for i, (name, img) in enumerate(assets.items()):
        scaled = img.resize((img.width * 4, img.height * 4), Image.Resampling.NEAREST)
        canvas.paste(scaled, (x, y), scaled)
        d.text((x, y + scaled.height + 10), name.replace(".png", ""), font=fs, fill=(210, 218, 240, 255))
        x += max(scaled.width + 44, 180)
        if x > W - 180:
            x = 28
            y += 155

    canvas.convert("RGB").save(PREVIEW)
    print(f"Saved preview -> {PREVIEW}")


if __name__ == "__main__":
    main()

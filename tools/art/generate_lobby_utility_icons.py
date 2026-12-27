"""Generate 4 crisp 32x32 RGBA Dark Fantasy HUD icons matching existing hall icons."""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(r"d:\Project\Game\Glyphcast\assets\ui\hall_icons")


def _make_gem() -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    # Dark outer outline
    outer = [(32, 6), (56, 22), (48, 54), (16, 54), (8, 22)]
    dr.polygon(outer, fill=(18, 28, 48, 255))
    # Main facets (cyan-blue crystal diamond)
    dr.polygon([(32, 9), (52, 23), (45, 51), (19, 51), (12, 23)], fill=(38, 178, 236, 255))
    dr.polygon([(32, 9), (52, 23), (32, 28)], fill=(120, 228, 255, 255))
    dr.polygon([(32, 9), (12, 23), (32, 28)], fill=(172, 244, 255, 255))
    dr.polygon([(12, 23), (32, 28), (19, 51)], fill=(28, 132, 206, 255))
    dr.polygon([(52, 23), (32, 28), (45, 51)], fill=(18, 98, 174, 255))
    dr.polygon([(32, 28), (45, 51), (19, 51)], fill=(54, 198, 248, 255))
    # Inner bright specular highlight
    dr.polygon([(20, 20), (31, 13), (28, 24)], fill=(240, 254, 255, 240))
    dr.line([(32, 9), (32, 51)], fill=(200, 248, 255, 110), width=1)
    dr.line([(12, 23), (52, 23)], fill=(200, 248, 255, 130), width=1)
    return im.resize((32, 32), Image.Resampling.LANCZOS)


def _make_mail() -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    # Envelope shadow/outline
    dr.rounded_rectangle([6, 14, 58, 52], radius=5, fill=(38, 24, 16, 255))
    # Parchment body
    dr.rounded_rectangle([9, 17, 55, 49], radius=3, fill=(236, 212, 164, 255))
    # Bottom shading
    dr.polygon([(9, 49), (32, 30), (55, 49)], fill=(208, 176, 122, 255))
    # Side flaps outline
    dr.line([(9, 17), (32, 36), (55, 17)], fill=(122, 86, 48, 255), width=3)
    dr.line([(9, 49), (25, 32)], fill=(142, 102, 58, 220), width=2)
    dr.line([(55, 49), (39, 32)], fill=(142, 102, 58, 220), width=2)
    # Top flap
    dr.polygon([(10, 17), (54, 17), (32, 35)], fill=(248, 228, 186, 255), outline=(122, 86, 48, 255))
    # Crimson wax seal
    dr.ellipse([24, 27, 40, 43], fill=(92, 14, 20, 255))
    dr.ellipse([26, 29, 38, 41], fill=(204, 38, 46, 255))
    dr.ellipse([28, 31, 34, 37], fill=(248, 112, 98, 210))
    return im.resize((32, 32), Image.Resampling.LANCZOS)


def _make_event() -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    # Golden gift box outline
    dr.rounded_rectangle([10, 22, 54, 56], radius=4, fill=(46, 22, 12, 255))
    # Gift body (crimson-red velvet)
    dr.rounded_rectangle([13, 27, 51, 53], radius=2, fill=(196, 42, 54, 255))
    dr.rectangle([13, 36, 51, 53], fill=(166, 32, 44, 255))
    # Gift lid
    dr.rounded_rectangle([9, 19, 55, 31], radius=3, fill=(46, 22, 12, 255))
    dr.rounded_rectangle([11, 21, 53, 29], radius=2, fill=(224, 58, 66, 255))
    # Gold vertical & horizontal ribbon
    dr.rectangle([28, 21, 36, 53], fill=(246, 202, 76, 255), outline=(128, 86, 20, 255))
    dr.rectangle([13, 36, 51, 43], fill=(246, 202, 76, 255))
    # Gold ribbon bow on top
    dr.ellipse([16, 8, 32, 22], fill=(246, 202, 76, 255), outline=(112, 72, 16, 255), width=2)
    dr.ellipse([32, 8, 48, 22], fill=(246, 202, 76, 255), outline=(112, 72, 16, 255), width=2)
    dr.ellipse([27, 15, 37, 25], fill=(255, 236, 134, 255), outline=(112, 72, 16, 255), width=2)
    return im.resize((32, 32), Image.Resampling.LANCZOS)


def _make_settings() -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    cx, cy = 32.0, 32.0
    # Outer dark outline gear teeth
    pts_out = []
    teeth = 8
    for i in range(teeth * 2):
        ang = (i / (teeth * 2)) * math.tau - math.pi / 2.0
        r = 26.0 if (i % 2 == 0) else 19.0
        a_l = ang - 0.14
        a_r = ang + 0.14
        pts_out.append((cx + math.cos(a_l) * r, cy + math.sin(a_l) * r))
        pts_out.append((cx + math.cos(a_r) * r, cy + math.sin(a_r) * r))
    dr.polygon(pts_out, fill=(36, 28, 18, 255))
    # Inner metallic bronze-gold cog
    pts_in = []
    for i in range(teeth * 2):
        ang = (i / (teeth * 2)) * math.tau - math.pi / 2.0
        r = 23.0 if (i % 2 == 0) else 16.5
        a_l = ang - 0.12
        a_r = ang + 0.12
        pts_in.append((cx + math.cos(a_l) * r, cy + math.sin(a_l) * r))
        pts_in.append((cx + math.cos(a_r) * r, cy + math.sin(a_r) * r))
    dr.polygon(pts_in, fill=(214, 178, 102, 255))
    # Beveled inner ring
    dr.ellipse([16, 16, 48, 48], fill=(168, 134, 72, 255), outline=(72, 52, 24, 255), width=2)
    # Center cutout hole
    dr.ellipse([23, 23, 41, 41], fill=(24, 34, 48, 255), outline=(252, 224, 146, 255), width=2)
    dr.ellipse([26, 26, 38, 38], fill=(14, 20, 30, 255))
    return im.resize((32, 32), Image.Resampling.LANCZOS)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    icons = {
        "icon_gem.png": _make_gem(),
        "icon_mail.png": _make_mail(),
        "icon_event.png": _make_event(),
        "icon_settings.png": _make_settings(),
    }
    for name, img in icons.items():
        p = OUT_DIR / name
        img.save(p, "PNG")
        print(f"Saved {p} ({img.size})")


if __name__ == "__main__":
    main()

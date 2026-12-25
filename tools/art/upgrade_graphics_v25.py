"""Upgrade Glyphcast v2.0 -> v2.5 visuals:
- 5 high-detail 3/4 portraits (128x128) in assets/portraits/
- 12 ornate circular skill medallions (64x64) in assets/sprites/skill_<id>.png
- 3 animated Hero sprite sheets (32x32, 11 frames: 4 idle + 4 walk + 3 attack)
- 5 animated Enemy sprite sheets (4-frame walk/idle)
- 2 animated Boss sprite sheets (4-frame loop: 48x48 & 48x64)
- Richer multi-tone 16x16 dungeon floor tiles + preview contact sheet
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"d:\Project\Game\Glyphcast")
THUMBS = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3\thumbs")
PORTRAITS = ROOT / "assets" / "portraits"
SPRITES = ROOT / "assets" / "sprites"
SHEETS = SPRITES / "sheets"
PREVIEW_OUT = Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3\v25_graphics_upgrade_preview.png")

ICONS = ROOT / "assets" / "icons"
ICONS.mkdir(parents=True, exist_ok=True)
PORTRAITS.mkdir(parents=True, exist_ok=True)
SPRITES.mkdir(parents=True, exist_ok=True)
SHEETS.mkdir(parents=True, exist_ok=True)

OUTLINE = (14, 12, 22, 255)
TRANSP = (0, 0, 0, 0)


def cover_square(img: Image.Image, size: int) -> Image.Image:
    w, h = img.size
    side = min(w, h)
    # slightly favor upper portion for portraits
    lx = (w - side) // 2
    ty = max(0, (h - side) // 3)
    return img.crop((lx, ty, lx + side, ty + side)).resize((size, size), Image.Resampling.LANCZOS)


def export_portraits():
    mapping = {
        "rb_hero.jpg": "portrait_runebreaker.png",
        "ip_hero.jpg": "portrait_iron_paladin.png",
        "fs_hero.jpg": "portrait_frost_stalker.png",
        "boss_iw.jpg": "portrait_iron_warden.png",
        "boss_am.jpg": "portrait_archlich.png",
    }
    saved = {}
    for src_name, dst_name in mapping.items():
        im = Image.open(THUMBS / src_name).convert("RGBA")
        sq = cover_square(im, 128)
        sq.save(PORTRAITS / dst_name)
        saved[dst_name] = sq
    print(f"Exported {len(saved)} portraits -> {PORTRAITS}")
    return saved


def export_medallions():
    mapping = {
        "rb_s1.jpg": "skill_arcane_ward.png",
        "rb_s2.jpg": "skill_cinder_meteor.png",
        "rb_s3.jpg": "skill_arc_tempest.png",
        "rb_s4.jpg": "skill_rune_shatter.png",
        "ip_s1.jpg": "skill_aegis_bash.png",
        "ip_s2.jpg": "skill_titan_breaker.png",
        "ip_s3.jpg": "skill_consecrated_slam.png",
        "ip_s4.jpg": "skill_oath_of_valor.png",
        "fs_s1.jpg": "skill_frost_nova.png",
        "fs_s2.jpg": "skill_glacial_shuriken.png",
        "fs_s3.jpg": "skill_shadow_blink.png",
        "fs_s4.jpg": "skill_blizzard_flurry.png",
    }
    saved = {}
    mask = Image.new("L", (64, 64), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((1, 1, 62, 62), fill=255)
    for src_name, dst_name in mapping.items():
        im = Image.open(THUMBS / src_name).convert("RGBA")
        w, h = im.size
        side = min(w, h)
        lx = (w - side) // 2
        ty = (h - side) // 2
        sq = im.crop((lx, ty, lx + side, ty + side)).resize((64, 64), Image.Resampling.LANCZOS)
        out = Image.new("RGBA", (64, 64), TRANSP)
        out.paste(sq, (0, 0), mask)
        out.save(SPRITES / dst_name)
        saved[dst_name] = out
    print(f"Exported {len(saved)} skill medallions -> {SPRITES}")
    return saved


def add_outline(img: Image.Image, col=OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        dst[x, y] = col
                        break
    return out


def make_sheet(frames):
    fw, fh = frames[0].size
    sheet = Image.new("RGBA", (fw * len(frames), fh), TRANSP)
    for i, f in enumerate(frames):
        sheet.paste(f, (i * fw, 0))
    return sheet


# --- HERO 32x32 ANIMATED SHEETS (4 idle + 4 walk + 3 attack = 11 frames) ---
def draw_runebreaker_frame(state, idx):
    im = Image.new("RGBA", (32, 32), TRANSP)
    d = ImageDraw.Draw(im)
    bob = [0, -1, 0, 1][idx % 4] if state == "idle" else [0, -1, 0, -1][idx % 4]
    step = [0, -2, 0, 2][idx % 4] if state == "walk" else 0
    atk = (state == "attack")
    atk_t = idx if atk else 0

    purple = (88, 60, 148, 255)
    purple_hi = (132, 98, 198, 255)
    purple_dk = (48, 32, 84, 255)
    cyan = (76, 224, 210, 255)
    cyan_hi = (186, 255, 250, 255)
    gold = (232, 186, 76, 255)
    gold_hi = (255, 244, 188, 255)
    boot = (72, 46, 36, 255)

    # Legs/boots
    d.rectangle([12 + step, 25, 14 + step, 29], fill=boot)
    d.rectangle([17 - step, 25, 19 - step, 29], fill=boot)

    # Flowing cloak hem
    sway = [-1, 0, 1, 0][idx % 4]
    d.polygon([(11, 14 + bob), (20, 14 + bob), (24 + sway, 26), (7 + sway, 26)], fill=purple_dk)
    d.polygon([(12, 13 + bob), (19, 13 + bob), (22, 25), (9, 25)], fill=purple)
    # Cloak center rune trim
    d.rectangle([15, 14 + bob, 16, 24], fill=cyan)
    d.point([(14, 23), (17, 23), (12, 24), (19, 24)], fill=cyan_hi)
    # Belt & gem
    d.rectangle([11, 20 + bob, 20, 21 + bob], fill=(92, 62, 42, 255))
    d.rectangle([14, 19 + bob, 17, 21 + bob], fill=cyan)

    # Hood & shadowy face
    d.polygon([(16, 3 + bob), (9, 10 + bob), (10, 14 + bob), (22, 14 + bob), (23, 10 + bob)], fill=purple)
    d.polygon([(16, 4 + bob), (11, 9 + bob), (16, 7 + bob), (21, 9 + bob)], fill=purple_hi)
    d.rectangle([12, 9 + bob, 19, 13 + bob], fill=(16, 12, 26, 255))
    # Glowing cyan eyes
    d.rectangle([13, 11 + bob, 14, 11 + bob], fill=cyan_hi)
    d.rectangle([17, 11 + bob, 18, 11 + bob], fill=cyan_hi)
    # Hood trim
    d.line([(10, 13 + bob), (21, 13 + bob)], fill=cyan)

    # Staff (right side, swings forward on attack)
    sx = 23 + (atk_t * 2 if atk else 0)
    sy_top = 4 + bob - (atk_t if atk else 0)
    d.line([(sx, sy_top + 4), (sx - (1 if atk else 0), 27)], fill=(138, 98, 52, 255), width=2)
    # Crystal crown
    d.polygon([(sx, sy_top), (sx + 3, sy_top + 3), (sx, sy_top + 6), (sx - 3, sy_top + 3)], fill=gold)
    d.polygon([(sx, sy_top + 1), (sx + 2, sy_top + 3), (sx, sy_top + 5), (sx - 2, sy_top + 3)], fill=cyan_hi)
    if atk:
        r = 2 + atk_t * 2
        d.ellipse([sx - r, sy_top + 2 - r, sx + r, sy_top + 2 + r], outline=cyan_hi)

    # Left hand arcane spark
    hx = 7 - (1 if atk else 0)
    hy = 17 + bob
    d.ellipse([hx - 1, hy - 1, hx + 2, hy + 2], fill=cyan if not atk else cyan_hi)

    # 3 orbiting golden diamond rune gems
    base_a = idx * 0.78
    for gi in range(3):
        a = base_a + gi * 2.09
        gx = int(round(16 + math.cos(a) * 10))
        gy = int(round(9 + bob + math.sin(a) * 3))
        if 1 <= gx < 30 and 1 <= gy < 30:
            d.polygon([(gx, gy - 2), (gx + 1, gy), (gx, gy + 2), (gx - 1, gy)], fill=gold_hi if gi == 0 else gold)

    return add_outline(im)


def draw_paladin_frame(state, idx):
    im = Image.new("RGBA", (32, 32), TRANSP)
    d = ImageDraw.Draw(im)
    bob = [0, -1, 0, 1][idx % 4] if state == "idle" else [0, -1, 0, -1][idx % 4]
    step = [0, -2, 0, 2][idx % 4] if state == "walk" else 0
    atk = (state == "attack")
    atk_t = idx if atk else 0

    steel = (176, 194, 218, 255)
    steel_hi = (224, 236, 252, 255)
    steel_dk = (92, 108, 134, 255)
    gold = (224, 178, 66, 255)
    gold_hi = (255, 236, 146, 255)
    blue = (54, 112, 218, 255)
    blue_dk = (34, 68, 146, 255)
    visor = (112, 232, 255, 255)

    # Cape behind
    sway = [-1, 0, 1, 0][idx % 4]
    d.polygon([(9, 12 + bob), (19, 12 + bob), (15 + sway, 26), (5 + sway, 25)], fill=blue_dk)

    # Armored boots
    d.rectangle([12 + step, 24, 15 + step, 29], fill=steel_dk)
    d.rectangle([17 - step, 24, 20 - step, 29], fill=steel_dk)
    d.point([(13 + step, 25), (18 - step, 25)], fill=steel_hi)

    # Plate torso & tabard
    d.rectangle([11, 13 + bob, 20, 23 + bob], fill=steel)
    d.rectangle([14, 15 + bob, 17, 25 + bob], fill=blue)
    d.rectangle([11, 13 + bob, 20, 14 + bob], fill=gold)
    d.rectangle([11, 21 + bob, 20, 22 + bob], fill=gold)
    # Pauldrons
    d.ellipse([7, 12 + bob, 13, 18 + bob], fill=steel_hi)
    d.arc([7, 12 + bob, 13, 18 + bob], 180, 360, fill=gold)
    d.ellipse([18, 12 + bob, 24, 18 + bob], fill=steel_hi)
    d.arc([18, 12 + bob, 24, 18 + bob], 180, 360, fill=gold)

    # Greathelm + cyan visor
    d.rectangle([12, 4 + bob, 19, 12 + bob], fill=steel_hi)
    d.rectangle([14, 4 + bob, 17, 6 + bob], fill=gold_hi)
    d.rectangle([13, 8 + bob, 18, 9 + bob], fill=(22, 26, 40, 255))
    d.line([(13, 9 + bob), (18, 9 + bob)], fill=visor)
    # Plume crest
    d.polygon([(16, 1 + bob), (13, 4 + bob), (19, 4 + bob)], fill=blue)

    # Kite Shield (left hand)
    d.polygon([(6, 15 + bob), (12, 16 + bob), (11, 24 + bob), (8, 27 + bob), (5, 24 + bob)], fill=steel)
    d.polygon([(7, 16 + bob), (11, 17 + bob), (10, 23 + bob), (8, 25 + bob), (6, 23 + bob)], fill=blue)
    d.line([(8, 17 + bob), (8, 24 + bob)], fill=gold_hi)
    d.line([(6, 20 + bob), (10, 20 + bob)], fill=gold_hi)

    # Gilded Warhammer (right hand — slams forward on attack)
    if not atk:
        d.rectangle([23, 11 + bob, 24, 24 + bob], fill=(122, 86, 48, 255))
        d.rectangle([20, 7 + bob, 27, 12 + bob], fill=gold)
        d.rectangle([21, 8 + bob, 26, 9 + bob], fill=gold_hi)
    elif atk_t == 0:
        d.rectangle([22, 4, 24, 18], fill=(122, 86, 48, 255))
        d.rectangle([19, 1, 28, 6], fill=gold_hi)
    elif atk_t == 1:
        d.line([(20, 14), (29, 19)], fill=(122, 86, 48, 255), width=2)
        d.rectangle([24, 15, 30, 22], fill=gold_hi)
        d.arc([18, 6, 31, 26], 280, 70, fill=(255, 244, 180, 255), width=2)
    else:
        d.line([(20, 18), (29, 25)], fill=(122, 86, 48, 255), width=2)
        d.rectangle([24, 22, 30, 28], fill=gold)
        d.line([(22, 28), (31, 28)], fill=gold_hi)

    return add_outline(im)


def draw_frost_frame(state, idx):
    im = Image.new("RGBA", (32, 32), TRANSP)
    d = ImageDraw.Draw(im)
    bob = [0, -1, 0, 1][idx % 4] if state == "idle" else [0, -1, 0, -1][idx % 4]
    step = [0, -2, 0, 2][idx % 4] if state == "walk" else 0
    atk = (state == "attack")
    atk_t = idx if atk else 0

    ice = (118, 206, 255, 255)
    ice_hi = (224, 252, 255, 255)
    sapphire = (52, 102, 178, 255)
    dark = (32, 42, 68, 255)
    leather = (58, 68, 92, 255)

    # Flowing icy scarf tail
    sway = [-2, -1, 0, -1][idx % 4]
    d.polygon([(11, 13 + bob), (3 + sway, 17 + bob), (5 + sway, 21 + bob), (12, 16 + bob)], fill=sapphire)
    d.line([(10, 14 + bob), (4 + sway, 18 + bob)], fill=ice)

    # Agile legs
    d.rectangle([12 + step, 23, 14 + step, 29], fill=dark)
    d.rectangle([17 - step, 23, 19 - step, 29], fill=dark)
    d.point([(12 + step, 25), (19 - step, 25)], fill=ice)

    # Sleek leather & frost torso
    d.polygon([(12, 13 + bob), (20, 13 + bob), (22, 24), (10, 24)], fill=leather)
    d.line([(12, 14 + bob), (20, 22)], fill=sapphire, width=2)
    d.polygon([(13, 13 + bob), (19, 13 + bob), (16, 18 + bob)], fill=ice)
    # Shoulder ice spikes
    d.polygon([(9, 12 + bob), (12, 13 + bob), (11, 17 + bob)], fill=ice_hi)
    d.polygon([(23, 12 + bob), (20, 13 + bob), (21, 17 + bob)], fill=ice_hi)

    # Hood, mask & white eyes
    d.polygon([(16, 3 + bob), (10, 9 + bob), (11, 14 + bob), (21, 14 + bob), (22, 9 + bob)], fill=sapphire)
    d.polygon([(16, 4 + bob), (11, 9 + bob), (16, 7 + bob), (21, 9 + bob)], fill=ice)
    d.rectangle([12, 9 + bob, 19, 13 + bob], fill=(18, 22, 36, 255))
    d.rectangle([12, 11 + bob, 19, 13 + bob], fill=sapphire)
    d.rectangle([13, 10 + bob, 14, 10 + bob], fill=(255, 255, 255, 255))
    d.rectangle([17, 10 + bob, 18, 10 + bob], fill=(255, 255, 255, 255))

    # Twin curved cyan crystal daggers
    if not atk:
        d.line([(9, 19 + bob), (3, 15 + bob)], fill=ice_hi, width=2)
        d.line([(22, 19 + bob), (28, 15 + bob)], fill=ice_hi, width=2)
        d.point([(3, 15 + bob), (28, 15 + bob)], fill=(255, 255, 255, 255))
    else:
        off = atk_t * 2
        d.line([(10, 18), (27 + min(3, off), 10 + off)], fill=ice_hi, width=2)
        d.line([(10, 15), (27 + min(3, off), 22 - off)], fill=ice, width=2)
        d.arc([16, 6, 31, 25], 290, 80, fill=(255, 255, 255, 255), width=2)

    return add_outline(im)


# --- ENEMY 4-FRAME ANIMATED SHEETS ---
def gen_enemy_sheets():
    # Goblin (24x24)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (24, 24), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -1, 0, -1][i]
        step = [0, -2, 0, 2][i]
        g, gd, red = (118, 190, 72, 255), (68, 118, 38, 255), (255, 72, 72, 255)
        d.rectangle([8 + step, 17, 10 + step, 21], fill=gd)
        d.rectangle([13 - step, 17, 15 - step, 21], fill=gd)
        d.rectangle([7, 11 + bob, 16, 17 + bob], fill=(132, 78, 48, 255))
        d.ellipse([6, 4 + bob, 17, 13 + bob], fill=g)
        d.polygon([(6, 7 + bob), (2, 4 + bob), (7, 10 + bob)], fill=g)
        d.polygon([(17, 7 + bob), (21, 4 + bob), (16, 10 + bob)], fill=g)
        d.rectangle([9, 8 + bob, 10, 9 + bob], fill=red)
        d.rectangle([13, 8 + bob, 14, 9 + bob], fill=red)
        d.line([(17, 14 + bob), (21, 9 + bob)], fill=(210, 220, 232, 255), width=2)
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "enemy_goblin_sheet.png")

    # Bone Sniper (24x24)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (24, 24), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -1, 0, 1][i]
        bone, dk, red = (232, 222, 198, 255), (146, 136, 118, 255), (255, 58, 92, 255)
        d.rectangle([9, 17, 10, 21], fill=dk)
        d.rectangle([13, 17, 14, 21], fill=dk)
        d.rectangle([8, 12 + bob, 15, 17 + bob], fill=bone)
        d.rectangle([9, 13 + bob, 14, 14 + bob], fill=(42, 34, 42, 255))
        d.ellipse([7, 3 + bob, 16, 12 + bob], fill=bone)
        d.rectangle([9, 7 + bob, 10, 8 + bob], fill=red)
        d.rectangle([13, 7 + bob, 14, 8 + bob], fill=red)
        d.arc([15, 6 + bob, 22, 19 + bob], 270, 90, fill=(168, 114, 68, 255), width=2)
        d.line([(18, 6 + bob), (18, 19 + bob)], fill=(235, 240, 255, 255))
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "enemy_sniper_sheet.png")

    # Blight Bomber (24x24 pulsing glowing core)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (24, 24), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -1, 0, -1][i]
        p_col = (128, 62, 168, 255)
        glow = [(255, 136, 38, 255), (255, 222, 92, 255)][i % 2]
        d.rectangle([8, 18, 10, 21], fill=(72, 36, 98, 255))
        d.rectangle([13, 18, 15, 21], fill=(72, 36, 98, 255))
        d.ellipse([5, 6 + bob, 18, 19 + bob], fill=p_col)
        d.ellipse([8, 9 + bob, 15, 16 + bob], fill=glow)
        d.rectangle([11, 2 + bob, 12, 6 + bob], fill=(168, 128, 72, 255))
        d.ellipse([9 + (i % 2), 0 + bob, 14 + (i % 2), 4 + bob], fill=glow)
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "enemy_bomber_sheet.png")

    # Ironbound Shielder (28x32)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (28, 32), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -1, 0, 1][i]
        step = [0, -1, 0, 1][i]
        steel, dk, bronze = (158, 174, 198, 255), (86, 98, 122, 255), (218, 158, 72, 255)
        d.rectangle([10 + step, 23, 13 + step, 29], fill=dk)
        d.rectangle([16 - step, 23, 19 - step, 29], fill=dk)
        d.rectangle([8, 11 + bob, 20, 23 + bob], fill=steel)
        d.rectangle([9, 4 + bob, 19, 12 + bob], fill=steel)
        d.rectangle([10, 7 + bob, 18, 9 + bob], fill=(24, 28, 40, 255))
        d.point([(12, 8 + bob), (16, 8 + bob)], fill=(255, 86, 86, 255))
        # Tower bronze shield
        d.rectangle([2, 9 + bob, 11, 25 + bob], fill=bronze)
        d.rectangle([4, 11 + bob, 9, 23 + bob], fill=(142, 98, 44, 255))
        d.line([(6, 12 + bob), (6, 22 + bob)], fill=(255, 224, 138, 255))
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "enemy_shielder_sheet.png")

    # Hex Weaver (28x32)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (28, 32), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -2, -1, 0][i]
        robe, hi, mag = (118, 40, 168, 255), (186, 88, 242, 255), (255, 138, 250, 255)
        d.polygon([(14, 11 + bob), (6, 29 + bob // 2), (22, 29 + bob // 2)], fill=robe)
        d.rectangle([12, 12 + bob, 15, 28 + bob // 2], fill=hi)
        d.polygon([(14, 1 + bob), (7, 11 + bob), (21, 11 + bob)], fill=robe)
        d.rectangle([10, 9 + bob, 17, 13 + bob], fill=(26, 14, 38, 255))
        d.point([(12, 11 + bob), (15, 11 + bob)], fill=mag)
        oy = 7 + [0, -2, 0, 2][i]
        d.ellipse([20, oy, 26, oy + 6], fill=mag)
        d.ellipse([22, oy + 2, 24, oy + 4], fill=(255, 255, 255, 255))
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "enemy_hex_weaver_sheet.png")


# --- BOSS 4-FRAME ANIMATED SHEETS ---
def gen_boss_sheets():
    # Iron Warden (48x48)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (48, 48), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -1, 0, 1][i]
        crimson, dk, gold, steel = (168, 52, 68, 255), (84, 32, 42, 255), (224, 174, 72, 255), (138, 152, 176, 255)
        # Cape
        sway = [-2, 0, 2, 0][i]
        d.polygon([(14, 18 + bob), (34, 18 + bob), (38 + sway, 42), (10 + sway, 42)], fill=dk)
        # Legs
        d.rectangle([16, 34, 22, 44], fill=dk)
        d.rectangle([26, 34, 32, 44], fill=dk)
        # Torso & gold plate
        d.rectangle([13, 18 + bob, 35, 36 + bob], fill=crimson)
        d.rectangle([17, 20 + bob, 31, 29 + bob], fill=gold)
        # Spiked pauldrons
        d.ellipse([6, 15 + bob, 18, 26 + bob], fill=crimson)
        d.polygon([(7, 15 + bob), (11, 10 + bob), (14, 16 + bob)], fill=steel)
        d.ellipse([30, 15 + bob, 42, 26 + bob], fill=crimson)
        d.polygon([(41, 15 + bob), (37, 10 + bob), (34, 16 + bob)], fill=steel)
        # Horned helm & glowing eyes
        d.rectangle([17, 7 + bob, 31, 19 + bob], fill=crimson)
        d.polygon([(17, 9 + bob), (11, 2 + bob), (20, 8 + bob)], fill=gold)
        d.polygon([(31, 9 + bob), (37, 2 + bob), (28, 8 + bob)], fill=gold)
        d.rectangle([19, 12 + bob, 29, 15 + bob], fill=(22, 14, 20, 255))
        d.rectangle([20, 13 + bob, 23, 14 + bob], fill=(255, 204, 64, 255))
        d.rectangle([25, 13 + bob, 28, 14 + bob], fill=(255, 204, 64, 255))
        # Heavy spiked mace
        d.line([(8, 18 + bob), (4, 38 + bob)], fill=(122, 92, 62, 255), width=3)
        d.ellipse([1, 2 + bob, 13, 15 + bob], fill=steel)
        d.polygon([(7, 0 + bob), (5, 3 + bob), (9, 3 + bob)], fill=(255, 224, 128, 255))
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "boss_iron_warden_sheet.png")

    # Archlich Malakor (48x64)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (48, 64), TRANSP)
        d = ImageDraw.Draw(im)
        bob = [0, -2, -3, -1][i]
        robe, dk, gold, bone, cyan = (84, 52, 154, 255), (44, 28, 84, 255), (242, 198, 78, 255), (232, 232, 244, 255), (72, 242, 255, 255)
        # Floating robes
        d.polygon([(14, 22 + bob), (34, 22 + bob), (38, 56 + bob), (10, 56 + bob)], fill=dk)
        d.polygon([(16, 22 + bob), (32, 22 + bob), (35, 52 + bob), (13, 52 + bob)], fill=robe)
        d.rectangle([21, 23 + bob, 27, 50 + bob], fill=cyan)
        d.rectangle([12, 21 + bob, 36, 25 + bob], fill=gold)
        # Skull & eyes
        d.ellipse([16, 10 + bob, 32, 24 + bob], fill=bone)
        d.rectangle([19, 15 + bob, 22, 18 + bob], fill=cyan)
        d.rectangle([26, 15 + bob, 29, 18 + bob], fill=cyan)
        # Golden crown
        d.polygon([(16, 12 + bob), (17, 4 + bob), (21, 9 + bob), (24, 2 + bob), (27, 9 + bob), (31, 4 + bob), (32, 12 + bob)], fill=gold)
        # Staff & cyan flame orb
        d.line([(39, 14 + bob), (39, 54 + bob)], fill=gold, width=3)
        r = 5 + (i % 2)
        d.ellipse([39 - r, 10 + bob - r, 39 + r, 10 + bob + r], fill=cyan)
        d.ellipse([37, 8 + bob, 41, 12 + bob], fill=(255, 255, 255, 255))
        # Orbiting ice shards
        for si in range(3):
            a = i * 1.1 + si * 2.09
            sx = int(round(24 + math.cos(a) * 18))
            sy = int(round(32 + bob + math.sin(a) * 6))
            d.polygon([(sx, sy - 4), (sx + 2, sy), (sx, sy + 4), (sx - 2, sy)], fill=cyan)
        frames.append(add_outline(im))
    make_sheet(frames).save(SHEETS / "boss_archlich_sheet.png")


def gen_richer_tiles():
    base = (30, 28, 44, 255)
    mortar = (16, 14, 24, 255)
    hi = (48, 44, 68, 255)
    mid = (36, 33, 52, 255)
    crack = (20, 18, 28, 255)
    moss = (38, 62, 54, 255)
    for idx in range(3):
        im = Image.new("RGBA", (16, 16), base)
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, 15, 15], outline=mortar)
        d.line([1, 1, 14, 1], fill=hi)
        d.line([1, 1, 1, 14], fill=hi)
        d.rectangle([2, 2, 13, 13], outline=mid)
        if idx == 1:
            d.line([4, 4, 8, 8, 12, 7], fill=crack)
            d.point([(3, 13), (4, 13), (4, 12)], fill=moss)
        elif idx == 2:
            d.line([11, 3, 7, 7, 9, 13], fill=crack)
            d.point([(2, 11), (3, 12), (12, 12)], fill=moss)
        im.save(SPRITES / f"tile_floor_{idx}.png")


def build_preview(portraits, medallions):
    W, H = 1280, 720
    canvas = Image.new("RGBA", (W, H), (18, 16, 28, 255))
    d = ImageDraw.Draw(canvas)
    try:
        f_title = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 28)
        f_sub = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 16)
        f_sm = ImageFont.truetype(r"C:\Windows\Fonts\segoeui.ttf", 13)
    except OSError:
        f_title = f_sub = f_sm = ImageFont.load_default()

    d.text((32, 20), "GLYPHCAST v2.5 — GRAPHICS UPGRADE PREVIEW", font=f_title, fill=(255, 216, 115, 255))
    d.text((32, 56), "5 Chân dung 3/4 (128x128) • 12 Huy hiệu chiêu thật (64x64) • 10 Sprite Sheet HD có animation nhiều frame", font=f_sm, fill=(180, 188, 214, 255))

    # Row 1: 5 portraits
    d.text((32, 92), "1. CHÂN DUNG MỚI (Main Menu & Hội thoại StoryBanner)", font=f_sub, fill=(76, 224, 210, 255))
    p_names = [
        ("portrait_runebreaker.png", "Runebreaker"),
        ("portrait_iron_paladin.png", "Iron Paladin"),
        ("portrait_frost_stalker.png", "Frost Stalker"),
        ("portrait_iron_warden.png", "Iron Warden"),
        ("portrait_archlich.png", "Archlich Malakor"),
    ]
    for i, (fn, label) in enumerate(p_names):
        px = 32 + i * 244
        py = 120
        d.rounded_rectangle((px - 4, py - 4, px + 132, py + 132), radius=10, outline=(100, 112, 160, 255), width=2)
        canvas.paste(portraits[fn], (px, py))
        d.text((px, py + 138), label, font=f_sm, fill=(240, 244, 255, 255))

    # Row 2: 12 circular medallions
    d.text((32, 294), "2. 12 HUY HIỆU KỸ NĂNG THẬT (SkillBar & Main Menu)", font=f_sub, fill=(255, 216, 115, 255))
    for i, (fn, im) in enumerate(medallions.items()):
        mx = 32 + i * 100
        my = 326
        canvas.paste(im.resize((72, 72), Image.Resampling.NEAREST), (mx, my), im.resize((72, 72), Image.Resampling.NEAREST))

    # Row 3: Animated Hero sprite sheets (zoom 2.5x nearest)
    d.text((32, 424), "3. SPRITE SHEET HOẠT HỌA MỚI (Heroes 32x32 • Idle + Walk + Attack = 11 frames)", font=f_sub, fill=(118, 206, 255, 255))
    for i, hname in enumerate(["runebreaker", "iron_paladin", "frost_stalker"]):
        sh = Image.open(SHEETS / f"hero_{hname}_sheet.png")
        scaled = sh.resize((sh.width * 2, sh.height * 2), Image.Resampling.NEAREST)
        sy = 456 + i * 74
        d.rectangle((28, sy - 4, 28 + scaled.width + 8, sy + scaled.height + 4), fill=(26, 24, 42, 255), outline=(64, 68, 102, 255))
        canvas.paste(scaled, (32, sy), scaled)

    # Right side Row 3: Enemies & Bosses (zoom 2x nearest)
    ex = 768
    d.text((ex, 424), "4. QUÁI & BOSS (4-frame animated)", font=f_sub, fill=(255, 112, 132, 255))
    enemy_list = [
        ("enemy_goblin_sheet.png", 2),
        ("enemy_sniper_sheet.png", 2),
        ("enemy_bomber_sheet.png", 2),
        ("enemy_shielder_sheet.png", 1.8),
        ("enemy_hex_weaver_sheet.png", 1.8),
        ("boss_iron_warden_sheet.png", 1.4),
        ("boss_archlich_sheet.png", 1.1),
    ]
    cx, cy = ex, 458
    for fn, sc in enemy_list:
        sh = Image.open(SHEETS / fn)
        fw = sh.width // 4
        f0 = sh.crop((0, 0, fw, sh.height))
        f0s = f0.resize((int(f0.width * sc), int(f0.height * sc)), Image.Resampling.NEAREST)
        canvas.paste(f0s, (cx, cy + (76 - f0s.height)), f0s)
        cx += f0s.width + 14
        if cx > W - 90:
            cx = ex
            cy += 98

    canvas.convert("RGB").save(PREVIEW_OUT)
    print(f"Saved preview -> {PREVIEW_OUT}")


def gen_store_app_icon(portraits):
    size = 432
    bg = Image.new("RGBA", (size, size), (14, 12, 24, 255))
    d = ImageDraw.Draw(bg)
    # Subtle radial gold-teal dark fantasy backdrop
    for r in range(210, 20, -10):
        t = 1.0 - (r / 210.0)
        col = (int(16 + 32 * t), int(14 + 26 * t), int(28 + 38 * t), 255)
        d.ellipse([size // 2 - r, size // 2 - r, size // 2 + r, size // 2 + r], fill=col)

    # Ornate dark-gold & cyan rune rings
    d.ellipse([10, 10, size - 10, size - 10], outline=(168, 126, 46, 255), width=8)
    d.ellipse([22, 22, size - 22, size - 22], outline=(245, 206, 86, 255), width=6)
    d.ellipse([34, 34, size - 34, size - 34], outline=(76, 224, 210, 255), width=4)

    # Crisp Runebreaker 3/4 portrait inside circular mask
    inner = size - 84
    mask = Image.new("L", (inner, inner), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, inner - 1, inner - 1], fill=255)
    hero_p = portraits["portrait_runebreaker.png"].resize((inner, inner), Image.Resampling.LANCZOS)
    bg.paste(hero_p, (42, 42), mask)

    # Inner gold highlight rim + 4 cardinal rune diamonds
    d.ellipse([42, 42, size - 42, size - 42], outline=(255, 220, 102, 255), width=5)
    for ang_deg in [0, 90, 180, 270]:
        a = math.radians(ang_deg)
        cx = int(round(size / 2 + math.cos(a) * (size / 2 - 24)))
        cy = int(round(size / 2 + math.sin(a) * (size / 2 - 24)))
        d.polygon([(cx, cy - 14), (cx + 10, cy), (cx, cy + 14), (cx - 10, cy)], fill=(255, 230, 122, 255), outline=(44, 28, 12, 255))
        d.polygon([(cx, cy - 7), (cx + 5, cy), (cx, cy + 7), (cx - 5, cy)], fill=(76, 236, 224, 255))

    bg.save(ICONS / "app_icon_432.png")
    bg.resize((192, 192), Image.Resampling.LANCZOS).save(ICONS / "app_icon_192.png")
    # Also copy preview into artifacts dir so it can be embedded in chat
    bg.save(Path(r"C:\Users\ADMIN\.gemini\antigravity\brain\606f9f52-ab92-4497-bb9f-4bc1d6acd1d3\v26_store_app_icon.png"))
    print(f"Generated Store-ready app icons -> {ICONS}")


def apply_dark_fantasy_contrast():
    from PIL import ImageEnhance
    for sh_path in SHEETS.glob("hero_*_sheet.png"):
        im = Image.open(sh_path).convert("RGBA")
        rgb = im.convert("RGB")
        a = im.split()[3]
        rgb = ImageEnhance.Contrast(rgb).enhance(1.16)
        rgb = ImageEnhance.Color(rgb).enhance(1.12)
        out = rgb.convert("RGBA")
        out.putalpha(a)
        out.save(sh_path)
    print("Applied Dark Fantasy contrast pass to hero sprite sheets.")


if __name__ == "__main__":
    portraits = export_portraits()
    medallions = export_medallions()
    for name, fn in [("runebreaker", draw_runebreaker_frame), ("iron_paladin", draw_paladin_frame), ("frost_stalker", draw_frost_frame)]:
        frames = [fn("idle", i) for i in range(4)] + [fn("walk", i) for i in range(4)] + [fn("attack", i) for i in range(3)]
        make_sheet(frames).save(SHEETS / f"hero_{name}_sheet.png")
    print(f"Generated 3 hero animated sheets -> {SHEETS}")
    gen_enemy_sheets()
    gen_boss_sheets()
    gen_richer_tiles()
    apply_dark_fantasy_contrast()
    gen_store_app_icon(portraits)
    build_preview(portraits, medallions)
    print("ALL V2.5 GRAPHICS GENERATED!")

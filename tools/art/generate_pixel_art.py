"""Generate cohesive high-contrast 16x16 Pixel Art sprites, dungeon tiles, skill icons, and Android app icon."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).parent.parent.parent
SPRITES = ROOT / "assets" / "sprites"
ICONS = ROOT / "assets" / "icons"
SPRITES.mkdir(parents=True, exist_ok=True)
ICONS.mkdir(parents=True, exist_ok=True)

OUTLINE = (15, 14, 23, 255)
TRANSP = (0, 0, 0, 0)


def make_grid(rows, palette):
    h = len(rows)
    w = len(rows[0])
    img = Image.new("RGBA", (w, h), TRANSP)
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in palette:
                px[x, y] = palette[ch]
    return img


def save_sprite(name, rows, palette):
    img = make_grid(rows, palette)
    img.save(SPRITES / f"{name}.png")


def add_outline(img):
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                        dst[x, y] = OUTLINE
                        break
    return out


def gen_characters():
    # Runebreaker (hooded purple/teal mage with glowing staff)
    rb = [
        "......oooo......",
        ".....oMMMMo.....",
        "....oMMmmMMo....",
        "....oMDDDDMo..G.",
        "....oMDKKDMo.GgG",
        ".....oMeeMo..oG.",
        "...ooTTTTTTo.o..",
        "..oTTMMTTMMTo...",
        "..oTMMMTTMMMo...",
        "...oMMMMMMMMo...",
        "...oMMmTTmMMo...",
        "....oMMMMMMo.o..",
        "....oDD..DDo.o..",
        "....oDD..DDo....",
        "...ooDD..DDoo...",
        "................",
    ]
    save_sprite("player_runebreaker", rb, {
        "o": OUTLINE, "M": (86, 62, 138, 255), "m": (122, 92, 178, 255),
        "D": (46, 34, 78, 255), "K": (18, 14, 28, 255), "e": (255, 224, 102, 255),
        "T": (76, 224, 210, 255), "G": (255, 210, 108, 255), "g": (255, 248, 200, 255),
    })

    # Iron Paladin (gold/steel knight with sword & shield)
    ip = [
        ".....oooooo.....",
        "....oGGGGGGoo...",
        "...oGSSSSSSGo...",
        "...oSSKKKKSSo...",
        "...oSSeeeeSSo.s.",
        "....oSSSSSSo..s.",
        "..ooGGSSSSGGo.s.",
        ".oBGGSSSSSSGooG.",
        ".oBGGSSSSSSG.o..",
        ".oBGGSSGGSSG.o..",
        "..ooGSSSSSSGo...",
        "...oSSGGGGSSo...",
        "...oSSo..oSSo...",
        "...oSSo..oSSo...",
        "..ooSSo..oSSoo..",
        "................",
    ]
    save_sprite("player_iron_paladin", ip, {
        "o": OUTLINE, "G": (222, 180, 74, 255), "S": (176, 192, 214, 255),
        "K": (28, 32, 46, 255), "e": (108, 228, 255, 255), "B": (68, 126, 218, 255),
        "s": (235, 245, 255, 255),
    })

    # Frost Stalker (cyan hooded assassin with twin blades)
    fs = [
        "......oooo......",
        ".....oCCCCo.....",
        "....oCCccCCo....",
        "....oCDKKDCo....",
        "....oCeeeeCo....",
        ".....oCCCCo.....",
        ".b..ooBBBBoo..b.",
        "..boBBCCCCBBo.b.",
        "...oBBCCBBCCob..",
        "...oBBBBBBBBo...",
        "....oBBCCBBoo...",
        "....oBBBBBBBo...",
        "....oDD..DDo....",
        "....oDD..DDo....",
        "...ooDD..DDoo...",
        "................",
    ]
    save_sprite("player_frost_stalker", fs, {
        "o": OUTLINE, "C": (118, 206, 255, 255), "c": (184, 238, 255, 255),
        "D": (34, 52, 86, 255), "K": (16, 22, 38, 255), "e": (255, 255, 255, 255),
        "B": (58, 108, 178, 255), "b": (176, 242, 255, 255),
    })


def gen_enemies():
    # Goblin Swarmer
    gob = [
        "................",
        "..o..........o..",
        ".oGo..oooo..oGo.",
        "..oGooGGGGooGo..",
        "...oGGGGGGGGo...",
        "...oGeKGGKeGo...",
        "...oGGGddGGGo...",
        "....oGGGGGGoo...",
        "...oBBRRRRBBos..",
        "..oGGGRRRRGGG...",
        "...oGGGGGGGGo...",
        "....oGG..GGo....",
        "....oGG..GGo....",
        "...ooGG..GGoo...",
        "................",
        "................",
    ]
    save_sprite("enemy_goblin", gob, {
        "o": OUTLINE, "G": (122, 184, 73, 255), "d": (74, 122, 42, 255),
        "K": (18, 14, 18, 255), "e": (255, 72, 72, 255), "B": (108, 72, 46, 255),
        "R": (168, 86, 52, 255), "s": (196, 204, 214, 255),
    })

    # Bone Sniper (skeleton archer)
    sn = [
        ".....oooooo.....",
        "....oBBBBBBoo...",
        "...oBBBBBBBBBo..",
        "...oBKKBBKKBo...",
        "...oBReBBBeRo.w.",
        "....oBBBBBBBo..w",
        ".....oBKKBBo...w",
        "...ooBBBBBBoo..w",
        "..oBBoBBBBooB..w",
        "...oo.oBBo..o.w.",
        "......oBBo......",
        ".....oB..Bo.....",
        ".....oB..Bo.....",
        "....ooB..Boo....",
        "................",
        "................",
    ]
    save_sprite("enemy_sniper", sn, {
        "o": OUTLINE, "B": (229, 220, 197, 255), "K": (28, 24, 30, 255),
        "R": (255, 58, 92, 255), "e": (255, 168, 178, 255), "w": (168, 114, 68, 255),
    })

    # Blight Bomber (purple + glowing orange core)
    bm = [
        ".......gg.......",
        "......gGGg......",
        ".....oooooo.....",
        "...ooPPPPPPoo...",
        "..oPPPPPPPPPPo..",
        "..oPPooPPooPPo..",
        "..oPPGGGGGGPPo..",
        ".oPPGGggGGggPPo.",
        ".oPPGGGGGGGGPPo.",
        "..oPPPoPPoPPPo..",
        "..oPPPPPPPPPPo..",
        "...oPPP..PPPo...",
        "...oPPP..PPPo...",
        "..ooPPP..PPPoo..",
        "................",
        "................",
    ]
    save_sprite("enemy_bomber", bm, {
        "o": OUTLINE, "P": (122, 63, 160, 255), "G": (255, 136, 38, 255),
        "g": (255, 228, 128, 255),
    })

    # Ironbound Shielder (16x22)
    sh = Image.new("RGBA", (16, 22), TRANSP)
    d = ImageDraw.Draw(sh)
    d.rectangle([4, 2, 11, 8], fill=(159, 176, 196, 255))
    d.rectangle([5, 5, 10, 6], fill=(24, 28, 40, 255))
    d.rectangle([6, 5, 6, 6], fill=(255, 86, 86, 255))
    d.rectangle([9, 5, 9, 6], fill=(255, 86, 86, 255))
    d.rectangle([3, 9, 12, 16], fill=(122, 138, 162, 255))
    d.rectangle([1, 9, 7, 18], fill=(214, 155, 78, 255))  # bronze shield
    d.rectangle([2, 10, 6, 17], fill=(172, 124, 62, 255))
    d.rectangle([4, 16, 6, 20], fill=(96, 112, 132, 255))
    d.rectangle([9, 16, 11, 20], fill=(96, 112, 132, 255))
    add_outline(sh).save(SPRITES / "enemy_shielder.png")

    # Hex Weaver (16x22 purple mage)
    hw = Image.new("RGBA", (16, 22), TRANSP)
    d = ImageDraw.Draw(hw)
    d.polygon([(8, 1), (3, 7), (13, 7)], fill=(156, 52, 212, 255))
    d.rectangle([5, 7, 10, 10], fill=(32, 16, 44, 255))
    d.point([(6, 8), (9, 8)], fill=(255, 148, 255, 255))
    d.polygon([(8, 10), (3, 20), (13, 20)], fill=(128, 42, 178, 255))
    d.rectangle([7, 11, 8, 19], fill=(232, 142, 255, 255))
    d.ellipse([12, 3, 15, 6], fill=(255, 116, 240, 255))
    add_outline(hw).save(SPRITES / "enemy_hex_weaver.png")

    # Boss Iron Warden (32x32)
    bw = Image.new("RGBA", (32, 32), TRANSP)
    d = ImageDraw.Draw(bw)
    d.rectangle([10, 4, 21, 12], fill=(196, 69, 91, 255))
    d.rectangle([12, 7, 19, 9], fill=(24, 16, 22, 255))
    d.rectangle([13, 7, 14, 9], fill=(255, 212, 71, 255))
    d.rectangle([17, 7, 18, 9], fill=(255, 212, 71, 255))
    d.rectangle([6, 12, 25, 24], fill=(142, 54, 72, 255))
    d.rectangle([9, 13, 22, 18], fill=(214, 168, 72, 255))  # chest trim
    d.rectangle([2, 10, 7, 22], fill=(128, 142, 164, 255))  # mace shaft/head
    d.rectangle([1, 6, 8, 11], fill=(255, 196, 68, 255))
    d.rectangle([25, 12, 30, 22], fill=(128, 142, 164, 255))
    d.rectangle([9, 24, 14, 30], fill=(98, 42, 54, 255))
    d.rectangle([17, 24, 22, 30], fill=(98, 42, 54, 255))
    add_outline(bw).save(SPRITES / "boss_iron_warden.png")

    # Boss Archlich Malakor (32x44)
    ba = Image.new("RGBA", (32, 44), TRANSP)
    d = ImageDraw.Draw(ba)
    # Crown
    d.polygon([(11, 8), (12, 3), (15, 7), (16, 2), (17, 7), (20, 3), (21, 8)], fill=(255, 212, 74, 255))
    # Skull & eyes
    d.rectangle([11, 8, 20, 16], fill=(228, 228, 242, 255))
    d.rectangle([12, 11, 14, 13], fill=(54, 242, 255, 255))
    d.rectangle([17, 11, 19, 13], fill=(54, 242, 255, 255))
    # Robe
    d.polygon([(10, 16), (21, 16), (26, 40), (6, 40)], fill=(64, 42, 118, 255))
    d.polygon([(13, 17), (18, 17), (19, 39), (12, 39)], fill=(60, 216, 234, 255))
    # Staff
    d.rectangle([26, 12, 28, 38], fill=(168, 128, 68, 255))
    d.ellipse([24, 6, 30, 12], fill=(116, 248, 255, 255))
    add_outline(ba).save(SPRITES / "boss_archlich.png")


def gen_tiles_and_icons():
    # 3 dark slate dungeon floor tiles (16x16)
    base = (28, 26, 40, 255)
    mortar = (18, 16, 26, 255)
    hi = (40, 38, 56, 255)
    crack = (22, 20, 32, 255)
    for idx in range(3):
        im = Image.new("RGBA", (16, 16), base)
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, 15, 15], outline=mortar)
        d.line([1, 1, 14, 1], fill=hi)
        d.line([1, 1, 1, 14], fill=hi)
        if idx == 1:
            d.line([4, 5, 8, 9, 11, 8], fill=crack)
        elif idx == 2:
            d.line([10, 3, 7, 7, 9, 12], fill=crack)
            d.point([(3, 12), (4, 12)], fill=hi)
        im.save(SPRITES / f"tile_floor_{idx}.png")

    # Torch (16x16)
    t = Image.new("RGBA", (16, 16), TRANSP)
    d = ImageDraw.Draw(t)
    d.rectangle([7, 8, 8, 14], fill=(122, 86, 52, 255))
    d.polygon([(8, 2), (4, 8), (12, 8)], fill=(255, 126, 34, 255))
    d.polygon([(8, 4), (6, 8), (10, 8)], fill=(255, 224, 96, 255))
    add_outline(t).save(SPRITES / "torch.png")

    # 12 unique class-pure 16x16 skill icons (v2.0)
    def icon_canvas():
        return Image.new("RGBA", (16, 16), TRANSP)

    # --- RUNEBREAKER (Mage — 100% magic, NO hammer) ---
    # 1. Arcane Ward (hexagonal cyan rune barrier)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(8, 1), (14, 4), (14, 11), (8, 14), (2, 11), (2, 4)], fill=(28, 128, 152, 255))
    d.polygon([(8, 3), (12, 5), (12, 10), (8, 12), (4, 10), (4, 5)], fill=(76, 224, 210, 255))
    d.polygon([(8, 5), (10, 7), (8, 10), (6, 7)], fill=(230, 255, 255, 255))
    add_outline(im).save(SPRITES / "skill_arcane_ward.png")

    # 2. Cinder Meteor (blazing orange meteor)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(12, 1), (14, 4), (9, 10), (5, 6)], fill=(255, 98, 34, 255))
    d.ellipse([2, 6, 10, 14], fill=(232, 74, 24, 255))
    d.ellipse([4, 8, 8, 12], fill=(255, 228, 102, 255))
    add_outline(im).save(SPRITES / "skill_cinder_meteor.png")

    # 3. Arc Tempest (electric chain lightning)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(9, 1), (3, 8), (8, 8), (6, 15), (13, 6), (8, 6)], fill=(72, 184, 255, 255))
    d.line([(9, 2), (5, 8), (9, 7), (7, 13)], fill=(240, 252, 255, 255))
    add_outline(im).save(SPRITES / "skill_arc_tempest.png")

    # 4. Rune Shatter (piercing cyan-gold arcane beam)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.rectangle([1, 6, 14, 9], fill=(76, 224, 210, 255))
    d.rectangle([1, 7, 14, 8], fill=(255, 248, 200, 255))
    d.polygon([(10, 2), (14, 7), (10, 13), (8, 7)], fill=(255, 210, 108, 255))
    d.line([(9, 7), (13, 7)], fill=(255, 255, 255, 255))
    add_outline(im).save(SPRITES / "skill_rune_shatter.png")

    # --- IRON PALADIN (Knight — weapons & holy light) ---
    # 5. Aegis Bash (royal blue shield charge)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(8, 1), (14, 3), (13, 10), (8, 15), (3, 10), (2, 3)], fill=(54, 112, 218, 255))
    d.polygon([(8, 3), (12, 4), (11, 9), (8, 13), (5, 9), (4, 4)], fill=(142, 208, 255, 255))
    d.line([(8, 4), (8, 11)], fill=(255, 214, 92, 255))
    d.line([(5, 7), (11, 7)], fill=(255, 214, 92, 255))
    add_outline(im).save(SPRITES / "skill_aegis_bash.png")
    add_outline(im).save(SPRITES / "skill_aegis_ward.png")  # legacy fallback

    # 6. Titan Breaker (golden warhammer smash)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 13, 6], fill=(242, 184, 76, 255))
    d.rectangle([3, 3, 12, 4], fill=(255, 240, 178, 255))
    d.rectangle([6, 6, 9, 14], fill=(168, 112, 58, 255))
    add_outline(im).save(SPRITES / "skill_titan_breaker.png")

    # 7. Consecrated Slam (holy shockwave pillar)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.rectangle([6, 1, 9, 11], fill=(255, 232, 128, 255))
    d.rectangle([7, 1, 8, 11], fill=(255, 255, 240, 255))
    d.ellipse([1, 9, 14, 14], fill=(245, 192, 58, 255))
    d.ellipse([4, 10, 11, 13], fill=(255, 250, 210, 255))
    add_outline(im).save(SPRITES / "skill_consecrated_slam.png")

    # 8. Oath of Valor (winged golden halo/heart)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.ellipse([5, 1, 10, 4], outline=(255, 234, 130, 255))
    d.polygon([(8, 6), (12, 7), (14, 5), (12, 11), (8, 14), (4, 11), (2, 5), (4, 7)], fill=(255, 218, 102, 255))
    d.polygon([(8, 7), (10, 9), (8, 12), (6, 9)], fill=(255, 255, 245, 255))
    add_outline(im).save(SPRITES / "skill_oath_of_valor.png")

    # --- FROST STALKER (Assassin — twin blades & ice) ---
    # 9. Frost Nova (radial ice crystal burst)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.line([(8, 1), (8, 14)], fill=(124, 224, 255, 255), width=2)
    d.line([(1, 8), (14, 8)], fill=(124, 224, 255, 255), width=2)
    d.line([(3, 3), (12, 12)], fill=(184, 244, 255, 255))
    d.line([(12, 3), (3, 12)], fill=(184, 244, 255, 255))
    d.ellipse([6, 6, 9, 9], fill=(255, 255, 255, 255))
    add_outline(im).save(SPRITES / "skill_frost_nova.png")

    # 10. Glacial Shuriken (3 flying ice daggers)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(13, 2), (6, 4), (4, 7), (8, 6)], fill=(108, 214, 255, 255))
    d.polygon([(14, 7), (6, 7), (3, 9), (7, 10)], fill=(224, 252, 255, 255))
    d.polygon([(13, 12), (6, 10), (4, 13), (8, 14)], fill=(92, 188, 255, 255))
    add_outline(im).save(SPRITES / "skill_glacial_shuriken.png")

    # 11. Shadow Blink (dashing violet-ice silhouette)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.polygon([(1, 12), (5, 4), (8, 4), (4, 12)], fill=(138, 102, 232, 255))
    d.polygon([(6, 13), (10, 3), (14, 3), (10, 13)], fill=(118, 222, 255, 255))
    d.line([(11, 5), (13, 5)], fill=(255, 255, 255, 255))
    add_outline(im).save(SPRITES / "skill_shadow_blink.png")

    # 12. Blizzard Flurry (swirling twin frost blades)
    im = icon_canvas(); d = ImageDraw.Draw(im)
    d.arc([1, 1, 14, 14], 0, 290, fill=(118, 214, 255, 255), width=2)
    d.arc([3, 3, 12, 12], 140, 35, fill=(235, 252, 255, 255), width=2)
    d.line([(4, 12), (12, 4)], fill=(184, 244, 255, 255))
    d.line([(4, 4), (12, 12)], fill=(255, 255, 255, 255))
    add_outline(im).save(SPRITES / "skill_blizzard_flurry.png")

    # Android App Icons (192x192 & 432x432)
    icon_base = Image.new("RGBA", (64, 64), (16, 14, 26, 255))
    di = ImageDraw.Draw(icon_base)
    di.ellipse([6, 6, 58, 58], outline=(255, 212, 74, 255), width=3)
    di.ellipse([12, 12, 52, 52], outline=(76, 224, 210, 255), width=2)
    # Center glowing rune diamond
    di.polygon([(32, 16), (46, 32), (32, 48), (18, 32)], fill=(76, 224, 210, 255))
    di.polygon([(32, 23), (39, 32), (32, 41), (25, 32)], fill=(255, 240, 172, 255))
    icon_base.resize((192, 192), Image.Resampling.NEAREST).save(ICONS / "app_icon_192.png")
    icon_base.resize((432, 432), Image.Resampling.NEAREST).save(ICONS / "app_icon_432.png")


if __name__ == "__main__":
    gen_characters()
    gen_enemies()
    gen_tiles_and_icons()
    print(f"Generated sprites in {SPRITES} and icons in {ICONS}")

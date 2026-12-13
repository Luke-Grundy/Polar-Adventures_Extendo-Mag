import sys
from lib import *

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/art/out"


def research_station():
    cv = Canvas()
    sky(cv, [(0, "slate"), (120, "frost"), (230, "powder"), (290, "rime")])
    clouds(cv, 70, 6, seed=11, c1="rime", c2="powder", c3="frost")
    far = dict(lit="powder", hi="rime", shade="frost", deep="frost", rock_lit="frost", rock="frost", rock_dark="frost")
    mountains(cv, 300, [(90, 70, 120), (230, 50, 90), (520, 85, 140), (620, 55, 80)], seed=3, far=True, palette=far)
    snow_ground(cv, 296, seed=4)
    G = 318  # ground line under the station
    # cast shadow (light from upper left -> shadow to the right)
    for y in range(G - 2, G + 14):
        for x in range(140, 560):
            if cv.get(x, y) in (P["rime"], P["white"]) and dith(0.7, x, y):
                cv.set(x, y, "powder")
    # back tower
    block(cv, 470, 150, 70, 168, dx=14, dy=8, seed=5)
    # long low wing left
    block(cv, 120, 218, 150, 100, dx=14, dy=8, seed=6)
    # main core
    block(cv, 250, 170, 130, 148, dx=16, dy=10, seed=7)
    # cantilevered upper volume (overhang to the left)
    cv.rect(206, 160, 380, 168, "char")  # shadow gap under cantilever
    block(cv, 200, 112, 186, 50, dx=16, dy=10, seed=8)
    window_band(cv, 214, 128, 150, 18, lit=True, mullion=10)
    # right annex with window grid
    block(cv, 380, 228, 100, 90, dx=14, dy=8, seed=9)
    window_band(cv, 392, 244, 76, 14, lit=False)
    window_band(cv, 392, 268, 76, 14, lit=True)
    # door + lit entrance
    cv.rect(296, 262, 330, 317, "char")
    cv.rect(299, 265, 327, 317, "lamp")
    cv.rect(312, 265, 313, 317, "char")
    cv.rect(299, 307, 327, 317, "glow")
    light_spill(cv, 284, 344, 318, 340)
    # livery panel (station colour), slits, vents
    cv.rect(146, 238, 168, 270, "ember")
    cv.rect(150, 244, 164, 248, "bone")
    for wx in range(186, 262, 14):
        window(cv, wx, 250, 6, 10, lit=(wx // 14) % 3 != 0)
    for vy in (196, 216, 236):
        cv.rect(484, vy, 526, vy + 3, "char")
    # masts
    mast(cv, 300, 52, 102)
    mast(cv, 316, 70, 102)
    mast(cv, 520, 112, 142)
    dish(cv, 432, 220, 9)
    # snow drifts banked against the walls
    drift(cv, 140, G, 40, 16)
    drift(cv, 365, G, 30, 10)
    drift(cv, 560, G, 50, 14)
    sastrugi(cv, 330, 400, 30)
    # crew + marker poles for scale
    crew(cv, 250, 372)
    shadow_ellipse(cv, 256, 372, 16, 3)
    pole(cv, 100, 360, 30)
    pole(cv, 590, 352, 30)
    cv.save(f"{OUT}/research_station.png")


def dome_habitat():
    cv = Canvas()
    sky(cv, [(0, "void"), (90, "abyss"), (200, "storm"), (270, "dusk")])
    stars(cv, 260, 230, seed=21)
    aurora(cv, 0, 420, 20, 150, seed=4, amp=30)
    far = dict(lit="dusk", hi="slate", shade="storm", deep="storm", rock_lit="dusk", rock="storm", rock_dark="storm")
    mountains(cv, 270, [(520, 60, 120), (620, 40, 70), (60, 30, 90)], seed=8, far=True, palette=far)
    snow_ground(cv, 262, seed=6, cols=("frost", "glacier", "dusk"), drift_amp=4)
    # snow ridge the dome is dug into (night palette)
    ridge_pal = dict(lit="powder", hi="rime", shade="glacier", deep="dusk", rock_lit="powder", rock="glacier", rock_dark="dusk")
    mountains(cv, 300, [(120, 120, 230), (430, 95, 200)], seed=12, snowline=-1, palette=ridge_pal)
    snow_ground(cv, 300, seed=9, cols=("frost", "glacier", "dusk"), drift_amp=3)
    # cut into the ridge
    cv.ellipse([200, 196, 400, 320], "dusk")
    geodesic(cv, 300, 286, 86, 78)
    # snow piled at dome base
    drift(cv, 225, 300, 46, 26, lit="powder", shade="frost", top="rime")
    drift(cv, 380, 300, 40, 20, lit="frost", shade="glacier", top="powder")
    # airlock tunnel
    cv.rect(278, 268, 322, 300, "basalt")
    cv.ellipse([276, 258, 324, 280], "cement")
    cv.rect(286, 274, 314, 300, "lamp")
    cv.rect(286, 292, 314, 300, "glow")
    cv.rect(299, 274, 300, 300, "char")
    light_spill(cv, 270, 330, 300, 360)
    for y in range(300, 362):
        for x in range(262, 338):
            if cv.get(x, y) in (P["frost"], P["glacier"]) and dith(0.35 * (1 - (y - 300) / 62), x, y):
                cv.set(x, y, "lamp")
    # cylindrical habitat on legs (annex)
    cylinder_hab(cv, 470, 330, 46, 70)
    mast(cv, 456, 210, 330)
    cv.line([(456, 214), (430, 330)], "cement")
    cv.line([(456, 214), (482, 262)], "cement")
    # beacon on dome
    cv.rect(299, 200, 301, 208, "bone")
    cv.rect(298, 197, 302, 200, "ember")
    # guide-line poles with red lights leading down
    for i, (px, py) in enumerate(((300, 340), (292, 356), (284, 374), (276, 392))):
        cv.set(px, py, "ember"); cv.set(px + 1, py, "ember"); cv.set(px, py - 1, "signal")
    crew(cv, 180, 376, parka="signal")
    cv.save(f"{OUT}/dome_habitat.png")


def fuel_depot():
    cv = Canvas()
    sky(cv, [(0, "frost"), (140, "powder"), (260, "rime")])
    far = dict(lit="powder", hi="rime", shade="powder", deep="powder", rock_lit="powder", rock="powder", rock_dark="powder")
    mountains(cv, 280, [(560, 70, 110)], seed=5, far=True, palette=far)
    sun_disc(cv, 70, 210, 9)
    snow_ground(cv, 276, seed=13)
    fog(cv, 120, 290, 0.6, "rime")
    # drum-dome depot building (low cylinder, shallow dome roof, vertical ribbing)
    x0, x1, top, base = 220, 440, 214, 300
    for x in range(x0, x1):
        u = (x - x0) / (x1 - x0)
        c = "bone" if u < 0.3 else ("ash" if u < 0.75 else "cement")
        cv.line([(x, top + 18), (x, base)], c)
        if x % 6 == 0:
            cv.line([(x, top + 22), (x, base)], "cement" if u < 0.75 else "basalt")
    cv.ellipse([x0 - 6, top - 22, x1 + 6, top + 30], "rime")
    cv.ellipse([x0 - 6, top - 22, x1 - 60, top + 14], "white")
    cv.rect(x0 - 6, top + 14, x1 + 6, top + 22, "ash")
    cv.rect(x0 - 6, top + 14, x1 + 6, top + 15, "bone")
    cv.rect(x0 - 6, top + 22, x1 + 6, top + 23, "basalt")
    # faded livery band and stencil
    for x in range(x0, x1):
        for y in range(top + 40, top + 46):
            if dith(0.55, x, y):
                cv.set(x, y, "ember")
    cv.rect(316, 262, 344, 300, "char")
    cv.rect(319, 265, 341, 300, "abyss")
    cv.rect(306, 290, 354, 300, "cement")  # steps
    cv.rect(306, 290, 354, 291, "bone")
    window(cv, 270, 258, 8, 6, lit=False)
    window(cv, 380, 258, 8, 6, lit=True)
    # fuel tank farm
    tank(cv, 470, 312, 110, 28)
    tank(cv, 480, 280, 90, 24, livery="signal")
    cv.rect(474, 286, 478, 300, "basalt"); cv.rect(566, 286, 570, 300, "basalt")
    # pipe from tanks to drum
    cv.rect(440, 296, 470, 299, "basalt")
    cv.rect(440, 296, 470, 296, "ash")
    # old equipment: abandoned sled and half-buried drum barrels
    for bx in (120, 136, 152):
        cv.rect(bx, 300, bx + 12, 318, "ember" if bx != 136 else "cement")
        cv.rect(bx, 300, bx + 12, 302, "white")
        cv.line([(bx, 309), (bx + 12, 309)], "basalt")
    drift(cv, 140, 320, 40, 12)
    cv.rect(60, 330, 110, 336, "shale")
    cv.line([(56, 338), (114, 338)], "basalt", 2)
    cv.line([(56, 338), (52, 332)], "basalt", 2)
    # odd tracks in the snow (crossing the scene)
    for i in range(0, 640, 14):
        y = 360 + int(10 * math.sin(i * 0.012))
        cv.rect(i, y, i + 6, y + 2, "frost")
        cv.rect(i + 4, y + 10, i + 10, y + 12, "frost")
    # marker poles, frosted
    for px in (196, 460, 600):
        pole(cv, px, 318 if px != 600 else 330, 34)
    drift(cv, 230, 302, 30, 10)
    drift(cv, 420, 302, 36, 12)
    sastrugi(cv, 320, 400, 26, seed=8)
    crew(cv, 390, 384)
    fog(cv, 0, 120, 0.25, "rime", top_fade=False)
    cv.save(f"{OUT}/fuel_depot.png")


def frozen_lake():
    cv = Canvas()
    sky(cv, [(0, "void"), (110, "abyss"), (190, "storm"), (226, "dusk")])
    stars(cv, 300, 220, seed=31)
    aurora(cv, 160, 520, 10, 205, seed=9, amp=40)
    far = dict(lit="dusk", hi="slate", shade="storm", deep="storm", rock_lit="dusk", rock="storm", rock_dark="storm")
    mountains(cv, 228, [(80, 50, 110), (600, 60, 120)], seed=2, far=True, palette=far)
    night_mtn = dict(lit="powder", hi="rime", shade="glacier", deep="dusk", rock_lit="dusk", rock="storm", rock_dark="abyss")
    mountains(cv, 230, [(330, 120, 170), (210, 70, 110), (460, 80, 120)], seed=17, snowline=0.25, palette=night_mtn)
    # shoreline strip
    cv.rect(0, 228, 639, 231, "glacier")
    cv.line([(0, 228), (639, 228)], "powder")
    reflect(cv, 232, 120, tint=("abyss", "storm", "glacier", "melt"))
    # ice sheet surface texture over the reflection
    for y in range(232, 400):
        for x in range(cv.w):
            if (y > 330) and dith((y - 330) / 70 * 0.7, x, y):
                cv.set(x, y, "storm" if (x + y) % 7 else "glacier")
    crack(cv, 40, 300, 220, 1, col="abyss", hi="melt")
    crack(cv, 300, 350, 300, 2, col="abyss", hi="melt")
    crack(cv, 420, 270, 160, 3, col="abyss", hi="melt")
    # snow-dusted foreground bank
    for x in range(cv.w):
        top = 372 + int(6 * math.sin(x * 0.02)) + int(3 * math.sin(x * 0.11))
        for y in range(top, 400):
            cv.set(x, y, "white" if y == top else ("powder" if (y - top) < 4 else "frost"))
    # aurora light glinting on ice
    for x in range(200, 480):
        for y in range(240, 330):
            if dith(0.08 * (1 - abs(x - 340) / 140), x, y) and cv.get(x, y) in (P["storm"], P["abyss"]):
                cv.set(x, y, "deepgreen")
    bear(cv, 420, 318)
    for y in range(319, 324):
        for x in range(420, 520):
            if dith(0.5, x, y):
                cv.set(x, y, "abyss")
    crew(cv, 140, 384, parka="signal")
    cv.save(f"{OUT}/frozen_lake.png")


def landing_site():
    cv = Canvas()
    sky(cv, [(0, "frost"), (120, "powder"), (200, "rime"), (232, "light")])
    clouds(cv, 120, 5, seed=41, c1="light", c2="rime", c3="powder", wmin=60, wmax=160)
    sun_disc(cv, 470, 226, 11)
    # flat sea ice with pressure ridges
    snow_ground(cv, 240, seed=15, drift_amp=1)
    for x in range(cv.w):  # low sun glare band
        for y in range(240, 262):
            if dith(0.5 * (1 - abs(x - 470) / 300) * (1 - (y - 240) / 22), x, y):
                cv.set(x, y, "light")
    ice_pal = dict(lit="white", hi="white", shade="melt", deep="berg", rock_lit="rime", rock="melt", rock_dark="berg")
    mountains(cv, 250, [(60, 16, 40), (110, 22, 50), (160, 12, 30), (560, 18, 44), (610, 26, 40)], seed=19, snowline=-1, palette=ice_pal)
    # landing pad: square of orange poles + flags, in perspective
    pad = [(190, 290), (450, 290), (520, 360), (120, 360)]
    for (ax, ay), (bx, by) in zip(pad, pad[1:] + pad[:1]):
        n = 8
        for i in range(n):
            t = i / n
            px, py = int(ax + (bx - ax) * t), int(ay + (by - ay) * t)
            hh = 10 + int((py - 290) / 70 * 10)
            pole(cv, px, py, hh, flag=(i == 0), col="signal")
    # pad centre: H marker in dug-out lines
    cx, cy = 320, 324
    for y in range(cy - 12, cy + 13):
        for x in range(cx - 40, cx + 41):
            e = ((x - cx) / 40) ** 2 + ((y - cy) / 12) ** 2
            if 0.82 < e <= 1:
                cv.set(x, y, "ember")
    cv.rect(cx - 14, cy - 6, cx - 10, cy + 6, "ember")
    cv.rect(cx + 10, cy - 6, cx + 14, cy + 6, "ember")
    cv.rect(cx - 10, cy - 1, cx + 10, cy + 1, "ember")
    # north pole marker: striped pole with globe
    for i, y in enumerate(range(196, 300)):
        c = "ember" if (i // 8) % 2 == 0 else "white"
        cv.rect(560, y, 563, y, c)
    cv.ellipse([553, 184, 570, 200], "melt")
    cv.ellipse([555, 186, 564, 195], "glint")
    shadow_ellipse(cv, 590, 300, 30, 2, col="frost")
    # supply crates (food water fuel oxygen equipment) dropped beside the pad
    for i, col in enumerate(("lamp", "rover", "ember", "white", "cement")):
        crate(cv, 54 + i * 26 - (i % 2) * 4, 330 + (i % 2) * 6, col)
    # rover arriving with tracks
    rover(cv, 380, 396)
    for x in range(590, 640, 6):
        cv.rect(x, 392, x + 3, 395, "powder")
    crew(cv, 230, 394)
    shadow_ellipse(cv, 244, 394, 16, 3)
    sastrugi(cv, 260, 400, 30, seed=9)
    cv.save(f"{OUT}/landing_site.png")


if __name__ == "__main__":
    import os
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[2:] or ["research_station"]:
        globals()[name]()

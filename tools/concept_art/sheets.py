import sys
from lib import *
from PIL import ImageFont
OUT = sys.argv[1]

def palette_sheet():
    ramps = []
    for n, hx, ramp, use in PALETTE:
        if not ramps or ramps[-1][0] != ramp:
            ramps.append((ramp, []))
        ramps[-1][1].append((n, hx))
    cv = Canvas(640, 400, "void")
    f = ImageFont.load_default()
    y = 14
    for ramp, sw in ramps:
        cv.d.text((12, y + 8), ramp.upper(), fill=P["rime"], font=f)
        x = 96
        for n, hx in sw:
            cv.rect(x, y, x + 84, y + 26, n)
            fg = "void" if sum(P[n]) > 380 else "white"
            cv.d.text((x + 4, y + 3), n, fill=P[fg], font=f)
            cv.d.text((x + 4, y + 14), hx, fill=P[fg], font=f)
            x += 90
        y += 36
    cv.save(f"{OUT}/palette.png")

def density_sheet():
    cv = Canvas(640, 400)
    sky(cv, [(0, "slate"), (200, "frost"), (300, "powder")])
    snow_ground(cv, 330, seed=3, drift_amp=0)
    G = 352
    # 16px grid
    for x in range(0, 640, 16):
        for y in range(40, G, 2):
            cv.set(x, y, "frost")
    for y in range(G, 40, -16):
        for x in range(0, 640, 2):
            cv.set(x, y, "frost")
    f = ImageFont.load_default()
    # crew 76px
    crew(cv, 60, G)
    cv.d.text((30, G + 8), "crew 76px", fill=P["storm"], font=f)
    cv.d.text((30, G + 20), "= 1.8 m", fill=P["storm"], font=f)
    # door 96px in wall
    cv.rect(110, G - 140, 200, G, "ash")
    cv.rect(110, G - 140, 200, G - 138, "white")
    cv.rect(132, G - 96, 172, G, "char"); cv.rect(135, G - 93, 169, G, "lamp")
    cv.rect(110, G - 112, 200, G - 112, "cement")
    cv.d.text((112, G + 8), "door 96px", fill=P["storm"], font=f)
    cv.d.text((112, G + 20), "storey 112px", fill=P["storm"], font=f)
    # crate
    crate(cv, 214, G, "signal", 34, 26)
    cv.d.text((210, G + 8), "crate 34px", fill=P["storm"], font=f)
    # rover
    rover(cv, 270, G)
    cv.d.text((330, G + 8), "rover 210px (about 5 m)", fill=P["storm"], font=f)
    # bear
    bear(cv, 520, G)
    cv.d.text((530, G + 8), "bear ~100px", fill=P["storm"], font=f)
    # top note: world-map scale inset
    cv.rect(380, 30, 630, 120, "storm")
    cv.d.text((388, 36), "TRAIL / PLANET MAP SCALE", fill=P["rime"], font=f)
    # iso tile 32x16 with tiny rover icon 16px
    for i in range(3):
        for j in range(3):
            cx, cy = 440 + (i - j) * 16, 62 + (i + j) * 8
            cv.poly([(cx, cy), (cx + 16, cy + 8), (cx, cy + 16), (cx - 16, cy + 8)], "rime" if (i + j) % 2 else "powder")
    cv.rect(434, 80, 449, 87, "rover"); cv.rect(434, 86, 449, 88, "char")
    cv.d.text((488, 60), "iso tile 32x16", fill=P["rime"], font=f)
    cv.d.text((488, 74), "map icons 16px", fill=P["rime"], font=f)
    cv.d.text((488, 88), "landmarks 32-64px", fill=P["rime"], font=f)
    cv.save(f"{OUT}/density.png")

palette_sheet(); density_sheet()

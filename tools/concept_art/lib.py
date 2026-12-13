import math, random
from PIL import Image, ImageDraw
from pal import P, PALETTE

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dith(t, x, y):
    return t * 16 > BAYER[y % 4][x % 4] + 0.5


class Canvas:
    def __init__(self, w=640, h=400, bg="storm"):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w, h), P[bg])
        self.px = self.im.load()
        self.d = ImageDraw.Draw(self.im)

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = P[c] if isinstance(c, str) else c

    def get(self, x, y):
        return self.px[x, y]

    def rect(self, x0, y0, x1, y1, c):
        if x1 < x0 or y1 < y0:
            return
        self.d.rectangle([x0, y0, x1, y1], fill=P[c])

    def poly(self, pts, c):
        self.d.polygon(pts, fill=P[c])

    def line(self, pts, c, w=1):
        self.d.line(pts, fill=P[c], width=w)

    def ellipse(self, box, c):
        self.d.ellipse(box, fill=P[c])

    def save(self, path, scale=2):
        self.im.resize((self.w * scale, self.h * scale), Image.NEAREST).save(path)


# ---------- sky ----------

def sky(cv, stops, y0=0, y1=None):
    """stops: list of (y, colour) top to bottom; dithered between neighbours."""
    y1 = cv.h if y1 is None else y1
    for y in range(y0, y1):
        for i in range(len(stops) - 1):
            ya, ca = stops[i]
            yb, cb = stops[i + 1]
            if ya <= y < yb:
                t = (y - ya) / max(1, yb - ya)
                break
        else:
            ca = cb = stops[-1][1] if y >= stops[-1][0] else stops[0][1]
            t = 0
        for x in range(cv.w):
            cv.px[x, y] = P[cb] if dith(t, x, y) else P[ca]


def stars(cv, n, ymax, seed=1, cols=("white", "rime", "powder", "glint")):
    r = random.Random(seed)
    for _ in range(n):
        x, y = r.randrange(cv.w), r.randrange(ymax)
        c = r.choice(cols)
        cv.set(x, y, c)
        if r.random() < 0.06:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                cv.set(x + dx, y + dy, "powder")


def aurora(cv, x0, x1, ytop, ybot, seed=3, amp=40):
    r = random.Random(seed)
    ph = [r.uniform(0, 6.28) for _ in range(4)]
    ray = 0.0
    for x in range(x0, x1):
        u = (x - x0) / (x1 - x0)
        env = math.sin(u * math.pi) ** 0.8
        wave = math.sin(x * 0.018 + ph[0]) + 0.5 * math.sin(x * 0.047 + ph[1])
        inten = env * (0.6 + 0.3 * wave)
        if inten <= 0.08:
            continue
        ray = ray * 0.6 + r.uniform(-1, 1) * 0.4
        base = ybot + int(amp * 0.5 * math.sin(x * 0.012 + ph[3]))
        length = (base - ytop) * (0.35 + 0.65 * inten) * (0.8 + 0.35 * ray)
        top = int(base - length)
        for y in range(max(0, top), max(0, base)):
            v = (y - top) / max(1, base - top)  # 0 top .. 1 base
            k = inten * (0.15 + 0.85 * v ** 2.2)
            if v > 0.95:
                c = "mint" if inten > 0.5 else "aurora"
            elif k > 0.62:
                c = "mint"
            elif k > 0.36:
                c = "aurora"
            elif k > 0.16:
                c = "deepgreen"
            elif dith(k * 5, x, y):
                c = "deepgreen"
            else:
                continue
            cv.set(x, y, c)


def sun_disc(cv, cx, cy, r, halo=True):
    if halo:
        for rr, c in ((r * 3, "frost"), (r * 2, "powder"), (int(r * 1.4), "rime")):
            for y in range(cy - rr, cy + rr + 1):
                for x in range(cx - rr, cx + rr + 1):
                    dd = math.hypot(x - cx, y - cy)
                    if dd < rr and dith(1 - dd / rr + 0.2, x, y):
                        cv.set(x, y, c)
    cv.ellipse([cx - r, cy - r, cx + r, cy + r], "glow")
    cv.ellipse([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], "white")


def clouds(cv, y, n, seed=5, c1="rime", c2="powder", c3="frost", wmin=40, wmax=110):
    r = random.Random(seed)
    for _ in range(n):
        cx = r.randrange(cv.w)
        cy = y + r.randrange(-20, 20)
        w = r.randrange(wmin, wmax)
        hh = max(6, w // 6)
        for i in range(5):
            bx = cx + r.randrange(-w // 2, w // 2)
            bw = r.randrange(w // 4, w // 2)
            bh = r.randrange(hh // 2, hh)
            cv.ellipse([bx - bw, cy - bh, bx + bw, cy + bh // 2], c2)
            cv.ellipse([bx - bw + 3, cy - bh, bx + bw - 3, cy - bh // 3], c1)
        cv.rect(cx - w // 2 - 6, cy + hh // 2 - 1, cx + w // 2 + 6, cy + hh // 2, c3)


# ---------- terrain ----------

def ridge(w, peaks, seed, jag=6):
    r = random.Random(seed)
    hs = [0.0] * w
    for px, ph, pw in peaks:
        for x in range(w):
            t = 1 - abs(x - px) / pw
            if t > 0:
                hs[x] = max(hs[x], ph * (t ** 1.15))
    # jag noise via random walk smoothed
    n = 0.0
    out = []
    for x in range(w):
        n += r.uniform(-1.6, 1.6)
        n *= 0.9
        out.append(max(0, hs[x] + n * jag / 4 * (hs[x] > 2)))
    return out, peaks


def mountains(cv, base, peaks, seed=1, far=False, snowline=0.45, palette=None):
    hs, pk = ridge(cv.w, peaks, seed)
    r = random.Random(seed + 9)
    if palette is None:
        palette = dict(lit="rime", hi="white", shade="frost", deep="glacier",
                       rock_lit="flint", rock="shale", rock_dark="coal")
    for x in range(cv.w):
        hgt = hs[x]
        if hgt < 1:
            continue
        top = int(base - hgt)
        # nearest peak decides lit (left of peak) vs shadow (right of peak)
        best = min(pk, key=lambda p: abs(x - p[0]) / max(1, p[1]) if abs(x - p[0]) < p[2] else 1e9)
        lit = x < best[0]
        # facet streaks
        for y in range(top, base):
            gx = (x + (y - top) * (0.7 if lit else -0.7))
            streak = math.sin(gx * 0.21 + math.sin(y * 0.05) * 2 + seed) > 0.62
            depth = (y - top) / max(1, base - top)
            rel = (base - y) / max(1, best[1])  # 0 base .. 1 peak height
            if far:
                c = palette["lit"] if lit else palette["shade"]
                if y == top:
                    c = palette["hi"]
            else:
                snow = rel > snowline or (rel > snowline - 0.25 and dith((rel - snowline + 0.25) * 4, x, y // 2))
                if snow:
                    if lit:
                        c = palette["hi"] if depth < 0.08 or (streak and depth < 0.4) else palette["lit"]
                    else:
                        c = palette["deep"] if streak else palette["shade"]
                else:
                    c = palette["rock_lit"] if lit else (palette["rock_dark"] if streak else palette["rock"])
            cv.set(x, y, c)
    return hs


def snow_ground(cv, y0, seed=2, cols=("rime", "powder", "frost"), drift_amp=6):
    r = random.Random(seed)
    ph = r.uniform(0, 6)
    for x in range(cv.w):
        top = y0 + int(drift_amp * math.sin(x * 0.012 + ph) + drift_amp * 0.5 * math.sin(x * 0.041 + ph * 2))
        for y in range(top, cv.h):
            d = (y - top)
            band = math.sin(y * 0.31 + math.sin(x * 0.013 + ph) * 4)
            if d == 0:
                c = "white"
            elif band > 0.94 and dith(0.75, x, y):
                c = cols[1]
            elif band < -0.97 and d > 10 and math.sin(x * 0.05 + y) > 0.2:
                c = cols[1] if dith(0.5, x, y) else cols[0]
            else:
                c = cols[0]
            cv.set(x, y, c)


def drift(cv, cx, by, w, hgt, lit="rime", shade="powder", top="white"):
    for x in range(cx - w, cx + w):
        t = 1 - ((x - cx) / w) ** 2
        if t <= 0:
            continue
        hh = int(hgt * t)
        for y in range(by - hh, by + 1):
            c = lit if x < cx + w * 0.15 else shade
            if y == by - hh:
                c = top
            cv.set(x, y, c)


def sastrugi(cv, y0, y1, n, seed=4):
    r = random.Random(seed)
    for _ in range(n):
        x = r.randrange(cv.w)
        y = r.randrange(y0, y1)
        L = r.randrange(6, 26)
        for i in range(L):
            cv.set(x + i, y, "powder")
        for i in range(2, L - 2):
            cv.set(x + i, y - 1, "white")


# ---------- structures ----------

def block(cv, x, y, w, h, dx=10, dy=6, seed=0, front=("ash", "cement"), side=("basalt", "char"), snowcap=True, pattern=True):
    """Brutalist block in 3/4 view. (x,y) = top-left of front face. Light from upper left."""
    r = random.Random(seed)
    # side face (right), receding up-right
    cv.poly([(x + w, y), (x + w + dx, y - dy), (x + w + dx, y + h - dy), (x + w, y + h)], side[0])
    # top face
    cv.poly([(x, y), (x + dx, y - dy), (x + w + dx, y - dy), (x + w, y)], "white" if snowcap else front[0])
    if snowcap:
        cv.line([(x, y), (x + w, y)], "rime")
        # snow lip hanging over front edge
        for i in range(x, x + w + 1):
            if r.random() < 0.35:
                cv.set(i, y + 1, "rime")
    # front face
    cv.rect(x, y + 1, x + w - 1, y + h - 1, front[0])
    if pattern:
        pw, ph = 16, 12
        # formwork seams (dotted), a few stained panels, grime band near the base
        for by in range(y + 1 + ph, y + h - 1, ph):
            for bx in range(x, x + w, 2):
                cv.set(bx, by, front[1])
        for bx in range(x + pw, x + w - 1, pw):
            for by in range(y + 2, y + h - 1, 2):
                cv.set(bx, by, front[1])
        for by in range(y + 2, y + h - 1, ph):
            for bx in range(x, x + w - 1, pw):
                k = r.random()
                if k < 0.12:
                    cv.rect(bx + 1, by, min(bx + pw - 1, x + w - 1), min(by + ph - 2, y + h - 2), front[1])
                elif k > 0.95:
                    cv.rect(bx + 1, by, min(bx + pw - 1, x + w - 1), min(by + ph - 2, y + h - 2), "bone")
        for _ in range(w // 18):
            sx = r.randrange(x + 2, x + w - 2)
            sy = r.randrange(y + 4, y + h // 2)
            for yy in range(sy, min(y + h - 2, sy + r.randrange(10, 30))):
                if dith(0.6, sx, yy):
                    cv.set(sx, yy, front[1])
        gb = max(6, h // 6)
        for yy in range(y + h - gb, y + h - 1):
            t = (yy - (y + h - gb)) / gb
            for xx in range(x, x + w):
                if dith(t * 0.6, xx, yy):
                    cv.set(xx, yy, front[1])
        for by in range(y + 2, y + h - 1, ph):
            for bx in range(x + w + 2, x + w + dx, 5):
                yy = by - int((bx - x - w) * dy / dx)
                if r.random() < 0.15:
                    cv.rect(bx, yy, bx + 2, yy + ph - 2, side[1])
    # bottom edge shadow
    cv.line([(x, y + h - 1), (x + w - 1, y + h - 1)], "basalt")


def window_band(cv, x, y, w, h, lit=True, mullion=8):
    cv.rect(x, y, x + w - 1, y + h - 1, "char")
    cv.rect(x + 1, y + 1, x + w - 2, y + h - 2, "lamp" if lit else "abyss")
    if lit:
        cv.rect(x + 1, y + h - 3, x + w - 2, y + h - 2, "glow")
    for mx in range(x + mullion, x + w - 1, mullion):
        cv.line([(mx, y + 1), (mx, y + h - 2)], "char")
    if not lit:
        cv.line([(x + 2, y + h - 3), (x + 5, y + 2)], "glint")


def window(cv, x, y, w=5, h=7, lit=True):
    cv.rect(x - 1, y - 1, x + w, y + h, "char")
    cv.rect(x, y, x + w - 1, y + h - 1, "lamp" if lit else "abyss")
    if lit:
        cv.rect(x, y + h - 2, x + w - 1, y + h - 1, "glow")
    else:
        cv.set(x + 1, y + 1, "glint")


def light_spill(cv, x0, x1, y0, y1):
    """Warm light pooling on snow under windows (dithered)."""
    for y in range(y0, y1):
        t = 1 - (y - y0) / max(1, y1 - y0)
        for x in range(x0, x1):
            e = min(x - x0, x1 - x) / max(1, (x1 - x0) / 2)
            if dith(t * e * 0.8, x, y):
                cur = cv.get(x, y)
                if cur in (P["rime"], P["powder"], P["white"], P["frost"]):
                    cv.set(x, y, "light")


def mast(cv, x, ytop, ybot, beacon=True):
    cv.line([(x, ytop), (x, ybot)], "bone")
    cv.line([(x + 1, ytop), (x + 1, ybot)], "cement")
    for yy in range(ytop + 6, ybot, 10):
        cv.line([(x - 2, yy), (x + 3, yy)], "cement")
    if beacon:
        cv.rect(x - 1, ytop - 3, x + 2, ytop, "ember")
        cv.set(x, ytop - 3, "signal")


def dish(cv, cx, by, r=10):
    cv.line([(cx, by), (cx, by - r)], "cement")
    cv.ellipse([cx - r, by - 2 * r - 2, cx + r, by - 2], "ash")
    cv.ellipse([cx - r + 2, by - 2 * r, cx + r - 3, by - 4], "bone")
    cv.line([(cx, by - r - 1), (cx + r + 2, by - 2 * r - 4)], "cement")


def geodesic(cv, cx, by, r, hgt=None, glass=True):
    hgt = hgt or r
    # base fill
    for y in range(by - hgt, by + 1):
        for x in range(cx - r, cx + r + 1):
            if ((x - cx) / r) ** 2 + ((y - by) / hgt) ** 2 <= 1:
                u = (x - cx) / r
                c = "abyss" if glass else "rime"
                if glass and u < -0.25 and (by - y) > hgt * 0.35:
                    c = "storm"
                cv.set(x, y, c)
    # lattice: triangle grid projected
    rows = 5
    for i in range(rows + 1):
        yy = by - int(hgt * math.sin(i / rows * math.pi / 2))
        half = int(r * math.cos(i / rows * math.pi / 2))
        cv.line([(cx - half, yy), (cx + half, yy)], "bone")
    for k in range(-6, 7):
        pts = []
        for i in range(rows + 1):
            a = i / rows * math.pi / 2
            yy = by - int(hgt * math.sin(a))
            half = r * math.cos(a)
            off = (k + (0.5 if i % 2 else 0)) / 6.5
            pts.append((cx + int(half * off), yy))
        for j in range(len(pts) - 1):
            cv.line([pts[j], pts[j + 1]], "ash")
            # diagonals for triangles
            a2 = (j + 1) / rows * math.pi / 2
            half2 = r * math.cos(a2)
            off2 = (k + 1 + (0.5 if (j + 1) % 2 else 0)) / 6.5
            if abs(off2) <= 1:
                cv.line([pts[j], (cx + int(half2 * off2), by - int(hgt * math.sin(a2)))], "cement")
    # glints and warm panels
    r2 = random.Random(cx)
    for _ in range(int(r * 0.6)):
        x = cx + r2.randrange(-r + 4, r - 4)
        y = by - r2.randrange(2, hgt - 2)
        if ((x - cx) / r) ** 2 + ((y - by) / hgt) ** 2 < 0.8 and cv.get(x, y) in (P["abyss"], P["storm"]):
            cv.set(x, y, "glint" if x < cx else "lamp")
    # outline
    for y in range(by - hgt, by + 1):
        for x in range(cx - r - 1, cx + r + 2):
            inside = ((x - cx) / r) ** 2 + ((y - by) / hgt) ** 2 <= 1
            near = ((x - cx) / (r + 1.2)) ** 2 + ((y - by) / (hgt + 1.2)) ** 2 <= 1
            if near and not inside:
                cv.set(x, y, "bone")


def cylinder_hab(cv, x, by, w, hgt, legs=True, lit=True):
    leg_h = 14 if legs else 0
    y0 = by - leg_h - hgt
    # body
    for xx in range(x, x + w):
        u = (xx - x) / w
        c = "white" if u < 0.35 else ("rime" if u < 0.7 else "powder")
        if u > 0.88:
            c = "frost"
        cv.line([(xx, y0 + 4), (xx, by - leg_h)], c)
    # dome cap
    cv.ellipse([x, y0, x + w - 1, y0 + 9], "rime")
    cv.ellipse([x + 2, y0, x + w // 2, y0 + 6], "white")
    # seam
    cv.line([(x + w // 2, y0 + 8), (x + w // 2, by - leg_h)], "powder")
    # portholes
    window(cv, x + w // 3, y0 + 16, 6, 6, lit)
    window(cv, x + w // 3 + 4, y0 + 36, 6, 6, lit)
    if legs:
        for lx, d in ((x + 4, -10), (x + w - 5, 10), (x + w // 2 - 6, -4), (x + w // 2 + 8, 5)):
            cv.line([(lx, by - leg_h), (lx + d, by)], "cement", 2)
            cv.line([(lx, by - leg_h), (lx + d, by)], "basalt")
        cv.rect(x - 2, by - leg_h - 1, x + w + 1, by - leg_h + 1, "basalt")


def tank(cv, x, by, w, hgt, livery="ember"):
    cv.rect(x, by - hgt, x + w, by, "ash")
    cv.ellipse([x - hgt // 4, by - hgt, x + hgt // 4, by], "bone")
    cv.ellipse([x + w - hgt // 4, by - hgt, x + w + hgt // 4, by], "cement")
    cv.rect(x, by - hgt, x + w, by - hgt + 2, "white")
    cv.rect(x, by - hgt // 2 - 1, x + w, by - hgt // 2 + 1, livery)
    cv.rect(x, by - 3, x + w, by, "basalt")
    for sx in (x + 6, x + w - 8):
        cv.rect(sx, by - 2, sx + 3, by + 3, "char")


def pole(cv, x, by, hgt=22, flag=False, col="signal"):
    for i, y in enumerate(range(by - hgt, by + 1)):
        cv.set(x, y, col if (i // 4) % 2 == 0 else "white")
    if flag:
        cv.poly([(x + 1, by - hgt), (x + 13, by - hgt + 3), (x + 1, by - hgt + 7)], col)
        cv.line([(x + 1, by - hgt + 7), (x + 9, by - hgt + 5)], "ember")


def crew(cv, x, by, parka="signal", facing=1):
    """Scale stub: 1.8 m crew member, 76 px tall (Luke's density ref). x = centre, by = feet."""
    H = 76
    top = by - H
    shade = "ember" if parka == "signal" else "rovernavy"
    # boots
    cv.rect(x - 8, by - 6, x - 2, by, "char")
    cv.rect(x + 2, by - 6, x + 8, by, "char")
    # legs (snow trousers)
    cv.rect(x - 8, by - 30, x - 2, by - 6, "basalt")
    cv.rect(x + 2, by - 30, x + 8, by - 6, "basalt")
    cv.rect(x - 8, by - 30, x - 7, by - 6, "cement")
    # parka body
    cv.rect(x - 11, top + 18, x + 11, by - 26, parka)
    cv.rect(x + 5, top + 18, x + 11, by - 26, shade)
    cv.rect(x - 11, by - 30, x + 11, by - 26, shade)
    # arms
    cv.rect(x - 15, top + 20, x - 11, top + 44, parka)
    cv.rect(x + 11, top + 20, x + 15, top + 44, shade)
    cv.rect(x - 15, top + 44, x - 11, top + 48, "char")
    cv.rect(x + 11, top + 44, x + 15, top + 48, "char")
    # reflective stripe
    cv.rect(x - 11, top + 34, x + 11, top + 35, "bone")
    # hood with fur ruff
    cv.ellipse([x - 9, top, x + 9, top + 20], parka)
    cv.ellipse([x - 7, top + 3, x + 7, top + 19], "bone")
    cv.ellipse([x - 5, top + 6, x + 5, top + 18], "flint" if facing else "shale")
    cv.rect(x - 4, top + 10, x + 4, top + 12, "glint")  # goggles
    cv.rect(x - 4, top + 10, x - 3, top + 12, "white")


def rover(cv, x, by, flip=False):
    """8-wheel arctic truck, side view, ~210 px long."""
    L = 210
    wheel_r = 17
    body_y0 = by - 2 * wheel_r - 54
    body_y1 = by - wheel_r - 4
    # body
    cv.poly([(x + 6, body_y0 + 14), (x + 30, body_y0), (x + L - 6, body_y0), (x + L, body_y0 + 6),
             (x + L, body_y1), (x + 4, body_y1), (x, body_y1 - 18)], "rover")
    # roof highlight / shadow belly
    cv.line([(x + 30, body_y0), (x + L - 6, body_y0)], "roversky", 2)
    cv.rect(x + 4, body_y1 - 8, x + L, body_y1, "rovernavy")
    # grey lower skirt
    cv.rect(x + 2, body_y1, x + L - 2, body_y1 + 6, "cement")
    # cab windows
    cv.poly([(x + 12, body_y0 + 14), (x + 32, body_y0 + 4), (x + 52, body_y0 + 4), (x + 52, body_y0 + 26), (x + 12, body_y0 + 26)], "abyss")
    cv.line([(x + 16, body_y0 + 22), (x + 28, body_y0 + 8)], "glint")
    cv.rect(x + 60, body_y0 + 6, x + 84, body_y0 + 26, "abyss")
    cv.line([(x + 63, body_y0 + 22), (x + 70, body_y0 + 9)], "glint")
    # small side windows
    for wx in (x + 120, x + 136):
        cv.rect(wx, body_y0 + 8, wx + 10, body_y0 + 22, "abyss")
        cv.set(wx + 2, body_y0 + 10, "glint")
    # door seam
    cv.line([(x + 92, body_y0 + 4), (x + 92, body_y1 - 2)], "rovernavy")
    # roof rack + light bar + antenna
    cv.rect(x + 100, body_y0 - 4, x + L - 14, body_y0 - 2, "basalt")
    cv.rect(x + 34, body_y0 - 5, x + 60, body_y0 - 2, "char")
    for lx in range(x + 36, x + 59, 3):
        cv.set(lx, body_y0 - 4, "glow")
    cv.line([(x + L - 30, body_y0), (x + L - 34, body_y0 - 40)], "bone")
    # headlight + bumper
    cv.rect(x - 6, body_y1 - 6, x + 12, body_y1 - 2, "char")
    cv.ellipse([x + 2, body_y0 + 30, x + 9, body_y0 + 37], "glow")
    # livery stripe
    cv.rect(x + 96, body_y1 - 14, x + L - 4, body_y1 - 12, "white")
    cv.rect(x + 150, body_y0 + 30, x + 160, body_y0 + 40, "white")
    cv.rect(x + 152, body_y0 + 32, x + 158, body_y0 + 38, "ember")
    # wheels
    for wx in (x + 34, x + 108, x + 148, x + 188):
        cv.ellipse([wx - wheel_r, by - 2 * wheel_r, wx + wheel_r, by], "char")
        for a in range(0, 360, 30):
            tx = wx + int((wheel_r - 1) * math.cos(math.radians(a)))
            ty = by - wheel_r + int((wheel_r - 1) * math.sin(math.radians(a)))
            cv.set(tx, ty, "basalt")
        cv.ellipse([wx - 7, by - wheel_r - 7, wx + 7, by - wheel_r + 7], "bone")
        cv.ellipse([wx - 4, by - wheel_r - 4, wx + 4, by - wheel_r + 4], "ash")
        cv.set(wx - 3, by - wheel_r - 3, "white")
    # snow spray on tyres
    r = random.Random(7)
    for _ in range(60):
        wx = r.choice((x + 34, x + 108, x + 148, x + 188))
        cv.set(wx + r.randrange(-wheel_r, wheel_r), by - r.randrange(0, 8), r.choice(("white", "rime")))


def shadow_ellipse(cv, cx, by, w, hgt=4, col="powder", only_on=("rime", "white", "light")):
    for y in range(by - hgt, by + hgt + 1):
        for x in range(cx - w, cx + w + 1):
            if ((x - cx) / w) ** 2 + ((y - by) / max(1, hgt)) ** 2 <= 1 and cv.get(x, y) in [P[c] for c in only_on]:
                cv.set(x, y, col)


def nearest(c):
    best, bd = None, 1e9
    for n, (r, g, b) in P.items():
        d = (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2
        if d < bd:
            best, bd = n, d
    return best


def reflect(cv, ywater, depth, tint=("trench", "berg", "melt", "glint"), seed=6):
    """Mirror everything above ywater into the band below it, darkened into the ice ramp."""
    r = random.Random(seed)
    src = cv.im.copy().load()
    lum_map = {}
    for y in range(ywater, min(cv.h, ywater + depth)):
        sy = ywater - (y - ywater) - 1
        if sy < 0:
            break
        wob = int(2 * math.sin(y * 0.7))
        for x in range(cv.w):
            sx = min(cv.w - 1, max(0, x + wob))
            c = src[sx, sy]
            key = c
            if key not in lum_map:
                n = nearest(c)
                lum = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
                if n in ("mint", "aurora"):
                    out = "aurora" if n == "mint" else "deepgreen"
                elif n in ("lamp", "glow", "signal"):
                    out = "lamp"
                elif lum > 200:
                    out = tint[3]
                elif lum > 150:
                    out = tint[2]
                elif lum > 80:
                    out = tint[1]
                else:
                    out = tint[0]
                lum_map[key] = out
            out = lum_map[key]
            fade = (y - ywater) / depth
            if dith(fade * 0.9, x, y) and out not in ("lamp", "aurora"):
                out = tint[0]
            cv.set(x, y, out)
        # horizontal shimmer streaks
        if r.random() < 0.25:
            x0 = r.randrange(cv.w)
            for x in range(x0, min(cv.w, x0 + r.randrange(8, 40))):
                cv.set(x, y, "melt" if r.random() < 0.8 else "glint")


def fog(cv, y0, y1, density=0.5, col="rime", top_fade=True):
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0)
        k = density * (t if top_fade else 1 - t)
        for x in range(cv.w):
            if dith(k, x, y):
                cv.set(x, y, col)


def crack(cv, x, y, n, seed, col="berg", hi="glint"):
    r = random.Random(seed)
    for _ in range(n):
        cv.set(x, y, col)
        cv.set(x, y - 1, hi)
        x += r.choice((1, 1, 1, 2))
        y += r.choice((-1, 0, 0, 0, 1))
        if r.random() < 0.04:
            crack(cv, x, y, n // 3, seed + 1, col, hi)


def crate(cv, x, by, col, w=22, h=16):
    cv.rect(x, by - h, x + w, by, col)
    cv.rect(x, by - h, x + w, by - h + 2, "white")
    cv.rect(x + w - 4, by - h + 3, x + w, by, "char" if col != "char" else "basalt")
    cv.line([(x + 2, by - h + 4), (x + w - 6, by - 2)], "char")
    cv.rect(x + 4, by - h + 6, x + 10, by - h + 10, "bone")


def bear(cv, x, by):
    """polar bear, ~2.4 m long -> ~96 px at the crew scale"""
    cv.ellipse([x, by - 40, x + 80, by - 10], "rime")
    cv.ellipse([x + 4, by - 40, x + 60, by - 22], "white")
    cv.ellipse([x + 66, by - 38, x + 96, by - 20], "rime")  # head
    cv.ellipse([x + 84, by - 32, x + 100, by - 22], "rime")  # snout
    cv.rect(x + 98, by - 30, x + 100, by - 28, "char")
    cv.rect(x + 86, by - 36, x + 88, by - 34, "char")
    cv.ellipse([x + 70, by - 42, x + 76, by - 36], "powder")
    for lx in (x + 8, x + 24, x + 54, x + 68):
        cv.rect(lx, by - 16, lx + 9, by, "powder" if lx in (x + 24, x + 68) else "rime")
        cv.rect(lx, by - 2, lx + 9, by, "frost")
    cv.line([(x + 2, by - 14), (x + 78, by - 14)], "frost")



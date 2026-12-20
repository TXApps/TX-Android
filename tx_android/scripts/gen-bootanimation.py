#!/usr/bin/env python3
"""Generate the TX Android boot animation (vendor/txandroid/bootanimation/bootanimation.zip)
from docs/logo.jpg.

  part0  (plays once)   logo fades in and eases up to size while the glow blooms
  part1  (loops)        glow "breathes", a light sweep runs across the logo once per loop

Usage: scripts/gen-bootanimation.py [logo.jpg] [out.zip]
Needs numpy, scipy and Pillow.
"""
import math, os, sys, zipfile, io
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

W, H, FPS = 1280, 720, 20      # animation (= screen) size
# Frames are stored smaller and stretched by bootanimation: it keeps every frame of a looping part in
# memory as a texture (72 x 1280x720 = ~265 MB, far too much for the 512 MB boards) and a big zip also
# stutters in previews. 640x360 x 60 frames is ~55 MB.
OW, OH = 640, 360
INTRO, LOOP = 48, 60            # 2.4 s intro, 3.0 s loop
LOGO_W = 920                    # logo width on screen (it was ~ 800 before and looked small)
TINT = np.array([0.62, 0.80, 1.0], np.float32)   # cool blue-white glow
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "logo.jpg")
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "..", "vendor", "txandroid", "bootanimation", "bootanimation.zip")


def load_logo():
    im = Image.open(SRC).convert("L")
    a = np.asarray(im, np.float32) / 255.0
    ys, xs = np.where(a > 0.12)
    im = im.crop((xs.min() - 4, ys.min() - 4, xs.max() + 5, ys.max() + 5))
    s = LOGO_W / im.width
    im = im.resize((LOGO_W, round(im.height * s)), Image.LANCZOS)
    L = np.zeros((H, W), np.float32)
    a = np.asarray(im, np.float32) / 255.0
    a = np.clip((a - 0.04) / 0.96, 0, 1)          # clean the jpeg noise out of the black
    y0, x0 = (H - a.shape[0]) // 2, (W - a.shape[1]) // 2
    L[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
    return L


L = load_logo()
G1 = gaussian_filter(L, 7)
G2 = gaussian_filter(L, 24)
G3 = gaussian_filter(L, 70)
# glow only outside the logo, so the grey phone screen keeps its design
GLOW = ((0.55 * G1 + 0.60 * G2 + 0.75 * G3) * (1 - 0.92 * L))[..., None] * TINT
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
VIGN = np.clip(1 - (((xx - W / 2) / (W * 0.6)) ** 2 + ((yy - H / 2) / (H * 0.9)) ** 2), 0, 1)[..., None] * TINT
LOGO3 = L[..., None]


def sweep(pos):
    """Diagonal light band; pos in 0..1 moves it from left of the logo to right of it."""
    x = -260 + pos * (W + 520)
    d = (xx - x) + (yy - H / 2) * 0.55           # slanted
    return np.exp(-(d / 90.0) ** 2)[..., None]


def render(intensity, alpha, scale, shine):
    logo = LOGO3 * (0.86 + 0.14 * shine)
    glow = GLOW * (intensity * (1 + 0.9 * shine))
    f = (logo + glow + VIGN * (0.05 * intensity)) * alpha
    f = np.clip(f, 0, 1)
    img = Image.fromarray((f * 255 + 0.5).astype(np.uint8))
    if abs(scale - 1) > 1e-4:
        s = img.resize((round(W * scale), round(H * scale)), Image.LANCZOS)
        img = Image.new("RGB", (W, H))
        img.paste(s, ((W - s.width) // 2, (H - s.height) // 2))
    return img


def ease(t):                                     # smoothstep
    return t * t * (3 - 2 * t)


def g(t):                                        # glow breathing, period = LOOP frames
    return 0.78 + 0.22 * math.sin(2 * math.pi * t / LOOP)


def png(img):
    b = io.BytesIO()
    img.resize((OW, OH), Image.LANCZOS).save(b, "PNG", optimize=True)
    return b.getvalue()


zero = np.zeros((H, W, 1), np.float32)
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_STORED) as z:
    z.writestr("desc.txt", f"{W} {H} {FPS}\np 1 0 part0\np 0 0 part1\n")
    for i in range(INTRO):                       # part0: ends exactly on loop frame 0
        p = ease(i / (INTRO - 1))
        z.writestr(f"part0/{i:04d}.png", png(render(g(0) * p, p, 0.93 + 0.07 * p, zero)))
    for i in range(LOOP):                        # part1
        pos = (i - 6) / (LOOP - 24)              # sweep runs between frames 6 and LOOP-18
        sh = sweep(pos) if 0 <= pos <= 1 else zero
        z.writestr(f"part1/{i:04d}.png", png(render(g(i), 1.0, 1.0, sh)))
print("wrote", OUT, os.path.getsize(OUT) // 1024, "KiB")

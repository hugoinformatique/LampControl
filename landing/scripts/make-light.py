#!/usr/bin/env python3
"""Calcule les deux textures du site (numpy + Pillow).

beam.webp    : éclairement d'un spot rasant sur un mur. Le bord du faisceau est
               l'intersection d'un cône et du mur, donc une hyperbole ; l'intensité
               suit cos^3 / d^2. Exporté en alpha seul : la couleur vient du CSS.
plaster.webp : grain de plâtre raccordable, qui évite aussi les bandes dans les dégradés.
"""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "src" / "assets"
OUT.mkdir(parents=True, exist_ok=True)


def beam(w=480, h=840, gap=0.055, half_angle=23.0, soft=3.4):
    # Mur dans le plan z=0, source en haut à la distance `gap` du mur, axe vers le bas.
    x = (np.arange(w) + 0.5) / w - 0.5
    y = (np.arange(h) + 0.5) / h * (h / w)
    X, Y = np.meshgrid(x, y)
    d2 = X**2 + Y**2 + gap**2
    d = np.sqrt(d2)
    cos_axis = Y / d
    theta = np.degrees(np.arccos(np.clip(cos_axis, -1, 1)))
    cone = 1 / (1 + np.exp((theta - half_angle) / (soft / 4)))
    halo = 0.075 * np.exp(-((theta / 40.0) ** 2))
    lambert = gap / d
    e = (cone + halo) * lambert / d2
    # Courbe perceptive : le cœur sature, la traîne reste visible.
    e = e / np.percentile(e, 99.2)
    a = 1 - np.exp(-3.1 * e**0.40)
    a = a / a.max()
    # Le faisceau meurt avant le bas et les côtés du cadre.
    yy = np.linspace(0, 1, h)[:, None]
    a = a * np.clip((1 - yy) / 0.55, 0, 1) ** 1.35
    xx = np.abs(np.linspace(-1, 1, w))[None, :]
    s = np.clip((1 - xx) / 0.6, 0, 1)
    a = a * s * s * (3 - 2 * s)
    return np.clip(a, 0, 1)


a = (beam() * 255).round().astype("uint8")
im = Image.merge("RGBA", [Image.new("L", a.shape[::-1], 255)] * 3 + [Image.fromarray(a)])
im.save(OUT / "beam.webp", quality=60, alpha_quality=82, method=6)

rng = np.random.default_rng(7)
n = 256
f = np.fft.fft2(rng.normal(size=(n, n)))
fx = np.fft.fftfreq(n)[:, None]
fy = np.fft.fftfreq(n)[None, :]
f *= 1 / (0.02 + np.hypot(fx, fy)) ** 0.25
g = np.real(np.fft.ifft2(f))
g = (g - g.mean()) / g.std()
g = np.clip(128 + g * 30, 0, 255).astype("uint8")
Image.fromarray(g).convert("RGB").save(OUT / "plaster.webp", quality=42, method=6)

for f in ("beam.webp", "plaster.webp"):
    print(f, (OUT / f).stat().st_size, "octets")

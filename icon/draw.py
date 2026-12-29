#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy", "scipy", "skia-python"]
# ///
import math
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import skia
from PIL import Image
from scipy.ndimage import gaussian_filter, shift

LIGHT_TO_PURPLE = (0, '#ffe2ae'), (.10, '#ffb14a'), (.22, '#ff6a5e'), (.36, '#d457e6'), (.52, '#9a56ff'), (.76, '#6a2bea')
BODY = '#2a2040', '#150e24'
EYES = '#ffd83a'
TITLE = '#fff6e6'
CORNER_RADIUS_OF_APPLE_ICONS = 261

SUPERSAMPLING = 2
N = 1024 * SUPERSAMPLING
PLATE_SIDE, PLATE_MARGIN = 824, 100
UNITS_PER_SIDE = 1000
GRAIN = 2 * SUPERSAMPLING


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def blur(a, s):
    return gaussian_filter(a, s * SUPERSAMPLING, mode='nearest')


def raster(path):
    surface = skia.Surface(N, N)
    with surface as c:
        c.translate(PLATE_MARGIN * SUPERSAMPLING, PLATE_MARGIN * SUPERSAMPLING)
        c.scale(PLATE_SIDE * SUPERSAMPLING / UNITS_PER_SIDE, PLATE_SIDE * SUPERSAMPLING / UNITS_PER_SIDE)
        c.drawPath(path, skia.Paint(AntiAlias=True, Color=skia.ColorBLACK))
    return surface.makeImageSnapshot().toarray()[..., 3] / 255


def rrect(x0, y0, x1, y1, top_radius, bottom_radius=None):
    bottom_radius = top_radius if bottom_radius is None else bottom_radius
    q = skia.RRect()
    q.setRectRadii(skia.Rect(x0, y0, x1, y1), [skia.Point(top_radius, top_radius)] * 2 + [skia.Point(bottom_radius, bottom_radius)] * 2)
    return skia.Path().addRRect(q)


def pill(x0, y0, x1, y1):
    return rrect(x0, y0, x1, y1, min(x1 - x0, y1 - y0) / 2)


def continuous_corner_square(r):
    p = skia.Path()
    p.moveTo(1.528665 * r, 0)
    for k in range(4):
        def on_side(x, y):
            x, y = UNITS_PER_SIDE - x * r, y * r
            for _ in range(k):
                x, y = UNITS_PER_SIDE - y, x
            return x, y
        p.lineTo(*on_side(1.528665, 0))
        p.cubicTo(*on_side(1.08849296, 0), *on_side(.86840694, 0), *on_side(.63149379, .07491139))
        p.cubicTo(*on_side(.37282383, .16905956), *on_side(.16905956, .37282383), *on_side(.07491139, .63149379))
        p.cubicTo(*on_side(0, .86840694), *on_side(0, 1.08849296), *on_side(0, 1.528665))
    p.close()
    return p


def round_corners(mask, r):
    return np.clip((blur(mask, r) - .5) * r * .95 * SUPERSAMPLING + .5, 0, 1)


def edge_light(mask, width):
    band = np.clip((1 - blur(mask, width)) * 2, 0, 1) ** 1.6 * mask
    gy, gx = np.gradient(blur(mask, width * 1.5))
    n = np.hypot(gx, gy) + 1e-6
    return band, gy / n, gx / n


def add_plate(img, m, colors, alphas=(1, 1), shade=.30, line=.24, rim=.85, spread=15):
    rows = np.where(m.max(1) > .5)[0]
    is_out_of_frame = len(rows) == 0
    if is_out_of_frame:
        return img
    t = ((np.arange(len(m)) - rows[0]) / max(1, rows[-1] - rows[0])).clip(0, 1)[:, None, None]
    drop = shift(blur(m, spread), (9 * SUPERSAMPLING, 0), order=1) * (1 - m)
    k = (shade * drop + line * np.clip(blur(m, 1.6) * 2, 0, 1) * (1 - m))[..., None]
    img = img ** (1 + k * 1.1) * (1 - k)
    behind = np.stack([blur(img[..., i], 5) for i in range(3)], -1)
    a = alphas[0] * (1 - t) + alphas[1] * t
    fill = behind * (1 - a) + (rgb(colors[0]) * (1 - t) + rgb(colors[1]) * t) * a
    band, ny, nx = edge_light(m, 1.5)
    light = np.where(ny > 0, 1.0, .75) * np.abs(ny) ** 1.3 + .22 * np.abs(nx)
    fill = fill + (1 - fill) * (band * light * rim)[..., None]
    return img * (1 - m[..., None]) + fill * m[..., None]


def grainy_gradient(t, stops_and_colors):
    height, width = t.shape
    grain = np.random.default_rng(3).normal(size=(height // GRAIN, width // GRAIN)).repeat(GRAIN, 0).repeat(GRAIN, 1)
    stops, colors = zip(*stops_and_colors)
    return np.stack([np.interp(t + grain * .065, stops, c) for c in np.array([rgb(h) for h in colors]).T], -1)


def add_face(img, place=lambda mask: mask, for_small_sizes=False):
    stand = np.maximum(raster(rrect(330, 838, 670, 912, 58, 20)), raster(rrect(456, 742, 544, 870, 4)))
    img = add_plate(img, place(round_corners(stand, 8)), BODY, (.78, .60), shade=.24, line=.2)

    x0, x1, y0, y1, top, bottom = 236, 764, 84, 752, 258, 214
    body = raster(rrect(x0, y0, x1, y1, top, bottom))
    for k in () if for_small_sizes else range(-2, 3):
        x, half = 500 + k * 92, 24
        def outline_inset(r):
            return r - math.sqrt(r ** 2 - max(0, abs(k) * 92 + half - ((x1 - x0) / 2 - r)) ** 2)
        body *= 1 - raster(pill(x - half, y0 + outline_inset(top) + 56, x + half, 306))
        body *= 1 - raster(pill(x - half, 548, x + half, y1 - outline_inset(bottom) - 52))
    img = add_plate(img, place(body), BODY, (.98, .92), shade=.34)
    img = add_plate(img, place(raster(rrect(192, 334, 808, 516, 78))), (BODY[0], BODY[0]), shade=.28, spread=10)

    eyes, grow = np.zeros((N, N)), 14 if for_small_sizes else 0
    for x in (462, 664):
        oval = skia.Path().addOval(skia.Rect(x - 53 - grow, 346 - grow, x + 53 + grow, 500 + grow))
        eyes += raster(skia.Op(oval, skia.Path().addRect(skia.Rect(0, 398 - grow, 1000, 1000)), skia.kIntersect_PathOp))
    return add_plate(img, place(round_corners(eyes, 3)), (EYES, EYES), shade=0, line=0, rim=.2)


def to_image(a, size):
    return Image.fromarray((a.clip(0, 1) * 255).astype('uint8')).resize(size, Image.LANCZOS)


def app_icon(for_small_sizes=False):
    mask = raster(continuous_corner_square(CORNER_RADIUS_OF_APPLE_ICONS))
    across_plate = (np.arange(N) - PLATE_MARGIN * SUPERSAMPLING) / (PLATE_SIDE * SUPERSAMPLING)
    x, y = np.meshgrid(across_plate, across_plate)
    img = grainy_gradient(.01 + .34 * x + .50 * y + .085 * np.sin(x * 4.6 + .4), LIGHT_TO_PURPLE)
    band, ny, _ = edge_light(mask, 2.2)
    img += (1 - img) * (band * (.10 + .42 * np.abs(ny) ** 1.5))[..., None]
    img = add_face(img, for_small_sizes=for_small_sizes)

    shadow = shift(blur(mask, 11), (9 * SUPERSAMPLING, 0), order=1) * .30
    alpha = mask + shadow * (1 - mask)
    return to_image(np.dstack([img * mask[..., None] / np.maximum(alpha, 1e-6)[..., None], alpha]), (1024, 1024))


def wordmark():
    stroke, bowl, ascender, gap = 92, 158, 500, 74
    base, center = ascender, ascender - bowl
    path, x = skia.Path(), 0
    def ring(cx):
        disc, hole = skia.Path().addCircle(cx, center, bowl), skia.Path().addCircle(cx, center, bowl - stroke)
        return skia.Op(disc, hole, skia.kDifference_PathOp)
    def stem(left, top):
        return pill(left, top, left + stroke, base)
    def flat_base(left, right):
        return skia.Path().addRect(skia.Rect(left, base - stroke, right, base))
    d = ring(bowl), stem(2 * bowl - stroke, 0), flat_base(bowl, 2 * bowl - stroke / 2)
    i_left = 2 * bowl + gap
    dot = skia.Path().addCircle(i_left + stroke / 2, center - bowl - 78, 60)
    b_left = i_left + stroke + gap
    b = ring(b_left + bowl), stem(b_left, 0), flat_base(b_left + stroke / 2, b_left + bowl)
    for part in (*d, stem(i_left, center - bowl), dot, *b):
        path = skia.Op(path, part, skia.kUnion_PathOp)
    return path


def social_preview():
    width, height = 1280 * SUPERSAMPLING, 640 * SUPERSAMPLING
    face_left, hidden_above_face = 478 * SUPERSAMPLING, 60 * SUPERSAMPLING

    def on_the_right(mask):
        canvas = np.zeros((height, width))
        canvas[:, face_left:] = mask[hidden_above_face:hidden_above_face + height, :width - face_left]
        return canvas

    x, y = np.meshgrid(np.linspace(0, 1, width), np.linspace(0, 1, height))
    distance_from_light = np.hypot((1.02 - x) * 1.55, (y + .08) * .52)
    img = grainy_gradient(distance_from_light * .85, (*LIGHT_TO_PURPLE[:-1], (.60, LIGHT_TO_PURPLE[-1][1]), (.88, BODY[1])))
    img = add_face(img, on_the_right)

    surface = skia.Surface(np.array(to_image(img, (width, height)).convert('RGBA')))
    with surface as c:
        paint = skia.Paint(AntiAlias=True, Color=skia.Color(*(int(v * 255) for v in rgb(TITLE))))
        c.translate(170, 165)
        font = skia.Font(skia.Typeface('Avenir Next', skia.FontStyle.Bold()), 146)
        for line, y in ('The right mic', 790), ('for every app.', 960):
            c.drawString(line, 0, y, font, paint)
        c.scale(1.15, 1.15)
        c.drawPath(wordmark(), paint)
    return Image.fromarray(surface.toarray(colorType=skia.kRGBA_8888_ColorType)).convert('RGB').resize((1280, 640), Image.LANCZOS)


if __name__ == '__main__':
    here = Path(__file__).parent
    social_preview().save(here.parent / 'images/social-preview.jpg', quality=92)
    full, small = app_icon(), app_icon(for_small_sizes=True)
    full.resize((256, 256), Image.LANCZOS).save(here / 'icon.png')
    with tempfile.TemporaryDirectory(suffix='.iconset') as d:
        for size in (16, 32, 128, 256, 512):
            for scale in (1, 2):
                px = size * scale
                name = f'icon_{size}x{size}{"@2x" if scale == 2 else ""}.png'
                (small if px <= 32 else full).resize((px, px), Image.LANCZOS).save(Path(d) / name)
        subprocess.run(['iconutil', '-c', 'icns', d, '-o', here / 'AppIcon.icns'], check=True)

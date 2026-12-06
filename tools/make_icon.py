"""Draws icon.png (256x256): a model (white cube) wrapped in its collision
box (green), on a dark rounded square. Needs Pillow: pip install pillow.
Run from the repo root: python3 tools/make_icon.py
"""
import math
from PIL import Image, ImageDraw

S = 4  # draw at 4x and scale down for smooth edges
SIZE = 256 * S
BG = (37, 48, 59, 255)
CUBE = (236, 239, 242, 255)
CUBE_SIDE = (178, 188, 198, 255)
CUBE_TOP = (255, 255, 255, 255)
GREEN = (108, 207, 90, 255)


def iso(x, y, z, scale, cx, cy):
    """Isometric projection of a point (y is up)."""
    a = math.radians(30)
    px = (x - z) * math.cos(a)
    py = (x + z) * math.sin(a) - y
    return (cx + px * scale, cy + py * scale)


def cube_faces(h, scale, cx, cy):
    p = lambda x, y, z: iso(x, y, z, scale, cx, cy)
    top = [p(-h, h, -h), p(h, h, -h), p(h, h, h), p(-h, h, h)]
    left = [p(-h, h, h), p(h, h, h), p(h, -h, h), p(-h, -h, h)]
    right = [p(h, h, -h), p(h, h, h), p(h, -h, h), p(h, -h, -h)]
    return top, left, right


img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], radius=56 * S, fill=BG)

cx, cy = SIZE / 2, SIZE / 2 + 4 * S
# The model: a solid cube.
top, left, right = cube_faces(1.0, 40 * S, cx, cy)
d.polygon(left, fill=CUBE)
d.polygon(right, fill=CUBE_SIDE)
d.polygon(top, fill=CUBE_TOP)

# Its collision: a green wireframe box around it, with corner dots.
h = 1.32
sc = 40 * S
p = lambda x, y, z: iso(x, y, z, sc, cx, cy)
corners = {(sx, sy, sz): p(sx * h, sy * h, sz * h) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)}
hidden = (-1, -1, -1)  # the corner at the back, behind the cube
w = 7 * S
for a in corners:
    for b in corners:
        if a < b and sum(1 for i in range(3) if a[i] != b[i]) == 1:
            if hidden in (a, b):
                continue
            d.line([corners[a], corners[b]], fill=GREEN, width=w)
for k, (x, y) in corners.items():
    if k != hidden:
        r = 9 * S
        d.ellipse([x - r, y - r, x + r, y + r], fill=GREEN)

img.resize((256, 256), Image.LANCZOS).save("icon.png")
print("wrote icon.png")

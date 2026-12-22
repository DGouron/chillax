#!/usr/bin/env python3
"""Dessine les icônes « tu y es » du cadre de guidage (Chillax/Media/ici-*.tga).

Même style que fleche.tga : 64 x 64, blanc et gris clair sur un contour sombre, pour que le jeu les
teinte à la couleur du geste. Usage : python3 -I tools/icones_guide.py [planche.png]
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

MEDIA = Path(__file__).resolve().parent.parent / "Chillax" / "Media"
SIZE, SCALE = 64, 8
LIGHT, SHADE = 255, 188


class Glyph:
    """Un masque (la forme) et ses tons, en coordonnées 0-64."""

    def __init__(self):
        big = (SIZE * SCALE, SIZE * SCALE)
        self.mask, self.tone = Image.new("L", big, 0), Image.new("L", big, LIGHT)
        self.pens = ImageDraw.Draw(self.mask), ImageDraw.Draw(self.tone)

    def _draw(self, method, points, tone):
        points = [(x * SCALE, y * SCALE) for x, y in points]
        for pen, fill in zip(self.pens, (0 if tone is None else 255, tone or LIGHT)):
            getattr(pen, method)(points, fill=fill)

    def poly(self, points, tone=LIGHT):
        self._draw("polygon", points, tone)

    def box(self, x1, y1, x2, y2, tone=LIGHT):
        self._draw("rectangle", [(x1, y1), (x2, y2)], tone)

    def disc(self, x, y, r, tone=LIGHT):
        self._draw("ellipse", [(x - r, y - r), (x + r, y + r)], tone)

    def stroke(self, points, width, tone=LIGHT):
        """Trait à bouts ronds."""
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            length = math.hypot(x2 - x1, y2 - y1) or 1
            nx, ny = (y1 - y2) / length * width / 2, (x2 - x1) / length * width / 2
            self.poly([(x1 + nx, y1 + ny), (x2 + nx, y2 + ny), (x2 - nx, y2 - ny), (x1 - nx, y1 - ny)], tone)
        for x, y in points:
            self.disc(x, y, width / 2, tone)

    def render(self):
        mask, tone = (im.resize((SIZE, SIZE), Image.LANCZOS) for im in (self.mask, self.tone))
        halo = self.mask.filter(ImageFilter.MaxFilter(4 * SCALE + 1)).resize((SIZE, SIZE), Image.LANCZOS)
        halo = halo.filter(ImageFilter.GaussianBlur(0.8)).point(lambda v: int(v * 0.75))
        grey = Image.composite(tone, Image.new("L", (SIZE, SIZE), 25), mask)
        return Image.merge("RGBA", (grey, grey, grey, ImageChops.lighter(halo, mask)))


def arc(cx, cy, r, start, end, steps=40):
    angles = (math.radians(start + (end - start) * i / steps) for i in range(steps + 1))
    return [(cx + r * math.cos(a), cy + r * math.sin(a)) for a in angles]


def prendre(g):
    g.poly([(22, 7), (32, 4), (32, 41), (27, 41)])
    g.poly([(32, 4), (42, 7), (37, 41), (32, 41)], SHADE)
    g.disc(32, 52, 6.5)


def rendre(g):
    g.stroke(arc(32, 20, 12, 180, 400) + [(32, 33), (32, 39)], 9.5)
    g.disc(32, 53, 6.5)


def tuer(g):
    for side, tone in ((-1, SHADE), (1, LIGHT)):
        def at(x, y, side=side):
            return 32 + side * (x - 32), y
        g.poly([at(56, 7), at(54, 17), at(24, 47), at(17, 40), at(46, 9)], tone)
        g.stroke([at(12, 36), at(28, 52)], 5, tone)
        g.stroke([at(19, 45), at(10, 54)], 5.5, tone)


def ramasser(g):
    for x, top in ((20.5, 17), (29, 10), (37.5, 12), (46, 19)):
        g.stroke([(x, top), (x, 40)], 7)
    g.stroke([(11, 34), (22, 46)], 7.5)
    g.poly([(17, 34), (49.5, 34), (49.5, 45), (44, 57), (25, 57), (17, 46)])
    g.poly([(42, 34), (49.5, 34), (49.5, 45), (44, 57), (38, 57)], SHADE)


def parler(g):
    g.poly([(15, 38), (30, 42), (14, 57)], SHADE)
    g.stroke([(17, 20), (47, 20), (47, 35), (17, 35), (17, 20)], 18)
    g.box(17, 20, 47, 35)
    for x in (20, 32, 44):
        g.disc(x, 27.5, 3.4, None)


def lieu(g):
    g.poly([(15.5, 30), (48.5, 30), (32, 59)])
    g.disc(32, 23, 18)
    g.poly([(32, 41), (47, 33), (32, 59)], SHADE)
    g.disc(32, 23, 7, None)


def vol(g):
    # Deux ailes déployées autour d'un corps.
    for side in (-1, 1):
        for x, y, width, tone in ((4, 17, 7, LIGHT), (8, 28, 7, SHADE), (14, 38, 6.5, LIGHT), (21, 46, 6, SHADE)):
            tip, root = 32 + side * (x - 32), 32 + side * (28 - 32)
            g.stroke([(tip, y), (root, 27 + (y - 17) * 0.45)], width, tone)
    g.poly([(32, 13), (39, 26), (32, 57), (25, 26)])
    g.poly([(32, 13), (39, 26), (32, 57)], SHADE)


def foyer(g):
    g.box(15, 30, 49, 56, SHADE)
    g.box(43, 11, 49, 28, SHADE)
    g.poly([(32, 7), (59, 33), (54, 37), (10, 37), (5, 33)])
    g.box(27, 42, 37, 57, None)


def entree(g):
    g.disc(32, 27, 20)
    g.box(12, 27, 52, 57)
    g.disc(32, 29, 12, None)
    g.box(20, 29, 44, 58, None)
    g.poly([(32, 27), (41, 39), (35, 39), (35, 55), (29, 55), (29, 39), (23, 39)], SHADE)


def bateau(g):
    g.poly([(7, 42), (57, 42), (48, 56), (16, 56)])
    g.poly([(30, 6), (30, 38), (11, 38)])
    g.poly([(34, 12), (34, 38), (52, 38)], SHADE)


def tram(g):
    g.stroke([(18, 14), (46, 14), (46, 42), (18, 42), (18, 14)], 9)
    g.box(18, 14, 46, 42)
    g.box(19, 17, 45, 29, None)
    g.disc(21, 39, 3.2, None)
    g.disc(43, 39, 3.2, None)
    g.stroke([(20, 50), (14, 58)], 4.5, SHADE)
    g.stroke([(44, 50), (50, 58)], 4.5, SHADE)


GLYPHS = (prendre, rendre, tuer, ramasser, parler, lieu, vol, foyer, entree, bateau, tram)


def main():
    images = []
    for draw in GLYPHS:
        glyph = Glyph()
        draw(glyph)
        images.append(glyph.render())
        images[-1].save(MEDIA / f"ici-{draw.__name__}.tga")
    if len(sys.argv) > 1:  # planche de contrôle : en grand, puis à la taille du cadre (38 px)
        sheet = Image.new("RGBA", (len(images) * 100, 150), (22, 22, 28, 255))
        for index, image in enumerate(images):
            for size, top in ((96, 2), (38, 106)):
                small = image.resize((size, size), Image.LANCZOS)
                sheet.alpha_composite(small, (index * 100 + (100 - size) // 2, top))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()

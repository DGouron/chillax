#!/usr/bin/env python3
"""Dessine les textures du trait de la carte (Chillax/Media/trait.tga et eclat.tga).

trait : blanc, opaque au centre, bords adoucis en haut et en bas ; étirée le long d'un segment, elle évite
l'escalier d'un aplat de couleur. eclat : point lumineux qui coule le long du trait.
Usage : python3 -I tools/trait_carte.py
"""
from pathlib import Path

from PIL import Image

MEDIA = Path(__file__).resolve().parent.parent / "Chillax" / "Media"


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def save(name, width, height, alpha):
    image = Image.new("RGBA", (width, height))
    image.putdata([(255, 255, 255, round(255 * alpha(x, y))) for y in range(height) for x in range(width)])
    image.save(MEDIA / name)


def main():
    save("trait.tga", 32, 32, lambda x, y: smooth((1 - abs(y - 15.5) / 15.5) / 0.4))
    save("eclat.tga", 32, 32, lambda x, y: smooth(1 - ((x - 15.5) ** 2 + (y - 15.5) ** 2) ** 0.5 / 15.5))


if __name__ == "__main__":
    main()

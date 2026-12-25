"""Generates the vine-framed nine-patch window used by the party and lobby menus.

Outputs:
  assets/ui/inventory/frame.png   72x72 stone-and-bark frame with vines, no slots

Reuses the inventory panel's drawing helpers so both windows match. The scene-side
StyleBoxTexture uses a 30 px texture margin (the vines live inside it).
Run from the project root:  python3 assets/placeholder/generate_frame.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import generate_inventory as inv
from PIL import Image

SIZE = 72


def main():
    inv.W = inv.H = SIZE
    rng = random.Random(23)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = img.load()
    inv.draw_base(px, rng)
    inv.draw_vines_and_moss(px, rng)
    out_dir = os.path.join("assets", "ui", "inventory")
    os.makedirs(out_dir, exist_ok=True)
    img.save(os.path.join(out_dir, "frame.png"))


if __name__ == "__main__":
    main()

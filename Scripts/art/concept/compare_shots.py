#!/usr/bin/env python3
"""Two simulator screenshots of the same moment, before and after a change to how Pip is drawn, compared over one box
of the picture.

    python3 -I Scripts/art/concept/compare_shots.py <before.png> <after.png> <home|tree> <x0,y0,x1,y1> <sheet.png>
        [--allow x0,y0,x1,y1 ...]

The box and every `--allow` box are in the picture's own pixels: home's (`VanCanvas.home`, 1856 × 4036) or the maple
scene's (`VanCanvas.tree`, 1200 × 2600), placed on the screen as the app places them (filling it, centred; a
screenshot's points are its pixels ÷ 3). `--allow` marks where a difference is expected.

A pixel differs when its worst channel is more than 24 levels apart. A thin line of them along an edge (an outline cut a
little differently) is no matter; a 3 × 3 block of them is something drawn in the wrong place, or not drawn. Prints the
mean absolute difference over the box (every channel), the differing pixels and blocks outside the allowed boxes, and
where they are, in picture pixels. Writes `<sheet.png>`: before | after | difference × 4, three times the size, the
blocks outside the allowed boxes red.

Exit 0 (prints "match") when the mean is at most 1 level and there is no such block outside the allowed boxes; 1
otherwise (prints "DIFFERENT"); 2 for a wrong call.
"""

import sys

import numpy as np
from PIL import Image, ImageFilter

CANVASES = {"home": (1856.0, 4036.0), "tree": (1200.0, 2600.0)}
USAGE = "usage: compare_shots.py <before.png> <after.png> <home|tree> <x0,y0,x1,y1> <sheet.png> [--allow x0,y0,x1,y1 ...]"


def numbers(text):
    values = [float(v) for v in text.split(",")]
    if len(values) != 4:
        raise SystemExit(f"a box is x0,y0,x1,y1, not {text}")
    return values


def main():
    args = sys.argv[1:]
    allowed = []
    while "--allow" in args:
        at = args.index("--allow")
        if at + 1 >= len(args):
            print(USAGE, file=sys.stderr)
            return 2
        allowed.append(numbers(args[at + 1]))
        del args[at:at + 2]
    if len(args) != 5 or args[2] not in CANVASES:
        print(USAGE, file=sys.stderr)
        return 2
    before_path, after_path, canvas, box_text, sheet_path = args
    before = np.asarray(Image.open(before_path).convert("RGB")).astype(np.float64)
    after = np.asarray(Image.open(after_path).convert("RGB")).astype(np.float64)
    if before.shape != after.shape:
        print("the screenshots aren't the same size", file=sys.stderr)
        return 2
    width, height = CANVASES[canvas]
    points = (before.shape[1] / 3, before.shape[0] / 3)
    scale = max(points[0] / width, points[1] / height)
    left, top = (points[0] - width * scale) / 2, (points[1] - height * scale) / 2

    def screen(x, y):
        return round(3 * (left + x * scale)), round(3 * (top + y * scale))

    def picture(px, py):
        return (px / 3 - left) / scale, (py / 3 - top) / scale

    (sx0, sy0), (sx1, sy1) = (screen(x, y) for x, y in np.reshape(numbers(box_text), (2, 2)))
    a, b = before[sy0:sy1, sx0:sx1], after[sy0:sy1, sx0:sx1]
    apart = np.abs(a - b).max(axis=2)
    expected = np.zeros(apart.shape, bool)
    for box in allowed:
        (ex0, ey0), (ex1, ey1) = (screen(x, y) for x, y in np.reshape(box, (2, 2)))
        expected[max(0, ey0 - sy0):max(0, ey1 - sy0), max(0, ex0 - sx0):max(0, ex1 - sx0)] = True
    off = (apart > 24) & ~expected
    # A block: a pixel whose 3 × 3 neighbourhood all differs.
    blocks = np.asarray(Image.fromarray(off.astype(np.uint8) * 255).filter(ImageFilter.MinFilter(3))) > 0
    mean = np.abs(a - b).mean()
    print(f"box {sx1 - sx0} × {sy1 - sy0} screen pixels: mean difference {mean:.2f}; outside the allowed boxes "
          f"{int(off.sum())} pixels differ by more than 24, in {int(blocks.sum())} blocks")
    for name, where in (("differing pixels", off), ("blocks", blocks)):
        ys, xs = np.nonzero(where)
        if len(xs):
            px0, py0 = picture(sx0 + xs.min(), sy0 + ys.min())
            px1, py1 = picture(sx0 + xs.max() + 1, sy0 + ys.max() + 1)
            print(f"  the {name} lie in picture x {px0:.0f}-{px1:.0f}, y {py0:.0f}-{py1:.0f}")
    shown = np.dstack([np.clip(apart * 4, 0, 255)] * 3)
    shown[blocks] = (255, 0, 0)
    sheet = Image.fromarray(np.concatenate([a, b, shown], axis=1).clip(0, 255).astype(np.uint8))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(sheet_path)
    passed = mean <= 1 and not blocks.any()
    print("match" if passed else "DIFFERENT")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())

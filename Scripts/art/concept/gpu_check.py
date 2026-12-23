#!/usr/bin/env python3
"""The GPU check (plan `docs/superpowers/plans/2026-11-30-pip-alive.md`, Task 13): Pip's limit poses as the phone's
shader draws them must match the art script's own renders of the same poses.

The DEBUG bench (`-MapleDemoPipPose <n>`, `VanPipPoseBench`) draws home Pip's layers bent to limit pose n on white, his
close-up's 880-pixel square at 0.4 points a pixel with its top-left at (25, 200) points: on the iPhone 17 (3x) that is
1.2 screen pixels a close-up pixel, 1056 × 1056 pixels from (75, 600). The art script renders the same poses with its
Python bend as `pose-<n>-<name>.png`, on white, at 1.2 pixels a close-up pixel.

For each pose this finds where the render lies in the bench's square on the screenshot (it may be a crop of the square;
the best match within the square and 24 pixels round it), then passes the pose when:
- the mean absolute difference over the render, every channel, is at most 2 levels; and
- with both images blurred by 1 pixel (Gaussian), no pixel's worst channel differs by more than 40 levels, except within
  2 pixels of his outline (the edge of the render's non-white shape); and
- it is found where the bench puts it, the square's own (0, 0), to within 0.5 close-up pixels along either axis.
The blur takes out the difference between the phone's image filtering and Python's (at most about 20 levels once
blurred, measured), while any part bent even a pixel out of place still shows as 50 levels or more along its lines.

    python3 -I Scripts/art/concept/gpu_check.py <renders folder> <screenshots folder> <out folder>

The screenshots are `gpu-pose-<n>.png`. Writes `<out folder>/gpu-pose-<n>-diff.png` (screenshot | render | blurred
difference × 4, the failing pixels red). Exits 0 when every pose passes, 1 when one fails, 2 when a file is missing.
"""

import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

POSES = 9
# The bench's square on the screenshot, in screen pixels: its top-left and its side.
ORIGIN = (75, 600)
SIDE = 1056
# How far outside the square the render may be found.
MARGIN = 24
# How far from the square's own (0, 0) the render may be found, in close-up pixels along either axis.
PLACED = 0.5


def rgb_on_white(path):
    image = Image.open(path).convert("RGBA")
    white = Image.new("RGBA", image.size, (255, 255, 255, 255))
    return np.asarray(Image.alpha_composite(white, image).convert("RGB")).astype(np.float64)


def luma(a):
    return a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114


def locate(area, render):
    """Where `render` lies in `area` (both luma): the offset with the least squared difference, by FFTs."""
    big, small = luma(area), luma(render)
    h, w = small.shape
    height, width = big.shape
    flipped = np.fft.rfft2(small[::-1, ::-1], s=(height, width))
    cross = np.fft.irfft2(np.fft.rfft2(big) * flipped, s=(height, width))[h - 1:, w - 1:]
    squares = np.cumsum(np.cumsum(np.pad(big * big, ((1, 0), (1, 0))), 0), 1)
    window = squares[h:, w:] - squares[:-h, w:] - squares[h:, :-w] + squares[:-h, :-w]
    y, x = np.unravel_index(np.argmin(window - 2 * cross), window.shape)
    return int(x), int(y)


def blurred(a):
    image = Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8), "RGB")
    return np.asarray(image.filter(ImageFilter.GaussianBlur(1))).astype(np.float64)


def outline_band(render):
    """Pixels within 2 of the edge of his shape in the render."""
    shape = Image.fromarray((render.min(axis=2) < 250).astype(np.uint8) * 255)
    grown = np.asarray(shape.filter(ImageFilter.MaxFilter(5))) > 0
    shrunk = np.asarray(shape.filter(ImageFilter.MinFilter(5))) > 0
    return grown & ~shrunk


def main():
    if len(sys.argv) != 4:
        print("usage: python3 -I Scripts/art/concept/gpu_check.py <renders folder> <screenshots folder> <out folder>", file=sys.stderr)
        return 2
    renders, shots, out = (pathlib.Path(p) for p in sys.argv[1:])
    out.mkdir(parents=True, exist_ok=True)
    failed = False
    for n in range(POSES):
        found = sorted(renders.glob(f"pose-{n}-*.png"))
        shot_path = shots / f"gpu-pose-{n}.png"
        if len(found) != 1 or not shot_path.exists():
            print(f"pose {n}: missing {'its render' if len(found) != 1 else shot_path}", file=sys.stderr)
            return 2
        render = rgb_on_white(found[0])
        shot = rgb_on_white(shot_path)
        x0, y0 = ORIGIN[0] - MARGIN, ORIGIN[1] - MARGIN
        area = shot[y0:ORIGIN[1] + SIDE + MARGIN, x0:ORIGIN[0] + SIDE + MARGIN]
        if render.shape[0] > area.shape[0] or render.shape[1] > area.shape[1]:
            print(f"pose {n}: the render ({render.shape[1]} × {render.shape[0]}) is bigger than the bench's square", file=sys.stderr)
            return 2
        dx, dy = locate(area, render)
        drawn = area[dy:dy + render.shape[0], dx:dx + render.shape[1]]
        mean = np.abs(drawn - render).mean()
        apart = np.abs(blurred(drawn) - blurred(render)).max(axis=2)
        bad = (apart > 40) & ~outline_band(render)
        at = ((x0 + dx - ORIGIN[0]) / 1.2, (y0 + dy - ORIGIN[1]) / 1.2)
        placed = abs(at[0]) <= PLACED and abs(at[1]) <= PLACED
        passed = mean <= 2 and not bad.any() and placed
        failed |= not passed
        print(f"pose {n} {found[0].stem[len(f'pose-{n}-'):]}: found at close-up ({at[0]:.1f}, {at[1]:.1f}) of the square; "
              f"mean {mean:.2f}; blurred worst {apart.max():.0f}; off by more than 40 away from his outline: "
              f"{int(bad.sum())}{'' if placed else '; not where the bench puts it'} -> {'pass' if passed else 'FAIL'}")
        picture = np.clip(apart * 4, 0, 255)
        picture = np.dstack([picture] * 3)
        picture[bad] = (255, 0, 0)
        sheet = np.concatenate([drawn, render, picture], axis=1).clip(0, 255).astype(np.uint8)
        Image.fromarray(sheet).save(out / f"gpu-pose-{n}-diff.png")
    print("every pose matches" if not failed else "the GPU and the art script disagree; see the diff images")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

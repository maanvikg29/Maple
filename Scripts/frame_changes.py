"""How much a clip's frames change from one to the next, for checking that Pip moves smoothly in the simulator.

    python3 -I Scripts/frame_changes.py <frames folder> <name> [--box x0,y0,x1,y1] [--from s] [--to s] [--gif]
                                        [--step 0.05] [--top 8] [--beside <frames folder>] [--beside-from s]
    python3 -I Scripts/frame_changes.py --self-test

Reads <frames folder>/frame-*.jpg in order (`Scripts/video_frames.swift` writes them `--step` seconds apart). For each
frame after the first it measures the mean change from the frame before, on a 0-255 scale, inside the box (pixels of
the frames; the whole frame when left out), between `--from` and `--to` seconds (the whole clip when left out). It
prints:
- `still <from>-<to> s` for every run of changes under 0.05 lasting over a second: nothing in the box moved.
- `biggest <time> s <change>` for the `--top` biggest changes, largest first: the frames to look at for a pop.
- `repeats <n> of <m>`: how many frames are exactly the frame before, inside the box. With frames a sixtieth of a
  second apart (`--step 0.0166667`) and something moving all the time, these are frames the screen never drew.
- a last line, `frames <n>, still <n>, most <change>`.
It writes <name>-sheet.jpg next to the frames folder (every fourth frame, eight across, each with its time) and, with
`--gif`, <name>.gif (every second frame, at its real speed). Both show the box only, when there is one. A GIF's frames
share one palette of 128 colours, and a pixel that changed by 10 levels or less keeps the colour it had, so a slow fade
goes in small steps. What holds still costs nothing: a few seconds of Pip over a held picture take a few
hundred KB, and a film, where the camera moves, about half a megabyte a second.

`--beside <frames folder>` writes <name>.gif as two clips side by side, for comparing a build with the one before it:
that folder's frames on the left under "before", this clip's on the right under "after", each no wider than 260 px.
The left clip starts at `--beside-from` seconds (at `--from` when left out) and uses the same box.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

STILL = 0.05
# Two frames of the same drawn picture differ by nothing at all; the smallest real move is far above this.
SAME = 0.001
# In a GIF, a pixel within this many levels of the one shown before keeps it: the video's own noise is about this much.
NOISE = 10
# How wide each clip of a side-by-side GIF may be, px.
BESIDE = 260


def changes(paths, box):
    """The mean change from each frame to the next, inside `box`."""
    out, before = [], None
    for path in paths:
        image = Image.open(path).convert("L")
        now = np.asarray(image.crop(box) if box else image, dtype=np.float32)
        if before is not None:
            out.append(float(np.abs(now - before).mean()))
        before = now
    return out


def still_runs(change, step, seconds=1.0):
    """(from, to) in seconds for every run of changes under STILL lasting longer than `seconds`."""
    runs, start = [], None
    for index, value in enumerate(list(change) + [STILL + 1]):
        if value < STILL:
            start = index if start is None else start
        elif start is not None:
            if (index - start) * step > seconds:
                runs.append((start * step, index * step))
            start = None
    return runs


def repeats(change):
    """How many frames are exactly the frame before."""
    return sum(1 for value in change if value < SAME)


def biggest(change, step, top):
    """The `top` biggest changes as (time of the later frame, change), largest first."""
    order = sorted(range(len(change)), key=lambda index: -change[index])[:top]
    return [((index + 1) * step, change[index]) for index in order]


def sheet(paths, step, out, first=0, box=None):
    picked = [(first + index, path) for index, path in enumerate(paths)][::4]

    def tile(path):
        """The frame, or its box, no wider than 300 px."""
        image = Image.open(path).convert("RGB")
        image = image.crop(box) if box else image
        scale = min(1.0, 300 / image.width)
        return image.resize((max(1, round(image.width * scale)), max(1, round(image.height * scale))))

    w, h = tile(picked[0][1]).size
    across = 8
    rows = (len(picked) + across - 1) // across
    page = Image.new("RGB", (across * w, rows * (h + 18)), "white")
    draw = ImageDraw.Draw(page)
    for n, (index, path) in enumerate(picked):
        x, y = (n % across) * w, (n // across) * (h + 18)
        page.paste(tile(path), (x, y + 18))
        draw.text((x + 4, y + 3), f"{index * step:.2f} s", fill="black")
    page.save(out, quality=85)


def save_gif(images, step, out):
    """One palette for every frame, no dither and no video noise, so what doesn't move stays the same from frame to
    frame."""
    held, shown = [], None
    for image in images:
        now = np.asarray(image, dtype=np.int16)
        if shown is not None:
            now = np.where((np.abs(now - shown).max(axis=2) <= NOISE)[..., None], shown, now)
        shown = now
        held.append(Image.fromarray(now.astype(np.uint8)))
    images = held
    sample = Image.new("RGB", (images[0].width, 3 * images[0].height))
    for n, image in enumerate((images[0], images[len(images) // 2], images[-1])):
        sample.paste(image, (0, n * images[0].height))
    palette = sample.quantize(colors=128)
    frames = [image.quantize(palette=palette, dither=Image.Dither.NONE) for image in images]
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(round(2 * step * 1000)), loop=0)


def gif(paths, box, step, out, beside=None):
    def picture(path, width=None):
        """The frame, or its box, no wider than `width`."""
        image = Image.open(path).convert("RGB")
        image = image.crop(box) if box else image
        if width and image.width > width:
            image = image.resize((width, max(1, round(image.height * width / image.width))))
        return image

    def pair(before, after):
        page = Image.new("RGB", (before.width + 6 + after.width, max(before.height, after.height) + 16), "white")
        page.paste(before, (0, 16))
        page.paste(after, (before.width + 6, 16))
        draw = ImageDraw.Draw(page)
        draw.text((4, 2), "before", fill="black")
        draw.text((before.width + 10, 2), "after", fill="black")
        return page

    if beside is None:
        images = [picture(path) for path in paths[::2]]
    else:
        images = [pair(picture(a, BESIDE), picture(b, BESIDE)) for a, b in zip(beside[::2], paths[::2])]
    save_gif(images, step, out)


def self_test():
    """A square that moves 2 px a frame, jumps 30 px once, then holds still for a second and a half."""
    import tempfile
    folder = Path(tempfile.mkdtemp())
    x = 10
    for index in range(70):
        if index == 30:
            x += 30
        elif index < 40:
            x += 2
        image = Image.new("L", (200, 100), 0)
        ImageDraw.Draw(image).rectangle((x, 40, x + 20, 60), fill=255)
        image.save(folder / f"frame-{index:05d}.jpg", quality=95)
    paths = sorted(folder.glob("frame-?????.jpg"))
    change = changes(paths, None)
    top = biggest(change, 0.05, 1)
    assert abs(top[0][0] - 1.5) < 1e-9, top
    runs = still_runs(change, 0.05)
    assert len(runs) == 1 and abs(runs[0][0] - 1.95) < 1e-9 and abs(runs[0][1] - 3.45) < 1e-9, runs
    assert repeats(change) == 30, repeats(change)
    sheet(paths, 0.05, folder / "test-sheet.jpg")
    gif(paths, (0, 0, 200, 100), 0.05, folder / "test.gif")
    gif(paths[10:], (0, 0, 200, 100), 0.05, folder / "beside.gif", beside=paths)
    with Image.open(folder / "beside.gif") as both:
        assert both.size == (406, 116) and both.n_frames > 1, (both.size, both.n_frames)
    print("self-test passed")


def main(argv):
    if argv[1:] == ["--self-test"]:
        self_test()
        return 0
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 64
    folder, name = Path(argv[1]), argv[2]
    box, step, top, start, end, beside, beside_start = None, 0.05, 8, 0.0, None, None, None
    rest = [word for word in argv[3:] if word != "--gif"]
    wants_gif = "--gif" in argv[3:]
    while rest:
        if len(rest) < 2:
            print(f"{rest[0]} needs a value", file=sys.stderr)
            return 64
        flag, value, rest = rest[0], rest[1], rest[2:]
        if flag == "--box":
            box = tuple(int(v) for v in value.split(","))
        elif flag == "--step":
            step = float(value)
        elif flag == "--top":
            top = int(value)
        elif flag == "--from":
            start = float(value)
        elif flag == "--to":
            end = float(value)
        elif flag == "--beside":
            beside = Path(value)
        elif flag == "--beside-from":
            beside_start = float(value)
        else:
            print(f"unknown option {flag}", file=sys.stderr)
            return 64
    paths = sorted(folder.glob("frame-?????.jpg"))
    first = int(round(start / step))
    paths = paths[first:None if end is None else int(round(end / step)) + 1]
    if len(paths) < 2:
        print(f"no frames in {folder} between those times", file=sys.stderr)
        return 1
    change = changes(paths, box)
    runs = still_runs(change, step)
    for began, ended in runs:
        print(f"still {first * step + began:.2f}-{first * step + ended:.2f} s")
    for time, value in biggest(change, step, top):
        print(f"biggest {first * step + time:.2f} s {value:.2f}")
    print(f"repeats {repeats(change)} of {len(change)}")
    sheet(paths, step, folder.parent / f"{name}-sheet.jpg", first, box)
    if beside is not None:
        other = sorted(beside.glob("frame-?????.jpg"))[int(round((start if beside_start is None else beside_start) / step)):]
        if len(other) < 2:
            print(f"no frames in {beside} from that time", file=sys.stderr)
            return 1
        gif(paths, box, step, folder.parent / f"{name}.gif", other)
    elif wants_gif:
        gif(paths, box, step, folder.parent / f"{name}.gif")
    print(f"frames {len(paths)}, still {len(runs)}, most {max(change):.2f}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

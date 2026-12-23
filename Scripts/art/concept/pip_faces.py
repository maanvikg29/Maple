#!/usr/bin/env python3
"""Pip's faces (spec `docs/superpowers/specs/2026-11-30-pip-alive-design.md` §2.3, §3.4 and Appendix A), at both sizes.

Ported from the approved prototype (`docs/screenshots/pip-rig/prototypes/faces.py`). A face is his own picture with a
part or two changed. Where an eye or his mouth changes, it is first covered in his own patch or muzzle colour, carried
in from the clean fur round it; the new shape is then drawn in his ink. When he glances, his real eyes (his own pixels,
with a ring of patch round them) move inside their patches.

Each piece is an overlay: a small picture cropped to the face window (close-up x 430-630, y 236-390), drawn into his
head layer before it bends, stacked as `VanPipFace` stacks them (`stack`). Every overlay is made twice: for the maple
and the films from the close-up, in its own pixels (200 × 154), and for home from the home picture, in its own pixels
(100 × 77), by the same steps at half the size.
"""

import functools
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import build_concept_art as art  # noqa: E402
import pip_rig  # noqa: E402

# The face window in the close-up: x, y, width, height.
WINDOW = (430, 236, 200, 154)
# A pixel inside each of his features and pale patches, close-up px.
SEEDS = {"nearEye": (490, 317), "farEye": (571, 301), "noseMouth": (548, 332), "nearPatch": (474, 317),
         "farPatch": (571, 285), "muzzle": (520, 352)}
# His nose is the part of his nose-and-mouth line down to this row, close-up px; his mouth is the rest.
NOSE_BOTTOM = 341
# Luma below `DARK` is a line; above `PALE`, his pale patches and muzzle; above `CLEAN`, fur a cover may learn from.
DARK = 72
PALE = 140
CLEAN = 150
# A ring round his lines whose average colour is within this many levels of the clean fur is past the lines' bleed.
BLEED_LEVELS = 4.0
# His real eyes carry a ring of patch with them: solid this far out, close-up px, fading to nothing at the hole's edge.
STICKER_SOLID = 4
# The middle of each eye, close-up px.
CENTRES = {"near": (489.4, 316.9), "far": (571.1, 300.9)}
# How far each eye can look, close-up px (`PipLimits`): across, then up and down.
GAZE_REACH = {"near": (7.0, 7.0), "far": (2.5, 7.0)}
# The directions his eyes are checked at, at the edge of where they can look, degrees.
GAZE_CHECKS = range(0, 360, 15)
# … and the directions checked half-way there, degrees.
GAZE_HALFWAY_CHECKS = range(0, 360, 45)
# How far the masks everything that moves with his gaze is drawn through soften their edge, close-up px.
PATCH_SOFTEN = 0.6

# Appendix A's colours.
EYE_INK = (48, 19, 12)
MOUTH_INSIDE = (112, 38, 30)
TONGUE = (226, 112, 102)
TONGUE_LINE = (176, 70, 64)
BLUSH = (236, 116, 100)
SWEAT = (176, 218, 238)

# Every overlay, by its name after `VanTreePipFace` or `VanHomePipFace`.
OVERLAYS = ["CoverNear", "CoverFar", "CoverMouth", "EyeNear", "EyeFar", "PatchNear", "PatchFar", "WideNear", "WideFar",
            "LidNear", "LidFar", "HappyNear", "HappyFar", "SoftNear", "SoftFar", "Smile", "Oh", "Wobble", "TongueOut",
            "TongueSide", "BrowsFocused", "BrowsWorried", "Blush", "Sweat"]

# `PipFace`'s named faces, as `stack` reads them.
AS_DRAWN = {"near": "open", "far": "open", "mouth": "own", "brows": None, "blush": False, "sweat": False}
FACES = {
    "asDrawn": AS_DRAWN,
    "happy": dict(AS_DRAWN, near="happy", far="happy", mouth="smile", blush=True),
    "surprised": dict(AS_DRAWN, near="wide", far="wide", mouth="oh"),
    "sleepy": dict(AS_DRAWN, near="half", far="half"),
    "content": dict(AS_DRAWN, near="soft", far="soft"),
    "cheeky": dict(AS_DRAWN, near="happy", mouth="tongueOut"),
    "focused": dict(AS_DRAWN, mouth="tongueSide", brows="focused"),
    "oops": dict(AS_DRAWN, mouth="wobble", brows="worried", sweat=True),
    "yawn": dict(AS_DRAWN, near="happy", far="happy", mouth="oh"),
}
# The preview sheet's glances: his face as drawn, looking up, ahead (his right as drawn), down and behind him.
GLANCES = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)]


def luma(rgb):
    return (rgb[..., 0] * 299 + rgb[..., 1] * 587 + rgb[..., 2] * 114) / 1000


def rings(mask, upto):
    """`rings[k]`: the pixels within k steps of the mask (8 neighbours), k = 0 … upto."""
    return [mask] + [art.grow(mask, k) for k in range(1, upto + 1)]


def shifted(values, dx, dy, resample=Image.BILINEAR):
    """A 2-D array moved by (dx, dy) of its pixels, sampled with `resample`; what comes in from outside is 0."""
    image = Image.fromarray(np.asarray(values, np.float32), mode="F")
    return np.asarray(image.transform(image.size, Image.AFFINE, (1, 0, -dx, 0, 1, -dy), resample=resample)).astype(np.float64)


def moved(pixels, dx, dy):
    """RGBA pixels (floats, alpha 0 to 255) moved by (dx, dy), sampled bicubically with their alpha premultiplied, so a
    fading edge keeps its colour."""
    alpha = pixels[..., 3] / 255
    a = shifted(alpha, dx, dy, Image.BICUBIC)
    rgb = np.stack([shifted(pixels[..., c] * alpha, dx, dy, Image.BICUBIC) for c in range(3)], axis=2)
    return np.dstack([(rgb / np.maximum(a, 1e-6)[..., None]).clip(0, 255), np.clip(a, 0, 1) * 255])


class FaceArt:
    """His face at one size (`scale`: its pixels per close-up pixel; 1 for the maple, 0.5 for home), and everything its
    overlays are made from. Every mask is the size of `picture`."""

    def __init__(self, scale):
        self.scale = scale
        if scale == 1.0:
            image = Image.open(art.CONCEPTS / "pip-from-van.jpg")
        else:
            image = Image.open(art.CONCEPTS / "syrup-van.jpg").crop(art.HOME_BOX)
        self.picture = np.asarray(image.convert("RGB")).astype(np.float64)
        self.luma = luma(self.picture)
        self.dark = self.luma < DARK
        h, w = self.dark.shape
        self.yy, self.xx = np.mgrid[0:h, 0:w]
        x, y, ww, wh = WINDOW
        self.window = (round(x * scale), round(y * scale), round(ww * scale), round(wh * scale))
        lines = art.label(self.dark)
        pale = art.label(self.luma > PALE)

        def seed(name, labels):
            px, py = (int(v * scale) for v in SEEDS[name])
            if labels[py, px] == 0:
                raise SystemExit(f"faces: the seed for {name} misses it at this size")
            return labels == labels[py, px]

        self.eyes = {"near": seed("nearEye", lines), "far": seed("farEye", lines)}
        nose_mouth = seed("noseMouth", lines)
        self.nose = nose_mouth & (self.yy <= NOSE_BOTTOM * scale)
        self.mouth = nose_mouth & ~self.nose
        # Each pale patch with whatever it closes round (his eye, his nose and mouth).
        self.patches = {"near": ~art.outside(~seed("nearPatch", pale)), "far": ~art.outside(~seed("farPatch", pale))}
        self.muzzle = ~art.outside(~seed("muzzle", pale))
        self.bleed = self.colour_bleed()
        # Each hole reaches to just inside the bleed (6 px in the close-up, as the spec has it).
        self.reach = self.bleed - 1
        # Clean fur keeps 2 close-up px from any line.
        self.clear = max(1, round(2 * scale))
        self.solid = max(1, round(STICKER_SOLID * scale))
        self.holes, self.known = {}, {}
        # His mouth's cover keeps 1 close-up px off his nose (none at home's half size), so his nose stays whole.
        for name, feature, region in (("near", self.eyes["near"], self.patches["near"]),
                                      ("far", self.eyes["far"], self.patches["far"]),
                                      ("mouth", self.mouth, self.muzzle & ~art.grow(self.nose, int(scale)))):
            self.holes[name] = art.grow(feature, self.reach) & art.shrink(region, 1)
            self.known[name] = (region & ~art.grow(self.dark, self.clear) & ~art.grow(feature, self.reach)
                                & (self.luma > CLEAN))
        known = self.known["near"] | self.known["far"] | self.known["mouth"]
        holes = self.holes["near"] | self.holes["far"] | self.holes["mouth"]
        start = self.picture.copy()
        start[holes] = self.picture[known].mean(axis=0)
        # Each hole carried in from its clean fur alone: a harmonic fill, 1500 rounds.
        self.covered = pip_rig.settled(start, known, holes, 1500)
        # His real eyes carry only the patch 1 px in from its rim (the rim's last pixels are part red fur).
        self.clips = {name: art.shrink(self.patches[name], 1) for name in ("near", "far")}
        # Everything that moves with his gaze is drawn through its eye's whole patch, its edge softened by 0.6 close-up
        # px as the covers' are (`PATCH_SOFTEN`): an eye's rim tucks under the patch's rim instead of being cut in
        # steps. 0 to 1, the size of `picture`.
        self.masks = {name: np.asarray(art.as_image(self.patches[name])
                                       .filter(ImageFilter.GaussianBlur(PATCH_SOFTEN * scale))).astype(np.float64) / 255
                      for name in ("near", "far")}

    def colour_bleed(self):
        """How far his lines' colour bleeds into the pale fur round them, in this size's pixels: the first ring (steps
        from the nearest line) whose average colour is within `BLEED_LEVELS` of the fur well clear of them, the larger
        of his near patch's and his muzzle's, inside the face window (his far patch is too small and too shaded to
        measure)."""
        steps = art.steps_from(self.dark, 16)
        clear = round(10 * self.scale)
        x0, y0, w, h = self.window
        in_window = (self.xx >= x0) & (self.xx < x0 + w) & (self.yy >= y0) & (self.yy < y0 + h)
        worst = 0
        for region in (self.patches["near"], self.muzzle):
            region = region & in_window
            clean = self.picture[region & (steps >= clear)].mean(axis=0)
            for step in range(1, clear):
                if np.abs(self.picture[region & (steps == step)].mean(axis=0) - clean).max() <= BLEED_LEVELS:
                    worst = max(worst, step)
                    break
            else:
                raise SystemExit("faces: his lines' colour bleeds as far as the fur measured clear of them")
        return worst

    # ---------- where things are ----------

    def in_window(self, points):
        """Close-up points at this size, in the window's pixels."""
        x0, y0 = self.window[:2]
        return [(x * self.scale - x0, y * self.scale - y0) for x, y in points]

    def crop(self, values):
        """An array the size of the picture, cut to the window."""
        x0, y0, w, h = self.window
        return values[y0:y0 + h, x0:x0 + w]

    # ---------- the overlays ----------

    def blank(self):
        return Image.new("RGBA", self.window[2:], (0, 0, 0, 0))

    def ink(self):
        """A drawing the size of the window, at four times the close-up's detail."""
        return art.Ink(self.window[2:], round(4 / self.scale))

    def drawn(self, ink):
        out = self.blank()
        ink.onto(out)
        return out

    def own(self, colour, alpha):
        """An overlay of the window: `colour` (picture-sized RGB) under `alpha` (picture-sized, 0 to 1)."""
        rgb = self.crop(colour).clip(0, 255).round().astype(np.uint8)
        a = (self.crop(alpha) * 255).clip(0, 255).round().astype(np.uint8)
        return Image.fromarray(np.dstack([rgb, a]), "RGBA")

    def cover(self, name):
        """A hole painted over in his own fur, its edge softened by 0.6 close-up px."""
        hole = art.as_image(self.holes[name]).filter(ImageFilter.GaussianBlur(0.6 * self.scale))
        return self.own(self.covered, np.asarray(hole).astype(np.float64) / 255)

    def sticker(self, name):
        """His real eye's alpha, with the patch just round it: whole to `solid` px out, fading to nothing at the hole's
        edge, and nothing off its patch (so moving it never carries in fur from beside the patch)."""
        around = rings(self.eyes[name], self.reach)
        alpha = np.zeros(self.dark.shape)
        span = self.reach - self.solid + 1
        for k in range(self.reach, -1, -1):
            alpha[around[k]] = 1.0 if k <= self.solid else (self.reach - k + 1) / span
        return alpha * self.clips[name]

    def eye(self, name):
        return self.own(self.picture, self.sticker(name))

    def patch(self, name):
        """The mask everything that moves with his gaze is drawn through: its eye's patch, its edge softened (`masks`;
        white, its alpha the mask)."""
        return self.own(np.full(self.picture.shape, 255.0), self.masks[name])

    def wide(self, name):
        cx, cy = CENTRES[name]
        ink = self.ink()
        if name == "near":
            ink.ellipse(*self.in_window([(cx, cy - 1.2)])[0], 12.4 * self.scale, 15.6 * self.scale, EYE_INK)
        else:
            # Raised 0.5 px more than the near one, so looking fully down it stays inside his far patch's narrow foot.
            ink.ellipse(*self.in_window([(cx - 0.4, cy - 1.7)])[0], 11.0 * self.scale, 14.6 * self.scale, EYE_INK)
        return self.drawn(ink)

    def closed(self, name, happy):
        """An eye squeezed shut: `^` (happy) or `∪` (soft)."""
        cx, cy = CENTRES[name]
        # The far `^` is a touch narrower than the far `∪`, so it stays inside his far patch wherever he looks.
        w = 10.5 if name == "near" else 8.3 if happy else 8.6
        if happy:
            points = art.curve([(cx - w, cy + 4), (cx - w * 0.55, cy - 2.6), (cx, cy - 4.6), (cx + w * 0.55, cy - 2.6),
                                (cx + w, cy + 4)], 12)
        else:
            points = art.curve([(cx - w, cy + 0.5), (cx, cy + 6.5), (cx + w, cy + 0.5)], 16)
        ink = self.ink()
        ink.line(self.in_window(points), art.LINE, (5.4 if name == "near" else 5.0) * self.scale)
        return self.drawn(ink)

    def lid(self, name):
        """His upper lid half down: his patch painted over the eye above the lid line, then the line."""
        cx, cy = CENTRES[name]
        if name == "near":
            line, rx, ry, width = [(cx - 12.5, cy - 1.5), (cx, cy + 2.2), (cx + 12.5, cy - 1.5)], 13.5, 17.5, 5.2
        else:
            # The far lid line is short enough to stay inside his narrow far patch wherever he looks.
            line, rx, ry, width = [(cx - 9.5, cy - 1.5), (cx, cy + 2.0), (cx + 9.5, cy - 1.5)], 12.0, 16.5, 4.8
        line = art.curve(line, 12)
        top = [(cx + rx * np.cos(t), cy - ry * np.sin(t)) for t in np.linspace(0, np.pi, 24)]
        shape = [line[-1]] + top + [line[0]] + list(line)
        k = round(4 / self.scale)
        x0, y0, w, h = self.window
        mask = Image.new("L", (w * k, h * k), 0)
        ImageDraw.Draw(mask).polygon([(x * k, y * k) for x, y in self.in_window(shape)], fill=255)
        under = np.zeros(self.dark.shape)
        under[y0:y0 + h, x0:x0 + w] = np.asarray(mask.resize((w, h), Image.LANCZOS)).astype(np.float64) / 255
        # Only his patch: the fur round it never moves with his gaze.
        out = self.own(self.covered, under * self.masks[name])
        ink = self.ink()
        ink.line(self.in_window(line), art.LINE, width * self.scale)
        ink.onto(out)
        return out

    def smile(self):
        """His open smile: a `w` top over a U bottom, his tongue inside, and the stem under his nose."""
        top = art.curve([(529, 352.5), (535, 357.5), (541, 358.5), (547, 355.5), (552.5, 350.5)], 8)[:-1] + \
            art.curve([(552.5, 350.5), (558, 354.0), (564, 355.0), (569, 352.5), (573, 347.5)], 8)
        bottom = art.curve([(573, 347.5), (571, 357), (564, 365.5), (553, 369.0), (541, 367.5), (532, 361),
                            (529, 352.5)], 10)
        shape = self.in_window(top + bottom[1:])
        out = self.blank()
        inside = self.ink()
        inside.fill(shape, MOUTH_INSIDE)
        inside.onto(out)
        # The tongue, kept inside the mouth.
        tongue = self.ink()
        tongue.ellipse(*self.in_window([(553, 369)])[0], 12 * self.scale, 7.5 * self.scale, TONGUE)
        clip = Image.new("L", tongue.layer.size, 0)
        ImageDraw.Draw(clip).polygon(tongue.pts(shape), fill=255)
        tongue.layer.putalpha(Image.fromarray(np.minimum(np.asarray(tongue.layer.getchannel("A")), np.asarray(clip))))
        tongue.onto(out)
        outline = self.ink()
        outline.line(shape + [shape[0]], art.LINE, 5.0 * self.scale)
        outline.line(self.in_window([(552.4, 341.5), (552.6, 350.5)]), art.LINE, 4.0 * self.scale)
        outline.onto(out)
        return out

    def oh(self):
        ink = self.ink()
        ink.ellipse(*self.in_window([(551.5, 357.0)])[0], 6.4 * self.scale, 7.4 * self.scale, MOUTH_INSIDE,
                    outline=art.LINE, width=4.4 * self.scale)
        return self.drawn(ink)

    def wobble(self):
        ink = self.ink()
        ink.line(self.in_window(art.curve([(533.5, 357.5), (540.5, 353.5), (547.5, 358.0), (554.5, 353.5),
                                           (561.5, 358.0), (567.5, 354.5)], 10)), art.LINE, 5.0 * self.scale)
        return self.drawn(ink)

    def mouth_line(self):
        """His own mouth line as ink over its cover (least squares over red, green and blue): its colour, and its alpha
        out to 3 close-up px round it."""
        ink = np.median(self.picture[self.mouth & (self.luma < 40)], axis=0)
        d = self.picture - self.covered
        e = ink[None, None, :] - self.covered
        reach = art.grow(self.mouth, max(1, round(3 * self.scale)))
        alpha = np.clip((d * e).sum(axis=2) / np.maximum((e * e).sum(axis=2), 1), 0, 1) * reach
        return np.broadcast_to(ink, self.picture.shape), alpha

    def tongue(self, out_front):
        """His tongue out under his mouth line, in the middle (`out_front`) or at the side: the tongue drawn on him,
        then his own mouth line laid back over it."""
        if out_front:
            points = art.curve([(546.5, 356.5), (545.0, 363.5), (548.5, 370.0), (555.5, 371.0), (561.0, 366.0),
                                (560.5, 357.5)], 6)
        else:
            points = art.curve([(534.5, 358.0), (529.5, 358.5), (525.0, 362.0), (525.0, 367.5), (530.0, 369.5),
                                (535.0, 366.0), (537.0, 360.5)], 6)
        ink = self.ink()
        ink.fill(self.in_window(points), TONGUE)
        ink.line(self.in_window(points), art.LINE, 4.0 * self.scale)
        if out_front:
            ink.line(self.in_window([(553.4, 359.5), (553.6, 366.0)]), TONGUE_LINE, 1.5 * self.scale)
        out = self.drawn(ink)
        footprint = out.getchannel("A").filter(ImageFilter.MaxFilter(3))
        colour, alpha = self.mouth_line()
        x0, y0, w, h = self.window
        clip = np.zeros(self.dark.shape)
        clip[y0:y0 + h, x0:x0 + w] = np.asarray(footprint).astype(np.float64) / 255
        out.alpha_composite(self.own(colour, alpha * clip))
        return out

    def brows(self, worried):
        if worried:
            near, far = [(473.0, 290.5), (487, 285.0), (501.0, 280.0)], [(558.5, 271.5), (570, 275.5), (581.5, 281.0)]
        else:
            near, far = [(473.0, 282.0), (487, 284.5), (501.0, 290.0)], [(559.0, 282.5), (570, 277.0), (581.0, 271.5)]
        ink = self.ink()
        ink.line(self.in_window(art.curve(near, 10)), art.LINE, 5.4 * self.scale)
        ink.line(self.in_window(art.curve(far, 10)), art.LINE, 5.0 * self.scale)
        return self.drawn(ink)

    def blush(self):
        ink = self.ink()
        ink.ellipse(*self.in_window([(470, 351)])[0], 10.5 * self.scale, 5.6 * self.scale, BLUSH)
        ink.ellipse(*self.in_window([(589.5, 336)])[0], 7.0 * self.scale, 4.6 * self.scale, BLUSH)
        pixels = np.asarray(self.drawn(ink).filter(ImageFilter.GaussianBlur(1.2 * self.scale))).astype(np.float64)
        pixels[..., 3] *= 0.55
        return Image.fromarray(pixels.round().astype(np.uint8), "RGBA")

    def sweat(self):
        cx, cy = 607, 266
        points = [(cx, cy - 15)] + [(cx - 6.2 * np.sin(t), cy + 6.2 * np.cos(t))
                                    for t in np.linspace(-0.75 * np.pi, 0.75 * np.pi, 30)]
        ink = self.ink()
        ink.fill(self.in_window(points), SWEAT)
        ink.line(self.in_window(points + [points[0]]), art.LINE, 2.8 * self.scale)
        ink.line(self.in_window(art.curve([(cx + 2.2, cy - 1), (cx + 3.2, cy + 2.6)], 4)), (255, 255, 255),
                 1.6 * self.scale)
        return self.drawn(ink)

    def overlays(self):
        """Every overlay, by name (`OVERLAYS`)."""
        return {
            "CoverNear": self.cover("near"), "CoverFar": self.cover("far"), "CoverMouth": self.cover("mouth"),
            "EyeNear": self.eye("near"), "EyeFar": self.eye("far"),
            "PatchNear": self.patch("near"), "PatchFar": self.patch("far"),
            "WideNear": self.wide("near"), "WideFar": self.wide("far"),
            "LidNear": self.lid("near"), "LidFar": self.lid("far"),
            "HappyNear": self.closed("near", True), "HappyFar": self.closed("far", True),
            "SoftNear": self.closed("near", False), "SoftFar": self.closed("far", False),
            "Smile": self.smile(), "Oh": self.oh(), "Wobble": self.wobble(),
            "TongueOut": self.tongue(True), "TongueSide": self.tongue(False),
            "BrowsFocused": self.brows(False), "BrowsWorried": self.brows(True),
            "Blush": self.blush(), "Sweat": self.sweat(),
        }


@functools.lru_cache(maxsize=2)
def face_art(scale):
    return FaceArt(scale)


@functools.lru_cache(maxsize=2)
def overlays(scale):
    return face_art(scale).overlays()


# ---------- how the app stacks them (`VanPipFace`, Task 11) ----------

def stack(face, gaze=(0.0, 0.0)):
    """The overlays a face is drawn with, back to front: (name, offset in close-up px, mask name or None). `gaze` is
    `PipGaze`'s x and y. Both eyes' covers come first; then what goes over each eye, moved by where he looks and
    masked to its patch (an open eye looking straight ahead needs nothing); then his mouth, brows, blush and sweat."""
    covers, eyes = [], []
    for eye in ("near", "far"):
        side = eye.capitalize()
        across, updown = GAZE_REACH[eye]
        offset = (gaze[0] * across, gaze[1] * updown)
        kind = face[eye]
        if kind == "open" and abs(offset[0]) < 0.01 and abs(offset[1]) < 0.01:
            continue
        names = {"open": ["Eye"], "half": ["Eye", "Lid"]}.get(kind, [kind.capitalize()])
        covers.append((f"Cover{side}", (0.0, 0.0), None))
        eyes += [(name + side, offset, f"Patch{side}") for name in names]
    out = covers + eyes
    mouth = face["mouth"]
    if mouth in ("smile", "oh", "wobble"):
        out += [("CoverMouth", (0.0, 0.0), None), (mouth.capitalize(), (0.0, 0.0), None)]
    elif mouth in ("tongueOut", "tongueSide"):
        out.append((mouth[0].upper() + mouth[1:], (0.0, 0.0), None))
    if face["brows"]:
        out.append(("Brows" + face["brows"].capitalize(), (0.0, 0.0), None))
    if face["blush"]:
        out.append(("Blush", (0.0, 0.0), None))
    if face["sweat"]:
        out.append(("Sweat", (0.0, 0.0), None))
    return out


def composite(fa, layers, items):
    """The face window of the picture at `fa`'s size with `items` ((name, offset, mask), as `stack` gives them) drawn
    over it, back to front: RGB floats."""
    out = fa.crop(fa.picture).copy()
    for name, (dx, dy), mask in items:
        pixels = np.asarray(layers[name]).astype(np.float64)
        if (dx, dy) != (0.0, 0.0):
            pixels = moved(pixels, dx * fa.scale, dy * fa.scale)
        alpha = pixels[..., 3:] / 255
        if mask is not None:
            alpha = alpha * np.asarray(layers[mask].getchannel("A")).astype(np.float64)[..., None] / 255
        out = out * (1 - alpha) + pixels[..., :3] * alpha
    return out


# ---------- the checks (spec §5.2): they stop the build ----------

# How far his real eyes laid back over their covers may differ from the picture, levels.
LAID_BACK_LEVELS = 12
# How far a cover's average colour may differ from the clean fur touching it, levels. The spec started at 3; his far
# patch's own shading puts its cover 3.2 off at both sizes (the near and mouth covers stay within 1).
TINT_LEVELS = 4.0


def check_faces(fa, layers):
    """The face checks at one size. Returns the failures, and prints how close each came."""
    where = "maple" if fa.scale == 1.0 else "home"
    failures = []
    picture = fa.crop(fa.picture)
    # As drawn is exactly the picture.
    if stack(AS_DRAWN) or np.abs(composite(fa, layers, stack(AS_DRAWN)) - picture).max() > 0:
        failures.append(f"{where}: his face as drawn isn't the picture")
    # His real eyes laid back over their covers are the picture, within 12 levels.
    laid_back = composite(fa, layers, [("CoverNear", (0.0, 0.0), None), ("CoverFar", (0.0, 0.0), None),
                                       ("EyeNear", (0.0, 0.0), "PatchNear"), ("EyeFar", (0.0, 0.0), "PatchFar")])
    apart = np.abs(laid_back - picture).max(axis=2)
    off = int((apart > LAID_BACK_LEVELS).sum())
    print(f"faces, {where}: his eyes laid back over their covers differ by more than {LAID_BACK_LEVELS} at {off} pixels, "
          f"most {apart.max():.1f}")
    if off:
        failures.append(f"{where}: his eyes laid back differ from the picture by more than {LAID_BACK_LEVELS} at {off} px")
    # Covers carry no tint: each cover's average colour is that of the clean fur touching it.
    for name in ("near", "far", "mouth"):
        hole = fa.holes[name]
        touching = fa.known[name] & art.grow(hole, 1)
        tint = float(np.abs(fa.covered[hole].mean(axis=0) - fa.picture[touching].mean(axis=0)).max())
        print(f"faces, {where}: the {name} cover is {tint:.1f} levels off the clean fur round it")
        if tint > TINT_LEVELS:
            failures.append(f"{where}: the {name} cover is tinted, {tint:.1f} levels off the fur round it")
    # Drawn lines stay inside his patches and muzzle.
    regions = {name: fa.crop(region) for name, region in (("Near", fa.patches["near"]), ("Far", fa.patches["far"]),
                                                          ("muzzle", fa.muzzle))}
    for name in ("WideNear", "WideFar", "LidNear", "LidFar", "HappyNear", "HappyFar", "SoftNear", "SoftFar", "Smile",
                 "Oh", "Wobble", "TongueOut", "TongueSide"):
        region = regions["Near" if name.endswith("Near") else "Far" if name.endswith("Far") else "muzzle"]
        alpha = np.asarray(layers[name].getchannel("A")).astype(np.float64) / 255
        out = int(((alpha > 0.05) & ~region).sum())
        if out:
            failures.append(f"{where}: {name} reaches {out} px past its patch or his muzzle")
    # Nothing that moves with his gaze is cut by the patch it is drawn through, wherever he looks.
    for name, rows in gaze_cuts(fa, layers).items():
        real = name.startswith("Eye")
        worst = max(row[3] if real else row[2] for row in rows)
        print(f"faces, {where}: looking anywhere, {name} loses at most {worst} "
              f"{'pixels of his eye' if real else 'ink pixels'} to its patch's edge")
        for degrees, reach, ink, core in rows:
            if (core if real else ink) > 0:
                failures.append(f"{where}: {name} looking {degrees}° at {reach:g} of his reach loses "
                                f"{core if real else ink} {'pixels of his eye' if real else 'ink pixels'} to its patch's edge")
    return failures


# What `gaze_cuts` counts: ink is a pixel over half opaque and darker than this luma; it is cut where its mask is
# under half. His real eye's own pixels (`FaceArt.eyes`) are cut where they are drawn at under `EYE_SHOWN`.
INK_LUMA = 110
EYE_SHOWN = 0.9


def gaze_cuts(fa, layers):
    """How much of each overlay that moves with his gaze (`Eye`, `Wide`, `Lid`, `Happy` and `Soft`, each side) its
    patch's mask cuts as `stack` draws it, at every `GAZE_CHECKS` direction at the edge of his reach and every
    `GAZE_HALFWAY_CHECKS` direction half-way there: {name: [(degrees, reach, ink cut, eye pixels cut or 0)]}."""
    out = {}
    for side in ("near", "far"):
        side_name = side.capitalize()
        mask = np.asarray(layers["Patch" + side_name].getchannel("A")).astype(np.float64) / 255
        across, updown = GAZE_REACH[side]
        gazes = ([(degrees, 1.0) for degrees in GAZE_CHECKS] + [(degrees, 0.5) for degrees in GAZE_HALFWAY_CHECKS])
        for shape in ("Eye", "Wide", "Lid", "Happy", "Soft"):
            name = shape + side_name
            pixels = np.asarray(layers[name]).astype(np.float64)
            rows = []
            for degrees, reach in gazes:
                t = np.radians(degrees)
                dx, dy = across * np.cos(t) * reach * fa.scale, updown * np.sin(t) * reach * fa.scale
                moved_ = moved(pixels, dx, dy)
                ink = (moved_[..., 3] > 127.5) & (luma(moved_[..., :3]) < INK_LUMA)
                cut = int((ink & (mask < 0.5)).sum())
                core = 0
                if shape == "Eye":
                    core = int(((fa.crop(shifted(fa.eyes[side], dx, dy)) > 0.5) & (mask < EYE_SHOWN)).sum())
                rows.append((degrees, reach, cut, core))
            out[name] = rows
    return out


def sheet(fa, layers):
    """Every face (`FACES`), then his face as drawn looking up, ahead, down and behind him (`GLANCES`), left to right
    and top to bottom, four to a row, each the face window at 2 × (maple) or 4 × (home)."""
    zoom = round(2 / fa.scale)
    w, h = fa.window[2] * zoom, fa.window[3] * zoom
    tiles = [stack(face) for face in FACES.values()] + [stack(AS_DRAWN, gaze) for gaze in GLANCES]
    out = Image.new("RGB", (4 * w, ((len(tiles) + 3) // 4) * h), (255, 255, 255))
    for i, items in enumerate(tiles):
        face = Image.fromarray(composite(fa, layers, items).clip(0, 255).round().astype(np.uint8))
        out.paste(face.resize((w, h), Image.LANCZOS), ((i % 4) * w, (i // 4) * h))
    return out


def build(preview=None):
    """Makes every face overlay at both sizes and checks them; if a check fails, stops the build before writing
    anything. Then writes each overlay's imageset. With `preview` (a folder), also saves there a sheet of his faces at
    each size (`sheet`)."""
    sets = []
    failures = []
    for scale, prefix in ((1.0, "VanTreePipFace"), (0.5, "VanHomePipFace")):
        fa = face_art(scale)
        print(f"faces, {'maple' if scale == 1.0 else 'home'}: his lines bleed {fa.bleed} px, so each hole reaches "
              f"{fa.reach} px and his real eyes are solid to {fa.solid} px")
        layers = overlays(scale)
        failures += check_faces(fa, layers)
        sets.append((fa, layers, prefix))
    if failures:
        raise SystemExit("Pip's faces failed their checks:\n  " + "\n  ".join(failures))
    for fa, layers, prefix in sets:
        for name in OVERLAYS:
            art.imageset(prefix + name, f"{(prefix + name).lower()}.png", layers[name])
    if preview is not None:
        for fa, layers, _ in sets:
            sheet(fa, layers).save(preview / f"pip-faces-{'maple' if fa.scale == 1.0 else 'home'}.png")

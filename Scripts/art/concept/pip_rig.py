#!/usr/bin/env python3
"""Pip cut into the layers that bend (spec `docs/superpowers/specs/2026-11-30-pip-alive-design.md` §3), at both sizes.

He is cut once, in his close-up (`pip-from-van.jpg`). Each part is a patch of his fur closed off by his own lines, or by
one of four short cuts across his fur (where his head meets his body, his near ear's root, his near arm's shoulder and
his far arm's armpit), with the lines round it. Where two parts share a line, the one in front owns all of it, its soft
edge too, so nothing of it stays behind when they move apart. His feet keep the cut they have had since 29 Nov 2026.

Every layer is made at two sizes: for home, in the home picture's own pixels (`HOME_BOX`, half the close-up's size);
for the maple, in the close-up's own pixels (`PIP_BOX`). Laid back together at rest, in the order the app draws them,
they are him (`check_at_rest`). Under what can move off it, each layer is painted on in his own fur (`fill_regions`),
so nothing shows through when he bends.

The bend itself is here too, as the shader does it (`forward`, `source`), with the checks that stop the build: no fold,
no tear, no crack at his limits. The bend's numbers are written out for MapleCore and the shader (`write_generated`).
"""

import functools
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import build_concept_art as art  # noqa: E402

# The cuts across his fur, measured on the close-up: each a straight wall of the given width, going with its part.
HEAD_SEAM = [(413, 388), (430, 396), (450, 401), (475, 404), (500, 405), (520, 404), (538, 401)]
EAR_SEAM = [(404, 259), (456, 230)]
SHOULDER_CUT = [(388, 483), (447, 439)]
FAR_ARM_CUT = [(568, 396), (578, 404)]
CUTS = {"head": (HEAD_SEAM, 3), "nearEar": (EAR_SEAM, 3), "nearArm": (SHOULDER_CUT, 5), "farArm": (FAR_ARM_CUT, 3)}
# The cuts are made inside this box, so a patch can't leak round the outside of him.
CUT_BOX = (330, 140, 690, 600)
# A point inside each part's own patch of fur, and how far its lines reach from it.
SEEDS = {"nearEar": (440, 214), "head": (500, 250), "nearArm": (430, 495), "farArm": (615, 410), "farEar": (530, 195),
         "tail": (250, 250)}
REACH = {"nearEar": 9, "head": 10, "nearArm": 9, "farArm": 9, "farEar": 9, "tail": 10}
# The parts in front take their lines first: his near ear over his head, his head over his arms, his arms over his
# body. His body then takes the lines it shares with his far ear and tail, which lie behind it.
CLAIM_ORDER = ["nearEar", "head", "nearArm", "farArm"]
# The parts that are cut, back to front. "farArm" is his far arm reaching out, as the picture has it.
CUT = ["tail", "farEar", "body", "farArm", "nearArm", "head", "nearEar"]
# Every layer, back to front as the app draws them: "farArmRest" is his far arm hanging at his side, drawn
# (`draw_home_far_arm`, `session_scene.draw_tree_far_arm`); the feet are the pieces they have been.
ORDER = ["tail", "farEar", "footFar", "body", "farArmRest", "farArm", "footNear", "nearArm", "head", "nearEar"]
# Where two lines meet at a part's root, the part in front takes both; these go back to the part whose line they are,
# so nothing of another part's line moves with it: {what: (polygon, owner, from)}. The end of his tail's top line where
# it runs into his near ear; the start of his head's top outline where it leaves his near ear's root; and the start of
# his far arm's top outline where it leaves his cheek, which would stay on his cheek as a spike when the arm hangs.
HANDED_ON = {"tailLineAtEar": ([(384, 176), (403, 176), (396.5, 193), (384, 193)], "tail", "nearEar"),
             "headLineAtEar": ([(456, 203), (470, 203), (470, 219), (457.5, 219), (453.5, 211)], "head", "nearEar"),
             "armLineAtCheek": ([(593, 378), (604, 378), (604, 396), (578, 396), (578, 393), (581.5, 390.5),
                                 (584.5, 387.5), (589, 383)], "farArm", "head")}
# Each layer's asset, after `VanHomePip` or `VanTreePip`.
NAMES = {"tail": "Tail", "farEar": "EarFar", "footFar": "FootFar", "body": "Body", "farArmRest": "ArmFar",
         "farArm": "ArmFarOut", "footNear": "FootNear", "nearArm": "ArmNear", "head": "Head", "nearEar": "EarNear"}


def wall(points, width):
    """A straight cut across his fur, as a mask in the close-up."""
    image = Image.new("L", (880, 880), 0)
    ImageDraw.Draw(image).line(points, fill=255, width=width)
    return np.asarray(image) > 0


def one_piece(parts, him):
    """Each part as one piece: any scrap of a part cut off from the rest of it goes to the part it touches most."""
    while True:
        moved = False
        for name in list(parts):
            pieces = art.label(parts[name])
            sizes = np.bincount(pieces.ravel())
            sizes[0] = 0
            for scrap in np.nonzero(sizes)[0]:
                if scrap == sizes.argmax():
                    continue
                bit = pieces == scrap
                ring = art.grow(bit, 1) & ~bit & him
                best = max((other for other in parts if other != name), key=lambda other: int((ring & parts[other]).sum()))
                parts[name] &= ~bit
                parts[best] |= bit
                moved = True
        if not moved:
            return parts


@functools.lru_cache(maxsize=1)
def layer_masks():
    """Pip's parts in his close-up (880 × 880), each a mask. The parts in `CUT` split him with nothing over and nothing
    left, each in one piece; "footNear" and "footFar" are his feet as they have been cut since 29 Nov 2026, each
    reaching 2 pixels past its line into his body, which stops at the line. "pip" is his outline as the maple draws him
    (`pip_mask`), "homePip" as home does (evened out where the rug's fringe touches his tail, as `home_masks` has it):
    the parts cover both, and each size takes its own. Made once; callers don't change them."""
    src = Image.open(art.CONCEPTS / "pip-from-van.jpg").convert("RGB")
    a = np.asarray(src).astype(np.int32)
    luma = (a[..., 0] * 299 + a[..., 1] * 587 + a[..., 2] * 114) // 1000
    dark = luma < 72
    # A line's soft edge: the pixels beside it darker than his fur.
    soft = dark | (art.grow(dark, 2) & (luma < 104))
    pip = art.pip_mask(src)
    home_pip = np.asarray(art.as_image(pip).filter(ImageFilter.GaussianBlur(3))) > 127
    him = pip | home_pip
    walls = {name: wall(points, width) for name, (points, width) in CUTS.items()}
    every_wall = np.zeros(pip.shape, bool)
    for w in walls.values():
        every_wall |= w
    x0, y0, x1, y1 = CUT_BOX
    patches = art.label((~dark & ~every_wall & pip)[y0:y1, x0:x1])
    whole = art.label(~dark)

    def patch(name):
        """The part's own patch of fur."""
        x, y = SEEDS[name]
        if name not in walls:
            return whole == whole[y, x]
        fill = np.zeros(pip.shape, bool)
        fill[y0:y1, x0:x1] = patches == patches[y - y0, x - x0]
        return fill

    def closed(name):
        """The part's patch of fur, its lines as far as they reach, its own cut, and anything they enclose."""
        fill = patch(name)
        mask = fill | (soft & art.grow(fill, REACH[name]))
        if name in walls:
            mask |= walls[name] & art.grow(fill, 3)
        return mask | ~art.outside(~mask)

    near_foot, far_foot = art.polygon(art.NEAR_FOOT), art.polygon(art.FAR_FOOT)
    taken = (near_foot | far_foot) & him
    parts = {}
    # Where his cheek's outline runs into the top of his far arm's, his cheek keeps only the line within 7 pixels of its
    # own fur, so nothing of the arm's outline is left on his cheek when the arm hangs at his side.
    to_arm, to_head = art.steps_from(patch("farArm"), 24), art.steps_from(patch("head"), 24)
    nearer_arm = (to_arm <= REACH["farArm"]) & ((to_arm < to_head) | (to_head > 7))
    for name in CLAIM_ORDER:
        mine = closed(name)
        if name == "head":
            mine &= ~(soft & nearer_arm)
        # The soft edge of its lines on the far side goes with it too.
        mine = (mine | (soft & art.grow(mine, 3))) & him & ~taken
        parts[name] = mine
        taken |= mine
    behind = (closed("tail") | closed("farEar")) & him & ~taken
    rest = him & ~soft & ~taken & ~behind
    pieces = art.label(rest)
    sizes = np.bincount(pieces.ravel())
    sizes[0] = 0
    fur = pieces == sizes.argmax()
    # His body keeps the lines it shares with his far ear and tail: they are its outline, drawn over them.
    body = (him & ~taken & ~behind) | (behind & soft & art.grow(fur, 12))
    body = (body | (soft & art.grow(body, 3))) & him & ~taken
    parts["body"] = body
    taken |= body
    parts["farEar"] = closed("farEar") & him & ~taken
    taken |= parts["farEar"]
    parts["tail"] = him & ~taken
    # Lines that meet at a root go with the part whose line they are, not the part in front that took them.
    for name, (points, owner, giver) in HANDED_ON.items():
        moved = parts[giver] & art.polygon(points)
        parts[giver] &= ~moved
        parts[owner] |= moved
    parts = one_piece(parts, him)
    out = {name: parts[name] for name in CUT}
    out["footNear"] = home_pip & art.grow(near_foot, 2)
    out["footFar"] = home_pip & art.grow(far_foot, 2)
    out["pip"] = pip
    out["homePip"] = home_pip
    return out


def exact_alpha(share, whole, fixed):
    """How much of a pixel the layer that owns it covers (0 to 1), so that with the `fixed` layers (alphas kept as they
    are: his feet) the pixel comes out as `whole`, in any order: where a fixed layer already covers part of it, the
    owner covers only what's left. Inside him, where `whole` is 1, the owner is solid, so it backs what lies over it."""
    through = np.ones_like(whole)
    for alpha in fixed:
        through = through * (1 - alpha)
    rest = np.clip(1 - (1 - whole) / np.maximum(through, 1e-6), 0, 1)
    return np.where(whole >= 1, 1.0, rest) * share


def spread_owners(own, where):
    """Every pixel of `where` that no layer owns yet goes to the layer owning the pixel nearest it (the later one in
    `own` on a tie), out to 4 pixels."""
    names = list(own)
    owned = {name: own[name].copy() for name in names}
    free = where.copy()
    for name in names:
        free &= ~owned[name]
    for _ in range(4):
        if not free.any():
            break
        for name in reversed(names):
            gain = art.grow(owned[name], 1) & free
            owned[name] |= gain
            free &= ~gain
    return owned


class Size:
    """One size Pip is drawn at, and what his layers are made of there: `picture` (his pixels, RGB, float), `whole`
    (his alpha as one piece, 0 to 1), `fixed` (his feet's alphas, as they are drawn), `own` (which layer owns each
    pixel), `box` (the close-up pixels it covers) and `scale` (its pixels per close-up pixel)."""

    def __init__(self, picture, whole, fixed, box, scale, pip):
        self.picture = np.asarray(picture.convert("RGB")).astype(np.float64)
        self.whole = whole
        self.fixed = fixed
        self.box = box
        self.scale = scale
        self.shape = whole.shape
        masks = layer_masks()
        size = (whole.shape[1], whole.shape[0])
        order = [name for name in ORDER if name in CUT]
        cover = np.stack([self.small(masks[name] & pip) for name in order])
        # Each pixel goes to the layer with most of it; the one drawn later wins a tie.
        best = (cover + np.arange(len(order))[:, None, None] * 1e-3).argmax(axis=0)
        some = cover.max(axis=0) > 0
        feet = self.small((art.polygon(art.NEAR_FOOT) | art.polygon(art.FAR_FOOT)) & pip)
        own = {name: some & (best == i) for i, name in enumerate(order)}
        # Deep in a foot, only the foot; everywhere else with any of him, one owner.
        self.own = spread_owners(own, (whole > 0) & (feet < 1))
        assert size == (self.picture.shape[1], self.picture.shape[0])

    def small(self, mask):
        """A close-up mask at this size, as the share of each pixel it covers (0 to 1)."""
        size = (self.shape[1], self.shape[0])
        return np.asarray(art.as_image(mask).crop(self.box).resize(size, Image.BOX)).astype(np.float64) / 255

    def at(self, points):
        """Close-up points at this size."""
        return [((x - self.box[0]) * self.scale, (y - self.box[1]) * self.scale) for x, y in points]


@functools.lru_cache(maxsize=1)
def tree_size():
    """The maple's size: the close-up's own pixels in `PIP_BOX`."""
    masks = layer_masks()
    whole_image = art.pip_cutout().crop(art.PIP_BOX)
    whole = np.asarray(whole_image.getchannel("A")).astype(np.float64) / 255
    feet = art.pip_alone_in_pieces()
    fixed = [np.asarray(feet[k].getchannel("A")).astype(np.float64) / 255 for k in ("near", "far")]
    return Size(whole_image, whole, fixed, art.PIP_BOX, 1.0, masks["pip"])


@functools.lru_cache(maxsize=1)
def home_size():
    """Home's size: the home picture's own pixels in `HOME_BOX`, half the close-up's."""
    masks = layer_masks()
    van = Image.open(art.CONCEPTS / "syrup-van.jpg").convert("RGB")
    whole = np.asarray(art.small(masks["homePip"])).astype(np.float64) / 255
    fixed = [np.asarray(art.small(masks[k])).astype(np.float64) / 255 for k in ("footNear", "footFar")]
    return Size(van.crop(art.HOME_BOX), whole, fixed, (0, 0, 880, 880), 0.5, masks["homePip"])


# ---------- fills (spec §3.3): his own fur, painted under what can move off it ----------

# His tail's top outline beside his ear, measured where it shows (x 370-397: y 174.5 -> 191.5), carried on as it curves
# down behind his head; and how far his tail carries on behind his head and body.
TAIL_EDGE = [(382, 179.5), (391, 184.5), (400, 189.5), (410, 195.5), (420, 203), (430, 212), (439, 224), (446, 240),
             (451, 260), (454, 284), (456, 310)]
TAIL_BEHIND = [(456, 330), (440, 420), (420, 520), (400, 610), (290, 610), (290, 172)]
# His head's outline carried on under his near ear.
HEAD_UNDER_EAR = [(397, 262), (410, 236), (432, 219), (452, 211), (464, 209.5)]
# His neck's sides carried up under his head.
NECK_SIDES = [[(388, 386), (389, 360), (394, 332)], [(570, 398), (577, 372), (580, 346)]]
# His body's side, carried on along the line his far arm shares with it (measured: the middle of that line).
FAR_ARM_SIDE = [(572, 396), (573, 400), (576, 410), (579.5, 420), (583.5, 430), (586.5, 440), (590.5, 450), (594.5, 461),
                (596.5, 468)]
# His far arm hanging: its inner line, measured where it starts (maple x 571-575 from y 416, home x 567-571 from y 422),
# carried up to where his cheek's outline meets his far side (y 391), and its width; the two sizes' arms are drawn
# apart, so each has its own.
FAR_ARM_REST_LINE = {"maple": ([(574.5, 389), (574, 404), (573, 416), (573, 426)], 4.5),
                     "home": ([(570, 387), (569.5, 404), (569.5, 416), (569.5, 428)], 5.0)}
# The width of each carried line, close-up px.
CARRIED = {"tail": 9, "neck": 9, "head": 9, "farArm": 6.5}
# Fills go only where he is solid as one piece, so they never show at rest.
FILL_INSIDE = 0.98
# Every layer is painted on for this many of its own pixels under the layers in front of it, along where they meet,
# so nothing shows through between them however the GPU samples them.
BACKING = 2
# How far his lines' colour bleeds into the fur round them, close-up px: fills learn only from fur past it.
LINE_BLEED = 5


def box_blur(values, r):
    """Each value the mean of the (2r + 1)² square round it (edges carried on)."""
    for axis in (0, 1):
        pad = [(r + 1, r) if i == axis else (0, 0) for i in range(values.ndim)]
        c = np.cumsum(np.pad(values, pad, mode="edge"), axis=axis)
        n = c.shape[axis]
        values = (np.take(c, range(2 * r + 1, n), axis=axis) - np.take(c, range(0, n - 2 * r - 1), axis=axis)) / (2 * r + 1)
    return values


def grown(mask, r):
    """The mask grown by `r` pixels each way, over a square as `art.grow` does, quick for any `r`."""
    return box_blur(mask.astype(np.float64), r) > 0


def convex_hull(mask):
    """The smallest convex shape holding every pixel of the mask, as a mask (monotone chain over pixel corners)."""
    ys, xs = np.nonzero(mask)
    corners = set()
    for dx in (0, 1):
        for dy in (0, 1):
            corners |= set(zip((xs + dx).tolist(), (ys + dy).tolist()))
    points = sorted(corners)

    def half(points):
        chain = []
        for p in points:
            while len(chain) >= 2 and ((chain[-1][0] - chain[-2][0]) * (p[1] - chain[-2][1])
                                       - (chain[-1][1] - chain[-2][1]) * (p[0] - chain[-2][0])) <= 0:
                chain.pop()
            chain.append(p)
        return chain

    hull = half(points)[:-1] + half(points[::-1])[:-1]
    # Pixel (x, y) covers the square from corner (x, y) to (x + 1, y + 1): a pixel is in the hull if its centre is.
    image = Image.new("L", (mask.shape[1] * 2, mask.shape[0] * 2), 0)
    ImageDraw.Draw(image).polygon([(2 * x, 2 * y) for x, y in hull], fill=255)
    return np.asarray(image)[1::2, 1::2] > 0


@functools.lru_cache(maxsize=1)
def belly_seen():
    """His belly's pale patch where it shows in the close-up, as a mask."""
    yy, xx = np.mgrid[0:880, 0:880]
    src = np.asarray(Image.open(art.CONCEPTS / "pip-from-van.jpg").convert("RGB")).astype(np.int32)
    luma = (src[..., 0] * 299 + src[..., 1] * 587 + src[..., 2] * 114) // 1000
    return (luma > 175) & (yy > 420) & (yy < 600) & (xx > 440) & (xx < 600) & layer_masks()["pip"]


@functools.lru_cache(maxsize=1)
def fill_regions():
    """Where each layer is painted on under the layers in front of it, in the close-up (spec §3.3): {layer: [(region,
    lines, pale, shape, keeps)]}, where `lines` are the lines carried through it ((points, width)), `pale`, if not None,
    is the part painted in his belly's pale fur instead of the layer's own, and `shape`, if not None, is the shape the
    lines are the edge of: past the lines' middle the layer is nothing but the lines, as opaque as their ink, or, if
    `keeps`, in the lines' colour but as opaque as the fill was (it backs a gap that opens there). Made once; callers
    don't change them."""
    masks = layer_masks()
    yy, xx = np.mgrid[0:880, 0:880]
    head, body, near_ear = masks["head"], masks["body"], masks["nearEar"]
    near_arm, far_arm, far_ear = masks["nearArm"], masks["farArm"], masks["farEar"]
    # His neck under his head, between his neck's sides carried up.
    left = 388 + (386 - yy) * (6 / 54)
    right = 570 + (398 - yy) * (10 / 52)
    neck_shape = (yy > 330) & (xx > left) & (xx < right)
    # Under his near arm: his body, with his belly's pale patch carried on under his paw. The patch is an oval, so
    # where his paw hides it, it is the smallest convex shape round all of it that shows.
    belly = convex_hull(belly_seen()) & masks["pip"]
    # Under his far arm: his body's side carried on along the line the arm shares with it, and the fur at its armpit.
    # It goes on past the line's middle: his hanging arm swings off it, and the gap that opens between them is backed
    # by it (`check_cracks`), so there it keeps its alpha but takes the line's colour, and no fur shows past his side.
    side = art.polygon([(560, 386), (576, 386)] + [(x + 2.5, y) for x, y in FAR_ARM_SIDE[1:]] + [(560, 468)])
    side_shape = art.polygon([(560, 386), (576, 386)] + art.curve(FAR_ARM_SIDE[1:], 6) + [(560, 468)])
    # Behind his head, near ear and body: his tail carried on, up to its top outline.
    tail_shape = art.polygon(art.curve(TAIL_EDGE, 8) + TAIL_BEHIND)
    # Under his near ear: his head, up to its outline carried on.
    head_shape = art.polygon(art.curve(HEAD_UNDER_EAR, 8) + [(HEAD_UNDER_EAR[-1][0], 300), (397, 300)])
    return {
        "body": [(head & neck_shape, [(points, CARRIED["neck"]) for points in NECK_SIDES], None, neck_shape, False),
                 (near_arm, [], belly, None, False),
                 (far_arm & side, [(art.curve(FAR_ARM_SIDE, 6), CARRIED["farArm"])], None, side_shape, True)],
        "tail": [((head | near_ear | body) & tail_shape, [(art.curve(TAIL_EDGE, 8), CARRIED["tail"])], None,
                  tail_shape, False)],
        "head": [(near_ear & head_shape, [(art.curve(HEAD_UNDER_EAR, 8), CARRIED["head"])], None, head_shape,
                  False)],
        "farEar": [(head & grown(far_ear, 22), [], None, None, False)],
    }


def continued(rgb, known, region, scale):
    """`region` painted by spreading the colours of `known` into it, nearest first (radii in close-up px × `scale`)."""
    out = rgb.copy()
    done = known.copy()
    acc = rgb * known[..., None]
    for radius in (2, 3, 5, 8, 12, 18, 27, 40):
        r = max(1, round(radius * scale))
        num, den = acc.copy(), known.astype(np.float64)
        for _ in range(3):
            num, den = box_blur(num, r), box_blur(den, r)
        ok = region & ~done & (den > 0.02)
        out[ok] = num[ok] / den[ok][..., None]
        done |= ok
    # Anything still out of reach takes the colours' middle.
    out[region & ~done] = np.median(rgb[known], axis=0)
    return out


def settled(rgb, known, region, rounds):
    """`region` evened out against `known` round it, so it meets it without a seam: each round every pixel of it takes
    the mean of its four neighbours in `known` or `region` (others don't count)."""
    ys, xs = np.nonzero(region)
    if not len(xs):
        return rgb
    y0, y1, x0, x1 = ys.min() - 1, ys.max() + 2, xs.min() - 1, xs.max() + 2
    pad = ((1, 1), (1, 1))
    window = (slice(max(y0, 0), y1), slice(max(x0, 0), x1))
    values = np.pad(rgb[window], pad + ((0, 0),))
    todo = np.pad(region[window], pad)
    counts = np.pad((known | region)[window], pad).astype(np.float64)
    for _ in range(rounds):
        total = np.zeros_like(values)
        weight = np.zeros(counts.shape)
        for shift in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            total += np.roll(values * counts[..., None], shift, (0, 1))
            weight += np.roll(counts, shift, (0, 1))
        values[todo] = total[todo] / np.maximum(weight[todo], 1e-9)[..., None]
    out = rgb.copy()
    out[window] = values[1:-1, 1:-1]
    return out


def in_front(size, name):
    """The pixels at `size` owned by the cut layers drawn in front of `name`."""
    front = np.zeros(size.shape, bool)
    for other in ORDER[ORDER.index(name) + 1:]:
        if other in CUT:
            front |= size.own[other]
    return front


def ink(size, lines):
    """`lines` ((points, width) in the close-up) drawn at `size` in his lines' colour: RGBA, 0 to 255, as floats."""
    pen = art.Ink((size.shape[1], size.shape[0]))
    for points, width in lines:
        pen.line(size.at(points), art.LINE, width * size.scale)
    drawn = Image.new("RGBA", (size.shape[1], size.shape[0]), (0, 0, 0, 0))
    pen.onto(drawn)
    return np.asarray(drawn).astype(np.float64)


def carried(size, name):
    """Each region of `name`'s fills that carries lines, at `size`: (here, past, line, keeps), where `here` is the
    region painted, `past` (None if the region has no `shape`) the pixels beyond the lines' middle where the layer may
    be nothing but the lines (not its own pixels, nor its other fills and their strips: near the lines, or, if the
    region `keeps` its alpha there, anywhere it and its strip reach), `line` the lines' ink (`ink`) and `keeps` as in
    `fill_regions`."""
    front, inside = in_front(size, name), size.whole >= FILL_INSIDE
    heres = [((size.small(region) >= 0.5) & front & inside, lines, shape, keeps)
             for region, lines, _, shape, keeps in fill_regions().get(name, [])]
    out = []
    for i, (here, lines, shape, keeps) in enumerate(heres):
        if not lines:
            continue
        others = np.zeros(size.shape, bool)
        for j, (there, _, _, _) in enumerate(heres):
            if j != i:
                others |= there
        line = ink(size, lines)
        reach = grown(here, BACKING + 1) if keeps else grown(line[..., 3] > 0, BACKING + 1)
        past = None if shape is None else (~(size.small(shape) >= 0.5) & ~size.own[name] & reach
                                           & ~grown(others, BACKING))
        out.append((here, past, line, keeps))
    return out


@functools.lru_cache(maxsize=2)
def layer_images(size):
    """Every cut layer at `size`, as RGBA images: his own pixels under each layer's exact alpha, and its fills, solid,
    under the layers in front of it (`fill_regions` and a strip `BACKING` pixels wide along where they meet), with
    their carried lines. Past a carried line's middle the layer is nothing but the line, as opaque as its ink."""
    regions = fill_regions()
    luma = (size.picture[..., 0] * 299 + size.picture[..., 1] * 587 + size.picture[..., 2] * 114) / 1000
    inside = size.whole >= FILL_INSIDE
    # Fills are carried in from fur clear of his lines, whose colour bleeds a few pixels into the fur round them.
    clear = ~grown(luma < 72, max(1, round(LINE_BLEED * size.scale)))
    # The pale patch's edge is blended over this many pixels each way.
    feather = 1
    out = {}
    for name in CUT:
        own = size.own[name]
        front = in_front(size, name)
        rgb = size.picture.copy()
        solid = np.zeros(size.shape, bool)
        # Only his plain fur close by is carried in: pale stripes and patches further off would lighten it.
        fur = own & inside & (luma > 90) & (luma < 150) & clear
        # Its own pixels a fill is evened out against: everything clear of its lines.
        edge = own & (luma > 104) & clear
        rounds = round(300 * size.scale)
        for region, lines, pale, _, _ in regions.get(name, []):
            here = (size.small(region) >= 0.5) & front & inside
            near = fur & grown(here, max(1, round(30 * size.scale)))
            furred = settled(np.where(here[..., None], continued(rgb, near, here, size.scale), rgb), edge, here, rounds)
            if pale is not None:
                # His belly's pale fur, evened out against his own, blended into the fur round it over a few pixels.
                in_pale = size.small(pale) >= 0.5
                patch = here & in_pale
                start = rgb.copy()
                start[patch] = np.median(size.picture[in_pale & own & (luma > 175)], axis=0)
                pale_rgb = settled(start, edge, patch, rounds)
                reach = grown(patch, feather + 1) & here
                pale_rgb = np.where(reach[..., None], continued(pale_rgb, patch, reach, size.scale), pale_rgb)
                weight = np.clip(box_blur(patch.astype(np.float64), feather), 0, 1)[..., None] * here[..., None]
                furred = furred * (1 - weight) + pale_rgb * weight
            rgb = np.where(here[..., None], furred, rgb)
            solid |= here
        strip = grown(own | solid, BACKING) & front & inside & ~solid
        if strip.any():
            near = fur & grown(strip, max(1, round(30 * size.scale)))
            rgb = np.where(strip[..., None], continued(rgb, near, strip, size.scale), rgb)
            solid |= strip
        alpha = np.where(solid, 1.0, exact_alpha(own.astype(np.float64), size.whole, size.fixed))
        for here, past, line, keeps in carried(size, name):
            cover = line[..., 3] / 255
            # The line is drawn whole over the fill and its strip. Past its middle there is only the line: wherever it
            # lies under the layers in front, as opaque as its ink, and in his lines' colour over the strip, which
            # backs where his outlines meet (`check_cracks`); nothing else of the fill beyond it. A region that keeps
            # its alpha past the line keeps it all, in the line's colour.
            beyond = np.zeros(size.shape, bool) if past is None or keeps else past & (cover > 0) & front & inside
            mix = (cover * (here | strip | beyond))[..., None]
            rgb = rgb * (1 - mix) + line[..., :3] * mix
            if past is not None and keeps:
                rgb[past] = art.LINE
            elif past is not None:
                rgb[past] = art.LINE
                alpha[past] = np.where(strip[past], 1.0, np.where(beyond[past], np.minimum(cover[past], 1.0), 0.0))
        out[name] = Image.fromarray(np.dstack([rgb.clip(0, 255).round().astype(np.uint8),
                                               np.round(alpha * 255).astype(np.uint8)]), "RGBA")
    return out


def far_arm_rest(size):
    """His far arm hanging at his side, drawn alone at `size`: the maple's as `session_scene` draws it, home's in the
    fur of the reaching arm's own patch (`home_arm_patch`); with its inner line carried up to his armpit
    (`FAR_ARM_REST_LINE`), so his far side is one line from his cheek down."""
    if size.scale == 1.0:
        import session_scene
        arm = session_scene.tree_far_arm(art.pip_alone())
    else:
        arm = art.home_far_arm(art.home_arm_patch(layer_images(size)["farArm"])[2])
    arm = arm.convert("RGBA")  # a copy: the drawers may keep theirs
    points, width = FAR_ARM_REST_LINE[where_of(size)]
    pen = art.Ink(arm.size)
    pen.line(size.at(points), art.LINE, width * size.scale)
    pen.onto(arm)
    return arm


def every_layer(size):
    """Every layer at `size`, as RGBA images in `ORDER`: the cut ones, his far arm hanging, and his feet."""
    out = dict(layer_images(size))
    out["farArmRest"] = far_arm_rest(size)
    if size.scale == 1.0:
        feet = art.pip_alone_in_pieces()
        out["footNear"], out["footFar"] = feet["near"], feet["far"]
    else:
        van = Image.open(art.CONCEPTS / "syrup-van.jpg").convert("RGB")
        masks = layer_masks()
        out["footNear"], out["footFar"] = (art.home_piece(van, masks[k]) for k in ("footNear", "footFar"))
    return {name: out[name] for name in ORDER}


def stacked(layers, size, hand_out=True):
    """His layers laid back together at rest, back to front, over white, his far arm reaching out (`hand_out`) or
    hanging at his side: RGB, 0 to 255."""
    out = Image.new("RGBA", (size.shape[1], size.shape[0]), (255, 255, 255, 255))
    for name in ORDER:
        if name != ("farArmRest" if hand_out else "farArm"):
            out.alpha_composite(layers[name])
    return np.asarray(out.convert("RGB")).astype(np.int32)


def whole_picture(size):
    """Him as the picture has him, as one piece at `size`: RGBA."""
    if size.scale == 1.0:
        return art.pip_alone()
    van = Image.open(art.CONCEPTS / "syrup-van.jpg").convert("RGB")
    out = van.crop(art.HOME_BOX).convert("RGBA")
    out.putalpha(art.small(layer_masks()["homePip"]))
    return out


def check_at_rest(layers, size):
    """At rest, his far arm reaching out as the picture has it, his layers laid back together are him: within 12 levels
    at every pixel, over white. Returns the failures, and prints how close they came."""
    white = Image.new("RGBA", (size.shape[1], size.shape[0]), (255, 255, 255, 255))
    white.alpha_composite(whole_picture(size))
    want = np.asarray(white.convert("RGB")).astype(np.int32)
    apart = np.abs(stacked(layers, size) - want).max(axis=2)
    where = "maple" if size.scale == 1.0 else "home"
    off = int((apart > 12).sum())
    print(f"{where}: his layers laid back together differ from him by more than 12 at {off} pixels, most {int(apart.max())}")
    return [f"{where}: at rest his layers differ from him by more than 12 at {off} pixels"] if off else []


# ---------- the bend (spec §3.1, as amended by the plan's rulings): what the shader and `PipBend` do ----------

# Measured on the close-up, in its pixels. These numbers are written out for MapleCore and the shader (`write_generated`).
NECK = (482.0, 398.0)
WAIST = (480.0, 600.0)
# Where his head meets his body, left to right; his head is inside it closed by two points at `SEAM_TOP`.
SEAM = [(250.0, 360.0), (330.0, 372.0), (388.0, 383.0), (413.0, 388.0), (430.0, 396.0), (450.0, 401.0), (475.0, 404.0),
        (500.0, 405.0), (520.0, 404.0), (538.0, 401.0), (560.0, 391.0), (580.0, 374.0), (598.0, 352.0), (606.0, 335.0),
        (660.0, 290.0)]
SEAM_TOP = -1000.0
HEAD_BAND_MIN = 56.0
HEAD_BAND_PER_DISTANCE = 0.6
HEAD_BAND_BELOW = 0.32
CHEST_LOW = 640.0
CHEST_HIGH = 470.0
# Each limb: its root, the axis it points along from there, and where along that its turn starts and ends.
LIMBS = {"tail": ((314.0, 588.0), (0.1597, -0.9872), -20.0, 320.0),
         "farEar": ((530.8, 218.0), (0.3575, -0.9339), -4.0, 34.0),
         "nearEar": ((430.0, 244.5), (-0.4871, -0.8734), -4.0, 34.0),
         "nearArm": ((417.5, 461.0), (0.6247, 0.7809), -10.0, 70.0),
         "farArm": ((573.0, 400.0), (0.9284, 0.3716), -6.0, 60.0),
         "farArmRest": ((581.0, 386.0), (0.041, 0.999), -6.0, 60.0)}
SOURCE_STEPS = 12
# `PipLimb`, in the order of its raw values.
PIP_LIMB = ["none", "tail", "farEar", "nearEar", "nearArm", "farArm", "farArmRest"]
# Which limb bends each layer, and which of his body's angles turns it (both far arms turn with `farArm`).
LAYER_LIMB = {"tail": "tail", "farEar": "farEar", "footFar": "none", "body": "none", "farArmRest": "farArmRest",
              "farArm": "farArm", "footNear": "none", "nearArm": "nearArm", "head": "none", "nearEar": "nearEar"}
LIMB_ANGLE = {"none": None, "tail": "tail", "farEar": "farEar", "nearEar": "nearEar", "nearArm": "nearArm",
              "farArm": "farArm", "farArmRest": "farArm"}
# His limits, degrees (spec §2.1).
LIMITS = {"chest": 4.0, "head": 9.0, "nearEar": 14.0, "farEar": 14.0, "nearArm": 25.0, "farArm": 25.0, "tail": 10.0}
# The limit poses the GPU check compares (plan, "Limit poses"): name, then the angles set, degrees.
LIMIT_POSES = [("rest", {}), ("head-9", {"head": -9.0}), ("head+9", {"head": 9.0}),
               ("chest-4-head-9", {"chest": -4.0, "head": -9.0}), ("chest+4-head+9", {"chest": 4.0, "head": 9.0}),
               ("ears-14", {"nearEar": -14.0, "farEar": -14.0}), ("ears+14", {"nearEar": 14.0, "farEar": 14.0}),
               ("limbs-", {"nearArm": -25.0, "farArm": -25.0, "tail": -10.0}),
               ("limbs+", {"nearArm": 25.0, "farArm": 25.0, "tail": 10.0})]


def smootherstep(edge0, edge1, v):
    """0 at `edge0`, 1 at `edge1` (either way round), smooth with no crease: 6s⁵ − 15s⁴ + 10s³."""
    s = np.clip((v - edge0) / (edge1 - edge0), 0, 1)
    return s * s * s * (s * (s * 6 - 15) + 10)


def turned(x, y, about, angle):
    """Points turned clockwise as drawn (y down) by `angle` radians about `about`."""
    c, s = np.cos(angle), np.sin(angle)
    dx, dy = x - about[0], y - about[1]
    return about[0] + c * dx - s * dy, about[1] + s * dx + c * dy


def above_seam(x, y):
    """Whether each point is on his head's side of the seam: inside the seam closed by two points at `SEAM_TOP`
    (even-odd rule, edges in order)."""
    polygon = SEAM + [(SEAM[-1][0], SEAM_TOP), (SEAM[0][0], SEAM_TOP)]
    inside = np.zeros(np.shape(x), bool)
    for (x0, y0), (x1, y1) in zip(polygon, polygon[1:] + polygon[:1]):
        if y0 == y1:
            continue
        crosses = (y0 > y) != (y1 > y)
        inside ^= crosses & (x < x0 + (y - y0) * (x1 - x0) / (y1 - y0))
    return inside


def seam_distance(x, y):
    """How far each point is from the seam's nearest segment: positive on his head's side, negative on his body's."""
    best = np.full(np.shape(x), np.inf)
    for (x0, y0), (x1, y1) in zip(SEAM, SEAM[1:]):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        best = np.minimum(best, np.hypot(x - (x0 + t * dx), y - (y0 + t * dy)))
    return np.where(above_seam(x, y), best, -best)


def forward(x, y, chest, head, limb, angle):
    """Where the bend draws each point of a layer (close-up px). Angles are radians, clockwise as drawn; `limb` is a
    `PIP_LIMB` name and `angle` its own turn. First the layer's limb turns about its root, faded in along its axis;
    then, weighted at the point as drawn, his chest turns about his waist and his head about his neck (the tail never
    takes his head's turn), the two blended linearly."""
    x, y = np.asarray(x, np.float64), np.asarray(y, np.float64)
    lx, ly = x, y
    if limb != "none":
        root, axis, start, end = LIMBS[limb]
        weight = smootherstep(start, end, (x - root[0]) * axis[0] + (y - root[1]) * axis[1])
        tx, ty = turned(x, y, root, angle)
        lx, ly = x + weight * (tx - x), y + weight * (ty - y)
    chest_weight = smootherstep(CHEST_LOW, CHEST_HIGH, y)
    if limb == "tail":
        head_weight = np.zeros_like(x)
    else:
        band = np.maximum(HEAD_BAND_MIN, HEAD_BAND_PER_DISTANCE * np.hypot(x - NECK[0], y - NECK[1]))
        head_weight = smootherstep(-HEAD_BAND_BELOW * band, (1 - HEAD_BAND_BELOW) * band, seam_distance(x, y))
    cx, cy = turned(lx, ly, WAIST, chest)
    hx, hy = turned(*turned(lx, ly, NECK, head), WAIST, chest)
    bx, by = (1 - head_weight) * cx + head_weight * hx, (1 - head_weight) * cy + head_weight * hy
    return (1 - chest_weight) * lx + chest_weight * bx, (1 - chest_weight) * ly + chest_weight * by


def source(qx, qy, chest, head, limb, angle, steps=SOURCE_STEPS):
    """Where in the layer each drawn point comes from: `steps` fixed-point steps, p ← q − (forward(p) − p)."""
    qx, qy = np.asarray(qx, np.float64), np.asarray(qy, np.float64)
    px, py = qx.copy(), qy.copy()
    for _ in range(steps):
        fx, fy = forward(px, py, chest, head, limb, angle)
        px, py = qx - (fx - px), qy - (fy - py)
    return px, py


def stretch(x, y, chest, head, limb, angle, h=0.5):
    """How much the bend stretches the picture at each point: the Jacobian determinant of `forward`, by central
    differences (1 is unchanged; 0 or less folds it)."""
    ax, ay = forward(x + h, y, chest, head, limb, angle)
    bx, by = forward(x - h, y, chest, head, limb, angle)
    cx, cy = forward(x, y + h, chest, head, limb, angle)
    dx, dy = forward(x, y - h, chest, head, limb, angle)
    return ((ax - bx) * (cy - dy) - (cx - dx) * (ay - by)) / (4 * h * h)


# ---------- the checks: they stop the build ----------

# The least stretch allowed anywhere on him at his limits (the plan's ruling 7), and how far the source the shader
# finds may miss, close-up px.
LEAST_STRETCH = 0.4
INVERSE_MISS = 0.1
# The farthest the bend may move any point of him along either axis, close-up px: the shader's `maxSampleOffset`
# (Task 11) is this × `unit`.
REACH_MOST = 110.0


def close_up(image, size):
    """Where a layer image at `size` has anything (alpha above 0), as a mask in the close-up."""
    solid = np.asarray(image.getchannel("A")) > 0
    out = np.zeros((880, 880), bool)
    if size.scale == 1.0:
        x0, y0, x1, y1 = size.box
        out[y0:y1, x0:x1] = solid
    else:
        out[:] = np.kron(solid, np.ones((2, 2), bool))
    return out


def drawn_masks(layer_sets):
    """Where each layer has anything at either size, as close-up masks: {layer: mask}. `layer_sets` is a list of
    (size, layers)."""
    out = {}
    for size, layers in layer_sets:
        for name, image in layers.items():
            mask = close_up(image, size)
            out[name] = out[name] | mask if name in out else mask
    return out


def limits_of(limb):
    """The turns, degrees, a layer's own limb is checked at."""
    if limb == "none":
        return (0.0,)
    reach = LIMITS[LIMB_ANGLE[limb]]
    return (-reach, 0.0, reach)


def check_bend(drawn):
    """Fold, inverse and reach checks on every layer's drawn pixels (`drawn`: layer to close-up mask), at every limit
    of his chest, head and its own limb: the stretch never falls below `LEAST_STRETCH`, the source the shader finds for
    each point bends back to it within `INVERSE_MISS`, and no point moves farther than `REACH_MOST` along either axis.
    Returns the failures, and prints the worst of each layer."""
    failures = []
    farthest = (0.0, None)
    for layer, mask in drawn.items():
        limb = LAYER_LIMB[layer]
        ys, xs = np.nonzero(mask)
        x, y = xs + 0.5, ys + 0.5
        least, most = (np.inf, None), (0.0, None)
        for chest in (-4.0, 0.0, 4.0):
            for head in (-9.0, 0.0, 9.0):
                for turn in limits_of(limb):
                    args = (np.radians(chest), np.radians(head), limb, np.radians(turn))
                    det = stretch(x, y, *args)
                    qx, qy = forward(x, y, *args)
                    px, py = source(qx, qy, *args)
                    miss = np.hypot(px - x, py - y)
                    move = np.maximum(np.abs(qx - x), np.abs(qy - y))
                    if det.min() < least[0]:
                        least = (float(det.min()), (chest, head, turn, float(x[det.argmin()]), float(y[det.argmin()])))
                    if miss.max() > most[0]:
                        most = (float(miss.max()), (chest, head, turn))
                    if move.max() > farthest[0]:
                        farthest = (float(move.max()), (layer, chest, head, turn))
        print(f"bend {layer:10s} least stretch {least[0]:.3f} at {least[1]}  worst inverse {most[0]:.3f} px at {most[1]}")
        if least[0] < LEAST_STRETCH:
            failures.append(f"{layer} folds: stretch {least[0]:.3f} at {least[1]}")
        if most[0] > INVERSE_MISS:
            failures.append(f"{layer} inverse misses by {most[0]:.3f} px at {most[1]}")
    print(f"bend: the farthest any point moves along an axis is {farthest[0]:.1f} px, {farthest[1]}")
    if farthest[0] > REACH_MOST:
        failures.append(f"the bend moves a point {farthest[0]:.1f} px ({farthest[1]}), past {REACH_MOST}")
    return failures


def holes_filled(mask):
    """The mask with every hole in it filled: whatever can't reach its edge (4-connected)."""
    h, w = mask.shape
    padded = Image.new("L", (w + 2, h + 2), 0)
    padded.paste(art.as_image(mask), (1, 1))
    ImageDraw.floodfill(padded, (0, 0), 128)
    return np.asarray(padded)[1:-1, 1:-1] != 128


class Bender:
    """Draws his layers bent, as the shader does: for each drawn point its source in the layer (`source`), sampled
    bilinearly. `drawn` gives each layer's drawn pixels in the close-up. The sources are worked out for one pose at a
    time, over the box its layers reach in that pose, and kept until the pose changes."""

    def __init__(self, drawn):
        self.points = {}
        for limb in PIP_LIMB:
            mask = np.zeros((880, 880), bool)
            for layer, m in drawn.items():
                if LAYER_LIMB[layer] == limb:
                    mask |= m
            ys, xs = np.nonzero(mask)
            self.points[limb] = (xs + 0.5, ys + 0.5)
        self.pose = None
        self.sources = {}
        self.pixels = {}

    def sources_for(self, limb, pose):
        """The box (x0, y0, x1, y1) a limb's layers reach in `pose`, and the source of each pixel centre in it."""
        if pose != self.pose:
            self.pose, self.sources = dict(pose), {}
        if limb not in self.sources:
            angle = pose.get(LIMB_ANGLE[limb], 0.0) if limb != "none" else 0.0
            args = (np.radians(pose.get("chest", 0.0)), np.radians(pose.get("head", 0.0)), limb, np.radians(angle))
            fx, fy = forward(*self.points[limb], *args)
            box = (max(0, int(fx.min()) - 2), max(0, int(fy.min()) - 2), min(880, int(fx.max()) + 3),
                   min(880, int(fy.max()) + 3))
            qy, qx = np.mgrid[box[1]:box[3], box[0]:box[2]].astype(np.float64) + 0.5
            self.sources[limb] = (box, *source(qx, qy, *args))
        return self.sources[limb]

    def layer(self, image, size, limb, pose, rgb=False):
        """The layer drawn bent in `pose`: its box, and its premultiplied alpha there (RGBA if `rgb`)."""
        box, px, py = self.sources_for(limb, pose)
        key = (id(image), rgb)
        if key not in self.pixels:
            pixels = np.asarray(image).astype(np.float64) / 255
            pixels[..., :3] *= pixels[..., 3:]
            self.pixels[key] = (image, pixels if rgb else pixels[..., 3:])
        pixels = self.pixels[key][1]
        h, w = pixels.shape[:2]
        # In the image's own pixels, whose centres are at half steps.
        u = (px - size.box[0]) * size.scale - 0.5
        v = (py - size.box[1]) * size.scale - 0.5
        i0, j0 = np.floor(u).astype(int), np.floor(v).astype(int)
        fu, fv = (u - i0)[..., None], (v - j0)[..., None]

        def at(i, j):
            ok = (i >= 0) & (i < w) & (j >= 0) & (j < h)
            return pixels[np.clip(j, 0, h - 1), np.clip(i, 0, w - 1)] * ok[..., None]

        return box, ((at(i0, j0) * (1 - fu) + at(i0 + 1, j0) * fu) * (1 - fv)
                     + (at(i0, j0 + 1) * (1 - fu) + at(i0 + 1, j0 + 1) * fu) * fv)

    def picture(self, layers, size, pose, hand_out, region, rgb=False):
        """All his layers bent in `pose`, back to front over `region` of the close-up (premultiplied alpha, or RGBA if
        `rgb`), with his far arm reaching out (`hand_out`) or hanging at his side."""
        x0, y0, x1, y1 = region
        out = np.zeros((y1 - y0, x1 - x0, 4 if rgb else 1))
        for name, image in layers.items():
            if name == ("farArmRest" if hand_out else "farArm"):
                continue
            (lx0, ly0, lx1, ly1), drawn = self.layer(image, size, LAYER_LIMB[name], pose, rgb)
            ax0, ay0, ax1, ay1 = max(x0, lx0), max(y0, ly0), min(x1, lx1), min(y1, ly1)
            if ax0 >= ax1 or ay0 >= ay1:
                continue
            part = drawn[ay0 - ly0:ay1 - ly0, ax0 - lx0:ax1 - lx0]
            below = out[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]
            out[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0] = part + below * (1 - part[..., -1:])
        return out


# How far in from the open air a see-through pixel counts as a crack, close-up px.
CRACK_MARGIN = 6
# The part of the close-up the crack check looks at: all of him, bent to any limit.
CRACK_REGION = (100, 60, 780, 760)


def cracks(alpha, margin=CRACK_MARGIN):
    """See-through pixels in him: anything below 0.98 inside his outline (holes filled) and more than `margin` px from
    the open air round him, so his own soft edge, and the soft tip of a gap opening between two parts that move
    apart, don't count."""
    inside = holes_filled(alpha >= 0.5)
    return art.shrink(inside, margin) & (alpha < 0.98)


def crack_poses():
    """The poses the crack check bends him to: the limit poses, each part alone at both its limits, every part at once
    at both, and his chest and head at every combination with every limb at one end and then the other."""
    poses = [pose for _, pose in LIMIT_POSES]
    for part, reach in LIMITS.items():
        poses += [{part: reach}, {part: -reach}]
    limbs = [part for part in LIMITS if part not in ("chest", "head")]
    for sign in (1, -1):
        for chest in (-4.0, 0.0, 4.0):
            for head in (-9.0, 0.0, 9.0):
                pose = {part: sign * LIMITS[part] for part in limbs}
                pose.update(chest=chest, head=head)
                poses.append(pose)
    return poses


def check_cracks(bender, layer_sets, poses):
    """Crack check: in every pose, at each size in `layer_sets` ((size, layers)), his far arm reaching and then
    hanging, no see-through pixel in him (`cracks`). His feet are left out: they are the pieces they have always been,
    and the bend moves them with his body. Returns the failures."""
    failures = []
    for pose in poses:
        for size, layers in layer_sets:
            bent = {name: image for name, image in layers.items() if name not in ("footNear", "footFar")}
            for hand_out in (True, False):
                alpha = bender.picture(bent, size, pose, hand_out, CRACK_REGION)[..., 0]
                bad = cracks(alpha)
                if bad.any():
                    ys, xs = np.nonzero(bad)
                    where = "maple" if size.scale == 1.0 else "home"
                    failures.append(f"{where} {pose} {'reaching' if hand_out else 'hanging'}: {int(bad.sum())} see-through "
                                    f"px, first at ({xs[0] + CRACK_REGION[0]}, {ys[0] + CRACK_REGION[1]})")
    print(f"cracks: {len(poses)} poses at {len(layer_sets)} sizes, {len(failures)} with a see-through pixel")
    return failures


# How much more opaque than a carried line's ink a layer may be past the line's middle (rounding to 8 bits).
INK_SLACK = 2 / 255
# Where his far side is checked at rest with his far arm hanging, in the close-up: the box, the rows of his cheek's
# outline at the armpit (the line starts there) and the row of the hanging arm's inner line (it must reach it).
FAR_SIDE_BOX = (556, 380, 600, 440)
FAR_SIDE_TOP = (380, 394)
FAR_SIDE_BOTTOM = 432


def where_of(size):
    return "maple" if size.scale == 1.0 else "home"


def check_carried_lines(layers, size):
    """Past each carried line's middle (where its region has a shape) a filled layer is nothing but the line, so no
    fur shows past his outline when what was over it moves off: every pixel there other than the layer's own is in
    his lines' colour, and beyond the strip that backs the fill it is no more opaque than the line's ink (unless the
    region keeps its alpha there, `fill_regions`)."""
    fur, over = 0, 0
    for name in CUT:
        image = np.asarray(layers[name]).astype(np.float64)
        alpha = image[..., 3] / 255
        for here, past, line, keeps in carried(size, name):
            if past is None:
                continue
            shows = past & (alpha > INK_SLACK)
            fur += int((shows & (np.abs(image[..., :3] - art.LINE).max(axis=2) > 3)).sum())
            if keeps:
                continue
            backed = grown(size.own[name] | here, BACKING)
            over += int((past & ~backed & (alpha > line[..., 3] / 255 + INK_SLACK)).sum())
    print(f"{where_of(size)}: past a carried line's middle, {fur} pixels are not his lines' colour and {over} are more "
          f"than its ink")
    return [f"{where_of(size)}: {fur + over} pixels of fill past a carried line's middle"] if fur + over else []


def at_size(size, x, y):
    """A close-up point as a pixel index at `size`."""
    return int((x - size.box[0]) * size.scale), int((y - size.box[1]) * size.scale)


def check_far_side(layers, size):
    """At rest with his far arm hanging, the line down his far side is one piece from his cheek's outline at the armpit
    to the hanging arm's own inner line: no break, no loose spike."""
    luma = stacked(layers, size, hand_out=False).mean(axis=2)
    x0, y0 = at_size(size, *FAR_SIDE_BOX[:2])
    x1, y1 = at_size(size, *FAR_SIDE_BOX[2:])
    # A line and its soft edge (as `layer_masks` has it): darker than his fur.
    pieces = art.label(luma[y0:y1, x0:x1] < 104)
    top = pieces[at_size(size, 0, FAR_SIDE_TOP[0])[1] - y0:at_size(size, 0, FAR_SIDE_TOP[1])[1] - y0]
    bottom = pieces[at_size(size, 0, FAR_SIDE_BOTTOM)[1] - y0]
    joined = (set(top[top > 0].tolist()) & set(bottom[bottom > 0].tolist()))
    print(f"{where_of(size)}: the line down his far side, his arm hanging, is "
          f"{'one piece' if joined else 'broken'} from the armpit to the arm's inner line")
    return [] if joined else [f"{where_of(size)}: the line down his far side is broken with his arm hanging"]


def check_cheek(layers, size):
    """At rest with his far arm hanging, nothing of the arm's top outline is left on his cheek: no dark pixel where
    that outline left his cheek (`HANDED_ON["armLineAtCheek"]`) other than the hanging arm's own."""
    zone = size.small(art.polygon(HANDED_ON["armLineAtCheek"][0])) >= 0.5
    hanging = np.asarray(layers["farArmRest"].getchannel("A")) >= 128
    luma = stacked(layers, size, hand_out=False).mean(axis=2)
    spike = int((zone & ~hanging & (luma < 72)).sum())
    print(f"{where_of(size)}: {spike} dark pixels of his far arm's top outline left on his cheek with the arm hanging")
    return [f"{where_of(size)}: {spike} dark pixels of the arm's outline left on his cheek"] if spike else []


def check_fills(layers, size):
    """The checks on his fills and cut at one size (`check_carried_lines`, `check_far_side`, `check_cheek`)."""
    return check_carried_lines(layers, size) + check_far_side(layers, size) + check_cheek(layers, size)


# ---------- each layer's box ----------

# The layers that bend, back to front, each drawn by the app through the shader inside its own box (`VanPipBent`).
BOXED = ["tail", "farEar", "body", "farArmRest", "farArm", "nearArm", "head", "nearEar"]
# How far each box reaches past the farthest any of its layer's pixel centres is moved, close-up px: the shader's
# bilinear footprint, the soft edge, and what a pose between the grid's values can add.
BOX_MARGIN = 4
# The grid of poses the boxes are worked out over: his chest and head, and how many turns of the layer's own limb.
BOX_CHEST = np.linspace(-4.0, 4.0, 5)
BOX_HEAD = np.linspace(-9.0, 9.0, 5)
BOX_LIMB_TURNS = 9
# The gate: how many random poses inside his limits, the seed they come from, and how far inside its box every moved
# pixel centre must stay, close-up px.
BOX_GATE_POSES = 300
BOX_GATE_SEED = 13
BOX_GATE_INSIDE = 2
# Where the face overlays' edges are moved from, close-up px apart.
FACE_EDGE_STEP = 4
# What the boxes are measured against: eight whole squares at home, and the maple's layers as they were drawn before
# they had boxes (seven of `PIP_BOX`, and the tail's with 90 px of room on every side).
HOME_SQUARES = 8 * 880 * 880
MAPLE_SQUARES = 7 * 610 * 580 + 790 * 760


def edge_pixels(mask):
    """The pixels of a mask with a 4-neighbour outside it."""
    padded = np.pad(mask, 1)
    inner = padded[:-2, 1:-1] & padded[2:, 1:-1] & padded[1:-1, :-2] & padded[1:-1, 2:]
    return mask & ~inner


def box_turns(layer):
    """The turns of a layer's own limb the boxes are worked out at, degrees."""
    limb = LAYER_LIMB[layer]
    if limb == "none":
        return np.zeros(1)
    reach = LIMITS[LIMB_ANGLE[limb]]
    return np.linspace(-reach, reach, BOX_LIMB_TURNS)


def moved_extent(x, y, layer):
    """The least and most x and y the points reach, moved by the layer's bend through the grid of poses."""
    limb = LAYER_LIMB[layer]
    lo, hi = np.array([np.inf, np.inf]), np.array([-np.inf, -np.inf])
    for chest in BOX_CHEST:
        for head in BOX_HEAD:
            for turn in box_turns(layer):
                qx, qy = forward(x, y, np.radians(chest), np.radians(head), limb, np.radians(turn))
                lo = np.minimum(lo, (qx.min(), qy.min()))
                hi = np.maximum(hi, (qx.max(), qy.max()))
    return lo, hi


def whole_box(lo, hi):
    """The smallest whole-pixel box holding everything from `lo` to `hi`, grown by `BOX_MARGIN`."""
    return (int(np.floor(lo[0])) - BOX_MARGIN, int(np.floor(lo[1])) - BOX_MARGIN,
            int(np.ceil(hi[0])) + BOX_MARGIN, int(np.ceil(hi[1])) + BOX_MARGIN)


def mask_box(mask, layer, edges_only=True):
    """The box a layer's drawn pixels (`mask`) stay inside through the grid of poses: their centres, every one or only
    those on the mask's edge (the bend is continuous and never folds, so the edge bounds what is inside it)."""
    ys, xs = np.nonzero(edge_pixels(mask) if edges_only else mask)
    return whole_box(*moved_extent(xs + 0.5, ys + 0.5, layer))


def face_extents():
    """Each face overlay's extent in the close-up, at both sizes ((x0, y0, x1, y1), x1 and y1 just past it), grown by
    the farthest a gaze moves an eye each way."""
    import pip_faces  # It imports this module.

    across = max(reach[0] for reach in pip_faces.GAZE_REACH.values())
    updown = max(reach[1] for reach in pip_faces.GAZE_REACH.values())
    wx, wy = pip_faces.WINDOW[:2]
    out = {}
    for scale in (1.0, 0.5):
        for name, image in pip_faces.overlays(scale).items():
            ys, xs = np.nonzero(np.asarray(image.getchannel("A")) > 0)
            if len(xs) == 0:
                continue
            out[(name, scale)] = (wx + xs.min() / scale - across, wy + ys.min() / scale - updown,
                                  wx + (xs.max() + 1) / scale + across, wy + (ys.max() + 1) / scale + updown)
    return out


def rectangle_edge(box, step=FACE_EDGE_STEP):
    """Points round a rectangle's edge, its corners and every `step` px between them."""
    x0, y0, x1, y1 = box
    xs = np.append(np.arange(x0, x1, step), x1)
    ys = np.append(np.arange(y0, y1, step), y1)
    return (np.concatenate([xs, xs, np.full(len(ys), x0), np.full(len(ys), x1)]),
            np.concatenate([np.full(len(xs), y0), np.full(len(xs), y1), ys, ys]))


def joined(a, b):
    return (min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3]))


def layer_boxes(drawn, faces=None):
    """The box each bent layer (`BOXED`) stays inside however he bends within his limits, in the close-up's whole
    pixels: {layer: (x0, y0, x1, y1)}, x1 and y1 just past it, not clamped to the square. Its drawn pixels (`drawn`)
    moved through a grid of poses, grown by `BOX_MARGIN`; the head's box also holds every face overlay
    (`face_extents`, or `faces` if given) moved through the head's poses."""
    boxes = {layer: mask_box(drawn[layer], layer) for layer in BOXED}
    for extent in (face_extents() if faces is None else faces).values():
        boxes["head"] = joined(boxes["head"], whole_box(*moved_extent(*rectangle_edge(extent), "head")))
    return boxes


def gate_poses(count=BOX_GATE_POSES, seed=BOX_GATE_SEED):
    """`count` random poses inside his limits, every angle uniform between its limits: {part: degrees}."""
    rng = np.random.default_rng(seed)
    return [{part: float(rng.uniform(-reach, reach)) for part, reach in LIMITS.items()} for _ in range(count)]


def check_boxes(drawn, boxes, poses):
    """Box gate: in every pose, every drawn pixel centre of every bent layer, moved by the bend, lies inside its
    layer's box shrunk by `BOX_GATE_INSIDE`. Returns the failures."""
    failures = []
    for layer in BOXED:
        limb = LAYER_LIMB[layer]
        ys, xs = np.nonzero(drawn[layer])
        x, y = xs + 0.5, ys + 0.5
        x0, y0, x1, y1 = boxes[layer]
        x0, y0, x1, y1 = x0 + BOX_GATE_INSIDE, y0 + BOX_GATE_INSIDE, x1 - BOX_GATE_INSIDE, y1 - BOX_GATE_INSIDE
        for pose in poses:
            turn = pose[LIMB_ANGLE[limb]] if limb != "none" else 0.0
            qx, qy = forward(x, y, np.radians(pose["chest"]), np.radians(pose["head"]), limb, np.radians(turn))
            out = max(x0 - qx.min(), y0 - qy.min(), qx.max() - x1, qy.max() - y1)
            if out > 0:
                failures.append(f"{layer} leaves its box by {out:.2f} px at {pose}")
                break
    return failures


def box_line(boxes):
    """The build's line about the boxes: each box, and their area against the squares they replace."""
    area = sum((x1 - x0) * (y1 - y0) for x0, y0, x1, y1 in boxes.values())
    each = ", ".join(f"{layer} {box}" for layer, box in boxes.items())
    return (f"boxes: {each}; {area} px in all, {area / HOME_SQUARES:.3f} of eight whole squares at home "
            f"({HOME_SQUARES}) and {area / MAPLE_SQUARES:.3f} of the maple's layers before ({MAPLE_SQUARES})")


# ---------- the generated files ----------

GENERATED = "// Generated by Scripts/art/concept/pip_rig.py; do not edit."
GEOMETRY_SWIFT = art.ROOT / "MapleKit/Sources/MapleCore/Van/PipBendGeometry.swift"
GEOMETRY_METAL = art.ROOT / "App/Features/Van/PipBendGeometry.h"
SAMPLES_SWIFT = art.ROOT / "MapleKit/Tests/MapleCoreTests/PipBendSamples.swift"
BOXES_SWIFT = art.ROOT / "MapleKit/Sources/MapleCore/Van/PipLayerBoxes.swift"
# How many points `PipBendSamples` takes in each layer, about.
SAMPLES_PER_LIMB = 300


def number(value):
    """A number as the generated files write it: the shortest that reads back as the same float (482.0, 0.1597)."""
    return repr(float(value))


def geometry_swift():
    """`PipBendGeometry.swift`: the bend's numbers for MapleCore."""
    def point(p):
        return f"PipBendPoint({number(p[0])}, {number(p[1])})"

    lines = [GENERATED, "",
             "/// Pip's bend, measured on his close-up (`pip-from-van.jpg`), in its pixels (spec "
             "`2026-11-30-pip-alive-design.md` §3.5).",
             "public enum PipBendGeometry {",
             f"    public static let neck = {point(NECK)}",
             f"    public static let waist = {point(WAIST)}",
             "    /// Where his head meets his body, left to right. His head is inside the seam closed by two points at "
             "`seamTop`.",
             "    public static let seam: [PipBendPoint] = ["]
    for i in range(0, len(SEAM), 4):
        lines.append("        " + ", ".join(point(p) for p in SEAM[i:i + 4]) + ",")
    lines += ["    ]",
              f"    public static let seamTop = {number(SEAM_TOP)}",
              "    /// The head's blend band: the larger of `headBandMin` and `headBandPerDistance` × the distance from the "
              "neck, with",
              "    /// `headBandBelow` of it below the seam.",
              f"    public static let headBandMin = {number(HEAD_BAND_MIN)}",
              f"    public static let headBandPerDistance = {number(HEAD_BAND_PER_DISTANCE)}",
              f"    public static let headBandBelow = {number(HEAD_BAND_BELOW)}",
              "    /// The chest's weight: 0 at `chestLow`, 1 at `chestHigh` and above.",
              f"    public static let chestLow = {number(CHEST_LOW)}",
              f"    public static let chestHigh = {number(CHEST_HIGH)}"]
    for name in PIP_LIMB[1:]:
        root, axis, start, end = LIMBS[name]
        lines.append(f"    public static let {name} = PipLimbGeometry(root: {point(root)}, axis: {point(axis)}, "
                     f"start: {number(start)}, end: {number(end)})")
    lines += ["    /// Fixed-point steps that find where a drawn point comes from.",
              f"    public static let sourceSteps = {SOURCE_STEPS}",
              "}"]
    return "\n".join(lines) + "\n"


def geometry_metal():
    """`PipBendGeometry.h`: the same numbers as Metal constants. The limb arrays are indexed by `PipLimb.rawValue`;
    index 0, his body and head, has no limb and is all zeros."""
    def f(value):
        return number(value) + "f"

    def f2(p):
        return f"float2({f(p[0])}, {f(p[1])})"

    def array(kind, name, items):
        rows = [f"constant {kind} {name}[{len(items)}] = {{"]
        for i in range(0, len(items), 4):
            rows.append("    " + ", ".join(items[i:i + 4]) + ",")
        return rows + ["};"]

    limbs = [((0.0, 0.0), (0.0, 0.0), 0.0, 0.0)] + [LIMBS[name] for name in PIP_LIMB[1:]]
    lines = [GENERATED,
             "// Pip's bend, measured on his close-up (`pip-from-van.jpg`), in its pixels: the numbers of "
             "`PipBendGeometry.swift`.",
             "",
             "#pragma once",
             "",
             f"constant float2 PIP_NECK = {f2(NECK)};",
             f"constant float2 PIP_WAIST = {f2(WAIST)};",
             f"constant int PIP_SEAM_COUNT = {len(SEAM)};"]
    lines += array("float2", "PIP_SEAM", [f2(p) for p in SEAM])
    lines += [f"constant float PIP_SEAM_TOP = {f(SEAM_TOP)};",
              f"constant float PIP_HEAD_BAND_MIN = {f(HEAD_BAND_MIN)};",
              f"constant float PIP_HEAD_BAND_PER_DISTANCE = {f(HEAD_BAND_PER_DISTANCE)};",
              f"constant float PIP_HEAD_BAND_BELOW = {f(HEAD_BAND_BELOW)};",
              f"constant float PIP_CHEST_LOW = {f(CHEST_LOW)};",
              f"constant float PIP_CHEST_HIGH = {f(CHEST_HIGH)};",
              "// The limbs, indexed by `PipLimb.rawValue`: none (unused), tail, farEar, nearEar, nearArm, farArm, farArmRest."]
    lines += array("float2", "PIP_LIMB_ROOT", [f2(limb[0]) for limb in limbs])
    lines += array("float2", "PIP_LIMB_AXIS", [f2(limb[1]) for limb in limbs])
    lines += array("float", "PIP_LIMB_START", [f(limb[2]) for limb in limbs])
    lines += array("float", "PIP_LIMB_END", [f(limb[3]) for limb in limbs])
    lines.append(f"constant int PIP_SOURCE_STEPS = {SOURCE_STEPS};")
    return "\n".join(lines) + "\n"


def bend_samples_swift(drawn):
    """`PipBendSamples.swift`: for each `PipLimb`, about `SAMPLES_PER_LIMB` pixel centres inside its layers (`drawn`,
    both sizes' pixels, fills and all), on a regular grid. `.none` is his body and head."""
    lines = [GENERATED, "",
             "@testable import MapleCore",
             "",
             "/// Points inside each of Pip's layers, on a regular grid, in his close-up's pixels: where `PipBendTests` "
             "checks",
             "/// the bend. `.none` is his body and head.",
             "enum PipBendSamples {",
             "    static let points: [PipLimb: [PipBendPoint]] = ["]
    for limb in PIP_LIMB:
        layers = ["body", "head"] if limb == "none" else [layer for layer, of in LAYER_LIMB.items() if of == limb]
        mask = np.zeros((880, 880), bool)
        for layer in layers:
            mask |= drawn[layer]
        step = max(1, round(float(np.sqrt(mask.sum() / SAMPLES_PER_LIMB))))
        half = step // 2
        ys, xs = np.nonzero(mask[half::step, half::step])
        values = []
        for x, y in zip(xs * step + half + 0.5, ys * step + half + 0.5):
            values += [number(x), number(y)]
        lines.append(f"        PipLimb.{limb}: pairs([")
        for i in range(0, len(values), 16):
            lines.append("            " + ", ".join(values[i:i + 16]) + ",")
        lines.append("        ]),")
    lines += ["    ]",
              "",
              "    private static func pairs(_ values: [Double]) -> [PipBendPoint] {",
              "        stride(from: 0, to: values.count, by: 2).map { PipBendPoint(values[$0], values[$0 + 1]) }",
              "    }",
              "}"]
    return "\n".join(lines) + "\n"


def layer_boxes_swift(boxes):
    """`PipLayerBoxes.swift`: each bent layer's box (`layer_boxes`) for MapleCore."""
    lines = [GENERATED, "",
             "/// The box each of Pip's layers stays inside however he bends within his limits (`PipLimits`), in his "
             "close-up's",
             "/// pixels: his drawing runs the bend only there (`VanPipBent`). The head's box holds every face drawn "
             "into it.",
             "public enum PipLayerBoxes {"]
    for layer in BOXED:
        x0, y0, x1, y1 = boxes[layer]
        lines.append(f"    public static let {layer} = PipLayerBox(x0: {x0}, y0: {y0}, x1: {x1}, y1: {y1})")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_generated(drawn, boxes=None):
    """Writes the bend's geometry for MapleCore and the shader, the points the Swift tests check it at, and each bent
    layer's box (`layer_boxes`, worked out from `drawn` unless given)."""
    GEOMETRY_SWIFT.write_text(geometry_swift(), encoding="utf-8")
    GEOMETRY_METAL.write_text(geometry_metal(), encoding="utf-8")
    SAMPLES_SWIFT.write_text(bend_samples_swift(drawn), encoding="utf-8")
    BOXES_SWIFT.write_text(layer_boxes_swift(layer_boxes(drawn) if boxes is None else boxes), encoding="utf-8")


def render_limit_poses(bender, layers, size, folder):
    """Each limit pose (`LIMIT_POSES`), as `pose-<index>-<name>.png` in `folder`: home's layers bent by the Python bend,
    his far arm reaching out, his feet planted, no face overlays, on white. Each is the close-up's whole 880 × 880
    square at 1.2 px per close-up px (1056 × 1056 px; close-up point (x, y) at (1.2x, 1.2y)), the scale of the DEBUG
    bench that draws the same poses through the shader (Task 13)."""
    for index, (name, pose) in enumerate(LIMIT_POSES):
        out = bender.picture(layers, size, pose, True, (0, 0, 880, 880), rgb=True)
        rgb = out[..., :3] + (1 - out[..., 3:])
        image = Image.fromarray((rgb.clip(0, 1) * 255).round().astype(np.uint8))
        image.resize((1056, 1056), Image.LANCZOS).save(folder / f"pose-{index}-{name}.png")


# ---------- the build ----------

def build(preview=None):
    """Makes his layers at both sizes and checks them (at rest, his fills and cut, folds, the inverse, reach, cracks
    and each layer's box); if a check fails, stops the build before writing anything. Then writes the layers' imagesets and the generated files. With
    `preview` (a folder), also saves there each size laid back together at rest, both ways his far arm can be, and the
    limit poses (`render_limit_poses`)."""
    sizes = [(tree_size(), "VanTreePip"), (home_size(), "VanHomePip")]
    layer_sets = [(size, every_layer(size)) for size, _ in sizes]
    failures = []
    for size, layers in layer_sets:
        failures += check_at_rest(layers, size)
        failures += check_fills(layers, size)
    drawn = drawn_masks(layer_sets)
    failures += check_bend(drawn)
    bender = Bender(drawn)
    failures += check_cracks(bender, layer_sets, crack_poses())
    boxes = layer_boxes(drawn)
    failures += check_boxes(drawn, boxes, gate_poses())
    print(box_line(boxes))
    if failures:
        raise SystemExit("Pip's layers failed their checks:\n  " + "\n  ".join(failures))
    for (size, prefix), (_, layers) in zip(sizes, layer_sets):
        for name in ORDER:
            # His feet are written as they have been, by `build_concept_art.main`.
            if name not in ("footNear", "footFar"):
                art.imageset(prefix + NAMES[name], f"{(prefix + NAMES[name]).lower()}.png", layers[name])
    write_generated(drawn, boxes)
    if preview is not None:
        for size, layers in layer_sets:
            where = "maple" if size.scale == 1.0 else "home"
            for hand_out, how in ((True, "reaching"), (False, "resting")):
                Image.fromarray(stacked(layers, size, hand_out).astype(np.uint8)).save(preview / f"pip-layers-{where}-{how}.png")
        render_limit_poses(bender, layer_sets[1][1], layer_sets[1][0], preview)

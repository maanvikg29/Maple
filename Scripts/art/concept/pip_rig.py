#!/usr/bin/env python3
"""Pip cut into the layers that bend (spec `docs/superpowers/specs/2026-11-30-pip-alive-design.md` §3), at both sizes.

He is cut once, in his close-up (`pip-from-van.jpg`). Each part is a patch of his fur closed off by his own lines, or by
one of four short cuts across his fur (where his head meets his body, his near ear's root, his near arm's shoulder and
his far arm's armpit), with the lines round it. Where two parts share a line, the one in front owns all of it, its soft
edge too, so nothing of it stays behind when they move apart. His feet keep the cut they have had since 29 Nov 2026.

Every layer is made at two sizes: for home, in the home picture's own pixels (`HOME_BOX`, half the close-up's size);
for the maple, in the close-up's own pixels (`PIP_BOX`). Laid back together at rest, in the order the app draws them,
they are him (`check_at_rest`).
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


@functools.lru_cache(maxsize=2)
def layer_images(size):
    """Every cut layer at `size`, as RGBA images: his own pixels, each under the exact share of him it owns."""
    rgb = size.picture.clip(0, 255).round().astype(np.uint8)
    out = {}
    for name in CUT:
        alpha = exact_alpha(size.own[name].astype(np.float64), size.whole, size.fixed)
        out[name] = Image.fromarray(np.dstack([rgb, np.round(alpha * 255).astype(np.uint8)]), "RGBA")
    return out


def far_arm_rest(size):
    """His far arm hanging at his side, drawn alone at `size`: the maple's as `session_scene` draws it, home's in the
    fur of the reaching arm's own patch (`home_arm_patch`)."""
    if size.scale == 1.0:
        import session_scene
        return session_scene.tree_far_arm(art.pip_alone())
    return art.home_far_arm(art.home_arm_patch(layer_images(size)["farArm"])[2])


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


# ---------- the build ----------

def build(preview=None):
    """Makes his layers at both sizes and checks that, at rest, they are him; if not, stops the build before writing
    anything. Then writes the layers' imagesets. With `preview` (a folder), also saves there each size laid back
    together at rest, both ways his far arm can be."""
    sizes = [(tree_size(), "VanTreePip"), (home_size(), "VanHomePip")]
    layer_sets = [(size, every_layer(size)) for size, _ in sizes]
    failures = []
    for size, layers in layer_sets:
        failures += check_at_rest(layers, size)
    if failures:
        raise SystemExit("Pip's layers failed their checks:\n  " + "\n  ".join(failures))
    for (size, prefix), (_, layers) in zip(sizes, layer_sets):
        for name in ORDER:
            # His feet are written as they have been, by `build_concept_art.main`.
            if name not in ("footNear", "footFar"):
                art.imageset(prefix + NAMES[name], f"{(prefix + NAMES[name]).lower()}.png", layers[name])
    if preview is not None:
        for size, layers in layer_sets:
            where = "maple" if size.scale == 1.0 else "home"
            for hand_out, how in ((True, "reaching"), (False, "resting")):
                Image.fromarray(stacked(layers, size, hand_out).astype(np.uint8)).save(preview / f"pip-layers-{where}-{how}.png")

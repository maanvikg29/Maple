"""Checks `HomeGround.swift`'s tables against home's picture (`syrup-van.jpg`): the lawn's lip and back, the way along
it, the trunk's middle and the things Pip can be put on. Run with the other art tests, from the repository's root:

    python3 -I -m unittest discover -s Scripts/art/concept -p 'test_*.py'
"""

import math
import os
import re
import unittest

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SOURCE = os.environ.get("HOME_GROUND_SWIFT", os.path.join(ROOT, "MapleKit/Sources/MapleCore/Van/HomeGround.swift"))
PICTURE = os.path.join(ROOT, "App/Resources/Assets.xcassets/Van/VanHomePicture.imageset/syrup-van.jpg")

NUMBER = r"-?\d+(?:\.\d+)?"
TUPLE = re.compile(rf"\(\s*({NUMBER})\s*,\s*({NUMBER})\s*(?:,\s*({NUMBER})\s*)?\)")

# Things drawn on the lawn that he may walk over: the doormat, and three painted leaves lying on the grass.
ALLOWED = [(1228, 1780, 1492, 1948), (1636, 1570, 1714, 1640), (400, 1826, 456, 1894), (326, 1874, 384, 1906)]


def swift():
    with open(SOURCE, encoding="utf-8") as file:
        return file.read()


def table(name, text=None):
    """The number tuples of `static let <name> … = [ … ]`, in order."""
    text = text or swift()
    start = re.search(rf"static let {name}\b[^=]*=\s*\[", text)
    if not start:
        raise AssertionError(f"no table named {name} in HomeGround.swift")
    body = text[start.end():text.index("]\n", start.end())]
    return [tuple(float(part) for part in found.groups() if part is not None) for found in TUPLE.finditer(body)]


def perch_text(name, text=None):
    text = text or swift()
    start = re.search(rf"static let {name} = Perch\(", text)
    if not start:
        raise AssertionError(f"no perch named {name} in HomeGround.swift")
    return text[start.end():text.index("\n    )", start.end())]


def perch(name, text=None):
    """A perch's line and top: the two bracketed lists of `static let <name> = Perch(…)`."""
    lists = re.findall(r"\[([^\]]*)\]", perch_text(name, text))
    return [[tuple(float(part) for part in found.groups() if part is not None) for found in TUPLE.finditer(one)] for one in lists]


def perch_ends(name, text=None):
    """A perch's `from`, `to` and `off`."""
    body = perch_text(name, text)
    ends = re.search(rf"from: ({NUMBER}), to: ({NUMBER})", body)
    off = re.search(rf"off: HomePoint\(({NUMBER}), ({NUMBER})\)", body)
    if not ends or not off:
        raise AssertionError(f"no from, to or off in perch {name}")
    return float(ends.group(1)), float(ends.group(2)), (float(off.group(1)), float(off.group(2)))


def number(name, text=None):
    """`static let <name> = <number>`."""
    found = re.search(rf"static let {name} = ({NUMBER})\b", text or swift())
    if not found:
        raise AssertionError(f"no number named {name} in HomeGround.swift")
    return float(found.group(1))


def point(name, text=None):
    """`static let <name> = HomePoint(<x>, <y>)`."""
    found = re.search(rf"static let {name} = HomePoint\(({NUMBER}), ({NUMBER})\)", text or swift())
    if not found:
        raise AssertionError(f"no point named {name} in HomeGround.swift")
    return float(found.group(1)), float(found.group(2))


def lookup(points, x):
    if x <= points[0][0]:
        return points[0][1]
    if x >= points[-1][0]:
        return points[-1][1]
    for a, b in zip(points, points[1:]):
        if x <= b[0]:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return points[-1][1]


def close(colour, to, by):
    return all(abs(c - t) <= b for c, t, b in zip(colour, to, by))


def light(colour):
    """The lawn's top."""
    return close(colour, (160, 160, 96), (16, 16, 18))


def dark(colour):
    """The island's side-face, and the shade under things standing on the lawn."""
    return close(colour, (126, 125, 76), (16, 16, 16))


def wood(colour):
    return close(colour, (212, 148, 97), (22, 22, 22))


def bark(colour):
    return close(colour, (140, 88, 56), (24, 24, 26))


def outline(colour):
    return sum(colour) < 200


def cream(colour):
    """The van's cream paint: the open door's edge and the cut edge of its wall."""
    return colour[0] > 235 and colour[1] > 205 and colour[2] > 160


def cat(colour):
    return abs(colour[0] - colour[1]) < 14 and abs(colour[1] - colour[2]) < 14 and 90 < colour[0] < 200


def cushion_paint(colour):
    """The cushion's green, and the darker green of its stripes."""
    r, g, b = colour
    return close(colour, (157, 154, 85), (24, 24, 24)) or (g > 100 and g - b > 40 and abs(r - g) < 30)


# The perches. At their ends all of them are wood: the bench, the worktop, and the rims of the crates on the roof (the
# blanket and the cushion lie inside them; the plants right of the front crate are the cushion's green).
PERCHES = ("bench", "worktop", "roofBlanket", "roofCushion")
# The sleeping cat's box on the van's floor, and how far Pip reaches each side of his feet.
CAT = (782, 1572, 992, 1700)
HALF_WIDTH = 75
# Where Pip stands at home (`PipHome.standX`, `standY`): the bench's perch jumps down to it.
STAND = (1185, 1650)


class HomeGroundTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pixels = Image.open(PICTURE).convert("RGB").load()
        text = swift()
        cls.front = table("front", text)
        cls.back = table("back", text)
        cls.path = table("frontPath", text)
        cls.rim = float(re.search(rf"static let rim = ({NUMBER})", text).group(1))
        cls.lawn_left = number("lawnLeft", text)
        cls.lawn_right = number("lawnRight", text)

    def at(self, x, y):
        return self.pixels[int(round(x)), int(round(y))]

    def lip(self, x):
        return lookup(self.front, x) - self.rim

    def grass(self, x, y):
        colour = self.at(x, y)
        return light(colour) or dark(colour) or any(a <= x <= c and b <= y <= d for a, b, c, d in ALLOWED)

    def on_lawn(self, x, y, margin=0):
        return self.lawn_left <= x <= self.lawn_right and lookup(self.back, x) + margin <= y <= self.lip(x) - margin

    def test_the_lip_is_where_the_top_turns_into_the_side_face(self):
        misses = 0
        for x in range(100, 1751, 10):
            misses += not self.grass(x, self.lip(x) - 6) or dark(self.at(x, self.lip(x) - 6))
            misses += not dark(self.at(x, lookup(self.front, x) - 8))
        self.assertLessEqual(misses, 3)

    def test_everything_between_the_back_and_the_lip_is_grass(self):
        strays, total = [], 0
        for x in range(60, 1791, 2):
            y = lookup(self.back, x) + 2
            while y <= self.lip(x) - 2:
                total += 1
                if not self.grass(x, y):
                    strays.append((x, int(y)))
                y += 2
        self.assertGreater(total, 40000)
        self.assertLessEqual(len(strays), 10, strays[:20])

    def test_the_way_along_the_lawn_stays_on_it(self):
        for a, b in zip(self.path, self.path[1:]):
            steps = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 4))
            for step in range(steps + 1):
                x = a[0] + (b[0] - a[0]) * step / steps
                y = a[1] + (b[1] - a[1]) * step / steps
                self.assertTrue(self.on_lawn(x, y), f"({x:.0f}, {y:.0f}) between {a} and {b}")

    def test_the_trunk_line_runs_down_the_middle_of_the_bark(self):
        line = table("trunkLine")
        rows = [row for row in table("trunkBark") if line[0][1] <= row[0] <= line[-1][1]]
        self.assertGreaterEqual(len(rows), 2)
        for y, left, right in rows:
            self.assertTrue(bark(self.at(left + 4, y)) and bark(self.at(right - 4, y)), f"bark's edges at {y}")
            self.assertFalse(bark(self.at(left - 8, y)) and bark(self.at(right + 8, y)), f"bark's edges at {y}")
            x = lookup([(py, px) for px, py in line], y)
            self.assertLessEqual(abs(x - (left + right) / 2), 12, f"trunk line at {y}")
        for x, y in line[1:]:
            self.assertTrue(bark(self.at(x, y)), f"({x}, {y}) is not bark")

    def test_the_climb_ends_on_bark(self):
        # Where he leaps from, the trunk's bark shows for at least 40 px each side of his feet: he is on the trunk,
        # not standing on the van's roof or its open back door.
        x, y = table("trunkLine")[-1]
        for side in (-1, 1):
            run = 0
            while bark(self.at(x + side * (run + 1), y)) or bark(self.at(x + side * (run + 2), y)):
                run += 1
            self.assertGreaterEqual(run, 40, f"bark {'left' if side < 0 else 'right'} of ({x}, {y}): {run} px")

    def floor_front(self, text):
        return table("floorFront", text)

    def floor_landing(self, x, y, text):
        """`HomeGround.floorLanding`, for the probes of the runs from it."""
        left, right, back = number("floorLeft", text), number("floorRight", text), number("floorBack", text)
        front_table = self.floor_front(text)
        cx = min(right, max(left, x))
        front = min(lookup(front_table, cx), STAND[1])
        for corner_x, corner_y in front_table:
            if (corner_x - cx) * (corner_x - STAND[0]) < 0:
                along = (corner_x - cx) / (STAND[0] - cx)
                front = min(front, (corner_y - STAND[1] * along) / (1 - along))
        return cx, min(front, max(y, back))

    def off_the_floor(self, x, y):
        """Whether his feet at (`x`, `y`), or 3 px lower, are on the open door's cream edge, the wall's or the cat."""
        return any(cream(self.at(x, y + dy)) or cat(self.at(x, y + dy)) for dy in (0, 3))

    def test_the_floors_front_is_on_the_floor(self):
        # All along it, beside the cat, and from the back of the floor down to it: rug or floor, no cream, no cat.
        text = swift()
        left, right, back = number("floorLeft", text), number("floorRight", text), number("floorBack", text)
        front = self.floor_front(text)
        # From the door frame's corner it is held level with his spot, in front of which the floor goes on further.
        level = [i for i, (_, y) in enumerate(front) if y == STAND[1]]
        held = (front[level[0] - 1][0], front[level[-1]][0])
        for x in range(int(left), int(right) + 1, 2):
            y = back
            while y <= lookup(front, x):
                self.assertFalse(self.off_the_floor(x, y), f"floor at ({x}, {y:.0f}): {self.at(x, y)}")
                y += 2
            # And elsewhere it is the front: the cream edge begins within 14 px below it.
            if not held[0] <= x <= held[1]:
                self.assertTrue(any(cream(self.at(x, lookup(front, x) + dy)) for dy in range(15)), f"front at {x}")

    def test_the_runs_from_the_floor_to_his_spot_stay_on_it(self):
        # From wherever he comes down on the van's floor, front or back, the straight run to his spot.
        text = swift()
        left, right, back = number("floorLeft", text), number("floorRight", text), number("floorBack", text)
        for x in range(int(left), int(right) + 1, 5):
            for y in (back, 5000):
                sx, sy = self.floor_landing(x, y, text)
                for step in range(201):
                    u = step / 200
                    at = (sx + (STAND[0] - sx) * u, sy + (STAND[1] - sy) * u)
                    self.assertFalse(self.off_the_floor(*at), f"run from ({sx:.0f}, {sy:.0f}) at ({at[0]:.0f}, {at[1]:.0f})")

    def band(self, x, y, paint, gap=6):
        """The top and bottom of the run of `paint` through (`x`, `y`) in its column, over stripes up to `gap` px."""
        ends = []
        for step in (-1, 1):
            last, miss, at = y, 0, y
            while miss <= gap:
                at += step
                if paint(self.at(x, at)):
                    last, miss = at, 0
                else:
                    miss += 1
            ends.append(last)
        return ends[0], ends[1]

    def front_edge(self, x, y):
        """How far below (`x`, `y`) the first outline is."""
        below = y + 1
        while not (outline(self.at(x, below)) and outline(self.at(x, below + 1))):
            below += 1
        return below - y

    def test_the_bench_and_the_worktop_are_wood_under_his_feet(self):
        for name in ("bench", "worktop"):
            line = perch(name)[0]
            for step in range(11):
                x = line[0][0] + (line[-1][0] - line[0][0]) * step / 10
                self.assertTrue(wood(self.at(x, lookup(line, x))), f"{name} at {x:.0f}")
        # The worktop's top is deep and all wood, so its front edge pins the line: his feet are 30 to 58 px behind
        # it (42 to 49 now), on the top and clear of its lip.
        line = perch("worktop")[0]
        for step in range(11):
            x = line[0][0] + (line[-1][0] - line[0][0]) * step / 10
            behind = self.front_edge(x, lookup(line, x))
            self.assertTrue(30 <= behind <= 58, f"worktop at {x:.0f}: its front edge is {behind} px below")

    def test_the_floor_beside_the_cat_is_clear(self):
        text = swift()
        left, right, back = number("floorLeft", text), number("floorRight", text), number("floorBack", text)
        # Clear of the sleeping cat by his half-width, and of the cream edges of the door (left) and the wall (right).
        self.assertGreaterEqual(left - HALF_WIDTH, CAT[2], "floorLeft is too near the cat")
        x = left
        while x <= right:
            colour = self.at(x, back)
            self.assertFalse(cream(colour) or cat(colour), f"floor at ({x:.0f}, {back:.0f}): {colour}")
            x += 5
        for x in range(CAT[0], CAT[2] + 1, 2):
            for y in range(CAT[1], CAT[3] + 1, 2):
                if cat(self.at(x, y)):
                    self.assertLess(x, left - HALF_WIDTH, f"the cat reaches ({x}, {y})")

    def test_the_perches_ends_are_on_them(self):
        text = swift()
        for name in PERCHES:
            line = perch(name, text)[0]
            start, end, _ = perch_ends(name, text)
            self.assertTrue(start <= line[0][0] and end >= line[-1][0], f"{name}: its line runs past from or to")
            for x in (start, end):
                y = lookup(line, x)
                near = [
                    self.at(x + dx, y + dy) for dx in range(-10, 11) for dy in range(-10, 11) if dx * dx + dy * dy <= 100
                ]
                self.assertTrue(any(wood(c) for c in near), f"{name}'s end at ({x:.0f}, {y:.0f})")

    def test_the_bench_top_is_the_bench(self):
        top = perch("bench")[1]
        middle = (sum(x for x, _ in top) / len(top), sum(y for _, y in top) / len(top))
        self.assertTrue(wood(self.at(*middle)), f"the bench top's middle {middle}")
        for x, y in top:
            # Each corner is on the bench's outline, and halfway in from it is the bench's wood.
            near = [self.at(x + dx, y + dy) for dx in range(-6, 7) for dy in range(-6, 7) if dx * dx + dy * dy <= 36]
            self.assertTrue(any(outline(c) for c in near), f"bench top corner ({x}, {y}) is off its outline")
            self.assertTrue(wood(self.at((x + middle[0]) / 2, (y + middle[1]) / 2)), f"bench top corner ({x}, {y})")

    def test_where_he_jumps_down_to_is_ground(self):
        text = swift()
        left, right, back = number("floorLeft", text), number("floorRight", text), number("floorBack", text)
        for name in PERCHES:
            x, y = perch_ends(name, text)[2]
            if (x, y) == STAND:
                self.assertTrue(left <= x <= right and y >= back, f"{name} jumps down to {(x, y)}")
            else:
                self.assertTrue(self.on_lawn(x, y, margin=8) and self.grass(x, y), f"{name} jumps down to {(x, y)}")

    def test_the_leap_spot_and_the_doormat_are_on_the_lawn(self):
        text = swift()
        for name in ("leapTo", "doormat"):
            x, y = point(name, text)
            self.assertTrue(self.on_lawn(x, y, margin=8) and self.grass(x, y), f"{name} at {(x, y)}")

    def test_the_roof_crates_lines_are_on_the_blanket_and_the_cushion(self):
        blanket = perch("roofBlanket")[0]
        cushion = perch("roofCushion")[0]
        for step in range(6):
            x = blanket[0][0] + (blanket[-1][0] - blanket[0][0]) * step / 5
            r, g, b = self.at(x, lookup(blanket, x))
            self.assertTrue(r > 200 and 120 < g < 190 and b < 120, f"blanket at {x:.0f}: {(r, g, b)}")
        # Along the whole cushion, in the middle of the green that shows in each column.
        for x in range(int(cushion[0][0]), int(cushion[-1][0]) - 9, 10):
            y = lookup(cushion, x)
            # (On it to within a stripe's edge.)
            on = [y + dy for dy in (0, -1, 1, -2, 2, -3, 3, -4, 4) if cushion_paint(self.at(x, y + dy))]
            self.assertTrue(on, f"cushion at {x}: {self.at(x, y)}")
            top, bottom = self.band(x, on[0], cushion_paint)
            self.assertLessEqual(abs(y - (top + bottom) / 2), 9, f"cushion at {x}: {y:.0f} in {top}...{bottom}")


if __name__ == "__main__":
    unittest.main()

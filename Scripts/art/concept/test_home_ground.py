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


def perch(name, text=None):
    """A perch's line and top: the two bracketed lists of `static let <name> = Perch(…)`."""
    text = text or swift()
    start = re.search(rf"static let {name} = Perch\(", text)
    if not start:
        raise AssertionError(f"no perch named {name} in HomeGround.swift")
    body = text[start.end():text.index("\n    )", start.end())]
    lists = re.findall(r"\[([^\]]*)\]", body)
    return [[tuple(float(part) for part in found.groups() if part is not None) for found in TUPLE.finditer(one)] for one in lists]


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


class HomeGroundTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pixels = Image.open(PICTURE).convert("RGB").load()
        text = swift()
        cls.front = table("front", text)
        cls.back = table("back", text)
        cls.path = table("frontPath", text)
        cls.rim = float(re.search(rf"static let rim = ({NUMBER})", text).group(1))

    def at(self, x, y):
        return self.pixels[int(round(x)), int(round(y))]

    def lip(self, x):
        return lookup(self.front, x) - self.rim

    def grass(self, x, y):
        colour = self.at(x, y)
        return light(colour) or dark(colour) or any(a <= x <= c and b <= y <= d for a, b, c, d in ALLOWED)

    def on_lawn(self, x, y, margin=0):
        return 60 <= x <= 1790 and lookup(self.back, x) + margin <= y <= self.lip(x) - margin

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
        for y, left, right in table("trunkBark"):
            self.assertTrue(bark(self.at(left + 4, y)) and bark(self.at(right - 4, y)), f"bark's edges at {y}")
            self.assertFalse(bark(self.at(left - 8, y)) and bark(self.at(right + 8, y)), f"bark's edges at {y}")
            x = lookup([(py, px) for px, py in line], y)
            self.assertLessEqual(abs(x - (left + right) / 2), 12, f"trunk line at {y}")
        for x, y in line[1:]:
            self.assertTrue(bark(self.at(x, y)), f"({x}, {y}) is not bark")

    def test_the_bench_and_the_worktop_are_wood_under_his_feet(self):
        for name in ("bench", "worktop"):
            line = perch(name)[0]
            for step in range(11):
                x = line[0][0] + (line[-1][0] - line[0][0]) * step / 10
                self.assertTrue(wood(self.at(x, lookup(line, x))), f"{name} at {x:.0f}")

    def test_the_roof_crates_lines_are_on_the_blanket_and_the_cushion(self):
        blanket = perch("roofBlanket")[0]
        cushion = perch("roofCushion")[0]
        for step in range(6):
            x = blanket[0][0] + (blanket[-1][0] - blanket[0][0]) * step / 5
            r, g, b = self.at(x, lookup(blanket, x))
            self.assertTrue(r > 200 and 120 < g < 190 and b < 120, f"blanket at {x:.0f}: {(r, g, b)}")
        r, g, b = self.at(1310, lookup(cushion, 1310))
        self.assertTrue(close((r, g, b), (157, 154, 85), (24, 24, 24)), f"cushion: {(r, g, b)}")


if __name__ == "__main__":
    unittest.main()

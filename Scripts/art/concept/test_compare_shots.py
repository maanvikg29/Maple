"""Tests for the before-and-after comparer (`compare_shots.py`). Run them all from the repository's root with:

    python3 -I -m unittest discover -s Scripts/art/concept -p 'test_*.py'
"""

import contextlib
import io
import pathlib
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compare_shots

# An iPhone 17 screenshot's size, and a box of home's picture with the drawing in it.
SCREEN = (1206, 2622)
BOX = "930,1300,1390,1760"
SHARP = "1000,1350,1300,1700"


def drawing():
    """A screenshot-sized picture with a few hard-edged outlined shapes over the box, like his ink on fur."""
    image = Image.new("RGB", SCREEN, (240, 200, 160))
    draw = ImageDraw.Draw(image)
    for i in range(6):
        x, y = 640 + 40 * i, 860 + 35 * i
        draw.ellipse((x, y, x + 60, y + 90), fill=(200, 90, 60), outline=(40, 25, 20), width=4)
    return image


class CompareShotsTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = pathlib.Path(self.folder.name)
        self.before = self.root / "before.png"
        drawing().save(self.before)
        self.blurred = self.root / "blurred.png"
        drawing().filter(ImageFilter.GaussianBlur(0.5)).save(self.blurred)

    def run_compare(self, after, *extra):
        out = io.StringIO()
        argv = sys.argv
        sys.argv = ["compare_shots.py", str(self.before), str(after), "home", BOX, str(self.root / "sheet.png"), *extra]
        try:
            with contextlib.redirect_stdout(out):
                code = compare_shots.main()
        finally:
            sys.argv = argv
        return code, out.getvalue()

    def test_a_picture_matches_itself_with_a_sharpness_box(self):
        code, text = self.run_compare(self.before, "--sharp", SHARP)
        self.assertEqual(code, 0, text)
        self.assertIn("match", text)
        self.assertIn("sharpness", text)

    def test_a_blur_of_half_a_pixel_is_different_with_a_sharpness_box(self):
        code, text = self.run_compare(self.blurred, "--sharp", SHARP)
        self.assertEqual(code, 1, text)
        self.assertIn("DIFFERENT", text)

    def test_without_a_sharpness_box_the_output_is_as_before(self):
        code, text = self.run_compare(self.blurred)
        self.assertNotIn("sharpness", text)
        self.assertEqual(text.strip().splitlines()[-1], "match" if code == 0 else "DIFFERENT")

    def test_a_sharpness_box_needs_four_numbers(self):
        with self.assertRaises(SystemExit):
            self.run_compare(self.before, "--sharp", "1,2,3")


if __name__ == "__main__":
    unittest.main()

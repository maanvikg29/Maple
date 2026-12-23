"""Tests for Pip's bend, his fills and the files the bend is written into (`pip_rig.py`). Run them all from the
repository's root with:

    python3 -I -m unittest discover -s Scripts/art/concept -p 'test_*.py'
"""

import unittest

import numpy as np

import pip_rig

DEGREE = np.pi / 180
# Points spread over him: crown, cheek, chest, belly, tail, both ears, both arms, a foot (close-up px).
POINTS = np.array([(500, 250), (580, 330), (470, 450), (520, 560), (300, 300), (530, 190), (430, 215), (430, 495),
                   (615, 410), (590, 430), (460, 680)], np.float64)
# A few points inside each limb's layers.
LIMB_POINTS = {"none": [(500, 250), (580, 330), (470, 450), (520, 560), (460, 680)], "tail": [(250, 250), (300, 300),
               (380, 230)], "farEar": [(530, 195)], "nearEar": [(440, 214)], "nearArm": [(430, 495)],
               "farArm": [(615, 410)], "farArmRest": [(590, 430)]}


class BendTests(unittest.TestCase):
    def test_smootherstep_runs_from_0_to_1_with_flat_ends(self):
        self.assertEqual(float(pip_rig.smootherstep(10, 20, 10)), 0.0)
        self.assertEqual(float(pip_rig.smootherstep(10, 20, 20)), 1.0)
        self.assertEqual(float(pip_rig.smootherstep(10, 20, 15)), 0.5)
        self.assertEqual(float(pip_rig.smootherstep(20, 10, 25)), 0.0)
        self.assertEqual(float(pip_rig.smootherstep(20, 10, 5)), 1.0)
        near_end = float(pip_rig.smootherstep(0, 1, 0.999))
        self.assertGreater(near_end, 0.999999)

    def test_turned_is_clockwise_as_drawn(self):
        x, y = pip_rig.turned(np.array(11.0), np.array(5.0), (10.0, 5.0), np.pi / 2)
        self.assertAlmostEqual(float(x), 10.0)
        self.assertAlmostEqual(float(y), 6.0)

    def test_at_rest_nothing_moves(self):
        for limb in pip_rig.PIP_LIMB:
            fx, fy = pip_rig.forward(POINTS[:, 0], POINTS[:, 1], 0.0, 0.0, limb, 0.0)
            np.testing.assert_allclose(fx, POINTS[:, 0], atol=1e-9)
            np.testing.assert_allclose(fy, POINTS[:, 1], atol=1e-9)
            np.testing.assert_allclose(pip_rig.stretch(POINTS[:, 0], POINTS[:, 1], 0.0, 0.0, limb, 0.0), 1.0, atol=1e-9)

    def test_high_on_his_head_a_head_turn_is_a_plain_turn_about_his_neck(self):
        fx, fy = pip_rig.forward(np.array(500.0), np.array(250.0), 0.0, 9 * DEGREE, "none", 0.0)
        ex, ey = pip_rig.turned(np.array(500.0), np.array(250.0), pip_rig.NECK, 9 * DEGREE)
        self.assertAlmostEqual(float(fx), float(ex), places=9)
        self.assertAlmostEqual(float(fy), float(ey), places=9)

    def test_his_feet_never_move_with_his_chest_or_head(self):
        fx, fy = pip_rig.forward(np.array(460.0), np.array(680.0), 4 * DEGREE, 9 * DEGREE, "none", 0.0)
        self.assertEqual((float(fx), float(fy)), (460.0, 680.0))

    def test_his_tail_leans_with_his_chest_but_never_turns_with_his_head(self):
        tip = (np.array(380.0), np.array(230.0))
        self.assertEqual(tuple(map(float, pip_rig.forward(*tip, 0.0, 9 * DEGREE, "tail", 0.0))), (380.0, 230.0))
        self.assertNotEqual(tuple(map(float, pip_rig.forward(*tip, 4 * DEGREE, 0.0, "tail", 0.0))), (380.0, 230.0))

    def test_a_limb_turns_its_tip_and_keeps_its_root(self):
        for limb, (root, axis, start, end) in pip_rig.LIMBS.items():
            rx, ry = pip_rig.forward(np.array(root[0]), np.array(root[1]), 0.0, 0.0, limb, 10 * DEGREE)
            self.assertAlmostEqual(float(rx), root[0], places=9, msg=limb)
            self.assertAlmostEqual(float(ry), root[1], places=9, msg=limb)
            tip = (np.array(root[0] + axis[0] * (end + 5)), np.array(root[1] + axis[1] * (end + 5)))
            tx, ty = pip_rig.forward(*tip, 0.0, 0.0, limb, 10 * DEGREE)
            ex, ey = pip_rig.turned(*tip, root, 10 * DEGREE)
            self.assertAlmostEqual(float(tx), float(ex), places=9, msg=limb)
            self.assertAlmostEqual(float(ty), float(ey), places=9, msg=limb)

    def test_the_seam_distance_is_positive_above_negative_below_and_never_jumps(self):
        self.assertGreater(float(pip_rig.seam_distance(np.array(482.0), np.array(300.0))), 0)
        self.assertLess(float(pip_rig.seam_distance(np.array(482.0), np.array(500.0))), 0)
        # Down every column across the seam, including the steep ends, it changes by no more than the step.
        for x in np.linspace(251, 659, 69):
            ys = np.arange(150.0, 550.0, 0.25)
            d = pip_rig.seam_distance(np.full_like(ys, x), ys)
            self.assertLessEqual(float(np.abs(np.diff(d)).max()), 0.25 + 1e-9, x)
            self.assertGreater(float(d[0]), 0, x)
            self.assertLess(float(d[-1]), 0, x)

    def test_the_source_bends_back_to_the_point_at_every_limit(self):
        for limb, points in LIMB_POINTS.items():
            x, y = np.array(points, np.float64).T
            for chest in (-4.0, 4.0):
                for head in (-9.0, 9.0):
                    for turn in pip_rig.limits_of(limb):
                        args = (chest * DEGREE, head * DEGREE, limb, turn * DEGREE)
                        px, py = pip_rig.source(*pip_rig.forward(x, y, *args), *args)
                        self.assertLessEqual(float(np.hypot(px - x, py - y).max()), 0.1, (limb, chest, head, turn))


class FillTests(unittest.TestCase):
    def test_box_blur_keeps_a_flat_colour_and_spreads_a_dot(self):
        flat = np.full((9, 9), 7.0)
        np.testing.assert_allclose(pip_rig.box_blur(flat, 2), 7.0)
        dot = np.zeros((9, 9))
        dot[4, 4] = 25.0
        np.testing.assert_allclose(pip_rig.box_blur(dot, 2)[2:7, 2:7], 1.0)

    def test_grown_grows_by_a_square(self):
        dot = np.zeros((11, 11), bool)
        dot[5, 5] = True
        self.assertEqual(int(pip_rig.grown(dot, 3).sum()), 49)

    def test_settled_carries_a_ramp_across_a_hole(self):
        ramp = np.tile(np.arange(30.0)[None, :, None], (30, 1, 3)) * 4
        hole = np.zeros((30, 30), bool)
        hole[10:20, 10:20] = True
        start = ramp.copy()
        start[hole] = 0
        out = pip_rig.settled(start, ~hole, hole, 2000)
        np.testing.assert_allclose(out[hole], ramp[hole], atol=0.5)

    def test_continued_paints_a_region_from_the_colours_round_it(self):
        rgb = np.zeros((20, 20, 3))
        rgb[:, :10] = (200.0, 100.0, 50.0)
        known = np.zeros((20, 20), bool)
        known[:, :10] = True
        region = np.zeros((20, 20), bool)
        region[5:15, 10:14] = True
        out = pip_rig.continued(rgb, known, region, 1.0)
        np.testing.assert_allclose(out[region], np.broadcast_to((200.0, 100.0, 50.0), (40, 3)))

    def test_the_convex_hull_bridges_a_bite_and_keeps_the_corners_out(self):
        yy, xx = np.mgrid[0:40, 0:40]
        crescent = (np.hypot(xx - 20, yy - 20) < 15) & ~(np.hypot(xx - 32, yy - 20) < 8)
        hull = pip_rig.convex_hull(crescent)
        self.assertTrue(hull[crescent].all())
        self.assertTrue(hull[20, 30])
        self.assertFalse(hull[3, 3])
        square = np.zeros((10, 10), bool)
        square[2:6, 3:8] = True
        np.testing.assert_array_equal(pip_rig.convex_hull(square), square)

    def test_his_belly_under_his_near_paw_is_one_convex_oval(self):
        # Where his paw hides it, the patch is the smallest convex shape round all of it that shows, inside him.
        pale = [pale for _, _, pale, _, _ in pip_rig.fill_regions()["body"] if pale is not None][0]
        hull = pip_rig.convex_hull(pip_rig.belly_seen()) & pip_rig.layer_masks()["pip"]
        self.assertEqual(int((pale ^ hull).sum()), 0)

    def test_a_crack_is_a_see_through_pixel_deep_inside_him(self):
        yy, xx = np.mgrid[0:60, 0:60]
        alpha = np.clip(25.5 - np.hypot(xx - 30, yy - 30), 0, 1)
        self.assertFalse(pip_rig.cracks(alpha).any())
        alpha[30, 30] = 0.5
        self.assertTrue(pip_rig.cracks(alpha)[30, 30])


class GeneratedTests(unittest.TestCase):
    def test_the_swift_geometry_says_where_it_comes_from(self):
        text = pip_rig.geometry_swift()
        self.assertTrue(text.startswith("// Generated by Scripts/art/concept/pip_rig.py; do not edit.\n"))
        self.assertIn("PipBendPoint(250.0, 360.0), PipBendPoint(330.0, 372.0)", text)
        self.assertIn("public static let sourceSteps = 12\n}\n", text)

    def test_the_metal_header_has_every_constant(self):
        text = pip_rig.geometry_metal()
        for name in ("PIP_NECK", "PIP_WAIST", "PIP_SEAM_COUNT = 15", "PIP_SEAM[15]", "PIP_SEAM_TOP", "PIP_HEAD_BAND_MIN",
                     "PIP_HEAD_BAND_PER_DISTANCE", "PIP_HEAD_BAND_BELOW", "PIP_CHEST_LOW", "PIP_CHEST_HIGH",
                     "PIP_LIMB_ROOT[7]", "PIP_LIMB_AXIS[7]", "PIP_LIMB_START[7]", "PIP_LIMB_END[7]", "PIP_SOURCE_STEPS = 12"):
            self.assertIn(name, text)
        self.assertIn("float2(0.041f, 0.999f)", text)

    def test_the_samples_cover_every_limb_on_a_grid(self):
        drawn = {}
        for i, layer in enumerate(pip_rig.ORDER):
            mask = np.zeros((880, 880), bool)
            mask[100 + 50 * i:140 + 50 * i, 200:240] = True
            drawn[layer] = mask
        text = pip_rig.bend_samples_swift(drawn)
        for limb in pip_rig.PIP_LIMB:
            self.assertEqual(text.count(f"PipLimb.{limb}: pairs(["), 1, limb)
        self.assertIn("static let points: [PipLimb: [PipBendPoint]] = [", text)


if __name__ == "__main__":
    unittest.main()

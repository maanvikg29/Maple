"""Tests for Pip's cut into layers (`pip_rig.py`). Run them all from the repository's root with:

    python3 -I -m unittest discover -s Scripts/art/concept -p 'test_*.py'
"""

import unittest

import numpy as np
from PIL import Image

import pip_rig

art = pip_rig.art


def pieces(mask):
    """How many separate pieces a mask is in (4 neighbours)."""
    return len(np.unique(art.label(mask))) - 1


class CutTests(unittest.TestCase):
    def test_a_wall_is_as_wide_as_asked(self):
        wall = pip_rig.wall([(100, 200), (300, 200)], 5)
        self.assertEqual(int(wall[:, 200].sum()), 5)
        self.assertFalse(wall[:, 90].any())

    def test_a_scrap_cut_off_from_its_part_goes_to_the_part_round_it(self):
        him = np.zeros((20, 20), bool)
        him[2:18, 2:18] = True
        left = np.zeros_like(him)
        left[2:18, 2:10] = True
        right = him & ~left
        left[5, 14], right[5, 14] = True, False
        parts = pip_rig.one_piece({"left": left, "right": right}, him)
        self.assertFalse(parts["left"][5, 14])
        self.assertTrue(parts["right"][5, 14])
        self.assertEqual(pieces(parts["left"]), 1)
        self.assertFalse((parts["left"] & parts["right"]).any())

    def test_exact_alpha_lays_the_pixel_back_with_his_feet(self):
        whole = np.array([1.0, 0.75, 0.5, 0.2])
        foot = np.array([0.0, 0.5, 0.0, 0.5])
        alpha = pip_rig.exact_alpha(np.ones(4), whole, [foot])
        np.testing.assert_allclose(1 - (1 - alpha) * (1 - foot), np.maximum(whole, foot), atol=1e-12)
        self.assertEqual(alpha[0], 1.0)

    def test_exact_alpha_is_nothing_where_the_layer_owns_nothing(self):
        self.assertFalse(pip_rig.exact_alpha(np.zeros(3), np.array([1.0, 0.5, 0.0]), []).any())

    def test_a_free_pixel_goes_to_its_nearest_owner_and_a_tie_to_the_later_one(self):
        first = np.zeros((1, 9), bool)
        first[0, 0] = True
        later = np.zeros((1, 9), bool)
        later[0, 8] = True
        own = pip_rig.spread_owners({"first": first, "later": later}, np.ones((1, 9), bool))
        self.assertEqual(own["first"][0].tolist(), [True] * 4 + [False] * 5)
        self.assertEqual(own["later"][0].tolist(), [False] * 4 + [True] * 5)


class LayerMaskTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.masks = pip_rig.layer_masks()
        cls.him = cls.masks["pip"] | cls.masks["homePip"]
        cls.luma = np.asarray(Image.open(art.CONCEPTS / "pip-from-van.jpg").convert("L"))

    def test_no_two_parts_overlap(self):
        for i, first in enumerate(pip_rig.CUT):
            for second in pip_rig.CUT[i + 1:]:
                self.assertFalse((self.masks[first] & self.masks[second]).any(), f"{first} and {second}")

    def test_the_parts_and_his_feet_are_all_of_him(self):
        union = (art.polygon(art.NEAR_FOOT) | art.polygon(art.FAR_FOOT)) & self.him
        for name in pip_rig.CUT:
            union |= self.masks[name]
        self.assertTrue(np.array_equal(union, self.him))

    def test_each_part_is_one_piece_inside_him(self):
        for name in pip_rig.CUT:
            mask = self.masks[name]
            self.assertGreater(int(mask.sum()), 1000, name)
            self.assertFalse((mask & ~self.him).any(), name)
            self.assertEqual(pieces(mask), 1, name)

    def test_his_feet_are_cut_as_they_have_been(self):
        old = art.home_masks()
        self.assertTrue(np.array_equal(self.masks["footNear"], old["near"]))
        self.assertTrue(np.array_equal(self.masks["footFar"], old["far"]))

    def test_each_part_has_its_own_patch_of_fur(self):
        for name, (x, y) in pip_rig.SEEDS.items():
            self.assertTrue(self.masks[name][y, x], name)

    def test_lines_meeting_at_a_root_go_with_their_own_part(self):
        # His tail's top line and his head's top outline at his near ear's roots, and his far arm's top outline at his
        # cheek: the part in front keeps none of them, so none moves with it.
        for what, (points, owner, giver) in pip_rig.HANDED_ON.items():
            # Their lines' own pixels, that is: a pale pixel of soft edge may go back as a scrap (`one_piece`).
            zone = art.polygon(points) & self.him & (self.luma < 72)
            self.assertFalse((self.masks[giver] & zone).any(), what)
            self.assertTrue(self.masks[owner][zone].sum() > 0, what)


class SizeTests(unittest.TestCase):
    def test_every_pixel_of_him_has_one_owner_at_both_sizes(self):
        # Every pixel he covers at least 5% of (past that is his soft edge's faintest ringing), except deep in a foot
        # or where his feet's soft edges already make him up.
        masks = pip_rig.layer_masks()
        for size, outline in ((pip_rig.tree_size(), masks["pip"]), (pip_rig.home_size(), masks["homePip"])):
            count = sum(size.own[name].astype(int) for name in pip_rig.CUT)
            feet = size.small((art.polygon(art.NEAR_FOOT) | art.polygon(art.FAR_FOOT)) & outline)
            by_feet = 1 - (1 - size.fixed[0]) * (1 - size.fixed[1]) >= size.whole - 1e-9
            needs = (size.whole >= 0.05) & (feet < 1) & ~by_feet
            self.assertLessEqual(int(count.max()), 1)
            self.assertFalse((needs & (count == 0)).any(), size.scale)

    def test_the_sizes_are_the_boxes(self):
        self.assertEqual(pip_rig.tree_size().shape, (580, 610))
        self.assertEqual(pip_rig.home_size().shape, (440, 440))


class LayerBoxTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.drawn = pip_rig.drawn_masks([(size, pip_rig.every_layer(size))
                                         for size in (pip_rig.tree_size(), pip_rig.home_size())])
        cls.faces = pip_rig.face_extents()
        cls.boxes = pip_rig.layer_boxes(cls.drawn, cls.faces)

    def moved(self, layer, pose):
        """The layer's drawn pixel centres moved by `pose` ({part: degrees})."""
        limb = pip_rig.LAYER_LIMB[layer]
        ys, xs = np.nonzero(self.drawn[layer])
        turn = pose.get(pip_rig.LIMB_ANGLE[limb], 0.0) if limb != "none" else 0.0
        return pip_rig.forward(xs + 0.5, ys + 0.5, np.radians(pose.get("chest", 0.0)), np.radians(pose.get("head", 0.0)),
                               limb, np.radians(turn))

    def assertInside(self, x, y, box, margin, what):
        x0, y0, x1, y1 = box
        self.assertGreaterEqual(float(np.min(x)) - x0, margin, what)
        self.assertGreaterEqual(float(np.min(y)) - y0, margin, what)
        self.assertGreaterEqual(x1 - float(np.max(x)), margin, what)
        self.assertGreaterEqual(y1 - float(np.max(y)), margin, what)

    def test_the_eight_bent_layers_have_whole_pixel_boxes(self):
        self.assertEqual(list(self.boxes), ["tail", "farEar", "body", "farArmRest", "farArm", "nearArm", "head", "nearEar"])
        for layer, box in self.boxes.items():
            self.assertTrue(all(isinstance(v, int) for v in box), layer)
            self.assertLess(box[0], box[2], layer)
            self.assertLess(box[1], box[3], layer)

    def test_each_box_holds_its_layer_at_rest_with_the_margin_to_spare(self):
        for layer, box in self.boxes.items():
            self.assertInside(*self.moved(layer, {}), box, pip_rig.BOX_MARGIN, layer)

    def test_every_limit_at_once_keeps_every_pixel_inside_its_box(self):
        for sign in (1, -1):
            pose = {part: sign * reach for part, reach in pip_rig.LIMITS.items()}
            for layer, box in self.boxes.items():
                self.assertInside(*self.moved(layer, pose), box, 0, f"{layer} {pose}")

    def test_the_heads_box_holds_the_sweat_drop(self):
        for scale in (1.0, 0.5):
            x0, y0, x1, y1 = self.faces[("Sweat", scale)]
            bx0, by0, bx1, by1 = self.boxes["head"]
            self.assertTrue(bx0 <= x0 and by0 <= y0 and x1 <= bx1 and y1 <= by1, scale)

    def test_edge_pixels_alone_give_the_same_box_as_all_of_them(self):
        self.assertEqual(pip_rig.mask_box(self.drawn["tail"], "tail", edges_only=True),
                         pip_rig.mask_box(self.drawn["tail"], "tail", edges_only=False))

    def test_the_gate_passes_the_boxes_and_stops_one_too_small(self):
        poses = pip_rig.gate_poses(20)
        self.assertEqual(pip_rig.check_boxes(self.drawn, self.boxes, poses), [])
        x0, y0, x1, y1 = self.boxes["tail"]
        small = dict(self.boxes, tail=(x0, y0, x1, (y0 + y1) // 2))
        failures = pip_rig.check_boxes(self.drawn, small, poses)
        self.assertEqual(len(failures), 1)
        self.assertTrue(failures[0].startswith("tail leaves its box by "), failures[0])

    def test_the_swift_boxes_say_where_they_come_from_and_name_all_eight(self):
        text = pip_rig.layer_boxes_swift(self.boxes)
        self.assertTrue(text.startswith(pip_rig.GENERATED))
        for layer, (x0, y0, x1, y1) in self.boxes.items():
            self.assertIn(f"    public static let {layer} = PipLayerBox(x0: {x0}, y0: {y0}, x1: {x1}, y1: {y1})\n", text)
        self.assertIn("public enum PipLayerBoxes {", text)


if __name__ == "__main__":
    unittest.main()

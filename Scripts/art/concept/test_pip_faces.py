"""Tests for Pip's faces (`pip_faces.py`). Run them all from the repository's root with:

    python3 -I -m unittest discover -s Scripts/art/concept -p 'test_*.py'
"""

import unittest

import numpy as np
from PIL import Image

import pip_faces

FACES = pip_faces.FACES
NONE = (0.0, 0.0)


class StackTests(unittest.TestCase):
    def test_as_drawn_looking_ahead_needs_nothing(self):
        self.assertEqual(pip_faces.stack(FACES["asDrawn"]), [])

    def test_looking_somewhere_moves_his_real_eyes_inside_their_patches(self):
        self.assertEqual(pip_faces.stack(FACES["asDrawn"], (1.0, -0.5)), [
            ("CoverNear", NONE, None), ("CoverFar", NONE, None),
            ("EyeNear", (7.0, -3.5), "PatchNear"), ("EyeFar", (2.5, -3.5), "PatchFar")])

    def test_half_closed_eyes_lay_their_lid_over_the_moved_eye(self):
        self.assertEqual(pip_faces.stack(FACES["sleepy"], (0.0, 1.0)), [
            ("CoverNear", NONE, None), ("CoverFar", NONE, None),
            ("EyeNear", (0.0, 7.0), "PatchNear"), ("LidNear", (0.0, 7.0), "PatchNear"),
            ("EyeFar", (0.0, 7.0), "PatchFar"), ("LidFar", (0.0, 7.0), "PatchFar")])

    def test_happy_is_closed_eyes_an_open_smile_and_a_blush(self):
        self.assertEqual(pip_faces.stack(FACES["happy"]), [
            ("CoverNear", NONE, None), ("CoverFar", NONE, None),
            ("HappyNear", NONE, "PatchNear"), ("HappyFar", NONE, "PatchFar"),
            ("CoverMouth", NONE, None), ("Smile", NONE, None), ("Blush", NONE, None)])

    def test_a_tongue_needs_no_cover_and_extras_come_last(self):
        self.assertEqual(pip_faces.stack(FACES["cheeky"]), [
            ("CoverNear", NONE, None), ("HappyNear", NONE, "PatchNear"), ("TongueOut", NONE, None)])
        self.assertEqual(pip_faces.stack(FACES["oops"]), [
            ("CoverMouth", NONE, None), ("Wobble", NONE, None), ("BrowsWorried", NONE, None), ("Sweat", NONE, None)])

    def test_wide_eyes_move_with_his_gaze_inside_their_patches_over_an_oh(self):
        self.assertEqual(pip_faces.stack(FACES["surprised"], (0.5, -0.5)), [
            ("CoverNear", NONE, None), ("CoverFar", NONE, None),
            ("WideNear", (3.5, -3.5), "PatchNear"), ("WideFar", (1.25, -3.5), "PatchFar"),
            ("CoverMouth", NONE, None), ("Oh", NONE, None)])

    def test_soft_eyes_are_their_covers_then_their_shapes(self):
        self.assertEqual(pip_faces.stack(FACES["content"]), [
            ("CoverNear", NONE, None), ("CoverFar", NONE, None),
            ("SoftNear", NONE, "PatchNear"), ("SoftFar", NONE, "PatchFar")])

    def test_every_face_uses_only_overlays_that_are_made(self):
        for name, face in FACES.items():
            for overlay, _, mask in pip_faces.stack(face, (0.3, 0.3)):
                self.assertIn(overlay, pip_faces.OVERLAYS, name)
                if mask is not None:
                    self.assertIn(mask, pip_faces.OVERLAYS, name)


class MovingTests(unittest.TestCase):
    def test_rings_grow_a_step_at_a_time(self):
        dot = np.zeros((9, 9), bool)
        dot[4, 4] = True
        rings = pip_faces.rings(dot, 2)
        self.assertEqual([int(r.sum()) for r in rings], [1, 9, 25])

    def test_a_whole_pixel_move_moves_exactly(self):
        values = np.zeros((10, 10))
        values[3, 4] = 1.0
        moved = pip_faces.shifted(values, 2, 1)
        self.assertAlmostEqual(float(moved[4, 6]), 1.0)
        self.assertAlmostEqual(float(moved.sum()), 1.0)

    def test_a_moved_sticker_keeps_its_colour_at_its_fading_edge(self):
        pixels = np.zeros((12, 12, 4))
        pixels[4:8, 4:8] = (200.0, 40.0, 10.0, 255.0)
        out = pip_faces.moved(pixels, 0.5, 0.0)
        seen = out[..., 3] > 1
        np.testing.assert_allclose(out[seen][:, :3], np.broadcast_to((200.0, 40.0, 10.0), (int(seen.sum()), 3)), atol=1.0)


class FaceArtTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.maple = pip_faces.face_art(1.0)
        cls.home = pip_faces.face_art(0.5)

    def test_his_lines_bleed_7_px_in_the_close_up_so_its_holes_reach_6(self):
        self.assertEqual((self.maple.bleed, self.maple.reach), (7, 6))

    def test_home_finds_his_features_at_half_the_close_ups_place(self):
        for eye in ("near", "far"):
            ys, xs = np.nonzero(self.maple.eyes[eye])
            hy, hx = np.nonzero(self.home.eyes[eye])
            self.assertLess(abs(hx.mean() - xs.mean() / 2), 1.0, eye)
            self.assertLess(abs(hy.mean() - ys.mean() / 2), 1.0, eye)

    def test_a_real_eye_is_solid_near_it_fades_out_and_stays_on_its_patch(self):
        for art_ in (self.maple, self.home):
            alpha = art_.sticker("near")
            self.assertTrue((alpha[art_.eyes["near"]] == 1).all())
            self.assertFalse((alpha[~art_.clips["near"]] > 0).any())
            self.assertGreater(len(np.unique(alpha)), 2)

    def test_a_moved_overlay_never_shows_past_its_patch(self):
        fa = self.maple
        w, h = fa.window[2:]
        black = Image.new("RGBA", (w, h), (0, 0, 0, 255))
        layers = {"EyeFar": black, "PatchFar": pip_faces.overlays(1.0)["PatchFar"]}
        out = pip_faces.composite(fa, layers, [("EyeFar", (2.5, 0.0), "PatchFar")])
        mask = np.asarray(layers["PatchFar"].getchannel("A"))
        picture = fa.crop(fa.picture)
        np.testing.assert_array_equal(out[mask == 0], picture[mask == 0])
        self.assertTrue((out[mask == 255] < 1).all())

    def test_the_gaze_check_finds_an_eye_shape_cut_by_its_patch(self):
        fa = self.maple
        cx, cy = pip_faces.CENTRES["far"]
        ink = fa.ink()
        ink.ellipse(*fa.in_window([(cx, cy)])[0], 14.0, 18.0, pip_faces.EYE_INK)
        layers = dict(pip_faces.overlays(1.0), WideFar=fa.drawn(ink))
        cuts = pip_faces.gaze_cuts(fa, layers)
        self.assertGreater(max(cut for _, _, cut, _ in cuts["WideFar"]), 0)

    def test_nothing_that_moves_with_his_gaze_is_cut_by_its_patch(self):
        for art_ in (self.maple, self.home):
            cuts = pip_faces.gaze_cuts(art_, pip_faces.overlays(art_.scale))
            for name, rows in cuts.items():
                if name.startswith("Eye"):
                    self.assertEqual(max(core for _, _, _, core in rows), 0, (art_.scale, name))
                else:
                    self.assertEqual(max(ink for _, _, ink, _ in rows), 0, (art_.scale, name))


if __name__ == "__main__":
    unittest.main()

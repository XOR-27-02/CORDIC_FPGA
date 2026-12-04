import unittest

from scripts.send_angle import angle_frame


class AngleFrameTests(unittest.TestCase):
    def test_cardinal_angles_and_wraparound(self):
        for degrees, expected in (("0", b"\n0000\n"), ("90", b"\n4000\n"),
                                  ("-180", b"\n8000\n"), ("-90", b"\nC000\n"),
                                  ("450", b"\n4000\n"), ("-360", b"\n0000\n")):
            with self.subTest(degrees=degrees):
                self.assertEqual(angle_frame(degrees), expected)

    def test_fractional_angles_are_rounded_to_the_nearest_phase_code(self):
        self.assertEqual(angle_frame("30"), b"\n1555\n")
        self.assertEqual(angle_frame("-45.0"), b"\nE000\n")

    def test_invalid_and_nonfinite_input_is_rejected(self):
        for text in ("foo", "nan", "inf", "-inf"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                angle_frame(text)

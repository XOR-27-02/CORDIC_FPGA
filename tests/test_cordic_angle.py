import unittest

from model.cordic_angle import reduce_angle, restore_outputs


class AngleReductionTests(unittest.TestCase):
    def test_cardinal_angles(self):
        cases = ((0, 0), (16384, 1), (-32768, 2), (-16384, 3))
        for angle, quadrant in cases:
            with self.subTest(angle=angle):
                self.assertEqual(reduce_angle(angle), (0, quadrant))

    def test_boundaries_select_the_negative_endpoint_at_the_tie(self):
        cases = ((-24576, 2, 3), (-8192, 3, 0), (8192, 0, 1), (24576, 1, 2))
        for boundary, preceding_quadrant, quadrant in cases:
            with self.subTest(boundary=boundary):
                self.assertEqual(reduce_angle(boundary - 1), (8191, preceding_quadrant))
                self.assertEqual(reduce_angle(boundary), (-8192, quadrant))
                self.assertEqual(reduce_angle(boundary + 1), (-8191, quadrant))

    def test_all_signed_codes_reduce_and_reconstruct(self):
        for angle in range(-32768, 32768):
            residual, quadrant = reduce_angle(angle)
            self.assertIn(residual, range(-8192, 8192))
            self.assertIn(quadrant, range(4))
            self.assertEqual((residual + quadrant * 16384 - angle) % 65536, 0)

    def test_rejects_codes_outside_signed_input_range(self):
        for angle in (-32769, 32768):
            with self.subTest(angle=angle), self.assertRaises(ValueError):
                reduce_angle(angle)


class OutputRestorationTests(unittest.TestCase):
    def test_rotates_cosine_and_sine_by_quarter_turns(self):
        expected = ((12000, -4096), (4096, 12000), (-12000, 4096), (-4096, -12000))
        for quadrant, pair in enumerate(expected):
            with self.subTest(quadrant=quadrant):
                self.assertEqual(restore_outputs(12000, -4096, quadrant), pair)

    def test_rejects_invalid_quadrant_tags(self):
        for quadrant in (-1, 4):
            with self.subTest(quadrant=quadrant), self.assertRaises(ValueError):
                restore_outputs(12000, -4096, quadrant)


if __name__ == "__main__":
    unittest.main()

import unittest
from itertools import islice

from model.cordic import sincos, sweep_accuracy, vector_words


class CordicReferenceTests(unittest.TestCase):
    def test_exact_outputs_at_cardinal_angles_and_reduction_boundaries(self):
        cases = (
            (0, (16384, 0)),
            (5461, (14190, 8191)),
            (8191, (11586, 11584)),
            (8192, (11585, 11585)),
            (16384, (0, 16384)),
            (32767, (-16384, 2)),
            (-32768, (-16384, 0)),
            (-16384, (0, -16384)),
            (-8193, (11584, -11586)),
            (-8192, (11585, -11585)),
            (-1, (16384, -2)),
        )
        for angle, expected in cases:
            with self.subTest(angle=angle):
                self.assertEqual(sincos(angle), expected)

    def test_one_iteration_uses_its_own_gain_and_the_positive_zero_direction(self):
        self.assertEqual(sincos(0, iterations=1), (11585, 11585))
        self.assertEqual(sincos(-1, iterations=1), (11585, -11585))

    def test_rejects_unsupported_iteration_counts(self):
        for count in (0, 17):
            with self.subTest(count=count), self.assertRaises(ValueError):
                sincos(0, iterations=count)

    def test_default_iteration_count_meets_the_exhaustive_accuracy_target(self):
        max_cos_error, max_sin_error = sweep_accuracy()
        self.assertLessEqual(max_cos_error, 4.0)
        self.assertLessEqual(max_sin_error, 4.0)

    def test_vectors_pack_angle_cosine_sine_and_use_unsigned_address_order(self):
        address_zero = next(vector_words())
        self.assertEqual(address_zero, "000040000000\n")
        wrapped_angle, last_angle = (
            next(islice(vector_words(), address, None)) for address in (0x8000, 0xFFFF)
        )
        self.assertEqual(wrapped_angle, "8000C0000000\n")
        self.assertEqual(last_angle, "FFFF4000FFFE\n")


if __name__ == "__main__":
    unittest.main()

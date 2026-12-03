"""Bit-accurate rotation-mode CORDIC model and Verilog vector generator.

Run ``python3 -m model.cordic`` to sweep every input code. Use ``--vectors``
with a file path to export 48-bit words for Verilog's $readmemh.
"""

import argparse
import math
from collections.abc import Iterator
from pathlib import Path

from .cordic_angle import ANGLE_WIDTH, HALF_TURN, reduce_angle, restore_outputs

ITERATIONS = 16
OUT_WIDTH = 16
OUT_FRAC = 14
XY_GUARD = 4
XY_WIDTH = OUT_WIDTH + XY_GUARD
XY_FRAC = OUT_FRAC + XY_GUARD
Z_GUARD = 4
Z_WIDTH = ANGLE_WIDTH + Z_GUARD

ANGLE_CODES = 1 << ANGLE_WIDTH
OUTPUT_SCALE = 1 << OUT_FRAC
ATAN_CODES = tuple(
    round(math.atan(2.0 ** -stage) * (1 << Z_WIDTH) / math.tau)
    for stage in range(ITERATIONS)
)
INVERSE_GAINS = tuple(
    round((1 << XY_FRAC) / math.prod(math.hypot(1.0, 2.0 ** -i) for i in range(count)))
    for count in range(1, ITERATIONS + 1)
)


def _check_signed(value: int, width: int) -> None:
    limit = 1 << (width - 1)
    if not -limit <= value < limit:
        raise OverflowError(f"{value} does not fit in {width} signed bits")


def sincos(angle: int, iterations: int = ITERATIONS) -> tuple[int, int]:
    """Return (cosine, sine) as signed 16-bit integers scaled by 2**14."""
    if not 1 <= iterations <= ITERATIONS:
        raise ValueError(f"iterations must be between 1 and {ITERATIONS}")

    residual, quadrant = reduce_angle(angle)
    x = INVERSE_GAINS[iterations - 1]
    y = 0
    z = residual << Z_GUARD

    for stage in range(iterations):
        direction = 1 if z >= 0 else -1
        x, y = x - direction * (y >> stage), y + direction * (x >> stage)
        z -= direction * ATAN_CODES[stage]
        _check_signed(x, XY_WIDTH)
        _check_signed(y, XY_WIDTH)
        _check_signed(z, Z_WIDTH)

    # Add half an output LSB before the arithmetic shift so ties round upward.
    half_lsb = 1 << (XY_GUARD - 1)
    x += half_lsb
    y += half_lsb
    _check_signed(x, XY_WIDTH)
    _check_signed(y, XY_WIDTH)
    cosine, sine = restore_outputs(x >> XY_GUARD, y >> XY_GUARD, quadrant)
    _check_signed(cosine, OUT_WIDTH)
    _check_signed(sine, OUT_WIDTH)
    return cosine, sine


def sweep_accuracy(iterations: int = ITERATIONS) -> tuple[float, float]:
    """Return (max cosine error, max sine error) in output LSBs."""
    max_cos_error = max_sin_error = 0.0
    for angle in range(-HALF_TURN, HALF_TURN):
        cosine, sine = sincos(angle, iterations)
        radians = angle * math.tau / ANGLE_CODES
        max_cos_error = max(max_cos_error, abs(cosine - math.cos(radians) * OUTPUT_SCALE))
        max_sin_error = max(max_sin_error, abs(sine - math.sin(radians) * OUTPUT_SCALE))
    return max_cos_error, max_sin_error


def vector_words(iterations: int = ITERATIONS) -> Iterator[str]:
    """Yield {angle, cos_out, sin_out} hex words indexed by raw angle code."""
    output_mask = (1 << OUT_WIDTH) - 1
    for code in range(ANGLE_CODES):
        angle = code if code < HALF_TURN else code - ANGLE_CODES
        cosine, sine = sincos(angle, iterations)
        yield f"{code:04X}{cosine & output_mask:04X}{sine & output_mask:04X}\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iterations", type=int, choices=range(1, ITERATIONS + 1), default=ITERATIONS)
    parser.add_argument("--vectors", type=Path, help="output file for packed Verilog test vectors")
    args = parser.parse_args()

    cos_error, sin_error = sweep_accuracy(args.iterations)
    print(f"Swept {ANGLE_CODES:,} angle codes at {args.iterations} iterations")
    print(f"Maximum absolute error: cosine {cos_error:.6f}, sine {sin_error:.6f} output LSBs")
    if args.iterations == ITERATIONS and max(cos_error, sin_error) > 4.0:
        print("FAIL: default-iteration maximum exceeds 4 output LSBs")
        return 1
    if args.vectors is not None:
        args.vectors.write_text("".join(vector_words(args.iterations)), encoding="ascii")
        print(f"Wrote {ANGLE_CODES:,} packed words to {args.vectors}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

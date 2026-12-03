"""Full-circle phase mapping for the CORDIC integer reference model."""

ANGLE_WIDTH = 16
HALF_TURN = 1 << (ANGLE_WIDTH - 1)
QUARTER_TURN = HALF_TURN // 2
EIGHTH_TURN = QUARTER_TURN // 2


def reduce_angle(angle: int) -> tuple[int, int]:
    """Return the signed residual in [-8192, 8191] and its quarter-turn tag."""
    if not -HALF_TURN <= angle < HALF_TURN:
        raise ValueError("angle must be a signed 16-bit code")

    # Floor division sends exact 45-degree ties to the negative endpoint.
    quarter_turns = (angle + EIGHTH_TURN) // QUARTER_TURN
    residual = angle - quarter_turns * QUARTER_TURN
    return residual, quarter_turns % 4


def restore_outputs(cosine: int, sine: int, quadrant: int) -> tuple[int, int]:
    """Rotate the rounded reduced-angle outputs by the tag's quarter turns."""
    if quadrant == 0:
        return cosine, sine
    if quadrant == 1:
        return -sine, cosine
    if quadrant == 2:
        return -cosine, -sine
    if quadrant == 3:
        return sine, -cosine
    raise ValueError("quarter-turn tag must be between 0 and 3")

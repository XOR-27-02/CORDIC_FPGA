#!/usr/bin/env python3
"""Send angles in degrees to the Nexys 4 over its USB-UART port (Linux)."""

import argparse
import math
import os
import termios
import tty


def angle_frame(text: str) -> bytes:
    degrees = float(text)
    if not math.isfinite(degrees):
        raise ValueError("angle must be a finite number of degrees")
    code = round((degrees % 360.0) * 65536 / 360.0) & 0xFFFF
    # The initial newline discards any partial command left by a previous run.
    return f"\n{code:04X}\n".encode("ascii")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", help="USB-UART device, for example /dev/ttyUSB1")
    parser.add_argument("degrees", nargs="?", help="one angle, or omit for interactive input")
    args = parser.parse_args()
    try:
        frame = angle_frame(args.degrees) if args.degrees is not None else None
    except ValueError as error:
        parser.error(str(error))

    try:
        fd = os.open(args.port, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
        with os.fdopen(fd, "wb") as serial:
            previous = termios.tcgetattr(fd)
            try:
                tty.setraw(fd, termios.TCSANOW)
                settings = termios.tcgetattr(fd)
                settings[2] &= ~(termios.CSTOPB | termios.PARENB | termios.CSIZE | termios.CRTSCTS)
                settings[2] |= termios.CS8 | termios.CLOCAL | termios.CREAD
                settings[4] = settings[5] = termios.B115200
                termios.tcsetattr(fd, termios.TCSANOW, settings)
                os.set_blocking(fd, True)

                while True:
                    if frame is None:
                        text = input("Angle in degrees (q to quit): ").strip()
                        if text.lower() in ("q", "quit"):
                            break
                        try:
                            frame = angle_frame(text)
                        except ValueError:
                            print("Enter a finite number of degrees, such as -45 or 22.5.")
                            continue
                    serial.write(frame)
                    serial.flush()
                    termios.tcdrain(fd)
                    if args.degrees is not None:
                        break
                    frame = None
            finally:
                termios.tcsetattr(fd, termios.TCSANOW, previous)
    except (EOFError, KeyboardInterrupt):
        print()
    except (OSError, termios.error) as error:
        parser.exit(1, f"{args.port}: {error}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

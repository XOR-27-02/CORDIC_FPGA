#!/usr/bin/env python3
"""Send angles in degrees to the Nexys 4 over its USB-UART port (Linux)."""

import argparse
import math
import os
from contextlib import contextmanager
from pathlib import Path

if os.name == "posix":
    import termios
    import tty
else:
    termios = None

SERIAL_ERRORS = (OSError, termios.error) if termios is not None else (OSError,)


def discover_port(directory: Path = Path("/dev/serial/by-id")) -> str:
    ports = [path for path in directory.glob("usb-Digilent_*if01-port0") if path.exists()]
    if not ports:
        raise FileNotFoundError("No Digilent USB-UART port found. Connect and power on the Nexys 4.")
    if len(ports) > 1:
        raise OSError("Multiple Digilent USB-UART ports found. Specify the board's port when launching.")
    return str(ports[0])


def angle_frame(text: str) -> bytes:
    degrees = float(text)
    if not math.isfinite(degrees):
        raise ValueError("angle must be a finite number of degrees")
    code = round((degrees % 360.0) * 65536 / 360.0) & 0xFFFF
    # The initial newline discards any partial command left by a previous run.
    return f"\n{code:04X}\n".encode("ascii")


@contextmanager
def serial_port(port: str):
    if termios is None:
        raise OSError("The USB-UART sender requires Linux.")
    fd = os.open(port, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    try:
        previous = termios.tcgetattr(fd)
        try:
            tty.setraw(fd, termios.TCSANOW)
            settings = termios.tcgetattr(fd)
            settings[2] &= ~(termios.CSTOPB | termios.PARENB | termios.CSIZE | termios.CRTSCTS)
            settings[2] |= termios.CS8 | termios.CLOCAL | termios.CREAD
            settings[4] = settings[5] = termios.B115200
            termios.tcsetattr(fd, termios.TCSANOW, settings)
            os.set_blocking(fd, True)
            yield fd
        finally:
            termios.tcsetattr(fd, termios.TCSANOW, previous)
    finally:
        os.close(fd)


def write_frame(fd: int, frame: bytes) -> None:
    remaining = memoryview(frame)
    while remaining:
        remaining = remaining[os.write(fd, remaining):]
    termios.tcdrain(fd)


def send_angle(port: str, degrees: str) -> None:
    frame = angle_frame(degrees)
    with serial_port(port) as fd:
        write_frame(fd, frame)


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
        with serial_port(args.port) as fd:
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
                write_frame(fd, frame)
                if args.degrees is not None:
                    break
                frame = None
    except (EOFError, KeyboardInterrupt):
        print()
    except SERIAL_ERRORS as error:
        parser.exit(1, f"{args.port}: {error}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

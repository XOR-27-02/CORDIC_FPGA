import os
import select
import tempfile
import unittest
from pathlib import Path

from scripts.send_angle import discover_port, send_angle

if os.name == "posix":
    import pty
    import termios


@unittest.skipUnless(os.name == "posix", "Requires a POSIX pseudo-terminal and device links")
class AngleUISerialTests(unittest.TestCase):
    def test_discovers_digilent_uart_by_id_after_device_number_changes(self):
        with tempfile.TemporaryDirectory() as directory:
            devices = Path(directory)
            (devices / "ttyUSB1").touch()
            (devices / "ttyUSB2").touch()
            (devices / "usb-Digilent_Digilent_USB_Device_123-if00-port0").symlink_to("ttyUSB1")
            uart = devices / "usb-Digilent_Digilent_USB_Device_123-if01-port0"
            uart.symlink_to("missing")
            with self.assertRaises(FileNotFoundError):
                discover_port(devices)
            uart.unlink()
            uart.symlink_to("ttyUSB2")
            self.assertEqual(discover_port(devices), str(uart))
            (devices / "usb-Digilent_Digilent_USB_Device_456-if01-port0").symlink_to("ttyUSB1")
            with self.assertRaisesRegex(OSError, "Multiple"):
                discover_port(devices)

    def test_send_writes_a_complete_angle_frame_and_restores_tty(self):
        master, slave = pty.openpty()
        self.addCleanup(os.close, master)
        self.addCleanup(os.close, slave)
        previous = termios.tcgetattr(slave)

        send_angle(os.ttyname(slave), "-45")

        self.assertTrue(select.select([master], [], [], 1)[0])
        self.assertEqual(os.read(master, 64), b"\nE000\n")
        self.assertEqual(termios.tcgetattr(slave), previous)

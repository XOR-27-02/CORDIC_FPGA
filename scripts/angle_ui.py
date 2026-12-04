#!/usr/bin/env python3
"""Open a local browser panel for sending angles to the Nexys 4."""

import argparse
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Lock
import webbrowser

from send_angle import SERIAL_ERRORS, discover_port, send_angle


def make_server(port):
    page = Path(__file__).with_suffix(".html").read_bytes()
    serial_lock = Lock()

    def selected_port():
        return port if port is not None else discover_port()

    class AnglePanel(BaseHTTPRequestHandler):
        @property
        def authority(self):
            return f"127.0.0.1:{self.server.server_port}"

        def reply(self, status, body, content_type="application/json"):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Frame-Options", "DENY")
            self.end_headers()
            self.wfile.write(body)

        def message(self, status, text):
            self.reply(status, json.dumps({"message": text}).encode("utf-8"))

        def do_GET(self):
            if self.headers.get("Host") != self.authority:
                self.message(403, "Open the local angle panel.")
            elif self.path == "/":
                self.reply(200, page, "text/html; charset=utf-8")
            elif self.path == "/port":
                try:
                    device = str(Path(selected_port()).resolve())
                except OSError as error:
                    self.message(503, str(error))
                else:
                    self.reply(200, json.dumps({"port": device}).encode("utf-8"))
            else:
                self.message(404, "Page unavailable.")

        def do_POST(self):
            if (self.headers.get("Host") != self.authority
                    or self.headers.get("Origin") != f"http://{self.authority}"):
                self.message(403, "Send angles from the local angle panel.")
                return
            if self.path != "/angle":
                self.message(404, "Page unavailable.")
                return
            try:
                size = int(self.headers.get("Content-Length", "0"))
                if not 0 < size <= 512 or self.headers.get_content_type() != "application/json":
                    raise ValueError
                data = json.loads(self.rfile.read(size))
                degrees = data.get("degrees") if isinstance(data, dict) else None
                if not isinstance(degrees, str):
                    raise ValueError
            except ValueError:
                self.message(400, "Enter a finite angle in degrees, such as −45 or 22.5.")
                return
            try:
                device = selected_port()
            except OSError as error:
                self.message(503, str(error))
                return
            try:
                with serial_lock:
                    send_angle(device, degrees)
            except ValueError:
                self.message(400, "Enter a finite angle in degrees, such as −45 or 22.5.")
            except SERIAL_ERRORS as error:
                detail = getattr(error, "strerror", None) or error.args[-1]
                self.message(503, f"Could not send on {device} ({detail}). Check the USB connection and port access.")
            else:
                self.message(200, f"Sent {degrees.strip()}° to the board.")

    return ThreadingHTTPServer(("127.0.0.1", 0), AnglePanel)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", nargs="?", help="Nexys 4 USB-UART device (auto-detected by default)")
    parser.add_argument("--no-browser", action="store_true", help="print the local URL without opening it")
    args = parser.parse_args()
    with make_server(args.port) as server:
        url = f"http://127.0.0.1:{server.server_port}/"
        print(url, flush=True)
        if not args.no_browser:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()

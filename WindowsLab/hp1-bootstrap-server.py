#!/usr/bin/env python3
"""Durable bootstrap endpoint for the HP-1 reverse-SSH tunnel.

Serves WindowsLab/hp1-bridge-setup.ps1 **byte for byte** at / and /s, and accepts
PUT /p carrying HP-1's tunnel public key (installed restricted to binding 2222).

Installed as the launchd agent WindowsLab/com.hp1bridge.bootstrap.plist, so it
outlives any agent session and restarts if it dies:

    curl -s http://100.98.66.97:8080/     # on HP-1: irm 100.98.66.97:8080|iex

State:  ~/Library/Application Support/hp1bridge-bootstrap/endpoint.txt  (chosen URL)
Log:    ~/Library/Logs/hp1bridge-bootstrap.log                          (via launchd)

Delete this service once the tunnel is up and verified:
    launchctl bootout gui/$(id -u)/com.hp1bridge.bootstrap
    rm ~/Library/LaunchAgents/com.hp1bridge.bootstrap.plist
"""
import http.server
import os
import pathlib
import socketserver
import sys

HERE = pathlib.Path(__file__).resolve().parent
SCRIPT = HERE / "hp1-bridge-setup.ps1"

STATE = pathlib.Path.home() / "Library" / "Application Support" / "hp1bridge-bootstrap"
ENDPOINT = STATE / "endpoint.txt"
AUTH = pathlib.Path.home() / ".ssh" / "authorized_keys"

# The address HP-1 dials. Tailnet IP of this Mac; override with HP1_BOOTSTRAP_ADVERTISE.
ADVERTISE = os.environ.get("HP1_BOOTSTRAP_ADVERTISE", "100.98.66.97").strip()
PREFERRED = int(os.environ.get("HP1_BOOTSTRAP_PORT", "8080"))
PORTS = [PREFERRED] + [p for p in range(8081, 8090) if p != PREFERRED]
RESTRICT = 'restrict,port-forwarding,permitlisten="2222"'
TAG = "hp1-reverse-tunnel"


def log(msg):
    print(msg, flush=True)


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "hp1bootstrap/1.0"

    def _send(self, code, text):
        data = text.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/" or self.path.startswith("/s") or self.path.startswith("/?"):
            # Served verbatim: what HP-1 runs is exactly the file in the repo.
            self._send(200, SCRIPT.read_text())
        else:
            self._send(404, "no\n")

    def do_PUT(self):
        if not self.path.startswith("/p"):
            self._send(404, "no\n")
            return
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n).decode(errors="replace").strip()
        if not body.startswith("ssh-"):
            self._send(400, "not a public key\n")
            return
        AUTH.parent.mkdir(parents=True, exist_ok=True)
        kept = [l for l in AUTH.read_text().splitlines() if TAG not in l]
        kept.append(" ".join([RESTRICT, body, TAG]))
        AUTH.write_text("\n".join(kept) + "\n")
        AUTH.chmod(0o600)
        log("REGISTERED tunnel key on this Mac: " + body.split()[0])
        self._send(200, "registered\n")

    def log_message(self, fmt, *args):
        log("http: " + fmt % args)


def main():
    if not SCRIPT.exists():
        log("FATAL: payload missing: %s" % SCRIPT)
        return 2
    STATE.mkdir(parents=True, exist_ok=True)
    socketserver.TCPServer.allow_reuse_address = True
    for port in PORTS:
        try:
            httpd = socketserver.TCPServer(("0.0.0.0", port), Handler)
        except OSError as exc:
            log("port %d unavailable (%s)" % (port, exc))
            continue
        url = "http://%s:%d/" % (ADVERTISE, port)
        ENDPOINT.write_text(
            "url=%s\noneliner=irm %s|iex\npayload=%s\n" % (url, url, SCRIPT)
        )
        log("serving %s  -> %s" % (url, SCRIPT))
        if port != PREFERRED:
            log("NOTE: fell back to port %d; documented 8080 was busy" % port)
        try:
            httpd.serve_forever()
        finally:
            httpd.server_close()
        return 0
    log("FATAL: no free port in %s" % PORTS)
    return 1


if __name__ == "__main__":
    sys.exit(main())

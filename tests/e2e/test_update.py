import hashlib
import http.server
import json
import shutil
import ssl
import threading

import pytest

from carat import wait_until

APPIMAGE = "/repo/carat.AppImage"


@pytest.fixture
def github():
    """api.github.com, which leads to this computer (see scripts/test.sh); { path: content }."""
    files = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body = files.get(self.path)
            self.send_response(200 if body else 404)
            self.send_header("Content-Length", str(len(body or b"")))
            self.end_headers()
            self.wfile.write(body or b"")

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 443), Handler)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("/usr/local/share/ca-certificates/fake-github.crt", "/etc/ssl/fake-github.key")
    server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield files
    server.shutdown()
    server.server_close()


def test_updates_and_starts_again(carat, github):
    """The AppImage as users have it: a single file, which replaces itself."""
    program = carat.folder / "carat.AppImage"
    shutil.copy(APPIMAGE, program)
    # The same carat, in a file that differs.
    new = program.read_bytes() + b"\n"
    digest = hashlib.sha256(new).hexdigest()
    github["/file"] = new
    github["/repos/justexpla/carat/releases/latest"] = json.dumps({
        "tag_name": "99.0.0", "html_url": "https://api.github.com/release",
        "assets": [{"name": "carat.AppImage", "digest": f"sha256:{digest}",
                    "browser_download_url": "https://api.github.com/file"}]}).encode()

    carat.program = str(program)
    carat.env["APPIMAGE_EXTRACT_AND_RUN"] = "1"  # there is no FUSE here
    carat.start()
    carat.open_settings("About")
    carat.click("Check for updates", "Settings")
    carat.wait_for("Version 99.0.0 is available", "Settings")
    carat.click("Update", "Settings")
    wait_until(lambda: carat.find("Version 99.0.0 is installed", "Settings"), "the update is installed", 30)
    assert hashlib.sha256(program.read_bytes()).hexdigest() == digest

    carat.click("Restart", "Settings")
    carat.wait_for_exit()
    wait_until(carat.terminal, "carat has started again", 30)
    carat.wait_for_shell()

#!/usr/bin/env python3
"""Membuka hasil `flutter build web` di browser dan meneruskan API ke server POS.

Hanya untuk mencoba aplikasi di laptop ini. Halaman /hp menampilkannya seukuran layar HP.
"""
import http.client
import http.server
import pathlib

PORT = 8006
POS = ("127.0.0.1", 8003)
SITE = pathlib.Path(__file__).resolve().parent.parent / "build" / "web"
PHONE = """<!doctype html><html lang="id"><meta charset="utf-8"><title>POS Kasir (mode HP)</title>
<style>body{margin:0;height:100vh;display:grid;place-items:center;background:#dde4ec}
iframe{box-sizing:border-box;width:min(406px,100vw);height:min(816px,100vh);border:8px solid #0f172a;border-radius:28px;background:#134e60}
</style><iframe src="/" title="POS Kasir"></iframe></html>""".encode()


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args):
        super().__init__(*args, directory=str(SITE))

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/hp":
            self.answer(200, {"Content-Type": "text/html; charset=utf-8"}, PHONE)
        elif path == "/" or pathlib.Path(self.translate_path(path)).is_file():
            super().do_GET()
        else:
            self.forward()

    def do_POST(self):
        self.forward()

    def do_DELETE(self):
        self.forward()

    def forward(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        kept = ("accept", "authorization", "content-type", "if-none-match")
        headers = {k: v for k, v in self.headers.items() if k.lower() in kept}
        server = http.client.HTTPConnection(*POS, timeout=15)
        try:
            server.request(self.command, self.path, body or None, headers)
            reply = server.getresponse()
            passed = {k: v for k in ("Content-Type", "ETag") if (v := reply.getheader(k))}
            self.answer(reply.status, passed, reply.read())
        except OSError:
            self.answer(502, {}, b"")
        finally:
            server.close()

    def answer(self, status, headers, body):
        self.send_response(status)
        for name, value in headers.items():
            self.send_header(name, value)
        if status not in (204, 304):
            self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def end_headers(self):
        # A new build shows up on the next reload.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def log_message(self, *args):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()

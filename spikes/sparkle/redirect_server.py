"""The spike's feed server, shaped like GitHub Releases' downloads.

On 127.0.0.1:<port>: the feed, and each zip URL answering 302 with a
Location on a different host (localhost:<port2>) at an opaque path with no
extension and a query, as release-assets.githubusercontent.com's are. There
the bytes come with Content-Disposition naming the file, the only place the
.zip name survives, so Sparkle must follow the redirect and read the header.
"""
import http.server
import os
import sys
import threading
import urllib.parse

feed, port, port2 = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])


class Feed(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=feed, **k)

    def do_GET(self):
        name = urllib.parse.urlparse(self.path).path.lstrip("/")
        if name.endswith(".zip"):
            self.send_response(302)
            self.send_header("Location", f"http://localhost:{port2}/asset/{len(name)}abc?sig=x&name={urllib.parse.quote(name)}")
            self.end_headers()
            return
        super().do_GET()


class Asset(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(query.get("name", [""])[0])
        path = os.path.join(feed, name)
        if not name or not os.path.isfile(path):
            self.send_error(404)
            return
        with open(path, "rb") as f:
            data = f.read()
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Disposition", f"attachment; filename={name}")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


asset = http.server.ThreadingHTTPServer(("127.0.0.1", port2), Asset)
threading.Thread(target=asset.serve_forever, daemon=True).start()
http.server.ThreadingHTTPServer(("127.0.0.1", port), Feed).serve_forever()

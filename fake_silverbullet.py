# Test double for SilverBullet's PUT /.fs/<path>, used by file_note.test.sh.
# Usage: python3 fake_silverbullet.py PORT LOGDIR TOKEN TAKEN_COUNT
# Answers 412 to the first TAKEN_COUNT PUTs, then 201, and saves each body.
import http.server, os, sys
port, logdir, token, taken = int(sys.argv[1]), sys.argv[2], sys.argv[3], int(sys.argv[4])
state = {"n": 0}
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_PUT(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.headers.get("Authorization") != "Bearer " + token:
            self.send_response(401); self.end_headers(); return
        ok = (self.headers.get("If-None-Match") == "*" and
              self.headers.get("Content-Type") == "application/octet-stream")
        state["n"] += 1
        if not ok or state["n"] <= taken:
            self.send_response(412 if ok else 400); self.end_headers(); return
        with open(os.path.join(logdir, "put-%d" % state["n"]), "wb") as f:
            f.write(self.path.encode() + b"\n" + body)
        self.send_response(201); self.end_headers()
http.server.HTTPServer(("127.0.0.1", port), H).serve_forever()

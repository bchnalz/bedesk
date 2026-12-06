#!/usr/bin/env python3
"""BeDesk device collector: receives PC name / BeDesk ID / password from the
deploy script and keeps them in one CSV on the server.

POST /add            header X-Upload-Key   JSON {"pc","user","id","password"}
GET  /?key=ADMIN     HTML table
GET  /csv?key=ADMIN  CSV download
Served over HTTPS with a self-signed certificate; the deploy script pins it.
"""
import csv, hmac, html, io, json, os, ssl, sys, threading, time
from http.server import BaseHTTPRequestHandler, HTTPServer
from socketserver import ThreadingMixIn
from urllib.parse import urlparse, parse_qs

DIR = os.path.dirname(os.path.abspath(__file__))
CONF = json.load(open(os.path.join(DIR, "config.json")))
DATA = os.path.join(DIR, "devices.csv")
FIELDS = ["received", "client_ip", "pc", "user", "id", "password"]
LOCK = threading.Lock()


def same(a, b):
    return hmac.compare_digest(str(a).encode(), str(b).encode())


def clean(v, n=128):
    return str(v or "").replace("\r", " ").replace("\n", " ")[:n]


class H(BaseHTTPRequestHandler):
    server_version = "BeDeskCollector"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s %s\n" % (self.client_address[0], fmt % args))

    def reply(self, code, body, ctype="text/plain; charset=utf-8", extra=None):
        data = body.encode() if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if urlparse(self.path).path != "/add":
            return self.reply(404, "not found")
        if not same(self.headers.get("X-Upload-Key", ""), CONF["upload_key"]):
            time.sleep(1)
            return self.reply(403, "forbidden")
        n = int(self.headers.get("Content-Length") or 0)
        if n <= 0 or n > 4096:
            return self.reply(400, "bad size")
        try:
            d = json.loads(self.rfile.read(n).decode("utf-8-sig"))
        except Exception:
            return self.reply(400, "bad json")
        row = {
            "received": time.strftime("%Y-%m-%d %H:%M:%S"),
            "client_ip": self.client_address[0],
            "pc": clean(d.get("pc")), "user": clean(d.get("user")),
            "id": clean(d.get("id"), 32), "password": clean(d.get("password"), 64),
        }
        if not row["id"].isdigit():
            return self.reply(400, "bad id")
        with LOCK:
            new = not os.path.exists(DATA)
            with open(DATA, "a", newline="", encoding="utf-8") as f:
                w = csv.DictWriter(f, FIELDS)
                if new:
                    w.writeheader()
                w.writerow(row)
            os.chmod(DATA, 0o600)
        return self.reply(200, "ok")

    def rows(self):
        if not os.path.exists(DATA):
            return []
        with LOCK, open(DATA, encoding="utf-8") as f:
            return list(csv.DictReader(f))

    def do_GET(self):
        u = urlparse(self.path)
        if not same(parse_qs(u.query).get("key", [""])[0], CONF["admin_key"]):
            time.sleep(1)
            return self.reply(403, "forbidden")
        rows = self.rows()
        if u.path == "/csv":
            buf = io.StringIO()
            w = csv.DictWriter(buf, FIELDS)
            w.writeheader()
            w.writerows(rows)
            return self.reply(200, "﻿" + buf.getvalue(), "text/csv; charset=utf-8",
                              {"Content-Disposition": 'attachment; filename="bedesk-devices.csv"'})
        if u.path == "/":
            tr = "".join("<tr>" + "".join("<td>%s</td>" % html.escape(r.get(k, "")) for k in FIELDS) + "</tr>"
                         for r in reversed(rows))
            page = ("<!doctype html><meta charset=utf-8><title>BeDesk devices</title>"
                    "<style>body{font-family:sans-serif;margin:24px}table{border-collapse:collapse}"
                    "td,th{border:1px solid #ccc;padding:4px 8px;font-size:14px}</style>"
                    "<h2>BeDesk devices (%d)</h2><p><a href='/csv?key=%s'>Download CSV</a></p>"
                    "<table><tr>%s</tr>%s</table>") % (
                len(rows), html.escape(CONF["admin_key"]),
                "".join("<th>%s</th>" % k for k in FIELDS), tr)
            return self.reply(200, page, "text/html; charset=utf-8")
        return self.reply(404, "not found")


class S(ThreadingMixIn, HTTPServer):
    daemon_threads = True


if __name__ == "__main__":
    srv = S(("0.0.0.0", int(CONF.get("port", 443))), H)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(os.path.join(DIR, "cert.pem"), os.path.join(DIR, "key.pem"))
    srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
    print("BeDesk collector listening on", srv.server_address, flush=True)
    srv.serve_forever()

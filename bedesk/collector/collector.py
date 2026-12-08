#!/usr/bin/env python3
"""BeDesk dashboard + device collector.

Dashboard: every BeDesk ID registered on this server (from the hbbs database),
live online/offline status (asked from hbbs itself), merged with the PC name,
user and password that the deploy script reported.

POST /add            header X-Upload-Key   JSON {"pc","user","id","password"}
GET  /?key=ADMIN     dashboard (add &show=1 to reveal passwords)
GET  /api?key=ADMIN  same data as JSON
GET  /csv?key=ADMIN  CSV download
Served over HTTPS with a self-signed certificate; the deploy script pins it.
"""
import csv, hmac, html, io, json, os, socket, sqlite3, ssl, struct, subprocess, sys, threading, time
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


# ---------------------------------------------------------------- hbbs access
HBBS_DB = CONF.get("hbbs_db", "/opt/bedesk-server/db_v2.sqlite3")
HBBS_PORT = int(CONF.get("hbbs_nat_port", 21115))


def registered_peers():
    """[(id, created_at, ip)] from the hbbs database, newest first."""
    if not os.path.exists(HBBS_DB):
        return []
    con = sqlite3.connect("file:%s?mode=ro" % HBBS_DB, uri=True, timeout=5)
    try:
        out = []
        for pid, created, info in con.execute(
                "select id, created_at, info from peer order by created_at desc"):
            try:
                ip = json.loads(info or "{}").get("ip", "")
            except Exception:
                ip = ""
            out.append((str(pid), str(created or ""), ip.replace("::ffff:", "")))
        return out
    finally:
        con.close()


def _varint(n):
    b = bytearray()
    while True:
        x = n & 0x7F
        n >>= 7
        b.append(x | (0x80 if n else 0))
        if not n:
            return bytes(b)


def _read_varint(buf, i):
    shift = n = 0
    while True:
        x = buf[i]
        i += 1
        n |= (x & 0x7F) << shift
        shift += 7
        if not x & 0x80:
            return n, i


def _frame(payload):
    n = len(payload)
    if n <= 0x3F:
        head = struct.pack("<B", n << 2)
    elif n <= 0x3FFF:
        head = struct.pack("<H", (n << 2) | 1)
    elif n <= 0x3FFFFF:
        head = struct.pack("<I", (n << 2) | 2)[:3]
    else:
        head = struct.pack("<I", (n << 2) | 3)
    return head + payload


def _recv_exact(sock, n):
    b = b""
    while len(b) < n:
        c = sock.recv(n - len(b))
        if not c:
            raise ConnectionError("closed")
        b += c
    return b


def _local_ip():
    # hbbs answers status queries only from non-loopback addresses
    # (loopback gets its admin console), so use this machine's own LAN/WAN IP.
    if CONF.get("hbbs_host"):
        return CONF["hbbs_host"]
    try:
        ips = subprocess.run(["hostname", "-I"], capture_output=True, text=True, timeout=5).stdout.split()
        for ip in ips:
            if not ip.startswith("127.") and ":" not in ip:
                return ip
    except Exception:
        pass
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    finally:
        s.close()


def online_states(ids):
    """{id: True/False} using hbbs's own OnlineRequest (same as the app's
    address book), in batches."""
    result = {}
    host = _local_ip()
    for k in range(0, len(ids), 200):
        batch = ids[k:k + 200]
        inner = b"".join(b"\x12" + _varint(len(p.encode())) + p.encode() for p in batch)
        msg = b"\xba\x01" + _varint(len(inner)) + inner          # field 23: online_request
        try:
            with socket.create_connection((host, HBBS_PORT), timeout=5) as sock:
                sock.sendall(_frame(msg))
                first = _recv_exact(sock, 1)
                hl = (first[0] & 3) + 1
                head = first + _recv_exact(sock, hl - 1)
                n = int.from_bytes(head + b"\0" * (4 - hl), "little") >> 2
                body = _recv_exact(sock, n)
        except Exception as e:
            sys.stderr.write("online query failed: %s\n" % e)
            continue
        states = b""
        i = 0
        while i < len(body):                     # find field 24: online_response
            tag, i = _read_varint(body, i)
            ln, i = _read_varint(body, i)
            chunk = body[i:i + ln]
            i += ln
            if tag == (24 << 3) | 2:
                j = 0
                while j < len(chunk):
                    t2, j = _read_varint(chunk, j)
                    l2, j = _read_varint(chunk, j)
                    if t2 == (1 << 3) | 2:
                        states = chunk[j:j + l2]
                    j += l2
        for idx, pid in enumerate(batch):
            byte = idx // 8
            result[pid] = byte < len(states) and bool(states[byte] & (1 << (7 - idx % 8)))
    return result


def dashboard_rows():
    reported = {}
    if os.path.exists(DATA):
        with LOCK, open(DATA, encoding="utf-8") as f:
            for r in csv.DictReader(f):
                reported[r.get("id", "")] = r       # latest report per ID wins
    peers = registered_peers()
    ids = [p[0] for p in peers]
    for pid in reported:
        if pid not in ids:
            ids.append(pid)
            peers.append((pid, "", ""))
    online = online_states(ids) if ids else {}
    rows = []
    for pid, created, ip in peers:
        r = reported.get(pid, {})
        rows.append({
            "id": pid, "online": bool(online.get(pid)), "pc": r.get("pc", ""),
            "user": r.get("user", ""), "password": r.get("password", ""),
            "ip": ip or r.get("client_ip", ""), "registered": created,
            "reported": r.get("received", ""),
        })
    rows.sort(key=lambda x: (not x["online"], x["pc"] or "~", x["id"]))
    return rows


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

    def do_GET(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        if not same(q.get("key", [""])[0], CONF["admin_key"]):
            time.sleep(1)
            return self.reply(403, "forbidden")
        rows = dashboard_rows()
        if u.path == "/api":
            return self.reply(200, json.dumps(rows), "application/json")
        if u.path == "/csv":
            buf = io.StringIO()
            cols = ["id", "online", "pc", "user", "password", "ip", "registered", "reported"]
            w = csv.DictWriter(buf, cols)
            w.writeheader()
            w.writerows(rows)
            return self.reply(200, "\ufeff" + buf.getvalue(), "text/csv; charset=utf-8",
                              {"Content-Disposition": 'attachment; filename="bedesk-devices.csv"'})
        if u.path != "/":
            return self.reply(404, "not found")
        show = q.get("show", ["0"])[0] == "1"
        key = html.escape(CONF["admin_key"])
        n_on = sum(1 for r in rows if r["online"])
        n_rep = sum(1 for r in rows if r["pc"])
        e = html.escape
        trs = []
        for r in rows:
            dot = '<span class="dot on"></span>Online' if r["online"] else '<span class="dot"></span>Offline'
            pw = e(r["password"]) if show else ("••••••" if r["password"] else "")
            trs.append("<tr data-s='%s'><td>%s</td><td><b>%s</b></td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
                e((r["id"] + " " + r["pc"] + " " + r["user"] + " " + r["ip"]).lower()),
                dot, e(r["id"]), e(r["pc"]), e(r["user"]), pw, e(r["ip"]), e(r["registered"] or r["reported"])))
        page = """<!doctype html><html lang=id><meta charset=utf-8>
<meta name=viewport content="width=device-width,initial-scale=1">
<meta http-equiv=refresh content=30>
<title>BeDesk Monitor</title>
<style>
body{font-family:system-ui,sans-serif;margin:0;background:#f6f6f7;color:#222}
header{background:#c82624;color:#fff;padding:14px 24px;font-size:20px;font-weight:600}
main{padding:20px 24px}
.cards{display:flex;gap:12px;flex-wrap:wrap;margin-bottom:16px}
.card{background:#fff;border-radius:10px;padding:12px 18px;min-width:140px;box-shadow:0 1px 2px #0001}
.card b{display:block;font-size:26px}
.bar{display:flex;gap:12px;align-items:center;margin-bottom:10px;flex-wrap:wrap}
input{padding:8px 10px;border:1px solid #ccc;border-radius:8px;min-width:260px}
a{color:#c82624}
table{border-collapse:collapse;width:100%%;background:#fff;border-radius:10px;overflow:hidden;box-shadow:0 1px 2px #0001}
th,td{padding:8px 10px;border-bottom:1px solid #eee;text-align:left;font-size:14px}
th{background:#fafafa}
.dot{display:inline-block;width:9px;height:9px;border-radius:50%%;background:#bbb;margin-right:6px}
.dot.on{background:#1a9b4b}
</style>
<header>BeDesk Monitor</header><main>
<div class=cards>
<div class=card>Total ID<b>%(total)d</b></div>
<div class=card>Online<b style="color:#1a9b4b">%(on)d</b></div>
<div class=card>Offline<b>%(off)d</b></div>
<div class=card>Tercatat dari script<b>%(rep)d</b></div>
</div>
<div class=bar><input id=q placeholder="Cari ID, nama PC, user, IP..." oninput="f()">
<a href="/?key=%(key)s%(toggle)s">%(toggle_label)s</a>
<a href="/csv?key=%(key)s">Download CSV</a>
<span style="color:#777;font-size:13px">Diperbarui otomatis tiap 30 detik · %(now)s</span></div>
<table><tr><th>Status</th><th>ID</th><th>Nama PC</th><th>User</th><th>Password</th><th>IP terakhir</th><th>Terdaftar</th></tr>
%(rows)s</table></main>
<script>
function f(){var v=document.getElementById('q').value.toLowerCase();
document.querySelectorAll('tr[data-s]').forEach(function(t){t.style.display=t.dataset.s.indexOf(v)<0?'none':''});}
</script></html>""" % {
            "total": len(rows), "on": n_on, "off": len(rows) - n_on, "rep": n_rep, "key": key,
            "toggle": "" if show else "&show=1",
            "toggle_label": "Sembunyikan password" if show else "Tampilkan password",
            "now": time.strftime("%Y-%m-%d %H:%M:%S"), "rows": "\n".join(trs)}
        return self.reply(200, page, "text/html; charset=utf-8")


class S(ThreadingMixIn, HTTPServer):
    daemon_threads = True


if __name__ == "__main__":
    srv = S(("0.0.0.0", int(CONF.get("port", 443))), H)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(os.path.join(DIR, "cert.pem"), os.path.join(DIR, "key.pem"))
    srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
    print("BeDesk collector listening on", srv.server_address, flush=True)
    srv.serve_forever()

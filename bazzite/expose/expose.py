#!/usr/bin/env python3
"""Switch bazzite services between public (Cloudflare Tunnel) and private (Tailscale).

Only the DNS record changes. See bazzite/expose/README.md.
"""
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlencode
import json
import os
import sys
import threading
import urllib.error
import urllib.request

# Fixed list: nothing else can be published from here. Each name needs a route in
# both the Cloudflare Tunnel and the Caddyfile.
SERVICES = {"jellyfin": "Jellyfin", "mediarium": "Mediarium"}
DOMAIN = "plu.nz"
TAILNET_IP = "100.120.120.71"
# Always public; its record tells which tunnel to use.
TUNNEL_REFERENCE = f"immich.{DOMAIN}"
API = "https://api.cloudflare.com/client/v4/zones/e6140a3223b27caa89bef0e1f0ba95ef/dns_records"
TOKEN_FILE = Path.home() / ".config/containers/systemd/caddy.env"
ADDRESS = ("127.0.0.1", 8298)
LABELS = {"public": "Público", "private": "Privado", "unknown": "DNS inesperado"}
change_lock = threading.Lock()


class ExposeError(Exception):
    pass


def token():
    for line in TOKEN_FILE.read_text().splitlines():
        key, _, value = line.partition("=")
        if key.strip() == "CLOUDFLARE_API_TOKEN" and value.strip():
            return value.strip().strip("\"'")
    raise ExposeError(f"CLOUDFLARE_API_TOKEN not found in {TOKEN_FILE}")


def cloudflare(method, path="", body=None):
    request = urllib.request.Request(
        API + path,
        method=method,
        data=None if body is None else json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            data = json.load(response)
    except urllib.error.HTTPError as error:
        raise ExposeError(f"Cloudflare {error.code}: {error.read(300).decode(errors='replace')}")
    except (OSError, ValueError) as error:
        raise ExposeError(f"Cloudflare unavailable: {error}")
    if not data.get("success"):
        raise ExposeError(f"Cloudflare: {data.get('errors')}")
    return data["result"]


def address_records(name):
    records = cloudflare("GET", "?" + urlencode({"name": name}))
    return [r for r in records if r["name"] == name and r["type"] in ("A", "AAAA", "CNAME")]


def state_of(records):
    if len(records) != 1:
        return "unknown"
    record = records[0]
    if record["type"] == "A" and record["content"] == TAILNET_IP and not record["proxied"]:
        return "private"
    if (
        record["type"] == "CNAME"
        and record["content"].endswith(".cfargotunnel.com")
        and record["proxied"]
    ):
        return "public"
    return "unknown"


def status(service):
    return state_of(address_records(f"{service}.{DOMAIN}"))


def set_state(service, target, actor):
    if service not in SERVICES or target not in ("public", "private"):
        raise ExposeError("unknown service or state")
    name = f"{service}.{DOMAIN}"
    with change_lock:
        current = address_records(name)
        if state_of(current) == target:
            return
        record = {"name": name, "ttl": 1, "comment": f"{target}; managed by bazzite/expose"}
        if target == "public":
            reference = address_records(TUNNEL_REFERENCE)
            if state_of(reference) != "public":
                raise ExposeError(f"{TUNNEL_REFERENCE} does not point to the tunnel")
            record |= {"type": "CNAME", "content": reference[0]["content"], "proxied": True}
        else:
            record |= {"type": "A", "content": TAILNET_IP, "proxied": False}
        # A batch is applied as one transaction, so the name is never left without a record.
        cloudflare(
            "POST", "/batch", {"deletes": [{"id": r["id"]} for r in current], "posts": [record]}
        )
        if status(service) != target:
            raise ExposeError(f"{name} did not become {target}")
    print(f"{service} is now {target} (by {actor})", file=sys.stderr, flush=True)


STYLE = """
:root{color-scheme:light dark}
body{font:17px system-ui,sans-serif;max-width:30rem;margin:auto;padding:1.5rem 1rem}
section{border:1px solid #8886;border-radius:12px;padding:1rem;margin:1rem 0}
h1{font-size:1.4rem}h2{font-size:1.15rem;margin:0 0 .3rem}p{margin:.3rem 0 .9rem}
.public{color:#d9480f;font-weight:600}.private{color:#2b8a3e;font-weight:600}
.unknown,.error{color:#e03131;font-weight:600}
button,summary{font:inherit;padding:.7rem 1rem;border:1px solid #8888;border-radius:10px;
cursor:pointer;background:#8882;color:inherit;list-style:none;text-align:center;
width:100%;box-sizing:border-box}
details form{margin-top:.7rem}details button{border-color:#d9480f;color:#d9480f}
small{opacity:.75}
"""


def page(error=""):
    sections = []
    for service, title in SERVICES.items():
        try:
            state = status(service)
        except ExposeError as problem:
            state, error = "unknown", error or str(problem)

        def form(target, label):
            return (
                f'<form method="post"><input type="hidden" name="service" value="{service}">'
                f'<button name="target" value="{target}">{label}</button></form>'
            )

        actions = ""
        if state != "private":
            actions += form("private", "Tornar privado")
        if state == "private":
            actions += (
                "<details><summary>Tornar público</summary>"
                + form("public", "Confirmar: abrir para a internet")
                + "</details>"
            )
        sections.append(
            f'<section><h2>{title}</h2><p><span class="{state}">{LABELS[state]}</span> · '
            f'<a href="https://{service}.{DOMAIN}">{service}.{DOMAIN}</a></p>{actions}</section>'
        )
    notice = f'<p class="error">{escape(error)}</p>' if error else ""
    return (
        '<!doctype html><html lang="pt-BR"><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        f"<title>Exposição</title><style>{STYLE}</style><h1>Exposição dos serviços</h1>"
        f"{notice}{''.join(sections)}"
        "<small>A mudança pode levar cerca de 5 minutos por causa do cache de DNS.</small></html>"
    ).encode()


class Handler(BaseHTTPRequestHandler):
    timeout = 30
    origin = ""
    login = ""

    def allowed(self):
        # Tailscale Serve sets the login header and drops any copy sent by the client.
        # Tagged devices have no login. The Host check stops DNS rebinding.
        logins = self.headers.get_all("Tailscale-User-Login") or []
        host = self.headers.get("Host", "")
        if logins == [self.login] and f"https://{host}" == self.origin:
            return True
        self.reply(403, b"forbidden\n", "text/plain; charset=utf-8")
        return False

    def reply(self, code, body, content_type="text/html; charset=utf-8"):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; "
            "base-uri 'none'; frame-ancestors 'none'",
        )
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self.allowed():
            return
        if self.path != "/":
            self.reply(404, b"not found\n", "text/plain; charset=utf-8")
            return
        self.reply(200, page())

    def do_POST(self):
        if not self.allowed():
            return
        length = self.headers.get("Content-Length", "")
        if self.headers.get("Origin") != self.origin or not length.isdigit() or int(length) > 1024:
            self.reply(403, b"forbidden\n", "text/plain; charset=utf-8")
            return
        form = parse_qs(self.rfile.read(int(length)).decode(errors="replace"))
        try:
            set_state(form.get("service", [""])[0], form.get("target", [""])[0], "web")
        except ExposeError as error:
            print(f"error: {error}", file=sys.stderr, flush=True)
            self.reply(502, page(str(error)))
            return
        self.send_response(303)
        self.send_header("Location", "/")
        self.send_header("Content-Length", "0")
        self.end_headers()


def main(args):
    if args == ["serve"]:
        Handler.origin = os.environ["EXPOSE_ORIGIN"]
        Handler.login = os.environ["EXPOSE_LOGIN"]
        if not Handler.origin or not Handler.login:
            raise ExposeError("EXPOSE_ORIGIN and EXPOSE_LOGIN are required")
        ThreadingHTTPServer(ADDRESS, Handler).serve_forever()
    elif args in ([], ["status"]):
        for service in SERVICES:
            print(f"{service}: {status(service)}")
    elif len(args) == 2 and args[0] in SERVICES and args[1] in ("on", "off", "status"):
        if args[1] != "status":
            set_state(args[0], "public" if args[1] == "on" else "private", "cli")
        print(f"{args[0]}: {status(args[0])}")
    else:
        print(f"Usage: expose [status] | expose {{{'|'.join(SERVICES)}}} on|off|status")
        return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except ExposeError as error:
        sys.exit(f"error: {error}")

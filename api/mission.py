"""HTTP function for Vercel. Never use the ephemeral function volume for data."""
from contextlib import closing
import os
from urllib.parse import parse_qsl, urlsplit

import server


ROUTES = {"lab-ai", "operations", "study", "community", "corrections", "accounts", "support", "billing", "billing/notify", "progress",
          "lessons", "premium", "validate", "healthz"}


def route(path):
    parts = urlsplit(path)
    name = parts.path.removeprefix("/api/")
    if parts.path in ("/api", "/api/", "/api/mission", "/api/mission.py"):
        params = parse_qsl(parts.query, keep_blank_values=True, max_num_fields=4)
        if len(params) != 1 or params[0][0] != "endpoint":
            return None
        name = params[0][1]
    if name in ROUTES:
        return "/healthz" if name == "healthz" else "/api/" + name
    return None


def configured():
    if os.getenv("MISSION_MODE") != "controlled" or os.getenv("MISSION_LIVE") != "1":
        return False
    if os.getenv("VERCEL_ENV") != "production" and os.getenv("GENIUSPAY_ENABLED") == "1":
        return False
    try:
        server.validate_config()
        url = urlsplit(os.getenv("DATABASE_URL", ""))
        params = parse_qsl(url.query, keep_blank_values=True)
        return (url.scheme in ("postgres", "postgresql") and bool(url.hostname)
                and [v for k, v in params if k == "sslmode"] in
                (["require"], ["verify-ca"], ["verify-full"]))
    except (ValueError, TypeError, OverflowError):
        return False


class handler(server.Handler):
    def guard(self):
        self.controlled = True
        server.check(configured(), "Service non configuré.", 503)
        path = route(self.path)
        server.check(path, "Introuvable.", 404)
        self.path = path
        # Vercel terminates TLS and overwrites x-vercel-forwarded-for.
        # Do not accept an arbitrary client-provided X-Real-IP.
        peer = self.headers.get("X-Vercel-Forwarded-For", "").split(",")[0].strip()
        del self.headers["X-Real-IP"]
        self.headers["X-Real-IP"] = peer or self.client_address[0]
        self.client_address = ("127.0.0.1", 0)
        super().guard()

    def read(self):
        if self.path == "/healthz":
            with closing(server.connect()) as db:
                db.execute("SELECT 1").fetchone()
        return super().read()

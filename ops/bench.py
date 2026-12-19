"""Exercise Mission over HTTP on loopback and a disposable local PostgreSQL schema.

Run from the checkout with TEST_DATABASE_URL pointing to a local 'bench' or
'mission_bench' database. There is deliberately no HTTP target argument.
"""

import argparse
import json
import math
import os
import platform
import secrets
import sys
import threading
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
from http.client import HTTPConnection
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

import server
from approvals import digest


def local_dsn(source):
    """Accept only a literal loopback address or an absolute Unix socket path."""
    from psycopg.conninfo import conninfo_to_dict, make_conninfo

    settings = conninfo_to_dict(source)
    host = settings.get("host", "")
    if (settings.keys() - {"host", "port", "user", "password", "dbname"}
            or settings.get("dbname") not in ("bench", "mission_bench")
            or "," in host or "," in settings.get("port", "")):
        raise ValueError("Utiliser une base locale bench ou mission_bench.")
    if host in ("127.0.0.1", "::1"):
        settings["hostaddr"] = host
    elif not (host.startswith("/") and Path(host).is_dir()):
        raise ValueError("Socket Unix local ou adresse IP de bouclage requis.")
    return make_conninfo(**settings, connect_timeout=4, sslmode="disable")


@contextmanager
def sandbox(source):
    import psycopg
    from psycopg import sql

    # No production configuration, pre-existing service definition or merchant.
    with patch.dict(os.environ, {}, clear=True):
        url = local_dsn(source)
        name = "mission_bench_" + secrets.token_hex(12)
        schema = sql.Identifier(name)
        with psycopg.connect(url, autocommit=True) as admin:
            version = admin.execute("SHOW server_version").fetchone()[0]
            admin.execute(sql.SQL("CREATE SCHEMA {}").format(schema))
            try:
                os.environ.update(
                    DATABASE_URL=psycopg.conninfo.make_conninfo(
                        url, options="-c search_path=" + name
                    ),
                    MISSION_AUTHOR=secrets.token_hex(32),
                    MISSION_REVIEWER=secrets.token_hex(32),
                    MISSION_MODE="controlled",
                    MISSION_LIVE="1",
                    MISSION_ORIGIN="https://bench.invalid",
                    GENIUSPAY_ENABLED="0",
                    MISSION_VISAS="{}",
                )
                server.validate_config()
                yield version
            finally:
                admin.execute(sql.SQL("DROP SCHEMA {} CASCADE").format(schema))


def seed(count):
    doc = json.loads((server.WEB / "example.json").read_text())
    if count == 599:
        import release_lessons, tech_lessons, extension_lessons
        docs = [d for d, _ in release_lessons.collection().values()]
        docs.extend(r["content"] for r in tech_lessons.collection() + extension_lessons.collection())
        if len(docs) != count:
            raise RuntimeError("Nombre de leçons inattendu.")
    registry = {}
    with closing(server.connect()) as db:
        for i in range(count):
            lesson = docs[i] if count == 599 else dict(doc, title=f"Atelier {i + 1} · Proportionnalité")
            req = dict(action="submit", content=lesson, id="", revision=0, note="")
            with db:
                row = server.change(db, "author", req)
            with db:
                server.change(db, "reviewer", dict(req, id=row["id"],
                                                   action="publish", revision=1))
            registry[digest(lesson)] = dict(access="free", visa="local", date="2020-01-01")
    os.environ["MISSION_VISAS"] = json.dumps(registry)


class LocalHandler(server.Handler):
    def log_request(self, *args, **kwargs):
        # Only aggregated counts are exported. Do not capture payloads or tokens.
        pass


@contextmanager
def service():
    with server.ThreadingHTTPServer(("127.0.0.1", 0), LocalHandler) as http:
        thread = threading.Thread(target=http.serve_forever, daemon=True)
        thread.start()
        try:
            yield http.server_port
        finally:
            http.shutdown()
            thread.join()


def snapshot(index, step):
    course = f"Atelier {index + 1} · Proportionnalité"
    key = json.dumps(["BEPC", "Mathématiques", course, 1])
    return dict(
        schema=1, diagnostic=[1, 0, 1], quizzes={key: [0, 1, 1]},
        pages={"page:" + key: "situation"}, attempts=[], exams=[],
        results=[dict(title=course, subject="Mathématiques", exam="BEPC",
                      points=1 + (j % 2), max=2, date="2026-01-01T09:00:00Z")
                 for j in range(20 + step)],
    )


def summarize(samples):
    times = sorted(ms for _, _, ms, _ in samples)

    def percentile(fraction):
        return round(times[math.ceil(len(times) * fraction) - 1], 2)

    return {"n": len(times), "status": dict(Counter(s for _, s, _, _ in samples)),
            "bytes": sum(size for _, _, _, size in samples),
            "p50_ms": percentile(.50), "p95_ms": percentile(.95),
            "max_ms": percentile(1)}


def measure(port, users, rounds, lessons):
    setup, measured = [], []

    def send(log, path, body=None, token=None):
        method = "GET" if body is None else ("PUT" if path == "progress" else "POST")
        headers = {"Host": "bench.invalid", "X-Forwarded-Proto": "https",
                   "Origin": "https://bench.invalid", "Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        data = json.dumps(body, ensure_ascii=False).encode() if body is not None else None
        start = time.perf_counter()
        with closing(HTTPConnection("127.0.0.1", port, timeout=10)) as client:
            client.request(method, "/api/" + path, data, headers)
            response = client.getresponse()
            raw = response.read()
        elapsed = (time.perf_counter() - start) * 1000
        log.append((f"{method} {path}", response.status, elapsed, len(raw)))
        if response.status != 200:
            raise RuntimeError(f"{method} {path} HTTP {response.status}")
        return json.loads(raw)

    # Registration is serialized and timed separately. All requests use the
    # same loopback client, respecting the application's normal quotas.
    tokens = []
    for i in range(users):
        user = send(setup, "accounts", dict(action="register", alias=f"Eleve_{i}",
                                            secret=secrets.token_urlsafe(24)))
        tokens.append(user["token"])
        send(setup, "support", dict(action="create", subject=f"Atelier {i}",
                                    message="Comment retrouver la fiche ?"), tokens[-1])

    start_line = threading.Barrier(users + 1)

    def journey(i):
        token, log = tokens[i], []
        start_line.wait(timeout=10)
        for step in range(rounds):
            feed = send(log, "lessons")
            if feed["role"] is not None or len(feed["lessons"]) != lessons:
                raise RuntimeError("Catalogue incohérent.")
            time.sleep(.025 + .005 * (i % 4))
            saved = send(log, "progress", token=token)
            expected = snapshot(i, step - 1) if step else {}
            if saved != {"version": step, "data": expected}:
                raise RuntimeError("Lecture de progression incohérente.")
            time.sleep(.045)
            data = snapshot(i, step)
            saved = send(log, "progress", {"version": step, "data": data}, token)
            if saved != {"version": step + 1, "data": data}:
                raise RuntimeError("Écriture de progression incohérente.")
            time.sleep(.025)
            tickets = send(log, "support", {"action": "list"}, token)
            if [t["subject"] for t in tickets["tickets"]] != [f"Atelier {i}"]:
                raise RuntimeError("Historique d’assistance incohérent.")
        return log

    with ThreadPoolExecutor(max_workers=users) as pool:
        jobs = [pool.submit(journey, i) for i in range(users)]
        start = time.perf_counter()
        start_line.wait(timeout=10)
        for job in jobs:
            measured.extend(job.result())
        seconds = time.perf_counter() - start

    for token in tokens:
        send(setup, "accounts", {"action": "logout"}, token)
    return {
        "outside_measurement": summarize(setup),
        "elapsed_s": round(seconds, 3),
        "requests_per_s": round(len(measured) / seconds, 2),
        "total": summarize(measured),
        "routes": {route: summarize([s for s in measured if s[0] == route])
                   for route in sorted({s[0] for s in measured})},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--users", type=int, choices=range(1, 13), default=8)
    parser.add_argument("--rounds", type=int, choices=range(1, 6), default=4)
    parser.add_argument("--lessons", type=int, choices=(12, 32, 64, 303, 599), default=32)
    args = parser.parse_args()
    if args.users * (3 + 2 * args.rounds) > 120:
        parser.error("Réduire le nombre de parcours pour respecter les quotas.")
    source = os.getenv("TEST_DATABASE_URL")
    if not source:
        parser.error("Définir TEST_DATABASE_URL pour une base PostgreSQL locale.")
    with sandbox(source) as version:
        seed(args.lessons)
        with service() as port:
            result = measure(port, **vars(args))
    print(json.dumps({"python": platform.python_version(), "postgresql": version,
                      "request_queue_size": server.ThreadingHTTPServer.request_queue_size,
                      **vars(args), **result}, indent=2))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        # Do not echo PostgreSQL diagnostics or a connection URL.
        detail = str(exc) if type(exc) is RuntimeError else type(exc).__name__
        sys.exit("Mesure interrompue, vérifier la configuration locale. " + detail)

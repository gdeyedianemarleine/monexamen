"""PostgreSQL storage for the Mission API modules.

This adapter covers their fixed SQL statements, not general SQLite syntax.
Use a dedicated database/schema with a trusted search_path. All dynamic values
are bound by psycopg. SQLite-only utilities still use their own storage.
"""

import re
import sqlite3
from contextlib import contextmanager

from community_api import SCHEMA as COMMUNITY_SCHEMA
from study_api import SCHEMA as STUDY_SCHEMA
from community_api import WORK_SCHEMA
from operations import SCHEMA as OPS_SCHEMA

# Both bootstrap and writes take the same transaction-level lock. Unlike
# session locks this works through a transaction pool and releases on rollback.
_LOCK = "SET LOCAL lock_timeout = '3s'; SELECT pg_advisory_xact_lock(18780, 14601)"
_SCHEMA = """
CREATE TABLE IF NOT EXISTS versions (
    id text, version bigint, revision bigint, state text, content text, note text,
    rowid bigint GENERATED ALWAYS AS IDENTITY, PRIMARY KEY(id, version)
);
CREATE TABLE IF NOT EXISTS lesson_audit (
    at bigint NOT NULL, role text NOT NULL, action text NOT NULL,
    lesson text NOT NULL, version bigint NOT NULL, revision bigint NOT NULL
);
CREATE TABLE IF NOT EXISTS learners (
    id text PRIMARY KEY, alias text NOT NULL, salt bytea NOT NULL,
    password_hash bytea NOT NULL, recovery_hash bytea NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS learners_alias ON learners (lower(alias COLLATE "C"));
CREATE TABLE IF NOT EXISTS sessions (
    hash bytea PRIMARY KEY, learner text NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
    expires bigint NOT NULL, rowid bigint GENERATED ALWAYS AS IDENTITY
);
CREATE INDEX IF NOT EXISTS sessions_learner ON sessions(learner, rowid DESC);
CREATE INDEX IF NOT EXISTS sessions_expiry ON sessions(expires);
CREATE TABLE IF NOT EXISTS throttles (
    bucket bytea PRIMARY KEY, deadline bigint, attempts bigint
);
CREATE INDEX IF NOT EXISTS throttles_deadline ON throttles(deadline);
CREATE TABLE IF NOT EXISTS progress (
    learner text PRIMARY KEY REFERENCES learners(id) ON DELETE CASCADE,
    version bigint NOT NULL, data text NOT NULL
);
CREATE TABLE IF NOT EXISTS support_tickets (
    id text PRIMARY KEY, learner text NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
    subject text NOT NULL, message text NOT NULL, status text NOT NULL,
    reply text NOT NULL, createdAt text NOT NULL, updatedAt text NOT NULL,
    CHECK ((status='open' AND reply='') OR (status='closed' AND length(reply)>0))
);
CREATE INDEX IF NOT EXISTS support_learner ON support_tickets(learner, updatedAt DESC, id);
CREATE INDEX IF NOT EXISTS support_queue ON support_tickets(status DESC, createdAt, id);
CREATE TABLE IF NOT EXISTS billing_orders (
    ref text PRIMARY KEY, learner text NOT NULL, site text NOT NULL,
    plan text NOT NULL, amount bigint NOT NULL, created bigint NOT NULL,
    url text, status text NOT NULL DEFAULT 'PENDING', expires bigint NOT NULL DEFAULT 0,
    rowid bigint GENERATED ALWAYS AS IDENTITY
);
CREATE INDEX IF NOT EXISTS billing_learner ON billing_orders(learner,created DESC);
CREATE TABLE IF NOT EXISTS mission_schema_v1 (installed_at timestamptz DEFAULT now());
"""

# Idempotent v2 migration for existing v1 databases and new installations.
_SCHEMA_V2 = ";\n".join(COMMUNITY_SCHEMA) + """;
CREATE TABLE IF NOT EXISTS genius_transactions(
    ref TEXT PRIMARY KEY, payment_id TEXT UNIQUE, attempt TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS genius_deliveries(delivery TEXT PRIMARY KEY);
CREATE TABLE IF NOT EXISTS mission_schema_v2 (installed_at timestamptz DEFAULT now());
"""

_SCHEMA_V3 = ";\n".join(STUDY_SCHEMA) + """;
CREATE TABLE IF NOT EXISTS mission_schema_v3 (installed_at timestamptz DEFAULT now());
"""

_SCHEMA_V4 = ";\n".join((*WORK_SCHEMA, *OPS_SCHEMA)) + """;
CREATE TABLE IF NOT EXISTS mission_schema_v4 (installed_at timestamptz DEFAULT now());
"""

# Only SQLite schema statements for these objects may be skipped. PostgreSQL
# enforces the deletion triggers through cascading foreign keys.
_LOCAL_DDL = re.compile(
    r"CREATE (?:TABLE|INDEX|TRIGGER) IF NOT EXISTS "
    r"(?:versions|lesson_audit|learners|sessions|sessions_learner|sessions_expiry|"
    r"throttles|throttles_deadline|progress|support_tickets|support_learner|"
    r"community_(?:links|guardian|classes|members|learner|invites|issuer|expiry|"
    r"tasks|papers|feedback|goals|drop_task|drop_paper|drop_member|drop_link|"
    r"audit|recent|drop_class|drop_learner)|genius_transactions|genius_deliveries|"
    r"support_queue|support_erase_on_learner_delete|billing_orders|billing_learner)\b",
    re.I,
)


class _Row:
    """SQLite-style access, including duplicate column names for COUNTs."""

    def __init__(self, columns, values):
        self._columns = columns
        self._values = tuple(values)

    def keys(self):
        return self._columns

    def __iter__(self):
        return iter(self._values)

    def __len__(self):
        return len(self._values)

    def __getitem__(self, key):
        if isinstance(key, str):
            key = self._columns.index(key)
        return self._values[key]


def _rows(cursor):
    names = {"createdat": "createdAt", "updatedat": "updatedAt"}
    columns = [names.get(c.name, c.name) for c in cursor.description or ()]
    return lambda values: _Row(columns, values)


def _translate(statement):
    # Match static fragments from the API modules only. No client text enters
    # a statement, and the SQL literals used there contain no placeholders.
    sql = statement.strip()
    sql = sql.replace(
        "SELECT * FROM versions",
        "SELECT id,version,revision,state,content,note FROM versions",
    )
    sql = sql.replace(
        "SELECT * FROM billing_orders",
        "SELECT ref,learner,site,plan,amount,created,url,status,expires FROM billing_orders",
    )
    sql = sql.replace(
        "WHERE alias=?", 'WHERE lower(alias COLLATE "C")=lower(?::text COLLATE "C")'
    )
    sql = sql.replace("attempts=attempts+1", "attempts=throttles.attempts+1")
    if sql.startswith("INSERT OR IGNORE INTO learners"):
        sql = sql.replace("INSERT OR IGNORE", "INSERT", 1) + " ON CONFLICT DO NOTHING"
    if sql.startswith("INSERT OR REPLACE INTO versions"):
        sql = """INSERT INTO versions(id,version,revision,state,content,note)
                 VALUES (?,?,?,?,?,?) ON CONFLICT(id,version) DO UPDATE SET
                 revision=excluded.revision,state=excluded.state,
                 content=excluded.content,note=excluded.note,rowid=DEFAULT"""
    return sql.replace("?", "%s")


@contextmanager
def _database_errors():
    # Lazy import keeps the SQLite-only installation dependency free.
    import psycopg

    try:
        yield
    except psycopg.IntegrityError:
        raise sqlite3.IntegrityError("Contrainte de stockage.") from None
    except psycopg.Error:
        raise sqlite3.OperationalError("Stockage indisponible.") from None


class _Store:
    postgres = True

    def __init__(self, connection):
        self.raw = connection

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        if exc_type is None:
            self.commit()
        else:
            self.rollback()

    def close(self):
        self.raw.close()

    def commit(self):
        with _database_errors():
            self.raw.commit()

    def rollback(self):
        with _database_errors():
            self.raw.rollback()

    def execute(self, sql, params=()):
        from psycopg.pq import TransactionStatus

        sql = sql.strip()
        if _LOCAL_DDL.match(sql):
            return None
        with _database_errors():
            if sql == "BEGIN":
                return self.raw.execute("BEGIN ISOLATION LEVEL REPEATABLE READ")
            if sql == "BEGIN IMMEDIATE":
                if self.raw.info.transaction_status != TransactionStatus.IDLE:
                    raise sqlite3.OperationalError("Transaction déjà ouverte.")
                self.raw.execute("BEGIN ISOLATION LEVEL READ COMMITTED")
                return self.raw.execute(_LOCK)
            if sql.startswith(("INSERT ", "UPDATE ", "DELETE ")) and (
                self.raw.info.transaction_status == TransactionStatus.IDLE
            ):
                # SQLite opens a transaction implicitly on the first mutation.
                self.raw.execute("BEGIN")
            return self.raw.execute(_translate(sql), params)


def connect(url):
    """Open a new psycopg 3 connection with SQLite-like context management."""
    import psycopg

    with _database_errors():
        raw = psycopg.connect(
            url,
            autocommit=True,
            connect_timeout=5,
            prepare_threshold=None,
            row_factory=_rows,
        )
        try:
            migrations = (_SCHEMA, _SCHEMA_V2, _SCHEMA_V3, _SCHEMA_V4)

            def installed(version):
                name = f"mission_schema_v{version}"
                return (
                    raw.execute("SELECT to_regclass(%s)", (name,)).fetchone()[0]
                    is not None
                )

            if not installed(len(migrations)):
                with raw.transaction():
                    raw.execute(_LOCK)
                    for version, migration in enumerate(migrations, 1):
                        if not installed(version):
                            raw.execute(migration)
            return _Store(raw)
        except BaseException:
            raw.close()
            raise

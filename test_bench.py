"""Checks for the local load experiment, independent of a running database."""
from importlib.util import find_spec
from tempfile import TemporaryDirectory
from unittest import TestCase

from ops import bench
from progress import validate


class BenchTest(TestCase):
    def test_workload_has_valid_progress(self):
        for index in range(12):
            for step in range(5):
                validate(bench.snapshot(index, step))

    def test_quantiles_use_nearest_rank(self):
        report = bench.summarize([("progress", 200, i, 10) for i in range(20, 0, -1)])
        self.assertEqual(report["p95_ms"], 19)
        self.assertEqual(report["p50_ms"], 10)
        self.assertEqual(report["max_ms"], 20)
        self.assertEqual(report["bytes"], 200)
        self.assertEqual(report["status"], {200: 20})

    @staticmethod
    def local_urls():
        return (
            "postgresql://127.0.0.1/bench",
            "postgresql://[::1]/mission_bench",
        )

    @staticmethod
    def excluded_urls():
        return (
            "postgresql://db.example.invalid/bench",
            "postgresql://127.0.0.1/another_database",
            "postgresql:///bench",
            "host=127.0.0.1 dbname=bench service=unrelated",
            "host=127.0.0.1 dbname=bench hostaddr=192.0.2.1",
            "host=127.0.0.1 dbname=bench options='-c search_path=public'",
        )

    def test_dsn_parsing_does_not_contact_a_database(self):
        if find_spec("psycopg") is None:
            self.skipTest("Local PostgreSQL driver not installed.")
        from psycopg.conninfo import conninfo_to_dict

        for source in self.local_urls():
            parsed = conninfo_to_dict(bench.local_dsn(source))
            self.assertEqual(parsed["hostaddr"], parsed["host"])
        with TemporaryDirectory() as path:
            parsed = conninfo_to_dict(bench.local_dsn(f"host='{path}' dbname=bench"))
            self.assertEqual(parsed["host"], path)
        for source in self.excluded_urls():
            with self.assertRaises(ValueError):
                bench.local_dsn(source)

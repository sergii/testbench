import json
import tempfile
import unittest
from pathlib import Path

from replication import summarize


class ReplicationTest(unittest.TestCase):
    def fixture(self, root, number, db_examples=1000, fast_examples=None, fingerprint="fast"):
        folder = root / f"replica-{number}"
        folder.mkdir()
        def write(name, value):
            (folder / name).write_text(json.dumps(value))
        common = {"schema_version": 1, "provider": "github", "revision": "abc",
                  "parameters": {}, "environment": {}}
        for name in ("hardware", "builds"):
            write(f"{name}.json", {**common, "benchmarks": {"probe": {"median_seconds": 1}}})
        write("cache.json", {**common, "benchmarks": {"probe": {
            "cold_median_seconds": 2, "warm_median_seconds": 1, "median_paired_speedup": 2}}})
        write("concurrency.json", {**common, "results": {"1": {
            "median_makespan_seconds": 1, "median_jobs_per_second": 1, "median_service_seconds": 1}}})
        for name, scale in (("fast", fast_examples), ("db", db_examples)):
            options = {"workload": "fast" if name == "fast" else "synthetic-db",
                       "seed": 12345, "runs": 3, "warmup": 1}
            if scale is not None:
                options["examples"] = scale
            write(f"rails-{name}.json", {"status": "passed", "format_version": 1,
                  "options": options, "workload_sha256": fingerprint if name == "fast" else "db",
                  "example_count": 1000 if name == "db" else 100,
                  "example_ids_sha256": name, "statistics": {"median": number}, "environment": {}})
        (folder / "setup-seconds.txt").write_text("1\n")

    def test_fast_without_examples_is_valid(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root, 1)
            self.fixture(root, 2)
            result = summarize(root, 2, "github")
            self.assertEqual(result["metrics"]["rails.fast.seconds"]["median"], 1.5)
            self.assertIsNone(result["matched_inputs"]["rails-fast.signature"]["examples"])

    def test_wrong_db_scale_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root, 1, db_examples=500)
            with self.assertRaisesRegex(ValueError, "Unexpected example scale"):
                summarize(root, 1, "github")

    def test_changed_fingerprint_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root, 1)
            self.fixture(root, 2, fingerprint="changed")
            with self.assertRaisesRegex(ValueError, "Incompatible rails-fast.signature"):
                summarize(root, 2, "github")


if __name__ == "__main__":
    unittest.main()

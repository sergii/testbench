import unittest
from pathlib import Path

from parallel_benchmark import partition, selector, verify_report, environment


class ParallelContractTest(unittest.TestCase):
    def test_partitions_exactly_once_at_all_supported_counts(self):
        ids = [f"./benchmarks/workloads/browser_spec.rb[1:{i}]" for i in range(1, 101)]
        for count in (1, 2, 4, 8, 16):
            shards = partition(ids, count)
            self.assertEqual(count, len(shards))
            self.assertEqual(sorted(ids), sorted(i for shard in shards for i in shard))
            self.assertLessEqual(max(map(len, shards)) - min(map(len, shards)), 1)
            self.assertTrue(all(selector(shard).startswith("benchmarks/workloads/browser_spec.rb[") for shard in shards))

    def test_worker_ports_are_unique_and_disjoint(self):
        envs = [environment("moli-realtime", i, Path(f"worker-{i}")) for i in range(1, 17)]
        self.assertEqual([str(i) for i in range(19001, 19017)], [e["TESTBENCH_CAPYBARA_PORT"] for e in envs])
        self.assertEqual([f"http://127.0.0.1:{i}" for i in range(9301, 9317)], [e["TESTBENCH_WEBDRIVER_URL"] for e in envs])
        self.assertEqual(16, len({e["TESTBENCH_PARALLEL_DB"] for e in envs}))

    def test_rejects_duplicate_ids_and_unexpected_selector(self):
        with self.assertRaises(ValueError):
            partition(["same", "same"], 2)
        with self.assertRaises(ValueError):
            selector(["./other_spec.rb[1:1]"])

    def test_rejects_failed_and_missing_reports(self):
        ids = ["./benchmarks/workloads/browser_spec.rb[1:1]"]
        evidence = [{"id": ids[0]}]
        data = {"summary": {"example_count": 1}, "examples": [{"id": ids[0], "status": "passed"}]}
        verify_report(data, evidence, ids)
        with self.assertRaises(RuntimeError):
            verify_report(data, [], ids)
        data["examples"][0]["status"] = "failed"
        with self.assertRaises(RuntimeError):
            verify_report(data, evidence, ids)


if __name__ == "__main__":
    unittest.main()

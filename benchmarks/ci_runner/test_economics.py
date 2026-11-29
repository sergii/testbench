import json
import unittest
from pathlib import Path

from economics import calculate


class EconomicsTest(unittest.TestCase):
    def setUp(self):
        self.config = json.loads(Path(__file__).with_name("providers.json").read_text())

    def test_intensive_workload(self):
        result = calculate(22, 10, 10, 5, 3, self.config)
        self.assertEqual(result["workflows"], 1320)
        self.assertEqual(result["jobs"], 6600)
        rows = {row["provider"]: row for row in result["providers"]}
        self.assertEqual(rows["GitHub Private"]["monthly_compute_usd"], 106.8)
        self.assertEqual(rows["Blacksmith 4 CPU"]["monthly_compute_usd"], 146.4)
        self.assertTrue(rows["Home"]["can_fit_working_window"])

    def test_capacity_limit(self):
        result = calculate(22, 10, 10, 5, 5, self.config)
        home = result["providers"][-1]
        self.assertEqual(home["capacity_jobs"], 5280)
        self.assertEqual(home["backlog_jobs_estimate"], 1320)
        self.assertFalse(home["can_fit_working_window"])

    def test_rounding_per_job(self):
        result = calculate(1, 10, 60, 5, 0.1, self.config)
        self.assertEqual(result["providers"][1]["billed_minutes_estimate"], 50)

    def test_invalid_input(self):
        with self.assertRaises(ValueError):
            calculate(22, 10, 0, 5, 3, self.config)

    def test_no_arrivals(self):
        result = calculate(1, 1, 600, 1, 5, self.config)
        self.assertEqual(result["jobs"], 0)
        self.assertIsNone(result["providers"][-1]["usd_per_1000_completed_jobs"])


if __name__ == "__main__":
    unittest.main()

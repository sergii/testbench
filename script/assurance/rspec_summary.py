import json
import sys
from pathlib import Path
from github_reporting import annotation, summary

path = Path(sys.argv[1])
if not path.is_file():
    summary("RSpec report unavailable", ["Report", "Status"], [(path.name, "Missing")],
            "See the original test step for its result.")
    annotation("warning", "RSpec JSON report unavailable")
    raise SystemExit(0)
report = json.loads(path.read_text())
totals = report["summary"]
summary("RSpec results", ["Metric", "Result"], [
    ("Examples", totals["example_count"]), ("Failures", totals["failure_count"]),
    ("Pending", totals["pending_count"]), ("Duration (s)", round(totals["duration"], 3))
])
for example in report["examples"]:
    if example["status"] == "failed":
        annotation("error", example["full_description"], example["file_path"], example["line_number"])

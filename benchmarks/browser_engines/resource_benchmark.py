"""Matched browser workloads with sampled Linux process-resource evidence."""
import json
import os
from pathlib import Path
import signal
import socket
import statistics
import subprocess
import time

OUT = Path("tmp/browser-engine-resource")
OUT.mkdir(parents=True, exist_ok=True)
PROFILES = ["selenium", "lightpanda", "moli-realtime", "specdrive"]
CLOCK = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")
SAMPLES = 3
EXAMPLES = 100


def proc_snapshot():
    rows = {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            stat = (entry / "stat").read_text().rsplit(")", 1)[1].split()
            pid = int(entry.name)
            rows[pid] = {
                "ppid": int(stat[1]), "pgrp": int(stat[2]),
                "cpu": (int(stat[11]) + int(stat[12])) / CLOCK,
                "started": int(stat[19]), "rss": max(0, int(stat[21])) * PAGE,
            }
        except (OSError, ValueError, IndexError):
            continue
    return rows


class Sampler:
    def __init__(self):
        self.groups = set()
        self.known = set()
        self.cpu = {}
        self.peak_rss = 0
        self.peak_processes = 0
        self.samples = 0

    def sample(self):
        rows = proc_snapshot()
        active = {
            pid for pid, row in rows.items()
            if row["pgrp"] in self.groups or (pid, row["started"]) in self.known
        }
        while True:
            extra = {pid for pid, row in rows.items() if row["ppid"] in active}
            if extra <= active:
                break
            active |= extra
        for pid in active:
            row = rows[pid]
            key = (pid, row["started"])
            self.known.add(key)
            self.cpu[key] = max(self.cpu.get(key, 0), row["cpu"])
        self.peak_rss = max(self.peak_rss, sum(rows[pid]["rss"] for pid in active))
        self.peak_processes = max(self.peak_processes, len(active))
        self.samples += 1

    def result(self):
        return {
            "sampled_peak_sum_rss_bytes": self.peak_rss,
            "sampled_cpu_seconds_lower_bound": sum(self.cpu.values()),
            "sampled_peak_process_count": self.peak_processes,
            "samples": self.samples,
        }


def listening():
    try:
        with socket.create_connection(("127.0.0.1", 9222), timeout=0.1):
            return True
    except OSError:
        return False


def stop(proc):
    if proc is None:
        return
    try:
        os.killpg(proc.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        proc.wait(timeout=5)
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, signal.SIGKILL)
        proc.wait(timeout=5)
    # A session leader may exit before its children.
    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass


def run(profile, phase, paths, expected_count=None, expected_ids=None):
    prefix = OUT / f"{profile}-{phase}"
    report = prefix.with_suffix(".drivers.jsonl")
    rspec_json = prefix.with_suffix(".json")
    result_file = prefix.with_suffix(".metrics.json")
    env = os.environ.copy()
    env.update(TESTBENCH_BROWSER_DRIVER=profile,
               TESTBENCH_WEBDRIVER_URL="http://127.0.0.1:9222",
               TESTBENCH_BROWSER_REPORT=str(report.resolve()),
               TESTBENCH_BROWSER_REUSE="on",
               TESTBENCH_EXAMPLES=str(EXAMPLES),
               LIGHTPANDA_DISABLE_TELEMETRY="true")
    sampler = Sampler()
    server = tests = None
    result = {"profile": profile, "phase": phase, "status": "failed"}
    start = time.monotonic()
    try:
        with prefix.with_suffix(".server.log").open("w") as server_log, prefix.with_suffix(".log").open("w") as test_log:
            if profile in ("lightpanda", "moli-realtime"):
                if listening():
                    raise RuntimeError("Port already occupied")
                args = ([env["LIGHTPANDA_BINARY"], "serve", "--host", "127.0.0.1", "--port", "9222", "--protocol", "webdriver"]
                        if profile == "lightpanda" else
                        [env["MOLI_BINARY"], "serve", "--realtime", "--resource"])
                server = subprocess.Popen(args, env=env, stdout=server_log, stderr=subprocess.STDOUT, start_new_session=True)
                sampler.groups.add(server.pid)
                until = time.monotonic() + 15
                while not listening():
                    if server.poll() is not None or time.monotonic() >= until:
                        raise RuntimeError("Browser server failed to start")
                    sampler.sample()
                    time.sleep(0.05)
            args = ["bundle", "exec", "rspec", *paths, "--seed", "12345", "--format", "json", "--out", str(rspec_json)]
            tests = subprocess.Popen(args, env=env, stdout=test_log, stderr=subprocess.STDOUT, start_new_session=True)
            sampler.groups.add(tests.pid)
            until = time.monotonic() + 600
            while tests.poll() is None:
                sampler.sample()
                if time.monotonic() >= until:
                    raise RuntimeError("RSpec timed out")
                if server is not None and server.poll() is not None:
                    raise RuntimeError("Browser server exited during tests")
                time.sleep(0.05)
            sampler.sample()
            if tests.returncode != 0:
                raise RuntimeError(f"RSpec exit {tests.returncode}")
            data = json.loads(rspec_json.read_text())
            summary = data["summary"]
            ids = sorted(example["id"] for example in data["examples"])
            if not ids or len(set(ids)) != len(ids) or any(example["status"] != "passed" for example in data["examples"]):
                raise RuntimeError("Missing, duplicate or failed examples")
            if summary["example_count"] != len(ids) or any(summary.get(key, 0) for key in ("failure_count", "pending_count", "errors_outside_of_examples_count")):
                raise RuntimeError("RSpec summary invalid")
            if expected_count is not None and len(ids) != expected_count:
                raise RuntimeError("Unexpected example count")
            if expected_ids is not None and ids != expected_ids:
                raise RuntimeError("Example IDs differ from Chrome")
            driver_rows = [json.loads(line) for line in report.read_text().splitlines()]
            if sorted(row["id"] for row in driver_rows) != ids:
                raise RuntimeError("Missing or mismatched driver evidence")
            result.update(status="passed", rspec_seconds=summary["duration"], example_count=len(ids))
            return ids, result
    except (OSError, ValueError, KeyError, RuntimeError) as exc:
        result["error"] = str(exc)
        return None, result
    finally:
        stop(tests)
        stop(server)
        result["wall_seconds"] = time.monotonic() - start
        result.update(sampler.result())
        result_file.write_text(json.dumps(result, indent=2))
        print(json.dumps(result), flush=True)


def main():
    # All four configurations use the same isolated, pinned dependency bundle.
    gates = {}
    admitted = []
    control = {}
    for profile in PROFILES:
        gates[profile] = {}
        for gate, paths in (
            ("system", ["spec/system", "--tag", "js"]),
            ("gherkin", ["spec/features"]),
        ):
            ids, record = run(profile, f"gate-{gate}", paths, expected_ids=control.get(gate))
            gates[profile][gate] = record
            if profile == "selenium":
                if ids is None:
                    raise RuntimeError("Chrome control gate failed")
                control[gate] = ids
        if all(record["status"] == "passed" for record in gates[profile].values()):
            admitted.append(profile)
    report = {"gates": gates, "admitted": admitted, "benchmarks": {}}
    (OUT / "summary.json").write_text(json.dumps(report, indent=2))
    valid = []
    control_ids = None
    for profile in admitted:
        ids, record = run(profile, "warmup", ["benchmarks/workloads/browser_spec.rb"], EXAMPLES, control_ids)
        if profile == "selenium":
            if ids is None:
                raise RuntimeError("Chrome warmup failed")
            control_ids = ids
        if ids is not None:
            valid.append(profile)
    records = {profile: [] for profile in valid}
    for round_number in range(1, SAMPLES + 1):
        order = valid if round_number % 2 else list(reversed(valid))
        for profile in order:
            _, record = run(profile, f"round-{round_number}", ["benchmarks/workloads/browser_spec.rb"], EXAMPLES, control_ids)
            records[profile].append(record)
    for profile, samples in records.items():
        entry = {"samples": samples, "status": "failed"}
        if len(samples) == SAMPLES and all(row["status"] == "passed" for row in samples):
            entry["status"] = "passed"
            for metric in ("wall_seconds", "rspec_seconds", "sampled_peak_sum_rss_bytes", "sampled_cpu_seconds_lower_bound"):
                entry["median_" + metric] = statistics.median(row[metric] for row in samples)
        report["benchmarks"][profile] = entry
    report["measurement_note"] = "50 ms /proc sampling; summed RSS double-counts shared pages, CPU misses unsampled short-lived processes, excludes database. Includes Ruby runner, browser server and observed descendants. Not exact memory or CPU accounting."
    (OUT / "summary.json").write_text(json.dumps(report, indent=2))
    print(json.dumps(report, indent=2))
    if len(valid) != len(PROFILES) or any(entry["status"] != "passed" for entry in report["benchmarks"].values()):
        raise SystemExit(1)


if __name__ == "__main__":
    main()

"""Compare admitted engines with isolated databases and matched RSpec shards."""
import json
import os
from pathlib import Path
import re
import signal
import socket
import statistics
import subprocess
import time

from resource_benchmark import Sampler, stop
import resource_benchmark as serial

OUT = Path("tmp/browser-engine-parallel")
SPEC = "benchmarks/workloads/browser_spec.rb"
PROFILES = ("selenium", "moli-realtime", "specdrive")
COUNTS = (1, 2, 4, 8, 16)
EXAMPLES = 100
ROUNDS = 3
SEED = "12345"


def partition(ids, workers):
    if workers not in COUNTS or workers > len(ids) or len(ids) != len(set(ids)):
        raise ValueError("Invalid worker count or duplicate example IDs")
    return [sorted(ids)[i::workers] for i in range(workers)]


def selector(ids):
    suffixes = []
    for item in ids:
        match = re.fullmatch(r"(?:\./)?benchmarks/workloads/browser_spec\.rb\[([0-9]+(?::[0-9]+)*)\]", item)
        if not match:
            raise ValueError(f"Unexpected example ID: {item}")
        suffixes.append(match.group(1))
    if not suffixes:
        raise ValueError("Empty shard")
    return SPEC + "[" + ",".join(suffixes) + "]"


def verify_report(data, evidence, expected):
    examples = data["examples"]
    actual = [e["id"] for e in examples]
    summary = data["summary"]
    if (sorted(actual) != sorted(expected) or len(set(actual)) != len(actual)
            or summary["example_count"] != len(expected)
            or any(summary.get(k, 0) for k in ("failure_count", "pending_count", "errors_outside_of_examples_count"))
            or any(e["status"] != "passed" for e in examples)
            or sorted(e["id"] for e in evidence) != sorted(expected)):
        raise RuntimeError("Invalid shard result or driver evidence")


def environment(profile, worker, prefix):
    env = os.environ.copy()
    env.update(TESTBENCH_PARALLEL_DB=f"testbench_parallel_{worker}",
               TESTBENCH_BROWSER_DRIVER=profile,
               TESTBENCH_BROWSER_REUSE="on", TESTBENCH_EXAMPLES=str(EXAMPLES),
               TESTBENCH_BROWSER_REPORT=str(prefix.with_suffix(".drivers.jsonl").resolve()),
               TESTBENCH_WEBDRIVER_URL=f"http://127.0.0.1:{9300 + worker}",
               TESTBENCH_CAPYBARA_PORT=str(19000 + worker))
    return env


def listening(port):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=0.1):
            return True
    except OSError:
        return False


def launch(args, env, log_path):
    with log_path.open("w") as log:
        return subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT,
                                start_new_session=True)


def discover():
    prefix = OUT / "discovery"
    report = prefix.with_suffix(".json")
    subprocess.run(["bundle", "exec", "rspec", SPEC, "--dry-run", "--seed", SEED,
                    "--format", "json", "--out", str(report)], check=True, timeout=180,
                   env=environment("selenium", 1, prefix))
    data = json.loads(report.read_text())
    ids = sorted(e["id"] for e in data["examples"])
    if len(ids) != EXAMPLES or len(set(ids)) != EXAMPLES or data["summary"].get("failure_count"):
        raise RuntimeError("Discovery did not produce the exact requested workload")
    selector(ids)
    return ids


def run_sample(profile, workers, phase, ids):
    directory = OUT / profile / str(workers) / phase
    directory.mkdir(parents=True, exist_ok=False)
    shards = partition(ids, workers)
    servers, children = [], []
    sampler = Sampler()
    result = {"profile": profile, "workers": workers, "phase": phase, "status": "failed"}
    start = time.monotonic()
    try:
        # Capybara's dynamically chosen port can race with other workers.
        # Reserve a distinct port per worker outside Linux's usual ephemeral range.
        for i in range(1, workers + 1):
            port = 19000 + i
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
                probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                probe.bind(("127.0.0.1", port))
        if profile == "moli-realtime":
            for i in range(1, workers + 1):
                port = 9300 + i
                if listening(port):
                    raise RuntimeError(f"Port {port} already occupied")
                prefix = directory / f"worker-{i}"
                proc = launch([os.environ["MOLI_BINARY"], "serve", "--host", "127.0.0.1",
                               "--port", str(port), "--realtime", "--resource"],
                              environment(profile, i, prefix), prefix.with_suffix(".server.log"))
                servers.append((proc, port))
                sampler.groups.add(proc.pid)
            deadline = time.monotonic() + 30
            while not all(listening(port) for _, port in servers):
                sampler.sample()
                if time.monotonic() >= deadline or any(p.poll() is not None for p, _ in servers):
                    raise RuntimeError("Moli worker server failed to start")
                time.sleep(0.05)
        for i, shard in enumerate(shards, 1):
            prefix = directory / f"worker-{i}"
            report = prefix.with_suffix(".json")
            proc = launch(["bundle", "exec", "rspec", selector(shard), "--seed", SEED,
                           "--fail-fast", "--format", "json", "--out", str(report)],
                          environment(profile, i, prefix), prefix.with_suffix(".log"))
            children.append((proc, prefix, shard))
            sampler.groups.add(proc.pid)
        deadline = time.monotonic() + 600
        while any(proc.poll() is None for proc, _, _ in children):
            sampler.sample()
            if any(proc.poll() not in (None, 0) for proc, _, _ in children):
                raise RuntimeError("RSpec shard failed")
            if any(proc.poll() is not None for proc, _ in servers):
                raise RuntimeError("Moli worker server exited")
            if time.monotonic() >= deadline:
                raise RuntimeError("Parallel sample timed out")
            time.sleep(0.05)
        sampler.sample()
        for proc, prefix, shard in children:
            if proc.returncode:
                raise RuntimeError(f"Failed shard {prefix}")
            data = json.loads(prefix.with_suffix(".json").read_text())
            evidence = [json.loads(line) for line in prefix.with_suffix(".drivers.jsonl").read_text().splitlines()]
            verify_report(data, evidence, shard)
        result.update(status="passed", example_count=len(ids))
    except Exception as exc:
        result["error"] = str(exc)
        raise
    finally:
        for proc, _, _ in children:
            stop(proc)
        for proc, _ in servers:
            stop(proc)
        result["wall_seconds"] = time.monotonic() - start
        result.update(sampler.result())
        (directory / "metrics.json").write_text(json.dumps(result, indent=2))
        print(json.dumps(result), flush=True)
    return result


def main():
    if (os.environ.get("TESTBENCH_EXPERIMENT_DB") != "1"
            or os.environ.get("TESTBENCH_DB_PORT") != "55433"
            or not os.environ.get("COMPOSE_PROJECT_NAME", "").startswith("testbench-storage-parallel-")
            or os.environ.get("DATABASE_URL") or os.environ.get("TESTBENCH_PARALLEL_DB")
            or os.environ.get("TESTBENCH_CAPYBARA_PORT")):
        raise RuntimeError("Use the disposable browser parallel workflow")
    OUT.mkdir(parents=True, exist_ok=True)
    serial.OUT = OUT / "gates"
    serial.OUT.mkdir()
    control = {}
    # Reject unsupported engines before launching expensive parallel samples.
    for profile in PROFILES:
        for gate, paths in (("system", ["spec/system", "--tag", "js"]),
                            ("gherkin", ["spec/features"])):
            ids, _ = serial.run(profile, gate, paths, expected_ids=control.get(gate))
            if ids is None:
                raise RuntimeError(f"{profile} failed {gate} gate")
            if profile == "selenium":
                control[gate] = ids
    ids = discover()
    (OUT / "example-ids.json").write_text(json.dumps(ids))
    result = {"status": "running", "examples": EXAMPLES, "profiles": {}, "measurement_note":
              "Sampled process-tree summed RSS and lower-bound CPU; PostgreSQL excluded. All timed arms use fresh worker processes."}
    summary = OUT / "summary.json"
    try:
        for workers in COUNTS:
            for profile in PROFILES:
                run_sample(profile, workers, "warmup", ids)
            records = {profile: [] for profile in PROFILES}
            for number in range(1, ROUNDS + 1):
                order = PROFILES if number % 2 else tuple(reversed(PROFILES))
                for profile in order:
                    records[profile].append(run_sample(profile, workers, f"round-{number}", ids))
            for profile, samples in records.items():
                rows = result["profiles"].setdefault(profile, {})
                row = {"samples": samples}
                for key in ("wall_seconds", "sampled_peak_sum_rss_bytes", "sampled_cpu_seconds_lower_bound", "sampled_peak_process_count"):
                    row["median_" + key] = statistics.median(sample[key] for sample in samples)
                row["examples_per_second"] = EXAMPLES / row["median_wall_seconds"]
                rows[str(workers)] = row
                row["speedup"] = rows["1"]["median_wall_seconds"] / row["median_wall_seconds"]
                row["efficiency"] = row["speedup"] / workers
            summary.write_text(json.dumps(result, indent=2))
        # Reuse the existing database contamination check outside the timed runs.
        subprocess.run(["bundle", "exec", "ruby", "-r./lib/testbench/parallel_runner",
                        "-e", "Testbench::ParallelRunner.verify_empty_databases!"],
                       check=True, timeout=180)
        result["status"] = "passed"
    except BaseException as exc:
        result.update(status="failed", error=str(exc))
        raise
    finally:
        summary.write_text(json.dumps(result, indent=2))
        print(json.dumps(result, indent=2))


if __name__ == "__main__":
    def interrupt(signum, frame):
        raise KeyboardInterrupt(f"Signal {signum}")

    signal.signal(signal.SIGTERM, interrupt)
    main()

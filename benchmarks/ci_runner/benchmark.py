#!/usr/bin/env python3
"""Application-independent runner smoke benchmark (Linux, Python standard library)."""
import argparse
import hashlib
import json
import os
import platform
import shutil
import statistics
import subprocess
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

VERSION = 1
CPU_ITERATIONS = 250_000
DISK_BYTES = 64 * 1024 * 1024
BLOCK = bytes(1024 * 1024)
RUBY_WORK = "x=0; 2_000_000.times { |i| x=(x+i*17)%1_000_003 }; puts x"
NODE_WORK = "let x=0; for(let i=0;i<2000000;i++)x=(x+i*17)%1000003; console.log(x)"


def read_file(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return None


def cpu_work(_):
    return hashlib.pbkdf2_hmac("sha256", b"testbench", b"runner-v1", CPU_ITERATIONS).hex()


def run_command(command):
    return subprocess.run(command, check=True, capture_output=True, text=True).stdout.strip()


def disk_work(directory):
    with tempfile.TemporaryDirectory(dir=directory) as temp:
        path = Path(temp) / "benchmark.bin"
        with path.open("wb") as handle:
            for _ in range(DISK_BYTES // len(BLOCK)):
                handle.write(BLOCK)
            handle.flush()
            os.fsync(handle.fileno())
        with path.open("rb") as handle:
            assert sum(len(chunk) for chunk in iter(lambda: handle.read(len(BLOCK)), b"")) == DISK_BYTES


def timed(operation):
    start = time.perf_counter()
    operation()
    return round(time.perf_counter() - start, 6)


def sample(operation, runs):
    operation()  # Unmeasured warm-up.
    values = [timed(operation) for _ in range(runs)]
    return {"seconds": values, "median_seconds": statistics.median(values)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", required=True, choices=["github", "blacksmith", "hetzner", "upcloud", "home", "other"])
    parser.add_argument("--runs", type=int, default=5, choices=range(1, 21))
    parser.add_argument("--workers", type=int, default=4, choices=range(1, 17))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--disk-dir", type=Path, default=Path(tempfile.gettempdir()))
    args = parser.parse_args()
    args.disk_dir.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(args.disk_dir).free < DISK_BYTES * 2:
        parser.error("Not enough free disk space for benchmark")

    cpu_info = read_file("/proc/cpuinfo") or ""
    model = next((line.split(":", 1)[1].strip() for line in cpu_info.splitlines() if line.startswith("model name")), platform.processor())
    affinity = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count()
    result = {
        "schema_version": VERSION,
        "provider": args.provider,
        "revision": run_command(["git", "rev-parse", "HEAD"]),
        "environment": {
            "os": platform.platform(),
            "architecture": platform.machine(),
            "cpu_model": model,
            "logical_cpus": os.cpu_count(),
            "affinity_cpus": affinity,
            "cgroup_cpu_max": read_file("/sys/fs/cgroup/cpu.max"),
            "cgroup_memory_max": read_file("/sys/fs/cgroup/memory.max"),
            "mem_total": next((line for line in (read_file("/proc/meminfo") or "").splitlines() if line.startswith("MemTotal:")), None),
            "python": platform.python_version(),
            "ruby": run_command(["ruby", "--version"]),
            "node": run_command(["node", "--version"]),
        },
        "parameters": {"runs": args.runs, "workers": args.workers, "cpu_iterations": CPU_ITERATIONS, "disk_bytes": DISK_BYTES},
        "benchmarks": {},
    }
    tests = result["benchmarks"]
    tests["cpu_single"] = sample(lambda: cpu_work(0), args.runs)
    with ProcessPoolExecutor(max_workers=args.workers) as executor:
        tests["cpu_parallel"] = sample(lambda: list(executor.map(cpu_work, range(args.workers))), args.runs)
    tests["ruby_process"] = sample(lambda: run_command(["ruby", "--disable-yjit", "-e", RUBY_WORK]), args.runs)
    tests["node_process"] = sample(lambda: run_command(["node", "-e", NODE_WORK]), args.runs)
    tests["disk_write_fsync_read"] = sample(lambda: disk_work(args.disk_dir), args.runs)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Fixed-work, single-machine CPU contention benchmark."""
import argparse
import json
import os
import platform
import statistics
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path

from benchmark import CPU_ITERATIONS, cpu_work, read_file, run_command


def job(units):
    start = time.perf_counter()
    checksums = [cpu_work(i) for i in range(units)]
    return time.perf_counter() - start, checksums


def batch(concurrency, jobs, units, expected):
    started = time.perf_counter()
    service, completion = [], []
    with ProcessPoolExecutor(max_workers=concurrency) as executor:
        pending = {}
        for _ in range(jobs):
            submitted = time.perf_counter()
            pending[executor.submit(job, units)] = submitted
        for future in as_completed(pending):
            elapsed, checksums = future.result()
            if len(checksums) != units or any(value != expected for value in checksums):
                raise RuntimeError("Workload checksum mismatch")
            service.append(elapsed)
            completion.append(time.perf_counter() - pending[future])
    makespan = time.perf_counter() - started
    return {"makespan_seconds": makespan, "jobs_per_second": jobs / makespan,
            "service_seconds": service, "submit_to_result_seconds": completion,
            "validated_jobs": len(service)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", required=True, choices=["github", "blacksmith", "hetzner", "upcloud", "home", "other"])
    parser.add_argument("--runs", type=int, default=3, choices=range(1, 11))
    parser.add_argument("--jobs", type=int, default=8, choices=range(8, 65))
    parser.add_argument("--units", type=int, default=8, choices=range(1, 65))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    levels = [1, 2, 4, 8]
    expected = cpu_work(0)
    records = {level: [] for level in levels}
    order = []
    for run in range(args.runs):
        sweep = levels if run % 2 == 0 else list(reversed(levels))
        order.append(sweep)
        for level in sweep:
            records[level].append(batch(level, args.jobs, args.units, expected))
    reference = statistics.median(x["makespan_seconds"] for x in records[1])
    results = {}
    for level in levels:
        samples = records[level]
        median = statistics.median(x["makespan_seconds"] for x in samples)
        results[str(level)] = {
            "samples": samples,
            "median_makespan_seconds": median,
            "median_jobs_per_second": statistics.median(x["jobs_per_second"] for x in samples),
            "median_service_seconds": statistics.median(t for x in samples for t in x["service_seconds"]),
            "median_submit_to_result_seconds": statistics.median(t for x in samples for t in x["submit_to_result_seconds"]),
            "throughput_speedup_vs_one": reference / median,
        }
    cpu_info = read_file("/proc/cpuinfo") or ""
    model = next((line.split(":", 1)[1].strip() for line in cpu_info.splitlines() if line.startswith("model name")), platform.processor())
    result = {
        "schema_version": 1, "provider": args.provider,
        "revision": run_command(["git", "rev-parse", "HEAD"]),
        "environment": {
            "platform": platform.platform(), "cpu_model": model,
            "logical_cpus": os.cpu_count(),
            "affinity_cpus": len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count(),
            "cgroup_cpu_max": read_file("/sys/fs/cgroup/cpu.max"),
            "cgroup_memory_max": read_file("/sys/fs/cgroup/memory.max"),
            "python": platform.python_version(),
        },
        "parameters": {"runs": args.runs, "jobs": args.jobs, "units_per_job": args.units,
                       "cpu_iterations": CPU_ITERATIONS, "concurrency_order": order},
        "results": results,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({level: {k: v for k, v in summary.items() if k != "samples"}
                      for level, summary in results.items()}, indent=2))


if __name__ == "__main__":
    main()

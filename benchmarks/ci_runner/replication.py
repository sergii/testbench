#!/usr/bin/env python3
"""Summarize independent hosted job medians without pooling inner samples."""
import argparse
import json
import math
import statistics
from pathlib import Path


def load(path):
    return json.loads(path.read_text())


def require(condition, message):
    if not condition:
        raise ValueError(message)


def summarize(root, expected, provider):
    folders = sorted(p for p in root.glob("replica-*") if p.is_dir())
    require([p.name for p in folders] == [f"replica-{i}" for i in range(1, expected + 1)], "Missing or unexpected replicas")
    references, metrics, environments = {}, {}, []
    def match(key, value):
        if key in references:
            require(references[key] == value, f"Incompatible {key}")
        else:
            references[key] = value

    def add(key, value):
        require(isinstance(value, (float, int)) and math.isfinite(value) and value > 0, f"Invalid metric: {key}")
        metrics.setdefault(key, []).append(value)

    for folder in folders:
        hardware = load(folder / "hardware.json")
        match("revision", hardware["revision"])
        env = {"replica": folder.name, "hardware": hardware["environment"]}
        for name in ("hardware", "builds", "cache", "concurrency"):
            record = load(folder / f"{name}.json")
            require(record["schema_version"] == 1 and record["provider"] == provider, f"Unexpected provider/schema: {folder}/{name}")
            match("revision", record["revision"])
            match(name + ".parameters", record["parameters"])
            if name != "hardware":
                env[name] = record["environment"]
            if name == "concurrency":
                for level, result in record["results"].items():
                    add(f"concurrency.{level}.makespan_seconds", result["median_makespan_seconds"])
                    add(f"concurrency.{level}.jobs_per_second", result["median_jobs_per_second"])
                    add(f"concurrency.{level}.service_seconds", result["median_service_seconds"])
            else:
                for key, result in record["benchmarks"].items():
                    if name == "cache":
                        for field in ("cold_median_seconds", "warm_median_seconds", "median_paired_speedup"):
                            add(f"{name}.{key}.{field}", result[field])
                    else:
                        add(f"{name}.{key}.seconds", result["median_seconds"])
        for name in ("fast", "db"):
            record = load(folder / f"rails-{name}.json")
            require(record["status"] == "passed" and record["format_version"] == 1, f"Rails failed: {folder}/{name}")
            require(record["options"].get("examples") == (1000 if name == "db" else None), f"Unexpected example scale: {folder}/{name}")
            match(f"rails-{name}.signature", {
                "options": {k: record["options"][k] for k in ("workload", "seed", "runs", "warmup")},
                "examples": record["options"].get("examples"),
                "workload_sha256": record["workload_sha256"],
                "example_count": record["example_count"],
                "example_ids_sha256": record["example_ids_sha256"],
            })
            add(f"rails.{name}.seconds", record["statistics"]["median"])
            env[f"rails_{name}"] = record["environment"]
        add("rails.setup.seconds", float((folder / "setup-seconds.txt").read_text()))
        environments.append(env)
    summaries = {}
    for key, values in sorted(metrics.items()):
        require(len(values) == expected, f"Incomplete metric: {key}")
        mean = statistics.mean(values)
        summaries[key] = {"replica_medians": values, "median": statistics.median(values),
                          "min": min(values), "max": max(values),
                          "sample_stddev": statistics.stdev(values) if len(values) > 1 else None,
                          "coefficient_of_variation": statistics.stdev(values) / mean if len(values) > 1 else None}
    return {"schema_version": 1, "provider": provider, "replicas": expected,
            "matched_inputs": references, "environments": environments, "metrics": summaries}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--provider", required=True, choices=["github", "blacksmith"])
    parser.add_argument("--expected", type=int, default=5, choices=range(1, 6))
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = summarize(args.directory, args.expected, args.provider)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(result["metrics"], indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

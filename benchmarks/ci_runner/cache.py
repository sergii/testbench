#!/usr/bin/env python3
"""Paired unchanged-build cache benchmark; no global cache mutation."""
import argparse
import hashlib
import json
import os
import platform
import statistics
import subprocess
import tempfile
import uuid
from pathlib import Path

from builds import CONTEXT_BYTES, MODULES, TOOLCHAIN, command, rust_fixture, timed


def summarize(pairs):
    return {
        "pairs": pairs,
        "cold_median_seconds": statistics.median(p["cold_seconds"] for p in pairs),
        "warm_median_seconds": statistics.median(p["warm_seconds"] for p in pairs),
        "median_paired_speedup": statistics.median(p["cold_seconds"] / p["warm_seconds"] for p in pairs),
    }


def fingerprint(path):
    return hashlib.sha256(path.read_bytes()).hexdigest(), path.stat().st_mtime_ns


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", required=True, choices=["github", "blacksmith", "hetzner", "upcloud", "home", "other"])
    parser.add_argument("--runs", type=int, default=5, choices=range(1, 11))
    parser.add_argument("--workers", type=int, default=4, choices=range(1, 17))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    rust_pairs, docker_pairs = [], []
    os.environ["DOCKER_BUILDKIT"] = "1"
    payload = hashlib.shake_256(b"testbench-ci-runner-v1").digest(CONTEXT_BYTES)
    with tempfile.TemporaryDirectory(prefix="testbench-cache-") as temp:
        root = Path(temp)
        crate = root / "crate"
        rust_fixture(crate)
        for i in range(args.runs):
            target = root / f"target-{i}"
            build = ["cargo", "+" + TOOLCHAIN, "build", "--offline", "--release",
                     "--jobs", str(args.workers), "--target-dir", str(target)]
            cold, _ = timed(build, crate)
            binary = target / "release" / "runner-probe"
            original = fingerprint(binary)
            expected = command([str(binary)])
            warm, _ = timed(build, crate)
            if fingerprint(binary) != original or command([str(binary)]) != expected:
                raise RuntimeError("Unchanged Rust build modified the binary or its output")
            rust_pairs.append({"cold_seconds": cold, "warm_seconds": warm,
                               "binary_sha256": original[0], "output": expected})

            context = root / f"context-{i}"
            context.mkdir()
            (context / "payload.bin").write_bytes(payload)
            nonce = uuid.uuid4().hex
            (context / "Dockerfile").write_text(f'FROM scratch\nLABEL testbench.cache_probe="{nonce}"\nCOPY payload.bin /payload.bin\n')
            tag = "testbench-cache-probe:" + nonce
            build = ["docker", "build", "--progress=plain", "--network=none", "--tag", tag]
            try:
                cold, _ = timed(build + ["--no-cache", str(context)])
                original_id = command(["docker", "image", "inspect", "--format", "{{.Id}}", tag])
                warm, log = timed(build + [str(context)])
                warm_id = command(["docker", "image", "inspect", "--format", "{{.Id}}", tag])
                if warm_id != original_id or "CACHED" not in log:
                    raise RuntimeError("Docker cache hit or output identity not verified:\n" + log)
                docker_pairs.append({"cold_seconds": cold, "warm_seconds": warm,
                                     "image_id": warm_id, "cache_hit_verified": True})
            finally:
                subprocess.run(["docker", "image", "rm", tag], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, check=False)
    result = {
        "schema_version": 1, "provider": args.provider,
        "revision": command(["git", "rev-parse", "HEAD"]),
        "environment": {"platform": platform.platform(),
                        "rust": command(["rustc", "+" + TOOLCHAIN, "--version"]),
                        "docker": command(["docker", "version", "--format", "{{.Server.Version}}"]),
                        "buildx": command(["docker", "buildx", "version"])},
        "parameters": {"runs": args.runs, "workers": args.workers, "rust_modules": MODULES,
                       "docker_context_bytes": CONTEXT_BYTES},
        "benchmarks": {"rust_unchanged_build": summarize(rust_pairs),
                       "docker_unchanged_build": summarize(docker_pairs)},
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

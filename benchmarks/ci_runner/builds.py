#!/usr/bin/env python3
"""Fixed-work Rust compilation and offline Docker build probes."""
import argparse
import hashlib
import json
import platform
import statistics
import subprocess
import tempfile
import time
import uuid
from pathlib import Path

TOOLCHAIN = "1.85.1"
MODULES = 96
CONTEXT_BYTES = 64 * 1024 * 1024


def command(args, cwd=None):
    return subprocess.run(args, cwd=cwd, check=True, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout.strip()


def timed(args, cwd=None):
    start = time.perf_counter()
    try:
        output = command(args, cwd)
    except subprocess.CalledProcessError as exc:
        print(exc.stdout, flush=True)
        raise
    return round(time.perf_counter() - start, 6), output


def rust_fixture(root):
    src = root / "src"
    src.mkdir(parents=True)
    (root / "Cargo.toml").write_text('[package]\nname = "runner-probe"\nversion = "0.1.0"\nedition = "2021"\n[profile.release]\ncodegen-units = 16\n')
    declarations, calls = [], []
    for i in range(MODULES):
        name = f"module_{i}"
        declarations.append(f"mod {name};")
        calls.append(f"x = {name}::work(x);")
        body = ["#[inline(never)]", "pub fn work(mut x: u64) -> u64 {"]
        for j in range(64):
            factor = 2 * (i * 64 + j) + 1
            body.append(f"    x = x.rotate_left({j % 63 + 1}).wrapping_mul({factor}).wrapping_add({i+j});")
        body.extend(["    x", "}"])
        (src / f"{name}.rs").write_text("\n".join(body) + "\n")
    main = declarations + ["fn main() {", "let mut x = std::env::args().len() as u64;"] + calls + ['println!("{}", x);', "}"]
    (src / "main.rs").write_text("\n".join(main) + "\n")


def summarize(values):
    return {"seconds": values, "median_seconds": statistics.median(values)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", required=True, choices=["github", "blacksmith", "hetzner", "upcloud", "home", "other"])
    parser.add_argument("--runs", type=int, default=3, choices=range(1, 11))
    parser.add_argument("--workers", type=int, default=4, choices=range(1, 17))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    result = {
        "schema_version": 1, "provider": args.provider,
        "revision": command(["git", "rev-parse", "HEAD"]),
        "environment": {"platform": platform.platform(),
                        "rust": command(["rustc", "+" + TOOLCHAIN, "--version"]),
                        "cargo": command(["cargo", "+" + TOOLCHAIN, "--version"]),
                        "docker": command(["docker", "version", "--format", "{{.Server.Version}}"]),
                        "buildx": command(["docker", "buildx", "version"])},
        "parameters": {"runs": args.runs, "workers": args.workers,
                       "rust_modules": MODULES, "docker_context_bytes": CONTEXT_BYTES},
        "benchmarks": {},
    }
    cold, builds, outputs = [], [], []
    with tempfile.TemporaryDirectory(prefix="testbench-runner-") as tmp:
        root = Path(tmp)
        crate = root / "crate"
        rust_fixture(crate)
        context = root / "context"
        context.mkdir()
        (context / "payload.bin").write_bytes(hashlib.shake_256(b"testbench-ci-runner-v1").digest(CONTEXT_BYTES))
        (context / "Dockerfile").write_text("FROM scratch\nCOPY payload.bin /payload.bin\n")
        for i in range(args.runs):
            target = root / f"target-{i}"
            duration, _ = timed(["cargo", "+" + TOOLCHAIN, "build", "--offline", "--release",
                                 "--jobs", str(args.workers), "--target-dir", str(target)], crate)
            cold.append(duration)
            outputs.append(command([str(target / "release" / "runner-probe")]))
            tag = "testbench-runner-probe:" + uuid.uuid4().hex
            try:
                duration, _ = timed(["docker", "build", "--no-cache", "--network=none",
                                     "--tag", tag, str(context)])
                builds.append(duration)
                command(["docker", "image", "inspect", tag])
            finally:
                subprocess.run(["docker", "image", "rm", tag], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, check=False)
    if len(set(outputs)) != 1:
        raise RuntimeError("Rust fixture output changed between repetitions")
    result["benchmarks"] = {"rust_cold_release": summarize(cold), "docker_no_cache_copy": summarize(builds)}
    result["rust_output"] = outputs[0]
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

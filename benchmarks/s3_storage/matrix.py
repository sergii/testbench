#!/usr/bin/env python3
"""Isolated sequential Active Storage benchmark; never uses an existing DB."""
import argparse
import csv
import json
import os
from pathlib import Path
import platform
import subprocess
import tempfile
import threading
import time
import uuid

ROOT = Path(__file__).resolve().parents[2]
os.chdir(ROOT)
BACKENDS = {
    "disk": None,
    "s3s-fs": ("ghcr.io/s3s-project/s3s:0.17.0", 8014, "/data", [],
               ["./s3s-fs", "--host", "0.0.0.0", "--port", "8014", "--access-key", "testbench", "--secret-key", "testbench-secret", "/data"]),
    "s3-ninja": ("scireum/s3-ninja:8.7.3", 9000, "/home/sirius/data", [], []),
    "rustfs": ("rustfs/rustfs:1.0.4", 9000, "/data",
               ["-e", "RUSTFS_ACCESS_KEY=testbench", "-e", "RUSTFS_SECRET_KEY=testbench-secret", "-e", "RUSTFS_VOLUMES=/data", "-e", "RUSTFS_CONSOLE_ENABLE=false"], []),
    "s3mock": ("adobe/s3mock:5.2.2", 9090, "/s3mockroot",
               ["-e", "COM_ADOBE_TESTING_S3MOCK_STORE_ROOT=/s3mockroot"], []),
    "minio": ("quay.io/minio/minio:RELEASE.2025-09-07T16-13-09Z", 9000, "/data",
               ["-e", "MINIO_ROOT_USER=testbench", "-e", "MINIO_ROOT_PASSWORD=testbench-secret"], ["server", "/data"]),
}
def run(*args, env=None, timeout=300):
    return subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          check=True, env=env, timeout=timeout).stdout
def docker(*args, **kw):
    return run("docker", *args, **kw)
def port(name, internal):
    return docker("port", name, f"{internal}/tcp").strip().splitlines()[0].rsplit(":", 1)[1]
def remove(name):
    subprocess.run(["docker", "rm", "-fv", name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
def save(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n")
def sample(name, stop, rows):
    while not stop.is_set():
        try:
            row = json.loads(docker("stats", "--no-stream", "--format", "{{json .}}", name, timeout=10))
            row["monotonic_s"] = time.monotonic()
            rows.append(row)
        except (subprocess.SubprocessError, ValueError):
            pass
        stop.wait(1)
def mib(value):
    number, unit = value.strip().split()[0], None
    for suffix, factor in (("GiB", 1024), ("MiB", 1), ("KiB", 1/1024), ("B", 1/1048576)):
        if number.endswith(suffix):
            return float(number[:-len(suffix)]) * factor
    raise ValueError(value)
def summarize(rows):
    if not rows:
        return {}
    mem = [mib(row["MemUsage"].split("/")[0]) for row in rows]
    cpu = [float(row["CPUPerc"].strip("%")) for row in rows]
    return {"samples": len(rows), "mean_memory_mib": sum(mem)/len(mem), "peak_sampled_memory_mib": max(mem),
            "mean_cpu_percent": sum(cpu)/len(cpu), "peak_sampled_cpu_percent": max(cpu)}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backends", nargs="+", choices=BACKENDS, default=list(BACKENDS))
    parser.add_argument("--count", type=int, default=30)
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--sizes", default="102400,1048576,10485760")
    parser.add_argument("--order", choices=["forward", "reverse"], default="forward")
    parser.add_argument("--s3s-tmpfs", action="store_true")
    parser.add_argument("--tmpfs-all", action="store_true")
    parser.add_argument("--tmpfs-gib", type=int, choices=[1, 2, 4], default=1)
    parser.add_argument("--idle-timeout-zero", action="store_true", help="Diagnostic: SDK idle connection timeout of zero")
    parser.add_argument("--workers", type=int, choices=[1, 4, 16, 32], default=1)
    parser.add_argument("--minio-local-image", choices=["testbench-minio:source-9e49d5e"])
    args = parser.parse_args()
    sizes = [int(s) for s in args.sizes.split(",")]
    if not args.workers <= args.count <= 10000 or not 1 <= args.repeats <= 30 or not all(1024 <= s <= 50*1024*1024 for s in sizes):
        parser.error("Invalid workload bounds")
    if os.environ.get("DOCKER_HOST") or os.environ.get("DATABASE_URL"):
        parser.error("Unset DOCKER_HOST and DATABASE_URL")
    context = docker("context", "show").strip()
    if not docker("context", "inspect", context, "--format", "{{.Endpoints.docker.Host}}").strip().startswith("unix://"):
        parser.error("Only a local Unix-socket Docker context is allowed")
    token = uuid.uuid4().hex[:12]
    out = ROOT / "benchmarks/results" / f"s3-storage-{token}"
    out.mkdir(parents=True)
    env = dict(os.environ, RAILS_ENV="test", TESTBENCH_EXPERIMENT_DB="1",
               TESTBENCH_DB_HOST="127.0.0.1", TESTBENCH_DB_USER="testbench",
               TESTBENCH_DB_PASSWORD="testbench", TESTBENCH_S3_COUNT=str(args.count),
               TESTBENCH_S3_REPEATS=str(args.repeats), TESTBENCH_S3_SIZES=args.sizes,
               BUNDLE_GEMFILE=str(ROOT / "Gemfile.s3"), AWS_EC2_METADATA_DISABLED="true",
               RAILS_MAX_THREADS=str(args.workers + 2), TESTBENCH_S3_WORKERS=str(args.workers),
               TESTBENCH_S3_ACCESS_KEY="testbench", TESTBENCH_S3_SECRET_KEY="testbench-secret",
               TESTBENCH_S3_IDLE_TIMEOUT_ZERO="1" if args.idle_timeout_zero else "0")
    for key in ("TESTBENCH_PARALLEL_DB", "AWS_PROFILE", "AWS_SESSION_TOKEN", "AWS_ENDPOINT_URL", "AWS_ENDPOINT_URL_S3"):
        env.pop(key, None)
    pg = f"testbench-s3-{token}-pg"
    results = []
    save(out / "environment.json", {"platform": platform.platform(), "cpu_count": os.cpu_count(),
        "docker": json.loads(docker("info", "--format", "{{json .}}")),
        "git": run("git", "rev-parse", "HEAD").strip(), "args": vars(args)})
    try:
        docker("run", "-d", "--name", pg, "-p", "127.0.0.1::5432",
               "-e", "POSTGRES_USER=testbench", "-e", "POSTGRES_PASSWORD=testbench",
               "-e", "POSTGRES_DB=testbench_test", "-v", "/var/lib/postgresql", "postgres:19.0-bookworm")
        env["TESTBENCH_DB_PORT"] = port(pg, 5432)
        for _ in range(60):
            try:
                docker("exec", pg, "pg_isready", "-U", "testbench", "-d", "testbench_test")
                break
            except subprocess.CalledProcessError:
                time.sleep(1)
        else:
            raise RuntimeError("PostgreSQL readiness failed")
        (out / "db-prepare.log").write_text(run("bundle", "exec", "rails", "db:prepare", env=env))
        (out / "postgres.json").write_text(docker("inspect", pg))
        arms = [(backend, "disk") for backend in args.backends]
        if args.tmpfs_all:
            arms.extend((backend, "tmpfs") for backend in args.backends if backend != "disk")
        elif args.s3s_tmpfs and "s3s-fs" in args.backends:
            arms.append(("s3s-fs", "tmpfs"))
        if args.order == "reverse":
            arms.reverse()
        for index, (backend, mode) in enumerate(arms):
            label = f"{backend}-{mode}"
            arm = out / label
            arm.mkdir()
            name = f"testbench-s3-{token}-{index}"
            item = {"backend": backend, "mode": mode, "workers": args.workers, "status": "error",
                    "idle_timeout_zero": args.idle_timeout_zero, "tmpfs_gib": args.tmpfs_gib if mode == "tmpfs" else None}
            arm_env = dict(env, TESTBENCH_S3_BACKEND=backend, TESTBENCH_S3_REPORT=str(arm / "workload.json"))
            stop, rows, thread = threading.Event(), [], None
            started_container = False
            try:
                spec = BACKENDS[backend]
                if spec:
                    image, internal, mount, extra, command = spec
                    if backend == "minio" and args.minio_local_image:
                        image = args.minio_local_image
                        item["source_build"] = True
                    item["image"] = image
                    before = time.monotonic()
                    try:
                        if item.get("source_build"):
                            (arm / "pull.log").write_text("Local source build; no image pull.\n")
                            docker("image", "inspect", image)
                        else:
                            (arm / "pull.log").write_text(docker("pull", image))
                    except subprocess.CalledProcessError as e:
                        (arm / "pull.log").write_text(e.stdout or "")
                        item["status"] = "image_unavailable"
                        raise
                    item["pull_seconds"] = time.monotonic() - before
                    info = json.loads(docker("image", "inspect", image))[0]
                    item.update(image_id=info["Id"], image_bytes=info["Size"], repo_digests=info.get("RepoDigests", []))
                    storage = ["--tmpfs", mount + f":rw,size={args.tmpfs_gib}g,mode=1777"] if mode == "tmpfs" else ["-v", mount]
                    before = time.monotonic()
                    docker("run", "-d", "--name", name, "-p", f"127.0.0.1::{internal}",
                           *storage, *extra, image, *command)
                    started_container = True
                    inspected = json.loads(docker("inspect", name))[0]
                    item["mounts"] = inspected.get("Mounts", [])
                    item["tmpfs_config"] = inspected["HostConfig"].get("Tmpfs") or {}
                    if mode == "tmpfs" and mount not in item["tmpfs_config"]:
                        raise RuntimeError("Requested tmpfs mount not found")
                    arm_env["TESTBENCH_S3_ENDPOINT"] = "http://127.0.0.1:" + port(name, internal)
                    if backend == "s3-ninja":
                        arm_env.update(TESTBENCH_S3_ACCESS_KEY="AKIAIOSFODNN7EXAMPLE",
                            TESTBENCH_S3_SECRET_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY")
                    (arm / "ready.log").write_text(run("bundle", "exec", "ruby", "benchmarks/s3_storage/ready.rb", env=arm_env, timeout=150))
                    item["sdk_ready_seconds"] = time.monotonic() - before
                    idle = []
                    for _ in range(3):
                        sample_row = json.loads(docker("stats", "--no-stream", "--format", "{{json .}}", name))
                        idle.append(sample_row)
                    item["idle"] = summarize(idle)
                    save(arm / "idle.json", idle)
                    thread = threading.Thread(target=sample, args=(name, stop, rows), daemon=True)
                    thread.start()
                with tempfile.TemporaryDirectory(prefix="testbench-pdf-") as disk:
                    arm_env["TESTBENCH_S3_DISK_ROOT"] = disk
                    p = subprocess.run(["bundle", "exec", "rails", "runner", "benchmarks/s3_storage/workload.rb"],
                        env=arm_env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=1200)
                    (arm / "workload.log").write_text(p.stdout)
                    item["status"] = "passed" if p.returncode == 0 and (arm / "workload.json").exists() else "failed"
                    item["exit_code"] = p.returncode
            except Exception as e:
                item["error"] = str(e)
                if isinstance(e, subprocess.CalledProcessError):
                    (arm / "error.log").write_text(e.stdout or "")
            finally:
                stop.set()
                if thread:
                    thread.join(timeout=12)
                item["load"] = summarize(rows)
                save(arm / "stats.json", rows)
                if started_container:
                    try:
                        (arm / "container.log").write_text(docker("logs", name))
                    except subprocess.SubprocessError:
                        pass
                remove(name)
                results.append(item)
                save(out / "matrix.json", results)
                print(label, item["status"], flush=True)
        # Keep raw data and export per-repeat measured summaries, never invent missing values.
        columns = ["backend", "mode", "workers", "status", "actual_bytes", "repeat", "count", "wall_seconds", "cycles_per_second",
                   "upload_mib_s", "download_mib_s", "speedup_vs_disk", "wall_reduction_pct", "upload_p50_ms", "upload_p95_ms",
                   "download_p95_ms", "head_p95_ms", "range_p95_ms", "purge_p95_ms"]
        baseline = {}
        if (out / "disk-disk/workload.json").exists():
            for row in json.loads((out / "disk-disk/workload.json").read_text())["workloads"]:
                if row["status"] == "passed":
                    baseline[(row["actual_bytes"], row["repeat"])] = row["wall_seconds"]
        with (out / "comparison.csv").open("w", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=columns)
            writer.writeheader()
            for item in results:
                path = out / f'{item["backend"]}-{item["mode"]}' / "workload.json"
                if not path.exists():
                    writer.writerow({k: item[k] for k in ("backend", "mode", "workers", "status")})
                    continue
                for row in json.loads(path.read_text())["workloads"]:
                    result = {k: row.get(k) for k in columns if k in row}
                    result.update(backend=item["backend"], mode=item["mode"], workers=args.workers)
                    if row["status"] == "passed":
                        b = baseline.get((row["actual_bytes"], row["repeat"]))
                        if b:
                            result.update(speedup_vs_disk=b/row["wall_seconds"], wall_reduction_pct=100*(1-row["wall_seconds"]/b))
                        for op, prefix in (("upload_blob", "upload"), ("download", "download"), ("head", "head"), ("range", "range"), ("purge", "purge")):
                            s = row["summary"][op]
                            result[prefix+"_p95_ms"] = s["p95_ms"]
                            if prefix in ("upload", "download"):
                                result[prefix+"_mib_s"] = row["actual_bytes"] / 1048576 / (s["mean_ms"]/1000)
                            if prefix == "upload":
                                result["upload_p50_ms"] = s["p50_ms"]
                    writer.writerow(result)
        print(f"Reports: {out}")
        return 0 if all(item["status"] == "passed" for item in results) else 1
    finally:
        remove(pg)
if __name__ == "__main__":
    raise SystemExit(main())

# CI runner cache baseline and concurrency methodology

Phase 4: [run 46305039613](https://github.com/sergii/testbench/actions/runs/46305039613), [artifact](https://github.com/sergii/testbench/actions/runs/46305039613/artifacts/15326988443), 2026-11-29 UTC. PR head f26ced15eac17c0b4978d807490053706aa063e9; checkout bf35d8c7caca15b1cb1ea95ead771327657fa95d. Linux 7.0.0-1018-aws x86_64, Rust 1.85.1, Docker 28.0.4, Buildx 0.39.1.

| Workload | Cold median (s) | Warm median (s) | Median paired speedup |
|---|---:|---:|---:|
| Rust unchanged build | 0.498250 | 0.011335 | 43.0224x |
| Docker unchanged build | 0.427334 | 0.093716 | 4.5635x |

All five pairs validated. Docker first cold sample was 5.315617 s; subsequent cold samples 0.401024–0.459856 s. Rust binary SHA256 and mtime were unchanged within each pair. Docker image ID and cached build step were verified. Paired speedup is the median of individual ratios, not the ratio of medians. This is unchanged-source cache reuse inside one job, not a cross-job persistent-cache or production-build measurement.

## Phase 5: fixed-work CPU concurrency

One Linux machine, eight synthetic jobs per batch, each performing eight identical PBKDF2 work units sequentially. Compare 1, 2, 4 and 8 concurrent worker processes; total work is identical for every batch. Three repetitions per concurrency with alternating sweep direction, plus one unmeasured warm-up unit. Record makespan, throughput, worker service latency, submit-to-result latency, checksum validation, and CPU affinity/cgroup metadata. Pool startup and queue overhead are included in batch makespan. Throughput speedup is relative to the median single-worker batch. No independent runner service or network is involved; this is a CPU-contention proxy, not real GitHub job scheduling, memory-heavy Rails or Docker parallelism.

On a trusted dedicated Linux machine, from the same checkout:

```sh
python3 benchmarks/ci_runner/concurrency.py --provider home --output /tmp/runner-concurrency.json
```

Use the same parameters on all providers. For selecting an actual runner count, follow up with isolated Rails/PostgreSQL and Rust jobs, memory pressure and service-latency objectives. Do not assume eight processes means eight full-size runners. No self-hosted runner registration in this public repository; Blacksmith dispatch is opt-in only.

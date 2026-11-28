# Benchmark engine v1

Run setup outside the measured workload. The runner invokes the existing bin/test profiles without changing PostgreSQL or Rails settings.

```sh
bin/setup
bin/benchmark run --profile baseline --workload fast --warmup 1 --runs 5
bin/benchmark run --profile baseline --workload selenium --warmup 1 --runs 5
bin/benchmark run --profile baseline --workload gherkin --warmup 1 --runs 5
bin/benchmark run --profile baseline --workload all --warmup 1 --runs 5
bin/benchmark compare benchmarks/results/BASELINE/result.json benchmarks/results/CANDIDATE/result.json
```

The profile is a label, not a configuration switch. Each run launches a fresh RSpec process through bin/test; measured wall time includes bin/test and Bundler preflight, Rails boot, examples, browser work and report writing. Warmups use separate processes and are excluded from statistics. A single seed and selected workload are used across all runs. A failed, pending, empty, timed-out or inconsistent example count invalidates the comparison. The runner stops on first invalid sample. Do not run multiple benchmarks against the same database simultaneously.

Each directory includes result.json, samples.csv, and individual RSpec JSON/logs for warmups and measured runs. Statistics include median, min, max, mean, population standard deviation and interpolated p95 (low sample counts are not reliable tail estimates). Child CPU time is limited to OS-reported reaped child processes, not complete Docker/browser CPU. No SQL timing, allocation, factory timing or peak RSS instrumentation in v1. Collect those separately later.

Metadata includes Git revision/dirty flag, test fingerprint, schema and dependency hashes, OS/CPU/memory, runtime flags, Docker resources, image identity, PostgreSQL storage and selected settings, and best-effort browser version. Missing metadata is null. Browser driver version and full container CPU/RAM usage require separate instrumentation. The test fingerprint includes the entire spec tree and .rspec; changes require a new baseline. Compare requires matching workload, seed, repetition count, warmup count, fingerprint and example count; environment differences are reported, not automatically attributed to the chosen optimization. Keep a clean checkout for reproducible comparisons.

CI smoke tests the runner on the unit profile, but CI numbers are not local baseline measurements. No synthetic 1,000/10,000-example scale workload or parallel runner is implemented in this phase. Results are gitignored.

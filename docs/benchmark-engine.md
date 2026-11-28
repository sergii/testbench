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

CI smoke tests the runner on the unit profile, but CI numbers are not local baseline measurements. Synthetic scale workloads are implemented separately from the correctness suite. Parallel execution remains a later phase. Results are gitignored.

## Synthetic workload scale

Use --examples 1..10000 (default 100) with synthetic-unit, synthetic-db, synthetic-factories or synthetic-requests. These are real individually registered RSpec examples, not one large loop inside a single example. They are outside spec/ and excluded from ordinary bin/test. The DB-backed workloads keep ordinary transactional fixtures and create fresh records per example. Factories create a membership plus company, contacts, deals, activities and tasks; requests include actual authentication and controller rendering. The pure Ruby workload does not load Rails. Examples use a fixed seed, deterministic case indexes and existing CRM behavior. They are throughput probes, not additional unique business coverage.

```sh
bin/benchmark run --profile baseline --workload synthetic-db --examples 1000 --runs 5 --warmup 1
bin/benchmark run --profile baseline --workload synthetic-factories --examples 10000 --runs 3 --warmup 1 --timeout 1800
TESTBENCH_EXAMPLES=100 bin/test synthetic-requests
```

The result validates the requested count and hashes the sorted RSpec example identities, rejecting inconsistent runs and comparisons with different scales. CI runs 100 examples per synthetic workload as smoke and repeated unmodified PostgreSQL baselines at limited sizes. CI results are runner-specific, not the user's workstation baseline. Do not multiply a timing by ten to infer larger scales. Real 10,000-example runs are opt-in and not yet verified in CI. Synthetic browser scaling is deferred; existing Selenium and Turnip profiles are unchanged.

Use [the storage experiment](storage-experiment.md) for controlled disk/tmpfs comparisons. The `--run-id` option provides a unique result directory name and refuses to overwrite an existing directory.

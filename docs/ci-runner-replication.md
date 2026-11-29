# CI runner replication (Phase 7)

Five separately scheduled standard GitHub-hosted Linux x64 jobs, each with a fresh checkout and its own database, run the same Phase 1–5 probes in fixed order. Five independent job allocations do not guarantee five physically distinct hosts. The sixth job validates and aggregates the artifacts.

Each replica runs hardware/runtime (5 samples), builds (3 samples), paired cache (5 pairs), concurrency (3 sweeps), Rails fast and 1,000-example PostgreSQL (1 warm-up and 3 measured samples each). Setup time is separate. No paid provider or self-hosted label can be selected by this workflow.

The summary requires all five replicas, equal source revision and probe parameters, matching successful Rails workload fingerprints and counts, and finite positive metrics. It reports the median, range, sample standard deviation and coefficient of variation of the five within-job medians (not pooled iterations). Full environment metadata is preserved. Runtime and host differences are observations, not controlled causal effects. Five allocations are a preliminary variability sample, not a tail-latency guarantee. Probes run in the same order, so Docker and filesystem state can carry across probes within an allocation; do not pool these with earlier standalone results.

Artifacts are retained for 14 days. Preserve a concise result table and source links in repository documentation after CI completes. Blacksmith comparison is a separate opt-in decision; no paid jobs or infrastructure purchases are authorized by this experiment. Use the same workloads and exact source revision for future comparisons and verify toolchain/image compatibility. No claim of cost savings until actual duration and billing evidence are available.

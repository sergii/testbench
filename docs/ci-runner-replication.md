# CI runner replication (Phase 7)

Five separately scheduled standard GitHub-hosted Linux x64 jobs, each with a fresh checkout and its own database, run the same Phase 1–5 probes in fixed order. Five independent job allocations do not guarantee five physically distinct hosts. The sixth job validates and aggregates the artifacts.

Each replica runs hardware/runtime (5 samples), builds (3 samples), paired cache (5 pairs), concurrency (3 sweeps), Rails fast and 1,000-example PostgreSQL (1 warm-up and 3 measured samples each). Setup time is separate. PR events always select GitHub-hosted. Manual dispatch may select Blacksmith after billing approval; no self-hosted label is supported.

The summary requires all five replicas, equal source revision and probe parameters, matching successful Rails workload fingerprints and counts, and finite positive metrics. It reports the median, range, sample standard deviation and coefficient of variation of the five within-job medians (not pooled iterations). Full environment metadata is preserved. Runtime and host differences are observations, not controlled causal effects. Five allocations are a preliminary variability sample, not a tail-latency guarantee. Probes run in the same order, so Docker and filesystem state can carry across probes within an allocation; do not pool these with earlier standalone results.

Artifacts are retained for 14 days. Preserve a concise result table and source links in repository documentation after CI completes. Blacksmith comparison is an explicit manual dispatch decision; no paid jobs or infrastructure purchases have been made. Compare GitHub and Blacksmith manual runs of the exact same commit after the workflow is available on the default branch. Use the same workloads and exact source revision for future comparisons and verify toolchain/image compatibility. No claim of cost savings until actual duration and billing evidence are available.

## Initial replication evidence (2026-11-29 UTC)

[Run 46306961424](https://github.com/sergii/testbench/actions/runs/46306961424), checkout 395dae888e1150a6f513a34333218085ae79d6bd. All five replicate jobs passed and uploaded artifacts. Aggregation failed on an absent optional Rails fast examples field; the fix normalizes missing examples to null only for fast and still requires 1000 for synthetic-db. Regression tests cover missing examples, wrong scale and mismatched fingerprints. The table below is manually transcribed from the five job logs, preliminary until the corrected aggregator passes.

| Replica | CPU | Single CPU (s) | Ruby (s) | Rust cold (s) | Rails fast (s) | PostgreSQL (s) |
|---:|---|---:|---:|---:|---:|---:|
| 1 | Xeon 6975P-C | 0.050576 | 0.088098 | 0.477222 | 6.637836 | 9.444434 |
| 2 | EPYC 7763 | 0.072181 | 0.157959 | 0.696983 | 8.516493 | 11.827172 |
| 3 | EPYC 7763 | 0.072516 | 0.163119 | 0.728952 | 8.881765 | 12.233170 |
| 4 | EPYC 9V74 | 0.054157 | 0.120086 | 0.578847 | 6.908721 | 9.455204 |
| 5 | Xeon 6975P-C | 0.049633 | 0.087938 | 0.471646 | 6.388938 | 9.079074 |
| Median | Mixed | 0.054157 | 0.120086 | 0.578847 | 6.908721 | 9.455204 |

Three CPU model strings across five allocations. Slowest/fastest observed Rails fast median ratio about 1.39x; PostgreSQL about 1.35x; Ruby about 1.85x. CPU model is correlated with workload performance, not a controlled causal attribution. No Blacksmith data yet.

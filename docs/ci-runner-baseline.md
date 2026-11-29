# CI runner benchmark: first GitHub baseline

Source: [run 46302260814](https://github.com/sergii/testbench/actions/runs/46302260814), [artifact 15326342707](https://github.com/sergii/testbench/actions/runs/46302260814/artifacts/15326342707), 2026-11-29 UTC. PR #36. The artifact records checkout revision `acd9fc4e5f0dcb48975d62dd537d9a4c52ed5ce2` (PR merge checkout); PR head at the time was `2f730df2dd579399cb855828c63d8964efb6cfb8`.

AMD EPYC 7763, x86_64, 4 logical/affinity CPUs, MemTotal 16367500 kB, Linux 7.0.0-1020-azure, Ruby 4.0.10, Node 22.23.5, Python 3.12.16. Five measured iterations, one warm-up, four workers.

| Workload | Median seconds | Min | Max |
|---|---:|---:|---:|
| PBKDF2 single | 0.072925 | 0.072768 | 0.079267 |
| PBKDF2 parallel (4 units) | 0.128742 | 0.127166 | 0.131906 |
| Ruby process | 0.157855 | 0.156435 | 0.159535 |
| Node process | 0.038365 | 0.037712 | 0.039583 |
| 64 MiB disk write/fsync/read | 0.144207 | 0.039968 | 0.187209 |

Parallel throughput speedup vs four sequential units: approximately 2.27x. Log span 10.53 seconds, not a billing measurement. Disk range is wide; no cold-read or SSD throughput claim. This is one hosted VM, not a provider-wide estimate.

Phase 2 uses the repository's existing benchmark engine and synthetic-db/fast workloads. Compare the same exact checkout and settings across providers. No paid run or self-hosted registration was performed.

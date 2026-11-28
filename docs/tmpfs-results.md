# PostgreSQL tmpfs: first measured result

Source: [storage experiment run 46094650319](https://github.com/sergii/testbench/actions/runs/46094650319), commit c09a763e2d5447db55793fdd24f29c47a5fe747c. Both workflows passed; 253 functional/runner examples passed in baseline CI. All three durability settings remained on.

| Workload | Pair | Disk median (s) | tmpfs median (s) | Time reduction |
|---|---:|---:|---:|---:|
| Synthetic DB 1000 | 1 | 9.260050 | 9.259454 | +0.0064% |
| Synthetic DB 1000 | 2 | 9.096364 | 9.440607 | -3.7844% |
| Synthetic factories 100 | 1 | 4.318984 | 4.419878 | -2.3361% |
| Synthetic factories 100 | 2 | 4.380148 | 4.358953 | +0.4839% |

No reproducible improvement was observed on this runner for these workloads. This does not establish equivalence for commit-heavy, larger or macOS workloads. Do not enable tmpfs by default. See raw artifacts for full samples.

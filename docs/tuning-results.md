# First tuning results

[CI 46094783238](https://github.com/sergii/testbench/actions/runs/46094783238), 1000 synthetic DB examples, paired ABBA.

| Setting | Pair 1 reduction | Pair 2 reduction |
|---|---:|---:|
| fsync off | 0.22% | 1.56% |
| synchronous_commit off | -1.12% | 1.58% |
| full_page_writes off | 2.03% | 0.006% |
| shared_buffers 256MB | rejected | rejected |

No convincing improvement from durability reductions. Retain defaults. The shared_buffers comparator rejected the automatic WAL buffer change; a corrected experiment is required. No commit-heavy workload measured yet.

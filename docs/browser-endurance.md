# Persistent worker endurance

Run `bin/setup` then `bin/benchmark-browser-scale 100 1000` on Linux. The isolated bundle pins merged Specdrive 0eb37b14a6951acdbd5fb6aaa86f3a33e89844a5. Reuse explicitly on, jsdom31 real clock, Importmap assets, cache/prefetch disabled. Same existing RSpec CRM workload, real PostgreSQL. No changed application assertions.

Each scale runs once in a fresh Ruby process, with one persistent Node process across all examples. This is an endurance gate, not repeated comparative timing. Require all examples passed, exact driver/ID evidence, one Node PID, and an empty database before and after. Every 25th completed example plus first/last records Node and Ruby /proc VmRSS and VmHWM before Capybara reset. Report peak RSS and first/last-quarter medians; these are process memory measurements, not total host memory or proof of a memory leak. No forced GC. Sample overhead included. Raw reports retained even on failure.

PR CI runs 100 and 1000. After that succeeds, manually dispatch 10000 (or run `bin/benchmark-browser-scale 1000 10000`). Each sample is bounded to two hours, workflow to three hours. No claim of 10000 success until measured. Do not multiply the 100-case timing to claim a measured large-scale result. Longer multi-arm speed comparisons require separate repeat budgets.

## Verified results

[CI 46101047369](https://github.com/sergii/testbench/actions/runs/46101047369), 6acb862. All tests passed, one PID per run, database clean.

| Cases | Wall seconds | Cases/s | Node peak KiB | Ruby peak KiB |
|---:|---:|---:|---:|---:|
| 100 | 32.059975513 | 3.1192 | 335836 | 165276 |
| 1000 | 278.534182607 | 3.5902 | 605548 | 171692 |

1000-case first/last-quarter Node median RSS 495246/521532 KiB. Single sample per scale, no proof of leak absence. 10000 not run.

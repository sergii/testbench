# First CI baseline

Source: [GitHub Actions run 46094159954](https://github.com/sergii/testbench/actions/runs/46094159954), commit cb91162ac807075fa9bff6d53053f04e3496a825. All 249 functional/runner tests passed. PostgreSQL default settings, persistent Docker volume, one RSpec process per run. These are CI-specific measurements, not local macOS measurements.

| Workload | Examples | Warmup (s) | Measured 1 (s) | Measured 2 (s) | Measured 3 (s) | Median (s) |
|---|---:|---:|---:|---:|---:|---:|
| Functional fast | 223 | 7.597 | 7.618 | 7.760 | 7.455 | 7.618 |
| Synthetic DB | 1000 | 11.308 | 11.370 | 10.910 | 10.706 | 10.910 |
| Synthetic factories | 100 | 5.204 | 5.165 | 5.304 | 5.245 | 5.245 |

Four one-run synthetic smoke workloads of 100 examples passed (unit 0.563 s, DB 3.458 s, factories 5.346 s, requests 6.250 s). Raw results are available from the benchmark-smoke artifact on the linked run. The table reports wall time inclusive of boot and reporting; the displayed values are rounded. Do not compare these numbers directly with a different machine, test fingerprint, or runner. The storage experiment produces its own paired disk control.

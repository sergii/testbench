# CI runner concurrency baseline and economics

Source: [run 46305308331](https://github.com/sergii/testbench/actions/runs/46305308331), [artifact 15326794281](https://github.com/sergii/testbench/actions/runs/46305308331/artifacts/15326794281), 2026-11-29 UTC. PR head 8c9c32150bebc7b38a18cfb6b0543a6c24fd3d39.

| Processes | Median batch s | Jobs/s | Median service s | Median submit-to-result s | Speedup |
|---:|---:|---:|---:|---:|---:|
| 1 | 3.205151 | 2.495982 | 0.399213 | 1.803319 | 1.000000 |
| 2 | 1.619707 | 4.939166 | 0.400868 | 1.008818 | 1.978847 |
| 4 | 1.344157 | 5.951687 | 0.669146 | 1.002914 | 2.384507 |
| 8 | 1.371627 | 5.832489 | 1.283015 | 1.290415 | 2.336751 |

Three batches per level, eight jobs per batch, eight PBKDF2 units per job. Two processes nearly double throughput while preserving service latency; four maximize measured throughput; eight are slower than four. These are CPU processes, not independent Actions runners. Do not extrapolate the measured speedups to real Rails jobs.

## Phase 6: cost model

The calculator separates workflow arrivals, job count, job duration, monthly free credits, billing rounding, fixed compute charges, and capacity. It uses **scenario inputs**, not a billing export. Default rate assumptions from the November 29 discussion: GitHub private Linux $0.006/min and $12 available credit; Blacksmith 2 CPU $0.004/min, 4 CPU $0.008/min and $12 available credit; Hetzner CX43 EUR 16.49/month (availability not guaranteed), UpCloud EUR 28/month. EUR/USD 1.15, USD/UAH 43, electricity UAH 4.32/kWh are illustrative. Verify live plans, exchange rates, credits, billing increments, taxes and cache/storage fees before purchase. GitHub public standard Linux compute assumed free. Separate credits are not additive across Blacksmith configurations; each row is a counterfactual.

For every provider, duration multiplier and effective parallel job slots are configurable. Capacity is a simplified working-window fluid model: available slot minutes = working hours * 60 * slots. Completed jobs cannot exceed capacity; cost per 1000 completed jobs is based on that estimate. No automatic overflow/fallback or queue simulation. A full queue drains only if additional time is allowed. No real speed ratios are assumed between providers. Home electricity uses average watts and powered hours; excludes hardware purchase, UPS, idle outside the configured schedule, replacement and admin costs. Fixed VPS costs assume a whole-month server, no autoscaling. Managed costs assume each job is billed individually with a configurable increment, not workflow wall time.

Example:

```sh
python3 benchmarks/ci_runner/economics.py --days 22 --hours 10 --interval 10 --jobs 5 --job-minutes 3
python3 benchmarks/ci_runner/economics.py --days 22 --hours 10 --interval 600 --jobs 1 --job-minutes 5
python3 benchmarks/ci_runner/economics.py --config benchmarks/ci_runner/providers.json --output /tmp/economics.json
python3 -m unittest discover -s benchmarks/ci_runner -p 'test_economics.py'
```

Sources for tariff verification: https://docs.github.com/en/billing/concepts/product-billing/github-actions ; https://www.blacksmith.sh/pricing ; https://www.hetzner.com/cloud/ ; https://upcloud.com/pricing/ . Model does not retrieve these pages automatically.

Next decision gate: obtain independent hosted samples and real local/cloud samples with the same revision; measure cross-job cache transfer and real isolated concurrent Rails jobs. Do not buy hardware based on synthetic CPU throughput alone.

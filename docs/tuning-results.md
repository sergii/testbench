# PostgreSQL tuning results

[Initial CI](https://github.com/sergii/testbench/actions/runs/46094783238) and [corrected CI](https://github.com/sergii/testbench/actions/runs/46095549733), 1000 transactional DB examples.

| Setting | Initial pair 1 / 2 | Corrected pair 1 / 2 |
|---|---:|---:|
| fsync off | +0.22% / +1.56% | -0.23% / +0.43% |
| synchronous_commit off | -1.12% / +1.58% | -0.40% / -0.19% |
| full_page_writes off | +2.03% / +0.006% | +1.95% / +0.63% |
| shared_buffers 256MB | rejected / rejected | -0.66% / +1.09% |

All corrected jobs passed. The shared_buffers arm includes the automatic 4-to-8 MiB WAL buffer change. No convincing improvement; keep standard settings. Commit-heavy workloads remain unmeasured.

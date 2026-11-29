# CI runner Rails baseline and build probe methodology

Rails baseline: [run 46302447799](https://github.com/sergii/testbench/actions/runs/46302447799), [artifact 15326940347](https://github.com/sergii/testbench/actions/runs/46302447799/artifacts/15326940347), 2026-11-29. PR head: 18eafc1ea23b48ca18763ceac05e8d4a1e934131. All measured samples valid.

| Workload | Warm-up | Median seconds | Min | Max |
|---|---:|---:|---:|---:|
| Rails fast | 8.720 | 8.839951 | 8.739480 | 8.941611 |
| PostgreSQL synthetic-db (1000 examples) | 12.415 | 12.436332 | 12.394261 | 12.516471 |

Three measured samples each. Whole job log span approximately 134.73 seconds, not a billing measurement. Setup, dependency installation, test preparation and artifact handling are separate from measured workload medians. One hosted machine only.

## Build probes (Phase 3)

On a trusted Linux checkout, install Python 3, Docker with BuildKit, rustup and Rust 1.85.1. Run:

```sh
rustup toolchain install 1.85.1 --profile minimal
python3 benchmarks/ci_runner/builds.py --provider home --runs 3 --workers 4 --output /tmp/runner-builds.json
```

Rust uses a fixed synthetic std-only 96-module crate, release mode, a fresh target directory per sample and four Cargo jobs. Toolchain installation is excluded. Docker uses a deterministic 64 MiB payload and a scratch image, no pulls, no network and no layer cache reuse. This measures build context transfer, layer creation and local export, not a production Rails image or registry bandwidth. Docker daemon-level content deduplication may still occur. The script removes only its unique image tags; it never prunes shared caches. Run on disposable or dedicated hardware; residual BuildKit cache can remain. Real Onecable dependency compilation and application image builds are subsequent workloads, not covered by this probe.

Use the same toolchain, architecture, revision, parameters and Docker builder configuration on all providers; do not equate an offline synthetic probe with an end-to-end CI cost. Public PRs use GitHub-hosted runners; Blacksmith remains opt-in by manual dispatch, and home/cloud runs should be local or privately orchestrated.

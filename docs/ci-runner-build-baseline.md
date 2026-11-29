# CI runner build baseline and cache experiment

Phase 3 source: [GitHub Actions run 46303519864](https://github.com/sergii/testbench/actions/runs/46303519864), 2026-11-29. PR head 106f9e0829ec1e9712045b0a400aebb17ff028aa. Checkout revision b28563d0782bd166b420f95d74a084a3d6d01ba9.

| Workload | Run 1 (s) | Run 2 (s) | Run 3 (s) | Median (s) |
|---|---:|---:|---:|---:|
| Rust cold release | 0.666738 | 0.640249 | 0.636492 | 0.640249 |
| Docker no-cache COPY | 0.601979 | 0.312141 | 0.292427 | 0.312141 |

Rust 1.85.1, Docker 28.0.4, Buildx 0.39.1. Rust output 854745237269141612. Whole job log span 17.41 seconds. One hosted machine; no provider-wide or production build claims.

## Phase 4: paired cache probes

Each repetition creates a fresh Rust target and unique Docker context. The Rust warm build reuses the same target with unchanged source. A checksum, binary mtime and executable output check guard against unexpected rebuilds. Docker cold builds explicitly disable layer-cache reuse; the immediately following warm build allows it. Unique labels isolate pairs; image IDs must match and the warm build must report a cached step.

Run on a dedicated trusted Linux checkout with Python 3, Rust 1.85.1 and Docker BuildKit:

```sh
python3 benchmarks/ci_runner/cache.py --provider home --workers 4 --runs 5 --output /tmp/runner-cache.json
```

Compare paired samples, not unrelated cold and warm jobs. This measures unchanged builds within a job, not incremental source changes or cache persistence across jobs. Docker content deduplication may occur; no global cache purge is performed. No claim about Bundler, npm, external cache download or paid provider cache pricing. A separate cross-job experiment will measure restore/upload overhead and actual persistence. Local Docker cache can remain after the experiment. Public PRs use only GitHub-hosted runners.

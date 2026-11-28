# Persistent Specdrive worker experiment

Phase 14b is conditional on full compatibility. The runner first executes the original 15 RSpec and 11 Turnip examples with Selenium, Specdrive process-per-example and persistent Specdrive. It compares exact example IDs, and aborts before measured scaling if any suite fails. No assertion weakening or fallback.

Both measured arms use the pinned Specdrive commit, same browser bundle, jsdom31, Node, Importmap bundle, real clock, checkpoint settling and disabled prefetch/cache. Only the worker reuse flag differs. Per-example evidence records the public Session#worker_pid; reuse off must produce a distinct PID per example, reuse on must retain exactly one PID in each RSpec process. Each arm retains full RSpec reports and logs. PID reuse by the OS can cause a false rejection in the off arm; this is conservative, not a speedup claim.

```sh
bin/benchmark-browser --reuse selenium 3
bin/benchmark-browser --reuse gherkin 3
bin/benchmark-browser --reuse synthetic-browser 3 100
bin/benchmark-browser --reuse synthetic-browser 3 1000
bin/benchmark-browser --reuse synthetic-browser 3 10000
```

The synthetic scenario uses authenticated Turbo company creation, JS readiness, persisted record assertion, empty tenant graph and explicit logout. It is not equivalent to the full original suite. Run 100 in PR CI; larger counts are opt-in via workflow dispatch once available on the default branch or locally. The 10000 arm may exceed runner timeout; no extrapolation. Each measured sample starts a fresh Ruby process, with reuse only across examples inside that process. One warmup plus three measured runs per ABBA block. No recording, no browser screenshots, no parallel execution, no default changes.

This is a prepared experiment, not a confirmed compatibility or performance result.

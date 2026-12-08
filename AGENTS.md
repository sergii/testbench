# TestBench contributor instructions

## CI and test execution

- Follow [CI execution policy](docs/ci-execution-policy.md).
- Fail fast in ordinary correctness CI: static checks first, pure Ruby unit tests next, database/functional checks after, browser acceptance last among correctness tests, expensive performance benchmarks only after successful correctness.
- Enforce stage dependencies with GitHub Actions `needs`. YAML order, job names and matrix fail-fast alone do not create a global gate.
- Use `--fail-fast` for ordinary RSpec correctness checks; retain JSON evidence, cleanup and dependency-lock verification on failure. Do not add global RSpec fail-fast defaults that alter benchmark or compatibility research semantics.
- Do not trigger long-running research experiments on every push or pull request. Keep them explicitly dispatched with pinned inputs; run the normal CI gate first. The documented exact benchmark label on a same-repository PR is an explicit opt-in event, never a push subscription. Diagnostic engine matrices may intentionally collect all failures, without declaring a failed or not-evaluated profile successful.
- Keep the aggregate CI gate fail-closed. A required job that fails, skips or is cancelled must not become a green gate.
- Preserve actual checks, test assertions, evidence and benchmark methodology when changing execution order. Do not remove a check merely to accelerate CI.
- Add or update the CI policy regression tests when changing the job graph. Verify actual GitHub Actions results before merging.
- Write code comments in English.

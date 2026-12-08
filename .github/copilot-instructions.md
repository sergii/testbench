# GitHub Copilot instructions

Read [AGENTS.md](../AGENTS.md) and [CI execution policy](../docs/ci-execution-policy.md) before editing CI, tests or benchmark workflows.

- Static analysis and fast tests first; progressively more expensive tests next; slow benchmarks last.
- Use explicit `needs` dependencies, fail-fast correctness commands and a fail-closed final CI gate. Do not start expensive stages after an earlier required failure.
- Do not make independent diagnostic browser matrices cancel all candidates at the first failure. Preserve measured evidence, and never disguise a failed or unsupported capability as a pass.
- Keep research benchmarks opt-in and separate from the required correctness pipeline. Preserve the explicit label-only exception and its normal-CI preflight. Do not change measured workloads or sample counts to obtain green CI.
- Verify workflow syntax and CI policy regression tests. Preserve cleanup, artifacts, dependency locks and deterministic seeds. Do not weaken assertions or branch checks.

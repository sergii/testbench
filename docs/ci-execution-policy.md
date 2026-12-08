# CI execution policy: fast feedback, then expensive evidence

The ordinary CI workflow is the single ordered entry point for pull requests, pushes to main and manual full verification. The numbered assurance workflows remain reusable and individually dispatchable for diagnosis. Their domain IDs are classification, not execution order.

| Stage | Required checks | Gate |
| --- | --- | --- |
| 01 | Actionlint, Ruby/shell/Python/Node syntax, CLI help and reporting regression tests | First |
| 02 | Requirements inventory and documentation links | Static checks |
| 03 | Frozen dependency availability | Stage 02 |
| 04 | Pure Ruby unit specs | Dependencies |
| 05 | Zeitwerk and repeated setup/seed isolation | Unit specs |
| 06a | Non-JavaScript RSpec | Stage 05 |
| 06b | Executable Gherkin | Non-JavaScript RSpec |
| 06c | Browser acceptance (Selenium) | Gherkin |
| 07 | Existing baseline benchmark | All functional verification |
| Final | CI gate | All mandatory stages must report success |

The initial ordering is based on test cost and observed software verification timings (non-JavaScript ~8 seconds, Gherkin ~21 seconds, Selenium ~25 seconds in [run 47956223090](https://github.com/sergii/testbench/actions/runs/47956223090)); re-evaluate from representative timings rather than alphabetic order. Lightweight checks in the same tier may run in parallel. Unit specs are also included in the historic non-JavaScript report to preserve that suite's scope.

Required RSpec correctness commands use `--fail-fast`. The original baseline benchmark commands, workload sizes, warmups, samples, lock checks, artifacts and cleanup remain unchanged, and run only after verification. Operational assurance remains explicitly not applicable without a deployed target and is excluded from the mandatory aggregate gate.

Independent research experiments are manually dispatched rather than triggered automatically by path changes. Run them after normal CI passes on the tested revision. Their existing job bodies, matrix behavior and inputs remain intact. Manual diagnostics may deliberately collect every browser's result, including known failures and not-evaluated checks; they are not release or merge gates. A new workflow available only on a research branch may require its definition on the default branch before GitHub permits manual dispatch.

The final `CI gate` checks each mandatory job result, including skipped/cancelled results. Configure required checks for the new stable gate only after confirming branch protection and the first successful run. This PR does not modify repository protection or rulesets; old required check names may require migration by an administrator. The static gate uses pinned checksum-verified Actionlint; its shellcheck/pyflakes integrations are disabled because the separate language syntax checks cover the existing scope, not full semantic/style linting. No RuboCop dependency is currently configured.

Regression tests enforce the required DAG, fail-fast RSpec invocations and research trigger separation. See [contributor instructions](../AGENTS.md).

### Explicit PR opt-in for parallel research

The parallel browser benchmark additionally accepts the exact PR label `benchmark:browser-parallel` on the `labeled` event from a same-repository PR. Adding the label is an explicit launch request, not a standing subscription: ordinary pushes, PR opens and subsequent commits do not trigger the experiment. The manual dispatch route remains available. Both routes call the complete normal CI workflow as a preflight on the tested revision; the scaling job requires its success. The research run has its own concurrency group and is not a required correctness check. Unrelated labels skip the preflight and scaling jobs. The regression test narrowly permits this explicit event and verifies the gate; no other research workflows receive automatic triggers. Remove and re-add the label to request another run.

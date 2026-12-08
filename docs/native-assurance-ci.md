# Native Continuous Software Assurance - TestBench preview

This draft PR applies the Pet Store native CI convention (merged PR #5,
commit c38435759732b2ce6d312f20f4fb894bc9534a0b). There is no external
engine, CLI, reusable CSA workflow or package. Tool-specific reporting
helpers are ordinary local Python scripts using only the standard library.

| Domain | Configured scope |
| --- | --- |
| 01 Requirements | Feature inventory only (partial) |
| 02 Architecture | Zeitwerk namespace consistency |
| 03 Code | Ruby and developer shell syntax, CLI help, reporting tests |
| 04 Software Verification | Turnip, Selenium RSpec, non-JavaScript RSpec |
| 05 Supply Chain | Locked dependency availability (partial) |
| 06 Delivery | Repeat setup, development seeds and test DB isolation |
| 07 Operational | Skipped: no deployed target |
| 08 Documentation | Relative Markdown links (partial) |

Missing controls are not represented as successful placeholder jobs.
PV, QV and VV checks require a separately agreed scope; benchmark
experiments are not product-level quality budgets. No new SAST, mutation,
coverage, production build, SBOM or deployment requirements are imposed
by this preview. The initial native pilot and the original Baseline CI both passed on
cbad99ffdeed5abc2b04158f0777aba4094499e5. This consolidation moves the
original developer script checks to CA, repeat setup and seed isolation
to DA, test suites to SV, and dependency lock checks to SA. All four
domains retain the original pull_request and push-to-main triggers.
The existing ci.yml path now hosts Baseline Benchmark only, preserving
all benchmark command lines, workload sizes, warmups, repeats, timeouts,
artifact names, lock check, schema upload, and database cleanup. Its two
setup calls remain intact, but correctness tests are no longer run in
the same process environment before benchmark measurements. Do not
interpret timing differences against the old baseline as a speedup;
the execution context changed. The other benchmark workflows are
unchanged. Native CI runs must validate the consolidation before merge.

Native GitHub Job Summaries consume actual RSpec JSON, failure annotations
identify the example location, and artifacts use numbered names with
14-day retention. Existing commands and exit codes remain authoritative.
Each DB-dependent check has its own ephemeral GitHub-hosted runner and
Compose cleanup. No local databases are removed by these workflows.
This pilot is not a production-release policy. Branch protection is not
changed. The earlier CSA engine experiment in PR #27 is preserved separately.

## Ordered CI update (2026-12-08)

The original independent triggers described above are historical. The required checks now run through the fail-fast [CI execution policy](ci-execution-policy.md). Numbered domains retain reusable and manual entry points; the baseline benchmark is a final stage. Research workflows are manual-only. Existing assurance scope and evidence are unchanged; required status-check names need review before merging.

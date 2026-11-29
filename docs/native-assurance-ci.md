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
by this preview. The existing Baseline CI and all performance experiment
workflows remain unchanged while verifying equivalence. That intentionally
duplicates some test/setup work on PRs. After review, migrate the baseline
benchmark smoke and repeated PostgreSQL experiments without dropping
assertions, and keep main-branch regression coverage. Do not replace
baseline CI until the migration is validated.

Native GitHub Job Summaries consume actual RSpec JSON, failure annotations
identify the example location, and artifacts use numbered names with
14-day retention. Existing commands and exit codes remain authoritative.
Each DB-dependent check has its own ephemeral GitHub-hosted runner and
Compose cleanup. No local databases are removed by these workflows.
This pilot is not a production-release policy. Branch protection is not
changed. The earlier CSA engine experiment in PR #27 is preserved separately.

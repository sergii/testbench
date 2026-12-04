# CSA second reference application

This draft pilot invokes a public reusable workflow and the same CSA Core
at a pinned Pet Store commit. No Core implementation is copied here.

The profile runs seven isolated checks: specification inventory,
Zeitwerk, syntax, Turnip, Selenium, RSpec fast and locked dependencies.
The two inventory/availability checks are explicitly partial. This is
not a claim of full assurance; property testing, mutation testing,
security scanning, performance budgets, delivery, operational and
documentation controls are outside this pilot's scope.

The existing baseline CI and benchmark workflows remain unchanged.
The preview deliberately repeats selected tests to verify portability.
Each database-dependent check uses the existing bin/setup and bin/test
commands in an isolated GitHub-hosted runner with PostgreSQL Compose.
The cleanup trap removes only that ephemeral job's Compose volumes.
The core and workflow use the same exact commit pin:

`cff830fe8aa5fd8c3770ebf7132cf64e750267d8`

Artifacts: one evidence archive per check, unified JSON/HTML report, and
a separate scoped gate decision. Branch protection is not changed.
The gate only evaluates these configured checks, not every baseline
or benchmark result. The pilot is not a security trust boundary.

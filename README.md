# TestBench CRM

An open Rails test performance laboratory with a synthetic CRM domain. The baseline is intentionally conventional: Ruby 4.0.10, Rails 8.1.4.1, PostgreSQL 19.0, RSpec, FactoryBot, Capybara, ERB, Propshaft and Importmap. No SQLite or JavaScript bundler.

## Start locally

On macOS, bin/setup installs missing prerequisites (Homebrew, Ruby, Bundler, libpq, Docker Desktop, Chrome) as needed and prepares both databases. Apple and Docker first-run prompts may require manual approval. Linux requires preinstalled system prerequisites.

```sh
bin/setup
bin/dev
```

Open http://localhost:3000. Manage companies, contacts, deals, activities and follow-up tasks, tags and custom fields, and inspect the pipeline report. Sign in using the local development-only account `owner@example.test` / `testbench-demo-password`. The CRM has organization-scoped records and owner/member/viewer roles. This is a synthetic local lab, not a production-ready identity service.

## Tests

```sh
bin/test
bin/test fast
bin/test selenium
bin/test gherkin
```

Non-JavaScript system specs use RackTest. All JavaScript examples and Turnip Gherkin scenarios use the same Capybara Selenium headless Chrome driver. CI runs non-JavaScript, Selenium RSpec and Selenium Turnip separately. Missing Gherkin steps fail instead of being skipped.

Run specific browser workloads:

```sh
bin/test selenium --seed 12345
bin/test gherkin --seed 12345
bin/test spec/features/deal_pipeline.feature --format documentation
bin/test --help
```

Local and CI use the same Compose configuration, a dedicated PostgreSQL instance on port 55432 and a persistent named volume. No durability or memory tweaks.

## Baseline status

Initial application and correctness suite; Gemfile.lock and db/schema.rb are version controlled. Development demo data is never loaded into the test database. See [roadmap](docs/roadmap.md) and [methodology](docs/methodology.md). No benchmark speedups are claimed yet.

See [macOS setup and troubleshooting](docs/local-setup.md). The Chrome 158 compatibility reset is documented in [browser baseline](docs/browser-baseline.md).

See [Tags and custom fields](docs/classification.md) for data model and tenant constraints.

See [Audit and jobs](docs/audit-jobs.md) for transactional auditing and reminder job semantics.

See [Notes and attachments](docs/notes-attachments.md) for polymorphic associations and authenticated ActiveStorage downloads.

The account performance report uses independent SQL aggregate subqueries and LEFT JOINs to avoid inflated counts from join fan-out.

## Benchmarks

Run `bin/setup` first, then `bin/benchmark run --profile baseline --workload fast --warmup 1 --runs 5`. See [benchmark engine](docs/benchmark-engine.md) for result format and comparison rules.

Synthetic workloads: `bin/benchmark run --profile baseline --workload synthetic-db --examples 1000 --runs 5`. Four separate synthetic profiles support 1–10,000 examples without inflating the functional suite.

Compare default PostgreSQL disk storage with isolated tmpfs: `bin/benchmark-storage synthetic-db 1000 3`. See [storage experiment](docs/storage-experiment.md). The development database on port 55432 is preserved.

Single-setting tuning on disposable disk databases: `bin/benchmark-storage --setting fsync synthetic-db 1000 3`. See [tuning experiment](docs/tuning-experiment.md). Never apply reduced durability settings to production.

## Profiling

Use `bin/profile setup` then `bin/profile sql fast` or `bin/profile factory synthetic-factories 100`. Profiling runs use a separate bundle and are not headline benchmarks. See [TestProf profiling](docs/testprof.md).

Factory strategy experiment: `bin/benchmark-factories 1000 3`. See [factory strategies](docs/factory-strategies.md) and [first tmpfs results](docs/tmpfs-results.md).

Persisted setup experiment: `bin/benchmark-fixtures 1000 3`. See [fixtures experiment](docs/fixtures-experiment.md) and [TestProf findings](docs/testprof-findings.md).

TestProf recipe comparisons: `bin/benchmark-recipes 1000 3`. See [TestProf recipes](docs/testprof-recipes.md).

Ruby runtime experiment: `bin/benchmark-runtime synthetic-db 1000 3`. See [YJIT and GC measurements](docs/ruby-runtime.md).

Runtime tuning: `bin/benchmark-runtime-tuning heap_init fast 100 3`. See [GC, Bootsnap and jemalloc experiments](docs/runtime-tuning.md).

Parallel RSpec scaling: `bin/benchmark-parallel --workload synthetic-db --examples 1000 --runs 3`. See [parallel experiment](docs/parallel-experiment.md).

Compare full CRM browser workloads: `bin/benchmark-browser selenium 3` and `bin/benchmark-browser gherkin 3`. See [Specdrive comparison](docs/specdrive-comparison.md).

Worker reuse experiment (full compatibility gate first): `bin/benchmark-browser --reuse synthetic-browser 3 100`. See [worker reuse methodology](docs/specdrive-worker-reuse.md).

Three-engine comparison: `bin/benchmark-browser-matrix 100 3`. See [methodology](docs/browser-matrix.md) and [validated parallel/reuse results](docs/parallel-results.md).

Importmap cache A/B: `bin/benchmark-browser --importmap-cache synthetic-browser 3 100`. See [methodology](docs/importmap-cache.md).

Query prefetch A/B: `bin/benchmark-browser --query-prefetch synthetic-browser 3 100`. See [methodology](docs/query-prefetch.md).

Persistent worker endurance: `bin/benchmark-browser-scale 100 1000`. See [methodology and results](docs/browser-endurance.md).

Five-configuration CRM matrix: `bin/benchmark-browser-matrix 100 3 native-css`. See [native comparison](docs/native-crm-comparison.md).

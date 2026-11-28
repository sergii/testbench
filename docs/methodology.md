# Baseline methodology

Phase 00 is a functional baseline, not yet a performance result. Keep PostgreSQL server defaults, including durability, and use a persistent named volume. No TestProf, tmpfs, factory caching, or custom parallelism.

Before timed comparisons, commit the resolved Gemfile.lock and generated db/schema.rb, capture the image digest, and record Ruby, Rails, PostgreSQL, browser and OS versions, CPU, memory, Docker VM settings and Git SHA. Keep the same seed, database state, test selection, worker count, and browser options. Separate schema setup and warmup from timed execution. Record Ruby runtime flags and PostgreSQL settings rather than assuming them.

Compare a single changed factor against the baseline. Use repeated runs, median and dispersion. Record failures, query counts, SQL time and factory time where appropriate. Instrumentation may change the workload; run profiling separately from headline benchmarks.

Initial correctness smoke tests exercise validation, associations, JSONB containment, transactional rollback, HTTP requests, RackTest flows and real Selenium headless Chrome flows in RSpec and Turnip Gherkin. Keep RackTest, native Selenium RSpec and Selenium Turnip as separate workloads. Do not extrapolate them to 1,000 or 10,000 tests without an explicit reproducible workload.

The [benchmark engine](benchmark-engine.md) implements the first repeated wall-time and child CPU measurements. Profile labels alone do not change any database or runtime settings.

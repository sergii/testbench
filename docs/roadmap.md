# Roadmap

- Phase 00: Plain CRM Rails app, PostgreSQL persistent Docker volume, RSpec, FactoryBot, Capybara, Selenium headless Chrome, Turnip Gherkin, ERB, Propshaft and Importmap. Establish a repeatable benchmark workload before claiming speedups.
- Phase 01: PostgreSQL tmpfs, same version and default durability.
- Phase 02: PostgreSQL tuning on persistent storage, one setting at a time.
- Phase 03: Combine tmpfs and tuning.
- Phase 04: TestProf instrumentation (separate profiling runs).
- Phase 05: FactoryBot association and persistence optimizations.
- Phase 06: Fixtures versus factories.
- Phase 07: Test isolation and cleaning strategies.
- Phase 08: Ruby runtime, YJIT and allocations.
- Phase 09: Parallel workers.
- Phase 10: Browser drivers and SpecDrive.
- Phase 11: Combined optimization.

SQLite is intentionally excluded. Preserve PostgreSQL-specific behavior and correctness.

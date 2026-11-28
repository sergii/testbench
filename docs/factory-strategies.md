# FactoryBot strategy experiment

A read-only graph workload uses four factories (organization, company, deal, task), the same example IDs, and the same six assertions across create, build and build_stubbed. The test does not call valid?, reload, query associations, assert IDs, or exercise database constraints. This is a synthetic controlled hypothesis, not a result derived from TestProf reports. Existing functional tests and persisted synthetic-factories workload remain unchanged.

```sh
bin/setup
bin/benchmark-factories 1000 3
bin/benchmark run --profile factory-build --workload synthetic-factory-strategies --factory-strategy build --examples 1000 --runs 5
```

Two ABBA comparisons use the default persistent PostgreSQL database and normal Gemfile. All arms have matching workload and environment evidence apart from strategy. Each sample must pass every example. No TestProf instrumentation in timed runs. Build and build_stubbed have different persistence semantics from create: do not substitute them for validations requiring queries, callbacks requiring persistence, request tests, transaction tests or constraint tests. The result characterizes avoiding unnecessary persistence only; do not extrapolate it to the whole CRM suite. Review TestProf reports before changing actual functional tests.

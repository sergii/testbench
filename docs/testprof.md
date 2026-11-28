# TestProf profiling

TestProf 1.6.4 is pinned in Gemfile.profile, which evaluates the application Gemfile. bin/profile setup seeds a separate lockfile from the application lock, installs the additional gem, and rejects any changed baseline gem versions/platforms. The profiling lock is generated locally, gitignored, and copied into each report. The normal bundle and baseline Gemfile.lock are untouched. The Rails spec helper requires TestProf only with TESTBENCH_PROFILE=1. Timed benchmarks reject the profiling bundle or activation flag.

```sh
bin/setup
bin/profile setup
bin/profile factory synthetic-factories 100
bin/profile factory-json synthetic-factories 100
bin/profile factory-flame synthetic-factories 100
bin/profile sql fast
bin/profile factory-events fast
bin/profile doctor fast
bin/profile setup-time fast
```

| Profile | TestProf tool | Question |
|---|---|---|
| factory / factory-json | FactoryProf | Which factories are expensive and how often are they called? |
| factory-flame | FactoryProf | Which cascades cause implicit factory creation? |
| sql | EventProf | Which groups/examples spend time in ActiveRecord SQL events? |
| factory-events | EventProf | Which examples spend time in top-level factory.create events? |
| doctor | FactoryDoctor | Which examples may not need persisted records? |
| setup-time | RSpecDissect | How much time is spent in let and before setup? |

Reports include a log, RSpec JSON, generated profiler artifacts where supported, dependency lock and Git/seed/workload metadata. CI runs separate processes and uploads reports. No automatic source stamping or fixture optimization. FactoryDoctor is a heuristic, not proof that persistence is unnecessary. EventProf SQL durations are instrumented event times, not server-side PostgreSQL execution plans. Use actual findings to choose changes and compare with uninstrumented baseline measurements. Do not add overlapping time totals or use profiler elapsed times as speedup evidence.

Upstream: https://test-prof.evilmartians.io/guide/getting_started and https://test-prof.evilmartians.io/guide/playbook.

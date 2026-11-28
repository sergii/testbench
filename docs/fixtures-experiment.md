# Persisted setup experiment

This experiment keeps real PostgreSQL records and tests queries, updates, and per-example rollback in all three arms. The four-record graph consists of an organization, company, prospect deal and pending task. Each example reloads records and verifies their initial state before mutating them. The next example must see the initial state again.

| Arm | Setup |
|---|---|
| per_example | Four FactoryBot create calls per example |
| shared_graph | Same graph created once per RSpec context |
| yaml_fixtures | Rails ActiveRecord::FixtureSet loads YAML once per context |

```sh
bin/setup
bin/benchmark-fixtures 1000 3
```

Two ABBA comparisons use a fresh isolated disk database per block, port 55433. Each sample starts a fresh RSpec process. Shared data is cleaned up at context teardown and the next sample's empty database guard detects leaked records. The script also checks all application tables are empty after the final sample. The ordinary database is not touched. YAML fixtures bypass model validations and creation callbacks, so they are not a substitute for tests of creation behavior. Both shared arms use fresh queries instead of sharing mutable Ruby object instances.

This measures per-example setup vs reused persisted setup and fixture import. It is not a benchmark of TestProf let_it_be or FactoryDefault specifically. Those recipes require a separate matched bundle and a dedicated experiment; the current result must not be attributed to them. Association reuse across separate graph members is also a distinct experiment. Existing functional specs remain unchanged.

# TestProf recipes experiment

Run bin/benchmark-recipes 1000 3 after bin/setup. Both arms load the same pinned TestProf recipe bundle and both recipes, with profiling disabled. The benchmark records the profiling lock hash; ordinary workloads still reject that bundle. A fresh disposable disk database on port 55433 is used per block, with post-block empty-table checks.

Two independent ABBA comparisons:

- let(:account)/let(:proposal) versus let_it_be with refind: true. Every example checks persisted initial state, mutates a deal, and executes the same aggregation. TestProf's group transaction and RSpec's per-example isolation must preserve the initial state.
- Explicit association reuse versus FactoryDefault's set_factory_default. Both construct exactly one company, three deals and two tasks per example, and assert the same IDs and counts. This measures the overhead and ergonomics of implicit reuse against equivalent explicit reuse, not a speedup from removing records from the graph.

Do not compare absolute elapsed times across these two different workloads. Do not compare recipe runs to the original no-TestProf baseline as though dependencies were equal. No existing functional spec is changed. TestProf 1.6.4 is pinned in the separate profiling bundle. Run profiling separately. No recipe speedup is claimed before CI.

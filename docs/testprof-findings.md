# First TestProf findings

Source: [profiling run 46094965533](https://github.com/sergii/testbench/actions/runs/46094965533). All seven profiling modes passed.

FactoryProf synthetic-factories 100: 1400 factories, 2.569 s of 3.132 s (82%). Company 100 calls / 1.5042 s inclusive; membership 100 / 0.7448 s; contact 300 / 0.5903 s; deal 300 / 0.4513 s; task 200 / 0.3207 s; user 100 / 0.3047 s; organization 100 / 0.2116 s. Inclusive nested totals overlap; do not sum them.

Functional fast, separate instrumented runs: SQL 4109 events, 0.974 s / 5.446 s (17.9%); factory.create 353 events, 1.436 s / 5.436 s (26.42%). FactoryDoctor reported no obvious candidates. These runs are diagnostic, not uninstrumented benchmark baselines. Preserve persistence-specific tests and test shared setup separately.

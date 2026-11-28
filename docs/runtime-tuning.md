# Runtime tuning (Phase 12b)

Four separate ABBA experiments on the functional fast workload. All arms use YJIT off and the same runtime probe. Default application configuration is unchanged.

| Experiment | Control | Candidate |
|---|---|---|
| heap_init | unset | RUBY_GC_HEAP_0_INIT_SLOTS=200000 |
| heap_growth | unset | RUBY_GC_HEAP_GROWTH_FACTOR=2.0 |
| bootsnap | disabled | enabled, warm per-block cache |
| jemalloc | default allocator | LD_PRELOAD=libjemalloc.so.2 |

```sh
bin/setup
bin/benchmark-runtime-tuning heap_init fast 100 3
bin/benchmark-runtime-tuning heap_growth fast 100 3
bin/benchmark-runtime-tuning bootsnap fast 100 3
bin/benchmark-runtime-tuning jemalloc fast 100 3
```

Ruby 4 uses size-pool-specific heap initial slot variables. The heap experiment targets pool 0 only and records initial pool statistics at spec_helper load; it does not claim that the environment value equals the number of effective slots at that later point. The GC growth flag is recorded, not a direct introspection of internal GC parameters. The chosen values are hypotheses, not recommended defaults.

Bootsnap uses a separate Gemfile and verifies the application lock's versions/platforms remain unchanged. Both arms use the same extra dependencies; only the candidate runs Bootsnap setup in config/boot.rb. The cache is initially empty for each block, populated by the excluded warmup, and reused by measured child processes. This measures warm cache, not cold boot. Cache files remain in the ignored results directory but are not uploaded by the dedicated workflow. 

jemalloc is Linux-only; the loader binding preflight and child process memory maps verify preload evidence. It is an LD_PRELOAD experiment rather than a separately compiled Ruby. Both arms retain the same Ruby build. No production changes. GC settings and preload are injected only into the child command. Results include wall time, allocations, GC cycles/time, Rails environment load time, and peak RSS where available. Do not add individual speedups or extrapolate across workloads.

References: https://docs.ruby-lang.org/en/4.0/GC.html, https://github.com/ruby/ruby/blob/master/man/ruby.1, https://github.com/rails/bootsnap, https://github.com/jemalloc/jemalloc/wiki/Getting-Started.

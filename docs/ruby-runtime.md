# Ruby runtime experiment

Use bin/benchmark-runtime after bin/setup:

```sh
bin/benchmark-runtime synthetic-unit 10000 3
bin/benchmark-runtime synthetic-db 1000 3
bin/benchmark-runtime synthetic-factories 100 3
bin/benchmark-runtime fast 100 3
```

Two paired ABBA comparisons on the same machine and workload. Each sample launches a fresh RSpec process. The runner sets RUBYOPT to --yjit or --yjit-disable for the child command, clears RUBY_YJIT_ENABLE and explicitly configures Rails test YJIT initialization. RuntimeProbe verifies the actual mode before and after the suite. ZJIT must remain disabled. No ordinary runtime settings or test behavior change without the explicit experiment flag.

The same lightweight probe runs in both arms. It records allocation and GC counter deltas from spec_helper load to after(:suite), GC time when enabled, Linux process peak RSS (VmHWM), elapsed require of config/environment, and overall probe interval. RSS does not include PostgreSQL, Chrome, or other processes; unavailable metrics are null. Rails require duration is not complete process startup time; pure Ruby has no Rails duration. Parent wall time remains the primary metric and includes command preflight, boot, examples and report writing. Probe reporting has a small overhead in both arms; this is not an uninstrumented baseline comparison. GC tuning is not yet enabled.

CI uses a separate runner for each workload; compare paired arms, not absolute times across jobs. Do not extrapolate CI results to a local Mac. The experiment does not claim YJIT warmup survives across processes. See Ruby 4.0 YJIT and GC documentation: https://docs.ruby-lang.org/en/4.0/jit/yjit_md.html and https://docs.ruby-lang.org/en/4.0/GC.html.

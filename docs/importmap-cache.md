# Importmap asset cache experiment

The actual CRM uses assets: bundle. Existing bundle_cache: compiled is incompatible with this asset mode and only applies to marked final classic inline scripts. Do not enable it for this workload.

Specdrive main 0eb37b14a6951acdbd5fb6aaa86f3a33e89844a5 already provides an opt-in Importmap compiled-output cache through DOMSTRIDE_IMPORTMAP_CACHE=1. The pinned worker reads the legacy environment name directly. The cache keeps up to two process-local entries, re-fetches and SHA-256 validates module dependencies through Rack, keys by exact document URL and import map, and survives document reset. It is not a compiled V8 bytecode cache or a guarantee of hits; no HTML/session data is reused.

Run `bin/setup` then `bin/benchmark-browser --importmap-cache synthetic-browser 3 100`. Both arms use identical pin, persistent worker on, jsdom31, real clock, checkpoint, strict asset warnings, no prefetch, no classic bundle cache. Profile instrumentation is on in both arms to collect actual cumulative importmap hits/misses; reported timings include instrumentation overhead. Gate both unchanged RSpec and Gherkin suites for both modes; ABBA with one warmup and three measured runs per block. Existing workload identity, process identity and successful-run gates still apply. Disabled mode requires zero counters. Enabled mode requires misses but may legitimately have zero hits. Record final cumulative snapshots, not sum per-example counters. Do not infer performance from cache hit rate alone. Measured results below.

## Verified results

[CI 46100587958](https://github.com/sergii/testbench/actions/runs/46100587958), head 144099f, same persistent Specdrive pin, 26 unchanged original cases passed in each mode. 100 examples per measured sample, three measured samples per block.

| Pair | OFF median (s) | ON median (s) | Speedup | Time reduction |
|---|---:|---:|---:|---:|
| 1 | 32.416677436 | 26.631907632 | 1.2172x | 17.8450% |
| 2 | 32.712310091 | 27.249317171 | 1.2005x | 16.7001% |

All six measured ON samples reported 199 hits and 1 miss (99.5% hit rate); OFF reported zero counters. No cache-capacity improvement is implied for this workload. Profile instrumentation was on for both arms. Do not directly subtract these timings from the separate Minitest three-engine matrix. No product default change.

Repeat after #20 integration: [CI 46101626188](https://github.com/sergii/testbench/actions/runs/46101626188), d7d2768. Paired medians 27.625205575 -> 21.881047542s (20.7932% reduction), 27.771992970 -> 22.380907559s (19.4120%); 99.5% hit rate in every measured ON sample. Compare within each pair.

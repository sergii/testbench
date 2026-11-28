# Query prefetch A/B

Specdrive's existing Capybara query prefetch returns tag name and, when the query requests it, visibility with the find_handles response. The optimization reduces subsequent Ruby/Node IPC requests; it is not application data prefetch or a browser network cache.

Run `bin/setup`, then `bin/benchmark-browser --query-prefetch synthetic-browser 3 100`. Both arms use the same pinned gem, persistent worker on, jsdom31, real clock, checkpoint settling, Importmap cache explicitly off, classic bundle cache off, profile instrumentation on. The 15 RSpec and 11 Gherkin scenarios must all pass in both arms, with exact IDs and one actual PID per sample. Measure 100 CRM scenarios in ABBA order, one warmup and three samples per block.

Validate actual diagnostic query_prefetch boolean and cumulative profile counters. Capture final IPC commands, find_handles, visibility and tag_name requests, bytes sent/received. Reject counter resets and nonzero Importmap cache counters. Compare same workload and environment except prefetch. Both arms include profiling overhead, and any improvement is measured independently of asset caching. No change to product defaults; see measured results below.

## Verified results

[CI 46100800685](https://github.com/sergii/testbench/actions/runs/46100800685), 96ebbce. Both 26-case gates and all measured samples passed. Pair 1: 36.112330077 -> 29.410843318s (18.5573% reduction); pair 2: 29.248931110 -> 28.203923316s (3.5728%). Median IPC commands 7645 -> 5832 and 7741 -> 5832; separate visibility calls 1880/1944 -> 0, tag name calls 300 unchanged. Wall-time effect varies; do not add speedups from isolated experiments.

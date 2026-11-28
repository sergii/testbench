# Query prefetch A/B

Specdrive's existing Capybara query prefetch returns tag name and, when the query requests it, visibility with the find_handles response. The optimization reduces subsequent Ruby/Node IPC requests; it is not application data prefetch or a browser network cache.

Run `bin/setup`, then `bin/benchmark-browser --query-prefetch synthetic-browser 3 100`. Both arms use the same pinned gem, persistent worker on, jsdom31, real clock, checkpoint settling, Importmap cache explicitly off, classic bundle cache off, profile instrumentation on. The 15 RSpec and 11 Gherkin scenarios must all pass in both arms, with exact IDs and one actual PID per sample. Measure 100 CRM scenarios in ABBA order, one warmup and three samples per block.

Validate actual diagnostic query_prefetch boolean and cumulative profile counters. Capture final IPC commands, find_handles, visibility and tag_name requests, bytes sent/received. Reject counter resets and nonzero Importmap cache counters. Compare same workload and environment except prefetch. Both arms include profiling overhead, and any improvement is measured independently of asset caching. No change to product defaults; no measured results yet.

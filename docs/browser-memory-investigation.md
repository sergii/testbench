# Persistent worker memory investigation

Follow-up to [SpecDrive issue #39](https://github.com/sergii/specdrive/issues/39). The existing 10,000-example endurance run on 0eb37b1 passed in 2954.90 s, but Node RSS grew from 167128 to 1800816 KiB (peak 2327668 KiB). This does not establish a leak. See [verified run](https://github.com/sergii/testbench/actions/runs/46152476928).

## Phase 16a: Baseline and heap telemetry

The dedicated workflow tests the original and current-at-design-time immutable pins on separate jobs, using the same CRM workload and existing endurance gates. Each job runs a non-instrumented 100/1000 baseline followed by an instrumented 100/1000 sample. The isolated Gemfile is changed only on the runner; the resolved lock is captured per run. The regular endurance workflow and product defaults remain unchanged.

The opt-in CLI flag is `bin/benchmark-browser-scale --memory-state 100 1000`. It collects the existing worker's memory_state reply at the existing sample ordinals (1, every 25th, and last) before Capybara reset. It verifies matching actual Node PID and required nonnegative numeric counters, reports first/last/peak and quarter-window medians, and preserves raw samples.

Node rss, heapTotal, heapUsed, external and arrayBuffers are bytes. Handles, pending requests, active fetches and error listeners are counts. Document and confirmation flags are retained in raw samples. Linux proc memory is separately recorded in KiB. No extra IPC is issued in the ordinary endurance mode.

This is a diagnostic screening experiment, not a randomized performance comparison: baseline precedes instrumentation, independent runner jobs can vary, and RSS/heap measurements before reset cannot establish retained objects after GC. No forced GC, snapshots, recycling or runtime changes. If a gate fails, preserve evidence. If both pins pass, inspect trends, decide whether a 10,000-case repeat or a separate post-reset/post-GC experiment is warranted. Do not claim a fix or definitive performance difference without further controlled evidence.

# Persistent worker memory investigation

Follow-up to [SpecDrive issue #39](https://github.com/sergii/specdrive/issues/39). The existing 10,000-example endurance run on 0eb37b1 passed in 2954.90 s, but Node RSS grew from 167128 to 1800816 KiB (peak 2327668 KiB). This does not establish a leak. See [verified run](https://github.com/sergii/testbench/actions/runs/46152476928).

## Phase 16a: Baseline and heap telemetry

The dedicated workflow tests the original and current-at-design-time immutable pins on separate jobs, using the same CRM workload and existing endurance gates. Each job runs a non-instrumented 100/1000 baseline followed by an instrumented 100/1000 sample. The isolated Gemfile is changed only on the runner; the resolved lock is captured per run. The regular endurance workflow and product defaults remain unchanged.

The opt-in CLI flag is `bin/benchmark-browser-scale --memory-state 100 1000`. It collects the existing worker's memory_state reply at the existing sample ordinals (1, every 25th, and last) before Capybara reset. It verifies matching actual Node PID and required nonnegative numeric counters, reports first/last/peak and quarter-window medians, and preserves raw samples.

Node rss, heapTotal, heapUsed, external and arrayBuffers are bytes. Handles, pending requests, active fetches and error listeners are counts. Document and confirmation flags are retained in raw samples. Linux proc memory is separately recorded in KiB. No extra IPC is issued in the ordinary endurance mode.

This is a diagnostic screening experiment, not a randomized performance comparison: baseline precedes instrumentation, independent runner jobs can vary, and RSS/heap measurements before reset cannot establish retained objects after GC. No forced GC, snapshots, recycling or runtime changes. If a gate fails, preserve evidence. If both pins pass, inspect trends, decide whether a 10,000-case repeat or a separate post-reset/post-GC experiment is warranted. Do not claim a fix or definitive performance difference without further controlled evidence.


## Verified Phase 16a results

[CI run 46198646533](https://github.com/sergii/testbench/actions/runs/46198646533), head bff5402. All four workflows passed; 4,400 diagnostic-matrix examples passed with exact IDs, one PID per sample, and clean DB. At 1000 examples:

| Pin | Baseline seconds | Instrumented seconds | First/last Node RSS KiB | Peak KiB | First/last heapUsed bytes |
|---|---:|---:|---:|---:|---:|
| 0eb37b1 | 296.354 | 289.491 | 165960 / 461520 | 550432 | 61388184 / 60055968 |
| 11eca37 | 389.740 | 394.289 | 167316 / 510032 | 594328 | 61570712 / 93413672 |

Both revisions show nine handles and zero pending requests, active fetches and error listeners at every sampled pre-reset point. The 1000-case result cannot rule out long-run growth. Timing differences between pins are confounded by separate runners, and diagnostic overhead estimates are single-run and ordered.

## Phase 16b: Paired actual reset evidence

Run `bin/benchmark-browser-scale --post-reset-memory 100 1000`. The same pre-reset probe arms a one-shot observer on the current driver. It records the existing Capybara reset call after super returns, without issuing an extra reset or creating a new worker. The gate requires exact ordinal, example ID, Node and Ruby PID pairing and zero tracked handles, pending requests, active fetches and error listeners, with no active document or armed confirmation. The raw post-reset JSONL is separate, so pre-reset samples survive a failing reset. Summary includes the same byte/count metrics as Phase 16a. The CI matrix adds this mode to each existing pin (2,200 additional scenarios). Natural GC only; this cannot establish which objects survive a full GC.


## Phase 16c: Explicit GC after actual reset

Use `bin/benchmark-browser-scale --forced-gc-memory 100 1000` with the experimental SpecDrive pin 04b4db4 (PR #43). The dedicated workflow substitutes that immutable pin only on the runner, and runs a natural-GC control and a forced-GC arm on the same runner and pin. Both use identical test IDs, workload, reset observation and existing correctness gates. The child environment enables the diagnostic command only in the forced arm. At every existing sampled ordinal, collect pre-reset, post-reset and post-GC memory counters, preserving identity and Node PID. Require explicit GC completion and quiescent tracked resource counters; record elapsed command time (including IPC), count and total. Raw JSONL remains separate.

This is an ordered, single-run diagnostic comparison, not an estimate of normal GC overhead or a proof that there are no leaks. Forced GC changes runtime behavior and timing; it is not a proposed default or fix. A flat post-GC heap at 1000 examples cannot rule out longer-duration growth, native allocations, or retained objects hidden by aggregate measurements. Review raw trends before a larger run; do not merge the engine experiment or this stacked PR until prerequisite evidence is reviewed.


### Phase 16b verified; Phase 16c initial run

[Phase 16b CI](https://github.com/sergii/testbench/actions/runs/46206940415) passed all four workflows and all 6600 matrix examples. Each sampled post-reset observation on both pins had zero tracked handles, pending requests, fetches and error listeners and passed the document/confirmation and identity gates. At 1000 examples the original pin ended at 523427840 RSS bytes and 116475600 heapUsed bytes after reset; the current pin ended at 1179684864 RSS bytes and 63053176 heapUsed bytes. Reset does not itself imply garbage collection.

[Initial Phase 16c run](https://github.com/sergii/testbench/actions/runs/46207864820) passed the natural-GC 100/1000 arms and the forced-GC 100 arm. The latter reported five successful GC calls, 0.216483 s combined command latency, and post-GC first/last heapUsed 36093664/42242552 bytes; first/last RSS 121483264/132603904 bytes. Its 1000-case forced arm reached the memory evidence validator but failed the VmHWM monotonicity assertion. No validated 1000-case result is claimed.

The forced-GC-only validator now records every observed VmHWM decrease with ordinal and adjacent values, retaining the maximum observed VmHWM (not a trustworthy lifetime peak if monotonicity fails). Normal modes still reject decreases; all modes retain PID, exact samples, positive RSS and VmHWM >= RSS, scenario and database gates. Cause of the observed HWM anomaly is not yet established. Do not infer a memory leak or its absence from this anomaly. Raw observations and independent worker RSS remain available.

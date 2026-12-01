# Runtime Instrumentation Lab (experimental)

Question: how much runtime visibility can Rails/Ruby obtain without modifying business code, and at what cost? Compare TracePoint, Rails notifications, AppMap and OpenTelemetry with the same synthetic CRM operation. No production deployment or default bundle changes.

## Run

    bin/setup
    bash bin/benchmark-instrumentation core 3
    bash bin/benchmark-instrumentation appmap 3
    bash bin/benchmark-instrumentation otel 3

Run serially against the local test database. The optional bundles seed their locks from Gemfile.lock; dependency drift fails rather than silently comparing different Rails versions. The first resolved candidate locks are experimental and are uploaded by CI; pin verified versions in the next iteration. The baseline Ruby 4.0.10 / Rails 8.1.4.1 is unchanged. AppMap 1.1.1 documents support only through Ruby 3.3 / Rails 7; install or runtime failure is a compatibility finding, not an excuse to substitute another runtime in the comparison.

## Phase 1 matrix

| Mode | Mechanism | Hypothesis (not measured) |
| --- | --- | --- |
| baseline | No recorder | Lowest cost |
| notifications | Rails SQL/controller/view events | Low overhead, no arbitrary Ruby methods |
| trace | TracePoint Ruby calls/returns/exceptions | More method visibility, higher overhead |
| trace-native | Adds C call/return events | More VM events and overhead |
| trace-line | Adds line events | Highest event volume |
| trace-notifications | Both streams | More semantic visibility |
| appmap-idle | AppMap loaded, no active recording | Measures idle wrapper cost |
| appmap | AppMap block recording | Rich call graph, possible compatibility gap |
| otel-100 | Auto Rack/AR/PG + synthetic root span | Semantic spans, no automatic arbitrary methods |
| otel-10 | Parent-based 10% sampling | Lower export volume |
| otel-1 | Parent-based 1% sampling | Sparse samples; zero is possible |

Each job repeats its own baseline on the same runner. Three fresh processes per mode, ten warmups and 100 timed operations per process by default. Operation: read-only real CRM Company scope/count, public/private synthetic Ruby methods, real Rack Rails health request. No external calls, credentials, customer data or mutations. This is not a full authenticated business workflow. Each mode must return the same result and baseline digest. Sample artifact writing is excluded from latency, JSON serialization is included. CPU/GC includes loop and sample-write overhead. RSS is Linux process high-water mark (not incremental or total Docker memory). Boot time starts after initial Ruby requires and Bundler startup, includes agent initialization and Rails startup. The operation is sequential; throughput is an estimate, not concurrent RPS. p99 with 100 operations is noisy. TracePoint captures selected source paths, not all gem methods; runtime callback overhead still applies to all subscribed VM events. OTel uses a local synchronous in-memory exporter, not a production batch OTLP collector. Nested AR/PG spans can describe the same query and must not be interpreted as distinct queries. AppMap may omit private and other methods; do not treat event count as coverage.

Local raw sample files are under tmp/instrumentation and should never contain real data. CI publishes summaries and dependency locks only. No external telemetry exporter or server is enabled. All numbers remain unmeasured until the job actually completes; compare only equivalent successful runs on the same runner, with matching result digest.

## Phase 2 (not yet implemented)

- Explicit ground truth for expected public/private/class/block/native calls, exceptions, SQL and HTTP; normalize matching semantics and calculate precision/recall instead of counting unlike events.
- Authenticated synthetic CRM requests, write transactions with rollback, background jobs, Redis, loopback HTTP, error paths and real existing RSpec workloads.
- AppMap gem coverage, AppMap+OTel, TracePoint+Notifications+OTel, YJIT on/off; Ruby/Rails compatibility lanes with independently matched baselines.
- Concurrency correctness (Puma threads/fibers), nesting and exceptional returns; isolated HTTP load with p50/p95/p99, CPU/RSS, allocations, GC and artifact volume.
- Compare OTLP batch exporter with a local collector; capture storage/compression cost; compare real boot and test suite wall time.
- Aggregate repeated paired results, report relative overhead and missing coverage; choose a recorder only after measured results. Keep runtime recorder independent from SpecDrive Core and provide an optional artifact adapter.

References: https://docs.ruby-lang.org/en/master/TracePoint.html ; https://guides.rubyonrails.org/active_support_instrumentation.html ; https://appmap.io/docs/reference/appmap-ruby.html ; https://opentelemetry.io/docs/languages/ruby/instrumentation/ ; https://opentelemetry.io/docs/languages/ruby/sampling/ .

## Phase 2B and Phase 3: TracePoint optimization

CI run 46682787558 (head 70e530e) passed all three instrumentation jobs. TracePoint observed execute/calculate/private double; Notifications and corrected OTel observed SQL and HTTP; TracePoint + Notifications observed all five. AppMap observed execute/calculate and 22 call/22 return events, but the private call and SQL/HTTP semantic fields were not recognized by the classifier. AppMap schema key counts are now reported without values to distinguish classifier gaps from recorder gaps. OTel 100% now records three spans (root, SQL, HTTP), with +12.0% median paired p50 overhead; prior OTel results omitted the HTTP span and are not equivalent. See the CI run for raw timing. Small negative overheads are noise, not speedups.

    bash bin/benchmark-instrumentation trace-opt 3

A dedicated same-runner A/B lane retains original trace and trace-notifications references. trace-prefix hoists path prefixes; trace-cache adds bounded per-capture path decisions; trace-compact defers owner/path conversion and hash creation until the tracer is disabled (retains original filtering); trace-optimized combines prefix/cache/compact; trace-optimized-notifications adds Rails events. No change to enabled event types or final event schema. Serialization is still included. Compare allocation counts, CPU, p50 and event parity. Each repetition checks result digest, event count, number of recorded operations, semantic coverage, event types and known method call order against its corresponding reference. These checks are limited to the synthetic sequential workload; not a general concurrency or exception-path guarantee. No expected speedup is assumed.

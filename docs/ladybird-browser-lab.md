# Experimental Ladybird browser lab

Status: implementation candidate, not yet executed. Chrome remains the default. The upstream alpha was announced on 2026-11-23; WebDriver support is advertised but Ruby/Capybara compatibility is not certified.

Sources: https://ladybird.org/posts/alpha/ and https://screenshotone.com/blog/ladybird-browser/.

## Setup

Use a disposable macOS arm64 or Linux x64 environment, synthetic test data only, and the normal TestBench prerequisites/database. Download an explicitly selected Ladybird build from upstream, record its version and SHA-256. Do not install automatically or use an unpinned rolling download in CI. The WebDriver executable may be named WebDriver or ladybird-driver depending on build. Confirm its help and launch:

```sh
ladybird-driver --headless --listen-address 127.0.0.1 --port 4444
```

Run the driver and Rails in the same network namespace; do not expose the endpoint or use production accounts. Keep the endpoint running until tests exit. The alpha is not a security sandbox.

## Compatibility gate

```sh
mkdir -p tmp/ladybird-lab
TESTBENCH_BROWSER_DRIVER=selenium bundle exec rspec \
  spec/system/javascript_spec.rb benchmarks/ladybird/compatibility_spec.rb \
  --seed 12345 --format json --out tmp/ladybird-lab/chrome.json
TESTBENCH_BROWSER_DRIVER=ladybird LADYBIRD_WEBDRIVER_URL=http://127.0.0.1:4444 \
  bundle exec rspec spec/system/javascript_spec.rb benchmarks/ladybird/compatibility_spec.rb \
  --seed 12345 --format json --out tmp/ladybird-lab/ladybird.json
```

Run the existing CRM and Turnip suites next using the explicit driver environment and the existing RSpec invocation (verify wrappers do not override the selection). The new specs verify session identity, async fetch, cookies/reset, geometry and PNG signature/dimensions. Existing CRM tests exercise login, forms, Importmap, Turbo and persistence. Remaining probes: explicit Turbo Frames, Stimulus, file upload, geometry oracle and screenshot pixel accuracy. An unsupported command must fail the gate, not become an implicit skip or fallback.

## Benchmark and CI plan

Compare identical example IDs, assertions and seed; retain JSON, stdout/stderr, runner OS/architecture, browser and driver versions, dependency lock and build checksum. Begin with a one-run gate; if green, execute one warmup and at least five fresh runs per arm in alternating order. Record cold session startup separately, end-to-end wall time, process-tree CPU and peak memory (include browser children; Ruby RSS alone is insufficient), crashes/timeouts and flaky examples. No relative performance claim for failed or unmatched workloads. Track unsupported capabilities separately in the research report. Use isolated runners, no parallel workloads and no secret injection.

Linux CI is a follow-up manual-only workflow once a pinned downloadable artifact and checksum are verified; no default pipeline changes. No measured results yet. Specdrive and Viewportable follow-up research is independent of the Chrome control gate.

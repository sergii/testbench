# Specdrive versus Selenium

Pinned source preview: https://github.com/sergii/specdrive/commit/29a2a0647f65e14337f243ee36657c2e600fc273. No RubyGems release required. Use Ruby 4.0.10, Node 22 (CI 22.23.5), npm, existing PostgreSQL and headless Chrome. The separate Gemfile.browser adds only Specdrive to the original locked dependencies. Both arms use that same lock. Runtime setup/doctor and DB preparation are outside timing. npm transitives are not locked by the upstream setup; compare within the same installed runtime on one runner.

```sh
bin/setup
bin/benchmark-browser selenium 3
bin/benchmark-browser gherkin 3
```

The workload names refer to the original 15 native RSpec and 11 Turnip examples. All original assertions remain; only hardcoded driver identity checks now use the selected driver. Ordinary runs retain Selenium. The Specdrive arm uses jsdom31, same-origin Rack bridge, real clock, checkpoint settling, asset bundling (Importmap), no query prefetch, no bundle cache, no worker reuse. Both arms load the adapter so dependency loading is matched. No fallback, skipped cases or compatibility-specific assertion changes. Each example must report the selected driver implementation and Specdrive engine/asset/worker evidence. Full suite passes and exact example identity equality are required before speedup reporting. Failed warmups retain RSpec JSON and logs, no partial speedup claim.

ABBA blocks use one warmup and three measured fresh RSpec processes by default. Real Chromium exercises browser rendering and HTTP; Specdrive exercises DOM semantics and in-process Rack. It does not establish layout, actionability, screenshot, navigation or general browser parity. Initial focus is compatibility, not maximum performance; worker reuse, cache, prefetch, 100/1000 synthetic browser scenarios and Cuprite/Playwright are separate future comparisons. Record exact failure and upstream reproduction before changing either implementation.

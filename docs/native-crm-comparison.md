# Native CRM comparison

Previous Expense Lab CI [45910757069](https://github.com/sergii/specdrive/actions/runs/45910757069) used prebuilt inline assets, SQLite and warm iterations without per-case reset. Optimized native jsdom31 0.688577s vs rails-jsdom 1.128220s; optimized Happy DOM native 0.490976s. The [real CRM matrix](https://github.com/sergii/testbench/actions/runs/46100162307) used full process wall time, transactions, real Importmap, and Capybara: Selenium 48.927617443s, Specdrive 26.2816583995s, rails-jsdom 13.170383069s. Neither implies an engine regression.

New CSS workload uses the same application routes, real login, actual JS readiness, Turbo company creation, persistence assertion and sign-out in every arm. Explicit selectors shared by Capybara, native Specdrive and native rails-jsdom; no application changes. This is a separate suite, not directly interchangeable with previous label-based timing. Native real vs Capybara holds jsdom31, real clock, checkpoint and caches off; locator dispatch differs. Native optimized uses tracked settling, virtual clock, observer waits and existing Importmap cache (bundle_cache off). This is a combined profile experiment, not isolated causal attribution. rails-jsdom uses upstream native virtual clock. Each case resets the document and rolls back DB; actual PID must remain constant and all IDs match. Same runner and bundle; 3-case gate then mirrored five-arm sweep, one warmup and 3 measured samples per block. No Happy DOM Importmap claims; currently unsupported. No speed claim until CI passes. Run `bin/benchmark-browser-matrix 100 3 native-css`.

## Follow-up

CI 46101794705 failed the native-real gate immediately after clicking New company: the new form was not yet present. Add a shared observable navigation readiness check (h1 New company), not a fixed sleep or direct visit bypass. Extend the same CSS matrix with a Capybara optimized arm (persistent default, real clock, checkpoint, Importmap cache on and query prefetch on). Five configurations run on the same runner in mirrored order. Keep the Happy DOM experiment separate pending full CRM compatibility. No measured result until all gates pass.

## Verified five-arm results

[CI 46103135504](https://github.com/sergii/testbench/actions/runs/46103135504), e990a89. Five gates and six measured 100-case samples per arm passed, exact IDs, persistent worker evidence and DB isolation.

| Arm | Median wall seconds |
|---|---:|
| Specdrive Capybara | 21.716471315 |
| Specdrive Capybara optimized | 18.485590006 |
| Native real | 20.437668567 |
| Native optimized | 12.649208561 |
| rails-jsdom | 13.845518231 |

Native optimized 1.094576x (8.64% less time) vs rails-jsdom; Capybara optimized 14.88% less time vs Capybara baseline. Combined configuration evidence, not general browser parity or causal attribution. No product default changes.

# Browser engine lab: first Linux compatibility results

Date: 2026-12-08. Ubuntu 24.04, run [47956216185](https://github.com/sergii/testbench/actions/runs/47956216185), commit 2e06a78ffc2eb618e7943fc9905b405d722e63b6. Raw RSpec JSON/CDP artifacts inspected, not inferred from job colors.

| Profile | Functional | Visual | RSpec functional duration (s) | Artifact ID |
|---|---:|---:|---:|---:|
| Chrome | 8/8 | 1/1 | 14.852003443 | 16121492702 |
| Lightpanda 1.0.7 | 8/8 | not_evaluated | 1.731754307 | 16121236338 |
| Moli 1.1.31 realtime | 8/8 | 1/1 | 4.360517428 | 16119959235 |
| Moli 1.1.31 layout | 3/8 | 0/1 | 12.165993617 | 16120378519 |
| Moli 1.1.31 default | 0/8 | not_evaluated | 0.543217608 | 16121871305 |
| Obscura 0.2.8 | not_evaluated | not_evaluated | N/A | 16120842333 |

## Findings

- Lightpanda and Moli realtime pass all eight functional examples, including real CRM login, Importmap/Turbo, CRUD, asynchronous request and cookie reset. Moli realtime also passes known fixed-position bounds, post-mutation freshness and PNG structure. This does not establish pixel fidelity or broad application compatibility.
- Moli default: all eight fail at login with Input.dispatchMouseEvent unsupported because coordinate-based input requires layout hit testing. Do not replace clicks with JS to make this WebDriver gate pass. A separate DOM-action adapter would be a different semantics/performance experiment.
- Moli layout: five failures on visible form field/select lookup. Visual probe receives width 123 after change to 191. Retain the failing freshness assertion.
- Obscura: protocol advertises Chrome/145.0.0.0; identity guard aborts before capability evaluation. The process banner identifies Obscura 0.2.8. Corrective probe must bind identity to the verified executable, PID and owned loopback listener rather than trusting the alias. No Obscura capability claim yet.
- Ladybird: no Linux release asset pinned; not evaluated.
- Timings are individual RSpec durations, different runners, one sample per profile; NOT controlled benchmark or end-to-end speedups. Failed workloads are excluded. Repeat on a single runner using matched examples, seed and fresh processes.

Follow-up: same-runner Chrome/Lightpanda/Moli realtime benchmark; expand compatibility (upload, explicit Turbo Frames/Stimulus, pixel oracle); no merge until reviewed. Specdrive/jsdom comparison requires the same scenario assertions and lifecycle.

## Controlled functional benchmark

Run [47956664926](https://github.com/sergii/testbench/actions/runs/47956664926), commit 73ed0b6b7591a6c825184c97aa5aa425e7390823. One Ubuntu 24.04 runner, three profiles, one warmup and five measured runs per profile, identical eight example IDs, seed and assertions. All 144 example executions (including warmup) passed.

| Profile | Median RSpec seconds | Median wall seconds | Wall reduction vs Chrome | RSpec speedup |
|---|---:|---:|---:|---:|
| Chrome | 5.431729091 | 8.081181171 | baseline | 1.00x |
| Moli realtime | 4.318148984 | 6.917545539 | 14.4% | 1.26x |
| Lightpanda | 1.665660342 | 4.276684790 | 47.1% | 3.26x |

Wall time includes external browser server startup and cleanup, Ruby process boot and workload. RSpec duration is narrower. Setup/downloads are outside timing. These results describe eight tested functional cases, not general performance or browser API coverage.

Repeat [compatibility run 47956527672](https://github.com/sergii/testbench/actions/runs/47956527672) again confirms Chrome, Lightpanda and Moli realtime; Moli default and layout fail. Obscura verification failed because the probe accidentally double-escaped the numeric PID regex (also the NUL separator). Fixed in e563d8886f12fb6a29ead7beec405be38ccb78a6; no capability claim until retest. The failed candidate profiles remain visible.

## Larger benchmark

New isolated workflow browser-engine-resource.yml gates complete JavaScript system and Turnip suites before allowing an engine into the repeated 100-case Turbo CRM workload. Chrome, Lightpanda, Moli realtime and pinned Specdrive/jsdom31 with worker reuse use the same isolated dependency bundle. One warmup and three measured samples per admitted profile, same runner and exact example IDs, driver evidence required. Failed candidates are not included in speed ratios.

Linux /proc sampling includes Ruby runner, browser server and observed descendants. Summed RSS can double-count shared pages; sampled CPU is a lower bound because short-lived processes can escape sampling. Database memory/CPU is excluded. These are explicitly sampled metrics, not cgroup peak memory or exact CPU accounting. Parallel scaling and 1,000/10,000-case endurance remain future experiments. No performance results yet.

## Compatibility v3 and 100-example resource benchmark (2026-12-08)

[Compatibility v3](https://github.com/sergii/testbench/actions/runs/47957492622): Obscura passed all seven CDP smoke checks after correcting the PID/argv parsing; executable identity was independently verified. This is a synthetic CDP fixture, not Rails or pixel-fidelity validation. Chrome, Moli realtime and Lightpanda again passed their initial gates; Moli default/layout failed.

[Resource run 47957617959](https://github.com/sergii/testbench/actions/runs/47957617959), [raw artifact 16123265768](https://github.com/sergii/testbench/actions/runs/47957617959/artifacts/16123265768). Same Ubuntu runner and isolated dependency bundle. Complete system and Gherkin gates, then one warmup and three measured runs of 100 identical Turbo CRM scenarios per admitted profile.

| Profile | System | Gherkin | Median wall s | Median RSpec s | Sampled peak summed RSS MiB | Sampled CPU s (lower bound) |
|---|---:|---:|---:|---:|---:|---:|
| Chrome | 15/15 | 11/11 | 52.5244 | 50.6669 | 1306.95 | 79.76 |
| Moli realtime | 15/15 | 11/11 | 52.5654 | 50.8001 | 332.16 | 55.08 |
| Specdrive persistent | 15/15 | 11/11 | 31.3928 | 29.6631 | 750.87 | 33.68 |
| Lightpanda | 14/15 | 11/11 | not evaluated | not evaluated | not evaluated | not evaluated |

All 1,200 repeated example executions (including warmup) passed across the three admitted profiles. The overall workflow correctly failed because Lightpanda was not admitted. Its failed example is `./spec/system/notes_spec.rb[1:2]`, "Notes in Chrome uploads a synthetic document", Selenium UnknownCommandError at line 23. Exact unsupported protocol command not established by the RSpec report. Do not bypass the attachment assertion or report full compatibility. Investigate whether the remote upload extension or another WebDriver command is unsupported.

Specdrive was approximately 1.67x faster in wall time than Chrome on this workload; Moli realtime was essentially equal to Chrome in wall time but used about 75% less sampled summed RSS. Specdrive RSS varied substantially between measured rounds (roughly 620–985 MiB); median is not a memory ceiling. Sampled CPU and RSS exclude PostgreSQL, RSS double-counts shared pages, CPU may miss short-lived processes. These are workload-specific results, not general browser rankings. Parallel and long endurance remain untested.

Next: investigate Lightpanda upload protocol, preserve the full gate, and only benchmark it once admitted; run parallel/endurance experiments explicitly after normal CI succeeds.

### Lightpanda WebDriver upload diagnosis

The exact pinned upstream sources confirm two independent transport gaps:

- [Selenium Ruby 4.54.0 Remote::Features](https://github.com/SeleniumHQ/selenium/blob/selenium-4.54.0/rb/lib/selenium/webdriver/remote/features.rb) uses POST session/:session_id/se/file for remote file transfer; [Remote::Driver](https://github.com/SeleniumHQ/selenium/blob/selenium-4.54.0/rb/lib/selenium/webdriver/remote/driver.rb) installs a file detector. This explains the observed UnknownCommandError; the original RSpec report did not capture HTTP requests.
- [Lightpanda 1.0.7 HTTP command routing](https://github.com/lightpanda-io/browser/blob/1.0.7/src/server/bidi/http_command.zig#L275-L297) lacks the Selenium upload extension. [elementSendKeys](https://github.com/lightpanda-io/browser/blob/1.0.7/src/server/bidi/http_command.zig#L865-L879) explicitly rejects file inputs. Disabling the remote detector therefore cannot make classic WebDriver file upload work. CDP file input support is separate and not validated by our CRM suite.

Keep the original attachment test, do not replace it with a DOM shortcut. Lightpanda is a partial-coverage functional candidate, not admitted to full browser benchmarks. Revisit when pinned upstream WebDriver supports both needed commands, or evaluate CDP as a separately identified transport.

### Parallel scaling experiment

Manual workflow [browser-engine-parallel.yml](../.github/workflows/browser-engine-parallel.yml) compares Chrome, Moli realtime and persistent Specdrive only after complete system and Gherkin gates pass. Fixed workload of 100 discovered example IDs, exactly-once shards across 1/2/4/8/16 workers, one warmup and three measured runs per profile/count. Dedicated PostgreSQL database and ActiveStorage root per worker; separate Moli server/loopback port per worker; aggregate process-tree sampled RSS and CPU. Fast contract tests run in static CI. No automatic benchmark trigger; manually run after CI passes on the tested revision. No parallel results yet. A GitHub workflow must exist on the default branch before manual dispatch is available.

The last normal CI on 7363d89 passed every mandatory stage ([run 47961593728](https://github.com/sergii/testbench/actions/runs/47961593728)). The parallel experiment also supports an explicit same-repository PR label request, with normal CI preflight on the exact new revision, to enable testing before merging. See [CI execution policy](ci-execution-policy.md). No parallel timing results yet.

## Parallel scaling attempt 1 (2026-12-08)

[Run 47963179334](https://github.com/sergii/testbench/actions/runs/47963179334), [raw artifact 16126397557](https://github.com/sergii/testbench/actions/runs/47963179334/artifacts/16126397557). Preflight and all three full compatibility gates passed. Runner: 4 logical CPUs, 16,464,277,504 bytes RAM (~15.33 GiB). Fixed 100-case workload per sample, warmup excluded, three measured samples per completed arm.

| Workers | Chrome wall s | Moli realtime wall s | Specdrive wall s | Chrome RSS MiB | Moli RSS MiB | Specdrive RSS MiB |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 54.50 | 55.20 | 33.86 | 1312 | 336 | 837 |
| 2 | 35.86 | 32.00 | 20.82 | 2610 | 603 | 1195 |
| 4 | 31.56 | 23.67 | 18.67 | 5219 | 1192 | 2012 |
| 8 | 38.15 | 26.94 | 25.42 | 10327 | 2234 | 3189 |
| 16 | incomplete | infrastructure failure | incomplete | — | — | — |

At 16 workers, all warmups and all first-round arms passed; Specdrive also passed round 2. Moli round 2 worker 12 failed example [1:92] with Errno::EADDRINUSE from Puma binding 127.0.0.1:45539. Raw evidence: moli-realtime/16/round-2/worker-12.json. Fail-fast aborted remaining arms, so no 16-worker medians are valid. This is a harness port collision, not proof of a Moli defect. Final empty-database verification was not reached. Complete 1–8-worker arms retain valid per-shard evidence but do not constitute a fully successful experiment. Four workers was fastest for all three engines on this four-logical-CPU runner, not a universal optimum. Summed RSS double-counts shared pages and is not physical memory usage.

Fix: assign Capybara/Puma loopback ports 19001–19016 by worker, independently of WebDriver ports 9301–9316; validate experiment scope in Ruby, preflight port availability and test the port mapping. No test assertions, example IDs or measured sample counts changed. Re-run on the fixed revision before declaring 16-worker compatibility or successful scaling.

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

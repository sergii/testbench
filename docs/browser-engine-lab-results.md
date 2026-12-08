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

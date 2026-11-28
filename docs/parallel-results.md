# Validated parallel and persistent worker results

Source: [parallel CI](https://github.com/sergii/testbench/actions/runs/46097519984), final DB isolation check passed. Median of six measured samples per worker count, seconds (rounded log values).

| Workload | 1 | 2 | 4 | 8 | 16 |
|---|---:|---:|---:|---:|---:|
| Fast | 6.504 | 4.653 | 5.253 | 8.476 | 15.193 |
| DB 1000 | 12.134 | 8.626 | 9.291 | 13.935 | 24.770 |
| Factories 1000 | 32.581 | 20.092 | 17.142 | 20.129 | 28.953 |

Separate runners per workload; best 2/2/4 workers respectively. No universal optimum.

[Persistent worker CI](https://github.com/sergii/testbench/actions/runs/46097566440), 100 synthetic authenticated CRM examples, same pinned Specdrive 884df99: 105.779545834 vs 34.052144936 s (3.1064x); 106.370926559 vs 33.992695244 s (3.1292x). Both gates and actual PID evidence passed. Not a Selenium comparison. [Default-mode compatibility](https://github.com/sergii/testbench/actions/runs/46099185650): 15 RSpec and 11 Turnip scenarios, all passed, one actual PID per suite, combined multipart/default lifecycle pin 3104ade.

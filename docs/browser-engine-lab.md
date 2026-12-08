# Browser Engine Compatibility Lab

Experimental, no measured results. This supersedes the Ladybird-only research plan without changing the default Chrome CI. Use the existing synthetic CRM and pinned application bundle.

## Profiles

| Profile | Transport | Functional CRM | Real layout gate |
|---|---|---|---|
| selenium | Capybara/Selenium Chrome | required control | required control |
| lightpanda | WebDriver | candidate | not evaluated: no visual layout |
| moli | WebDriver | candidate | not evaluated: mock geometry |
| moli-layout | WebDriver | candidate | candidate: lazy layout; freshness can fail |
| moli-realtime | WebDriver | candidate | candidate: realtime layout |
| ladybird | WebDriver | candidate | candidate |
| obscura | CDP | separate smoke probe only | candidate: render build |
| Specdrive/jsdom and rails-jsdom | existing matrix | existing workload only | not evaluated |

These are expectations, not passes. Lightpanda's text-only PNG is not visual evidence. Moli's default mock geometry must never be used for responsive QA. The two Moli visual profiles must test freshness after mutation. For visual evaluation with real fonts/images use equivalent resources and document settings.

## Start one verified binary at a time

Use a disposable machine, pinned upstream release and SHA-256, no secrets, synthetic local data, no network exposure. Record exact binary version, checksum, argv, OS and architecture. Stop all previous engine processes before switching profiles. Confirm CLI help for the pinned release and loopback bind.

```sh
moli serve
moli serve --layout --resource
moli serve --realtime --resource
lightpanda serve --host 127.0.0.1 --port 9222 --protocol webdriver
obscura serve --host 127.0.0.1 --port 9222 --allow-private-network
```

These are alternatives, not simultaneous commands. Obscura needs private-network access for the local fixture; use only on isolated infrastructure and do not enable stealth. Ladybird setup: [original lab](ladybird-browser-lab.md).

## WebDriver gate (same examples)

After normal TestBench setup, start the selected engine, then:

```sh
mkdir -p tmp/browser-engine-lab
profile=moli
TESTBENCH_BROWSER_DRIVER="$profile" TESTBENCH_WEBDRIVER_URL=http://127.0.0.1:9222 \
  bundle exec rspec spec/system/javascript_spec.rb benchmarks/ladybird/compatibility_spec.rb \
  --tag ~visual --seed 12345 --format json --out "tmp/browser-engine-lab/$profile-functional.json"
```

Repeat for selenium (Chrome), lightpanda, moli-layout, moli-realtime, ladybird (endpoint usually 4444). Profile labels do not configure the external process. Verify the actual flags and retain process evidence; never label mock geometry as realtime. Strict returned browser identity and version checks fail closed; a compatibility alias such as Chrome requires independent evidence before changing identity policy. No automatic fallback. If Capybara's remote reset or handshake is incompatible, record failure rather than patching away assertions.

Visual gate, only for real-layout candidates and Chrome:

```sh
profile=moli-realtime
TESTBENCH_BROWSER_DRIVER="$profile" TESTBENCH_WEBDRIVER_URL=http://127.0.0.1:9222 \
  bundle exec rspec benchmarks/ladybird/compatibility_spec.rb --tag visual \
  --seed 12345 --format json --out "tmp/browser-engine-lab/$profile-visual.json"
```

The geometry oracle checks known CSS coordinates and size plus mutation freshness; PNG header/dimensions alone do not prove pixel fidelity. Pixel oracle, font coverage, explicit Turbo Frames/Stimulus/file-upload and full CRM/Turnip runs remain follow-ups.

## CDP smoke (Obscura first)

Node 22+ with built-in WebSocket; no extra app dependency. Use a pinned render-enabled Obscura build. With server running:

```sh
TESTBENCH_CDP_ENGINE=obscura TESTBENCH_CDP_VISUAL=1 \
  TESTBENCH_CDP_PNG=tmp/browser-engine-lab/obscura.png \
  node benchmarks/browser_engines/cdp_probe.mjs > tmp/browser-engine-lab/obscura-cdp.json
```

The probe checks identity, local HTML, DOM, JS, optional real geometry/freshness and PNG structure. It deliberately fails on unsupported commands or missing identity. This is not a Capybara driver or a CRM benchmark. Future CDP adapter must run the same shared CRM assertions before speed comparison.

## Performance protocol

One warmup, at least five fresh runs per supported arm, alternating order with equal runner class, seed, DB and example IDs. Compare wall clock, session startup, full process-tree CPU and peak memory, crashes and repeatability. Report failures and not-evaluated cases separately. Only comparable all-pass functional workloads enter speed ratios. Existing Specdrive/jsdom matrix remains intact; align its workload before including it in new ratios.

References: [Moli](https://github.com/lexmount/moli), [Lightpanda WebDriver](https://lightpanda.io/blog/posts/speed-up-your-selenium-tests), [Obscura CLI](https://github.com/h4ckf0r0day/obscura/wiki/CLI-reference), [Ladybird](https://github.com/LadybirdBrowser/ladybird).

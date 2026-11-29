# CI runner provider benchmark

Phase 1 is an application-independent smoke benchmark for GitHub-hosted, Blacksmith, Hetzner, UpCloud and existing home hardware. It does not install or register a runner or change existing TestBench pipelines.

## Baseline

The public repository runs GitHub-hosted only on PRs touching the benchmark files. After the workflow exists on the default branch, manually dispatch it with the desired provider. Blacksmith is opt-in and requires an installed/configured integration; dispatching it can consume paid credits. Do not dispatch it until billing is approved.

Never register a persistent self-hosted runner against this public repository. Run the same checked-out revision locally on trusted home or cloud hardware, or use an isolated private repository for runner orchestration. Do not reuse client runners, credentials or networks.

## Local Linux execution

Install Python 3, Git, Ruby and Node.js. Match the hosted runtime versions recorded in the artifact as closely as possible. From the repository root:

```sh
python3 benchmarks/ci_runner/benchmark.py --provider home --workers 4 --runs 5 --output /tmp/runner-home.json
```

Use `hetzner` or `upcloud` for those servers. Use a dedicated disk directory on the filesystem being tested if needed. The script requires at least 128 MiB free. It creates temporary data and removes it.

## Methodology

- Use the same commit, architecture, worker count, runtime versions and workload parameters. Run five separate jobs per provider, not only five iterations in one job.
- Fixed PBKDF2 single and parallel workloads; parallel time is the makespan for four work units, not a single-unit latency.
- Ruby and Node process startup plus fixed integer workload; Ruby YJIT disabled in this phase.
- Sequential 64 MiB write, fsync and read. Reads may be cached; this is not a raw NVMe benchmark. No claim about cold disk I/O.
- Record individual samples, medians, CPU model, logical CPUs, affinity and cgroup limits. Hosted resource allocations and actual throughput are different.
- Store per-run JSON artifacts. Queue time, setup time, actual billed duration and cost must be collected separately from provider usage reports. The in-process measurements are not billable job duration.
- Phase 2: pinned Rails, PostgreSQL, Rust, Docker, cold/warm cache, real test suites, variance across independent machines, and cost per equivalent completed PR. Do not claim provider performance or savings from phase 1 alone.

## Safety

No secrets, credentials, privileged containers, network benchmarks, or persistent home runner registration. Public PRs never select a paid or self-hosted runner. The manual Blacksmith job uses the selected ref; only dispatch trusted revisions.

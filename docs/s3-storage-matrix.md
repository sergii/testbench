# Rails PDF storage comparison (experimental, do not merge)

## Question

Can a smaller local S3 server replace MinIO for Rails 8.1 integration tests without losing required behavior? Compare the existing Active Storage Disk baseline and five S3 implementations, not PostgreSQL performance. The existing PostgreSQL disk/tmpfs experiment remains unchanged.

## Matrix and predictions (pre-registered, NOT measurements)

| Backend | Version/image | Idle memory hypothesis | Startup hypothesis | Rails PDF cycle hypothesis | Compatibility risk |
|---|---|---|---|---|---|
| Active Storage Disk | Rails locked version | No extra server | None | Fastest baseline | No S3 HTTP/signatures |
| s3s-fs | 0.17.0 | Low | Fast | Fastest S3 candidate | Experimental API/checksums |
| s3s-fs tmpfs | same image | Low plus file cache | Fast | Similar or faster than disk-backed s3s-fs | Volatile, memory accounting |
| S3 Ninja | 8.7.3 | Medium/high | Slower JVM startup | Competitive small files after warmup | Limited documented object API |
| RustFS | 1.0.4 | Medium | Moderate | Competitive, more storage machinery | Check SDK compatibility |
| Adobe S3Mock | 5.2.2 | Medium/high | Slower JVM startup | Competitive after warmup | Signature/security behavior differs |
| MinIO | RELEASE.2025-09-07T16-13-09Z (Quay) | Medium | Moderate | Reference S3 implementation | Official image may be unavailable |

Hypotheses, not promised outcomes: s3s-fs should use less idle memory than MinIO/JVM arms; Disk should win small sequential cycles; tmpfs may produce little gain if page cache, signing, HTTP and database dominate. No numeric performance predictions are presented as observations. Decision targets: all required contracts pass, zero integrity errors, at least 20% lower sampled idle memory than available MinIO reference, no more than 10% regression in median same-size cycle wall time. If MinIO cannot be pulled, mark it unavailable and leave relative claims uncomputed. No untrusted mirror is used automatically.

## Reproduce

Requires local Docker, repository Ruby version, Bundler. Use a separate bundle to avoid changing the application dependencies:
```sh
cp Gemfile.lock Gemfile.s3.lock
BUNDLE_GEMFILE=Gemfile.s3 bundle install
python3 benchmarks/s3_storage/matrix.py --count 30 --repeats 3 --s3s-tmpfs
python3 benchmarks/s3_storage/matrix.py --count 30 --repeats 3 --s3s-tmpfs --order reverse
python3 benchmarks/s3_storage/matrix.py --backends disk s3s-fs --count 100 --repeats 5 --sizes 102400,1048576,10485760,52428800
```
The default is 7 arms x 3 sizes x 3 repeats x 30 cycles = 1,890 measured PDF cycles if all arms complete. Five operations per cycle = 9,450 timed operations; warmup and contracts excluded. The 50 MiB stress workload is intentionally opt-in; it exceeds the CRM note attachment's 2 MB validation limit. This exercises Active Storage directly, not controller validation, browser preview, OCR, or production durability. PostgreSQL stays constant on a fresh isolated container with dynamically allocated loopback port. Containers are sequential on the same host, and only their generated names are removed. All synthetic data is disposable. Disk baseline is a temporary host directory, not a Docker volume. No changes to production/test defaults or the original lock file.

## Measurements and definitions

- Image ID, repo digest, local uncompressed image bytes, pull time (cache/network dependent), SDK-ready time including Docker start and Ruby probe startup.
- Three idle Docker stats samples, load stats roughly once per second; memory and CPU means and sampled peaks, not exact RSS or true instantaneous peaks. tmpfs can count toward memory.
- Actual PDF byte size, SHA-equivalent byte integrity checks, per-operation raw latency, min/max/mean/p50/p95/p99, cycle wall time, cycles/s, effective upload/download MiB/s. Upload includes blob database creation and SDK; purge includes database deletion. Quantiles use nearest rank; p99 with 30 samples is the maximum and should not be overinterpreted.
- Comparison against matching Disk size/repeat: speedup = baseline seconds / candidate seconds; wall reduction = 100 × (1 − candidate / baseline). Effective throughput = actual MiB / mean operation seconds. Do not pool different sizes or failed samples. Keep forward/reverse runs separately to expose ordering effects.
- Contracts: upload, exists, byte integrity, byte range, missing download, deletion; for S3 also HTTP metadata, presigned GET/PUT, multipart, listing and prefix deletion. Disk is not scored on S3-only operations. Failed contracts are visible even when ordinary workload succeeds.
- Output: environment.json, postgres.json, matrix.json, comparison.csv, per-arm workload.json and raw stats/logs, dependency lock as CI artifact. Any failed/unavailable arm leaves the workflow red but other arms still run.

## Follow-up measurements (not implemented yet)

Concurrent clients 1/4/16/32 (separate DB connections and identical operation mix); 100/1,000/10,000 cycles; all backends disk versus tmpfs with verified mount permissions; repeated cold starts independent of Ruby startup; process RSS/cgroup CPU seconds and I/O bytes; real browser direct uploads/CORS, invalid/expired signatures, checksum rejection, restart persistence, failure recovery; RSpec full-suite A/B and actual invoice ingestion. Do not extrapolate single-client results to these cases.

## Sources

- https://github.com/s3s-project/s3s
- https://s3ninja.net/
- https://docs.rustfs.com/en/installation/container/docker
- https://github.com/adobe/S3Mock/releases
- https://github.com/minio/minio
- https://github.com/apache/sedona/issues/3355

Initial status: unmeasured until a real CI run produces artifacts. Version tags selected for reproducibility, actual image availability and configuration must be validated by execution.

## Run 1: measured results (2026-12-01)

Source: [CI run 46668541457](https://github.com/sergii/testbench/actions/runs/46668541457), [raw artifact 15499976222](https://github.com/sergii/testbench/actions/runs/46668541457/artifacts/15499976222), head `cac7b6179bce2635789899722ac5c68cb664ee01`, AWS SDK S3 1.246.0. Five of seven arms passed, 1,350 measured cycles and 6,750 operations completed; S3 Ninja failed its warmups; MinIO image pull unauthorized. Overall CI failed as designed. Baseline Benchmark and seven assurance workflows passed; Operational Assurance skipped.

| Arm | Contracts | Idle mean MiB | Load sampled peak MiB | SDK ready s | Local image bytes | 100 KiB cycle block s | 1 MiB s | 10 MiB s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Disk | 6/6 | N/A | N/A | N/A | N/A | 0.138 | 0.274 | 1.335 |
| s3s-fs disk | 12/12 | 1.709 | 11.27 | 0.829 | 335864472 | 1.611 | 1.898 | 4.160 |
| s3s-fs tmpfs | 12/12 | 1.567 | 15.67 | 0.584 | 335864472 | 1.618 | 1.880 | 4.178 |
| RustFS | 12/12 | 88.763 | 165.8 | 0.675 | 299935959 | 0.610 | 0.856 | 3.170 |
| S3Mock | 12/12 | 304.8 | 321.8 | 3.905 | 134064321 | 0.618 | 0.779 | 3.006 |
| S3 Ninja | 10/12 | 103.6 | 104.4 (failed load) | 2.463 | 479694402 | N/A | N/A | N/A |
| MinIO (Quay) | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A |

Block times are medians of three repeats, 30 full cycles each. s3s-fs uses 51.9x less idle memory than RustFS and 178.3x less than S3Mock (Docker stats, not RSS). tmpfs does not materially improve cycle time. s3s-fs is slower for the full cycle: range latency is ~42.1-42.5 ms versus RustFS ~1.4-2.7 ms and S3Mock ~2.2-2.6 ms (median of repeat means). This dominates the small-PDF difference. Upload itself is faster for s3s-fs: 100 KiB 4.174 ms versus RustFS 5.423 and S3Mock 5.790; 10 MiB 55.832 versus 70.281 and 72.130 ms. TCP delayed ACK is a hypothesis, not verified. S3 Ninja: range CRC32 mismatch and presigned GET status/bytes mismatch; do not disable integrity checks to obtain a green result. MinIO: unauthorized pulling historical Quay image, no comparison possible.

## Run 2 changes (unmeasured)

- All S3 arms gain optional tmpfs mounts; actual Docker mount configuration is recorded. Mount failure remains visible. Disk baseline remains host filesystem.
- Concurrent workload: 1/4/16/32 workers, fixed total 64 cycles per size/repeat, separate Rails executor/DB connection per thread, DB pool workers+2; same runner, sequential arms, 3 repeats, 100 KiB and 1 MiB. One untimed warmup per repeat. Wall time includes thread scheduling; operation samples can overlap. Only passing arms are used for comparisons. Failed strict contracts remain failed.
- Range diagnostic compares persistent vs fresh HTTP connections using presigned GET; captures status, Content-Range, CRC32 and 5-byte equality. Not a substitute for the original SDK contract. Presigned GET failures now report HTTP code, length and digest.
- MinIO source build uses final upstream security release commit 9e49d5e7a648f00e26f2246f4dc28e6b07f8c84a (2025-10-15), Go 1.24.8. This is a different reference version and custom image; its image size is not historical official image size. If build fails, try the original official tag, report unavailable. No unofficial mirrors. Source and AGPL license: https://github.com/minio/minio/tree/9e49d5e7a648f00e26f2246f4dc28e6b07f8c84a
- Remaining: browser/CORS, checksum rejection/expiration, restart durability, RSpec suite A/B, larger workload scale, repeated independent start measurements and exact resource accounting. Concurrency/extra tmpfs/source build results are not yet validated.

## Run 2 measured results (2026-12-01)

Source: [CI run 46669728539](https://github.com/sergii/testbench/actions/runs/46669728539), [artifact 15501402782](https://github.com/sergii/testbench/actions/runs/46669728539/artifacts/15501402782), head `5771ee13bef1724d8b32bde31e99e183022729b9`. Overall job failed because three sequential arms failed; all 16 concurrency arms passed, as did source build, artifact upload, baseline and seven assurance workflows.

| Arm | Status | Idle mean MiB | Sampled peak MiB | 100 KiB s | 1 MiB s | 10 MiB s |
|---|---|---:|---:|---:|---:|---:|
| Disk | pass | N/A | N/A | 0.1725 | 0.3360 | 1.7047 |
| s3s-fs disk | pass | 1.646 | 10.69 | 1.8172 | 2.2583 | 5.7830 |
| s3s-fs tmpfs | pass | 1.522 | 16.3 | 1.8010 | 2.2104 | 5.7722 |
| RustFS disk | pass | 86.487 | 176.6 | 1.0002 | 1.3434 | 5.1799 |
| RustFS tmpfs | pass | 82.030 | 183.9 | 0.7601 | 1.0668 | 3.8197 |
| S3Mock disk | pass | 265.500 | 305.9 | 0.9533 | 1.0521 | 3.9690 |
| S3Mock tmpfs | pass | 278.700 | 696.0 | 0.8776 | 0.9387 | 3.8042 |
| MinIO disk | pass | 69.260 | 292.8 | 0.6038 | 0.8516 | 4.6191 |
| MinIO tmpfs (1 GiB) | fail | 70.170 | 1134.592 | 0.5528 | 0.7706 | N/A |
| S3 Ninja disk | fail | 122.133 | 208.7 | N/A | N/A | N/A |
| S3 Ninja tmpfs | fail | 105.900 | 207.9 | N/A | N/A | N/A |

Times are median wall seconds for 30 cycles (three repeats). MinIO tmpfs passed all contracts and eight of nine repeats; final 10 MiB repeat failed with `Aws::S3::Errors::XMinioStorageFull` (minimum free drive threshold). No complete three-repeat median for that size. S3 Ninja failed range CRC32 validation and presigned GET HTTP 403 on both mounts, and all its measured workloads failed; strict integrity checks remain unchanged. MinIO source image identifies itself as DEVELOPMENT.GOGET; revision pinned by Dockerfile, not its runtime banner. s3s-fs disk uses 42.08x less idle memory than MinIO disk, but takes 3.01x/2.65x/1.25x as long for 100 KiB/1 MiB/10 MiB. The latency decision target is not met. tmpfs changes s3s-fs cycle times by -0.89%/-2.12%/-0.19%; sequential forward order prevents causal claims about other tmpfs improvements.

### Concurrency (median cycles/s, 64 cycles per repeat, three repeats)

| Workers | Disk 100 KiB | s3s-fs 100 KiB | RustFS 100 KiB | S3Mock 100 KiB | Disk 1 MiB | s3s-fs 1 MiB | RustFS 1 MiB | S3Mock 1 MiB |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 172.23 | 16.56 | 30.97 | 38.41 | 99.41 | 13.48 | 22.64 | 33.13 |
| 4 | 174.90 | 56.73 | 59.20 | 51.04 | 86.56 | 42.71 | 41.30 | 46.31 |
| 16 | 186.40 | 65.69 | 59.08 | 53.45 | 88.13 | 46.67 | 43.04 | 47.23 |
| 32 | 152.84 | 65.78 | 58.23 | 52.12 | 84.30 | 45.84 | 44.82 | 46.97 |

At 16 workers, s3s-fs small-file throughput is 3.97x its single-worker throughput, and 11.2% higher than RustFS. At 32 it plateaus. S3Mock remains narrowly ahead at 1 MiB. MinIO not included in this concurrency series. Fixed total work, shared runner and Rails/DB overhead limit interpretation; not a storage-only throughput test.

### Range diagnostic

s3s-fs disk presigned 5-byte range on a persistent HTTP connection: 0.814, 41.116, 41.927, 41.946, 42.034 ms. Fresh connections: 1.016, 0.812, 0.811, 0.856, 0.824 ms. All HTTP 206 with valid bytes. tmpfs reproduces pattern. RustFS/MinIO persistent range samples are approximately 0.6–1.8 ms. This isolates the observed delay to repeated use of a connection under this probe, not disk I/O; Nagle/delayed ACK remains a hypothesis without packet capture or server-side experiment.

### Run 3 changes (not measured yet)

Use a uniform 4 GiB tmpfs limit across all S3 arms, preserving the 1 GiB failure above. Include source-built MinIO in 1/4/16/32 concurrency. Add paired ABBA s3s-fs normal SDK settings vs http_idle_timeout=0 (explicit diagnostic only; not a proven fix or a guarantee of fresh sockets). Compare full-cycle and per-operation latency, preserving strict contracts. Other outstanding work: browser/CORS, expired signature/checksum rejection, restart persistence, 1,000/10,000 cycle endurance, real RSpec suite, repeated cold starts and exact resource accounting.

## Run 3 measured results (2026-12-01)

Source: [CI run 46676870774](https://github.com/sergii/testbench/actions/runs/46676870774), [artifact 15505002930](https://github.com/sergii/testbench/actions/runs/46676870774/artifacts/15505002930), head `75452d9e7aaef0cef8e8e0cde8c054cb172907db`. Nine of eleven sequential arms passed; only both S3 Ninja arms failed. All 20 concurrency arms and four SDK diagnostic blocks passed. MinIO with 4 GiB tmpfs now passes all contracts and repeats. S3 Ninja repeats the CRC32 error and presigned GET 403. No checksum validation is disabled.

| Arm | Status | Idle mean MiB | 100 KiB s | 1 MiB s | 10 MiB s |
|---|---|---:|---:|---:|---:|
| Disk | pass | N/A | 0.1771 | 0.3564 | 1.8097 |
| s3s-fs disk | pass | 1.544 | 1.8119 | 2.2932 | 6.4540 |
| s3s-fs tmpfs | pass | 1.768 | 1.8423 | 2.3436 | 6.4636 |
| RustFS disk | pass | 86.573 | 0.9876 | 1.4081 | 4.0348 |
| RustFS tmpfs | pass | 82.993 | 0.8500 | 1.1541 | 3.7865 |
| S3Mock disk | pass | 264.867 | 1.0213 | 1.0529 | 4.3059 |
| S3Mock tmpfs | pass | 270.833 | 1.0186 | 1.2188 | 4.3957 |
| MinIO disk | pass | 61.473 | 0.5966 | 0.8830 | 3.2849 |
| MinIO tmpfs | pass | 69.433 | 0.6192 | 0.8095 | 2.9498 |
| S3 Ninja disk | fail | 126.667 | N/A | N/A | N/A |
| S3 Ninja tmpfs | fail | 103.533 | N/A | N/A | N/A |

Median seconds per block of 30 cycles; three repeats. s3s-fs idle memory is 39.8x smaller than MinIO disk. No meaningful speed gain for s3s-fs tmpfs. MinIO 4 GiB tmpfs is now functional but is not a production durability recommendation.

### Concurrency (median cycles/s, 64 cycles per repeat, three repeats, default SDK)

| Workers | Disk 100 KiB | s3s-fs 100 KiB | RustFS 100 KiB | S3Mock 100 KiB | MinIO 100 KiB | Disk 1 MiB | s3s-fs 1 MiB | RustFS 1 MiB | S3Mock 1 MiB | MinIO 1 MiB |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 167.34 | 16.39 | 28.88 | 31.00 | 52.53 | 93.61 | 12.81 | 21.14 | 28.56 | 35.78 |
| 4 | 174.55 | 57.47 | 54.40 | 45.80 | 68.13 | 88.67 | 37.36 | 40.42 | 47.00 | 52.20 |
| 16 | 175.15 | 64.90 | 53.54 | 47.87 | 66.08 | 82.93 | 39.82 | 40.09 | 43.47 | 47.92 |
| 32 | 155.07 | 62.60 | 52.01 | 46.45 | 57.54 | 82.01 | 42.65 | 41.71 | 43.57 | 45.79 |

### SDK connection diagnostic (ABBA, 64 cycles per repeat, three repeats)

| Mode | 100 KiB block seconds | 100 KiB cycles/s | 100 KiB range mean ms | 1 MiB block seconds | 1 MiB cycles/s | 1 MiB range mean ms |
|---|---:|---:|---:|---:|---:|---:|
| Normal A1 | 3.9155 | 16.35 | 42.762 | 4.8316 | 13.25 | 42.702 |
| Zero B1/B2 (unordered) | 1.3022 | 49.15 | 2.308 | 2.3648 | 27.06 | 2.437 |
| Zero B2/B1 (unordered) | 1.2915 | 49.56 | 2.345 | 2.3645 | 27.07 | 2.443 |
| Normal A2 | 3.9438 | 16.23 | 42.792 | 4.9976 | 12.81 | 43.024 |

A/B block order is defined in the workflow; artifact directory IDs are random, so the individual A1/A2 labels above identify the two A blocks without asserting their temporal order. Values are medians across three repeats; range values are medians of repeat means. Mean of the two block medians: 100 KiB range 42.777 -> 2.3265 ms (18.39x), cycle throughput 16.29 -> 49.355 (3.03x); 1 MiB throughput 13.03 -> 27.065 (2.08x). All twelve contracts passed in each diagnostic block. This confirms a client-side mitigation, not the precise server/TCP root cause. The raw persistent Net::HTTP probe does not use this SDK setting; it is a different experiment. Do not deploy this setting globally: fresh connections can cost more with remote TLS endpoints. Comparison against MinIO under identical zero-idle conditions remains unmeasured. The default-SDK sequential 10% regression target is still not met.

## Run 4 plan (not measured yet)

A dedicated PR workflow runs 1,000 and 10,000 fixed-total synthetic 100 KiB PDF cycles with 16 workers, one repeat each, on disk, s3s-fs, RustFS, S3Mock and source-built MinIO. The normal and zero-idle SDK modes use separate fresh matrix invocations; both modes apply to every S3 arm to avoid unfair comparison. Run all arms on one runner, maintain strict integrity checks, preserve raw per-operation samples. Also run 1,000 1 MiB cycles with one worker for both modes; this is a separate size/concurrency workload. Default SDK behavior remains unchanged. Planned total if all arms complete: (1,000 + 10,000 + 1,000) x 5 x 2 = 120,000 PDF cycles / 600,000 timed operations, excluding warmups/contracts. Large samples are bounded by the existing 1,200-second per-arm timeout. This is endurance evidence, not leak-proofing or a full RSpec suite. No S3 Ninja in the endurance series because it fails strict contracts reproducibly; its failure remains documented. Other open work: browser/CORS, checksum rejection/expiry, restart persistence and full RSpec A/B.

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

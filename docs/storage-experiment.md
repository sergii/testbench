# PostgreSQL storage experiment

Use a separate disposable Compose project on port 55433. The ordinary development and test databases on port 55432 are not stopped, reset or deleted. Each block initializes a new database from the same schema outside the timer. Only the benchmark-created project and its volume are removed on block completion or ordinary interruption. Do not run multiple experiments concurrently on port 55433.

```sh
bin/setup
bin/benchmark-storage synthetic-db 1000 3
bin/benchmark-storage synthetic-factories 100 3
bin/benchmark-storage fast 100 3
```

For fast, the example count argument is ignored. Each run uses a fresh RSpec process. The four blocks use disk, tmpfs, tmpfs, disk order (ABBA), one warmup and the requested measured runs per block. The script prints and saves two matched comparisons rather than pooling unrelated workloads. The disk arm uses a fresh named Docker volume; the tmpfs arm uses a 1 GiB memory-backed mount in the Linux Docker host/VM. Both use the identical PostgreSQL image and default durability, including fsync, synchronous_commit and full_page_writes. tmpfs is volatile across container shutdown. The experiment verifies the actual PGDATA filesystem, image, selected settings and other recorded environment fields before comparing. It does not claim tmpfs is equivalent to durable storage.

Avoid unrelated processes, and stop ordinary application usage during measurement. CI uses a separate job on one runner for both arms. Results are specific to that runner. PostgreSQL settings and hardware can vary between runners. ABBA reduces order effects but does not eliminate them. This tests warm process-level repeated workload execution, not cold physical I/O, power-loss safety, or production durability. Linux tmpfs can use swap; on macOS it is in Docker's Linux VM, not a native macOS RAM disk. Local execution and 10,000 examples are not established by the CI experiment.

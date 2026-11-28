# PostgreSQL single-setting tuning

The storage runner also supports four single-setting ABBA comparisons, using a fresh named disk volume for both arms and the same PostgreSQL image. Each block has one warmup and the requested number of measured samples. The candidate uses exactly one postgres -c argument. No change to ordinary compose.yml or the database at port 55432.

| Setting | Baseline | Candidate | Consequence |
|---|---|---|---|
| fsync | on | off | Crash can corrupt the database; disposable tests only |
| synchronous_commit | on | off | Recent acknowledged transactions may be lost after crash |
| full_page_writes | on | off | Torn-page protection is reduced; unsafe for production |
| shared_buffers | 128 MB | 256 MB | More memory; durability unchanged |

```sh
bin/benchmark-storage --setting fsync synthetic-db 1000 3
bin/benchmark-storage --setting synchronous_commit synthetic-db 1000 3
bin/benchmark-storage --setting full_page_writes synthetic-db 1000 3
bin/benchmark-storage --setting shared_buffers synthetic-db 1000 3
```

The comparator validates the effective PostgreSQL settings from pg_settings (shared_buffers expressed in 8 KiB blocks), not just the configuration file. It rejects changes in other captured settings, image, workload, seed, example IDs, runtime or filesystem. The baseline must have all three durability settings on; the shared_buffers test expects the standard 128 MB default. CI runs each setting on a separate runner but compares both arms of each experiment on the same runner; do not directly compare absolute times across matrix jobs.

Transactional RSpec examples are mostly rolled back, not committed. Therefore fsync and synchronous_commit may have little effect in this workload; a commit-heavy experiment is necessary before drawing conclusions about transaction durability performance. full_page_writes also depends on checkpoints. These results only characterize the measured workload. No tuning is enabled by default, and no speedup is claimed before measurements.

The first shared_buffers run was rejected because automatic wal_buffers sizing also changed. The comparator now permits only the exact expected derived 512 to 1024 WAL-block change (4 to 8 MiB) for the 128 to 256 MiB shared_buffers experiment, or unchanged WAL buffers. This measures the configuration knob including its automatic dependent effect, not isolated buffer-pool size. See https://www.postgresql.org/docs/current/runtime-config-wal.html. All unrelated captured changes remain rejected.

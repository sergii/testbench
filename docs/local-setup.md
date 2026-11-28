# Local setup

On macOS, clone the repository, switch to the baseline branch and run:

```sh
bin/setup
bin/dev
```

Setup checks Xcode Command Line Tools, Homebrew, the exact Ruby version in .ruby-version, Bundler, libpq, Docker Compose and Chrome. It reuses existing Ruby runtimes (active Ruby, mise or rbenv) and installs missing packages. Apple Command Line Tools and Docker Desktop first-run dialogs require user interaction; complete them and rerun. Linux is supported with preinstalled Ruby, Docker Compose, Chrome and native build dependencies. Setup does not install Linux OS packages.

Setup is repeatable: it skips installed packages and gems, uses Docker Compose's existing persistent volume, runs db:prepare instead of db:reset, and loads development seeds using find_or_create_by!. It does not change the global Ruby version, update the full workstation, or remove database volumes. A database URL or non-default host, port or user is rejected for local safety. Run setup again after pulling migrations or dependency changes. If ruby-build does not know the pinned version, update that package explicitly as instructed.

Open http://localhost:3000. Tests do not require bin/dev.

```sh
bin/test
bin/test fast
bin/test selenium
bin/test gherkin
bin/test unit
bin/test models
bin/test requests
bin/test queries
bin/test rack
bin/test spec/features/deal_pipeline.feature --format documentation
bin/test --seed 42 --profile 10
```

All test profiles use RSpec, and Selenium/Turnip run headless Chrome. The default seed is 12345. bin/test runs the selected suite without installing dependencies or migrating databases, and propagates RSpec's exit status. Run bin/setup if the database or dependencies are not ready. The Rails suite fails before running examples if persistent records are found in the test database. Demo seeds are development-only.

If you ran an older version and your test database contains demo records, explicitly rebuild only the disposable test database:

```sh
bin/setup --reset-test
bin/test
```

This deletes all records in testbench_test but preserves testbench_development and the Docker volume. Normal bin/setup never drops a database.

```sh
mkdir -p benchmarks/results
bin/test --format progress --format json --out benchmarks/results/local.json
docker compose ps
docker compose exec -T postgres psql -U testbench -d testbench_test -c "SELECT version();"
docker compose stop
```

Do not run docker compose down -v unless you intend to delete this lab's database. Setup and test scripts do not tune PostgreSQL. For troubleshooting capture git rev-parse HEAD, Ruby version, Docker Compose status, browser version and the failure output without credentials.

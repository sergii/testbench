# Local setup on macOS

Install Git, Homebrew, a Ruby version manager, Docker Desktop and Google Chrome. Rails runs on macOS, PostgreSQL in Docker. Node.js is not required.

```sh
git clone https://github.com/sergii/testbench.git
cd testbench
git switch phase-00/crm-baseline
cat .ruby-version
ruby -v
bundle -v
docker info
docker compose version
```

Use the Ruby version in .ruby-version (rbenv install -s 4.0.10, or mise install ruby@4.0.10). If pg requires native headers, install libpq with Homebrew and run bundle config set --local build.pg "--with-pg-config=$(brew --prefix libpq)/bin/pg_config".

```sh
bin/setup
bin/rails db:seed
docker compose ps
bin/rails server
```

Open http://localhost:3000. In another terminal in the repository:

```sh
RAILS_ENV=test bin/rails db:prepare
bundle exec rspec --tag '~js' --seed 12345
bundle exec rspec spec/system --tag js --seed 12345
bundle exec rspec spec/features --seed 12345
bundle exec rspec --seed 12345
```

Chrome runs headless; Selenium Manager selects a compatible driver. For a pure Ruby run use bundle exec rspec spec/unit.

To inspect PostgreSQL, run docker compose exec -T postgres psql -U testbench -d testbench_test -c "SELECT version();" and docker compose logs postgres. To stop without deleting data run docker compose stop. To restart run docker compose up -d --wait. Never run docker compose down -v unless you intend to delete this lab's database volume.

For troubleshooting, capture git rev-parse HEAD, ruby -v, bundle -v, docker compose ps, Chrome version and complete failure output. Do not publish credentials or unrelated environment variables. Lockfile and generated schema should be committed after validation before any timed comparison.

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  01-ra)
    files="$(git ls-files 'spec/features/*.feature')"
    test -n "$files"
    printf '%s\n' "$files"
    echo "Specification inventory only; no independent requirements validation."
    ;;
  03-ca)
    git ls-files -z '*.rb' | xargs -0 -r -n 1 ruby -c
    for file in bin/setup bin/test bin/dev bin/benchmark bin/lib/environment.sh; do
      bash -n "$file"
    done
    ;;
  05-sa)
    BUNDLE_FROZEN=true bundle check
    git diff --exit-code -- Gemfile.lock
    echo "Locked dependencies available; no supply-chain security or provenance claim."
    ;;
  02-aa|04-bv-gherkin|04-bv-browser|04-iv)
    # Only run Compose lifecycle operations on an ephemeral GitHub runner.
    test "${GITHUB_ACTIONS:-}" = true
    test "${RUNNER_ENVIRONMENT:-}" = github-hosted
    cleanup() {
      docker compose down -v || true
    }
    trap cleanup EXIT
    export RAILS_ENV=test
    bin/setup
    case "$1" in
      02-aa) bin/rails zeitwerk:check ;;
      04-bv-gherkin) bin/test gherkin ;;
      04-bv-browser) bin/test selenium ;;
      04-iv) bin/test fast ;;
    esac
    git diff --exit-code -- Gemfile.lock
    ;;
  *) echo "Unknown check" >&2; exit 2 ;;
esac

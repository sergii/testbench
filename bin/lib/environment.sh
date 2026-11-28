# Shared environment helpers. Source this file from the executable scripts.
log() { printf '\n==> %s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }

load_brew_path() {
  if ! has brew; then
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
      if [ -x "$candidate" ]; then
        eval "$("$candidate" shellenv)"
        break
      fi
    done
  fi
}

ruby_matches() {
  has ruby && [ "$(ruby -e 'print RUBY_VERSION' 2>/dev/null)" = "$required_ruby" ]
}

activate_ruby() {
  load_brew_path
  ruby_matches && return 0

  # Reuse an installed runtime without changing the global Ruby version.
  if has mise; then
    ruby_home="$(mise where "ruby@$required_ruby" 2>/dev/null)" || ruby_home=""
    if [ -n "$ruby_home" ] && [ -x "$ruby_home/bin/ruby" ]; then
      export PATH="$ruby_home/bin:$PATH"
      ruby_matches && return 0
    fi
  fi

  if has rbenv; then
    ruby_home="$(RBENV_VERSION="$required_ruby" rbenv prefix 2>/dev/null)" || ruby_home=""
    if [ -n "$ruby_home" ] && [ -x "$ruby_home/bin/ruby" ]; then
      export RBENV_VERSION="$required_ruby"
      export PATH="$ruby_home/bin:$PATH"
      ruby_matches && return 0
    fi
  fi
  return 1
}

guard_local_database() {
  [ -z "${DATABASE_URL:-}" ] || die "Unset DATABASE_URL before using the local TestBench scripts."
  [ "${TESTBENCH_DB_HOST:-127.0.0.1}" = "127.0.0.1" ] || die "TESTBENCH_DB_HOST must be 127.0.0.1 for the local baseline."
  case "${TESTBENCH_DB_PORT:-55432}" in
    55432) ;;
    55433)
      [ "${TESTBENCH_EXPERIMENT_DB:-}" = "1" ] || die "Port 55433 is reserved for bin/benchmark-storage."
      case "${COMPOSE_PROJECT_NAME:-}" in testbench-storage-*) ;; *) die "Missing isolated experiment project." ;; esac
      ;;
    *) die "Use port 55432 for the local baseline or the dedicated storage experiment." ;;
  esac
  [ "${TESTBENCH_DB_USER:-testbench}" = "testbench" ] || die "TESTBENCH_DB_USER must be testbench for the local baseline."
  guard_parallel_database
}

guard_parallel_database() {
  if [ -n "${TESTBENCH_PARALLEL_DB:-}" ]; then
    [ "${TESTBENCH_DB_PORT:-55432}" = 55433 ] && [ "${TESTBENCH_EXPERIMENT_DB:-}" = 1 ] || die "Parallel database requires isolated experiment."
    case "${COMPOSE_PROJECT_NAME:-}" in testbench-storage-parallel-*) ;; *) die "Invalid parallel project." ;; esac
    case "$TESTBENCH_PARALLEL_DB" in testbench_parallel_[1-9]|testbench_parallel_1[0-6]) ;; *) die "Invalid parallel database name." ;; esac
  fi
}

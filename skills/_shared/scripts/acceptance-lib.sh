#!/usr/bin/env bash
# Shared definitions for acceptance tests (skills/_shared/acceptance-tests.md).
# Sourced by the SessionStart status hook and acceptance-diff.sh.

# A file is pending while it carries the runner's expected-failure marker.
# shellcheck disable=SC2034  # used by the scripts that source this file
PENDING_RE='test\.fail\(|\.failing\(|\.fails\(|xfail|#\[ignore|\.skip\(|t\.Skip\('

# Tracked acceptance test files, one per line.
acceptance_files() {
  git ls-files 2>/dev/null | grep -E '(^|/)acceptance/[^/]+$'
}

# Feature slug for an acceptance file: tests/acceptance/test_csv_export.py
# and e2e/acceptance/csv-export.spec.ts both give csv-export.
acceptance_slug() {
  local b
  b=$(basename "$1")
  b=${b%%.*}
  b=${b#test_}
  b=${b%_test}
  printf '%s\n' "$b" | tr '_' '-'
}

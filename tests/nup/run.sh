#!/usr/bin/env bash
# Usage: tests/nup/run.sh PATH_TO_BINARY
# Each app must reach its number of passed tests with none failed. The other
# tests of an app are shapes the runner refuses on purpose.
set -uo pipefail
bin="$1"
root="$(cd "$(dirname "$0")/../.." && pwd)"
status=0
check() { # APP EXPECTED_PASSED [OPTIONS...]
  local app="$1" expected="$2" out
  shift 2
  out="$("$bin" test "$app" "$@" --bc-version 29 2>&1 | tr -d '\r')"
  if grep -Eq "^ +passed +$expected( |$)" <<< "$out" && grep -Eq '^ +failed +0( |$)' <<< "$out"; then
    echo "ok: $(basename "$app") ($expected passed)"
  else
    echo "$out"
    echo "::error::$(basename "$app"): expected $expected passed, 0 failed"
    status=1
  fi
}
cd "$root" || exit 2
# The dependency lies outside the app folder: the runner compiles a plain
# folder inside it into the app itself.
work="$(mktemp -d work.XXXXXX)"
trap 'rm -rf "$work"' EXIT
removed=10194-transferfields-removed-text-code
cp -r "tests/nup/$removed" "$work/"
mv "$work/$removed/deps" "$work/deps"
check "$work/$removed" 9 --dep "$work/deps/other"
check tests/nup/8080-report-inherent-permissions 5
check tests/nup/page-flowfields-after-find 3
check tests/neighbors/relation-lookup-close-list 5
exit $status

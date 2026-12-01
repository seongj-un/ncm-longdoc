#!/usr/bin/env bash
# Local marketplace install test. Needs the `claude` CLI; no model call, no login.
# Uses a temporary HOME so the real Claude settings are untouched.
#   usage: bash tests/test_install.sh
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
if ! command -v claude >/dev/null 2>&1; then
  echo "SKIP: claude CLI not found"
  exit 0
fi
FAIL=0
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1"; }
pass() { printf 'ok: %s\n' "$1"; }

TMPH=$(mktemp -d "${TMPDIR:-/tmp}/ncm-home.XXXXXX")
trap 'rm -rf "$TMPH"' EXIT
export HOME="$TMPH"

if claude plugin validate "$HERE" >"$TMPH/validate.txt" 2>&1; then pass "validate"; else fail "validate"; cat "$TMPH/validate.txt"; fi

if claude plugin marketplace add "$HERE" >"$TMPH/add.txt" 2>&1; then pass "marketplace add"; else fail "marketplace add"; cat "$TMPH/add.txt"; fi
if claude plugin install ncm-longdoc@ncm-longdoc >"$TMPH/install.txt" 2>&1; then pass "install ncm-longdoc@ncm-longdoc"; else fail "install"; cat "$TMPH/install.txt"; fi

claude plugin list >"$TMPH/list.txt" 2>&1
if grep -q 'ncm-longdoc@ncm-longdoc' "$TMPH/list.txt" && grep -qi 'enabled' "$TMPH/list.txt"; then pass "plugin list shows it enabled"; else fail "plugin list"; cat "$TMPH/list.txt"; fi

claude plugin details ncm-longdoc >"$TMPH/details.txt" 2>&1
if grep -q 'write' "$TMPH/details.txt"; then pass "details lists the write skill"; else fail "details: skill write"; cat "$TMPH/details.txt"; fi
for agent in section-gist section-writer consistency-reviewer; do
  if grep -q "$agent" "$TMPH/details.txt"; then pass "details lists agent $agent"; else fail "details: agent $agent"; fi
done

printf '%s failure(s)\n' "$FAIL"
[ "$FAIL" -eq 0 ]

#!/usr/bin/env bash
# Pure-shell tests for scripts/ncm.sh. No bats needed. Usage: bash tests/test_ncm.sh
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
NCM="$HERE/scripts/ncm.sh"
PASS=0
FAIL=0
WORK=$(mktemp -d "${TMPDIR:-/tmp}/ncm-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1

ok() { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1"; }
eq() { # <name> <expected> <actual>
  if [ "$2" = "$3" ]; then ok; else bad "$1"; printf '  expected: %s\n  actual:   %s\n' "$2" "$3"; fi
}
has() { # <name> <needle> <haystack>
  case "$3" in *"$2"*) ok ;; *) bad "$1"; printf '  missing: %s\n  in: %s\n' "$2" "$3" ;; esac
}
lacks() {
  case "$3" in *"$2"*) bad "$1"; printf '  unexpected: %s\n' "$2" ;; *) ok ;; esac
}

write_plan() { # <run-dir>
  cat > "$1/plan.md" <<'EOF'
# 테스트 문서

목적: 시험

### s01 | 배경
- 개념: 배경

### s02 | 설계
- 개념: 설계

### s03 | 운영
- 개념: 운영
EOF
}

# --- init ---
D=$("$NCM" init --levels 3 run1)
eq "init prints run dir" ".ncm/run1" "$D"
if [ -d "$D/L2" ] && [ -d "$D/L3" ] && [ -d "$D/L4" ]; then ok; else bad "init creates folders"; fi
eq "init stores levels" "levels=3" "$(cat "$D/meta")"
if cmp -s "$D/style.md" "$HERE/skills/write/references/korean-style.md"; then ok; else bad "init copies the style guide into the run folder"; fi
if cmp -s "$D/plan-format.md" "$HERE/skills/write/references/plan-format.md"; then ok; else bad "init copies plan-format.md into the run folder"; fi
if "$NCM" init --lang nosuch x2 >/dev/null 2>&1; then bad "unknown language rejected"; else ok; fi
if "$NCM" init --lang '../x' x3 >/dev/null 2>&1; then bad "language with a path rejected"; else ok; fi
"$NCM" init --levels 4 run1 >/dev/null
eq "init on an existing run keeps its levels" "levels=3" "$(cat "$D/meta")"
if "$NCM" init --levels 5 x >/dev/null 2>&1; then bad "levels 5 rejected"; else ok; fi
if "$NCM" init '../evil' >/dev/null 2>&1; then bad "run-id with slash rejected"; else ok; fi
if "$NCM" init '.hidden' >/dev/null 2>&1; then bad "run-id with leading dot rejected"; else ok; fi

# --- ids / title ---
write_plan "$D"
eq "ids in plan order" "s01
s02
s03" "$("$NCM" ids "$D")"
eq "title" "테스트 문서" "$("$NCM" title "$D")"

# --- missing ---
eq "missing L2 lists all" "s01
s02
s03" "$("$NCM" missing "$D" L2)"
printf '요지1\n' > "$D/L2/s01.md"
: > "$D/L2/s02.md"   # empty file counts as missing
eq "missing L2 skips existing, keeps empty" "s02
s03" "$("$NCM" missing "$D" L2)"

# --- assemble: order, fallback, missing marker ---
printf '## 배경\n\n배경 본문입니다.\n\n\n' > "$D/L3/s01.md"
printf '요지3\n' > "$D/L2/s03.md"
# s02 has no L3 and an empty L2 -> missing marker; s03 has only L2 -> failure marker + gist
"$NCM" assemble "$D" out.md
OUT=$(cat out.md)
has "assemble title" "# 테스트 문서" "$OUT"
has "assemble body" "배경 본문입니다." "$OUT"
has "assemble s02 heading kept" "## 설계" "$OUT"
has "assemble missing marker" "<!-- ncm: 섹션 누락 -->" "$OUT"
has "assemble failure marker" "<!-- ncm: 생성 실패 -->" "$OUT"
has "assemble gist in place of body" "요지3" "$OUT"
POS1=$(grep -n '^## 배경' out.md | cut -d: -f1)
POS2=$(grep -n '^## 설계' out.md | cut -d: -f1)
POS3=$(grep -n '^## 운영' out.md | cut -d: -f1)
if [ "$POS1" -lt "$POS2" ] && [ "$POS2" -lt "$POS3" ]; then ok; else bad "sections in plan order"; fi
eq "failed lists sections without a body" "s02
s03" "$("$NCM" failed "$D")"
if [ ! -e out.md.ncm-tmp ]; then ok; else bad "no temp file left"; fi

# --- assemble follows plan order, not file order ---
printf '## 운영\n\n운영 본문.\n' > "$D/L3/s03.md"
printf '## 설계\n\n설계 본문.\n' > "$D/L3/s02.md"
"$NCM" assemble "$D" out.md
OUT=$(cat out.md)
lacks "no markers once all bodies exist" "<!-- ncm:" "$OUT"
eq "failed is empty when complete" "" "$("$NCM" failed "$D")"
LAST=$(grep -v '^$' out.md | tail -n 1)
eq "last line is the last section" "운영 본문." "$LAST"
# sections are separated by exactly one blank line
BLANKRUNS=$(awk 'BEGIN{b=0;m=0} /^$/ {b++; if (b>m) m=b; next} {b=0} END{print m}' out.md)
eq "no run of blank lines longer than one" "1" "$BLANKRUNS"

# --- resume: existing files are skipped ---
eq "missing L3 empty when all exist" "" "$("$NCM" missing "$D" L3)"
rm "$D/L3/s02.md"
eq "missing L3 reports only the removed section" "s02" "$("$NCM" missing "$D" L3)"

# --- levels 4 ---
D4=$("$NCM" init --levels 4 run4)
write_plan "$D4"
cat > "$D4/L3/s01.md" <<'EOF'
## 배경

- p01: 문제 정의
- p02: 현황
EOF
printf '문제 정의 문단입니다.\n' > "$D4/L4/s01-p01.md"
eq "missing L4 lists the unwritten paragraph" "s01-p02" "$("$NCM" missing "$D4" L4)"
"$NCM" assemble "$D4" out4.md
OUT4=$(cat out4.md)
has "L4 heading from outline" "## 배경" "$OUT4"
has "L4 paragraph body" "문제 정의 문단입니다." "$OUT4"
has "L4 failed paragraph shows outline" "현황" "$OUT4"
has "L4 failed paragraph marked" "<!-- ncm: 생성 실패 -->" "$OUT4"
has "L4 section without outline gets missing marker" "<!-- ncm: 섹션 누락 -->" "$OUT4"
has "failed lists the paragraph" "s01-p02" "$("$NCM" failed "$D4")"

# --- assemble refuses a plan without sections ---
D0=$("$NCM" init empty)
printf '# 빈 계획\n' > "$D0/plan.md"
if "$NCM" assemble "$D0" out0.md >/dev/null 2>&1; then bad "empty plan rejected"; else ok; fi
if [ ! -e out0.md ]; then ok; else bad "no output for an empty plan"; fi

# --- timing summary ---
"$NCM" mark "$D" L1 start
"$NCM" mark "$D" L1 end
"$NCM" mark "$D" L2 start
"$NCM" mark "$D" L2 end 3
"$NCM" mark "$D" L3 start
"$NCM" mark "$D" L3 end 3
S=$("$NCM" summary "$D" out.md)
has "summary section count" "섹션 3개" "$S"
has "summary stages" "L1 0s, L2 0s, L3 0s" "$S"
has "summary calls" "호출 6회" "$S"
has "summary out" "출력: out.md" "$S"
"$NCM" fixed "$D" 2
has "summary reports fixed sections" "고친 섹션 2개" "$("$NCM" summary "$D")"
if "$NCM" fixed "$D" many >/dev/null 2>&1; then bad "non-numeric fixed count rejected"; else ok; fi
if "$NCM" mark "$D" L1 pause >/dev/null 2>&1; then bad "bad mark event rejected"; else ok; fi

printf '%s passed, %s failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]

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
if cmp -s "$D/worker-rules.md" "$HERE/skills/write/references/worker-rules.md"; then ok; else bad "init copies worker-rules.md into the run folder"; fi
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


# --- count: characters, not bytes; whitespace included ---
printf '가나다 abc\n' > cnt.txt
eq "count counts characters including space and newline" "8" "$("$NCM" count cnt.txt)"
printf '😀한\n' > cnt2.txt
eq "count handles 4-byte characters" "3" "$("$NCM" count cnt2.txt)"
: > cnt3.txt
eq "count of an empty file" "0" "$("$NCM" count cnt3.txt)"
if "$NCM" count nosuch.txt >/dev/null 2>&1; then bad "count of a missing file fails"; else ok; fi

# --- targets and sizes ---
DT=$("$NCM" init sizes1)
cat > "$DT/plan.md" <<'EOF'
# 분량 시험

- 전체 목표 3,000자

### s01 | 첫째
- 개념: a
- 목표 분량: 1,000자

### s02 | 둘째
- 개념: b
- 목표 분량: 약 2000자
EOF
eq "targets parse commas and 약" "s01 1000
s02 2000" "$("$NCM" targets "$DT" 2>/dev/null)"
WARN=$("$NCM" targets "$DT" 2>&1 >/dev/null)
eq "targets silent when the sum matches the total" "" "$WARN"
sed -i.bak 's/전체 목표 3,000자/전체 목표 4,000자/' "$DT/plan.md"; rm -f "$DT/plan.md.bak"
WARN=$("$NCM" targets "$DT" 2>&1 >/dev/null)
has "targets warns when the sum is off the total" "95~105%" "$WARN"
sed -i.bak 's/전체 목표 4,000자/전체 목표 3,100자/' "$DT/plan.md"; rm -f "$DT/plan.md.bak"
eq "targets accepts a sum within 5 percent" "" "$("$NCM" targets "$DT" 2>&1 >/dev/null)"
awk 'BEGIN{for(i=0;i<1000;i++)printf "가"}' > "$DT/L3/s01.md"        # 1000 chars = 100%
awk 'BEGIN{for(i=0;i<2400;i++)printf "나"}' > "$DT/L3/s02.md"        # 2400 chars = 120%
SZ=$("$NCM" sizes "$DT")
has "sizes marks the on-target section" "s01 actual=1000 target=1000 ratio=100% ok" "$SZ"
has "sizes marks an over-length section" "s02 actual=2400 target=2000 ratio=120% over" "$SZ"
has "sizes total line" "total actual=3400 target=3000 ratio=113%" "$SZ"
awk 'BEGIN{for(i=0;i<1150;i++)printf "가"}' > "$DT/L3/s01.md"        # 115% is still ok
awk 'BEGIN{for(i=0;i<1699;i++)printf "나"}' > "$DT/L3/s02.md"        # 84% is under
SZ=$("$NCM" sizes "$DT")
has "sizes: exactly 115% is ok" "s01 actual=1150 target=1000 ratio=115% ok" "$SZ"
has "sizes: 84% is under" "ratio=84% under" "$SZ"
: > "$DT/L3/s02.md"
has "sizes: an empty section is missing" "s02 actual=0 target=2000 ratio=0% missing" "$("$NCM" sizes "$DT")"
DN=$("$NCM" init sizes2)
printf '# 목표 없음\n\n### s01 | 첫째\n- 개념: a\n' > "$DN/plan.md"
if "$NCM" targets "$DN" >/dev/null 2>&1; then bad "targets rejects a section without a target"; else ok; fi

# --- notes: collected per section, counted, optional appendix ---
DM=$("$NCM" init notes1)
write_plan "$DM"
printf '## 배경\n\n배경 본문입니다.\n' > "$DM/L3/s01.md"
printf '## 설계\n\n설계 본문입니다.\n' > "$DM/L3/s02.md"
printf '## 운영\n\n운영 본문입니다.\n' > "$DM/L3/s03.md"
printf -- '- 2025년 점유율 수치는 출처 확인이 필요합니다\n- 정책 시행일 확인\n' > "$DM/notes/s02.md"
printf 'not a list line\n' > "$DM/notes/s03.md"
eq "notes counts only list lines" "2" "$("$NCM" notes "$DM")"
NOTES=$(cat "$DM/notes.md")
has "notes groups by section title" "## 설계" "$NOTES"
lacks "notes skips sections without items" "## 운영" "$NOTES"
"$NCM" assemble "$DM" outn.md 2>/dev/null
lacks "document body has no notes by default" "출처 확인이 필요합니다" "$(cat outn.md)"
"$NCM" assemble "$DM" outn2.md --notes-appendix 2>/dev/null
has "appendix lists the notes" "## 부록: 확인 필요 항목" "$(cat outn2.md)"
has "appendix carries the item" "정책 시행일 확인" "$(cat outn2.md)"
has "summary reports the notes" "확인 필요 2건" "$("$NCM" summary "$DM")"
if "$NCM" assemble "$DM" outn3.md --bogus >/dev/null 2>&1; then bad "assemble rejects an unknown option"; else ok; fi

# --- lint: leftover internal wording is warned about, never fatal ---
printf '# 문서\n\n## 배경\n\n이 부분은 확인 필요입니다.\n용어집에 따라 씁니다.\nplan.md를 보세요.\ns03 섹션과 이어집니다.\n정상 문장입니다.\n' > lint1.md
LINT=$("$NCM" lint lint1.md; echo "rc=$?")
has "lint warns" "경고:" "$LINT"
has "lint counts the matching lines" "4줄" "$LINT"
has "lint exits 0" "rc=0" "$LINT"
printf '# 문서\n\n서비스 s3 버킷과 css03 클래스를 씁니다. 상태 s1.\n' > lint2.md
eq "lint ignores s3, css03 and s1" "" "$("$NCM" lint lint2.md)"
printf '# 문서\n\n깨끗한 문장입니다.\n' > lint3.md
eq "lint is silent on a clean file" "" "$("$NCM" lint lint3.md)"
LW=$("$NCM" assemble "$DM" outl.md 2>&1 >/dev/null)
eq "assemble stays silent on a clean document" "" "$LW"
printf '## 배경\n\n여기에 확인 필요 표시가 남았습니다.\n' > "$DM/L3/s01.md"
LW=$("$NCM" assemble "$DM" outl.md 2>&1 >/dev/null)
has "assemble warns about leftover wording" "경고:" "$LW"
if [ -s outl.md ]; then ok; else bad "assemble still writes the file when it warns"; fi

# --- phase: one call per stage change ---
DP=$("$NCM" init phase1)
write_plan "$DP"
eq "phase opens the first stage" "open L1" "$("$NCM" phase "$DP" L1)"
PH=$("$NCM" phase "$DP" L2 0)
has "phase closes the previous stage" "closed L1 calls=0" "$PH"
has "phase lists the L2 work" "todo L2: s01 s02 s03" "$PH"
printf '요지1\n' > "$DP/L2/s01.md"
PH=$("$NCM" phase "$DP" L3 1)
has "phase closes L2 with its call count" "closed L2 calls=1" "$PH"
has "phase reports what L2 left missing" "missing L2: s02 s03" "$PH"
has "phase lists the L3 work" "todo L3: s01 s02 s03" "$PH"
printf '## 배경\n\n본문입니다.\n' > "$DP/L3/s01.md"
printf -- '- 확인할 항목\n' > "$DP/notes/s01.md"
PH=$("$NCM" phase "$DP" review 3)
has "phase closes L3" "closed L3 calls=3" "$PH"
has "phase reports what L3 left missing" "missing L3: s02 s03" "$PH"
has "phase prints the sizes" "s01 actual=" "$PH"
has "phase prints the notes count" "notes: 1" "$PH"
has "phase opens a named stage" "open review" "$PH"
PH=$("$NCM" phase "$DP" end 2)
has "phase end closes the open stage" "closed review calls=2" "$PH"
lacks "phase end opens nothing" "open" "$PH"
has "summary sums the calls recorded by phase" "호출 6회" "$("$NCM" summary "$DP")"
if "$NCM" phase "$DP" 'bad stage' >/dev/null 2>&1; then bad "phase rejects a stage name with a space"; else ok; fi
if "$NCM" phase "$DP" L2 many >/dev/null 2>&1; then bad "phase rejects a non-numeric call count"; else ok; fi

# --- context: one file per worker kind ---
"$NCM" context "$DP" > /dev/null
CG=$(cat "$DP/ctx-gist.md")
CW=$(cat "$DP/ctx-write.md")
has "ctx-gist carries the plan" "# 테스트 문서" "$CG"
has "ctx-gist carries the style guide" "문체" "$CG"
lacks "ctx-gist has no gists" "의 요지 >>>" "$CG"
has "ctx-write carries the plan" "# 테스트 문서" "$CW"
has "ctx-write carries an existing gist" "<<< 섹션 s01의 요지 >>>" "$CW"
has "ctx-write carries the gist text" "요지1" "$CW"
lacks "ctx-write skips a missing gist" "섹션 s02의 요지" "$CW"

printf '%s passed, %s failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]

#!/usr/bin/env bash
# ncm-longdoc helper: run folder, resume checks, assembly and timing.
# No dependencies beyond bash (3.2+), awk, sed, date, wc: runs on macOS and Linux.
#
# Run folder layout (created under the current directory):
#   .ncm/<run-id>/plan.md        L1 plan (written by the main session)
#   .ncm/<run-id>/L2/<id>.md     section gists
#   .ncm/<run-id>/L3/<id>.md     section bodies (levels 4: paragraph outlines)
#   .ncm/<run-id>/L4/<id>-<p>.md paragraph bodies (levels 4 only)
#   .ncm/<run-id>/draft.md       assembled draft handed to the reviewer
#   .ncm/<run-id>/review.json    reviewer output
#   .ncm/<run-id>/meta           key=value (levels)
#   .ncm/<run-id>/timing.log     epoch<TAB>stage<TAB>start|end<TAB>agent calls
#
# plan.md contract (parsed here):
#   first line starting with "# "  -> document title
#   lines "### <id> | <section title>" where <id> matches s[0-9]+ -> section list, in order
# Level 4 outline contract: L3/<id>.md has one heading line ("## ...") and
#   lines "- <pid>: <paragraph outline>" where <pid> matches p[0-9]+.

set -eu

FAIL_MARK='<!-- ncm: 생성 실패 -->'
MISSING_MARK='<!-- ncm: 섹션 누락 -->'

die() { printf 'ncm.sh: %s\n' "$*" >&2; exit 2; }

usage() {
  cat >&2 <<'EOF'
usage: ncm.sh <command> ...
  init [--levels 2|3|4] [--lang korean] [run-id]
                                     create .ncm/<run-id>/ (copies style.md and
                                     plan-format.md into it) and print its path
  ids <run-dir>                      section ids from plan.md, one per line
  title <run-dir>                    document title from plan.md
  missing <run-dir> L2|L3|L4         work items with no (or empty) result file
  assemble <run-dir> <out-file> [--notes-appendix]
                                     join section files in plan order; warns on
                                     leftover internal wording; optional appendix
  count <file>                       characters (whitespace included) of a file
  targets <run-dir>                  "<id> <target chars>" per section from plan.md
  sizes <run-dir>                    actual vs target per section (writes sizes.txt)
  notes <run-dir>                    collect notes/<id>.md into notes.md, print count
  lint <file>                        warn about leftover internal wording
  failed <run-dir>                   items assembled from a fallback (one per line)
  mark <run-dir> <stage> start|end [agent-calls]
  fixed <run-dir> <count>            record how many sections the review fixed
  phase <run-dir> <stage|end> [calls]
                                     close the open stage (with its subagent calls), print
                                     what it left missing, open <stage>, print its work list
  context <run-dir>                  write ctx-gist.md and ctx-write.md (style + plan [+ gists])
  summary <run-dir> [out-file]       one-line run summary
EOF
  exit 2
}

nonempty() { [ -s "$1" ]; }

meta_get() { # <run-dir> <key> <default>
  local v=""
  if [ -f "$1/meta" ]; then
    v=$(sed -n "s/^$2=//p" "$1/meta" | tail -n 1)
  fi
  printf '%s' "${v:-$3}"
}

section_ids() { # <run-dir>
  [ -f "$1/plan.md" ] || die "plan.md not found in $1"
  sed -n 's/^### \(s[0-9][0-9]*\)[[:space:]]*|.*/\1/p' "$1/plan.md"
}

section_title() { # <run-dir> <id>
  sed -n "s/^### $2[[:space:]]*|[[:space:]]*//p" "$1/plan.md" | head -n 1 | sed 's/[[:space:]]*$//'
}

outline_pids() { # <run-dir> <id>
  [ -f "$1/L3/$2.md" ] || return 0
  sed -n 's/^-[[:space:]]*\(p[0-9][0-9]*\)[[:space:]]*[:：].*/\1/p' "$1/L3/$2.md"
}

outline_text() { # <run-dir> <id> <pid>
  sed -n "s/^-[[:space:]]*$3[[:space:]]*[:：][[:space:]]*//p" "$1/L3/$2.md" | head -n 1
}

emit_file() { # <file> : print with exactly one trailing newline
  awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i = 1; i <= n; i++) print lines[i] }' "$1"
}

emit_section() { # <run-dir> <id> <levels> ; prints the section, sets nothing
  local dir=$1 id=$2 levels=$3 title head pid text f
  title=$(section_title "$dir" "$id")
  if [ "$levels" = "4" ]; then
    if nonempty "$dir/L3/$id.md"; then
      head=$(grep -m1 '^#' "$dir/L3/$id.md" || true)
      [ -n "$head" ] || head="## $title"
      printf '%s\n\n' "$head"
      for pid in $(outline_pids "$dir" "$id"); do
        f="$dir/L4/$id-$pid.md"
        if nonempty "$f"; then
          emit_file "$f"
        else
          text=$(outline_text "$dir" "$id" "$pid")
          printf '%s\n%s\n' "$FAIL_MARK" "$text"
        fi
        printf '\n'
      done
      return 0
    fi
  elif nonempty "$dir/L3/$id.md"; then
    emit_file "$dir/L3/$id.md"
    printf '\n'
    return 0
  fi
  # fallback: gist in place of the body, marked
  printf '## %s\n\n' "$title"
  if nonempty "$dir/L2/$id.md"; then
    printf '%s\n' "$FAIL_MARK"
    emit_file "$dir/L2/$id.md"
  else
    printf '%s\n' "$MISSING_MARK"
  fi
  printf '\n'
}

cmd_init() {
  local levels=3 rid="" lang=korean root
  root=$(cd "$(dirname "$0")/.." && pwd)
  while [ $# -gt 0 ]; do
    case "$1" in
      --levels) [ $# -ge 2 ] || die "--levels needs a value"; levels=$2; shift 2 ;;
      --lang) [ $# -ge 2 ] || die "--lang needs a value"; lang=$2; shift 2 ;;
      -*) die "unknown option: $1" ;;
      *) rid=$1; shift ;;
    esac
  done
  case "$levels" in 2|3|4) ;; *) die "levels must be 2, 3 or 4" ;; esac
  case "$lang" in *[!a-z]*|"") die "lang must be lowercase letters (e.g. korean)" ;; esac
  [ -f "$root/skills/write/references/$lang-style.md" ] || die "no style file for language: $lang"
  [ -n "$rid" ] || rid=$(date +%Y%m%d-%H%M%S)
  case "$rid" in
    *[!A-Za-z0-9._-]*|.*|"") die "run-id may only contain letters, digits, . _ - and must not start with a dot" ;;
  esac
  local dir=".ncm/$rid"
  mkdir -p "$dir/L2" "$dir/L3" "$dir/L4" "$dir/notes"
  # an existing run keeps its files; levels is only written the first time
  [ -f "$dir/meta" ] || printf 'levels=%s\n' "$levels" > "$dir/meta"
  # Copy the plugin's reference files into the run folder. Workers (and a headless
  # `claude -p` run) can always read the working folder, but not the plugin folder.
  cp "$root/skills/write/references/$lang-style.md" "$dir/style.md"
  cp "$root/skills/write/references/plan-format.md" "$dir/plan-format.md"
  cp "$root/skills/write/references/worker-rules.md" "$dir/worker-rules.md"
  printf '%s\n' "$dir"
}

cmd_ids() { section_ids "$1"; }

cmd_title() {
  [ -f "$1/plan.md" ] || die "plan.md not found in $1"
  sed -n 's/^#[[:space:]][[:space:]]*//p' "$1/plan.md" | head -n 1 | sed 's/[[:space:]]*$//'
}

cmd_missing() {
  local dir=$1 stage=$2 id pid
  case "$stage" in
    L2|L3)
      for id in $(section_ids "$dir"); do
        nonempty "$dir/$stage/$id.md" || printf '%s\n' "$id"
      done ;;
    L4)
      for id in $(section_ids "$dir"); do
        for pid in $(outline_pids "$dir" "$id"); do
          nonempty "$dir/L4/$id-$pid.md" || printf '%s-%s\n' "$id" "$pid"
        done
      done ;;
    *) die "stage must be L2, L3 or L4" ;;
  esac
}

cmd_assemble() {
  local dir=$1 out=$2 appendix=${3:-} levels id tmp
  levels=$(meta_get "$dir" levels 3)
  [ -n "$(section_ids "$dir")" ] || die "plan.md has no sections (expected lines '### s01 | title')"
  case "$appendix" in ""|--notes-appendix) ;; *) die "unknown option: $appendix" ;; esac
  tmp="$out.ncm-tmp"
  {
    printf '# %s\n\n' "$(cmd_title "$dir")"
    for id in $(section_ids "$dir"); do
      emit_section "$dir" "$id" "$levels"
    done
    if [ "$appendix" = "--notes-appendix" ] && [ -f "$dir/notes.md" ] && grep -q '^- ' "$dir/notes.md"; then
      printf '## 부록: 확인 필요 항목\n\n'
      grep '^- ' "$dir/notes.md"
      printf '\n'
    fi
  } > "$tmp"
  mv "$tmp" "$out"
  cmd_lint "$out" >&2
}

# --- size, notes, lint -------------------------------------------------------

# Characters (not bytes) including whitespace: bytes minus UTF-8 continuation bytes.
# Independent of the locale, so macOS and Linux agree.
count_chars() { LC_ALL=C tr -d '\200-\277' < "$1" | wc -c | tr -d ' '; }

cmd_count() { [ -f "$1" ] || die "no such file: $1"; count_chars "$1"; }

section_target() { # <run-dir> <id> : target characters from "목표 분량: N자", empty if none
  awk -v id="$2" '
    /^### / { cur = ($2 == id) ? 1 : 0; next }
    cur && /목표 분량/ { s = $0; sub(/.*목표 분량[^0-9]*/, "", s); gsub(/,/, "", s); if (match(s, /^[0-9]+/)) { print substr(s, 1, RLENGTH); exit } }
  ' "$1/plan.md"
}

cmd_targets() { # <run-dir> : "<id> <target>" lines; warns on stderr if the sum is off the stated total
  local dir=$1 id t sum=0 total
  for id in $(section_ids "$dir"); do
    t=$(section_target "$dir" "$id")
    [ -n "$t" ] || die "section $id has no '목표 분량: N자' line in plan.md"
    printf '%s %s\n' "$id" "$t"
    sum=$((sum + t))
  done
  total=$(sed -n 's/^-[[:space:]]*전체 목표[^0-9]*\([0-9][0-9,]*\).*/\1/p' "$dir/plan.md" | head -n 1 | tr -d ',')
  if [ -n "$total" ] && [ "$total" -gt 0 ]; then
    if [ $((sum * 100)) -lt $((total * 95)) ] || [ $((sum * 100)) -gt $((total * 105)) ]; then
      printf '경고: 섹션 목표 합 %s자가 전체 목표 %s자의 95~105%%를 벗어납니다. plan.md의 목표 분량을 고치세요.\n' "$sum" "$total" >&2
    fi
  fi
}

section_size() { # <run-dir> <id> <levels>
  local dir=$1 id=$2 levels=$3 f n=0 c
  if [ "$levels" = "4" ] && nonempty "$dir/L3/$id.md"; then
    for f in "$dir/L4/$id"-*.md; do
      [ -s "$f" ] && { c=$(count_chars "$f"); n=$((n + c)); }
    done
  elif nonempty "$dir/L3/$id.md"; then
    n=$(count_chars "$dir/L3/$id.md")
  fi
  printf '%s' "$n"
}

cmd_sizes() { # <run-dir> : writes and prints sizes.txt (actual vs target per section)
  local dir=$1 levels id t a pct flag ta=0 tt=0 out
  levels=$(meta_get "$dir" levels 3)
  out="$dir/sizes.txt"
  : > "$out"
  for id in $(section_ids "$dir"); do
    t=$(section_target "$dir" "$id")
    [ -n "$t" ] || t=0
    a=$(section_size "$dir" "$id" "$levels")
    pct=0; flag=ok
    if [ "$t" -gt 0 ]; then
      pct=$((a * 100 / t))
      [ "$pct" -gt 115 ] && flag=over
      [ "$pct" -lt 85 ] && flag=under
    fi
    [ "$a" -eq 0 ] && flag=missing
    printf '%s actual=%s target=%s ratio=%s%% %s\n' "$id" "$a" "$t" "$pct" "$flag" >> "$out"
    ta=$((ta + a)); tt=$((tt + t))
  done
  if [ "$tt" -gt 0 ]; then
    printf 'total actual=%s target=%s ratio=%s%%\n' "$ta" "$tt" $((ta * 100 / tt)) >> "$out"
  fi
  cat "$out"
}

# Workers write open fact checks to <run>/notes/<id>.md as lines "- ...". Collect them.
cmd_notes() { # <run-dir> : writes notes.md, prints the number of items
  local dir=$1 id f n=0 c
  mkdir -p "$dir/notes"
  {
    printf '# 확인 필요 항목\n\n'
    for id in $(section_ids "$dir"); do
      f="$dir/notes/$id.md"
      [ -s "$f" ] || continue
      c=$(grep -c '^- ' "$f" || true)
      [ "$c" -gt 0 ] || continue
      printf '## %s\n\n' "$(section_title "$dir" "$id")"
      grep '^- ' "$f"
      printf '\n'
    done
  } > "$dir/notes.md"
  n=$(grep -c '^- ' "$dir/notes.md" || true)
  printf '%s\n' "$n"
}

# Leftover internal wording in a finished document. Warns, never fails: a document
# about "용어집" may use the word legitimately.
META_PATTERN='확인 필요|용어집|plan\.md|style\.md|notes\.md|작성 지침|(^|[^A-Za-z0-9_])s[0-9][0-9]([^A-Za-z0-9_]|$)'
cmd_lint() { # <file>
  local n
  [ -f "$1" ] || die "no such file: $1"
  n=$(LC_ALL=C grep -cE "$META_PATTERN" "$1" || true)
  [ "$n" -gt 0 ] || return 0
  printf '경고: %s에 내부 용어로 보이는 표현이 %s줄 남아 있습니다(확인 필요, 용어집, plan.md, 섹션 id 등).\n' "$1" "$n"
  LC_ALL=C grep -nE "$META_PATTERN" "$1" | head -n 5 | cut -c1-120
}

cmd_failed() {
  local dir=$1 levels id pid
  levels=$(meta_get "$dir" levels 3)
  for id in $(section_ids "$dir"); do
    if [ "$levels" = "4" ] && nonempty "$dir/L3/$id.md"; then
      for pid in $(outline_pids "$dir" "$id"); do
        nonempty "$dir/L4/$id-$pid.md" || printf '%s-%s\n' "$id" "$pid"
      done
    else
      nonempty "$dir/L3/$id.md" || printf '%s\n' "$id"
    fi
  done
}

cmd_mark() {
  local dir=$1 stage=$2 ev=$3 calls=${4:-0}
  case "$ev" in start|end) ;; *) die "event must be start or end" ;; esac
  case "$calls" in *[!0-9]*|"") die "agent-calls must be a number" ;; esac
  printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$stage" "$ev" "$calls" >> "$dir/timing.log"
}

# One Bash call per stage change instead of mark + ids + missing + sizes + notes:
#   phase <run-dir> <stage> [calls]  closes the stage still open in timing.log (recording
#   <calls> subagent calls for it), prints what is still missing from it, opens <stage> and
#   prints its work list. `phase <run-dir> end [calls]` only closes.
cmd_phase() {
  local dir=$1 stage=$2 calls=${3:-0} open="" miss
  case "$calls" in *[!0-9]*|"") die "calls must be a number" ;; esac
  case "$stage" in
    *[!A-Za-z0-9_-]*|"") die "stage name may only contain letters, digits, _ and -" ;;
  esac
  if [ -f "$dir/timing.log" ]; then
    open=$(awk -F'\t' '$3 == "start" { o[$2] = 1 } $3 == "end" { delete o[$2] } END { for (s in o) { print s; exit } }' "$dir/timing.log")
  fi
  if [ -n "$open" ]; then
    cmd_mark "$dir" "$open" end "$calls"
    printf 'closed %s calls=%s\n' "$open" "$calls"
    case "$open" in
      L2|L3|L4)
        miss=$(cmd_missing "$dir" "$open" | tr '\n' ' ' | sed 's/ $//')
        printf 'missing %s: %s\n' "$open" "${miss:-none}"
        ;;
    esac
    case "$open" in
      L3|L4)
        cmd_sizes "$dir"
        printf 'notes: %s\n' "$(cmd_notes "$dir")"
        ;;
    esac
  fi
  [ "$stage" = end ] && return 0
  cmd_mark "$dir" "$stage" start 0
  case "$stage" in
    L2|L3|L4)
      cmd_context "$dir" > /dev/null  # fresh ctx-gist.md / ctx-write.md for this stage
      miss=$(cmd_missing "$dir" "$stage" | tr '\n' ' ' | sed 's/ $//')
      printf 'todo %s: %s\n' "$stage" "${miss:-none}"
      ;;
    *) printf 'open %s\n' "$stage" ;;
  esac
}

# Context files so a worker needs one Read instead of one per file:
#   ctx-gist.md  = style guide + plan
#   ctx-write.md = style guide + plan + every L2 gist found so far, in plan order
cmd_context() { # <run-dir>
  local dir=$1 id
  [ -f "$dir/plan.md" ] || die "plan.md not found in $dir"
  {
    printf '<<< 문체 지침 >>>\n\n'
    cat "$dir/style.md"
    printf '\n\n<<< 계획 >>>\n\n'
    cat "$dir/plan.md"
  } > "$dir/ctx-gist.md"
  {
    cat "$dir/ctx-gist.md"
    for id in $(section_ids "$dir"); do
      if nonempty "$dir/L2/$id.md"; then
        printf '\n\n<<< 섹션 %s의 요지 >>>\n\n' "$id"
        cat "$dir/L2/$id.md"
      fi
    done
    printf '\n'
  } > "$dir/ctx-write.md"
  printf '%s\n%s\n' "$dir/ctx-gist.md" "$dir/ctx-write.md"
}

cmd_fixed() { # <run-dir> <count> : record how many sections the review fixed
  case "$2" in *[!0-9]*|"") die "count must be a number" ;; esac
  printf '%s\n' "$2" > "$1/fixed.count"
}

cmd_summary() {
  local dir=$1 out=${2:-} n failed stages calls fixed
  n=$(section_ids "$dir" | wc -l | tr -d ' ')
  failed=$(cmd_failed "$dir" | wc -l | tr -d ' ')
  stages="" ; calls=0
  if [ -f "$dir/timing.log" ]; then
    stages=$(awk -F'\t' '
      $3 == "start" { st[$2] = $1; if (!($2 in seen)) { order[++k] = $2; seen[$2] = 1 } }
      $3 == "end"   { if ($2 in st) { d[$2] += $1 - st[$2]; delete st[$2] } c[$2] += $4 }
      END { for (i = 1; i <= k; i++) printf "%s %ds%s", order[i], d[order[i]], (i < k ? ", " : "") }
    ' "$dir/timing.log")
    calls=$(awk -F'\t' '$3 == "end" { s += $4 } END { print s + 0 }' "$dir/timing.log")
  fi
  fixed=0
  [ -f "$dir/fixed.count" ] && fixed=$(tr -d ' \n' < "$dir/fixed.count")
  printf '섹션 %s개 / 단계별 시간: %s / 서브에이전트 호출 %s회 / 실패 항목 %s개 / 검수에서 고친 섹션 %s개' \
    "$n" "${stages:-기록 없음}" "$calls" "$failed" "$fixed"
  if [ -f "$dir/notes.md" ]; then
    printf ' / 확인 필요 %s건(%s)' "$(grep -c '^- ' "$dir/notes.md" || true)" "$dir/notes.md"
  fi
  [ -n "$out" ] && printf ' / 출력: %s' "$out"
  printf '\n'
}

[ $# -ge 1 ] || usage
cmd=$1; shift
case "$cmd" in
  init) cmd_init "$@" ;;
  ids) [ $# -eq 1 ] || usage; cmd_ids "$1" ;;
  title) [ $# -eq 1 ] || usage; cmd_title "$1" ;;
  missing) [ $# -eq 2 ] || usage; cmd_missing "$1" "$2" ;;
  assemble) [ $# -ge 2 ] || usage; cmd_assemble "$@" ;;
  count) [ $# -eq 1 ] || usage; cmd_count "$1" ;;
  targets) [ $# -eq 1 ] || usage; cmd_targets "$1" ;;
  sizes) [ $# -eq 1 ] || usage; cmd_sizes "$1" ;;
  notes) [ $# -eq 1 ] || usage; cmd_notes "$1" ;;
  lint) [ $# -eq 1 ] || usage; cmd_lint "$1" ;;
  failed) [ $# -eq 1 ] || usage; cmd_failed "$1" ;;
  mark) [ $# -ge 3 ] || usage; cmd_mark "$@" ;;
  fixed) [ $# -eq 2 ] || usage; cmd_fixed "$1" "$2" ;;
  phase) [ $# -ge 2 ] || usage; cmd_phase "$@" ;;
  context) [ $# -eq 1 ] || usage; cmd_context "$1" ;;
  summary) [ $# -ge 1 ] || usage; cmd_summary "$@" ;;
  *) usage ;;
esac

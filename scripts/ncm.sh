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
  assemble <run-dir> <out-file>      join section files in plan order
  failed <run-dir>                   items assembled from a fallback (one per line)
  mark <run-dir> <stage> start|end [agent-calls]
  fixed <run-dir> <count>            record how many sections the review fixed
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
  mkdir -p "$dir/L2" "$dir/L3" "$dir/L4"
  # an existing run keeps its files; levels is only written the first time
  [ -f "$dir/meta" ] || printf 'levels=%s\n' "$levels" > "$dir/meta"
  # Copy the plugin's reference files into the run folder. Workers (and a headless
  # `claude -p` run) can always read the working folder, but not the plugin folder.
  cp "$root/skills/write/references/$lang-style.md" "$dir/style.md"
  cp "$root/skills/write/references/plan-format.md" "$dir/plan-format.md"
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
  local dir=$1 out=$2 levels id tmp
  levels=$(meta_get "$dir" levels 3)
  [ -n "$(section_ids "$dir")" ] || die "plan.md has no sections (expected lines '### s01 | title')"
  tmp="$out.ncm-tmp"
  {
    printf '# %s\n\n' "$(cmd_title "$dir")"
    for id in $(section_ids "$dir"); do
      emit_section "$dir" "$id" "$levels"
    done
  } > "$tmp"
  mv "$tmp" "$out"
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
  assemble) [ $# -eq 2 ] || usage; cmd_assemble "$1" "$2" ;;
  failed) [ $# -eq 1 ] || usage; cmd_failed "$1" ;;
  mark) [ $# -ge 3 ] || usage; cmd_mark "$@" ;;
  fixed) [ $# -eq 2 ] || usage; cmd_fixed "$1" "$2" ;;
  summary) [ $# -ge 1 ] || usage; cmd_summary "$@" ;;
  *) usage ;;
esac

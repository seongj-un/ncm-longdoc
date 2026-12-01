#!/usr/bin/env bash
# Run one generation for the evaluation.
#   usage: eval/run_gen.sh <prompt: design|policy|guide> <condition: A|B|C>
#   A = one `claude -p` call without the plugin
#   B = plugin, levels 3 + review (defaults)
#   C = plugin, fast (no review)
# Output: eval/results/<prompt>-<cond>/{out.md,stream.jsonl,metrics.json,artifacts/}
# Needs a logged-in `claude` and python3. Uses the shared subscription: run ONE at a time.
set -eu

HERE=$(cd "$(dirname "$0")/.." && pwd)
name=${1:?prompt name}
cond=${2:?condition A|B|C}
promptfile="$HERE/eval/prompts/$name.txt"
[ -f "$promptfile" ] || { echo "no prompt: $promptfile" >&2; exit 2; }
case "$cond" in A|B|C) ;; *) echo "condition must be A, B or C" >&2; exit 2 ;; esac

# wait for free memory (spec: below 600 MB available -> wait). Linux only; skipped elsewhere.
if [ -r /proc/meminfo ]; then
  waited=0
  while :; do
    avail=$(awk '/^MemAvailable:/ { printf "%d", $2 / 1024 }' /proc/meminfo)
    [ "${avail:-9999}" -ge 600 ] && break
    [ "$waited" -ge 1800 ] && { echo "memory stayed below 600MB for 30 min" >&2; exit 3; }
    sleep 20; waited=$((waited + 20))
  done
fi

RES="${NCM_EVAL_RESULTS:-$HERE/eval/results}"
dir="$RES/$name-$cond"
if [ -e "$dir/metrics.json" ]; then echo "already done: $dir (delete it to rerun)" >&2; exit 0; fi
mkdir -p "$dir"
# Run in a scratch folder outside this repository: inside it Claude Code treats the
# .ncm/ files as "sensitive" (the repo root holds .claude-plugin/) and blocks the writes.
work="${NCM_EVAL_WORK:-${TMPDIR:-/tmp}/ncm-eval-work}/$name-$cond"
mkdir -p "$work"
cd "$work"
request=$(cat "$promptfile")

case "$cond" in
  A)
    prompt="$request

완성된 문서 전체를 ./out.md 파일에 저장해 주세요."
    args=(--permission-mode acceptEdits)
    ;;
  B)
    # path (direct / levels) is chosen by the skill from the length; review is asked for explicitly
    prompt="/ncm-longdoc:write $request 출력 파일은 ./out.md 입니다. review"
    args=(--plugin-dir "$HERE" --permission-mode acceptEdits --allowedTools "Bash($HERE/scripts/ncm.sh *)")
    ;;
  C)
    prompt="/ncm-longdoc:write $request 출력 파일은 ./out.md 입니다. fast"
    args=(--plugin-dir "$HERE" --permission-mode acceptEdits --allowedTools "Bash($HERE/scripts/ncm.sh *)")
    ;;
esac

start=$(date +%s)
set +e
timeout 1800 claude -p "${args[@]}" --output-format stream-json --verbose "$prompt" > stream.jsonl 2> stderr.txt
rc=$?
set -e
end=$(date +%s)
echo "$rc" > exit_code.txt

mkdir -p artifacts
if [ -d .ncm ]; then
  for r in .ncm/*/; do
    for f in plan.md review.json timing.log fixed.count sizes.txt notes.md meta; do
      [ -f "$r$f" ] && cp "$r$f" "artifacts/$f"
    done
  done
fi
for f in out.md stream.jsonl stderr.txt exit_code.txt; do
  [ -f "$f" ] && cp "$f" "$dir/$f"
done
rm -rf "$dir/artifacts"
cp -R artifacts "$dir/artifacts"
python3 "$HERE/eval/metrics.py" "$dir" $((end - start))
echo "exit=$rc"

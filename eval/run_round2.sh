#!/usr/bin/env bash
# Second evaluation round (after the length, notes and path-selection fixes).
# One step at a time; stops at the first failure. Results go to eval/results-r2/.
# long-A is reused from round 1 (same request, A does not use the plugin).
#   usage: eval/run_round2.sh [gen|judge|all]
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
export NCM_EVAL_RESULTS="$HERE/eval/results-r2"
export NCM_EVAL_WORK="${NCM_EVAL_WORK:-$HOME/work/ncm-eval-work-r2}"
phase=${1:-all}
mkdir -p "$NCM_EVAL_RESULTS"

if [ ! -f "$NCM_EVAL_RESULTS/long-A/metrics.json" ]; then
  cp -R "$HERE/eval/results/long-A" "$NCM_EVAL_RESULTS/long-A"
  echo "reused round-1 long-A"
fi

if [ "$phase" = gen ] || [ "$phase" = all ]; then
  for run in mid-A mid-B mid-C long-B long-C; do
    p=${run%-*}; c=${run#*-}
    [ -f "$NCM_EVAL_RESULTS/$run/metrics.json" ] && continue
    echo "== generate $run $(date +%T)"
    "$HERE/eval/run_gen.sh" "$p" "$c"
    [ -s "$NCM_EVAL_RESULTS/$run/out.md" ] || { echo "no output for $run; stopping" >&2; exit 1; }
    [ "$c" = A ] || python3 "$HERE/eval/timing.py" "$run" > /dev/null
  done
fi

if [ "$phase" = judge ] || [ "$phase" = all ]; then
  for p in mid long; do
    for right in B C; do
      for r in 1 2; do
        echo "== judge $p A-$right round $r $(date +%T)"
        python3 "$HERE/eval/judge.py" "$p" "$r" --left A --right "$right"
      done
    done
  done
fi
echo "round 2 done $(date +%T)"

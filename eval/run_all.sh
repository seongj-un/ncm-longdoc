#!/usr/bin/env bash
# Run the whole evaluation one step at a time: 9 generations (3 prompts x A/B/C),
# then 6 pairwise judgements (A vs B, two orders, per prompt).
# Stops at the first failure (for example a 429) so the rest can be listed as not run.
#   usage: eval/run_all.sh [gen|judge|all]
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
phase=${1:-all}

if [ "$phase" = gen ] || [ "$phase" = all ]; then
  for p in design policy guide; do
    for c in A B C; do
      if [ -f "$HERE/eval/results/$p-$c/metrics.json" ]; then continue; fi
      echo "== generate $p $c"
      "$HERE/eval/run_gen.sh" "$p" "$c"
      if [ ! -s "$HERE/eval/results/$p-$c/out.md" ]; then
        echo "no output for $p-$c; stopping (see eval/results/$p-$c/stream.jsonl)" >&2
        exit 1
      fi
    done
  done
fi

if [ "$phase" = judge ] || [ "$phase" = all ]; then
  for p in design policy guide; do
    for r in 1 2; do
      echo "== judge $p round $r"
      python3 "$HERE/eval/judge.py" "$p" "$r"
    done
  done
fi
echo "done"

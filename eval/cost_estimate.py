#!/usr/bin/env python3
"""Estimate the saving of each cost measure from eval/cost/*.json (output of cost_breakdown.py).

usage: cost_estimate.py [<cost json> ...]       default: eval/cost/r2-long-B.json r2-long-C.json r2-mid-B.json r2-mid-C.json

This is an ESTIMATE from the measured per-stage token counts, not a measurement of the changed code.
Weights are the same list-price ratios as cost_breakdown.py (fresh 1, cache read 0.1, cache write 2.0,
output 5.0); the dollar figure scales the weighted tokens to the run's reported list-price total.

Measures and the assumption behind each:
  foreground   main wakes once per background worker that finishes (one turn each, the first
               completion of a batch is the batch's own turn): turns saved = agents - batches.
               Saved cost = turns saved x the main session's mean cache-read tokens per turn x 0.1.
  phase        mark/ids/missing/sizes/notes calls merged: assume 10 fewer main turns (a run
               makes about 12 such calls; phase leaves 2-3), same per-turn cost as above.
  ctx          writers read plan+style+every gist in one Read: L3 turns fall to 4.0 per agent when
               they are above it; cache read scales with turns, cache write is unchanged.
  gist=main    L2 workers disappear (their whole cost), main writes the gists: extra main output
               = sections x 700 tokens, weight 5.
  effort low   writers' thinking tokens drop by half (assumption; quality not measured).
  omitClaudeMd saves nothing on this server (no CLAUDE.md files); a user with a CLAUDE.md of N tokens
               saves about N x (fresh+write weight 2.0 per agent once + reads 0.1 x turns).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
W_READ, W_WRITE, W_OUT = 0.1, 2.0, 5.0


def weight(a):
    return a["fresh"] + W_READ * a["read"] + W_WRITE * a["write"] + W_OUT * a["out"]


def main():
    files = sys.argv[1:] or [os.path.join(HERE, "cost", f) for f in
                             ("r2-long-B.json", "r2-long-C.json", "r2-mid-B.json", "r2-mid-C.json")]
    print("| 실행 | 환산 합계($) | 포그라운드 | phase | ctx | 기본 반영 합계 절감($, %) | 기본 반영 뒤($) | 옵션 gist=main 추가 절감($) | 옵션 effort low 추가 절감($) |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for f in files:
        d = json.load(open(f, encoding="utf-8"))
        st = d["stages"]
        total_w = sum(weight(a) for a in st.values())
        usd = d["list_price_total_usd"] or 0
        per_w = usd / total_w

        main_a = st["main"]
        per_turn_read = main_a["read"] / max(main_a["turns"], 1)
        workers = sum(a["agents"] for k, a in st.items() if k in ("L2 gist", "L3 write", "review", "revise"))
        batches = sum(1 for k in ("L2 gist", "L3 write", "review", "revise") if k in st)
        s_fg = max(workers - batches, 0) * per_turn_read * W_READ
        s_phase = 10 * per_turn_read * W_READ
        s_ctx = 0.0
        w = st.get("L3 write")
        if w and w["turns_per_agent"] > 4.0:
            s_ctx = w["read"] * (1 - 4.0 / w["turns_per_agent"]) * W_READ
        s_gist = 0.0
        if "L2 gist" in st:
            s_gist = weight(st["L2 gist"]) - (st["L3 write"]["agents"] * 700 * W_OUT)
        s_eff = (w["think"] * 0.5 * W_OUT) if w else 0.0
        defaults = s_fg + s_phase + s_ctx          # on by default in the new code
        row = [f"{x * per_w:.2f}" for x in (s_fg, s_phase, s_ctx)]
        opts = [f"{x * per_w:.2f}" for x in (s_gist, s_eff)]
        print(f"| {d['run']} | {usd:.2f} | " + " | ".join(row) +
              f" | {defaults * per_w:.2f} ({100 * defaults / total_w:.0f}%) | {usd - defaults * per_w:.2f} | "
              + " | ".join(opts) + " |")


if __name__ == "__main__":
    main()

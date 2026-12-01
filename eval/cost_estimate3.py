#!/usr/bin/env python3
"""Cost/time estimate of the round-3 savings measures, from the measured log of one run.

usage: cost_estimate3.py [eval/cost/r3-long-C.json]      (reads an existing file, no model call)

ESTIMATE, not measurement. Weighted tokens use list-price ratios (fresh 1, cache read 0.1,
cache write 2.0, output 5.0); dollars scale to the run's reported total. Assumptions are printed
with the table so they can be checked against the first real run.

Model of a fork worker (docs: a fork's first request reads the parent's cache):
  context  C  = main's average cache read per turn + the context file (taken as the mean
                per-turn context of a current L3 worker)
  per fork    = cache write (own output + instruction + tool results, ~2.5k tokens)
              + C read on each of its turns (current L3 turn count)
              + same output
  main        = one Read of the context file (cache write of its size), plus one wake-up turn
                per finished fork (reads C), since a fork runs in the background.
Model of gist=main: L2 workers vanish; main writes the gists itself: 700 output tokens per
section, generated serially at ~70 tokens/s (assumption) instead of ~44 s in parallel.
Model of worker-model=sonnet: worker weighted cost x 0.2 (assumed sonnet/opus list-price ratio
for this token mix; the real ratio should be read from the price list).
Model of max-sections=N: worker count scales N/13; per-worker output unchanged in total, cache
write per worker unchanged, so the saving is the fixed per-worker context cost only.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
W_READ, W_WRITE, W_OUT = 0.1, 2.0, 5.0


def wt(fresh=0, read=0, write=0, out=0):
    return fresh + W_READ * read + W_WRITE * write + W_OUT * out


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "cost", "r3-long-C.json")
    d = json.load(open(path, encoding="utf-8"))
    st = d["stages"]
    usd = d["list_price_total_usd"]
    m, g, w = st["main"], st["L2 gist"], st["L3 write"]
    total_w = sum(wt(a["fresh"], a["read"], a["write"], a["out"]) for a in st.values())
    k = usd / total_w
    n = w["agents"]

    ctx_w = (w["read"] / w["turns"])                 # mean context per worker turn (tokens)
    main_ctx = m["read"] / m["turns"]
    fork_ctx = main_ctx + ctx_w                       # main context after reading the context file
    turns_w = w["turns_per_agent"]
    turns_g = g["turns_per_agent"]

    W_L2 = wt(g["fresh"], g["read"], g["write"], g["out"])
    W_L3 = wt(w["fresh"], w["read"], w["write"], w["out"])
    W_MAIN = wt(m["fresh"], m["read"], m["write"], m["out"])

    fork_l3 = n * wt(read=fork_ctx * turns_w, write=2500, out=w["out"] / n)
    fork_main_extra = wt(write=ctx_w) + n * wt(read=fork_ctx)
    gist_main_extra = wt(out=n * 700)
    fork_l2 = n * wt(read=(main_ctx) * turns_g, write=2500, out=g["out"] / n)

    rows = []

    def row(name, l2, l3, main_, secs):
        tot = l2 + l3 + main_
        rows.append((name, tot * k, secs))

    base_secs = 205
    row("현재(3차 새 long-C, 측정)", W_L2, W_L3, W_MAIN, base_secs)
    row("A. 본문만 fork", W_L2, fork_l3, W_MAIN + fork_main_extra, base_secs)
    row("B. 요지 gist=main", gist_main_extra, W_L3, W_MAIN, base_secs - 44 + 9000 / 70)
    row("C. 요지 fork + 본문 fork", fork_l2, fork_l3, W_MAIN + fork_main_extra, base_secs)
    row("D. gist=main + 본문 fork (추천 조합)", gist_main_extra, fork_l3,
        W_MAIN + fork_main_extra - wt(write=ctx_w) / 2, base_secs - 44 + 9000 / 70)
    row("E. 본문 worker-model=sonnet(일반 경로)", W_L2, W_L3 * 0.2, W_MAIN, base_secs)
    # output tokens stay (same document); only the per-worker context cost shrinks with the count
    f2 = wt(g["fresh"], g["read"], g["write"]) * 8 / n + wt(out=g["out"])
    f3 = wt(w["fresh"], w["read"], w["write"]) * 8 / n + wt(out=w["out"])
    row("F. max-sections 8(13->8, 일반 경로)", f2, f3, W_MAIN, base_secs + 15)

    print(f"가정: 워커 평균 맥락 {ctx_w:,.0f} 토큰/턴, fork 시점 메인 맥락 {fork_ctx:,.0f} 토큰, 워커 {n}개, 환산 합계 {usd:.2f}달러")
    print("| 조합 | 환산 비용($) | 현재 대비 | 예상 시간(초) |")
    print("| --- | --- | --- | --- |")
    base = rows[0][1]
    for name, cost, secs in rows:
        print(f"| {name} | {cost:.2f} | {100 * (cost / base - 1):+.0f}% | {secs:.0f} |")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Markdown tables for one evaluation round.

usage: NCM_EVAL_RESULTS=<dir> report.py <run> [<run> ...]      e.g. mid-A mid-B mid-C long-A long-B long-C
Prints a generation table (time, chars, ratio to the requested size, s per 1000 chars,
subagents, failed sections, list-price cost, stage times) and, when judge-*.json files
exist, the per-criterion mean scores and the winners per judgement.
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.environ.get("NCM_EVAL_RESULTS") or os.path.join(HERE, "results")
REQ = json.load(open(os.path.join(HERE, "requests.json"), encoding="utf-8"))


def load(path):
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}


def gen_table(runs):
    print("| 실행 | 걸린 시간(초) | 글자 수 | 요청 대비 | 초/천 자 | 서브에이전트 | 실패 | 환산 비용($) | 단계별 시간(초) |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in runs:
        m = load(os.path.join(RES, r, "metrics.json"))
        t = load(os.path.join(RES, r, "timing.json"))
        if not m:
            print(f"| {r} | 미실행 | | | | | | | |")
            continue
        req = REQ[r.rsplit("-", 1)[0]]
        stages = ", ".join(f"{k} {v}" for k, v in (t.get("stages_s") or {}).items()) or "-"
        print("| {} | {} | {:,} | {}% | {:.1f} | {} | {} | {:.2f} | {} |".format(
            r, m["wall_seconds"], m["chars"], round(100 * m["chars"] / req), m["wall_seconds"] / (m["chars"] / 1000 or 1),
            m["subagent_calls"], m["failed_sections"], m["cost_usd"] or 0, stages))


def judge_tables():
    files = sorted(glob.glob(os.path.join(RES, "judge-*.json")))
    if not files:
        return
    pairs = {}
    for f in files:
        d = json.load(open(f, encoding="utf-8"))
        v = d.get("verdict")
        left, right = os.path.basename(f).split("-")[2:4]
        key = (d["prompt"], left, right)
        entry = pairs.setdefault(key, {"scores": {left: {}, right: {}}, "wins": []})
        if not v:
            entry["wins"].append(f"r{d['round']}: 판정 실패")
            continue
        entry["wins"].append(f"r{d['round']}: {d.get('winner_condition')}")
        for slot, cond in (("1", d["doc1"]), ("2", d["doc2"])):
            for c, val in v["scores"][slot].items():
                entry["scores"][cond].setdefault(c, []).append(val)
    names = {"fulfill": "요청 충족", "structure": "구조", "nodup": "중복·모순 없음", "korean": "한국어", "flow": "연결"}
    print("\n| 비교 | 조건 | " + " | ".join(names.values()) + " | 합계 | 회차별 승자 |")
    print("| --- | --- | " + " | ".join("---" for _ in names) + " | --- | --- |")
    for (p, l, r), e in sorted(pairs.items()):
        for cond in (l, r):
            means = [sum(e["scores"][cond].get(c, [0])) / max(len(e["scores"][cond].get(c, [])), 1) for c in names]
            print(f"| {p} {l}-{r} | {cond} | " + " | ".join(f"{x:.2f}" for x in means) + f" | {sum(means):.2f} | {', '.join(e['wins']) if cond == l else ''} |")


if __name__ == "__main__":
    gen_table(sys.argv[1:])
    judge_tables()

#!/usr/bin/env python3
"""Cost breakdown of one finished eval run, per stage and per subagent kind.

usage: cost_breakdown.py <run-name> [<scratch-root>]      e.g. cost_breakdown.py design-B
Reads only files an earlier run left behind (no model call):
  - the Claude Code transcripts of that run under ~/.claude/projects/<scratch-root>/<run>/
    (main session + subagents/agent-*.jsonl with per-message usage)
  - eval/results[-r2]/<run>/metrics.json for the run's list-price total

Per stage (main, L2 gist, L3 write, revise, review) it reports: agents, turns (assistant
messages), mean turns per agent, input split (fresh / cache read / cache write), output tokens,
thinking tokens, and the share of the run's list-price cost. The share uses list-price weights
relative to fresh input (cache read 0.1, cache write 1h 2.0, output 5.0), scaled to the run's
reported total. That makes the dollar split an estimate, the token counts are exact.
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
W_READ, W_WRITE, W_OUT = 0.1, 2.0, 5.0


def key_for(root, run):
    return os.path.join(root, run).replace("/", "-").replace(".", "-").replace("_", "-")


def usage_of(path):
    """Unique assistant messages of a transcript: id -> usage (last one wins, usage repeats per block)."""
    seen = {}
    first_user = ""
    for line in open(path, encoding="utf-8"):
        try:
            e = json.loads(line)
        except ValueError:
            continue
        m = e.get("message") or {}
        if e.get("type") == "user" and isinstance(m.get("content"), str) and not first_user:
            first_user = m["content"]
        if e.get("type") == "assistant" and m.get("usage") and m.get("id"):
            seen[m["id"]] = m["usage"]
    return seen, first_user


def add(acc, usage):
    acc["turns"] += 1
    acc["fresh"] += usage.get("input_tokens", 0)
    acc["read"] += usage.get("cache_read_input_tokens", 0)
    acc["write"] += usage.get("cache_creation_input_tokens", 0)
    acc["out"] += usage.get("output_tokens", 0)
    acc["think"] += (usage.get("output_tokens_details") or {}).get("thinking_tokens", 0)


def blank():
    return {"agents": 0, "turns": 0, "fresh": 0, "read": 0, "write": 0, "out": 0, "think": 0}


def weight(a):
    return a["fresh"] + W_READ * a["read"] + W_WRITE * a["write"] + W_OUT * a["out"]


def stage_of(agent_type, meta, prompt):
    if agent_type.endswith("section-gist"):
        return "L2 gist"
    if agent_type.endswith("consistency-reviewer"):
        return "review"
    if agent_type.endswith("section-writer"):
        if re.search(r"^MODE=revise", prompt, re.M) or "revise" in (meta.get("description") or "").lower():
            return "revise"
        return "L3 write"
    return "other"


def main():
    run = sys.argv[1]
    root = sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser("~/work/ncm-eval-work")
    base = os.path.expanduser("~/.claude/projects/" + key_for(root, run))
    stages = {}
    main_acc = stages.setdefault("main", blank())
    main_acc["agents"] = 1
    for f in glob.glob(base + "/*.jsonl"):
        seen, _ = usage_of(f)
        for u in seen.values():
            add(main_acc, u)
    for f in glob.glob(base + "/*/subagents/agent-*.jsonl"):
        meta_path = f[:-len(".jsonl")] + ".meta.json"
        meta = json.load(open(meta_path, encoding="utf-8")) if os.path.exists(meta_path) else {}
        seen, prompt = usage_of(f)
        st = stage_of(meta.get("agentType", ""), meta, prompt)
        acc = stages.setdefault(st, blank())
        acc["agents"] += 1
        for u in seen.values():
            add(acc, u)
    total_cost = None
    suffix = root.rstrip("/").rsplit("-", 1)[-1]
    results = f"results-{suffix}" if suffix in ("r2", "r3") else "results"
    p = os.path.join(HERE, results, run, "metrics.json")
    if os.path.exists(p):
        total_cost = json.load(open(p, encoding="utf-8")).get("cost_usd")
    tw = sum(weight(a) for a in stages.values()) or 1
    out = {"run": run, "list_price_total_usd": total_cost, "stages": {}}
    for st, a in sorted(stages.items()):
        out["stages"][st] = dict(
            a,
            turns_per_agent=round(a["turns"] / a["agents"], 1) if a["agents"] else 0,
            cost_share_pct=round(100 * weight(a) / tw, 1),
            est_cost_usd=round((total_cost or 0) * weight(a) / tw, 2),
        )
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()

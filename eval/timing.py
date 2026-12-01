#!/usr/bin/env python3
"""Per-stage and per-subagent timing for one eval run.

usage: timing.py <run-name> [<scratch-root>]   e.g. timing.py design-B

Stage times come from eval/results/<run>/artifacts/timing.log (written by ncm.sh mark).
Subagent timing comes from the Claude Code transcripts of that run:
  start delay = first assistant event of the subagent - the Agent tool_use time in the main transcript
  (includes the subagent's first model call, so it is a floor for 'time until it does anything')
  run time    = last event - first event of the subagent transcript
Prints a JSON object; also saved as eval/results/<run>/timing.json.
"""
import glob
import json
import os
import statistics
import sys
from datetime import datetime

HERE = os.path.dirname(os.path.abspath(__file__))


def ts(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp()


def stages(path):
    out, start = {}, {}
    if not os.path.exists(path):
        return out
    for line in open(path, encoding="utf-8"):
        t, stage, ev, calls = line.rstrip("\n").split("\t")
        t = int(t)
        if ev == "start":
            start[stage] = t
        elif stage in start:
            out[stage] = out.get(stage, 0) + t - start.pop(stage)
    return out


def transcripts(run, root):
    key = os.path.join(root, run).replace("/", "-").replace(".", "-").replace("_", "-")
    base = os.path.expanduser(f"~/.claude/projects/{key}")
    mains = [p for p in glob.glob(base + "/*.jsonl")]
    return base, mains


def main():
    run = sys.argv[1]
    root = sys.argv[2] if len(sys.argv) > 2 else os.environ.get(
        "NCM_EVAL_WORK", os.path.expanduser("~/work/ncm-eval-work"))
    rdir = os.path.join(os.environ.get("NCM_EVAL_RESULTS") or os.path.join(HERE, "results"), run)
    res = {"run": run, "stages_s": stages(os.path.join(rdir, "artifacts", "timing.log"))}
    base, mains = transcripts(run, root)
    launches = []  # (timestamp, tool_use_id, description)
    for m in mains:
        for line in open(m, encoding="utf-8"):
            try:
                e = json.loads(line)
            except ValueError:
                continue
            c = (e.get("message") or {}).get("content")
            if e.get("type") == "assistant" and isinstance(c, list) and e.get("timestamp"):
                for b in c:
                    if b.get("type") == "tool_use" and b.get("name") in ("Agent", "Task"):
                        launches.append((ts(e["timestamp"]), b["input"].get("subagent_type", "?"),
                                         b["input"].get("description", "")))
    agents = []
    for f in glob.glob(base + "/*/subagents/agent-*.jsonl"):
        times, first_reply = [], None
        for line in open(f, encoding="utf-8"):
            try:
                e = json.loads(line)
            except ValueError:
                continue
            if e.get("timestamp"):
                times.append(ts(e["timestamp"]))
                if first_reply is None and e.get("type") == "assistant":
                    first_reply = ts(e["timestamp"])
        if times and first_reply:
            agents.append((min(times), max(times), first_reply))
    launches.sort()
    agents.sort()
    delays, runs = [], []
    # Match in order: the n-th launch to the n-th subagent that started after it.
    used = set()
    for lt, _, _ in launches:
        for i, (st, en, fr) in enumerate(agents):
            if i not in used and st >= lt - 0.5:
                used.add(i)
                delays.append(fr - lt)  # launch -> first model output of the subagent
                runs.append(en - st)
                break

    def agg(xs):
        if not xs:
            return None
        return {"n": len(xs), "median": round(statistics.median(xs), 1),
                "max": round(max(xs), 1), "sum": round(sum(xs), 1)}

    res["subagent_start_delay_s"] = agg(delays)
    res["subagent_run_s"] = agg(runs)
    metrics = os.path.join(rdir, "metrics.json")
    if os.path.exists(metrics):
        m = json.load(open(metrics, encoding="utf-8"))
        res["wall_seconds"] = m["wall_seconds"]
        res["chars"] = m["chars"]
        if m["chars"]:
            res["seconds_per_1000_chars"] = round(m["wall_seconds"] / (m["chars"] / 1000), 2)
        known = sum(res["stages_s"].values())
        res["unaccounted_s"] = round(m["wall_seconds"] - known, 1) if res["stages_s"] else None
    with open(os.path.join(rdir, "timing.json"), "w", encoding="utf-8") as fh:
        json.dump(res, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(json.dumps(res, ensure_ascii=False))


if __name__ == "__main__":
    main()

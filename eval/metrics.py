#!/usr/bin/env python3
"""Collect metrics for one eval generation run.

usage: metrics.py <run-dir> <wall-seconds>

Reads <run-dir>/stream.jsonl (claude -p --output-format stream-json --verbose) and
<run-dir>/out.md, writes <run-dir>/metrics.json and prints it.
"""
import json
import os
import re
import sys


def main():
    run_dir, wall = sys.argv[1], float(sys.argv[2])
    agents = 0
    blocked = 0
    result = {}
    stream = os.path.join(run_dir, "stream.jsonl")
    if os.path.exists(stream):
        with open(stream, encoding="utf-8") as fh:
            for line in fh:
                try:
                    ev = json.loads(line)
                except ValueError:
                    continue
                if ev.get("type") == "result":
                    result = ev
                msg = ev.get("message")
                if not isinstance(msg, dict) or not isinstance(msg.get("content"), list):
                    continue
                for block in msg["content"]:
                    if block.get("type") == "tool_use" and block.get("name") in ("Agent", "Task"):
                        agents += 1
                    if block.get("type") == "tool_result":
                        text = json.dumps(block.get("content"), ensure_ascii=False)
                        if "requires approval" in text or "haven't granted it yet" in text:
                            blocked += 1
    out_path = os.path.join(run_dir, "out.md")
    text = ""
    if os.path.exists(out_path):
        with open(out_path, encoding="utf-8") as fh:
            text = fh.read()
    failed = len(re.findall(r"<!-- ncm: (?:생성 실패|섹션 누락) -->", text))
    sections = len(re.findall(r"^## ", text, flags=re.M))
    usage = result.get("usage") or {}
    metrics = {
        "wall_seconds": round(wall, 1),
        "chars": len(text),
        "chars_no_space": len(re.sub(r"\s", "", text)),
        "sections": sections,
        "subagent_calls": agents,
        "failed_sections": failed,
        "permission_blocks": blocked,
        "claude_duration_ms": result.get("duration_ms"),
        "num_turns": result.get("num_turns"),
        "cost_usd": result.get("total_cost_usd"),
        "output_tokens": usage.get("output_tokens"),
        "subtype": result.get("subtype"),
        "is_error": result.get("is_error"),
        "has_output": bool(text.strip()),
    }
    with open(os.path.join(run_dir, "metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(json.dumps(metrics, ensure_ascii=False))


if __name__ == "__main__":
    main()

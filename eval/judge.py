#!/usr/bin/env python3
"""Blind pairwise judgement of two generated documents with a separate `claude -p` call.

usage: judge.py <prompt-name> <round: 1|2> [--left A] [--right B]

Round 1 puts the documents in a random order (seeded by the prompt name), round 2 swaps
them. The judge is not told which document came from the plugin. Result:
eval/results/judge-<prompt>-<cond-left>-<cond-right>-r<round>.json
"""
import json
import os
import random
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS = os.path.join(HERE, "results")


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def strip_markers(text):
    # Hide plugin-only machinery so the judge cannot tell which side is the plugin
    # from a leftover marker. Failed-section markers stay visible in the metrics, not here.
    return re.sub(r"<!-- ncm: [^>]*-->\n?", "", text)


def main():
    argv = sys.argv[1:]
    name, rnd = argv[0], int(argv[1])
    left_c, right_c = "A", "B"
    if "--left" in argv:
        left_c = argv[argv.index("--left") + 1]
    if "--right" in argv:
        right_c = argv[argv.index("--right") + 1]
    rng = random.Random(f"{name}-{left_c}-{right_c}")
    first_is_left = rng.random() < 0.5
    if rnd == 2:
        first_is_left = not first_is_left
    doc1_c, doc2_c = (left_c, right_c) if first_is_left else (right_c, left_c)

    out_path = os.path.join(RESULTS, f"judge-{name}-{left_c}-{right_c}-r{rnd}.json")
    if os.path.exists(out_path):
        print("already done:", out_path)
        return

    request = read(os.path.join(HERE, "prompts", f"{name}.txt")).strip()
    doc1 = strip_markers(read(os.path.join(RESULTS, f"{name}-{doc1_c}", "out.md")))
    doc2 = strip_markers(read(os.path.join(RESULTS, f"{name}-{doc2_c}", "out.md")))
    template = read(os.path.join(HERE, "judge-prompt.md"))
    prompt = (
        template.replace("{REQUEST}", request).replace("{DOC1}", doc1).replace("{DOC2}", doc2)
    )

    with tempfile.TemporaryDirectory() as tmp:
        proc = subprocess.run(
            [
                "claude", "-p", "--output-format", "json", "--disable-slash-commands",
                "--disallowedTools", "Bash Read Write Edit Glob Grep WebFetch WebSearch Agent",
            ],
            input=prompt, capture_output=True, text=True, cwd=tmp, timeout=900,
        )
    raw = proc.stdout
    text = ""
    cost = None
    try:
        envelope = json.loads(raw)
        text = envelope.get("result", "")
        cost = envelope.get("total_cost_usd")
    except ValueError:
        text = raw
    verdict = None
    for line in reversed(text.strip().splitlines()):
        line = line.strip()
        if line.startswith("{") and '"winner"' in line:
            try:
                verdict = json.loads(line)
            except ValueError:
                pass
            break
    record = {
        "prompt": name,
        "round": rnd,
        "doc1": doc1_c,
        "doc2": doc2_c,
        "exit_code": proc.returncode,
        "cost_usd": cost,
        "verdict": verdict,
        "judge_text": text,
        "stderr_tail": proc.stderr[-400:],
    }
    if verdict is not None:
        w = str(verdict.get("winner"))
        record["winner_condition"] = {"1": doc1_c, "2": doc2_c}.get(w, "tie")
    os.makedirs(RESULTS, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as fh:
        json.dump(record, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(json.dumps({k: record[k] for k in ("prompt", "round", "doc1", "doc2", "exit_code", "winner_condition") if k in record}, ensure_ascii=False))


if __name__ == "__main__":
    main()

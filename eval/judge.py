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
RESULTS = os.environ.get("NCM_EVAL_RESULTS") or os.path.join(HERE, "results")


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def strip_markers(text):
    # Hide plugin-only machinery so the judge cannot tell which side is the plugin
    # from a leftover marker. Failed-section markers stay visible in the metrics, not here.
    return re.sub(r"<!-- ncm: [^>]*-->\n?", "", text)


CRITERIA = ("fulfill", "structure", "nodup", "korean", "flow")


def ask(prompt):
    with tempfile.TemporaryDirectory() as tmp:
        proc = subprocess.run(
            [
                "claude", "-p", "--output-format", "json", "--disable-slash-commands",
                "--disallowedTools", "Bash Read Write Edit Glob Grep WebFetch WebSearch Agent",
            ],
            input=prompt, capture_output=True, text=True, cwd=tmp, timeout=1200,
        )
    text, cost = proc.stdout, None
    try:
        envelope = json.loads(proc.stdout)
        text = envelope.get("result", "")
        cost = envelope.get("total_cost_usd")
    except ValueError:
        pass
    return proc, text, cost


def parse_verdict(text):
    """Last line holding a complete, well-formed verdict, else None."""
    for line in reversed(text.strip().splitlines()):
        line = line.strip()
        if not (line.startswith("{") and '"winner"' in line):
            continue
        try:
            v = json.loads(line)
        except ValueError:
            return None
        scores = v.get("scores")
        ok = isinstance(scores, dict) and all(
            isinstance(scores.get(k), dict)
            and all(isinstance(scores[k].get(c), (int, float)) for c in CRITERIA)
            for k in ("1", "2")
        )
        return v if ok and str(v.get("winner")) in ("1", "2", "tie") else None
    return None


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

    retry_note = (
        "\n\n(앞선 응답은 마지막 줄의 JSON이 올바르지 않아 읽을 수 없었습니다. 같은 평가를 다시 하고, "
        "마지막 줄에 중괄호를 모두 닫은 유효한 JSON 한 줄만 출력하세요.)"
    )
    total_cost = 0.0
    attempts = 0
    verdict = None
    texts = []
    for note in ("", retry_note):
        attempts += 1
        proc, text, cost = ask(prompt + note)
        total_cost += cost or 0.0
        texts.append(text)
        verdict = parse_verdict(text)
        if verdict is not None:
            break
        if proc.returncode != 0 or ("limit" in text and "resets" in text):
            break  # usage limit or CLI failure: a second call would only repeat it
    cost = total_cost
    text = "\n=== retry ===\n".join(texts)
    record = {
        "attempts": attempts,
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
    # A judgement without a verdict is kept under .failed and does not count as done,
    # so the next run repeats it, and this run stops the chain with a non-zero exit code.
    target = out_path if verdict is not None else out_path + ".failed"
    with open(target, "w", encoding="utf-8") as fh:
        json.dump(record, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(json.dumps({k: record[k] for k in ("prompt", "round", "doc1", "doc2", "exit_code", "winner_condition") if k in record}, ensure_ascii=False))
    if verdict is None:
        print("no verdict (see " + target + ")", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()

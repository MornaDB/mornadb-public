#!/usr/bin/env python3
"""Summarise a ClickBench result folder from its raw jsonl, and check answers.

Reads hot.jsonl and cold.jsonl: each query is a line {"@@": n, "ms": t}
followed by its result rows (one JSON object per row), or {"@@error": n, ...}.
Prints per-query hot and cold seconds, the totals and the error count. With
--expected FILE, compares the SHA-256 digest of each query's result rows
against FILE (lines "Q<n> <sha256>") and prints PASS/FAIL per query. With
--write-expected FILE, writes that file from this folder's hot run.

Usage: summarize.py <result folder> [--expected answers.sha256] [--write-expected answers.sha256]
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path


def read(path):
    """Return {query: (ms or None, digest, error)} from one jsonl file."""
    if not path.exists():
        return {}
    out, current, rows = {}, None, []

    def close():
        if current is not None:
            ms, err = current
            digest = hashlib.sha256("\n".join(rows).encode()).hexdigest()
            out[current_q[0]] = (ms, digest, err)

    current_q = [None]
    for line in path.read_text(errors="replace").splitlines():
        line = line.strip()
        if not line:
            continue
        obj = json.loads(line)
        if "@@" in obj or "@@error" in obj:
            close()
            rows = []
            if "@@" in obj:
                current_q[0] = int(obj["@@"])
                current = (float(obj["ms"]), None)
            else:
                current_q[0] = int(obj["@@error"])
                current = (None, obj.get("error") or obj.get("message") or "error")
        else:
            # Canonical row text: sorted keys, no whitespace, so digests are stable.
            rows.append(json.dumps(obj, sort_keys=True, separators=(",", ":")))
    close()
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("folder", type=Path)
    ap.add_argument("--expected", type=Path)
    ap.add_argument("--write-expected", type=Path)
    args = ap.parse_args()

    hot = read(args.folder / "hot.jsonl")
    cold = read(args.folder / "cold.jsonl")
    if not hot and not cold:
        sys.exit(f"no hot.jsonl or cold.jsonl in {args.folder}")

    expected = {}
    if args.expected:
        for line in args.expected.read_text().splitlines():
            parts = line.split()
            if len(parts) == 2 and parts[0].startswith("Q"):
                expected[int(parts[0][1:])] = parts[1]

    queries = sorted(set(hot) | set(cold))
    print(f"{'query':>5} {'hot s':>9} {'cold s':>9}  answer")
    hot_total = cold_total = 0.0
    errors = fails = 0
    for q in queries:
        h = hot.get(q, (None, None, None))
        c = cold.get(q, (None, None, None))
        if h[0] is not None:
            hot_total += h[0] / 1000
        if c[0] is not None:
            cold_total += c[0] / 1000
        if h[2] or c[2]:
            errors += 1
        verdict = ""
        if expected:
            if h[1] is None:
                verdict = "NO RESULT"
            elif q not in expected:
                verdict = "not in expected"
            elif expected[q] == h[1]:
                verdict = "PASS"
            else:
                verdict = f"FAIL ({h[1][:12]} != {expected[q][:12]})"
                fails += 1
        if h[1] and c[1] and h[1] != c[1]:
            verdict += " hot/cold differ"
        hs = f"{h[0]/1000:9.3f}" if h[0] is not None else f"{'error':>9}"
        cs = f"{c[0]/1000:9.3f}" if c[0] is not None else (f"{'error':>9}" if c[2] else f"{'-':>9}")
        print(f"Q{q:<4} {hs} {cs}  {verdict}")
    print()
    print(f"queries: {len(queries)}   errors: {errors}")
    print(f"hot total:  {hot_total:.2f} s")
    if cold:
        print(f"cold total: {cold_total:.2f} s")
    if expected:
        print(f"answers: {len(queries) - fails}/{len(queries)} match expected" + ("" if not fails else f"   {fails} FAIL"))

    if args.write_expected:
        lines = [f"Q{q} {hot[q][1]}" for q in sorted(hot) if hot[q][1] and hot[q][2] is None]
        args.write_expected.parent.mkdir(parents=True, exist_ok=True)
        args.write_expected.write_text("\n".join(lines) + "\n")
        print(f"wrote {len(lines)} expected digests to {args.write_expected}")

    sys.exit(1 if (fails or errors) else 0)


if __name__ == "__main__":
    main()

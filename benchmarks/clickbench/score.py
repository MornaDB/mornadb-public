#!/usr/bin/env python3
"""ClickBench score and rank of a result JSON against the leaderboard.

ClickBench's own method: per query the ratio (10 ms + t) / (10 ms + best
entry's t), geometric mean over the 43 queries; hot = min of runs 2 and 3,
cold = run 1; a missing (null) time counts as twice the worst time of that
query across entries. Entries come from ClickBench's `data.generated.js`
(a clone of github.com/ClickHouse/ClickBench), filtered to one machine.

Usage: score.py <data.generated.js> <machine> <result.json> [<result.json>...]
"""
import json
import math
import sys


def entries(path, machine):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    text = text[text.index("[") : text.rindex("]") + 1]
    out = []
    for e in json.loads(text):
        if e.get("machine") != machine or len(e.get("result", [])) != 43:
            continue
        out.append(e)
    return out


def times(entry, kind):
    rows = entry["result"]
    if kind == "hot":
        return [min((t for t in r[1:3] if t is not None), default=None) for r in rows]
    return [r[0] for r in rows]


def scores(all_entries, kind):
    cols = [times(e, kind) for e in all_entries]
    worst = [max(t for c in cols for t in [c[q]] if t is not None) for q in range(43)]
    filled = [[t if t is not None else 2 * worst[q] for q, t in enumerate(c)] for c in cols]
    best = [min(c[q] for c in filled) for q in range(43)]
    return [
        math.exp(sum(math.log((0.01 + c[q]) / (0.01 + best[q])) for q in range(43)) / 43)
        for c in filled
    ]


def main():
    data, machine, results = sys.argv[1], sys.argv[2], sys.argv[3:]
    board = entries(data, machine)
    mine = []
    for r in results:
        with open(r) as f:
            mine.append(json.load(f))
    for e in mine:
        e["system"] = e.get("system", "mornadb") + " (" + e.get("date", "?") + ")"
    everything = board + mine
    for kind in ("hot", "cold"):
        s = scores(everything, kind)
        ranked = sorted(zip(s, everything), key=lambda x: x[0])
        print(f"{kind}: {len(board)} leaderboard entries on {machine}")
        for rank, (score, e) in enumerate(ranked, 1):
            name = e["system"] + (" " + ",".join(e.get("tags", [])) if e in board and e.get("tags") else "")
            if e in mine or e["system"].split()[0].lower() in ("duckdb", "clickhouse", "umbra", "datafusion"):
                print(f"  {rank:3d}. {score:7.2f}  {name}")
        print()


if __name__ == "__main__":
    main()

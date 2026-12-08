#!/usr/bin/env python3
"""Summarise go-ycsb logs in a result folder into one markdown table.

Reads load.log and <workload>-t<threads>.log (the names run-gcp.sh and
run-local.sh write). go-ycsb prints a running total every 10 s; the last
line per operation is the whole run. Errors (lines ending _ERROR) are
reported in their own column. Nothing here is typed by hand.

Usage: summarize.py <result folder>
"""
import re
import sys
from pathlib import Path

LINE = re.compile(
    r"^(\w+)\s+- Takes\(s\): ([\d.]+), Count: (\d+), OPS: ([\d.]+), Avg\(us\): (\d+), Min\(us\): \d+, "
    r"Max\(us\): \d+, 50th\(us\): (\d+), 90th\(us\): \d+, 95th\(us\): \d+, 99th\(us\): (\d+),"
)


def parse(log):
    ops = {}
    for text in log.read_text(errors="replace").splitlines():
        if "mornawire.password" in text:
            sys.exit(f"{log}: a password line is present; strip it before committing")
        m = LINE.match(text)
        if m:
            name, secs, count, rate, avg, p50, p99 = m.groups()
            ops[name] = {"secs": float(secs), "count": int(count), "ops": float(rate), "avg": int(avg), "p50": int(p50), "p99": int(p99)}
    return ops


def main():
    folder = Path(sys.argv[1])
    logs = sorted(folder.glob("*.log"))
    if not logs:
        sys.exit(f"no .log files in {folder}")
    order = {"load": 0, "a": 1, "b": 2, "c": 3, "d": 4, "e": 5, "f": 6}
    rows = []
    for log in logs:
        stem = log.stem
        if stem == "load":
            workload, threads = "load", "-"
        else:
            m = re.fullmatch(r"([a-z]+)-t(\d+)", stem)
            if not m:
                continue
            workload, threads = m.group(1), m.group(2)
        ops = parse(log)
        if not ops:
            rows.append((workload, threads, "(no final line: interrupted?)", None))
            continue
        errors = sum(v["count"] for k, v in ops.items() if k.endswith("_ERROR"))
        for name, v in ops.items():
            if name.endswith("_ERROR") or name == "TOTAL" and len(ops) > 2:
                continue
            rows.append((workload, threads, name, dict(v, errors=errors)))
    rows.sort(key=lambda r: (order.get(r[0], 9), r[1], r[2]))

    print("| Workload | Threads | Operation | Count | ops/s | p50 ms | p99 ms | errors |")
    print("| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |")
    for workload, threads, name, v in rows:
        if v is None:
            print(f"| {workload} | {threads} | {name} | | | | | |")
        else:
            print(f"| {workload} | {threads} | {name} | {v['count']:,} | {v['ops']:,.0f} | {v['p50']/1000:.2f} | {v['p99']/1000:.2f} | {v['errors']} |")


if __name__ == "__main__":
    main()

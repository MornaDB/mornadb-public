#!/usr/bin/env python3
"""Check that every ClickBench results JSON parses and has ClickBench's fields.

Looks at benchmarks/clickbench/clickbench-submission/mornadb/results/ and at
results/YYYYMMDD/*.json inside each run folder under benchmarks/clickbench/results/.
Usage: python3 scripts/check-clickbench-results.py [FILE ...]
"""
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SUBMISSION = ROOT / 'benchmarks/clickbench/clickbench-submission/mornadb/results'
RUNS = ROOT / 'benchmarks/clickbench/results'
QUERIES = 43
TRIES = 3

STRINGS = ('system', 'date', 'machine')
YES_NO = ('proprietary', 'tuned')


def number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def check(path):
    try:
        doc = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError) as err:
        return [f'does not parse: {err}']
    if not isinstance(doc, dict):
        return ['top level is not an object']
    errors = []
    for key in STRINGS:
        if not isinstance(doc.get(key), str) or not doc[key]:
            errors.append(f'"{key}" missing or not a non-empty string')
    if isinstance(doc.get('date'), str) and not re.fullmatch(r'\d{4}-\d{2}-\d{2}', doc['date']):
        errors.append('"date" is not YYYY-MM-DD')
    for key in YES_NO:
        if doc.get(key) not in ('yes', 'no'):
            errors.append(f'"{key}" must be "yes" or "no"')
    if not isinstance(doc.get('hardware'), str):
        errors.append('"hardware" missing')
    if not isinstance(doc.get('cluster_size'), (int, str)) or isinstance(doc.get('cluster_size'), bool):
        errors.append('"cluster_size" missing')
    tags = doc.get('tags')
    if not isinstance(tags, list) or not all(isinstance(t, str) for t in tags):
        errors.append('"tags" missing or not a list of strings')
    for key in ('load_time', 'data_size'):
        if not number(doc.get(key)) or doc[key] < 0:
            errors.append(f'"{key}" missing or not a non-negative number')
    result = doc.get('result')
    if not isinstance(result, list) or len(result) != QUERIES:
        errors.append(f'"result" must be a list of {QUERIES} queries')
    else:
        for i, tries in enumerate(result, 1):
            if (not isinstance(tries, list) or len(tries) != TRIES
                    or not all(t is None or (number(t) and t >= 0) for t in tries)):
                errors.append(f'"result" query {i}: expected {TRIES} times in seconds or null')
    stem = path.parent.name
    if (re.fullmatch(r'\d{8}', stem) and isinstance(doc.get('date'), str)
            and doc['date'].replace('-', '') != stem):
        errors.append(f'"date" {doc["date"]} does not match folder {stem}')
    if isinstance(doc.get('machine'), str) and path.stem != doc['machine']:
        errors.append(f'file name {path.name} does not match "machine" {doc["machine"]}')
    return errors


def main(argv):
    if argv:
        files = [Path(a) for a in argv]
    else:
        files = sorted(SUBMISSION.glob('*/*.json')) + sorted(RUNS.glob('*/results/*/*.json'))
    if not files:
        print('no results JSON found', file=sys.stderr)
        return 1
    failed = 0
    for path in files:
        errors = check(path)
        shown = path.relative_to(ROOT) if path.resolve().is_relative_to(ROOT) else path
        if errors:
            failed += 1
            for err in errors:
                print(f'FAIL {shown}: {err}')
        else:
            print(f'ok   {shown}')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

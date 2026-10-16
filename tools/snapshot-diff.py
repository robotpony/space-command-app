#!/usr/bin/env python3
"""Compare a warped-command scan snapshot with Space Command's.

    swift run sc-snapshot ~/writing/me > /tmp/sc.json
    tools/snapshot-diff.py ~/writing/me/warped-command-snapshot.json /tmp/sc.json

Rows are matched by file and line. warped-command's duplicate rows are
merged, `section` is ignored (known bad in warped's data), and `text` is
ignored (each side trims differently). What's left is printed grouped by
kind of disagreement, with a few examples each. Neither side is the truth:
check each case against the file. See design/warped-command-snapshot.md.
"""

import json
import sys
from collections import defaultdict

FIELDS = ["kind", "status", "tags", "priority", "focus", "snoozed", "source", "shape"]
EXAMPLES = 4


def rows(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    merged = {}
    for item in data["items"]:
        merged[(item["file"], item["line"])] = item
    return merged


def main(warped_path, ours_path):
    warped, ours = rows(warped_path), rows(ours_path)
    groups = defaultdict(list)
    for key in sorted(set(warped) | set(ours)):
        w, o = warped.get(key), ours.get(key)
        if w is None:
            groups[f"only Space Command: {o['source']} {o['kind']}"].append((key, o["text"], ""))
        elif o is None:
            groups[f"only warped: {w['source']} {w['kind']}"].append((key, w["text"], ""))
        else:
            for field in FIELDS:
                if w[field] != o[field]:
                    groups[f"{field}: warped {w[field]!r} / ours {o[field]!r}"].append((key, w["text"], ""))
    matched = len(set(warped) & set(ours))
    print(f"warped {len(warped)} rows, Space Command {len(ours)} rows, {matched} on the same lines")
    for name, cases in sorted(groups.items(), key=lambda g: -len(g[1])):
        print(f"\n{len(cases):4}  {name}")
        for (file, line), text, _ in cases[:EXAMPLES]:
            print(f"        {file}:{line}  {text[:100]}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])

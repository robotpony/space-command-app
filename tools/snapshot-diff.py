#!/usr/bin/env python3
"""Compare a warped-command scan snapshot with Space Command's.

    swift run sc-snapshot ~/writing/me --projects ~/projects > /tmp/sc.json
    tools/snapshot-diff.py ~/writing/me/warped-command-snapshot.json /tmp/sc.json

Rows are matched by root, file and line. warped-command's duplicate rows are
merged, `section` is ignored (known bad in warped's data), and `text` is
ignored (each side trims differently). What's left is printed grouped by
kind of disagreement, with a few examples each. Projects are matched by
path, and their branch, remote, tag and linked items compared; task files
by file, and plans by project. Neither side is the truth: check each case
against the file. See docs/design/warped-command-snapshot.md.
"""

import json
import sys
from collections import defaultdict

FIELDS = ["kind", "status", "tags", "priority", "focus", "snoozed", "source", "shape"]
EXAMPLES = 4


PROJECT_FIELDS = ["name", "branch", "remote", "tag"]


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def rows(data):
    merged = {}
    for item in data["items"]:
        merged[(item.get("root", "vault"), item["file"], item["line"])] = item
    return merged


def compare_projects(warped, ours):
    """Projects, task files and plans, which only exist with a projects root."""
    w_projects = {p["path"]: p for p in warped.get("projects", [])}
    o_projects = {p["path"]: p for p in ours.get("projects", [])}
    if not w_projects and not o_projects:
        return
    groups = defaultdict(list)
    for path in sorted(set(w_projects) | set(o_projects)):
        w, o = w_projects.get(path), o_projects.get(path)
        if w is None:
            groups["project only Space Command"].append(path)
            continue
        if o is None:
            groups["project only warped"].append(path)
            continue
        for field in PROJECT_FIELDS:
            if w.get(field) != o.get(field):
                groups[f"project {field}: warped {w.get(field)!r} / ours {o.get(field)!r}"].append(path)
        w_links = {(i["file"], i["line"]) for i in w.get("linkedItems", [])}
        o_links = {(i["file"], i["line"]) for i in o.get("linkedItems", [])}
        for file, line in sorted(w_links - o_links):
            groups["linked only warped"].append(f"{path} <- {file}:{line}")
        for file, line in sorted(o_links - w_links):
            groups["linked only Space Command"].append(f"{path} <- {file}:{line}")

    def keyed(data, part, key):
        return {entry[key]: entry for entry in data.get("taskFiles", {}).get(part, [])}

    w_files, o_files = keyed(warped, "structured", "file"), keyed(ours, "structured", "file")
    for file in sorted(set(w_files) | set(o_files)):
        w, o = w_files.get(file), o_files.get(file)
        if w is None or o is None:
            groups[f"task file only {'Space Command' if w is None else 'warped'}"].append(file)
        else:
            for field in ["shape", "itemCount"]:
                if w[field] != o[field]:
                    groups[f"task file {field}: warped {w[field]!r} / ours {o[field]!r}"].append(file)

    w_plans, o_plans = keyed(warped, "plans", "project"), keyed(ours, "plans", "project")
    for project in sorted(set(w_plans) & set(o_plans)):
        w, o = w_plans[project], o_plans[project]
        if (w["done"], w["total"]) != (o["done"], o["total"]):
            groups[f"plan progress differs"].append(f"{project}: warped {w['done']}/{w['total']}, ours {o['done']}/{o['total']}")

    matched = len(set(w_projects) & set(o_projects))
    print(f"\nprojects: warped {len(w_projects)}, Space Command {len(o_projects)}, {matched} on the same paths")
    for name, cases in sorted(groups.items(), key=lambda g: -len(g[1])):
        print(f"\n{len(cases):4}  {name}")
        for case in cases[:EXAMPLES]:
            print(f"        {case}")


def main(warped_path, ours_path):
    warped_data, ours_data = load(warped_path), load(ours_path)
    warped, ours = rows(warped_data), rows(ours_data)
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
        for (root, file, line), text, _ in cases[:EXAMPLES]:
            print(f"        {root}:{file}:{line}  {text[:100]}")
    compare_projects(warped_data, ours_data)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])

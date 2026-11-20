"""Summarizes a trace's Space Command signposts (tools/ui-timing.sh).

Reads `xctrace export` of the OSSignpostIntervals table and prints, per
interval name, the count, median, 95th percentile and longest, in ms, with
its budget when one is set. Exits 1 when a budget is over.

    python3 -I tools/ui_timing.py <export.xml>… [--pid n …] [--budget "List build=16" …]

With --pid, only those processes' signposts count (the trace records them all).
"""
import sys
import xml.etree.ElementTree as ET

SUBSYSTEM = "ca.space-command.SpaceCommand"


def rows(path):
    """Each row as {column: text}, the export's id/ref shorthand resolved."""
    seen = {}
    root = ET.parse(path).getroot()
    for row in root.iter("row"):
        fields = {}
        for el in row:
            if "ref" in el.attrib:
                el = seen.get(el.attrib["ref"], el)
            elif "id" in el.attrib:
                seen[el.attrib["id"]] = el
            fields.setdefault(el.tag, el.text or "")
            if el.tag == "process":
                # "Space Command (15243)": the start process's pid.
                fields.setdefault("pid", el.attrib.get("fmt", "").rsplit("(", 1)[-1].rstrip(")"))
        yield fields


def percentile(values, p):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(round(p * (len(ordered) - 1))))]


def main(argv):
    if not argv:
        print(__doc__, file=sys.stderr)
        return 2
    paths, budgets, pids = [], {}, set()
    args = iter(argv)
    for arg in args:
        if arg == "--budget":
            name, ms = next(args).rsplit("=", 1)
            budgets[name] = float(ms)
        elif arg == "--pid":
            pids.add(next(args))
        else:
            paths.append(arg)
    times = {}
    for fields in (f for path in paths for f in rows(path)):
        if fields.get("subsystem") != SUBSYSTEM or not fields.get("duration"):
            continue
        if pids and fields.get("pid") not in pids:
            continue
        times.setdefault(fields["signpost-name"], []).append(int(fields["duration"]) / 1e6)
    if not times:
        print("No Space Command signposts in the trace.", file=sys.stderr)
        return 1
    over = False
    print(f"{'interval':<18}{'count':>6}{'median':>10}{'p95':>10}{'longest':>10}  budget (p95)")
    for name in sorted(times):
        t = times[name]
        p95 = percentile(t, 0.95)
        budget = budgets.get(name)
        verdict = ""
        if budget is not None:
            verdict = f"{budget:g} ms " + ("over" if p95 > budget else "ok")
            over |= p95 > budget
        print(f"{name:<18}{len(t):>6}{percentile(t, 0.5):>9.1f} {p95:>9.1f} {max(t):>9.1f}  {verdict}")
    return 1 if over else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

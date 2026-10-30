#!/usr/bin/env python3
"""Stop hook: put a turn's numbered questions on the clipboard for Space Command.

When Claude's last message in a turn asks numbered questions ("111. Should …?"),
copy them with the ␣⌘ Questions marker line, so Space Command's Clipboard tab
files them under the project and offers Q&A (rule: ~/.claude/CLAUDE.md ›
Clipboard handoffs). Questions only: a numbered line counts when it has a "?".
A sub-line indented under a question joins it, so its options stay with it.
Lines in code fences are skipped. Nothing is copied when there are no
questions, or when the clipboard already holds the same text.

Input is the Stop hook's JSON on stdin; output is a systemMessage naming what
was copied. It never blocks the stop.
"""
import json
import os
import re
import subprocess
import sys
from datetime import date

NUMBERED = re.compile(r"^(\d+)\.\s+(.*)$")


def read_input():
    try:
        return json.load(sys.stdin)
    except Exception:
        return {}


def entries(path):
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                try:
                    yield json.loads(line)
                except ValueError:
                    continue
    except OSError:
        return


def last_message_and_name(path):
    """The final assistant text of the last turn, and the session's name."""
    name, texts = None, []
    for d in entries(path):
        kind = d.get("type")
        if kind in ("agent-name", "custom-title"):
            name = d.get("agentName") or d.get("customTitle") or name
            continue
        if d.get("isSidechain"):
            continue
        content = (d.get("message") or {}).get("content") if isinstance(d.get("message"), dict) else None
        if kind == "user":
            # A real prompt starts a new turn; a tool result doesn't.
            if isinstance(content, str) or (isinstance(content, list) and any(c.get("type") == "text" for c in content)):
                texts = []
        elif kind == "assistant" and isinstance(content, list):
            texts += [c.get("text", "") for c in content if c.get("type") == "text"]
    return (texts[-1] if texts else ""), name


def questions(text):
    out, fenced, current = [], False, None
    for raw in text.splitlines():
        if raw.lstrip().startswith("```"):
            fenced = not fenced
            current = None
            continue
        if fenced:
            continue
        line = raw.strip()
        m = NUMBERED.match(line) if raw[:1] not in (" ", "\t") else None
        if m:
            current = [f"{m.group(1)}. {m.group(2)}"]
            out.append(current)
        elif current is not None and line and raw[:1] in (" ", "\t"):
            current.append(re.sub(r"^[-*]\s+", "", line))
        else:
            current = None
    joined = [" ".join(q) for q in out]
    clean = [re.sub(r"\*\*(.+?)\*\*", r"\1", q) for q in joined]
    return [q for q in clean if "?" in q]


def scope(cwd):
    home = os.path.expanduser("~")
    if not cwd or os.path.realpath(cwd) == os.path.realpath(home):
        return None
    try:
        top = subprocess.run(["git", "-C", cwd, "rev-parse", "--show-toplevel"],
                             capture_output=True, text=True, timeout=5).stdout.strip()
    except Exception:
        top = ""
    path = os.path.realpath(top or cwd)
    # A path, not the folder's name, so nested and renamed projects still file right.
    real_home = os.path.realpath(home)
    return "~" + path[len(real_home):] if path.startswith(real_home + "/") else path


def main():
    data = read_input()
    text = data.get("last_assistant_message")
    text_from_log, name = last_message_and_name(data.get("transcript_path", ""))
    text = text if isinstance(text, str) and text.strip() else text_from_log
    qs = questions(text or "")
    if not qs:
        return
    cwd = data.get("cwd") or os.getcwd()
    where = scope(cwd)
    head = " · ".join(["␣⌘ Questions", name or os.path.basename(cwd.rstrip("/")), date.today().isoformat()]
                      + ([f"in {where}"] if where else []))
    body = "\n".join([head] + qs) + "\n"
    env = dict(os.environ, LANG="en_US.UTF-8", LC_ALL="en_US.UTF-8")
    try:
        now = subprocess.run(["pbpaste"], capture_output=True, text=True, env=env, timeout=5).stdout
        # The same questions are already there (copied by hand, or a repeat): leave it.
        if [l for l in now.splitlines()[1:] if l.strip()] == qs:
            return
        subprocess.run(["pbcopy"], input=body, text=True, env=env, timeout=5, check=True)
    except Exception:
        return
    nums = [q.split(".", 1)[0] for q in qs]
    label = nums[0] if len(nums) == 1 else f"{nums[0]}–{nums[-1]}"
    print(json.dumps({"systemMessage": f"Questions {label} copied for Space Command"}))


if __name__ == "__main__":
    main()

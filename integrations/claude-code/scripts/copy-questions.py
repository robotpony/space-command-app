#!/usr/bin/env python3
"""Stop hook: put a turn's numbered questions on the clipboard for Space Command.

When Claude's last message in a turn asks numbered questions ("111. Should …?"),
copy them with the ␣⌘ Questions marker line, so Space Command's Clipboard tab
files them under the project and offers Q&A (rule: ~/.claude/CLAUDE.md ›
Clipboard handoffs). Questions only: a numbered line counts when it has a "?".
A sub-line indented under a question joins it, so its options stay with it.
Lines in code fences are skipped. Nothing is copied when there are no
questions, or when the clipboard already holds the same text.

Nor when the user copied something during the turn, so their copy is never
replaced: `--turn-start`, run by the UserPromptSubmit hook, notes the
pasteboard's change count for the session, and the Stop hook copies only if
it hasn't moved since. macOS gives a count, not a time, so any copy during
the turn counts. With no note (the plugin's first turn), it copies as before.

Input is the Stop hook's JSON on stdin; output is a systemMessage naming what
was copied. It never blocks the stop.
"""
import json
import os
import re
import subprocess
import sys
import time
from datetime import date

NUMBERED = re.compile(r"^(\d+)\.\s+(.*)$")
TURNS = os.path.expanduser("~/Library/Caches/space-command-claude-code/turns")
TURNS_KEPT = 7 * 24 * 3600


def change_count():
    """The pasteboard's change count, which goes up with every copy; None
    when it can't be read."""
    try:
        out = subprocess.run(["osascript", "-l", "JavaScript", "-e",
                              'ObjC.import("AppKit"); $.NSPasteboard.generalPasteboard.changeCount'],
                             capture_output=True, text=True, timeout=5).stdout.strip()
        return int(out)
    except Exception:
        return None


def turn_file(session):
    safe = re.sub(r"[^A-Za-z0-9_-]", "", str(session or ""))
    return os.path.join(TURNS, safe) if safe else None


def turn_start(data):
    """Notes the change count as the user's prompt goes in; drops notes
    older than a week."""
    path, count = turn_file(data.get("session_id")), change_count()
    if not path or count is None:
        return
    try:
        os.makedirs(TURNS, exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(str(count))
        now = time.time()
        for name in os.listdir(TURNS):
            old = os.path.join(TURNS, name)
            if now - os.path.getmtime(old) > TURNS_KEPT:
                os.remove(old)
    except OSError:
        pass


def copied_during_turn(data):
    """Whether the clipboard changed since the turn's prompt."""
    path = turn_file(data.get("session_id"))
    try:
        with open(path, encoding="utf-8") as f:
            then = int(f.read().strip())
    except (OSError, TypeError, ValueError):
        return False
    now = change_count()
    return now is not None and now != then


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
    return [c for c in clean if asks(c)]


def asks(line):
    """It asks something: a "?" outside URLs and code.
    A numbered list of links ("1. https://x.org/?q=1") isn't questions."""
    prose = re.sub(r"`[^`]*`", "", line)
    prose = re.sub(r"\b[a-z][a-z0-9+.-]*://\S+", "", prose, flags=re.I)
    return "?" in prose


def top_folder(cwd):
    """The git folder holding cwd, else cwd, as `sc` reads it."""
    try:
        top = subprocess.run(["git", "-C", cwd, "rev-parse", "--show-toplevel"],
                             capture_output=True, text=True, timeout=5).stdout.strip()
    except Exception:
        top = ""
    return os.path.realpath(top or cwd)


def scope(cwd):
    home = os.path.expanduser("~")
    if not cwd or os.path.realpath(cwd) == os.path.realpath(home):
        return None
    path = top_folder(cwd)
    # A path, not the folder's name, so nested and renamed projects still file right.
    real_home = os.path.realpath(home)
    return "~" + path[len(real_home):] if path.startswith(real_home + "/") else path


def main():
    data = read_input()
    if "--turn-start" in sys.argv[1:]:
        turn_start(data)
        return
    text = data.get("last_assistant_message")
    text_from_log, name = last_message_and_name(data.get("transcript_path", ""))
    text = text if isinstance(text, str) and text.strip() else text_from_log
    qs = questions(text or "")
    if not qs:
        return
    cwd = data.get("cwd") or os.getcwd()
    where = scope(cwd)
    # Unnamed, it's headed by its git folder's name, as `sc answers` looks
    # for it, so answers sent from a subfolder's session still find it.
    head = " · ".join(["␣⌘ Questions", name or os.path.basename(top_folder(cwd)), date.today().isoformat()]
                      + ([f"in {where}"] if where else []))
    body = "\n".join([head] + qs) + "\n"
    env = dict(os.environ, LANG="en_US.UTF-8", LC_ALL="en_US.UTF-8")
    try:
        now = subprocess.run(["pbpaste"], capture_output=True, text=True, env=env, timeout=5).stdout
        # The same questions are already there (copied by hand, or a repeat): leave it.
        if [l for l in now.splitlines()[1:] if l.strip()] == qs:
            return
        if copied_during_turn(data):
            print(json.dumps({"systemMessage": f"Questions {span(qs)} not copied: you copied something during this turn"}))
            return
        subprocess.run(["pbcopy"], input=body, text=True, env=env, timeout=5, check=True)
    except Exception:
        return
    print(json.dumps({"systemMessage": f"Questions {span(qs)} copied for Space Command"}))


def span(qs):
    nums = [q.split(".", 1)[0] for q in qs]
    return nums[0] if len(nums) == 1 else f"{nums[0]}–{nums[-1]}"


if __name__ == "__main__":
    main()

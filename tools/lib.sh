# Shared by tools/deploy.sh and tools/release.sh, which source it:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# before they cd to the repo. Each sets, before calling these, ROOT (the repo),
# LOCK (its lock folder), WORKTREE (its worktree of HEAD) and CONFIG
# (tools/config.toml).

# Removes this run's worktree and lock when the script exits.
cleanup() {
  if [[ -n "${MADE_WORKTREE:-}" ]]; then git -C "$ROOT" worktree remove --force "$WORKTREE" 2>/dev/null || true; fi
  if [[ -n "${LOCKED:-}" ]]; then rm -rf "$ROOT/$LOCK"; fi
}

# Removes a lock whose run has gone. Two waiters can both find it stale, so the
# takeover is itself guarded (mkdir is atomic) and re-reads the pid inside: the
# second waiter then finds the first's new lock (or none) and leaves it alone.
# A guard older than a minute was left by a run that died mid-takeover.
take_over() {
  local stale="$1" guard="$LOCK.takeover"
  if [[ -n "$(find "$guard" -maxdepth 0 -mmin +1 2>/dev/null)" ]]; then rmdir "$guard" 2>/dev/null || true; fi
  mkdir "$guard" 2>/dev/null || return 0
  if [[ "$(cat "$LOCK/pid" 2>/dev/null || true)" == "$stale" ]]; then rm -rf "$LOCK"; fi
  rmdir "$guard"
}

# lock <seconds> <what>: takes the lock, waiting up to <seconds> for another
# run to finish (0: refuse at once), and saying so while it waits. <what>
# names the other run ("deploy or build", "release"). A lock whose run has
# gone (its pid no longer running) is taken over.
lock() {
  local limit="$1" what="$2" waited=0 pid
  mkdir -p "$ROOT/.build"
  until mkdir "$LOCK" 2>/dev/null; do
    pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
      take_over "$pid"
      continue
    fi
    if (( limit == 0 )); then
      echo "error: another $what (pid ${pid:-starting}) is running." >&2
      exit 1
    fi
    if (( waited == 0 )); then echo "Waiting for another $what (pid ${pid:-starting}) to finish…"; fi
    if (( waited >= limit )); then
      echo "error: $LOCK is still held after $((limit / 60)) minutes; remove it if no $what is running." >&2
      exit 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
  echo $$ > "$LOCK/pid"
  LOCKED=1
  trap cleanup EXIT
}

# The system python3 can be older than 3.11 and lack tomllib; prefer one
# that has it, and stop loudly when there's none.
find_python() {
  for candidate in python3.15 python3.14 python3.13 python3.12 python3.11 python3; do
    if command -v "$candidate" >/dev/null 2>&1 && "$candidate" -c 'import tomllib' >/dev/null 2>&1; then
      echo "$candidate"
      return
    fi
  done
  echo "error: no python3 with tomllib (3.11+) found on PATH." >&2
  exit 1
}

# Sets HOST and REMOTE_PATH from [deploy] in $CONFIG. rsync --delete empties
# whatever it's pointed at, so a home or root folder is refused.
read_target() {
  if [[ ! -f "$CONFIG" ]]; then
    echo "error: $CONFIG not found." >&2
    echo "Copy tools/config.toml.example to tools/config.toml and fill in [deploy]." >&2
    exit 1
  fi
  local py
  py=$(find_python) || exit 1
  read_field() {
    "$py" -c "
import tomllib
with open('$CONFIG', 'rb') as f:
    print(tomllib.load(f).get('deploy', {}).get('$1', ''))
"
  }
  HOST=$(read_field host) || { echo "error: couldn't read $CONFIG" >&2; exit 1; }
  REMOTE_PATH=$(read_field remote_path) || { echo "error: couldn't read $CONFIG" >&2; exit 1; }
  if [[ -z "$HOST" || -z "$REMOTE_PATH" ]]; then
    echo "error: [deploy] host and remote_path must both be set in $CONFIG" >&2
    exit 1
  fi
  case "${REMOTE_PATH%/}" in
    ""|"/"|"~"|"."|".."|"\$HOME")
      echo "error: remote_path '$REMOTE_PATH' is too broad to upload into." >&2
      exit 1
      ;;
  esac
}

# from_head <verb>: a fresh worktree of HEAD in $WORKTREE, once HEAD is on
# origin ("push it before <verb>"). HEAD is read once, into REV, so what the
# run tags and names is the commit it built, even if another session commits
# meanwhile.
from_head() {
  REV="$(git rev-parse HEAD)"
  git fetch -q origin
  if ! git branch -r --contains "$REV" | grep -q .; then
    echo "error: HEAD ($(git rev-parse --short "$REV")) isn't pushed; push it before $1." >&2
    exit 1
  fi
  git worktree remove --force "$WORKTREE" 2>/dev/null || rm -rf "$WORKTREE"
  git worktree prune
  git worktree add -q --detach "$WORKTREE" "$REV"
  MADE_WORKTREE=1
}

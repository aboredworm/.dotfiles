#!/usr/bin/env bash
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(mktemp -d)"
trap 'rm -rf -- "$ROOT"' EXIT

export HOME="$ROOT/home" XDG_STATE_HOME="$ROOT/state" XDG_CONFIG_HOME="$ROOT/home/.config"
export GIT_AUTHOR_NAME='Andrew Moore' GIT_COMMITTER_NAME='Andrew Moore'
export GIT_AUTHOR_EMAIL='99206091+moore-andrew05@users.noreply.github.com'
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
unset DOTFILES_HOME ASTRA_HOME ASTRA_STATE_DIR ASTRA_WORKTREES_DIR ASTRA_MAX_CONCURRENT
unset ASTRA_PI_MODEL ASTRA_CODEX_MODEL RESEARCH_AGY_MODEL RESEARCH_PI_MODEL RESEARCH_CODEX_MODEL
"$REPO_DIR/install.sh" > "$ROOT/install.log"
export PATH="$HOME/.local/bin:/usr/bin:/bin"
export AGY_LOG="$ROOT/agy.log"

for command in pi codex; do
  printf '%s\n' '#!/bin/sh' 'exit 99' > "$HOME/.local/bin/$command"
done
printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$@" > "$AGY_LOG"' > "$HOME/.local/bin/agy"
chmod +x "$HOME/.local/bin/"{agy,pi,codex}

neon --help > "$ROOT/neon-help.log"
[[ ! -e "$AGY_LOG" ]]
neon
grep -Fxq -- '--dangerously-skip-permissions' "$AGY_LOG"
grep -Fxq 'high' "$AGY_LOG"
grep -Fxq -- '-i' "$AGY_LOG"
neon 'Check the current branch'
grep -Fxq 'Then address this request: Check the current branch' "$AGY_LOG"
neon --effort medium -c
printf '%s\n' --dangerously-skip-permissions --effort medium -c > "$ROOT/expected-agy"
cmp "$ROOT/expected-agy" "$AGY_LOG"
neon conversations list
printf '%s\n' conversations list > "$ROOT/expected-agy"
cmp "$ROOT/expected-agy" "$AGY_LOG"

repo="$ROOT/project with spaces"
git init --quiet --initial-branch=main "$repo"
git -C "$repo" -c commit.gpgsign=false commit --quiet --allow-empty -m 'Initial fixture'
astra status > "$ROOT/astra-status.json"
[[ "$(stat -c '%a' "$XDG_STATE_HOME/astra")" == 700 ]]
for backend in pi codex; do
  astra start --repo "$repo" --name "$backend-smoke" --backend "$backend" --dry-run 'Inspect the branch' \
    > "$ROOT/$backend.json"
  astra close --thread "$backend-smoke" > "$ROOT/$backend-close.json"
done
research --repo "$repo" --name smoke --backend agy --dry-run 'Read the docs' > "$ROOT/research.json"

python3 - "$ROOT" <<'PY'
import json
from pathlib import Path
import sys

root = Path(sys.argv[1])
def load(name):
    return json.loads((root / name).read_text())

assert load("astra-status.json")["active_count"] == 0
for backend in ("pi", "codex"):
    result = load(f"{backend}.json")
    assert result["dry_run"]
    assert Path(result["cwd"]).parent == root / "state/astra/worktrees"
    assert result["command"][0] == backend
    assert not Path(result["cwd"]).exists()
    assert not load(f"{backend}-close.json")["kept_branch"]

pi = load("pi.json")["command"]
assert "--no-approve" in pi
assert Path(pi[pi.index("--append-system-prompt") + 1]).is_file()
codex = load("codex.json")["command"]
assert codex[1] == "exec"
assert codex[codex.index("-s") + 1] == "workspace-write"

research = load("research.json")
assert research["dry_run"] and research["command"][0] == "agy"
packet = Path(research["output_dir"])
assert packet == root / "project with spaces/.research/smoke"
assert (packet / "sources").is_dir()
PY
printf 'Agent tests passed: Neon launch arguments, Astra worktrees and backend commands, Research output path.\n'

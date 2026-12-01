#!/usr/bin/env bash
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(mktemp -d)"
cleanup() {
  if [[ -S "$ROOT/tmux.sock" ]]; then
    tmux -S "$ROOT/tmux.sock" kill-server || true
  fi
  rm -rf -- "$ROOT"
}
trap cleanup EXIT

mkdir -p "$ROOT/bin"
export MOCK_SUDO_LOG="$ROOT/sudo.log"
printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" > "$MOCK_SUDO_LOG"' > "$ROOT/bin/sudo"
chmod +x "$ROOT/bin/sudo"
export PATH="$ROOT/bin:$PATH"

DOTFILES_HOME="$ROOT/dry-home" "$REPO_DIR/install.sh" --dry-run --packages > "$ROOT/dry.log"
[[ ! -e "$ROOT/dry-home" && ! -e "$MOCK_SUDO_LOG" ]]
grep -q 'Would install Debian packages:' "$ROOT/dry.log"
grep -q 'Would seed .*\.codex/config.toml' "$ROOT/dry.log"
grep -q 'Would link .*\.local/bin/neon' "$ROOT/dry.log"

if DOTFILES_HOME="$ROOT/invalid-home" "$REPO_DIR/install.sh" --invalid > "$ROOT/invalid.log" 2>&1; then
  echo 'FAIL: accepted invalid options.' >&2
  exit 1
fi
[[ ! -e "$ROOT/invalid-home" ]]

home="$ROOT/existing home"
mkdir -p "$home/.config/nvim/.git" "$home/.codex" "$home/.pi/agent" "$ROOT/pi-settings"
printf 'original bashrc\n' > "$home/.bashrc"
ln -s "$ROOT/missing-profile" "$home/.profile"
printf 'original tmux\n' > "$home/.tmux.conf"
printf 'separate Neovim\n' > "$home/.config/nvim/init.lua"
printf 'local Codex config\n' > "$home/.codex/config.toml"
printf 'local Codex auth\n' > "$home/.codex/auth.json"
printf 'local Pi config\n' > "$ROOT/pi-settings/settings.json"
printf 'local Pi instructions\n' > "$ROOT/pi-settings/APPEND_SYSTEM.md"
ln -s "$ROOT/pi-settings/settings.json" "$home/.pi/agent/settings.json"
ln -s "$ROOT/pi-settings/APPEND_SYSTEM.md" "$home/.pi/agent/APPEND_SYSTEM.md"
printf 'local Pi auth\n' > "$home/.pi/agent/auth.json"
printf 'local startup\n' > "$home/.bash_profile"

DOTFILES_HOME="$home" "$REPO_DIR/install.sh" --dry-run > "$ROOT/migration-preview.log"
grep -q 'Would back up .*\.bashrc' "$ROOT/migration-preview.log"
grep -q 'Kept existing .*\.pi/agent/settings.json' "$ROOT/migration-preview.log"
[[ ! -e "$home/.dotfiles-backup" ]]
grep -Fxq 'original bashrc' "$home/.bashrc"

DOTFILES_HOME="$home" "$REPO_DIR/install.sh" > "$ROOT/install.log"
[[ ! -e "$MOCK_SUDO_LOG" ]]
[[ "$(readlink "$home/.bashrc")" == "$REPO_DIR/.bashrc" ]]
[[ "$(readlink "$home/.tmux.conf")" == "$REPO_DIR/.config/tmux/tmux.conf" ]]
[[ "$(readlink "$home/.config/tmux/tmux.conf")" == "$REPO_DIR/.config/tmux/tmux.conf" ]]
[[ "$(readlink "$home/.local/bin/astra")" == "$REPO_DIR/.gemini/config/skills/astra/scripts/astra" ]]
[[ "$(readlink "$home/.local/bin/research")" == "$REPO_DIR/.gemini/config/skills/research/scripts/research" ]]
[[ "$(readlink "$home/.gemini/config/skills/astra")" == "$REPO_DIR/.gemini/config/skills/astra" ]]
[[ "$(readlink "$home/.gemini/config/skills/research")" == "$REPO_DIR/.gemini/config/skills/research" ]]
[[ -x "$home/.local/bin/neon" && -x "$home/.local/bin/tmux-sessionizer" ]]

[[ "$(readlink "$home/.pi/agent/settings.json")" == "$ROOT/pi-settings/settings.json" ]]
[[ "$(readlink "$home/.pi/agent/APPEND_SYSTEM.md")" == "$ROOT/pi-settings/APPEND_SYSTEM.md" ]]
grep -Fxq 'local startup' "$home/.bash_profile"
grep -Fxq 'separate Neovim' "$home/.config/nvim/init.lua"
grep -Fxq 'local Codex config' "$home/.codex/config.toml"
grep -Fxq 'local Codex auth' "$home/.codex/auth.json"
grep -Fxq 'local Pi auth' "$home/.pi/agent/auth.json"
grep -q 'Bash prefers .bash_profile or .bash_login' "$ROOT/install.log"

backups=("$home/.dotfiles-backup/"*)
[[ ${#backups[@]} -eq 1 ]]
[[ "$(stat -c '%a' "${backups[0]}")" == 700 ]]
grep -Fxq 'original bashrc' "${backups[0]}/.bashrc"
grep -Fxq 'original tmux' "${backups[0]}/.tmux.conf"
[[ "$(readlink "${backups[0]}/.profile")" == "$ROOT/missing-profile" ]]

DOTFILES_HOME="$home" "$REPO_DIR/install.sh" > "$ROOT/repeat.log"
if grep -q '^Backed up\|^Seeded' "$ROOT/repeat.log"; then exit 1; fi

fresh="$ROOT/fresh-home"
DOTFILES_HOME="$fresh" "$REPO_DIR/install.sh" --packages > "$ROOT/packages.log"
{
  printf '%s\n' apt-get install --no-install-recommends --no-upgrade
  grep -Ev '^(#|[[:space:]]*$)' "$REPO_DIR/packages.txt"
} > "$ROOT/expected-apt"
cmp "$ROOT/expected-apt" "$MOCK_SUDO_LOG"
cmp "$REPO_DIR/.pi/agent/settings.json" "$fresh/.pi/agent/settings.json"
cmp "$REPO_DIR/.pi/agent/APPEND_SYSTEM.md" "$fresh/.pi/agent/APPEND_SYSTEM.md"
cmp "$REPO_DIR/defaults/codex.toml" "$fresh/.codex/config.toml"
for path in .pi/agent/settings.json .pi/agent/APPEND_SYSTEM.md .codex/config.toml; do
  [[ ! -L "$fresh/$path" && "$(stat -c '%a' "$fresh/$path")" == 600 ]]
done
for path in .zshrc .local/bin/helium-playwright-mcp .config/hypr .pi/agent/auth.json .codex/auth.json .config/nvim; do
  [[ ! -e "$fresh/$path" && ! -L "$fresh/$path" ]]
done
[[ ! -e "$fresh/.dotfiles-backup" ]]
python3 -m json.tool "$fresh/.pi/agent/settings.json" > /dev/null
python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$fresh/.codex/config.toml"

blocked_home="$ROOT/blocked-home"
mkdir -p "$blocked_home" "$ROOT/outside"
ln -s "$ROOT/outside" "$blocked_home/.config"
if DOTFILES_HOME="$blocked_home" "$REPO_DIR/install.sh" > "$ROOT/blocked.log" 2>&1; then
  echo 'FAIL: accepted symlinked destination parents.' >&2
  exit 1
fi
grep -q 'Expected a real directory' "$ROOT/blocked.log"
[[ ! -e "$blocked_home/.bashrc" && -z "$(ls -A "$ROOT/outside")" ]]

mkdir -p "$fresh/.local/share/pi-node/current/bin"
env -u BASH_ENV -u LANG HOME="$fresh" PATH=/usr/bin:/bin bash --noprofile --norc -ec '
  . "$HOME/.bashrc"
  . "$HOME/.profile"
  [[ "$LANG" == C.UTF-8 ]]
  [[ "$PATH" == "$HOME/.local/bin:$HOME/.local/share/pi-node/current/bin:/usr/bin:/bin" ]]
  [[ "$(command -v neon)" == "$HOME/.local/bin/neon" ]]
' > "$ROOT/ssh.log"
[[ ! -s "$ROOT/ssh.log" ]]

env -u BASH_ENV -u DOTFILES_DIR HOME="$home" PATH=/usr/bin:/bin TERM=dotfiles-test-unknown-term \
  bash --noprofile --rcfile "$home/.bashrc" -ic '
    [[ "$TERM" == xterm-256color && "$ORIGINAL_TERM" == dotfiles-test-unknown-term ]] &&
    [[ "$(dfc rev-parse --show-toplevel)" == "$1" ]]
  ' _ "$REPO_DIR" 2> "$ROOT/interactive.log"

if command -v tmux >/dev/null; then
  TMUX= HOME="$fresh" TERM=xterm-256color SHELL=/bin/bash \
    tmux -S "$ROOT/tmux.sock" -f "$fresh/.tmux.conf" new-session -d -s dotfiles-test 'sleep 30'
  [[ "$(tmux -S "$ROOT/tmux.sock" show-options -gv default-terminal)" == tmux-256color ]]
  [[ "$(tmux -S "$ROOT/tmux.sock" show-options -sv set-clipboard)" == on ]]
  [[ "$(tmux -S "$ROOT/tmux.sock" show-options -gv prefix)" == C-Space ]]
  tmux -S "$ROOT/tmux.sock" list-keys -T prefix f | grep -q 'new-window.*tmux-sessionizer'
fi

printf 'Debian tests passed: dry run, backups, preservation, packages, SSH startup, tmux.\n'

#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
TARGET_HOME="$(realpath -m -- "${DOTFILES_HOME:-$HOME}")"
BACKUP_ROOT="$TARGET_HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)-$$"
BACKUP_READY=0
DRY_RUN=0
INSTALL_PACKAGES=0

usage() {
  printf '%s\n' \
    'Usage: ./install.sh [--dry-run] [--packages]' \
    'Link the Debian headless dotfiles and seed missing agent settings.' \
    '  --dry-run   Preview changes without writing files or running APT' \
    '  --packages  Install Debian packages from packages.txt'
}

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --packages) INSTALL_PACKAGES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "Unknown option: $1" ;;
  esac
  shift
done

[[ "$TARGET_HOME" != "$REPO_DIR" ]] || die 'Keep the checkout in a subdirectory of your home or elsewhere.'
[[ ! -e "$TARGET_HOME" || -d "$TARGET_HOME" ]] || die "Not a directory: $TARGET_HOME"

exists() {
  [[ -e "$1" || -L "$1" ]]
}

linked() {
  [[ -L "$2" && "$(readlink -- "$2")" == "$1" ]]
}

manifest() {
  local path
  for path in \
    .config/dotfiles/environment.sh \
    .bashrc \
    .profile \
    .config/git/ignore \
    .config/tmux/tmux.conf \
    .local/bin/tmux-sessionizer \
    .local/bin/neon \
    .gemini/config/skills/astra \
    .gemini/config/skills/research; do
    "$1" link "$path" "$path"
  done

  "$1" link .config/tmux/tmux.conf .tmux.conf
  "$1" link .gemini/config/skills/astra/scripts/astra .local/bin/astra
  "$1" link .gemini/config/skills/research/scripts/research .local/bin/research
  "$1" seed .pi/agent/settings.json .pi/agent/settings.json
  "$1" seed .pi/agent/APPEND_SYSTEM.md .pi/agent/APPEND_SYSTEM.md
  "$1" seed defaults/codex.toml .codex/config.toml
}

check_parents() {
  local parent="${1%/*}"
  while [[ "$parent" != "$TARGET_HOME" ]]; do
    if [[ -L "$parent" ]] || { [[ -e "$parent" ]] && [[ ! -d "$parent" ]]; }; then
      die "Expected a real directory at $parent (for $1)"
    fi
    parent="${parent%/*}"
  done
}

check_item() {
  local mode="$1" source="$REPO_DIR/$2" target="$TARGET_HOME/$3"

  [[ -e "$source" ]] || die "Missing source: $source"
  if [[ "$mode" == seed ]] && exists "$target"; then
    return 0
  fi
  check_parents "$target"
  [[ "$REPO_DIR/" != "$target/"* ]] || die "Checkout is inside target path: $target"
  if exists "$target" && ! linked "$source" "$target"; then
    check_parents "$BACKUP_ROOT"
  fi
}

install_packages() {
  local -a packages
  mapfile -t packages < <(grep -Ev '^(#|[[:space:]]*$)' "$REPO_DIR/packages.txt")
  ((${#packages[@]} > 0)) || die 'No packages found in packages.txt'
  if ((DRY_RUN)); then
    printf 'Would install Debian packages: %s\n' "${packages[*]}"
    return
  fi
  if ! ( . /etc/os-release && [[ "${ID:-}" == debian ]] ); then
    die '--packages requires Debian; install dependencies separately on other systems.'
  fi
  sudo apt-get install --no-install-recommends --no-upgrade "${packages[@]}"
}

backup_item() {
  local target="$1" backup="$BACKUP_ROOT/$2"
  if ((!BACKUP_READY)); then
    mkdir -p -- "${BACKUP_ROOT%/*}"
    mkdir -m 700 -- "$BACKUP_ROOT"
    BACKUP_READY=1
  fi
  mkdir -p -- "${backup%/*}"
  mv -T -- "$target" "$backup"
  printf 'Backed up %s to %s\n' "$target" "$backup"
}

install_item() {
  local mode="$1" source="$REPO_DIR/$2" target="$TARGET_HOME/$3"

  if [[ "$mode" == seed ]]; then
    if exists "$target"; then
      printf 'Kept existing %s\n' "$target"
    elif ((DRY_RUN)); then
      printf 'Would seed %s from %s\n' "$target" "$source"
    else
      mkdir -p -- "${target%/*}"
      install -m 600 -- "$source" "$target"
      printf 'Seeded %s from %s\n' "$target" "$source"
    fi
  elif linked "$source" "$target"; then
    printf 'Already linked: %s\n' "$target"
  elif ((DRY_RUN)); then
    if exists "$target"; then
      printf 'Would back up %s to %s\n' "$target" "$BACKUP_ROOT/$3"
    fi
    printf 'Would link %s -> %s\n' "$target" "$source"
  else
    if exists "$target"; then
      backup_item "$target" "$3"
    fi
    mkdir -p -- "${target%/*}"
    ln -sT -- "$source" "$target"
    printf 'Linked %s -> %s\n' "$target" "$source"
  fi
}

manifest check_item
if ((INSTALL_PACKAGES)); then
  install_packages
fi

umask 077
manifest install_item

if exists "$TARGET_HOME/.bash_profile" || exists "$TARGET_HOME/.bash_login"; then
  printf 'Bash prefers .bash_profile or .bash_login over .profile; have your login file source ~/.profile.\n'
fi
if ((DRY_RUN)); then
  printf 'Dry run complete; no files changed.\n'
fi

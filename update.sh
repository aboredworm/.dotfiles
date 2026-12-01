#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PULL=1
INSTALL_ARGS=()

while (($#)); do
  case "$1" in
    --no-pull) PULL=0 ;;
    --dry-run)
      PULL=0
      INSTALL_ARGS+=("$1")
      ;;
    --packages) INSTALL_ARGS+=("$1") ;;
    -h|--help)
      printf 'Usage: ./update.sh [--no-pull] [--dry-run] [--packages]\n'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      exit 2
      ;;
  esac
  shift
done

if [[ "$PULL" -eq 1 ]]; then
  if ! git -C "$REPO_DIR" diff --quiet || ! git -C "$REPO_DIR" diff --cached --quiet || [[ -n "$(git -C "$REPO_DIR" ls-files --others --exclude-standard)" ]]; then
    echo "Refusing to pull with local changes. Commit or stash them first, or use --no-pull." >&2
    exit 1
  fi
  if ! git -C "$REPO_DIR" rev-parse --verify --quiet '@{upstream}' >/dev/null; then
    printf 'No upstream configured. Use --no-pull to re-link this checkout.\n' >&2
    exit 1
  fi
  git -C "$REPO_DIR" pull --ff-only
fi

exec "$REPO_DIR/install.sh" "${INSTALL_ARGS[@]}"

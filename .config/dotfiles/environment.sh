_dotfiles_prepend_path() {
  case ":${PATH:-}:" in
    *":$1:"*) ;;
    *) PATH="$1${PATH:+:$PATH}" ;;
  esac
}

if [ -d "$HOME/bin" ]; then
  _dotfiles_prepend_path "$HOME/bin"
fi
if [ -d "$HOME/.local/share/pi-node/current/bin" ]; then
  _dotfiles_prepend_path "$HOME/.local/share/pi-node/current/bin"
fi
_dotfiles_prepend_path "$HOME/.local/bin"
unset -f _dotfiles_prepend_path
export PATH
export LANG="${LANG:-C.UTF-8}"

if [ -r "$HOME/.config/dotfiles/environment.sh" ]; then
  . "$HOME/.config/dotfiles/environment.sh"
fi

if [ -n "${BASH_VERSION:-}" ] && [ -r "$HOME/.bashrc" ]; then
  . "$HOME/.bashrc"
fi

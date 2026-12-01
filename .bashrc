if [[ -r "$HOME/.config/dotfiles/environment.sh" ]]; then
  . "$HOME/.config/dotfiles/environment.sh"
fi

[[ $- == *i* ]] || return 0

if [[ -n "${TERM:-}" ]] && command -v infocmp >/dev/null && ! infocmp -- "$TERM" >/dev/null 2>&1; then
  export ORIGINAL_TERM="$TERM"
  export TERM=xterm-256color
fi

HISTCONTROL=ignoreboth:erasedups
HISTSIZE=5000
HISTFILESIZE=10000
shopt -s histappend checkwinsize
set -o vi

if command -v tput >/dev/null && tput setaf 1 >/dev/null 2>&1; then
  PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
else
  PS1='\u@\h:\w\$ '
fi

if [[ -r /usr/share/bash-completion/bash_completion ]] && ! shopt -oq posix; then
  . /usr/share/bash-completion/bash_completion
fi
if command -v zoxide >/dev/null; then
  eval "$(zoxide init bash)"
fi
if command -v fzf >/dev/null && _dotfiles_fzf="$(fzf --bash 2>/dev/null)"; then
  eval "$_dotfiles_fzf"
  unset _dotfiles_fzf
fi

alias ls='ls --color=auto'
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'
alias c='clear'
alias cdd='cd ..'
alias cddd='cd ../..'
alias python=python3
alias t=tmux-sessionizer
if command -v nvim >/dev/null; then
  alias vim=nvim
fi
if ! command -v fd >/dev/null && command -v fdfind >/dev/null; then
  alias fd=fdfind
fi

alias gs='git status'
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit'
alias gcm='git commit -m'
alias gp='git push'
alias gpl='git pull'
alias gf='git fetch'
alias gl='git log --oneline --decorate --graph'
alias gd='git diff'
alias gdc='git diff --cached'
alias gb='git branch'
alias gco='git checkout'
alias gsw='git switch'
alias grb='git rebase'
alias gcl='git clone'

dfc() {
  local repo="${DOTFILES_DIR:-}"
  if [[ -z "$repo" ]]; then
    repo="$(readlink -f -- "$HOME/.bashrc")" || return
    repo="${repo%/*}"
  fi
  git -C "$repo" "$@"
}

if [[ -t 0 && -t 1 && -z "${BLE_VERSION:-}" && -r "$HOME/.local/share/blesh/ble.sh" ]]; then
  if . "$HOME/.local/share/blesh/ble.sh"; then
    bleopt default_keymap=vi
  fi
fi
if [[ -r "$HOME/.config/dotfiles/bash.local" ]]; then
  . "$HOME/.config/dotfiles/bash.local"
fi

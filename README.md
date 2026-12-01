# Debian headless dotfiles

Bash, tmux, and the Neon/Astra workflow for Debian 13 over SSH. `debian/headless` carries the agent setup from `archlinux`. The desktop profiles stay on their own branches.

## Install

On this server the checkout is at `~/.dotfiles-debian-headless`. Keep it in a stable location since installed files link back to it.

```sh
cd ~/.dotfiles-debian-headless
./install.sh --dry-run
```

On a new server, after the branch is published:

```sh
sudo apt-get update
sudo apt-get install git curl ca-certificates
git clone --branch debian/headless https://github.com/moore-andrew05/.dotfiles.git ~/projects/dotfiles
cd ~/projects/dotfiles
./install.sh --dry-run
```

Install just the agent CLIs you are missing. These are the upstream user-level installers. Run them before linking shell files since vendor installers may edit shell startup.

| CLI | Install | Sign in over SSH |
| --- | --- | --- |
| [Antigravity](https://antigravity.google/docs/getting-started?tab=cli) | `curl -fsSL https://antigravity.google/cli/install.sh \| bash` | Run `agy` and open the printed URL in your local browser. Paste the authorization code into the SSH session. |
| [Codex](https://github.com/openai/codex) | `curl -fsSL https://chatgpt.com/codex/install.sh \| sh` | Run `codex login --device-auth` and follow the prompts. |
| [Pi](https://docs.pi.dev/latest/quickstart) | `curl -fsSL https://pi.dev/install.sh \| sh` | Run `pi` and use `/login` with the OpenAI Codex provider. |

The Pi installer can supply the Node version it requires. Debian 13's apt Node.js is too old for current Pi. This checkout also supports the private Pi runtime already on this host at `~/.local/share/pi-node/current`.

After reviewing the preview, run `./install.sh` to link and seed the config. Add `--packages` to install the CLI dependencies in [packages.txt](packages.txt) through interactive `sudo apt-get`. Refresh the APT index separately if needed. Open a new SSH session after installation. Run `pi update --extensions` to reconcile the packages from your active Pi settings.

## What's managed

- **SSH shell and tmux:** Bash finds user binaries in SSH command shells, falls back for unknown terminal types, and loads optional integrations such as ble.sh when installed. tmux uses `C-Space` as its prefix and `f` opens the project picker. You can run `tmux-sessionizer /path/to/project` directly. Put private Bash overrides in `~/.config/dotfiles/bash.local`.
- **Antigravity workflow:** `neon` launches `agy` with your Astra workflow. The shared Astra and Research skills install under `~/.gemini/config/skills`, with `astra` and `research` on PATH. Astra keeps worktrees and logs under `${XDG_STATE_HOME:-$HOME/.local/state}/astra`, so they survive cleanup of `/tmp`. Use `ASTRA_HOME` to change the state root. If a selected model is unavailable, pass `--model` to the helper or set the backend-specific model variable in the skill docs.
- **Agent defaults:** [Pi settings and instructions](.pi/agent/) and [Codex defaults](defaults/codex.toml) are copied on first install. Existing settings, including the Pi links to `~/projects/pi-settings` on this server, stay in place. Merge any later default changes you want into your active settings. Auth, project trust, sessions, and installed packages stay local.

On this machine Neovim's config stays in its [own repository](https://github.com/moore-andrew05/nvim), and the existing Neovim binary takes precedence over the stock Debian package. SSH configuration, Docker services, and media mounts are managed separately. This installer uses the standard `$HOME` config paths; other app home locations need separate setup.

## Maintain

- Edit the checkout (or its linked shell files) and use `dfc status` from Bash. `dfc` finds the checkout via `~/.bashrc`; set `DOTFILES_DIR` to override it.
- Run `./update.sh` for a clean, fast-forward-only pull and re-link. Use `./update.sh --no-pull` for a local branch without an upstream, and `./update.sh --dry-run` to preview without pulling. For shared changes from Arch, port the relevant agent or helper files and run the tests below.
- Existing conflicting files or links go under `~/.dotfiles-backup/<timestamp>-<pid>/`. To restore a file, replace its installed link with the corresponding backup. The installer refuses to write into symlinked config directories; review the path it reports. If you use `~/.bash_profile` or `~/.bash_login`, make it source `~/.profile`.
- Keep the old bare repo at `~/.cfg` for history. Use this checkout for updates once the links are installed. The installer never switches or pushes branches.

## Verify

```sh
./tests/debian.sh
./tests/agents.sh
./tests/update.sh
```

Tests use temporary homes, mocked package and agent commands, and local Git repositories. The Debian test uses an isolated socket if tmux is installed. After installing the CLIs, check `agy --version`, `codex --version`, `pi --version`, and `neon --help` from SSH.

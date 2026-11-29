# Dotfiles

Shared Bash, Zsh, Git, tmux, Pi, and optional Orca setup for macOS, Debian, and Ubuntu. Clone this repo anywhere and run commands below from the checkout. Run as the user who will use the tools, not with `sudo` (on Debian and Ubuntu, the installer uses it for package installation and to change the login shell if needed). On macOS, install [Homebrew](https://brew.sh/) first.

## Choose an Orca setup

Choose based on **which machine should own your Orca sessions**, not just where the agents should run. Both Orca Server and the `orcad` SSH relay can run agents, terminals, and Git on a remote machine. Orca Server also owns the projects, worktrees, tabs, and sessions, so you can reconnect to that same Orca instance later. With the SSH relay, your desktop manages the Orca session and uses the remote machine to do the work.

| What you want | Bootstrap option | How you connect |
| --- | --- | --- |
| Install the Orca UI on your Mac or Debian/Ubuntu desktop | `--profile client` installs Orca Desktop | Open Orca Desktop locally. |
| Have an always-on Debian/Ubuntu host own Orca sessions independently of your desktop | `--profile server` installs headless Orca Server. You start it separately. | Pair under **Settings → Remote Orca Servers**. |
| Run agents inside a Debian/Ubuntu Docker Sandbox from your desktop | `--profile sandbox` prepares relay build dependencies; it does not install Orca Server. | Add `NAME.sbx` under **Settings → SSH**. Orca Desktop deploys `orcad` on first connect. |
| Run agents on a regular SSH host from your desktop, even if the host is always on | No profile. Use `./pkg_install.sh --bootstrap` if you want the shared tools and dotfiles. | Add the host under **Settings → SSH**. `orcad` is not sandbox-specific. |

```sh
./pkg_install.sh --profile client --bootstrap   # on your personal computer
./pkg_install.sh --profile server --bootstrap   # on the always-on server
./pkg_install.sh --profile sandbox --bootstrap  # inside a sandbox
```

Profiles only change the Orca-specific setup; the shared bootstrap is the same. Omit `--profile` if you don't want bootstrap to install or prepare anything for Orca. For an already bootstrapped machine, use `./pkg_install.sh --profile PROFILE --orca-only` to leave the shared toolchain, links, and Pi settings alone. Profiles do not remove existing installs or runtime state. Linux server and desktop installs use pinned upstream releases for x86-64 and ARM64; macOS uses Orca’s Homebrew cask.

The bootstrap installs Pi if needed, links config with GNU Stow, installs the Plannotator Pi extension, and sets up Oh My Zsh and TPM. It sets `/bin/zsh` as your login shell and does not start Orca.

**Existing files:** `./setup_all.sh --dry-run` previews links and conflicts without writing. If conflicts are expected (for example Debian or Ubuntu's default `.bashrc`, or an existing `.gitconfig`), inspect them first, then rerun with `--backup` (`./pkg_install.sh --bootstrap --backup`, or `./setup_all.sh --backup` if tools are installed). Regular conflicting files are moved to a unique backup directory printed under `~/.local/state/dotfiles/`; foreign symlinks and directory conflicts require manual resolution. Correct links are left alone. Review backups for local customizations you want to keep. Close Pi sessions before reapplying settings.

Bootstrap also installs Worktrunk (`wt`): via Homebrew on macOS, or as a checksum-verified upstream binary in `~/.local/bin` on Debian and Ubuntu (x86-64 and ARM64). To install only Worktrunk, run `./pkg_install.sh --worktrunk-only`. The linked Bash and Zsh configs load the shell integration automatically; open a new shell instead of running `wt config shell install`. When `wt` is available, `setup_all.sh` also installs its Pi activity plugin (`wt config plugins pi install --yes`), so `wt list` can show whether Pi is working or waiting. Run `/reload` in an open Pi session to load the plugin.

## Orca Server

On the always-on host, test pairing over a private network with `~/.local/bin/orca-server serve --pairing-address <private-address>`. Add the pairing link in Orca Desktop under **Settings → Remote Orca Servers**. The installer does not start or enable a service. When you're ready to keep the server running, stop the foreground test and run `~/.local/bin/orca-server serve service install --port 6768` as the same user. Verify with `~/.local/bin/orca-server serve service status`. A Linux user service needs lingering to stay up after logout; see [Orca's service and pairing docs](https://orca.dev/docs/remote-servers).

## Docker Sandboxes

Install the Docker Sandboxes CLI (`sbx`) on the client machine if you use Docker Sandboxes. The server and sandbox profiles do not need it. On the client, run `sbxnew NAME [WORKSPACE]` to create and bootstrap a Pi sandbox. It sets Zsh as the sandbox account’s login shell and prints the SSH target for Orca Desktop. The linked `.bashrc` hands off to Zsh for ordinary interactive sandbox Bash sessions but leaves Orca-managed Bash and noninteractive commands alone. Creating a sandbox does not change the host login shell. New sandboxes use the local Pi kit in `sandbox/pi/`, which does not inject an Anthropic API key, its placeholder, or host Anthropic OAuth credentials. To use Anthropic, authenticate in Pi inside the sandbox.

`sbxnew` selects the `sandbox` profile automatically. To apply it to an existing sandbox, run `./pkg_install.sh --profile sandbox --orca-only` from its mounted dotfiles checkout. On the host, make sure `ssh NAME.sbx` works, then in Orca Desktop go to **Settings → SSH → Add Target**, enter `NAME.sbx` and the username `_default_user_`, and connect. The client installs or reuses `orcad` over SSH; no sandbox port needs to be published. See [Docker's Orca instructions](https://docs.docker.com/ai/sandboxes/integrations/orca/).

Shell startup does not force a change to the sandbox’s primary mounted workspace (`WORKSPACE_DIR`). New terminals keep the working directory chosen by their launcher.

When Docker Sandboxes exposes `/run/ssh-agent.sock`, `sbxnew` configures OpenSSH to use it if `SSH_AUTH_SOCK` is missing or points to an unavailable socket. This lets Git use the existing agent over SSH without copying private keys. To apply the same fix to an existing sandbox with the checkout mounted, run `sbx exec --workdir /workspace/dotfiles NAME sh sandbox/setup-ssh-agent.sh`.

## After bootstrap

- Open a new login shell to pick up a changed login shell. Launch `pi` in an Orca terminal and authenticate with `/login` if needed. Existing Pi sessions need `/reload` or a restart to pick up extension changes.
- For an SSH-only remote host, verify SSH and set up Pi credentials on that host. On Linux, if Orca can connect but remote terminals won't start, check that the host has the build toolchain for `node-pty` (on Debian/Ubuntu, `build-essential` and `python3`).
- Migrating an older setup? On each previously bootstrapped machine, run `herdr integration uninstall pi` and `herdr plugin uninstall annotate` if those integrations are installed. Remove `~/.config/herdr/config.toml` only if it is the old dotfiles symlink. In `~/.local-env`, remove the old `HERDR_ENV`-guarded `PI_CLIPBOARD_OSC52` override if present. The bootstrap leaves old binaries and session data alone.
- Keep credentials, local SSH config, machine registrations, logs, sockets, and sessions on each host. Don't copy them into this checkout. Use `~/.local-env` and `~/.local-aliases` for host-specific shell overrides.

## Plan mode in Pi

- **Terminal:** `/plan` toggles terminal plan mode; `pi --terminal-plan` starts with it on. The agent drafts a numbered plan in chat without opening a browser. Choose **Stay in plan mode** to review the draft and send feedback directly in Pi. Choose **Execute the plan** when ready. `/todos` shows progress.
- **Browser:** `/plannotator-plan-mode`, `Ctrl+Alt+P`, or `pi --plan` still use the Plannotator browser workflow.

Exit one mode before entering the other. Terminal plan mode disables Pi's built-in write tools and filters the agent's shell commands, but is not a security sandbox. The extension is adapted from [Pi v1.7.0's Plan Mode example](https://github.com/earendil-works/pi/tree/v1.7.0/packages/coding-agent/examples/extensions/plan-mode).

## Make a change

Edit the repo, not the live copy. The linked Pi `AGENTS.md` points Pi to the `dotfiles-maintenance` skill for this workflow, including when Pi is opened in another project. Keep your own skills under `pi/.pi/agent/skills/`; use a submodule only for a separately maintained upstream.

Most configs are symlinked; re-run `./setup_all.sh` for new files. Pi's tracked `pi/.pi/agent/settings.json` is a baseline, not a symlink: Pi writes local state into its live settings. Run `./setup_all.sh --pi-settings-only` to merge the baseline into live settings. Baseline keys win (including the entire `packages` list); unlisted live keys are preserved. Then run `pi update --extensions` if packages changed. Neither script commits or pushes changes.

The Pi baseline installs Plannotator, RPIV Ask User Question (structured prompts), and Pi Web Access (web search and page fetching). Web provider credentials, if configured, stay in the untracked live `~/.pi/agent/web-search.json`.

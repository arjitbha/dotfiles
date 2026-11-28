# Dotfiles

Shared Bash, Zsh, Git, tmux, Herdr and Pi setup for macOS, Debian, and Ubuntu. Clone this repo anywhere and run commands below from the checkout. Run as the user who will use Pi and Herdr, not with `sudo` (on Debian and Ubuntu, the installer uses it for package installation and to change the login shell if needed). On macOS, install [Homebrew](https://brew.sh/) first.

```sh
./pkg_install.sh --bootstrap
```

On macOS, the installer adds Ghostty if it isn't already installed. Pass `--no-ghostty` to skip it. The bootstrap installs missing Pi and Herdr using their official installers or Homebrew, links config with GNU Stow, installs the Herdr Pi integration, Herdr Annotate (Full), and the Plannotator Pi extension, and sets up Oh My Zsh and TPM. It sets `/bin/zsh` as your login shell and the default for new Herdr panes. It does not install legacy shell extras or start Herdr.

**Existing files:** `./setup_all.sh --dry-run` previews links and conflicts without writing. If conflicts are expected (for example Debian or Ubuntu's default `.bashrc`, or a local Herdr config), inspect them first, then rerun with `--backup` (`./pkg_install.sh --bootstrap --backup`, or `./setup_all.sh --backup` if tools are installed). Regular conflicting files are moved to a unique backup directory printed under `~/.local/state/dotfiles/`; foreign symlinks and directory conflicts require manual resolution. Correct links are left alone. Review backups for local customizations you want to keep. Close Pi sessions before reapplying settings.

Bootstrap also installs Worktrunk (`wt`): via Homebrew on macOS, or as a checksum-verified upstream binary in `~/.local/bin` on Debian and Ubuntu (x86-64 and ARM64). To install only Worktrunk, run `./pkg_install.sh --worktrunk-only`. The linked Bash and Zsh configs load the shell integration automatically; open a new shell instead of running `wt config shell install`. When `wt` is available, `setup_all.sh` also installs its Pi activity plugin (`wt config plugins pi install --yes`), so `wt list` can show whether Pi is working or waiting. Run `/reload` in an open Pi session to load the plugin.

## Docker Sandboxes

On a host with `sbx` and Herdr installed, run `sbxnew NAME [WORKSPACE]` to create and bootstrap a Pi sandbox. This sets Zsh as the sandbox account’s login shell before the first Herdr connection. If Docker Sandboxes still launches Bash for interactive SSH, the linked `.bashrc` hands off to Zsh; noninteractive SSH commands are unchanged. Creating a sandbox does not change the host login shell. New sandboxes use the local Pi kit in `sandbox/pi/`, which does not inject an Anthropic API key, its placeholder, or host Anthropic OAuth credentials. To use Anthropic, authenticate in Pi inside the sandbox.

Interactive terminals, including new Herdr panes, start in the sandbox’s primary mounted workspace (`WORKSPACE_DIR`). Noninteractive commands keep their requested working directory.

When Docker Sandboxes exposes `/run/ssh-agent.sock`, `sbxnew` configures OpenSSH to use it if `SSH_AUTH_SOCK` is missing or points to an unavailable socket. This lets Git use the existing agent from Herdr panes without copying private keys. To apply the same fix to an existing sandbox with the checkout mounted, run `sbx exec --workdir /workspace/dotfiles NAME sh sandbox/setup-ssh-agent.sh`.

## After bootstrap

- Log out and back in to pick up a changed login shell. Existing shells and panes keep running unchanged. Run `herdr`, then launch `pi` in a pane. Herdr's prefix is backtick. In Pi, authenticate with `/login` if needed. Existing Pi sessions need `/reload` or a restart to pick up extensions. An already-running Herdr server can use `herdr server reload-config`.
- Bootstrap installs Herdr Annotate on each host where you run it. If Full is already installed, bootstrap keeps that version and its enabled/disabled state; a Lite install is replaced with Full. Select terminal text and press backtick then `a` to annotate, or backtick then `d` to review documents.
- For Azure or another remote host, bootstrap there too, set up Pi credentials there, and verify SSH. From your control laptop, register it with `herdr machine add <ssh-alias> --label azure`. Start Pi in the registered remote Herdr session; discover it with `herdr --machine azure agent list`.
- Keep credentials, local SSH config, machine registrations, logs, sockets, and sessions on each host. Don't copy them into this checkout. Use `~/.local-env` and `~/.local-aliases` for host-specific shell overrides.

## Plan mode in Pi

- **Terminal:** `/plan` toggles terminal plan mode; `pi --terminal-plan` starts with it on. The agent drafts a numbered plan in chat without opening a browser. Choose **Stay in plan mode**, then from the focused agent pane press backtick followed by `Ctrl+o` to review its latest reply in Herdr Annotate. Send feedback to keep iterating. Choose **Execute the plan** in Pi when ready; TUI review feedback does not unlock execution. `/todos` shows progress.
- **Browser:** `/plannotator-plan-mode`, `Ctrl+Alt+P`, or `pi --plan` still use the Plannotator browser workflow.

Exit one mode before entering the other. Terminal plan mode disables Pi's built-in write tools and filters the agent's shell commands, but is not a security sandbox. The extension is adapted from [Pi v1.7.0's Plan Mode example](https://github.com/earendil-works/pi/tree/v1.7.0/packages/coding-agent/examples/extensions/plan-mode).

## Make a change

Edit the repo, not the live copy. The linked Pi `AGENTS.md` points Pi to the `dotfiles-maintenance` skill for this workflow, including when Pi is opened in another project. Keep your own skills under `pi/.pi/agent/skills/`; use a submodule only for a separately maintained upstream.

Most configs are symlinked; re-run `./setup_all.sh` for new files. Pi's tracked `pi/.pi/agent/settings.json` is a baseline, not a symlink: Pi writes local state into its live settings. Run `./setup_all.sh --pi-settings-only` to merge the baseline into live settings. Baseline keys win (including the entire `packages` list); unlisted live keys are preserved. Then run `pi update --extensions` if packages changed. Neither script commits or pushes changes.

The Pi baseline installs Plannotator, RPIV Ask User Question (structured prompts), and Pi Web Access (web search and page fetching). Web provider credentials, if configured, stay in the untracked live `~/.pi/agent/web-search.json`.

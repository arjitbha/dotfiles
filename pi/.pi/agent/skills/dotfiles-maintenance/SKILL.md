---
name: dotfiles-maintenance
description: Update the canonical dotfiles repo when asked to change aliases, shell, tmux, Herdr, Pi settings, or Pi skills; apply and verify the change locally.
---

1. Inspect the live symlink (`ls -l ~/.pi/agent/AGENTS.md`, or the file being changed) to locate the checkout. Resolve a relative target from the link's parent directory. Use `git -C <target-parent> rev-parse --show-toplevel` to confirm the repo. If there is no link, check `~/Documents/dotfiles`; ask if you cannot identify the checkout. Review `git status --short` and preserve existing work.
2. Edit the repo copy: `alias/.aliases`, `zsh/.zshrc`, `bash/.bashrc`, `tmux/.tmux.conf.local`, `herdr/.config/herdr/config.toml`, or `pi/.pi/agent/settings.json`. Put repo-owned skills under `pi/.pi/agent/skills/`. Use a submodule only for an independently maintained upstream skill. Keep auth, SSH keys, machine registrations, session state and host-only overrides out of Git.
3. Verify the live symlink points to the edited file; use `./setup_all.sh --dry-run` before linking new files. Pi's live `settings.json` is intentionally not a symlink; with other Pi sessions idle, run `./setup_all.sh --pi-settings-only` to merge the tracked baseline, then reload Pi. For package changes, run `pi update --extensions` after syncing. Reload the relevant shell or config when appropriate; don't restart servers or sessions without permission.
4. Review a scoped `git diff` (and `git status` for new files). Report what changed in the repo and how it was applied or verified. Do not commit or push unless asked.

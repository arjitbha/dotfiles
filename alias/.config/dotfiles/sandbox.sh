# Sourced by ~/.aliases (Bash and Zsh).
herdr-remote() {
    herdr --remote "$1" --remote-keybindings server "${@:2}"
}

new_pi_sandbox() {
    case "${1:-}" in
        -h|--help)
            printf '%s\n' 'Usage: sbxnew NAME [WORKSPACE]' \
                '  NAME        New sandbox name, also used as NAME.sbx for SSH.' \
                '  WORKSPACE   Writable host directory (default: ~/Documents/NAME).' \
                '  DOTFILES_DIR may override the checkout (default: ~/Documents/dotfiles).'
            return 0 ;;
    esac
    if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
        printf 'Usage: sbxnew NAME [WORKSPACE]\n' >&2
        return 2
    fi
    local name="$1" workspace dotfiles kit existing
    case "$name" in
        ''|?|default|-*|*-|*[!a-zA-Z0-9-]*)
            printf 'Use a sandbox name of 2–63 letters, digits, or internal hyphens (not default).\n' >&2
            return 2 ;;
    esac
    if [ "${#name}" -gt 63 ]; then
        printf 'Sandbox name must be at most 63 characters.\n' >&2
        return 2
    fi

    command -v sbx >/dev/null && command -v herdr >/dev/null || {
        printf 'Install sbx and Herdr on the host first.\n' >&2
        return 1
    }
    dotfiles=${DOTFILES_DIR:-"$HOME/Documents/dotfiles"}
    dotfiles=$(cd -P -- "$dotfiles" && pwd) || return 1
    if [ ! -x "$dotfiles/pkg_install.sh" ]; then
        printf 'Dotfiles bootstrap not found at %s/pkg_install.sh. Set DOTFILES_DIR if needed.\n' "$dotfiles" >&2
        return 1
    fi

    kit="$dotfiles/sandbox/pi"
    if [ ! -f "$kit/spec.yaml" ]; then
        printf 'Pi sandbox kit not found at %s/spec.yaml.\n' "$kit" >&2
        return 1
    fi

    # -q lists just the names, so we can refuse to touch an existing sandbox.
    existing=$(sbx ls -q) || return
    if printf '%s\n' "$existing" | grep -Fxq -- "$name"; then
        printf 'Sandbox %s already exists; attach with: herdr --remote %s.sbx\n' "$name" "$name" >&2
        return 1
    fi
    workspace=${2:-"$HOME/Documents/$name"}
    mkdir -p -- "$workspace" || return
    workspace=$(cd -P -- "$workspace" && pwd) || return

    # --name sets the new sandbox name and its SSH alias (<name>.sbx).
    # Use the local Pi kit without host credential bindings. Mount the project
    # writable and the shared dotfiles read-only.
    sbx create --name "$name" "$kit" \
        "$workspace" "$dotfiles:/workspace/dotfiles:ro" || return

    # Keep the sandbox running between bootstrap and SSH attach, without opening Pi.
    sbx run --detach --name "$name" || return

    # --workdir runs setup from the mounted checkout; -i keeps stdin open.
    # '--' separates sbx arguments from 'bash -es', which reads the heredoc
    # from stdin (-s) and stops on failure (-e).
    # --bootstrap installs tools and links configs; --backup preserves stock files
    # that would otherwise conflict. ~/.local-env keeps the clipboard override
    # sandbox-local and loads it in Herdr panes even when SSH drops the launch env.
    if ! sbx exec -i --workdir /workspace/dotfiles "$name" -- bash -es <<'SBX_BOOTSTRAP'
./pkg_install.sh --bootstrap --backup
sh sandbox/setup-ssh-agent.sh
printf '\n%s\n' '# Send Pi copies to the host Herdr client through the terminal.' \
    'if [ "${HERDR_ENV:-}" = 1 ]; then export PI_CLIPBOARD_OSC52=1; fi' >> "$HOME/.local-env"
SBX_BOOTSTRAP
    then
        printf 'Bootstrap failed; sandbox %s was kept for troubleshooting.\n' "$name" >&2
        return 1
    fi

    # Regenerate the SSH config and known_hosts before attaching, especially if
    # this name was previously used by a different sandbox identity.
    if ! sbx setup ssh; then
        printf 'SSH setup failed; sandbox %s was kept. Retry with: sbx setup ssh\n' "$name" >&2
        return 1
    fi

    # --remote runs the client on the host (for clipboard support).
    herdr --remote "$name.sbx"
}

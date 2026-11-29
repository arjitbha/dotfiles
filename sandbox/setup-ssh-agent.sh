#!/bin/sh
# Use Docker Sandboxes' SSH agent when the session has no usable agent socket.
set -eu
[ -S /run/ssh-agent.sock ] || exit 0

umask 077
ssh_dir="$HOME/.ssh"
config="$ssh_dir/config"
marker='# Docker Sandboxes SSH agent fallback'
if [ -L "$ssh_dir" ] || [ -L "$config" ]; then
    printf 'Skipping SSH agent fallback: %s or its parent is a symlink.\n' "$config" >&2
    exit 0
fi
mkdir -p "$ssh_dir"
if [ -f "$config" ] && grep -Fxq "$marker" "$config"; then
    exit 0
fi

# Append rather than override an existing, explicit IdentityAgent setting.
printf '\n%s\n%s\n%s\n' "$marker" \
    'Match exec "test -S /run/ssh-agent.sock && ! test -S \"$SSH_AUTH_SOCK\""' \
    '    IdentityAgent /run/ssh-agent.sock' >> "$config"

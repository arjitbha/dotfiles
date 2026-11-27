#!/usr/bin/env bash
set -euo pipefail

# Install shell assets without running vendor installers that replace .zshrc.
mkdir -p "$HOME/.zsh" "$HOME/.tmux/plugins"
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
    git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi
theme="$HOME/.oh-my-zsh/custom/themes/common.zsh-theme"
if [[ ! -e "$theme" ]]; then
    mkdir -p -- "$(dirname -- "$theme")"
    download=$(mktemp "${theme}.XXXXXX")
    trap 'rm -f -- "$download"' EXIT
    curl -fsSL https://raw.githubusercontent.com/jackharrisonsherlock/common/master/common.zsh-theme -o "$download"
    mv -- "$download" "$theme"
fi
if [[ ! -d "$HOME/.tmux/plugins/tpm" ]]; then
    git clone --depth 1 https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
fi

# Use the system Zsh path, shared with the Herdr pane configuration.
zsh_path=/bin/zsh
login_user=$(id -un)
if [[ ! -x "$zsh_path" ]] || ! grep -Fxq "$zsh_path" /etc/shells; then
    printf 'Cannot set login shell: %s must be installed and listed in /etc/shells.\n' "$zsh_path" >&2
    exit 1
fi
case $(uname -s) in
    Darwin)
        current_shell=$(dscl . -read "/Users/$login_user" UserShell)
        if [[ "$current_shell" != "UserShell: $zsh_path" ]]; then
            chsh -s "$zsh_path"
        fi
        ;;
    Linux)
        passwd_entry=$(getent passwd "$login_user")
        if [[ ${passwd_entry##*:} != "$zsh_path" ]]; then
            if ((EUID == 0)); then
                chsh -s "$zsh_path" "$login_user"
            else
                sudo chsh -s "$zsh_path" "$login_user"
            fi
        fi
        ;;
esac

#!/usr/bin/env bash
set -euo pipefail

# Install the assets used by the tracked shell config without running vendor
# shell installers that replace .zshrc or change the login shell.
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

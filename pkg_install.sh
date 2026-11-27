#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
os=$(uname -s)
bootstrap=false
backup=false
ghostty=true
for arg in "$@"; do
    case "$arg" in
        --bootstrap) bootstrap=true ;;
        --backup) backup=true ;;
        --no-ghostty) ghostty=false ;;
        -h|--help) echo 'Usage: pkg_install.sh [--bootstrap [--backup]] [--no-ghostty]'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$arg" >&2; exit 1 ;;
    esac
done
if $backup && ! $bootstrap; then echo '--backup requires --bootstrap.' >&2; exit 1; fi

export PATH="$HOME/.pi/agent/bin:$HOME/.local/bin:$PATH"
case "$os" in
    Darwin)
        if ! command -v brew >/dev/null; then
            for bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
                if [[ -x "$bin" ]]; then eval "$("$bin" shellenv)"; break; fi
            done
        fi
        command -v brew >/dev/null || { echo 'Install Homebrew first: https://brew.sh/' >&2; exit 1; }
        brew install coreutils tmux zsh jq bat stow eza htop neovim wget fzf git
        if ! command -v herdr >/dev/null; then brew install herdr; fi
        if $ghostty && ! command -v ghostty >/dev/null &&
            [[ ! -d /Applications/Ghostty.app && ! -d "$HOME/Applications/Ghostty.app" ]] &&
            ! brew list --cask ghostty >/dev/null 2>&1; then
            brew install --cask ghostty
        fi
        ;;
    Linux)
        [[ -r /etc/os-release ]] || { echo 'Cannot identify Linux distribution.' >&2; exit 1; }
        # shellcheck source=/dev/null
        . /etc/os-release
        case "${ID:-}" in
            debian|ubuntu) ;;
            *) echo 'This bootstrap supports macOS, Debian, and Ubuntu.' >&2; exit 1 ;;
        esac
        apt=(apt-get)
        if ((EUID != 0)); then apt=(sudo apt-get); fi
        "${apt[@]}" update
        "${apt[@]}" install -y ca-certificates curl git tmux zsh jq bat stow htop neovim wget fzf openssh-client
        ;;
    *) echo 'This bootstrap supports macOS, Debian, and Ubuntu.' >&2; exit 1 ;;
esac

# Download before execution, so a failed transfer can't run a partial installer.
install_from() (
    installer=$(mktemp)
    trap 'rm -f -- "$installer"' EXIT
    curl -fsSL "$1" -o "$installer"
    sh "$installer"
)
if ! command -v herdr >/dev/null; then install_from https://herdr.dev/install.sh; fi
if ! command -v pi >/dev/null; then install_from https://pi.dev/install.sh; fi
hash -r
herdr --version
pi --version

if $bootstrap; then
    if $backup; then ./setup_all.sh --backup; else ./setup_all.sh; fi
    ./shell_setup.sh
fi

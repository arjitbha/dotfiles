#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
os=$(uname -s)
bootstrap=false
backup=false
ghostty=true
worktrunk_only=false
for arg in "$@"; do
    case "$arg" in
        --bootstrap) bootstrap=true ;;
        --backup) backup=true ;;
        --no-ghostty) ghostty=false ;;
        --worktrunk-only) worktrunk_only=true ;;
        -h|--help) echo 'Usage: pkg_install.sh [--bootstrap [--backup]] [--no-ghostty] | --worktrunk-only'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$arg" >&2; exit 1 ;;
    esac
done
if $backup && ! $bootstrap; then echo '--backup requires --bootstrap.' >&2; exit 1; fi
if $worktrunk_only && { $bootstrap || ! $ghostty; }; then
    echo '--worktrunk-only cannot be combined with bootstrap or Ghostty options.' >&2
    exit 1
fi

install_worktrunk_linux() (
    if command -v wt >/dev/null; then exit 0; fi
    local_arch=$(uname -m)
    case "$local_arch" in
        aarch64) sha=92c68827a18b037c608b7728bcf7ce1d594771ac814bec7412a35129f276d4ae ;;
        x86_64) sha=e0dd5e5eb365890ddc7b255183c227e441fbb7da04cab5b72e54fa80fd21818b ;;
        *) printf 'No Worktrunk release for Linux architecture %s.\n' "$local_arch" >&2; exit 1 ;;
    esac
    version=v0.83.0
    target="worktrunk-$local_arch-unknown-linux-musl"
    archive="$target.tar.xz"
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    cd -- "$tmp"
    curl -fsSL "https://github.com/max-sixty/worktrunk/releases/download/$version/$archive" -o "$archive"
    printf '%s  %s\n' "$sha" "$archive" | sha256sum --check --status
    tar -xf "$archive" -- "$target/wt"
    mkdir -p -- "$HOME/.local/bin"
    install -m 0755 -- "$target/wt" "$HOME/.local/bin/wt"
)

export PATH="$HOME/.pi/agent/bin:$HOME/.local/bin:$PATH"
case "$os" in
    Darwin)
        if ! command -v brew >/dev/null; then
            for bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
                if [[ -x "$bin" ]]; then eval "$("$bin" shellenv)"; break; fi
            done
        fi
        command -v brew >/dev/null || { echo 'Install Homebrew first: https://brew.sh/' >&2; exit 1; }
        if ! command -v wt >/dev/null; then brew install worktrunk; fi
        if $worktrunk_only; then wt --version; exit 0; fi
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
        if ! $worktrunk_only; then
            apt=(apt-get)
            if ((EUID != 0)); then apt=(sudo apt-get); fi
            "${apt[@]}" update
            "${apt[@]}" install -y ca-certificates curl git tmux zsh jq bat stow htop neovim wget fzf openssh-client xz-utils
        fi
        install_worktrunk_linux
        if $worktrunk_only; then wt --version; exit 0; fi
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

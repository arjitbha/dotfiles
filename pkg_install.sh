#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
os=$(uname -s)
bootstrap=false
backup=false
worktrunk_only=false
orca_only=false
profile=
usage() {
    printf '%s\n' \
        'Usage: pkg_install.sh [--profile sandbox|server|client] [--bootstrap [--backup]]' \
        '       pkg_install.sh --profile sandbox|server|client --orca-only' \
        '       pkg_install.sh --worktrunk-only'
}
while (($#)); do
    case "$1" in
        --profile)
            if [[ -n $profile || $# -lt 2 ]]; then usage >&2; exit 2; fi
            profile=$2
            case "$profile" in sandbox|server|client) ;; *) usage >&2; exit 2 ;; esac
            shift
            ;;
        --orca-only) orca_only=true ;;
        --bootstrap) bootstrap=true ;;
        --backup) backup=true ;;
        --worktrunk-only) worktrunk_only=true ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done
if { $backup && ! $bootstrap; } ||
    { $worktrunk_only && { $bootstrap || $orca_only || [[ -n $profile ]]; }; } ||
    { $orca_only && { [[ -z $profile ]] || $bootstrap; }; }; then
    usage >&2
    exit 2
fi
if [[ -n $profile ]]; then
    # shellcheck source=orca/install.sh
    source ./orca/install.sh
    check_orca_profile "$profile" "$os"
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
if $orca_only; then
    install_orca_profile "$profile"
    exit 0
fi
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
if ! command -v pi >/dev/null; then install_from https://pi.dev/install.sh; fi
hash -r
pi --version

if [[ -n $profile ]]; then install_orca_profile "$profile"; fi

if $bootstrap; then
    if $backup; then ./setup_all.sh --backup; else ./setup_all.sh; fi
    ./shell_setup.sh
fi

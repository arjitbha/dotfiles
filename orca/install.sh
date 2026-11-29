# Sourced by pkg_install.sh. No role installs or starts a managed service.

orca_fail() { printf '%s\n' "$*" >&2; exit 1; }

check_orca_profile() {
    if [[ $1 != sandbox ]] && [[ -n ${SANDBOX_NAME:-}${SANDBOX_ID:-} || -f /etc/sandbox-persistent.sh ]]; then
        orca_fail 'Use --profile sandbox inside Docker Sandboxes; server and client installs belong on the host.'
    fi
    case "$1:$2" in
        client:Darwin) return ;;
        sandbox:Linux|server:Linux|client:Linux)
            local distro
            distro=$( . /etc/os-release; printf '%s' "${ID:-}" )
            case "$distro" in debian|ubuntu) ;; *) orca_fail 'Linux Orca profiles support Debian and Ubuntu.' ;; esac
            if [[ $1 != sandbox ]]; then
                case "$(uname -m)" in x86_64|aarch64) ;; *) orca_fail 'Orca requires Linux x86-64 or ARM64.' ;; esac
            fi
            ;;
        *) orca_fail "The $1 Orca profile is not supported on $2." ;;
    esac
}

orca_apt() {
    if ((EUID == 0)); then apt-get "$@"; else sudo apt-get "$@"; fi
}

orca_deb_installed() {
    [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]]
}

install_orca_sandbox() {
    # Orca Desktop deploys and updates the matching relay over SSH. node-pty
    # may need to build on Linux; leave relay files and sessions alone.
    if ! orca_deb_installed build-essential || ! orca_deb_installed python3; then
        orca_apt update
        orca_apt install -y build-essential python3
    fi
    printf '%s\n' 'Orca sandbox ready: connect from Orca Desktop via SSH to deploy or reuse orcad.'
}

# Pinned release digests from upstream. Update together with the version.
install_orca_linux() (
    local role=$1 version=1.4.281 asset sha arch release base dest launcher tmp linked
    case "$role:$(uname -m)" in
        server:x86_64) arch=x64; sha=5076e46d55d4221e55d2b3eec307be37c1f55a645b6535bb4b2fef378a759620 ;;
        server:aarch64) arch=arm64; sha=adee5c82e98c3c42b72378ae8cb3acc55a076c3982212f7cd31c9aaaea103d4a ;;
        client:x86_64) arch=amd64; sha=5155625ba9320909b43092e764c5e0b7fd6d2f175b55d1b458590e5bd116742d ;;
        client:aarch64) arch=arm64; sha=7faa36ccabf8be98b98473ed37dace6c0ff9ec590dcc94dd5f26fd51e2742fe9 ;;
    esac
    if [[ $role == client ]]; then
        if orca_deb_installed orca-ide; then echo 'Orca Desktop is already installed.'; exit 0; fi
        asset="orca-ide_${version}_${arch}.deb"
        tmp=$(mktemp -d)
    else
        asset="orca-server-linux-$arch.tar.gz"
        release="orca-server-$version-linux-$arch"
        base="$HOME/.local/opt/orca-server"
        dest="$base/$release"
        launcher="$HOME/.local/bin/orca-server"
        if [[ -L $launcher ]]; then
            linked=$(readlink -- "$launcher")
            case "$linked" in "$base"/orca-server-*/bin/orca-ide) ;; *) orca_fail "Not replacing existing $launcher" ;; esac
        elif [[ -e $launcher ]]; then
            orca_fail "Not replacing existing $launcher"
        fi
        if [[ -x $dest/bin/orca-ide ]]; then
            if [[ ${linked:-} != "$dest/bin/orca-ide" ]]; then
                mkdir -p -- "${launcher%/*}"
                ln -sfnT -- "$dest/bin/orca-ide" "$launcher"
            fi
            printf 'Orca Server is installed: %s\n' "$launcher"
            exit 0
        fi
        [[ ! -e $dest && ! -L $dest ]] || orca_fail "Incomplete install at $dest; move it aside before retrying."
        mkdir -p -- "$base" "${launcher%/*}"
        tmp=$(mktemp -d "$base/.install.XXXXXX")
    fi
    trap 'rm -rf -- "$tmp"' EXIT
    command -v curl >/dev/null || orca_fail 'Install curl first (or omit --orca-only to install shared dependencies).'
    curl -fsSL "https://github.com/stablyai/orca/releases/download/v$version/$asset" -o "$tmp/$asset"
    ( cd -- "$tmp"; printf '%s  %s\n' "$sha" "$asset" | sha256sum --check )
    if [[ $role == client ]]; then
        chmod 755 -- "$tmp"
        chmod 644 -- "$tmp/$asset"
        orca_apt update
        orca_apt install -y "$tmp/$asset"
    else
        tar -xzf "$tmp/$asset" -C "$tmp"
        [[ -x $tmp/$release/bin/orca-ide ]] || orca_fail 'Orca Server launcher missing from the release archive.'
        mv -T -- "$tmp/$release" "$dest"
        ln -sfnT -- "$dest/bin/orca-ide" "$launcher"
        printf 'Installed Orca Server: %s (not started)\n' "$launcher"
    fi
)

install_orca_profile() {
    case "$1:$os" in
        sandbox:Linux) install_orca_sandbox ;;
        server:Linux|client:Linux) install_orca_linux "$1" ;;
        client:Darwin)
            if ! command -v brew >/dev/null; then
                for bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
                    if [[ -x $bin ]]; then eval "$("$bin" shellenv)"; break; fi
                done
            fi
            command -v brew >/dev/null || orca_fail 'Install Homebrew first: https://brew.sh/'
            if [[ ! -d /Applications/Orca.app && ! -d $HOME/Applications/Orca.app ]] &&
                ! brew list --cask orca >/dev/null 2>&1; then
                brew install --cask stablyai/orca/orca
            else
                echo 'Orca Desktop is already installed.'
            fi
            ;;
    esac
}

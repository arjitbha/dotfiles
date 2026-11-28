#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
repo=$(pwd -P)
home=$(cd -- "$HOME" && pwd -P)
export PATH="$HOME/.pi/agent/bin:$HOME/.local/bin:$PATH"

fail() { printf '%s\n' "$*" >&2; exit 1; }
backup=false
dry_run=false
settings_only=false
while (($#)); do
    case "$1" in
        --backup) backup=true ;;
        --dry-run) dry_run=true ;;
        --pi-settings-only) settings_only=true ;;
        -h|--help) echo 'Usage: setup_all.sh [--dry-run | --backup | --pi-settings-only]'; exit 0 ;;
        *) fail "Unknown option: $1" ;;
    esac
    shift
done
if { $backup && $dry_run; } || { $settings_only && { $backup || $dry_run; }; }; then
    fail 'Choose at most one option.'
fi
[[ -z ${PI_CODING_AGENT_DIR:-} && -z ${HERDR_CONFIG_PATH:-} && ${XDG_CONFIG_HOME:-$HOME/.config} == "$HOME/.config" ]] ||
    fail 'This bootstrap expects the default Pi and Herdr config paths; unset custom directory overrides first.'
command -v jq >/dev/null || fail 'Install jq first (see pkg_install.sh).'

baseline="$repo/pi/.pi/agent/settings.json"
settings="$home/.pi/agent/settings.json"
obj='if type == "object" then . else error("expected a settings object") end'
validate_settings() {
    jq -e -s 'length == 1 and (.[0] | type == "object")' "$1" >/dev/null
}
validate_settings "$baseline"
for dir in "$home/.pi" "$home/.pi/agent"; do
    [[ ! -L "$dir" ]] || fail "Pi settings directory must not be symlinked: $dir"
    [[ ! -e "$dir" || -d "$dir" ]] || fail "Expected a directory: $dir"
done
if [[ -e "$settings" || -L "$settings" ]]; then
    [[ -f "$settings" && ! -L "$settings" ]] || fail "Expected a regular Pi settings file: $settings"
    validate_settings "$settings" || fail "Invalid Pi settings: $settings"
fi

sync_settings() {
    mkdir -p -- "$(dirname -- "$settings")"
    local input=/dev/null tmp
    if [[ -f "$settings" ]]; then input=$settings; fi
    tmp=$(mktemp "${settings}.XXXXXX")
    if ! jq -n --slurpfile live "$input" --slurpfile baseline "$baseline" \
        "((\$live[0] // {}) | $obj) * (\$baseline[0] | $obj)" > "$tmp"; then
        rm -f -- "$tmp"
        fail 'Pi settings merge failed; the live file was not changed.'
    fi
    if cmp -s -- "$tmp" "$settings"; then
        rm -f -- "$tmp"
    else
        mv -f -- "$tmp" "$settings"
        printf 'Synced %s\n' "$settings"
    fi
}

if $settings_only; then
    sync_settings
    exit 0
fi

command -v stow >/dev/null || fail 'Install GNU Stow first (see pkg_install.sh).'
if ! $dry_run; then
    command -v pi >/dev/null && command -v herdr >/dev/null || fail 'Install Pi and Herdr first (see pkg_install.sh).'
fi

# settings.json is a baseline, not a live link: Pi writes runtime state there.
stow_args=(--dir="$repo" --target="$home" --no-folding --ignore='(^|/)settings\.json$')
packages=(alias bash env git scripts stow tmux zsh herdr pi)
preview() { LC_ALL=C stow --simulate --verbose "${stow_args[@]}" "${packages[@]}"; }
if ! result=$(preview 2>&1); then
    printf '%s\n' "$result" >&2
    $backup || fail 'No files changed. Resolve the conflicts or rerun with --backup.'
    # Only back up regular files at conflicting leaf paths reported by Stow.
    # Links, directories, and paths reached through a symlink need manual resolution.
    conflicts=()
    regular='over existing target (.+) since neither a link nor a directory and --adopt not specified$'
    while IFS= read -r line; do
        [[ $line == '  * '* ]] || continue
        [[ $line =~ $regular ]] || fail 'Cannot auto-back up this conflict; resolve it manually.'
        rel=${BASH_REMATCH[1]}
        case "$rel" in /*|../*|*/../*|*/..) fail "Unsafe backup path: $rel" ;; esac
        target="$home/$rel"
        parent=$(dirname -- "$target")
        [[ -f "$target" && ! -L "$target" && $(cd -- "$parent" && pwd -P) == "$parent" ]] ||
            fail "Not a regular file under HOME: $target"
        conflicts+=("$rel")
    done <<< "$result"
    ((${#conflicts[@]})) || fail 'No regular-file conflicts found.'
    state="$home/.local/state/dotfiles"
    case "$state/" in "$repo/"*) fail 'Backup location must be outside the checkout.' ;; esac
    for dir in "$home/.local" "$home/.local/state" "$state"; do
        [[ ! -L "$dir" ]] || fail "Backup path contains a symlink: $dir"
    done
    mkdir -p -- "$state"
    saved=$(mktemp -d "$state/backup.XXXXXX")
    printf 'Backing up conflicts to %s\n' "$saved"
    for rel in "${conflicts[@]}"; do
        mkdir -p -- "$saved/$(dirname -- "$rel")"
        mv -- "$home/$rel" "$saved/$rel"
    done
    if ! preview; then
        for rel in "${conflicts[@]}"; do mv -- "$saved/$rel" "$home/$rel"; done
        fail 'Stow still reports conflicts; restored the files.'
    fi
else
    printf '%s\n' "$result"
fi
$dry_run && exit 0

stow "${stow_args[@]}" "${packages[@]}"
[[ $(cd -- "$(dirname -- "$settings")" && pwd -P) == "$home/.pi/agent" ]] ||
    fail 'Pi settings directory must not be symlinked.'
sync_settings
herdr integration install pi
if command -v wt >/dev/null; then
    wt config plugins pi install --yes
fi

# Full and Lite share the same plugin ID; only Full provides document review.
annotate=$(herdr plugin list --plugin annotate --json)
annotate_full=$(jq -r '
    .result.plugins | any(.plugin_id == "annotate" and any(.actions[]; .id == "open"))
' <<< "$annotate")
if [[ $annotate_full == false ]]; then
    herdr plugin install --yes plannotator/herdr-annotate
fi

pi update --extensions

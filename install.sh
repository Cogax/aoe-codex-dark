#!/bin/bash
# The final line starts the install after the shell has read the complete script.
set -euo pipefail
umask 077

fail() { printf '%s\n' "$*" >&2; exit 1; }

asset() {
    local source=$1 hash=$2 dest="$stage/${1##*/}"
    if [[ -n "$local_dir" ]]; then
        cp "$local_dir/$source" "$dest"
    else
        curl -q -fsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 60 \
            "https://raw.githubusercontent.com/Cogax/aoe-codex-dark/v$version/$source" -o "$dest"
    fi
    [[ "$(shasum -a 256 < "$dest" | cut -d ' ' -f1)" == "$hash" ]] || fail "Checksum mismatch for $source."
}

cleanup() {
    if [[ -n "$previous" && -d "$previous" && ! -e "$target" ]]; then
        mv "$previous" "$target" || printf 'Restore the previous app from %s\n' "$previous" >&2
    fi
    if [[ -n "$stage" ]]; then rm -rf "$stage"; fi
    rmdir "$lock" || true
}

check_target() {
    [[ ! -L "$target" && ! -L "$palette" ]] || fail "Refusing to replace a symbolic link."
    if [[ -e "$target" ]]; then
        old="$target/Contents/Info.plist"
        [[ -f "$old" && "$(plutil -extract CFBundleIdentifier raw "$old")" == "$bundle" &&
           "$(plutil -extract CFBundleExecutable raw "$old")" == AoEDashboard ]] ||
            fail "A different app already exists at $target."
        codesign --verify --strict "$target" || fail "The current app has changed. Move it aside before installing."
        processes=$(ps -axww -o comm=)
        if grep -Fxq "$target/Contents/MacOS/AoEDashboard" <<<"$processes"; then
            fail "Quit the dashboard app first. Keep the aoe service running."
        fi
    fi
}

install_theme() {
    version=1.1.0
    local_dir=
    launch=yes
    for arg in "$@"; do
        case "$arg" in
            --local) local_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P) ;;
            --no-open) launch=no ;;
            *) fail "Usage: bash install.sh [--local] [--no-open]" ;;
        esac
    done
    [[ $(uname -s) == Darwin && "$HOME" == /* && "$HOME" != / && $EUID != 0 ]] ||
        fail "Run this as your normal macOS user."
    [[ -z "${AOE_DAEMON_URL:-}" ]] || fail "Use a local dashboard without AOE_DAEMON_URL."
    aoe=$(type -P aoe) || fail "Install Agent of Empires first."
    [[ "$aoe" == /* && -x "$aoe" ]] || fail "Add the absolute location of aoe to PATH."
    xcrun --find swiftc >/dev/null || fail "Run xcode-select --install first."
    themes=$("$aoe" --no-autostart theme dir)
    [[ "$themes" == /* && "$themes" != / && "$themes" != *$'\n'* ]] || fail "Invalid theme directory."
    palette="$themes/codex-dark.toml"
    apps="$HOME/Applications"
    target="$apps/Agent of Empires.app"
    lock="$apps/.aoe-codex-dark-install.lock"
    mkdir -p "$apps"
    mkdir "$lock" 2>/dev/null || fail "Could not lock $lock. Check for another install."
    stage=
    previous=
    trap cleanup EXIT
    trap 'exit 1' HUP INT TERM
    stage=$(mktemp -d "$apps/.aoe-codex-dark.XXXXXXXX")
    app="$stage/Agent of Empires.app"
    plist="$app/Contents/Info.plist"
    resources="$app/Contents/Resources"
    executable="$app/Contents/MacOS/AoEDashboard"
    bundle=local.cogax.aoe

    check_target

    asset codex-dark.toml 8f60fd26a644cc54fb9e11c7248bc68400fcf2cfe9865f38cc303723246b5e1a
    asset codex-dark.css af662f7d55c53b5af725d996dde957533b1746cf80428f62e3647443277f09d3
    asset macos/main.swift f15058f7499d071a00b1eaf8aa814f6c7d0d51ef65fd0c36cccee94614ab5a44
    if [[ -e "$palette" ]]; then
        [[ -f "$palette" ]] && cmp -s "$stage/codex-dark.toml" "$palette" ||
            fail "Move your edited $palette aside before installing."
    fi
    "$aoe" --no-autostart url >/dev/null 2>&1 || fail "Start the local dashboard with aoe serve first."

    printf 'Building Codex Dark %s for macOS...\n' "$version"
    mkdir -p "$resources" "$app/Contents/MacOS"
    cp "$stage/codex-dark.css" "$resources/"
    plutil -create xml1 "$plist"
    plutil -insert CFBundleIdentifier -string "$bundle" "$plist"
    plutil -insert CFBundleExecutable -string AoEDashboard "$plist"
    plutil -insert CFBundleName -string "Agent of Empires" "$plist"
    plutil -insert CFBundlePackageType -string APPL "$plist"
    plutil -insert CFBundleVersion -string 3 "$plist"
    plutil -insert CFBundleShortVersionString -string "$version" "$plist"
    plutil -insert AoEExecutable -string "$aoe" "$plist"
    plutil -insert NSAppTransportSecurity -json '{"NSAllowsLocalNetworking":true}' "$plist"
    icon="$target/Contents/Resources/app.icns"
    if [[ -f "$icon" && ! -L "$icon" ]]; then
        cp "$icon" "$resources/app.icns"
        plutil -insert CFBundleIconFile -string app.icns "$plist"
    fi
    xcrun swiftc "$stage/main.swift" -o "$executable"
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"

    mkdir -p "$themes"
    if [[ ! -e "$palette" ]]; then
        cp -n "$stage/codex-dark.toml" "$palette"
    fi
    cmp -s "$stage/codex-dark.toml" "$palette" || fail "The palette changed during installation."
    "$executable" --select-theme
    "$executable" --check-theme

    check_target
    if [[ -d "$target" ]]; then
        backups="$HOME/Library/Application Support/AoE Codex Dark/Backups"
        mkdir -p "$backups"
        previous="$(mktemp -d "$backups/XXXXXXXX")/previous-bundle"
        mv "$target" "$previous"
        printf 'Previous app saved at %s\n' "$previous"
    fi
    mv "$app" "$target"
    printf 'Installed %s at %s\n' "$version" "$target"
    if [[ "$launch" == yes ]]; then open "$target"; fi
}
install_theme "$@"

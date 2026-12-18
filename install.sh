#!/usr/bin/env bash

set -euo pipefail

install_path="${ONEDNS_INSTALL_PATH:-/usr/local/bin/onedns}"
source_location="${1:-${ONEDNS_SCRIPT_URL:-https://raw.githubusercontent.com/BDadmehr0/onedns/main/onedns.sh}}"
tmp="$(mktemp "${TMPDIR:-/tmp}/onedns.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT

if [[ -f "$source_location" ]]; then
    cp -- "$source_location" "$tmp"
elif command -v curl >/dev/null 2>&1; then
    curl -fsSL "$source_location" -o "$tmp"
elif command -v wget >/dev/null 2>&1; then
    wget -qO "$tmp" "$source_location"
else
    printf 'curl or wget is required to download OneDNS.\n' >&2
    exit 1
fi

if [[ ! -s "$tmp" ]] || ! bash -n "$tmp"; then
    printf 'The downloaded OneDNS script is invalid.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    mkdir -p -- "$(dirname -- "$install_path")"
    cp -- "$tmp" "$install_path"
    chmod 755 -- "$install_path"
else
    if ! command -v sudo >/dev/null 2>&1; then
        printf 'Root privileges or sudo are required for installation.\n' >&2
        exit 1
    fi
    sudo mkdir -p -- "$(dirname -- "$install_path")"
    sudo cp -- "$tmp" "$install_path"
    sudo chmod 755 -- "$install_path"
fi

printf 'OneDNS installed at %s\n' "$install_path"
printf 'Run it with: %s\n' "$install_path"

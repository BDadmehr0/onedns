#!/usr/bin/env bash

set -u

RESOLV_CONF="${ONEDNS_RESOLV_CONF:-/etc/resolv.conf}"
BACKUP_FILE="${ONEDNS_BACKUP_FILE:-${RESOLV_CONF}.onedns.bak}"
INSTALL_PATH="${ONEDNS_INSTALL_PATH:-/usr/local/bin/onedns}"

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    RED=$'\033[31m'
    GREEN=$'\033[32m'
    YELLOW=$'\033[33m'
    BLUE=$'\033[34m'
    RESET=$'\033[0m'
else
    RED=""
    GREEN=""
    YELLOW=""
    BLUE=""
    RESET=""
fi

dns_names=(google cloudflare quad9 opendns adguard default electro shecan)
dns_labels=("Google" "Cloudflare" "Quad9" "OpenDNS" "AdGuard" "403 Online" "Electro" "Shecan")
dns_values=(
    "8.8.8.8,8.8.4.4"
    "1.1.1.1,1.0.0.1"
    "9.9.9.9,149.112.112.112"
    "208.67.222.222,208.67.220.220"
    "94.140.14.14,94.140.15.15"
    "10.202.10.202,10.202.10.102"
    "78.157.42.101,78.157.42.100"
    "178.22.122.100,185.51.200.2"
)

print_header() {
    printf '%sOneDNS%s\n' "$BLUE" "$RESET"
}

usage() {
    cat <<EOF
Usage: onedns [command]

Commands:
  list                 List available DNS providers
  use <name>           Switch to a DNS provider
  reset                Use Google DNS
  current              Show the current resolver configuration
  restore              Restore the original resolver configuration
  install              Install onedns in $INSTALL_PATH
  uninstall            Remove the installed command
  help                 Show this help
EOF
}

require_root() {
    if (( EUID != 0 )); then
        printf '%sRoot privileges are required for this operation.%s\n' "$RED" "$RESET" >&2
        return 1
    fi
}

backup_dns() {
    if [[ ! -e "$BACKUP_FILE" ]]; then
        if ! cp -p -- "$RESOLV_CONF" "$BACKUP_FILE"; then
            printf '%sUnable to create the DNS backup.%s\n' "$RED" "$RESET" >&2
            return 1
        fi
        printf '%sBackup created: %s%s\n' "$YELLOW" "$BACKUP_FILE" "$RESET"
    fi
}

change_dns() {
    local name="$1"
    local servers="$2"
    local tmp server
    local -a server_list

    require_root || return 1
    if [[ ! -f "$RESOLV_CONF" ]]; then
        printf '%sResolver file not found: %s%s\n' "$RED" "$RESOLV_CONF" "$RESET" >&2
        return 1
    fi
    if [[ -z "$servers" ]]; then
        printf '%sNo DNS servers were provided.%s\n' "$RED" "$RESET" >&2
        return 1
    fi

    backup_dns || return 1
    tmp="$(mktemp "${TMPDIR:-/tmp}/onedns.XXXXXX")" || return 1
    if ! sed '/^[[:space:]]*nameserver[[:space:]]/d' "$RESOLV_CONF" > "$tmp"; then
        rm -f -- "$tmp"
        printf '%sUnable to read the resolver configuration.%s\n' "$RED" "$RESET" >&2
        return 1
    fi

    IFS=',' read -r -a server_list <<< "$servers"
    for server in "${server_list[@]}"; do
        if [[ ! "$server" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
            rm -f -- "$tmp"
            printf '%sInvalid DNS server: %s%s\n' "$RED" "$server" "$RESET" >&2
            return 1
        fi
        if ! printf 'nameserver %s\n' "$server" >> "$tmp"; then
            rm -f -- "$tmp"
            return 1
        fi
    done

    if ! cat "$tmp" > "$RESOLV_CONF"; then
        rm -f -- "$tmp"
        printf '%sUnable to update %s.%s\n' "$RED" "$RESOLV_CONF" "$RESET" >&2
        return 1
    fi
    rm -f -- "$tmp"
    printf '%sDNS changed to %s (%s).%s\n' "$GREEN" "$name" "$servers" "$RESET"
}

restore_dns() {
    require_root || return 1
    if [[ ! -f "$BACKUP_FILE" ]]; then
        printf '%sNo DNS backup was found.%s\n' "$RED" "$RESET" >&2
        return 1
    fi
    if ! cat "$BACKUP_FILE" > "$RESOLV_CONF"; then
        printf '%sUnable to restore %s.%s\n' "$RED" "$RESOLV_CONF" "$RESET" >&2
        return 1
    fi
    printf '%sOriginal DNS restored from %s.%s\n' "$GREEN" "$BACKUP_FILE" "$RESET"
}

show_current() {
    if [[ ! -r "$RESOLV_CONF" ]]; then
        printf '%sUnable to read %s.%s\n' "$RED" "$RESOLV_CONF" "$RESET" >&2
        return 1
    fi
    cat "$RESOLV_CONF"
}

list_dns() {
    local i
    print_header
    for i in "${!dns_names[@]}"; do
        printf '%s%s)%s %s (%s)%s  %s\n' "$BLUE" "$((i + 1))" "$RESET" "${dns_labels[$i]}" "${dns_names[$i]}" "$RESET" "${dns_values[$i]}"
    done
}

use_dns() {
    local requested="$1"
    local i
    for i in "${!dns_names[@]}"; do
        if [[ "$requested" == "${dns_names[$i]}" ]]; then
            change_dns "${dns_names[$i]}" "${dns_values[$i]}"
            return
        fi
    done
    printf '%sUnknown DNS provider: %s%s\n' "$RED" "$requested" "$RESET" >&2
    return 1
}

dns_menu() {
    local choice i
    while true; do
        list_dns
        printf '%s00)%s Back\n' "$BLUE" "$RESET"
        read -r -p 'Select DNS: ' choice || return 1
        if [[ "$choice" == "00" ]]; then
            return 0
        fi
        for i in "${!dns_names[@]}"; do
            if [[ "$choice" == "$((i + 1))" ]]; then
                change_dns "${dns_names[$i]}" "${dns_values[$i]}"
                return
            fi
        done
        printf '%sInvalid DNS option.%s\n' "$RED" "$RESET"
    done
}

install_onedns() {
    local source
    source="$(readlink -f -- "${BASH_SOURCE[0]}" 2>/dev/null || printf '%s' "${BASH_SOURCE[0]}")"
    require_root || return 1
    if [[ "$source" == "$INSTALL_PATH" ]]; then
        printf '%sOneDNS is already installed.%s\n' "$YELLOW" "$RESET"
        return 0
    fi
    if ! mkdir -p -- "$(dirname -- "$INSTALL_PATH")"; then
        return 1
    fi
    if ! cp -- "$source" "$INSTALL_PATH" || ! chmod 755 -- "$INSTALL_PATH"; then
        printf '%sInstallation failed.%s\n' "$RED" "$RESET" >&2
        return 1
    fi
    printf '%sInstalled OneDNS at %s.%s\n' "$GREEN" "$INSTALL_PATH" "$RESET"
}

uninstall_onedns() {
    local answer
    require_root || return 1
    if [[ "${1:-}" != "--yes" ]]; then
        read -r -p "Uninstall OneDNS? Type 'yes' to confirm: " answer || return 1
        if [[ "$answer" != "yes" ]]; then
            printf 'Uninstallation cancelled.\n'
            return 0
        fi
    fi
    if [[ -e "$INSTALL_PATH" ]]; then
        if ! rm -f -- "$INSTALL_PATH"; then
            return 1
        fi
        printf '%sOneDNS was removed.%s\n' "$GREEN" "$RESET"
    else
        printf '%sOneDNS is not installed.%s\n' "$YELLOW" "$RESET"
    fi
    if [[ -e "$BACKUP_FILE" ]]; then
        printf 'DNS backup retained at %s\n' "$BACKUP_FILE"
    fi
}

interactive_menu() {
    local choice
    while true; do
        print_header
        printf '%s[1]%s DNS options\n' "$BLUE" "$RESET"
        printf '%s[2]%s Reset DNS (Google)\n' "$BLUE" "$RESET"
        printf '%s[3]%s List DNS providers\n' "$BLUE" "$RESET"
        printf '%s[4]%s Show current DNS\n' "$BLUE" "$RESET"
        printf '%s[5]%s Restore original DNS\n' "$BLUE" "$RESET"
        printf '%s[6]%s Install system-wide\n' "$BLUE" "$RESET"
        printf '%s[7]%s Uninstall\n' "$BLUE" "$RESET"
        printf '%s[00]%s Exit\n' "$BLUE" "$RESET"
        read -r -p 'Select: ' choice || break
        case "$choice" in
            1) dns_menu ;;
            2) use_dns google ;;
            3) list_dns ;;
            4) show_current ;;
            5) restore_dns ;;
            6) install_onedns ;;
            7) uninstall_onedns ;;
            00|q|Q) break ;;
            *) printf '%sInvalid command.%s\n' "$RED" "$RESET" ;;
        esac
    done
    return 0
}

main() {
    case "${1:-}" in
        "")
            interactive_menu
            ;;
        list)
            list_dns
            ;;
        use)
            if [[ $# -ne 2 ]]; then
                printf 'Usage: onedns use <name>\n' >&2
                return 1
            fi
            use_dns "$2"
            ;;
        reset)
            use_dns google
            ;;
        current)
            show_current
            ;;
        restore)
            restore_dns
            ;;
        install)
            install_onedns
            ;;
        uninstall)
            if [[ $# -eq 2 && "$2" == "--yes" ]]; then
                uninstall_onedns --yes
            else
                uninstall_onedns
            fi
            ;;
        help|-h|--help)
            usage
            ;;
        *)
            printf 'Unknown command: %s\n' "${1:-}" >&2
            usage >&2
            return 1
            ;;
    esac
}

main "$@"

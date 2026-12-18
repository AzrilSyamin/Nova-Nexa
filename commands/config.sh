run_hosts_sync_dir() {
    # ── Hosts sync drive (the Windows folder the hosts bridge syncs to) ──
    # DNS lives in run_dns, updates in run_update — this is the only
    # remaining config concern so it gets its own entry point.
    local CONFIG_FILE="$HOME/.config/nexa/config.sh"

    # Load current value
    if [ -f "$CONFIG_FILE" ]; then
        source "$CONFIG_FILE"
    fi

    local current_dir="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
    local current_drive=$(echo "$current_dir" | cut -d'/' -f3)

    nexa_header "NOVA NEXA - HOSTS SYNC DRIVE"
    echo -e "\n${YELLOW}Current Settings:${NC}"
    printf "  ${CYAN}%-25s${NC} %s\n" "Hosts Sync Directory:" "$current_dir"
    echo ""

    read -p "  Enter new Windows drive letter (e.g. D, E — blank to cancel): " new_drive
    if [ -z "$new_drive" ]; then
        echo "  Cancelled. No changes made."
        return 0
    fi

    new_drive_lower=$(echo "$new_drive" | tr '[:upper:]' '[:lower:]')
    new_dir="/mnt/${new_drive_lower}/wsl-hosts-sync"

    # Validate: check if the new path exists
    if [ ! -d "$new_dir" ]; then
        echo -e "  ${RED}⚠ Warning: '$new_dir' does not exist.${NC}"
        echo -e "  Make sure you have created 'wsl-hosts-sync' folder on ${new_drive}: in Windows."
        read -p "  Save anyway? (y/N): " force_save
        [[ ! "$force_save" =~ ^[Yy]$ ]] && { echo "  Cancelled."; return 0; }
    fi

    # Update the config file
    if [ -f "$CONFIG_FILE" ]; then
        sed -i "s|NEXA_HOSTS_SYNC_DIR=.*|NEXA_HOSTS_SYNC_DIR=\"$new_dir\"|" "$CONFIG_FILE"
    else
        mkdir -p "$(dirname "$CONFIG_FILE")"
        echo "NEXA_HOSTS_SYNC_DIR=\"$new_dir\"" > "$CONFIG_FILE"
    fi

    # Reload the config in current session
    source "$CONFIG_FILE"
    NEXA_HOSTS_SYNC_DIR="$new_dir"

    echo -e "  ${GREEN}✓ Config updated! Hosts Sync directory is now: $new_dir${NC}"
    echo -e "  ${YELLOW}Changes take effect immediately.${NC}"
}

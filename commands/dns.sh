run_dns() {
    # ══════════════════════════════════════════════════════════════
    #  dns — Status & manual refresh for dnsmasq + NRPT wildcard DNS
    #
    #  Usage:
    #    dns            (interactive)
    # ══════════════════════════════════════════════════════════════

    nexa_header "NOVA NEXA - DNS STATUS"

    echo -e "\n${YELLOW}dnsmasq (WSL):${NC}"
    ensure_dnsmasq_config

    local ip
    ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    printf "  %-14s : %s\n" "WSL IP" "${ip:-unknown}"

    local HOSTS_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
    local last_ip
    last_ip=$(cat "$HOSTS_SYNC_DIR/last-wsl-ip" 2>/dev/null)
    printf "  %-14s : %s\n" "Last NRPT IP" "${last_ip:-never synced}"

    # ── Networking mode check ──────────────────────────────────────────
    # Wildcard DNS needs NAT mode (default). Detect via wslinfo, fall back
    # to the resolv.conf heuristic. In mirrored mode there is no separate
    # WSL IP, so NRPT has nothing to point at — dnsmasq itself is fine, but
    # the Windows→WSL hop does not apply.
    local mode="unknown"
    if command -v wslinfo >/dev/null 2>&1; then
        mode=$(wslinfo --networking-mode 2>/dev/null)
    fi
    if [ -z "$mode" ] || [ "$mode" = "unknown" ]; then
        if grep -q "nameserver 10.255.255.254" /etc/resolv.conf 2>/dev/null; then
            mode="nat"
        fi
    fi
    printf "  %-14s : %s\n" "Network mode" "$mode"

    if [ "$mode" = "mirrored" ]; then
        echo -e "\n  ${YELLOW}⚠ Mirrored mode is active — wildcard DNS will not work from Windows.${NC}"
        echo -e "  To switch to NAT mode (the default):"
        echo -e "    1. In Windows Notepad open: ${CYAN}%UserProfile%\\.wslconfig${NC}"
        echo -e "    2. Delete the line: ${CYAN}networkingMode=mirrored${NC}"
        echo -e "    3. In PowerShell run: ${CYAN}wsl --shutdown${NC}"
        echo -e "    4. Reopen your WSL terminal and run: ${CYAN}nexa dns${NC}"
    elif [ "$mode" != "nat" ]; then
        echo -e "\n  ${YELLOW}⚠ Could not confirm NAT mode — if subdomains fail to resolve from Windows,"
        echo -e "  check %UserProfile%\\.wslconfig for a networkingMode=mirrored line and remove it.${NC}"
    elif [ "$ip" != "$last_ip" ]; then
        echo -e "\n  ${YELLOW}⚠ WSL IP changed since last sync — refresh recommended.${NC}"
    fi

    echo -e "\n${YELLOW}What would you like to do?${NC}"
    local choice=""
    if ! choice=$(nexa_pick "Choose option: " \
            "Refresh NRPT now (queue to Windows watcher)" \
            "Cancel"); then
        echo "  Cancelled."
        return 0
    fi

    case $choice in
        "Refresh NRPT now (queue to Windows watcher)") refresh_nrpt_via_bridge ;;
        *) echo "  Cancelled." ;;
    esac
}

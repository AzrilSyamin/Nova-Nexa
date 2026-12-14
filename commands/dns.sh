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
        echo -e "    1. In Windows Notepad open: ${CYAN}%UserProfile%\\\\.wslconfig${NC}"
        echo -e "    2. Delete the line: ${CYAN}networkingMode=mirrored${NC}"
        echo -e "    3. In PowerShell run: ${CYAN}wsl --shutdown${NC}"
        echo -e "    4. Reopen your WSL terminal and run: ${CYAN}nexa > settings → DNS / NRPT status & refresh${NC}"
    elif [ "$mode" != "nat" ]; then
        echo -e "\n  ${YELLOW}⚠ Could not confirm NAT mode — if subdomains fail to resolve from Windows,"
        echo -e "  check %UserProfile%\\\\.wslconfig for a networkingMode=mirrored line and remove it.${NC}"
    elif [ "$ip" != "$last_ip" ]; then
        echo -e "\n  ${YELLOW}⚠ WSL IP changed since last sync — refresh recommended.${NC}"
    fi

    echo -e "\n${YELLOW}What would you like to do?${NC}"
    local choice=""
    if ! choice=$(nexa_pick "Choose option: " \
            "Refresh NRPT now (queue to Windows watcher)" \
            "Test wildcard resolution (probe.dev.test @ dnsmasq)" \
            "View dnsmasq config" \
            "Cancel"); then
        echo "  Cancelled."
        return 0
    fi

    case $choice in
        "Refresh NRPT now (queue to Windows watcher)")
            refresh_nrpt_via_bridge ;;
        "Test wildcard resolution (probe.dev.test @ dnsmasq)")
            echo ""
            local _wip
            _wip=$(hostname -I 2>/dev/null | awk '{print $1}')
            echo -e "  Querying ${CYAN}probe.dev.test${NC} @ ${_wip:-unknown} (dnsmasq in WSL)..."
            if [ -z "$_wip" ]; then
                echo -e "  ${YELLOW}⚠ Could not determine WSL IP.${NC}"
            elif command -v dig >/dev/null 2>&1; then
                local _res
                _res=$(dig "@${_wip}" probe.dev.test +short +time=3 +tries=1 2>/dev/null | head -3)
                echo -e "  Result: ${_res:-<no answer>}"
                case "$_res" in
                    *"$_wip"*)
                        echo -e "  ${GREEN}✓ probe.dev.test resolves to the WSL IP — wildcard DNS OK (WSL side).${NC}" ;;
                    *)
                        echo -e "  ${YELLOW}⚠ probe.dev.test did not resolve to the WSL IP — check dnsmasq via 'View dnsmasq config'.${NC}" ;;
                esac
            elif command -v nslookup >/dev/null 2>&1; then
                nslookup probe.dev.test "${_wip}" 2>/dev/null | grep -A2 "Name:" | head -4
                echo -e "  ${YELLOW}If an Address line above shows ${_wip}, wildcard DNS works (WSL side).${NC}"
            else
                echo -e "  ${YELLOW}Install dnsutils to run this test: sudo apt install dnsutils${NC}"
            fi
            echo -e "  ${YELLOW}Note: this tests the WSL side only. From Windows, verify with Resolve-DnsName (not nslookup).${NC}"
            ;;
        "View dnsmasq config")
            echo ""
            if [ -f /etc/dnsmasq.d/nexa.conf ]; then
                nexa_header "dnsmasq config (/etc/dnsmasq.d/nexa.conf)"
                cat /etc/dnsmasq.d/nexa.conf
            else
                echo -e "  ${YELLOW}No /etc/dnsmasq.d/nexa.conf found — dnsmasq was not installed by Nova Nexa yet.${NC}"
                echo -e "  ${YELLOW}Re-run the installer (full setup), or: sudo bash /opt/nexa/script/11_dnsmasq.sh${NC}"
            fi
            ;;
        *) echo "  Cancelled." ;;
    esac
}

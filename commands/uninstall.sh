run_uninstall() {
    local INSTALL_DIR="/opt/nexa"
    local CONFIG_DIR="$HOME/.config/nexa"
    local BIN_LINK="/usr/local/bin/nexa"

    nexa_header "NOVA NEXA - UNINSTALL"

    echo -e "\n  ${RED}⚠ This will remove Nova Nexa from your system.${NC}"
    echo -e "  The following will be deleted:"
    echo -e "    - $INSTALL_DIR          (tool files)"
    echo -e "    - $BIN_LINK (CLI symlink)"
    echo -e "    - /usr/local/bin/phpswitch   (PHP version switcher shim)"
    echo -e "    - $CONFIG_DIR     (your settings)"
    echo -e "\n  ${YELLOW}Note: Your projects in /var/www/projects/ (linked as ~/projects/) will NOT be affected.${NC}"

    echo -e ""
    read -p "  Are you sure? Type 'yes' to confirm: " confirm

    if [ "$confirm" != "yes" ]; then
        echo -e "\n  ${GREEN}Uninstall cancelled.${NC}"
        return 0
    fi

    echo -e "\n  ${BLUE}Removing Nova Nexa...${NC}"

    # 1. Remove binary symlink
    if [ -L "$BIN_LINK" ]; then
        echo -n "  Removing CLI symlink...   "
        sudo rm "$BIN_LINK"
        echo -e "${GREEN}✓${NC}"
    fi

    # 1b. Remove the phpswitch shim (it only works with nexa installed)
    if [ -f /usr/local/bin/phpswitch ]; then
        echo -n "  Removing phpswitch...     "
        sudo rm -f /usr/local/bin/phpswitch
        echo -e "${GREEN}✓${NC}"
    fi

    # 2. Remove tool directory
    if [ -d "$INSTALL_DIR" ]; then
        echo -n "  Removing tool files...    "
        sudo rm -rf "$INSTALL_DIR"
        echo -e "${GREEN}✓${NC}"
    fi

    # 3. Remove user config directory
    if [ -d "$CONFIG_DIR" ]; then
        echo -n "  Removing user config...   "
        rm -rf "$CONFIG_DIR"
        echo -e "${GREEN}✓${NC}"
    fi

    # 4. Remove dnsmasq wildcard config & restore resolved stub (optional)
    if [ -f /etc/dnsmasq.d/nexa.conf ] || [ -f /etc/systemd/resolved.conf.d/no-stub.conf ]; then
        echo -e "\n  ${YELLOW}dnsmasq wildcard DNS config detected.${NC}"
        read -p "  Remove dnsmasq wildcard DNS config? (y/N): " rm_dns < /dev/tty
        if [[ "$rm_dns" =~ ^[Yy]$ ]]; then
            echo -n "  Removing dnsmasq config... "
            sudo rm -f /etc/dnsmasq.d/nexa.conf
            sudo rm -f /etc/systemd/resolved.conf.d/no-stub.conf
            # Restart via systemctl when available, else SysV service.
            if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm=)" = "systemd" ]; then
                sudo systemctl restart systemd-resolved dnsmasq 2>/dev/null || true
            else
                sudo service dnsmasq restart 2>/dev/null || sudo service dnsmasq start 2>/dev/null || true
            fi
            echo -e "${GREEN}✓${NC}"
        else
            echo -e "  ${YELLOW}Kept dnsmasq config (dnsmasq still serving wildcard DNS).${NC}"
        fi
    fi

    # 5. Remove NRPT auto-refresh hook from shell rc files (idempotent, marker-based)
    for _rc in ~/.bashrc ~/.zshrc; do
        [ -f "$_rc" ] || continue
        if grep -q "Nova Nexa NRPT hook >>>" "$_rc" 2>/dev/null; then
            echo -n "  Removing NRPT hook from ${_rc/#$HOME/~}...  "
            sed -i '/# >>> Nova Nexa NRPT hook >>>/,/# <<< Nova Nexa NRPT hook <<</d' "$_rc"
            echo -e "${GREEN}✓${NC}"
        fi
    done

    echo -e "\n  ${GREEN}✓ Nova Nexa has been uninstalled.${NC}"
    echo -e "  Goodbye! To reinstall, download the zip from GitHub (see README), unzip, and run bash install.sh."

    # Windows-side cleanup (manual — WSL cannot touch Windows admin)
    echo -e "\n  ${YELLOW}Windows cleanup (run in PowerShell as Administrator):${NC}"
    echo -e "    Unregister-ScheduledTask -TaskName 'Nexa WSL DNS NRPT Sync' -Confirm:\$false"
    echo -e "    Unregister-ScheduledTask -TaskName 'WSL-Hosts-Sync' -Confirm:\$false"
    echo -e "    Get-DnsClientNrptRule | Where-Object {\$_.Namespace -like '*.test'} |"
    echo -e "        Remove-DnsClientNrptRule -Force"
    echo -e "    Remove-Item -Recurse -Force \"\$env:ProgramData\\\\nexa-dns\""
    echo -e "  (Closing session...)\n"

    # Exit the main loop in main.sh by exiting with a special code or just exiting
    exit 0
}

#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "11/11: Installing dnsmasq (Wildcard Local DNS)"

# Detect init system: WSL images with systemd can use systemctl; older or
# minimal WSL setups only have SysV `service`. Both paths are supported.
if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm=)" = "systemd" ]; then
    HAS_SYSTEMD=true
else
    HAS_SYSTEMD=false
fi

# ── 0. Verify WSL networking mode ─────────────────────────────────────────
# Wildcard DNS (dnsmasq + NRPT) requires WSL2 NAT networking mode (the
# default). In mirrored mode there is no separate WSL IP, so the NRPT rules
# have nothing to point at. wslinfo (WSL 2.x) reports the mode directly;
# fall back to the resolv.conf heuristic when it is not available.
NEXA_NET_MODE=""
if command -v wslinfo >/dev/null 2>&1; then
    NEXA_NET_MODE=$(wslinfo --networking-mode 2>/dev/null)
fi
if [ -z "$NEXA_NET_MODE" ]; then
    if grep -q "nameserver 10.255.255.254" /etc/resolv.conf 2>/dev/null; then
        NEXA_NET_MODE="nat"
    else
        NEXA_NET_MODE="unknown"
    fi
fi

if [ "$NEXA_NET_MODE" = "mirrored" ]; then
    echo -e "${YELLOW}⚠ WSL is running in MIRRORED networking mode.${NC}"
    echo -e "  Wildcard DNS (*.dev.test from Windows) requires NAT mode (the default)."
    echo -e "  dnsmasq will still be installed — nothing breaks — but subdomains"
    echo -e "  will not resolve from Windows until you switch to NAT mode:"
    echo ""
    echo -e "  ${CYAN}How to switch to NAT mode:${NC}"
    echo -e "    1. In Windows, open this file in Notepad: ${CYAN}%UserProfile%\\\\.wslconfig${NC}"
    echo -e "    2. Delete the line: ${CYAN}networkingMode=mirrored${NC}"
    echo -e "       (if the file does not exist, you are already on NAT mode)"
    echo -e "    3. In PowerShell, run: ${CYAN}wsl --shutdown${NC}"
    echo -e "    4. Reopen your WSL terminal (this installer is safe to re-run)"
    echo -e "    5. Verify: ${CYAN}cat /etc/resolv.conf${NC} → nameserver 10.255.255.254"
    echo -e "    6. On the Windows side, run install-nrpt-autorun.ps1 as Administrator"
    echo -e "       (skip if already installed)"
    echo ""
elif [ "$NEXA_NET_MODE" = "unknown" ]; then
    echo -e "${YELLOW}⚠ Could not verify WSL networking mode (wslinfo unavailable / custom resolv.conf).${NC}"
    echo -e "  Wildcard DNS requires NAT mode (the default). If subdomains do not"
    echo -e "  resolve from Windows later, open %UserProfile%\\\\.wslconfig in Notepad,"
    echo -e "  remove any networkingMode=mirrored line, then run: wsl --shutdown"
    echo ""
fi

echo -e "${GREEN}Installing dnsmasq...${NC}"
sudo apt install -y dnsmasq

# ── 1. Write wildcard config ─────────────────────────────────────────────
# CRITICAL: use `except-interface=lo` + `bind-dynamic` ONLY.
# Do NOT use listen-address=0.0.0.0, do NOT use interface=lo, do NOT use
# listen-address=127.0.0.1 — all of them will clash with the WSL DNS forwarder
# at 10.255.255.254:53 (loopback alias), causing "Address already in use".
echo -e "${GREEN}Writing wildcard DNS config...${NC}"
sudo tee /etc/dnsmasq.d/nexa.conf > /dev/null << 'EOF'
# Nova Nexa wildcard local-dev domains (mirror of ~/projects/* categories).
# Every subdomain resolves to localhost, which Windows reaches via WSL2
# localhost forwarding after the NRPT rules send queries here.
address=/dev.test/127.0.0.1
address=/staging.test/127.0.0.1
address=/study.test/127.0.0.1

# Bind to all interfaces EXCEPT loopback: WSL's own DNS forwarder occupies
# the loopback alias 10.255.255.254:53 and binding lo would clash with it.
# bind-dynamic lets dnsmasq follow eth0's changing IP across reboots.
except-interface=lo
bind-dynamic
EOF

# Remove legacy manual config if present (from the myapp setup session) so
# there are no duplicates — duplicate address= lines are harmless, but cleaner.
if [ -f /etc/dnsmasq.d/dev-test.conf ]; then
    sudo rm /etc/dnsmasq.d/dev-test.conf
    echo -e "${YELLOW}Removed legacy /etc/dnsmasq.d/dev-test.conf${NC}"
fi

# ── 2. Disable systemd-resolved stub listener ────────────────────────────
# The 127.0.0.53:53 stub is not needed inside WSL (resolv.conf already points
# to WSL's own 10.255.255.254). Disabled as a safety measure — and it frees
# port 53 on loopback so nothing competes with dnsmasq elsewhere.
echo -e "${GREEN}Disabling systemd-resolved stub listener...${NC}"
sudo mkdir -p /etc/systemd/resolved.conf.d
printf '[Resolve]\nDNSStubListener=no\n' | sudo tee /etc/systemd/resolved.conf.d/no-stub.conf > /dev/null
if [ "$HAS_SYSTEMD" = true ]; then
    sudo systemctl restart systemd-resolved 2>/dev/null || true
fi

# ── 3. Start & enable dnsmasq ────────────────────────────────────────────
if [ "$HAS_SYSTEMD" = true ]; then
    sudo systemctl enable dnsmasq
    sudo systemctl restart dnsmasq
else
    # SysV path: ensure it starts now; /etc/init.d/dnsmasq handles autostart.
    sudo service dnsmasq start 2>/dev/null || sudo service dnsmasq restart
fi

# ── 4. Verify ────────────────────────────────────────────────────────────
if [ "$HAS_SYSTEMD" = true ]; then
    RUNNING=$(systemctl is-active --quiet dnsmasq && echo yes || echo no)
else
    # `service status` exit codes are unreliable across distros — check the process.
    pgrep -x dnsmasq >/dev/null 2>&1 && RUNNING=yes || RUNNING=no
fi

if [ "$RUNNING" = yes ]; then
    echo -e "${GREEN}✓ dnsmasq is running.${NC}"
    echo -e "${GREEN}Port 53 listeners:${NC}"
    ss -ulpn 2>/dev/null | grep ':53 ' || true
else
    echo -e "${RED}✗ dnsmasq failed to start. Check: journalctl -u dnsmasq -n 20 (or /var/log/syslog)${NC}"
    echo -e "${YELLOW}   Common cause: an old config using listen-address/interface=lo (check /etc/dnsmasq.d/*.conf).${NC}"
fi

echo -e "${BLUE}Note: Windows side needs NRPT rules — see windows/install-nrpt-autorun.ps1${NC}"
echo -e "${GREEN}dnsmasq installation complete!${NC}"

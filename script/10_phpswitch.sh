#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "10/11: Installing phpswitch Utility"

# phpswitch is a THIN SHIM: the real logic lives in /opt/nexa (commands/php.sh)
# and therefore updates automatically with Nova Nexa. The shim only sources it,
# so there is exactly one copy of the switching logic.
PHP_SWITCH_PATH="/usr/local/bin/phpswitch"
FORCE=false
[ "$1" = "--force" ] && FORCE=true

if [ -f "$PHP_SWITCH_PATH" ] && [ "$FORCE" = false ]; then
    if grep -q "nexa-shim" "$PHP_SWITCH_PATH" 2>/dev/null; then
        echo -e "${GREEN}phpswitch shim already installed (auto-updates with Nova Nexa).${NC}"
    else
        echo -e "${YELLOW}Old standalone phpswitch found at $PHP_SWITCH_PATH.${NC}"
        echo -e "Replacing it with the nexa shim means it always matches the installed version."
        read -p "Replace? (y/n): " overwrite_switch < /dev/tty
        if [[ ! "$overwrite_switch" =~ ^[Yy]$ ]]; then
            echo -e "${GREEN}Skipping phpswitch installation.${NC}"
            exit 0
        fi
    fi
fi

echo -e "${GREEN}Writing phpswitch shim to $PHP_SWITCH_PATH...${NC}"

sudo bash -c "cat > $PHP_SWITCH_PATH" << 'EOF'
#!/bin/bash
# nexa-shim: real logic lives in /opt/nexa (auto-updates with Nova Nexa).
BASE="/opt/nexa"
[ -f "$BASE/utils/utils.sh" ] || {
    echo -e "\033[0;31m✗ Nova Nexa not found at $BASE. Reinstall: bash install.sh\033[0m"
    exit 1
}
source "$BASE/utils/utils.sh"
source "$BASE/commands/php.sh"
run_php switch "$@"
EOF

sudo chmod +x "$PHP_SWITCH_PATH"
echo -e "${GREEN}phpswitch installation complete!${NC}"
echo -e "${GREEN}Use 'phpswitch <version>' (or bare 'phpswitch' for the picker) from any shell.${NC}"

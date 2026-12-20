#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "10/11: Installing phpswitch Utility"

PHP_SWITCH_PATH="/usr/local/bin/phpswitch"
DO_INSTALL=true

if [ -f "$PHP_SWITCH_PATH" ]; then
    echo -e "${YELLOW}phpswitch utility already exists at $PHP_SWITCH_PATH.${NC}"
    read -p "Do you want to overwrite it? (y/n): " overwrite_switch < /dev/tty
    if [[ ! "$overwrite_switch" =~ ^[Yy]$ ]]; then
        echo -e "${GREEN}Skipping phpswitch installation.${NC}"
        DO_INSTALL=false
    fi
fi

if [ "$DO_INSTALL" = true ]; then
    echo -e "${GREEN}Creating/Updating phpswitch script in $PHP_SWITCH_PATH...${NC}"

    sudo bash -c "cat > $PHP_SWITCH_PATH" << 'EOF'
#!/bin/bash
# phpswitch — switch the active PHP CLI version (installed versions are
# discovered dynamically, so newly installed PHP versions just work).

VERSIONS=$(ls /usr/bin/php[0-9]* 2>/dev/null | sed -E 's|.*/php||' \
    | grep -E '^[0-9]+\.[0-9]+$' | sort -uV)

if [ -z "$VERSIONS" ]; then
    echo "No PHP versions found in /usr/bin."
    exit 1
fi

if [ -z "$1" ]; then
    # Interactive version picker when fzf is available; else usage text.
    if command -v fzf >/dev/null 2>&1 && { [ -t 0 ] || (exec 9</dev/tty) 2>/dev/null; }; then
        CURRENT=$(php -v 2>/dev/null | head -n 1 | grep -oE '[0-9]+\.[0-9]+' | head -n 1)
        VERSION=$(echo "$VERSIONS" | fzf \
            --prompt="PHP version (current: ${CURRENT:-unknown}): " \
            --height=~30% --layout=reverse --border --info=hidden) || exit 130
        [ -z "$VERSION" ] && exit 130
    else
        echo "Usage: phpswitch <version>"
        echo "Available: $(echo $VERSIONS)"
        echo ""
        echo "Current version:"
        php --version | head -n 1
        exit 1
    fi
else
    VERSION=$1
fi

if ! echo "$VERSIONS" | grep -qx "$VERSION"; then
    echo "Invalid version '$VERSION'. Available: $(echo $VERSIONS)"
    exit 1
fi

if [ ! -x "/usr/bin/php$VERSION" ]; then
    echo "PHP $VERSION binary not found at /usr/bin/php$VERSION"
    exit 1
fi

echo "Switching to PHP $VERSION..."
sudo update-alternatives --set php /usr/bin/php$VERSION 2>/dev/null \
    || sudo ln -sfn /usr/bin/php$VERSION /usr/bin/php
[ -x "/usr/bin/phar$VERSION" ] && sudo update-alternatives --set phar /usr/bin/phar$VERSION 2>/dev/null
[ -x "/usr/bin/phar.phar$VERSION" ] && sudo update-alternatives --set phar.phar /usr/bin/phar.phar$VERSION 2>/dev/null

echo ""
echo "Switched to:"
php --version | head -n 1
EOF

    sudo chmod +x $PHP_SWITCH_PATH
    echo -e "${GREEN}phpswitch utility installation complete!${NC}"
    echo -e "${GREEN}You can now use 'phpswitch <version>' to switch between PHP versions.${NC}"
fi

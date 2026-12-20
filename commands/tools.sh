run_tools() {
    # ══════════════════════════════════════════════════════════════
    #  tools — Versions dashboard & tool management
    #
    #  Usage:
    #    tools                        (dashboard + actions)
    #    composer [version]           manage the Composer version
    # ══════════════════════════════════════════════════════════════

    _tools_svc() { pgrep -x "$1" >/dev/null 2>&1; }

    _tools_status() {
        if _tools_svc "$1"; then printf "${GREEN}● running${NC}"; else printf "${RED}● stopped${NC}"; fi
    }

    _tools_kv() {
        local label="$1" value="$2" status="$3"
        printf "  %-14s : %-24s" "$label" "${value:--}"
        [ -n "$status" ] && printf " %b" "$status"
        printf "\n"
    }

    _php_versions_inline() {
        ls /usr/bin/php[0-9]* 2>/dev/null \
            | sed -E 's|.*/php([0-9]+\.[0-9]+)$|\1|' \
            | grep -E '^[0-9]+\.[0-9]+$' | sort -uV | tr '\n' ' '
    }

    _tools_dashboard() {
        nexa_header "NOVA NEXA - TOOLS & VERSIONS"

        echo -e "\n${YELLOW}PHP & runtimes${NC}"
        local _php_active _php_all
        _php_active=$(php -r 'echo PHP_VERSION;' 2>/dev/null)
        _php_all=$(_php_versions_inline)
        _tools_kv "PHP (active)" "${_php_active:-not installed}" ""
        [ -n "$_php_all" ] && _tools_kv "PHP installed" "$_php_all" ""
        _tools_kv "Python" "$(python3 --version 2>/dev/null | awk '{print $2}')" ""
        _tools_kv "Node" "$(node -v 2>/dev/null | tr -d v)" ""
        _tools_kv "npm" "$(npm -v 2>/dev/null)" ""

        echo -e "\n${YELLOW}Web stack & services${NC}"
        _tools_kv "nginx" "$(nginx -v 2>&1 | cut -d'/' -f2)" "$(_tools_status nginx)"
        _tools_kv "MySQL" "$(mysql --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)" "$(_tools_status mysqld)"
        _tools_kv "dnsmasq" "$(dnsmasq --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+' | head -1)" "$(_tools_status dnsmasq)"
        _tools_kv "Redis" "$(redis-server --version 2>/dev/null | grep -oE 'v=[0-9.]+' | cut -d= -f2)" "$(_tools_status redis-server)"
        _tools_kv "Docker" "$(docker --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)" ""

        echo -e "\n${YELLOW}CLI tools${NC}"
        _tools_kv "Composer" "$(composer --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)" ""
        _tools_kv "mkcert" "$(mkcert -version 2>/dev/null)" ""
        _tools_kv "git" "$(git --version 2>/dev/null | awk '{print $3}')" ""
        echo ""
    }

    _tools_dashboard

    local sel=""
    if ! sel=$(nexa_pick "Tools: " \
            "Refresh" \
            "Manage PHP (versions / extensions)" \
            "Manage Composer version" \
            "Back / Cancel"); then
        return 0
    fi

    case $sel in
        Refresh)   run_tools ;;
        Manage\ PHP*) run_php ;;
        Manage\ Composer*) run_composer ;;
        *) ;;
    esac
}

run_composer() {
    # ── Composer version management ─────────────────────────────
    # Installs/updates the global Composer phar. Uses 'composer
    # self-update' when Composer is already present, otherwise fetches
    # the phar straight from getcomposer.org.
    local target="${1:-}"

    nexa_header "NOVA NEXA - COMPOSER VERSION"

    local current
    current=$(composer --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    echo -e "\n  Current Composer : ${GREEN}${current:-not installed}${NC}"
    echo -e "  PHP for Composer : ${GREEN}$(php -r 'echo PHP_VERSION;' 2>/dev/null || echo 'not installed')${NC}"

    if ! command -v php >/dev/null 2>&1; then
        echo -e "\n  ${RED}✗ PHP is required to run Composer. Install PHP first (php install).${NC}"
        return 1
    fi

    local latest="" lts=""
    local _versions_json
    _versions_json=$(curl -sSL --max-time 10 https://getcomposer.org/versions 2>/dev/null)
    latest=$(echo "$_versions_json" | grep -o '"version": *"[^"]*"' | head -1 | cut -d'"' -f4)
    # LTS entry: the version line just above a "lts": true line
    lts=$(echo "$_versions_json" | awk '
        /"version":/ { v=$2; gsub(/[",]/, "", v) }
        /"lts": *true/ { print v; exit }')

    if [ -z "$target" ]; then
        local _opts=("Latest stable${latest:+ ($latest)}")
        [ -n "$lts" ] && _opts+=("LTS${lts:+ ($lts)}")
        _opts+=("Preview / RC" "Custom version (type it)" "Back / Cancel")

        local sel=""
        if ! sel=$(nexa_pick "Composer version: " "${_opts[@]}"); then
            return 0
        fi
        case $sel in
            "Latest stable"*) target="stable" ;;
            "LTS"*)           target="$lts" ;;
            "Preview"*)       target="preview" ;;
            "Custom"*)        read -p "  Composer version (e.g. 2.2.24): " target
                              [ -z "$target" ] && { echo "  Cancelled."; return 0; } ;;
            *)                return 0 ;;
        esac
    fi

    # Download URL fallback (also used when Composer is absent)
    _composer_download() {
        local ver="$1" url
        case $ver in
            stable)  url="https://getcomposer.org/download/latest-stable/composer.phar" ;;
            preview) url="https://getcomposer.org/download/latest-preview/composer.phar" ;;
            *)       url="https://getcomposer.org/download/${ver}/composer.phar" ;;
        esac
        echo -e "  ${BLUE}Downloading ${ver} from getcomposer.org...${NC}"
        sudo curl -sSL "$url" -o /usr/local/bin/composer && sudo chmod +x /usr/local/bin/composer
    }

    echo ""
    if command -v composer >/dev/null 2>&1; then
        case $target in
            stable)  sudo composer self-update --stable ;;
            preview) sudo composer self-update --preview ;;
            *)       sudo composer self-update "$target" ;;
        esac || _composer_download "$target"
    else
        _composer_download "$target"
    fi

    if [ $? -ne 0 ]; then
        echo -e "  ${RED}✗ Composer update failed.${NC}"
        return 1
    fi

    echo -e "\n  ${GREEN}✓ Composer is now:${NC} $(composer --version 2>/dev/null | head -1)"
}

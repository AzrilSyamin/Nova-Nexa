run_php() {
    # ══════════════════════════════════════════════════════════════
    #  php — Manage PHP versions & extensions
    #
    #  Usage:
    #    php                              (TUI: pick an action)
    #    php list                         list installed versions
    #    php install [version]            install a version (+ std extensions)
    #    php remove  [version]            remove a version
    #    php switch  [version]            set the active CLI version
    #    php ext     <version> [ext]      list / install extensions
    #
    #  Versions come from the packages.sury.org repo configured by the
    #  installer (script/03_php.sh), so any version it publishes works.
    # ══════════════════════════════════════════════════════════════

    # Standard extension set installed for every PHP version (mirrors
    # script/03_php.sh so a version installed later is never half-equipped).
    local PHP_STD_EXTENSIONS="fpm cli common mysql pgsql sqlite3 curl gd mbstring xml zip bcmath intl readline opcache redis imagick"

    local CERTS_DIR="$HOME/.local/share/mkcert"

    if [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
        nexa_header "NOVA NEXA - PHP MANAGER"
        echo -e "\nUsage: ${MAGENTA}php${NC} [action] [version] [extension]\n"
        echo -e "${YELLOW}Actions:${NC}"
        printf "  ${GREEN}%-32s${NC} %-36s\n" "php" "Interactive picker"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php list" "List installed versions (active/FPM state)"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php install" "Pick and install a new version"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php install 8.5" "Install a specific version"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php remove 8.1" "Remove a version"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php switch 8.3" "Switch active CLI version"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php ext 8.3" "List extensions of a version"
        printf "  ${CYAN}%-32s${NC} %-36s\n" "php ext 8.3 redis" "Install an extension"
        echo -e "\n  ${YELLOW}Same as phpswitch:${NC} ${GREEN}phpswitch 8.3${NC} from any shell prompt."
        echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}\n"
        return 0
    fi

    # ── Helpers ──────────────────────────────────────────────────
    _php_installed_versions() {
        # X.Y from /usr/bin/phpX.Y (the alternatives symlink /usr/bin/php
        # has no digits, so it is naturally excluded), sorted version-wise.
        ls /usr/bin/php[0-9]* 2>/dev/null \
            | sed -E 's|.*/php([0-9]+\.[0-9]+)$|\1|' \
            | grep -E '^[0-9]+\.[0-9]+$' | sort -uV
    }

    _php_active_version() {
        php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null
    }

    _php_available_versions() {
        # Versions apt can install from the configured repos (sury.org).
        apt-cache pkgnames php 2>/dev/null \
            | grep -E '^php[0-9]+\.[0-9]+$' \
            | sed 's/^php//' | sort -uV
    }

    _php_show_versions() {
        local active installed
        active=$(_php_active_version)
        installed=$(_php_installed_versions)

        if [ -z "$installed" ]; then
            echo -e "  ${YELLOW}No PHP versions found in /usr/bin. Run the installer first.${NC}"
            return 1
        fi

        echo -e "\n  ${YELLOW}Installed PHP versions:${NC}\n"
        printf "  %-3s %-8s %-10s %s\n" "" "VERSION" "FPM" "EXTENSIONS"
        local v
        for v in $installed; do
            local mark=" "
            [ "$v" = "$active" ] && mark="${GREEN}*${NC}"
            local fpm="${RED}stopped${NC}"
            [ -S "/var/run/php/php${v}-fpm.sock" ] && fpm="${GREEN}running${NC}"
            local n_ext
            n_ext=$(/usr/bin/php"$v" -m 2>/dev/null | grep -c .)
            printf "  %b %-8s %-19b %s modules\n" "$mark" "$v" "$fpm" "${n_ext:-?}"
        done
        echo -e "\n  ${GREEN}*${NC} = active (php -v). Switch with: ${GREEN}php switch <version>${NC}"
        echo ""
    }

    _php_install() {
        local ver="$1"
        if [ -z "$ver" ]; then
            local avail
            avail=$(_php_available_versions)
            if [ -n "$avail" ]; then
                if ! ver=$(nexa_pick "PHP version to install: " $avail); then
                    echo "  Cancelled."
                    return 0
                fi
            else
                read -p "  PHP version (e.g. 8.5): " ver
            fi
        fi
        [[ "$ver" =~ ^[0-9]+\.[0-9]+$ ]] || { echo -e "  ${RED}✗ Invalid version '$ver' (expected X.Y)${NC}"; return 1; }

        if [ -x "/usr/bin/php$ver" ]; then
            echo -e "  ${YELLOW}PHP $ver is already installed.${NC}"
            read -p "  Reinstall/repair it? (y/N): " _re
            [[ ! "$_re" =~ ^[Yy]$ ]] && return 0
        fi

        # The sury.org repo provides the packages; check it is configured.
        if [ ! -f /etc/apt/sources.list.d/php.sources ] && [ ! -f /etc/apt/sources.list.d/php.list ]; then
            echo -e "  ${RED}✗ PHP repository (packages.sury.org) not configured.${NC}"
            echo -e "  Run the installer first: ${GREEN}bash install.sh${NC} (or script/03_php.sh)"
            return 1
        fi

        local PKGS="php$ver" ext
        for ext in $PHP_STD_EXTENSIONS; do
            PKGS="$PKGS php$ver-$ext"
        done

        echo -e "\n  ${BLUE}Installing PHP $ver + standard extensions...${NC}"
        echo -e "  ${YELLOW}(this may take a while)${NC}\n"
        sudo apt update && sudo apt install -y $PKGS
        if [ $? -ne 0 ]; then
            echo -e "  ${RED}✗ Installation failed. Does PHP $ver exist in the repository?${NC}"
            return 1
        fi

        sudo service php"$ver"-fpm start 2>/dev/null
        echo -e "\n  ${GREEN}✓ PHP $ver installed.${NC}"
        echo -e "  Switch with: ${GREEN}php switch $ver${NC}  (or ${GREEN}phpswitch $ver${NC})"
    }

    _php_remove() {
        local ver="$1"
        if [ -z "$ver" ]; then
            local installed
            installed=$(_php_installed_versions)
            [ -z "$installed" ] && { echo "  No PHP versions installed."; return 0; }
            if ! ver=$(nexa_pick "PHP version to remove: " $installed); then
                echo "  Cancelled."
                return 0
            fi
        fi
        [ -x "/usr/bin/php$ver" ] || { echo -e "  ${RED}✗ PHP $ver is not installed.${NC}"; return 1; }
        [ "$ver" = "$(_php_active_version)" ] && {
            echo -e "  ${RED}✗ PHP $ver is the active version. Switch to another first:${NC}"
            echo -e "    ${GREEN}php switch <other-version>${NC}"
            return 1
        }

        echo -e "  ${YELLOW}This removes PHP $ver and all its extensions.${NC}"
        read -p "  Continue? (y/N): " _c
        [[ ! "$_c" =~ ^[Yy]$ ]] && { echo "  Cancelled."; return 0; }

        sudo apt remove -y "php$ver" "php$ver-*" && sudo apt autoremove -y
        echo -e "  ${GREEN}✓ PHP $ver removed.${NC}"
    }

    _php_switch() {
        local ver="$1"
        if [ -z "$ver" ]; then
            local installed
            installed=$(_php_installed_versions)
            if ! ver=$(nexa_pick "Switch active PHP to: " $installed); then
                echo "  Cancelled."
                return 0
            fi
        fi
        [ -x "/usr/bin/php$ver" ] || { echo -e "  ${RED}✗ PHP $ver is not installed.${NC}"; return 1; }

        echo -e "  Switching to PHP $ver..."
        sudo update-alternatives --set php "/usr/bin/php$ver" 2>/dev/null \
            || sudo ln -sfn "/usr/bin/php$ver" /usr/bin/php
        [ -x "/usr/bin/phar$ver" ] && sudo update-alternatives --set phar "/usr/bin/phar$ver" 2>/dev/null
        [ -x "/usr/bin/phar.phar$ver" ] && sudo update-alternatives --set phar.phar "/usr/bin/phar.phar$ver" 2>/dev/null

        echo -e "  ${GREEN}✓ Active PHP:${NC}"
        php --version | head -n 1
    }

    _php_ext() {
        local ver="$1" wanted="$2"
        if [ -z "$ver" ]; then
            ver=$(_php_active_version)
        fi
        [ -x "/usr/bin/php$ver" ] || { echo -e "  ${RED}✗ PHP $ver is not installed.${NC}"; return 1; }

        if [ -n "$wanted" ]; then
            echo -e "  Installing extension ${GREEN}php$ver-$wanted${NC}..."
            sudo apt install -y "php$ver-$wanted" || return 1
            if [ -S "/var/run/php/php${ver}-fpm.sock" ]; then
                sudo service php"$ver"-fpm restart 2>/dev/null
            fi
            echo -e "  ${GREEN}✓ php$ver-$wanted installed.${NC}"
            return 0
        fi

        echo -e "\n  ${YELLOW}Loaded modules (PHP $ver):${NC}"
        /usr/bin/php"$ver" -m 2>/dev/null | grep -v '^\[' | grep -v '^$' | tr '\n' ' '
        echo ""

        local pkg ext missing=()
        for ext in $PHP_STD_EXTENSIONS; do
            pkg="php$ver-$ext"
            dpkg -s "$pkg" >/dev/null 2>&1 || missing+=("$ext")
        done
        if [ ${#missing[@]} -gt 0 ]; then
            echo -e "\n  ${YELLOW}Standard extensions not installed for PHP $ver:${NC} ${missing[*]}"
        else
            echo -e "\n  ${GREEN}✓ All standard extensions installed.${NC}"
        fi

        local _pick
        if _pick=$(nexa_pick "Install an extension: " "Back" "${missing[@]}"); then
            case $_pick in
                Back) return 0 ;;
                *) _php_ext "$ver" "$_pick" ;;
            esac
        fi
    }

    # ── Dispatch ────────────────────────────────────────────────
    local action="$1"
    shift 2>/dev/null

    case $action in
        list)    _php_show_versions ;;
        install) _php_install "$@" ;;
        remove)  _php_remove "$@" ;;
        switch)  _php_switch "$@" ;;
        ext)     _php_ext "$@" ;;
        "")
            # TUI: one action per screen
            local sel=""
            if ! sel=$(nexa_pick "PHP manager: " \
                    "List versions" \
                    "Install version" \
                    "Remove version" \
                    "Switch active version" \
                    "Manage extensions" \
                    "Back / Cancel"); then
                return 0
            fi
            case $sel in
                List*)    _php_show_versions ;;
                Install*) _php_install ;;
                Remove*)  _php_remove ;;
                Switch*)  _php_switch ;;
                Manage*)  _php_ext ;;
                *)        ;;
            esac
            ;;
        *)
            echo -e "  ${RED}Unknown php action: '$action'${NC}"
            echo "  Use: php --help"
            return 1
            ;;
    esac
}

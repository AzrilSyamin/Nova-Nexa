run_update() {
    local INSTALL_DIR="/opt/nexa"
    # Source repo/branch come from ~/.config/nexa/config.sh (set by the
    # installer, editable there or via settings → Config). Defaults keep old
    # behaviour: upstream main.
    local REPO="${NEXA_REPO:-azrilsyamin/nova-nexa}"
    local BRANCH="${NEXA_BRANCH:-main}"
    # Values that look like version tags (v1.0.0, v2.1.3-rc1) live under
    # refs/tags, everything else is treated as a branch (refs/heads).
    # Branch names containing "/" are URL-encoded for the GitHub endpoint.
    if [[ "$BRANCH" =~ ^v[0-9] ]]; then
        local ZIP_URL="https://github.com/${REPO}/archive/refs/tags/${BRANCH}.zip"
    else
        local _branch_enc="${BRANCH//\//%2F}"
        local ZIP_URL="https://github.com/${REPO}/archive/refs/heads/${_branch_enc}.zip"
    fi
    local TAGS_API="https://api.github.com/repos/${REPO}/tags"

    # Stage (refresh) the Windows first-setup scripts from the installed
    # copy in $INSTALL_DIR/windows. Idempotent — called early so a plain
    # 'Update' self-heals first-setup even when already on the latest
    # version (machines that installed before the staging feature existed
    # were never refreshed, because the version number did not change and
    # the old flow returned early), and again after a successful replace
    # so the NEW scripts are staged.
    _stage_first_setup() {
        local _sync_dir="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
        local _first_setup="${_sync_dir}/first-setup"
        if [ ! -d "$INSTALL_DIR/windows" ]; then
            echo -e "  ${YELLOW}⚠ ${INSTALL_DIR}/windows not found — skipping Windows script staging.${NC}"
            return 0
        fi
        if ! mkdir -p "$_first_setup" 2>/dev/null; then
            echo -e "  ${YELLOW}⚠ Could not create ${_first_setup} (Windows drive not accessible?) — skipping Windows script staging.${NC}"
            return 0
        fi
        cp "$INSTALL_DIR/windows"/*.ps1 "$_first_setup/" 2>/dev/null
        if [ -f "$_first_setup/install-nrpt-autorun.ps1" ]; then
            local _win_drive
            _win_drive=$(echo "$_sync_dir" | cut -d/ -f3 | tr '[:lower:]' '[:upper:]')
            echo -e "  ${GREEN}✓ Windows scripts staged in ${_first_setup}${NC}"
            echo -e "  ${YELLOW}Run/re-run as Administrator if needed:${NC}"
            echo -e "  ${GREEN}powershell -ExecutionPolicy Bypass -File ${_win_drive}:\\\\wsl-hosts-sync\\\\first-setup\\\\install-nrpt-autorun.ps1${NC}"
        else
            echo -e "  ${RED}✗ Windows scripts could NOT be staged to ${_first_setup}.${NC}"
            echo -e "  ${YELLOW}Copy ${INSTALL_DIR}/windows/*.ps1 there manually.${NC}"
        fi
    }

    nexa_header "NOVA NEXA - UPDATE"
    echo -e "\n  Current version : ${YELLOW}${NEXA_VERSION:-unknown}${NC}"
    echo -e "  Update source   : ${GREEN}${REPO} @ ${BRANCH}${NC}"

    # Self-heal first-setup from the currently installed copy, regardless
    # of internet/version/update outcome below.
    _stage_first_setup

    # 1. Check internet first
    echo -e "  Checking internet connection..."
    check_internet || return 1

    # 2. Fetch latest tag from GitHub Tags API
    echo -e "  Checking for updates..."
    local latest_version
    latest_version=$(curl -sSL "$TAGS_API" \
        | grep -o '"name": *"[^"]*"' | head -1 \
        | sed 's/"name": *"\([^"]*\)"/\1/')

    if [ -z "$latest_version" ]; then
        echo -e "  ${RED}✗ Could not fetch version info from GitHub.${NC}"
        return 1
    fi

    echo -e "  Latest version  : ${GREEN}$latest_version${NC}"

    # 3. Compare versions
    if [ "${NEXA_VERSION:-unknown}" = "$latest_version" ]; then
        echo -e "\n  ${GREEN}✓ You are already on the latest version!${NC}"
        # Self-heal the projects tree when running the new code (e.g. the
        # REPL was restarted after an update migrated nothing yet).
        if declare -F ensure_projects_tree >/dev/null; then
            ensure_projects_tree || true
        fi
        return 0
    fi

    # 4. Ask confirmation
    echo -e "\n  ${YELLOW}A new update is available!${NC}"
    read -p "  Update now? (y/N): " confirm
    [[ ! "$confirm" =~ ^[Yy]$ ]] && { echo "  Update cancelled."; return 0; }

    # 5. Download, clean replace, fix permissions
    echo -e "\n  ${BLUE}Downloading update...${NC}"
    local TEMP_DIR
    TEMP_DIR=$(mktemp -d)

    if ! curl -sSL "$ZIP_URL" -o "$TEMP_DIR/nexa.zip"; then
        echo -e "  ${RED}✗ Download failed. Please try again later.${NC}"
        rm -rf "$TEMP_DIR"
        return 1
    fi

    echo -e "  ${BLUE}Replacing old files...${NC}"
    unzip -q "$TEMP_DIR/nexa.zip" -d "$TEMP_DIR"
    local EXTRACTED_DIR
    EXTRACTED_DIR=$(find "$TEMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -1)

    sudo rm -rf "$INSTALL_DIR"
    sudo mkdir -p "$INSTALL_DIR"
    sudo cp -ra "$EXTRACTED_DIR"/. "$INSTALL_DIR"
    sudo chmod +x "$INSTALL_DIR/main.sh"
    sudo ln -sf "$INSTALL_DIR/main.sh" /usr/local/bin/nexa

    # Stage the NEW Windows first-setup scripts from the freshly replaced
    # install, so the user can re-run install-nrpt-autorun.ps1 as
    # Administrator without downloading anything.
    _stage_first_setup

    # Migrate the projects tree with the freshly installed utils (the
    # currently loaded copy may predate ensure_projects_tree).
    if grep -q "ensure_projects_tree" "$INSTALL_DIR/utils/utils.sh" 2>/dev/null; then
        source "$INSTALL_DIR/utils/utils.sh"
        ensure_projects_tree || true
    fi
    rm -rf "$TEMP_DIR"

    echo -e "\n  ${GREEN}✓ Nova Nexa updated to $latest_version!${NC}"
    echo -e "  ${YELLOW}Please restart Nova Nexa for changes to take effect.${NC}"
    echo -e "  (Type 'exit' then run 'nexa' again)\n"
}

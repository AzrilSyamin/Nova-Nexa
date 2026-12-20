run_update() {
    local INSTALL_DIR="/opt/nexa"
    # Source repo/branch come from ~/.config/nexa/config.sh (set by the
    # installer, editable here or via settings → Update). Defaults keep old
    # behaviour: upstream main.
    local REPO="${NEXA_REPO:-azrilsyamin/nova-nexa}"
    local BRANCH="${NEXA_BRANCH:-main}"
    local CONFIG_FILE="$HOME/.config/nexa/config.sh"

    # GitHub archive URL for a ref: version-looking refs (v1.0.0, v2.1.3-rc1)
    # live under refs/tags, everything else is a branch (refs/heads).
    # Branch names containing "/" are URL-encoded for the GitHub endpoint.
    _ref_zip_url() {
        local _repo="$1" _ref="$2"
        if [[ "$_ref" =~ ^v[0-9] ]]; then
            echo "https://github.com/${_repo}/archive/refs/tags/${_ref}.zip"
        else
            local _enc="${_ref//\//%2F}"
            echo "https://github.com/${_repo}/archive/refs/heads/${_enc}.zip"
        fi
    }

    # Write (or replace) one KEY="value" line in the user config.
    _set_config() {
        local _key="$1" _val="$2"
        if [ ! -f "$CONFIG_FILE" ]; then
            mkdir -p "$(dirname "$CONFIG_FILE")"
            printf '%s="%s"\n' "$_key" "$_val" > "$CONFIG_FILE"
        elif grep -q "^${_key}=" "$CONFIG_FILE"; then
            sed -i "s|^${_key}=.*|${_key}=\"${_val}\"|" "$CONFIG_FILE"
        else
            printf '%s="%s"\n' "$_key" "$_val" >> "$CONFIG_FILE"
        fi
    }

    # Stage (refresh) the Windows first-setup scripts from the installed
    # copy in $INSTALL_DIR/windows. Idempotent — called early so a plain
    # 'Update' self-heals first-setup even when already on the latest
    # version, and again after a successful replace so the NEW scripts are
    # staged.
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

    # Download $1 (repo) @ $2 (ref) and replace the install. Returns non-zero
    # on failure. On success records NEXA_INSTALLED_REF in the config.
    _install_ref() {
        local _repo="$1" _ref="$2"
        local _zip_url
        _zip_url=$(_ref_zip_url "$_repo" "$_ref")

        echo -e "\n  ${BLUE}Downloading ${_repo} @ ${_ref}...${NC}"
        local TEMP_DIR
        TEMP_DIR=$(mktemp -d)

        if ! curl -sSL "$_zip_url" -o "$TEMP_DIR/nexa.zip"; then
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

        # Refresh the phpswitch shim so it always matches the installed nexa
        # (silently migrates old standalone copies to the shim).
        if [ -f "$INSTALL_DIR/script/10_phpswitch.sh" ]; then
            ( cd "$INSTALL_DIR" && sudo bash script/10_phpswitch.sh --force >/dev/null 2>&1 ) || true
        fi

        rm -rf "$TEMP_DIR"

        # Remember what is installed now (shown on the next Update screen).
        _set_config "NEXA_INSTALLED_REF" "${_repo}@${_ref}"

        echo -e "\n  ${GREEN}✓ Nova Nexa updated from ${_repo} @ ${_ref}!${NC}"
        echo -e "  ${YELLOW}Restarting Nova Nexa automatically...${NC}"
        sleep 2
        # Auto-restart: the old loaded copy in memory keeps running otherwise,
        # so the user would not see the update until a manual exit. exec the
        # same entry point (main.sh) so the new version loads immediately.
        if [ -x "$INSTALL_DIR/main.sh" ]; then
            exec "$INSTALL_DIR/main.sh"
        else
            echo -e "  ${RED}✗ Could not restart automatically — exit and run 'nexa' again.${NC}"
        fi
    }

    # ── Info ────────────────────────────────────────────────────────
    nexa_header "NOVA NEXA - UPDATE"
    echo -e "\n  Current version : ${YELLOW}${NEXA_VERSION:-unknown}${NC}"
    echo -e "  Update source   : ${GREEN}${REPO} @ ${BRANCH}${NC}"
    if [ -n "${NEXA_INSTALLED_REF:-}" ]; then
        echo -e "  Installed from  : ${CYAN}${NEXA_INSTALLED_REF}${NC}"
    fi

    # Self-heal first-setup from the currently installed copy, regardless
    # of internet/update outcome below.
    _stage_first_setup

    # ── Internet + latest tag ───────────────────────────────────────
    echo -e "\n  Checking internet connection..."
    check_internet || return 1

    echo -e "  Checking latest release..."
    local TAGS_API="https://api.github.com/repos/${REPO}/tags"
    local latest_version
    latest_version=$(curl -sSL --max-time 15 "$TAGS_API" \
        | grep -o '"name": *"[^"]*"' | head -1 \
        | sed 's/"name": *"\([^"]*\)"/\1/')

    if [ -n "$latest_version" ]; then
        echo -e "  Latest tag      : ${GREEN}$latest_version${NC}"
        if [ "${NEXA_VERSION:-unknown}" = "$latest_version" ]; then
            echo -e "  ${GREEN}✓ Installed version matches the latest tag.${NC}"
        fi
    else
        echo -e "  ${YELLOW}⚠ Could not fetch latest tag (rate limit / offline).${NC}"
    fi

    # ── One screen: pick an action ──────────────────────────────────
    echo ""
    local _opts=(
        "Update from ${BRANCH} (current source)"
    )
    if [ -n "$latest_version" ] && [ "$latest_version" != "$BRANCH" ]; then
        _opts+=("Switch to ${latest_version} (latest tag) & install")
    fi
    _opts+=(
        "Change source (branch / tag) & install"
        "Cancel / go back"
    )

    local sel=""
    if ! sel=$(nexa_pick "Update: " "${_opts[@]}"); then
        echo "  Update cancelled."
        return 0
    fi

    case $sel in
        "Update from "*)
            _install_ref "$REPO" "$BRANCH"
            ;;
        "Switch to "*)
            local _tag="${sel#Switch to }"
            _tag="${_tag%% (latest tag)*}"
            _set_config "NEXA_REPO" "$REPO"
            _set_config "NEXA_BRANCH" "$_tag"
            _install_ref "$REPO" "$_tag"
            ;;
        "Change source"*)
            # fzf picker: fetch branches + tags from GitHub and pick one.
            # Falls back to the text prompts when fzf is unavailable, the
            # fetch fails, or "Custom" is chosen. Installs right after.
            local new_repo="$REPO"
            local new_ref="$BRANCH"
            local _picked=false

            if nexa_fzf_available; then
                local _refs=()
                local _r
                while IFS= read -r _r; do
                    [ -n "$_r" ] && _refs+=("$_r (branch)")
                done < <(curl -sSL --max-time 10 "https://api.github.com/repos/${REPO}/branches" 2>/dev/null \
                    | grep -o '"name": *"[^"]*"' | sed 's/"name": *"\([^"]*\)"/\1/')
                while IFS= read -r _r; do
                    [ -n "$_r" ] && _refs+=("$_r (tag)")
                done < <(curl -sSL --max-time 10 "https://api.github.com/repos/${REPO}/tags" 2>/dev/null \
                    | grep -o '"name": *"[^"]*"' | sed 's/"name": *"\([^"]*\)"/\1/')
                if [ ${#_refs[@]} -gt 0 ]; then
                    _refs+=("Custom — type repo and ref manually")
                    local _sel=""
                    if _sel=$(nexa_pick "Update source (${REPO}): " "${_refs[@]}"); then
                        case "$_sel" in
                            *" (branch)") new_ref="${_sel% (branch)}"; _picked=true ;;
                            *" (tag)")    new_ref="${_sel% (tag)}";    _picked=true ;;
                        esac
                    else
                        echo "  Cancelled."
                        return 0
                    fi
                fi
            fi

            if [ "$_picked" = false ]; then
                read -p "  GitHub repo (owner/name, blank = ${REPO}): " new_repo
                read -p "  Branch or tag (blank = ${BRANCH}): " new_ref
                [ -z "$new_repo" ] && new_repo="$REPO"
                [ -z "$new_ref" ] && new_ref="$BRANCH"
            fi

            _set_config "NEXA_REPO" "$new_repo"
            _set_config "NEXA_BRANCH" "$new_ref"
            _install_ref "$new_repo" "$new_ref"
            ;;
        *)
            echo "  Update cancelled."
            ;;
    esac
}

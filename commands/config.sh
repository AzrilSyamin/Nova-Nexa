run_config() {
    local CONFIG_FILE="$HOME/.config/nexa/config.sh"

    # Load current value
    if [ -f "$CONFIG_FILE" ]; then
        source "$CONFIG_FILE"
    fi
    
    local current_dir="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
    local current_drive=$(echo "$current_dir" | cut -d'/' -f3)
    local current_repo="${NEXA_REPO:-azrilsyamin/nova-nexa}"
    local current_branch="${NEXA_BRANCH:-main}"

    nexa_header "NOVA NEXA - SETTINGS"
    echo -e "\n${YELLOW}Current Settings:${NC}"
    printf "  ${CYAN}%-25s${NC} %s\n" "Hosts Sync Directory:" "$current_dir"
    printf "  ${CYAN}%-25s${NC} %s @ %s\n" "Update source:" "$current_repo" "$current_branch"
    echo ""

    echo -e "${YELLOW}What would you like to change?${NC}"
    local choice=""
    if ! choice=$(nexa_pick "Choose option: " \
            "Change Hosts Sync drive letter" \
            "DNS / NRPT status & setup instructions" \
            "Change update source (repo / branch)" \
            "Cancel / Go back"); then
        echo "  Cancelled."
        return 0
    fi
    echo ""

    case $choice in
        "Change Hosts Sync drive letter")
            echo ""
            echo -e "  Current drive: ${YELLOW}${current_drive}:${NC}"
            read -p "  Enter new Windows drive letter (e.g. D, E): " new_drive
            if [ -z "$new_drive" ]; then
                echo "  Cancelled. No changes made."
                return 0
            fi

            new_drive_lower=$(echo "$new_drive" | tr '[:upper:]' '[:lower:]')
            new_dir="/mnt/${new_drive_lower}/wsl-hosts-sync"

            # Validate: check if the new path exists
            if [ ! -d "$new_dir" ]; then
                echo -e "  ${RED}⚠ Warning: '$new_dir' does not exist.${NC}"
                echo -e "  Make sure you have created 'wsl-hosts-sync' folder on ${new_drive}: in Windows."
                read -p "  Save anyway? (y/N): " force_save
                [[ ! "$force_save" =~ ^[Yy]$ ]] && { echo "  Cancelled."; return 0; }
            fi

            # Update the config file
            if [ -f "$CONFIG_FILE" ]; then
                sed -i "s|NEXA_HOSTS_SYNC_DIR=.*|NEXA_HOSTS_SYNC_DIR=\"$new_dir\"|" "$CONFIG_FILE"
            else
                mkdir -p "$(dirname "$CONFIG_FILE")"
                echo "NEXA_HOSTS_SYNC_DIR=\"$new_dir\"" > "$CONFIG_FILE"
            fi

            # Reload the config in current session
            source "$CONFIG_FILE"
            NEXA_HOSTS_SYNC_DIR="$new_dir"

            echo -e "  ${GREEN}✓ Config updated! Hosts Sync directory is now: $new_dir${NC}"
            echo -e "  ${YELLOW}Changes take effect immediately.${NC}"
            ;;
        "DNS / NRPT status & setup instructions")
            echo -e "\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
            echo -e "${CYAN}  DNS / NRPT Status${NC}"
            echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
            ensure_dnsmasq_config

            local ip
            ip=$(hostname -I 2>/dev/null | awk '{print $1}')
            local last_ip
            last_ip=$(cat "$current_dir/last-wsl-ip" 2>/dev/null)
            printf "  %-14s : %s\n" "WSL IP" "${ip:-unknown}"
            printf "  %-14s : %s\n" "Last NRPT IP" "${last_ip:-never synced}"

            local win_drive
            win_drive=$(echo "$current_drive" | tr '[:lower:]' '[:upper:]')
            echo -e "\n${YELLOW}Windows setup (run once, PowerShell as Administrator):${NC}"
            echo -e "  Scripts are already staged in ${GREEN}${win_drive}:\\\\wsl-hosts-sync\\\\first-setup\\\\${NC} — no download needed."
            echo -e "  1. DNS/NRPT : ${GREEN}powershell -ExecutionPolicy Bypass -File ${win_drive}:\\\\wsl-hosts-sync\\\\first-setup\\\\install-nrpt-autorun.ps1${NC}"
            echo -e "  2. SSL trust: ${GREEN}certutil -addstore -f \"ROOT\" \"${win_drive}:\\\\wsl-hosts-sync\\\\first-setup\\\\rootCA.pem\"${NC}"
            echo ""
            echo -e "${YELLOW}Manual refresh:${NC} ${GREEN}nexa > settings → DNS / NRPT status & refresh${NC}"
            ;;
        "Change update source (repo / branch)")
            echo -e "\n  ${CYAN}Update source controls which repo/branch the updater pulls from.${NC}"
            echo -e "  Current: ${YELLOW}${current_repo} @ ${current_branch}${NC}"
            echo ""

            local new_repo="$current_repo"
            local new_branch="$current_branch"
            local _picked=false

            # fzf picker: fetch branches + tags from GitHub and pick one.
            # Falls back to the text prompts below when fzf is unavailable,
            # the fetch fails, or "Custom" is chosen.
            if nexa_fzf_available; then
                local _refs=()
                local _r
                while IFS= read -r _r; do
                    [ -n "$_r" ] && _refs+=("$_r (branch)")
                done < <(curl -sSL --max-time 10 "https://api.github.com/repos/${current_repo}/branches" 2>/dev/null \
                    | grep -o '"name": *"[^"]*"' | sed 's/"name": *"\([^"]*\)"/\1/')
                while IFS= read -r _r; do
                    [ -n "$_r" ] && _refs+=("$_r (tag)")
                done < <(curl -sSL --max-time 10 "https://api.github.com/repos/${current_repo}/tags" 2>/dev/null \
                    | grep -o '"name": *"[^"]*"' | sed 's/"name": *"\([^"]*\)"/\1/')
                if [ ${#_refs[@]} -gt 0 ]; then
                    _refs+=("Custom — type repo and branch manually")
                    local _sel=""
                    if _sel=$(nexa_pick "Update source (${current_repo}): " "${_refs[@]}"); then
                        case "$_sel" in
                            *" (branch)") new_branch="${_sel% (branch)}"; _picked=true ;;
                            *" (tag)")    new_branch="${_sel% (tag)}";    _picked=true ;;
                        esac
                    else
                        echo "  Cancelled."
                        return 0
                    fi
                fi
            fi

            if [ "$_picked" = false ]; then
                read -p "  GitHub repo (owner/name, or blank to keep): " new_repo
                read -p "  Branch  (or tag,  or blank to keep): " new_branch

                [ -z "$new_repo" ]   && new_repo="$current_repo"
                [ -z "$new_branch" ] && new_branch="$current_branch"
            fi

            # Write or update both keys in the config file.
            if [ ! -f "$CONFIG_FILE" ]; then
                mkdir -p "$(dirname "$CONFIG_FILE")"
                printf 'NEXA_REPO="%s"\nNEXA_BRANCH="%s"\n' "$new_repo" "$new_branch" > "$CONFIG_FILE"
            else
                if grep -q "^NEXA_REPO=" "$CONFIG_FILE"; then
                    sed -i "s|^NEXA_REPO=.*|NEXA_REPO=\"$new_repo\"|" "$CONFIG_FILE"
                else
                    echo "NEXA_REPO=\"$new_repo\"" >> "$CONFIG_FILE"
                fi
                if grep -q "^NEXA_BRANCH=" "$CONFIG_FILE"; then
                    sed -i "s|^NEXA_BRANCH=.*|NEXA_BRANCH=\"$new_branch\"|" "$CONFIG_FILE"
                else
                    echo "NEXA_BRANCH=\"$new_branch\"" >> "$CONFIG_FILE"
                fi
            fi

            source "$CONFIG_FILE"
            echo -e "\n  ${GREEN}✓ Update source is now: ${NEXA_REPO} @ ${NEXA_BRANCH}${NC}"
            echo -e "  ${YELLOW}Takes effect on next settings → Update.${NC}"
            ;;
        *)
            echo "  Cancelled."
            ;;
    esac
}

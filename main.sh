#!/bin/bash

# --- Sudo Fallback for Minimal Environments ---
if ! command -v sudo >/dev/null 2>&1; then
    if [ "$(id -u)" -eq 0 ]; then
        sudo() {
            "$@"
        }
        export -f sudo
    else
        echo -e "\033[0;31mError: 'sudo' is not installed and you are not running as root.\033[0m"
        echo "Please run this script as root or install 'sudo' first."
        exit 1
    fi
fi

# Define the base directory where other scripts live
BASE_DIR="/opt/nexa"
NEXA_VERSION="v2.10.4"

# Import (Source) the functions from other files
source "$BASE_DIR/commands/list.sh"
source "$BASE_DIR/commands/dashboard.sh"
source "$BASE_DIR/commands/new.sh"
source "$BASE_DIR/commands/attach.sh"
source "$BASE_DIR/commands/del.sh"
source "$BASE_DIR/utils/utils.sh"
source "$BASE_DIR/commands/config.sh"
source "$BASE_DIR/commands/update.sh"
source "$BASE_DIR/commands/uninstall.sh"
source "$BASE_DIR/commands/dns.sh"
source "$BASE_DIR/commands/php.sh"
source "$BASE_DIR/commands/tools.sh"

# Load user configuration
NEXA_CONFIG="$HOME/.config/nexa/config.sh"
if [ -f "$NEXA_CONFIG" ]; then
    source "$NEXA_CONFIG"
fi
# Defaults for any setting missing from the config file (e.g. older installs).
NEXA_HOSTS_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
NEXA_REPO="${NEXA_REPO:-azrilsyamin/nova-nexa}"
NEXA_BRANCH="${NEXA_BRANCH:-main}"



# Function to show help menu
nexa_help() {
    echo -e "\n${BLUE}══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}             NOVA NEXA - WSL2 Development Tool             ${NC}"
    echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}"
    echo -e "\nUsage: ${GREEN}<command>${NC} [options]"
    echo -e "Example: ${GREEN}new${NC} myapp --cat=dev --laravel\n"
    
    echo -e "${YELLOW}Available Commands:${NC}"
    printf "  ${GREEN}%-10s${NC} %-40s\n" "new" "Create a new site (PHP/Laravel/JS/Python)"
    printf "  ${YELLOW}%-10s${NC} %-40s\n" "attach" "Attach existing project folder to Nginx + SSL"
    printf "  ${RED}%-10s${NC} %-40s\n" "del" "Remove site configuration and SSL"
    printf "  ${CYAN}%-10s${NC} %-40s\n" "settings" "Settings hub: DNS, Update, Hosts sync, Uninstall"
    printf "  ${CYAN}%-10s${NC} %-40s\n" "dns" "DNS / NRPT status, refresh & setup"
    printf "  ${CYAN}%-10s${NC} %-40s\n" "update" "Check & apply updates (version / branch)"
    printf "  ${MAGENTA}%-10s${NC} %-40s\n" "php" "Manage PHP versions & extensions"
    printf "  ${MAGENTA}%-10s${NC} %-40s\n" "tools" "Versions dashboard & tool management"
    printf "  ${CYAN}%-10s${NC} %-40s\n" "menu" "Command palette (fzf picker, if installed)"
    printf "  ${WHITE}%-10s${NC} %-40s\n" "list" "Refresh the project list (home screen)"
    printf "  ${WHITE}%-10s${NC} %-40s\n" "clear" "Clear screen and redraw the dashboard"
    printf "  ${WHITE}%-10s${NC} %-40s\n" "help" "Show this help menu"
    printf "  ${WHITE}%-10s${NC} %-40s\n" "exit" "Exit Nova Nexa"

    echo -e "\n${YELLOW}Project Categories:${NC}"
    echo -e "  Nova Nexa organizes projects into three categories:"
    echo -e "  - ${GREEN}dev${NC}     : Active development / real projects"
    echo -e "  - ${YELLOW}stag${NC}    : Testing / pre-production"
    echo -e "  - ${BLUE}study${NC}   : Learning, experiments & scratchpads"

    echo -e "\n${CYAN}Tips:${NC}"
    echo -e "  - Run ${GREEN}<command> --help${NC} for detailed options of any command."
    echo -e "  - Example: ${GREEN}new --help${NC} or ${YELLOW}attach --help${NC}"
    echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}\n"
}

# ── Command palette (nexa > menu) ────────────────────────────────────
# Fuzzy-pick a command instead of typing it. Uses fzf when available,
# numbered-list fallback otherwise (see nexa_pick in utils/utils.sh).
run_menu() {
    local sel=""
    if ! sel=$(nexa_pick "Command: " \
            "new — Create a new site" \
            "attach — Attach existing project" \
            "del — Delete a site (site picker)" \
            "settings — DNS, Update, Hosts sync, Uninstall" \
            "php — PHP versions & extensions" \
            "tools — Versions dashboard" \
            "list — Refresh project list" \
            "help — Show help" \
            "exit — Exit Nova Nexa"); then
        return 0
    fi

    case $sel in
        new*)
            read -p "Project name: " _menu_name
            [ -n "$_menu_name" ] && run_newsite "$_menu_name"
            ;;
        attach*)   run_attachsite ;;   # no args: project/category/settings TUI
        del*)      run_delsite ;;
        settings*) run_settings ;;
        php*)      run_php ;;
        tools*)    run_tools ;;
        list*)     NEED_LIST=1 ;;       # redraw handled by main loop
        help*)     nexa_help ;;
        exit*)     echo "Goodbye!"; exit 0 ;;
    esac
}

# ── Settings hub (nexa > settings) ───────────────────────────────────
# System-level commands live one level down so the top-level prompt
# stays focused on project work (new / attach / del). Each concern has
# exactly one entry point: DNS stuff lives in run_dns, update stuff in
# run_update — no duplicated shortcuts. Picks with fzf when available,
# numbered fallback otherwise; Esc/Back returns without wait_user.
run_settings() {
    local sel=""
    if ! sel=$(nexa_pick "Settings: " \
            "DNS / NRPT — status, refresh & setup" \
            "Update — version, branch & source" \
            "PHP & tools — versions, extensions, Composer" \
            "Hosts sync drive letter" \
            "Uninstall Nova Nexa" \
            "Back / Cancel"); then
        return 0
    fi

    case $sel in
        DNS*)       run_dns ;;
        Update*)    run_update ;;
        PHP*)       run_tools ;;
        Hosts*)     run_hosts_sync_dir ;;
        Uninstall*) run_uninstall ;;
        *)          ;;
    esac
}

# Main Loop
# Smart clear: the home screen is only redrawn on demand (list/clear) —
# never automatically. Command output (start instructions after
# new/attach, del summaries, help text) stays on screen until the user
# explicitly refreshes, so nothing vanishes before it is read.
show_dashboard
NEED_LIST=0
while true; do
    if [ "$NEED_LIST" = 1 ]; then
        show_list  # Function from list.sh
    fi
    NEED_LIST=0

    read -e -p "nexa > " input
    _rc=$?
    if [ "$_rc" -ne 0 ]; then
        if [ "$_rc" -gt 128 ]; then
            # Ctrl-C: cancel the current line, keep the session
            echo ""
            continue
        fi
        # Ctrl-D / EOF: leave cleanly instead of looping forever
        echo ""
        break
    fi

    # If input is not empty, save it to session history
    [[ -n "$input" ]] && history -s -- "$input"

    set -- $input
    COMMAND=$1
    shift

    case $COMMAND in
        new)
            # Output (start instructions, URL, etc.) stays on screen — the
            # user reads it and runs 'list'/'clear' when ready for home.
            run_newsite "$@" ;;
        attach)
            run_attachsite "$@" ;;
        del)
            run_delsite "$@" ;;
        list)
            # Explicit refresh of the project list
            NEED_LIST=1 ;;
        clear)
            show_dashboard ;;
        settings)
            # TUI has its own Back/Cancel — no wait_user, so Esc returns
            # straight to the prompt. Output stays visible; use list/clear
            # to bring the home screen back.
            run_settings ;;
        dns)
            # Informational — output stays on screen
            run_dns
            ;;
        update)
            # Informational screen; a successful install execs a restart
            run_update
            ;;
        php)
            run_php "$@"
            ;;
        tools)
            run_tools
            ;;
        composer)
            run_composer "$@"
            ;;
        menu)
            # Commands launched from the palette keep their output on
            # screen (e.g. start instructions after new/attach).
            run_menu ;;
        help | -h | --help)
            nexa_help
            ;;
        exit | quit | q)
            echo "Goodbye!"
            break
            ;;
        "")
            # Handle empty Enter key (do nothing, keep screen as-is)
            ;;
        *)
            # This handles any undefined commands
            echo -e "${RED}Unknown command: '$COMMAND'${NC}"
            nexa_help
            ;;
    esac
done
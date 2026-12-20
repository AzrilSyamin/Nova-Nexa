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

# --- Color Definitions ---
GREEN='\033[0;32m'
BLUE='\033[1;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
WHITE='\033[1;37m'
NC='\033[0m'

# Configuration
INSTALL_DIR="/opt/nexa"
BIN_LINK="/usr/local/bin/nexa"

# Source repository. Override to install from a fork or a different branch:
#   NEXA_REPO=yourname/nova-nexa NEXA_BRANCH=testing bash install.sh
# Official install: download the repo zip (branch/tag/fork), unzip, and
# run this install.sh from the extracted folder — the installer then
# always matches the code being installed (see README).
# The chosen source is recorded in ~/.config/nexa/config.sh so that
# 'nexa > settings → Update' keeps following the same branch.
NEXA_REPO="${NEXA_REPO:-azrilsyamin/nova-nexa}"
NEXA_BRANCH="${NEXA_BRANCH:-main}"
# Version tags (v1.0.0, v2.1.3-rc1) live under refs/tags, everything else
# is treated as a branch (refs/heads). This lets users pin to a tag too:
#   NEXA_BRANCH=v2.10.3 bash install.sh
# Branch names containing "/" (e.g. feature/x) are URL-encoded so the
# GitHub archive endpoint resolves correctly.
if [[ "$NEXA_BRANCH" =~ ^v[0-9] ]]; then
    ZIP_URL="https://github.com/${NEXA_REPO}/archive/refs/tags/${NEXA_BRANCH}.zip"
else
    _branch_enc="${NEXA_BRANCH//\//%2F}"
    ZIP_URL="https://github.com/${NEXA_REPO}/archive/refs/heads/${_branch_enc}.zip"
fi

echo -e "${BLUE}══════════════════════════════════════════${NC}"
echo -e "${BLUE}          NOVA NEXA INSTALLER             ${NC}"
echo -e "${BLUE}══════════════════════════════════════════${NC}"
echo -e "${GREEN}Source : ${NEXA_REPO} @ ${NEXA_BRANCH}${NC}"
[ "$NEXA_BRANCH" != "main" ] && echo -e "${YELLOW}Note   : installing from a non-default branch.${NC}"

# 1. Basic Dependency Check for Installer
#    curl + unzip are REQUIRED (installer downloads and extracts the repo).
#    fzf is OPTIONAL — it powers the interactive pickers (nexa > menu, del,
#    new, phpswitch). Without it every picker falls back to the classic
#    numbered/text prompt, so we install it if missing but never fail the
#    whole installation over it.
echo -e "${GREEN}Checking for installer dependencies...${NC}"
for cmd in curl unzip; do
    if ! command -v $cmd &> /dev/null; then
        echo -e "${YELLOW}'$cmd' is not installed. Installing it now...${NC}"
        sudo apt update && sudo apt install -y $cmd
    fi
done

if ! command -v fzf &> /dev/null; then
    echo -e "${YELLOW}fzf (optional, for interactive pickers) not found — installing...${NC}"
    if sudo apt install -y fzf; then
        echo -e "${GREEN}✓ fzf installed — interactive pickers enabled.${NC}"
    else
        echo -e "${YELLOW}⚠ fzf could not be installed — continuing without it.${NC}"
        echo -e "${YELLOW}  All commands still work with the numbered/text fallback prompts.${NC}"
    fi
fi

# --- Initial Connectivity Check ---
echo -e "${GREEN}Checking internet connection...${NC}"
if ! curl -sSf --max-time 5 "https://github.com" -o /dev/null 2>/dev/null; then
    echo -e "${RED}✗ No internet connection. Please check your network and try again.${NC}"
    exit 1
fi

# 2. Ask for Full Environment Setup (Part A)
echo -e "\n${YELLOW}Do you want to perform a Full Environment Setup?${NC}"
echo -e "This will install PHP (7.4-8.4), MySQL, Nginx, Node.js, mkcert, etc."
# Use /dev/tty so interactive prompts still work when stdin is piped
read -p "Perform full setup? (y/n): " confirm_setup < /dev/tty

if [[ "$confirm_setup" =~ ^[Yy]$ ]]; then
    echo -e "\n${BLUE}Starting Full Environment Setup...${NC}"
    
    # Check if script folder exists locally or we need to download it
    if [ ! -d "script" ] && [ ! -f "main.sh" ]; then
        echo -e "${YELLOW}Downloading environment setup scripts...${NC}"
        TEMP_SETUP=$(mktemp -d)
        curl -sSL "$ZIP_URL" -o "$TEMP_SETUP/nexa.zip"
        unzip -q "$TEMP_SETUP/nexa.zip" -d "$TEMP_SETUP" < /dev/null
        # Find the extracted directory (e.g., Nova-Nexa-main)
        EXTRACTED_DIR=$(find "$TEMP_SETUP" -mindepth 1 -maxdepth 1 -type d)
        cd "$EXTRACTED_DIR" || exit
    fi

    # Run all modular scripts in order
    for script in script/*.sh; do
        if [ -f "$script" ]; then
            chmod +x "$script"
            ./"$script" < /dev/null
            if [ $? -ne 0 ]; then
                echo -e "${RED}Error occurred while running $script. Continuing...${NC}"
            fi
        fi
    done
    
    # If we were in temp dir, go back
    if [ -n "${TEMP_SETUP:-}" ] && [ -d "$TEMP_SETUP" ]; then
        cd - > /dev/null || exit
        rm -rf "$TEMP_SETUP"
    fi
    
    echo -e "\n${GREEN}Environment Setup Complete!${NC}"
else
    echo -e "\n${YELLOW}Skipping Full Environment Setup.${NC}"
fi

# 3. Create target directory
echo -e "\n${GREEN}Installing Nova Nexa tool...${NC}"
sudo mkdir -p "$INSTALL_DIR"

# 4. Check if we are running locally (already have files) or remotely
if [ -f "main.sh" ]; then
    echo -e "${GREEN}Local files detected. Copying to $INSTALL_DIR...${NC}"
    sudo rm -rf "$INSTALL_DIR"
    sudo mkdir -p "$INSTALL_DIR"
    sudo cp -ra ./* "$INSTALL_DIR"
else
    echo -e "${GREEN}Downloading Nova Nexa tool from GitHub...${NC}"
    TEMP_DIR=$(mktemp -d)
    
    # Download ZIP
    curl -sSL "$ZIP_URL" -o "$TEMP_DIR/nexa.zip"
    
    # Extract ZIP
    unzip -q "$TEMP_DIR/nexa.zip" -d "$TEMP_DIR"
    
    # Move files to permanent home
    # Use find to get the extracted directory name dynamically
    EXTRACTED_DIR=$(find "$TEMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -1)
    
    # Clean replace
    sudo rm -rf "$INSTALL_DIR"
    sudo mkdir -p "$INSTALL_DIR"
    sudo cp -ra "$EXTRACTED_DIR"/. "$INSTALL_DIR"
    
    # Cleanup
    rm -rf "$TEMP_DIR"
fi

# 5. Final Touch: Permissions and Symlink
echo -e "${GREEN}Setting permissions and creating symlink...${NC}"
sudo chmod +x "$INSTALL_DIR/main.sh"
sudo ln -sf "$INSTALL_DIR/main.sh" "$BIN_LINK"

# 6. Setup user config if not already exists
CONFIG_DIR="$HOME/.config/nexa"
CONFIG_FILE="$CONFIG_DIR/config.sh"

if [ ! -f "$CONFIG_FILE" ]; then
    mkdir -p "$CONFIG_DIR"

    echo -e "\n${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}  Windows Hosts Sync Setup${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "  Nova Nexa needs a shared folder on Windows to auto-sync"
    echo -e "  local domains to your Windows hosts file."
    echo ""
    echo -e "  A folder named ${GREEN}wsl-hosts-sync${NC} will be created on the"
    echo -e "  Windows drive you specify below."
    echo ""
    read -p "  Enter Windows drive letter (default: C): " drive_letter < /dev/tty
    drive_letter="${drive_letter:-C}"
    # Normalize: convert to lowercase for WSL path
    drive_lower=$(echo "$drive_letter" | tr '[:upper:]' '[:lower:]')

    cat > "$CONFIG_FILE" << EOF
# Nova Nexa Configuration File
# Edit this file or run 'nexa > settings → Hosts sync drive letter' to change settings.

# Path to the WSL Hosts Sync folder (Windows-side bridge)
NEXA_HOSTS_SYNC_DIR="/mnt/${drive_lower}/wsl-hosts-sync"

# Source repository and branch for the updater — follows whatever you
# installed from. Change here to retarget updates (e.g. to a fork or a
# different branch) without reinstalling.
NEXA_REPO="${NEXA_REPO}"
NEXA_BRANCH="${NEXA_BRANCH}"
EOF

    echo -e "  ${GREEN}✓ Config saved to $CONFIG_FILE${NC}"
    echo -e "  ${YELLOW}Note: the first-setup folder (Windows setup scripts + SSL root CA)${NC}"
    echo -e "  ${YELLOW}will be created automatically under ${drive_letter}:\\\\wsl-hosts-sync\\\\.${NC}"
else
    # Config already exists (reinstall/upgrade) — keep the user's Hosts Sync
    # setting, but make sure the update source reflects THIS installation.
    if ! grep -q "^NEXA_REPO=" "$CONFIG_FILE"; then
        echo "NEXA_REPO=\"${NEXA_REPO}\"" >> "$CONFIG_FILE"
    else
        sed -i "s|^NEXA_REPO=.*|NEXA_REPO=\"${NEXA_REPO}\"|" "$CONFIG_FILE"
    fi
    if ! grep -q "^NEXA_BRANCH=" "$CONFIG_FILE"; then
        echo "NEXA_BRANCH=\"${NEXA_BRANCH}\"" >> "$CONFIG_FILE"
    else
        sed -i "s|^NEXA_BRANCH=.*|NEXA_BRANCH=\"${NEXA_BRANCH}\"|" "$CONFIG_FILE"
    fi
    echo -e "${GREEN}✓ Update source recorded: ${NEXA_REPO} @ ${NEXA_BRANCH}${NC}"
fi

# 6b. Stage Windows first-setup folder
#     Windows-side setup scripts (windows/*.ps1) and the mkcert root CA are
#     copied into "<sync dir>/first-setup/" — i.e. C:\wsl-hosts-sync\first-setup\
#     on the Windows drive — so the user never has to download them manually
#     from GitHub. Writing via /mnt/<drive>/ creates the folder on Windows.
#     The user then runs, once as Administrator:
#       powershell -ExecutionPolicy Bypass -File C:\wsl-hosts-sync\first-setup\install-nrpt-autorun.ps1
#     which finds update-wsl-dns-nrpt.ps1 in the same folder and stages it
#     under C:\ProgramData\nexa-dns\ for the Scheduled Task.
source "$CONFIG_FILE" 2>/dev/null
NX_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
NX_FIRST_SETUP="$NX_SYNC_DIR/first-setup"
NX_MNT_DRIVE=$(echo "$NX_SYNC_DIR" | cut -d/ -f3)
NX_WIN_DRIVE=$(echo "$NX_MNT_DRIVE" | tr '[:lower:]' '[:upper:]')
NX_WIN_FIRST_SETUP="${NX_WIN_DRIVE}:\\\\wsl-hosts-sync\\\\first-setup"

mkdir -p "$NX_FIRST_SETUP" 2>/dev/null
if [ -d "$NX_FIRST_SETUP" ]; then
    NX_PS1_STAGED=false
    if [ -d "$INSTALL_DIR/windows" ]; then
        cp "$INSTALL_DIR/windows"/*.ps1 "$NX_FIRST_SETUP/" 2>/dev/null
        [ -f "$NX_FIRST_SETUP/install-nrpt-autorun.ps1" ] && NX_PS1_STAGED=true
    fi
    # mkcert root CA (needed on Windows for browsers to trust .test HTTPS).
    # script/08_mkcert.sh already copies it when a config exists; copy again
    # here so a fresh install (config written after step 2) lands on the
    # correct drive.
    NX_CA_STAGED=false
    NX_CA_PRESENT=false
    if command -v mkcert >/dev/null 2>&1; then
        NX_CA_ROOT="$(mkcert -CAROOT 2>/dev/null)/rootCA.pem"
        if [ -f "$NX_CA_ROOT" ]; then
            NX_CA_PRESENT=true
            cp "$NX_CA_ROOT" "$NX_FIRST_SETUP/rootCA.pem" 2>/dev/null
            [ -f "$NX_FIRST_SETUP/rootCA.pem" ] && NX_CA_STAGED=true
        fi
    fi
    if [ "$NX_PS1_STAGED" = true ]; then
        echo -e "${GREEN}✓ Windows setup scripts staged at ${NX_WIN_FIRST_SETUP}\\\\${NC}"
        echo -e "  ${YELLOW}Run once as Administrator in PowerShell:${NC}"
        echo -e "  ${GREEN}powershell -ExecutionPolicy Bypass -File ${NX_WIN_FIRST_SETUP}\\\\install-nrpt-autorun.ps1${NC}"
    else
        echo -e "${YELLOW}⚠ Windows setup scripts were NOT staged to ${NX_FIRST_SETUP}.${NC}"
        echo -e "  ${YELLOW}Copy ${INSTALL_DIR}/windows/*.ps1 there manually, then run install-nrpt-autorun.ps1 as Administrator.${NC}"
    fi
    if [ "$NX_CA_STAGED" = true ]; then
        echo -e "${GREEN}✓ mkcert root CA staged at ${NX_WIN_FIRST_SETUP}\\\\rootCA.pem${NC}"
    elif [ "$NX_CA_PRESENT" = true ]; then
        echo -e "${YELLOW}⚠ Could not copy the mkcert root CA to ${NX_FIRST_SETUP} — copy ${NX_CA_ROOT} there manually.${NC}"
    fi
else
    echo -e "${YELLOW}Note: could not create ${NX_FIRST_SETUP} (Windows drive not accessible?).${NC}"
    echo -e "  ${YELLOW}Create it manually and copy the windows/*.ps1 files from ${INSTALL_DIR}/windows/.${NC}"
fi

# 7. Sudoers and Service Autostart Configuration
if [[ "$confirm_setup" =~ ^[Yy]$ ]]; then
    echo -e "\n${GREEN}Configuring passwordless service management...${NC}"
    # Create sudoers exception for common services
    echo "%sudo ALL=(ALL) NOPASSWD: /usr/sbin/service mysql start, /usr/sbin/service nginx start, /usr/sbin/service redis-server start" | sudo tee /etc/sudoers.d/nexa_services > /dev/null

    # Ensure services are in .bashrc for autostart
    for service in mysql nginx redis-server; do
        if ! grep -q "sudo service $service start" ~/.bashrc; then
            echo "sudo service $service start > /dev/null 2>&1" >> ~/.bashrc
        fi
    done

    # Load NVM temporarily to show version in summary
    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
fi

# 8. NRPT auto-refresh hook for the user's shell rc (always — does not
#    depend on full setup)
#    Triggers a Windows NRPT refresh whenever the WSL IP changes (e.g. after
#    `wsl --shutdown`) without auto-starting WSL on Windows boot. Reads the
#    nexa > settings → Hosts sync drive config so it honours a custom Windows
#    drive letter. The block is wrapped in begin/end markers so uninstall can
#    remove it safely. Written to .bashrc always, and to .zshrc too when the
#    user has one (the hook is POSIX-compatible).
_nexa_install_nrpt_hook() {
    local rc="$1"
    grep -q "Nova Nexa NRPT hook >>>" "$rc" 2>/dev/null && return 0
    cat >> "$rc" << 'NRPT_HOOK'

# >>> Nova Nexa NRPT hook >>> -----------------------------------------------
# Refresh Windows NRPT rules when WSL IP changes (see windows/ in the repo).
if [ -f "$HOME/.config/nexa/config.sh" ]; then
    source "$HOME/.config/nexa/config.sh"
fi
_nx_dir="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
if [ -d "$_nx_dir" ]; then
    _nx_ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    _nx_last=$(cat "$_nx_dir/last-wsl-ip" 2>/dev/null)
    if [ -n "$_nx_ip" ] && [ "$_nx_ip" != "$_nx_last" ]; then
        echo "$_nx_ip" > "$_nx_dir/last-wsl-ip"
        echo "NRPT $_nx_ip" >> "$_nx_dir/pending.txt"
    fi
fi
# <<< Nova Nexa NRPT hook <<< ------------------------------------------------
NRPT_HOOK
    echo -e "${GREEN}✓ NRPT auto-refresh hook added to ${rc/#$HOME/~}${NC}"
}

_nexa_install_nrpt_hook ~/.bashrc
[ -f ~/.zshrc ] && _nexa_install_nrpt_hook ~/.zshrc

echo -e "\n${BLUE}══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}          ✓ NOVA NEXA INSTALLATION COMPLETE!                  ${NC}"
echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}"

if [[ "$confirm_setup" =~ ^[Yy]$ ]]; then
    echo -e "\n${YELLOW}  Environment Summary:${NC}"
    printf "    %-12s : ${GREEN}%s${NC}\n" "PHP" "$(php -v | head -n 1 | cut -d' ' -f2)"
    printf "    %-12s : ${GREEN}%s${NC}\n" "Nginx" "$(nginx -v 2>&1 | cut -d'/' -f2 | awk '{print $1}')"
    printf "    %-12s : ${GREEN}%s${NC}\n" "MySQL" "$(mysql --version | awk '{print $3}' | awk -F'-' '{print $1}')"
    printf "    %-12s : ${GREEN}%s${NC}\n" "Node.js" "$(node -v)"
    printf "    %-12s : ${GREEN}%s${NC}\n" "Git" "$(git --version | awk '{print $3}')"
    printf "    %-12s : ${GREEN}%s${NC}\n" "Composer" "$(composer --version 2>/dev/null | grep 'Composer version' | awk '{print $3}')"

    echo -e "\n${YELLOW}  Database Access:${NC}"
    echo -e "    User     : ${GREEN}$(whoami)${NC}"
    echo -e "    Password : ${WHITE}(empty)${NC}"
    echo -e "    Command  : ${YELLOW}mysql${NC}"
fi

echo -e "\n${YELLOW}  Quick Start:${NC}"
echo -e "    1. Type ${GREEN}nexa${NC} to open the dashboard."
echo -e "    2. Type ${GREEN}nexa new myapp --cat=dev${NC} to create a project."
echo -e "    3. Type ${GREEN}phpswitch 8.3${NC} to switch PHP versions instantly."

echo -e "\n${YELLOW}  Windows setup (one-time, PowerShell as Administrator):${NC}"
echo -e "    Scripts are already staged in ${GREEN}${NX_WIN_FIRST_SETUP}\\\\${NC} — no download needed."
echo -e "    1. NRPT/DNS : ${GREEN}powershell -ExecutionPolicy Bypass -File ${NX_WIN_FIRST_SETUP}\\\\install-nrpt-autorun.ps1${NC}"
echo -e "    2. SSL trust: ${GREEN}certutil -addstore -f \"ROOT\" \"${NX_WIN_FIRST_SETUP}\\\\rootCA.pem\"${NC} ${YELLOW}(only if rootCA.pem is there)${NC}"
echo -e "    ${YELLOW}After that, DNS/SSL refreshing is automatic on every logon & WSL restart.${NC}"
echo -e "    ${YELLOW}(Check anytime with: ${GREEN}nexa > settings → DNS / NRPT${NC}${YELLOW} — it also detects wrong WSL networking mode)${NC}"

echo -e "\n${BLUE}══════════════════════════════════════════════════════════════${NC}"

echo -e "\n${YELLOW}Reloading shell to apply changes...${NC}\n"
# Re-exec the user's own login shell (not bash) so zsh/fish users keep
# their shell. Falls back to bash when $SHELL is empty or not executable.
if [ -n "$SHELL" ] && [ -x "$SHELL" ]; then
    exec "$SHELL" -l
else
    exec bash -l
fi

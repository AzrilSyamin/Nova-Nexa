#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "8/11: Installing mkcert (SSL)"

echo -e "${GREEN}Installing libnss3-tools...${NC}"
sudo apt install -y libnss3-tools

if command -v mkcert &> /dev/null; then
    echo -e "${GREEN}mkcert is already installed.${NC}"
else
    echo -e "${GREEN}Downloading mkcert...${NC}"
    # Find latest version tag
    # Using a simple download for amd64 as specified in the guide
    curl -JLO "https://dl.filippo.io/mkcert/latest?for=linux/amd64"
    chmod +x mkcert-v*-linux-amd64
    sudo mv mkcert-v*-linux-amd64 /usr/local/bin/mkcert
fi

echo -e "${GREEN}Setting up mkcert local CA...${NC}"
mkdir -p ~/.local/share/mkcert
mkcert -install

echo -e "${GREEN}mkcert installation complete!${NC}"

# Stage the root CA into the Windows first-setup folder so browsers on
# Windows can trust local (.test) HTTPS. The user only has to run one
# certutil command (see README "Step 6"). On a fresh full install the
# config may not exist yet (drive is prompted later in install.sh) —
# install.sh step 6b re-copies this to the correct drive afterwards.
if [ -f "$HOME/.config/nexa/config.sh" ]; then
    # shellcheck disable=SC1091
    source "$HOME/.config/nexa/config.sh"
fi
NX_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
NX_FIRST_SETUP="$NX_SYNC_DIR/first-setup"
NX_MNT_DRIVE=$(echo "$NX_SYNC_DIR" | cut -d/ -f3)
NX_WIN_DRIVE=$(echo "$NX_MNT_DRIVE" | tr '[:lower:]' '[:upper:]')
NX_CA_ROOT="$(mkcert -CAROOT 2>/dev/null)/rootCA.pem"

mkdir -p "$NX_FIRST_SETUP" 2>/dev/null
if [ -f "$NX_CA_ROOT" ]; then
    cp "$NX_CA_ROOT" "$NX_FIRST_SETUP/rootCA.pem" 2>/dev/null
fi

echo -e "${BLUE}Windows SSL trust (one-time): rootCA.pem has been copied to ${NX_FIRST_SETUP}/.${NC}"
echo -e "${BLUE}In PowerShell as Administrator, run:${NC}"
echo -e "${GREEN}  certutil -addstore -f \"ROOT\" \"${NX_WIN_DRIVE}:\\\\wsl-hosts-sync\\\\first-setup\\\\rootCA.pem\"${NC}"

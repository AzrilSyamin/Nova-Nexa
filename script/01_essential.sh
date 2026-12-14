#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "1/11: Installing Essential Build Tools"

# Update package lists
echo -e "${GREEN}Updating package lists...${NC}"
sudo apt update

# Upgrade packages
echo -e "${GREEN}Upgrading packages...${NC}"
sudo apt upgrade -y

# Install essential tools
echo -e "${GREEN}Installing essential build tools...${NC}"
sudo apt install -y build-essential curl wget unzip zip software-properties-common apt-transport-https ca-certificates gnupg lsb-release fzf

# Create project directories — real tree in /var/www/projects (www-data
# traversable), linked as ~/projects for editing. Migrates a legacy real
# ~/projects directory if one already exists.
echo -e "${GREEN}Setting up project directories in /var/www/projects (linked as ~/projects)...${NC}"
ensure_projects_tree

echo -e "${GREEN}Essential tools installation complete!${NC}"

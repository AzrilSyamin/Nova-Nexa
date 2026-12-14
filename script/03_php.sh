#!/bin/bash

# Load utilities
source utils/utils.sh

nexa_header "3/11: Installing Multiple PHP Versions"

# Add PHP packages from packages.sury.org. The Ondrej PPA (ppa:ondrej/php)
# was frozen by its maintainer and superseded by this repository — same
# maintainer, new home. Steps mirror the official instructions at
# https://packages.sury.org/php/README.txt, plus removal of the old PPA
# on machines that previously installed PHP from it.
echo -e "${GREEN}Adding PHP repository (packages.sury.org)...${NC}"
sudo apt update
sudo apt install -y ca-certificates curl
sudo curl -sSLo /tmp/debsuryorg-archive-keyring.deb https://packages.sury.org/debsuryorg-archive-keyring.deb
sudo dpkg -i /tmp/debsuryorg-archive-keyring.deb
sudo rm -f /tmp/debsuryorg-archive-keyring.deb /etc/apt/sources.list.d/php.list
. /etc/os-release
[ -n "$VERSION_CODENAME" ] || VERSION_CODENAME=noble
sudo tee /etc/apt/sources.list.d/php.sources > /dev/null <<EOF
Types: deb
URIs: https://packages.sury.org/php/
Suites: ${VERSION_CODENAME}
Components: main
Signed-By: /usr/share/keyrings/debsuryorg-archive-keyring.gpg
EOF
# Migrate installs that used the frozen Ondrej PPA (harmless when absent).
if sudo add-apt-repository --list 2>/dev/null | grep -q 'ondrej/php'; then
    sudo add-apt-repository --remove ppa:ondrej/php -y
fi
sudo apt update

PHP_VERSIONS=("7.4" "8.1" "8.2" "8.3" "8.4")
EXTENSIONS="fpm cli common mysql pgsql sqlite3 curl gd mbstring xml zip bcmath intl readline opcache redis imagick"

for VERSION in "${PHP_VERSIONS[@]}"; do
    echo -e "${GREEN}Installing PHP $VERSION and extensions...${NC}"
    PKGS=""
    for EXT in $EXTENSIONS; do
        PKGS="$PKGS php$VERSION-$EXT"
    done
    # Add the base php package
    PKGS="php$VERSION $PKGS"
    
    sudo apt install -y $PKGS
done

echo -e "${GREEN}PHP versions installation complete!${NC}"
php -v

#!/bin/bash

# --- Color Definitions ---
BLUE='\033[1;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

# ==============================================================================
# NOVA NEXA UTILITIES
# Centralized core functions for Nginx, SSL, and Windows Hosts Sync
# ==============================================================================

# ── 1. Nginx Configuration for JS/Node/Proxy ─────────────────────────────────
# Usage: generate_nginx_js_conf <DOMAIN> <DEV_PORT> <CERTS_DIR> [WILDCARD] [USE_SSL]
# USE_SSL=true (default): serve BOTH http:// (port 80, direct) and
# https:// (port 443) — the user picks per visit. USE_SSL=false:
# http:// only, no certificate referenced (plain HTTP local dev).
generate_nginx_js_conf() {
    local DOMAIN=$1
    local DEV_PORT=$2
    local CERTS_DIR=$3
    local WILDCARD=${4:-false}
    local USE_SSL=${5:-true}

    if [ "$WILDCARD" = true ]; then
        local SERVER_NAMES="${DOMAIN} *.${DOMAIN}"
        local CERT_FILE="${CERTS_DIR}/${DOMAIN}-wildcard.pem"
        local CERT_KEY="${CERTS_DIR}/${DOMAIN}-wildcard-key.pem"
    else
        local SERVER_NAMES="${DOMAIN}"
        local CERT_FILE="${CERTS_DIR}/${DOMAIN}.pem"
        local CERT_KEY="${CERTS_DIR}/${DOMAIN}-key.pem"
    fi

    # HTTP block — always written; serves the app directly (no redirect).
    sudo bash -c "cat > /etc/nginx/sites-available/${DOMAIN}.conf" << EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${SERVER_NAMES};

    location / {
        proxy_pass http://[IP_ADDRESS]:${DEV_PORT};
        proxy_http_version 1.1;

        # WebSocket support (HMR for Vite / Next.js)
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";

        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        proxy_read_timeout 86400;
    }
}
EOF

    # HTTPS block — appended only when SSL is enabled.
    if [ "$USE_SSL" = true ]; then
        sudo bash -c "cat >> /etc/nginx/sites-available/${DOMAIN}.conf" << EOF
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;

    server_name ${SERVER_NAMES};

    ssl_certificate     ${CERT_FILE};
    ssl_certificate_key ${CERT_KEY};

    location / {
        proxy_pass http://127.0.0.1:${DEV_PORT};
        proxy_http_version 1.1;

        # WebSocket support (HMR for Vite / Next.js)
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";

        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        proxy_read_timeout 86400;
    }
}
EOF
    fi

    sudo ln -sf /etc/nginx/sites-available/${DOMAIN}.conf /etc/nginx/sites-enabled/
}

# ── 2. Nginx Configuration for PHP ───────────────────────────────────────────
# Usage: generate_nginx_php_conf <DOMAIN> <WEB_ROOT> <CERTS_DIR> <PHP_VERSION> [WILDCARD] [USE_SSL]
# USE_SSL=true (default): serve BOTH http:// (port 80, direct) and
# https:// (port 443). USE_SSL=false: http:// only, no certificate.
generate_nginx_php_conf() {
    local DOMAIN=$1
    local WEB_ROOT=$2
    local CERTS_DIR=$3
    local PHP_VERSION=$4
    local WILDCARD=${5:-false}
    local USE_SSL=${6:-true}

    if [ "$WILDCARD" = true ]; then
        local SERVER_NAMES="${DOMAIN} *.${DOMAIN}"
        local CERT_FILE="${CERTS_DIR}/${DOMAIN}-wildcard.pem"
        local CERT_KEY="${CERTS_DIR}/${DOMAIN}-wildcard-key.pem"
    else
        local SERVER_NAMES="${DOMAIN}"
        local CERT_FILE="${CERTS_DIR}/${DOMAIN}.pem"
        local CERT_KEY="${CERTS_DIR}/${DOMAIN}-key.pem"
    fi

    # HTTP block — always written; serves the app directly (no redirect).
    sudo bash -c "cat > /etc/nginx/sites-available/${DOMAIN}.conf" << EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${SERVER_NAMES};
    root        ${WEB_ROOT};

    index index.php index.html index.htm;

    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;

    client_max_body_size 100M;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php$ {
        fastcgi_pass unix:/var/run/php/php${PHP_VERSION}-fpm.sock;
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        include fastcgi_params;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF

    # HTTPS block — appended only when SSL is enabled.
    if [ "$USE_SSL" = true ]; then
        sudo bash -c "cat >> /etc/nginx/sites-available/${DOMAIN}.conf" << EOF
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;

    server_name ${SERVER_NAMES};
    root        ${WEB_ROOT};

    index index.php index.html index.htm;

    ssl_certificate     ${CERT_FILE};
    ssl_certificate_key ${CERT_KEY};

    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;

    client_max_body_size 100M;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php$ {
        fastcgi_pass unix:/var/run/php/php${PHP_VERSION}-fpm.sock;
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        include fastcgi_params;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF
    fi

    sudo ln -sf /etc/nginx/sites-available/${DOMAIN}.conf /etc/nginx/sites-enabled/
}

# ── 3. Test and Reload Web Services ─────────────────────────────────────────
# Usage: reload_web_services [PHP_VERSION]
reload_web_services() {
    local PHP_VERSION=$1

    sudo nginx -t
    if [ $? -ne 0 ]; then
        echo -e "\n\033[0;31mError: Nginx configuration test failed\033[0m"
        return 1
    fi

    # Start PHP-FPM if a version was provided
    if [ -n "$PHP_VERSION" ]; then
        sudo service php${PHP_VERSION}-fpm start 2>/dev/null
    fi

    sudo service nginx reload
    return 0
}

# ── 4. Windows Hosts File Synchronization ───────────────────────────────────
# Usage: update_windows_hosts "ADD" <DOMAIN> [IP]  or  "REMOVE" <DOMAIN>
update_windows_hosts() {
    local ACTION=$1
    local DOMAIN=$2
    local IP=${3:-127.0.0.1}
    # Uses NEXA_HOSTS_SYNC_DIR from ~/.config/nexa/config.sh (loaded by main.sh)
    local HOSTS_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
    local PENDING_FILE="$HOSTS_SYNC_DIR/pending.txt"

    if [ -d "$HOSTS_SYNC_DIR" ]; then
        if [ "$ACTION" = "ADD" ]; then
            if [ -f "$PENDING_FILE" ]; then
                echo "ADD $DOMAIN $IP" >> "$PENDING_FILE"
            else
                echo "ADD $DOMAIN $IP" > "$PENDING_FILE"
            fi
            echo "  🌐 Hosts file will be updated in ~5 seconds (automatic)"
        elif [ "$ACTION" = "REMOVE" ]; then
            if [ -f "$PENDING_FILE" ]; then
                echo "REMOVE $DOMAIN" >> "$PENDING_FILE"
            else
                echo "REMOVE $DOMAIN" > "$PENDING_FILE"
            fi
            echo "  ✓ Hosts file will be updated in ~5 seconds (automatic)"
        fi
    else
        if [ "$ACTION" = "ADD" ]; then
            echo "  ⚠ Add manually: $IP $DOMAIN  →  C:\Windows\System32\drivers\etc\hosts"
        elif [ "$ACTION" = "REMOVE" ]; then
            echo "  ⚠ Windows bridge not found. Remove manually: $DOMAIN from C:\Windows\System32\drivers\etc\hosts"
        fi
    fi
}

# ── 5. Internet Connectivity Check ───────────────────────────────────────────
# Usage: check_internet || return 1
check_internet() {
    if ! curl -sSf --max-time 5 "https://github.com" -o /dev/null 2>/dev/null; then
        echo -e "  ${RED}✗ No internet connection. Please check your network and try again.${NC}"
        return 1
    fi
    return 0
}

# ── 6. NRPT refresh via hosts-sync bridge ────────────────────────────────
# Writes "NRPT <current-wsl-ip>" to the pending queue so the Windows watcher
# (running as SYSTEM) re-registers the NRPT rules. No UAC prompt needed.
refresh_nrpt_via_bridge() {
    local HOSTS_SYNC_DIR="${NEXA_HOSTS_SYNC_DIR:-/mnt/c/wsl-hosts-sync}"
    local PENDING_FILE="$HOSTS_SYNC_DIR/pending.txt"
    local STATE_FILE="$HOSTS_SYNC_DIR/last-wsl-ip"

    [ -d "$HOSTS_SYNC_DIR" ] || { echo "  ⚠ Bridge folder not found: $HOSTS_SYNC_DIR"; return 1; }

    local ip
    ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    [ -n "$ip" ] || { echo "  ⚠ Could not detect WSL IP."; return 1; }

    echo "$ip" > "$STATE_FILE"
    echo "NRPT $ip" >> "$PENDING_FILE"
    echo "  🌐 NRPT refresh queued (WSL IP: $ip) — applied in ~3s by Windows watcher."
}

# ── 7. Ensure dnsmasq wildcard config exists & is active ──────────────────
ensure_dnsmasq_config() {
    if ! command -v dnsmasq &> /dev/null; then
        echo "  ⚠ dnsmasq not installed. Run installer: script/11_dnsmasq.sh"
        return 1
    fi
    if ! grep -q "address=/dev.test/" /etc/dnsmasq.d/nexa.conf 2>/dev/null; then
        echo "  ⚠ /etc/dnsmasq.d/nexa.conf missing wildcard entries."
        return 1
    fi
    # Check the dnsmasq process directly — works on both systemd and SysV WSL.
    if pgrep -x dnsmasq >/dev/null 2>&1; then
        echo "  ✓ dnsmasq active (wildcard DNS OK)"
    else
        echo "  ⚠ dnsmasq inactive. Fix: sudo systemctl restart dnsmasq  (or: sudo service dnsmasq restart)"
        return 1
    fi
}

# ── 8. Wildcard SSL cert (mkcert, predictable filenames) ─────────────────
# Usage: generate_wildcard_cert <DOMAIN> <CERTS_DIR>
generate_wildcard_cert() {
    local DOMAIN=$1
    local CERTS_DIR=$2
    cd "$CERTS_DIR"
    # -cert-file/-key-file give stable filenames that are easy for del.sh to
    # clean up (vs mkcert's auto-naming: "domain+_wildcard.domain.pem")
    mkcert -cert-file "${DOMAIN}-wildcard.pem" \
           -key-file  "${DOMAIN}-wildcard-key.pem" \
           "$DOMAIN" "*.${DOMAIN}"
}

# ── 9. UI Helpers ────────────────────────────────────────────────────────────
# Usage: nexa_header "TEXT" [COLOR]
nexa_header() {
    local TEXT=$1
    local COLOR=${2:-$BLUE}
    echo -e "\n${COLOR}══════════════════════════════════════════════════════════════${NC}"
    # Calculate padding for 60 chars width (30 - text/2)
    echo -e "${COLOR}                  $TEXT${NC}"
    echo -e "${COLOR}══════════════════════════════════════════════════════════════${NC}"
}

# ── Interactive single-choice picker ─────────────────────────────────────────
# nexa_fzf_available: true when fzf is installed and it can draw its UI —
# i.e. stdin is a terminal, or /dev/tty is openable (controlling terminal
# exists). The /dev/tty check matters because pickers run inside $(...),
# where stdout is a pipe; fzf itself renders to /dev/tty in that case.
# In pipes/tests without a controlling terminal this correctly returns false.
nexa_fzf_available() {
    command -v fzf >/dev/null 2>&1 || return 1
    [ -t 0 ] && return 0
    ( exec 9</dev/tty ) 2>/dev/null
}

# Usage: nexa_pick "Prompt: " "option one" "option two" ...
# Prints the chosen option on STDOUT (everything else goes to stderr, so
# callers can safely use: choice=$(nexa_pick ...)). Return code 1 = cancelled
# (Esc/Ctrl-C in fzf, empty/'q' input, or out-of-range number in fallback).
# With fzf: fuzzy finder UI. Without fzf: numbered list + read prompt —
# existing behaviour is fully preserved on machines without fzf.
nexa_pick() {
    local prompt="$1"
    shift
    local options=("$@")

    if [ ${#options[@]} -eq 0 ]; then
        return 1
    fi

    if nexa_fzf_available; then
        # NOTE: do NOT redirect fzf's stderr — when stdout is piped into
        # $(...), fzf renders its UI on stderr. Sending it to /dev/null
        # hides the picker entirely and fzf waits for keys forever.
        local choice
        choice=$(printf '%s\n' "${options[@]}" | fzf \
            --prompt="$prompt" \
            --height=~50% \
            --layout=reverse \
            --border \
            --info=hidden \
            --no-separator)
        if [ $? -ne 0 ] || [ -z "$choice" ]; then
            return 1
        fi
        printf '%s' "$choice"
        return 0
    fi

    # Fallback: numbered list on stderr, answer read from stdin.
    local i
    for i in "${!options[@]}"; do
        printf "  %s) %s\n" "$((i + 1))" "${options[$i]}" >&2
    done
    local ans=""
    read -p "$prompt" ans || return 1

    case "$ans" in
        q|Q|"") return 1 ;;
    esac
    if [[ "$ans" =~ ^[0-9]+$ ]] && [ "$ans" -ge 1 ] && [ "$ans" -le ${#options[@]} ]; then
        printf '%s' "${options[$((ans - 1))]}"
        return 0
    fi
    return 1
}

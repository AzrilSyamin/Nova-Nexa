show_dashboard() {
    # ── Neofetch-style home screen ──────────────────────────────
    # Brand + system info + the project list (reused from list.sh).
    # Everything is pure bash/procfs so it works on any WSL2 install.
    clear

    echo -e "${TEAL}"
    cat <<'LOGO'
   ███╗   ██╗███████╗██╗  ██╗ █████╗
   ████╗  ██║██╔════╝╚██╗██╔╝██╔══██╗
   ██╔██╗ ██║█████╗   ╚███╔╝ ███████║
   ██║╚██╗██║██╔══╝   ██╔██╗ ██╔══██║
   ██║ ╚████║███████╗██╔╝ ██╗██║  ██║
   ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝
LOGO
    echo -e "${NC}${TEAL}      NOVA NEXA · WSL2 Development Tool${NC}"
    echo ""

    _dbg_row() {
        printf "  ${TEAL}%-9s${NC} : %b\n" "$1" "$2"
    }

    local _os _kernel _shell _up _cpu _cores _mem
    _os=$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '"')
    _kernel=$(uname -r)
    _shell="${SHELL:-/bin/bash}"
    _up=$(uptime -p 2>/dev/null | sed 's/^up //')
    _cpu=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | sed 's/^ //')
    _cores=$(nproc 2>/dev/null)
    _mem=$(free -h 2>/dev/null | awk '/^Mem:/ {print $3" / "$2}')

    # Project counts per category (nginx sites-available is the registry).
    local _n_total=0 _dev=0 _stag=0 _study=0 _other=0 _cat
    for _c in /etc/nginx/sites-available/*.conf; do
        [ -e "$_c" ] || continue
        _n_total=$((_n_total + 1))
        _cat=$(basename "$_c" .conf | awk -F. '{print $(NF-1)}')
        case $_cat in
            dev)          _dev=$((_dev + 1)) ;;
            stag|staging) _stag=$((_stag + 1)) ;;
            study)        _study=$((_study + 1)) ;;
            *)            _other=$((_other + 1)) ;;
        esac
    done
    local _proj_desc="${_n_total} sites"
    if [ "$_n_total" -gt 0 ]; then
        _proj_desc="${_proj_desc} (dev ${_dev} · stag ${_stag} · study ${_study}"
        [ "$_other" -gt 0 ] && _proj_desc="${_proj_desc} · other ${_other}"
        _proj_desc="${_proj_desc})"
    fi

    # Networking mode: wildcard DNS from Windows only works in NAT mode.
    local _mode="unknown"
    if command -v wslinfo >/dev/null 2>&1; then
        _mode=$(wslinfo --networking-mode 2>/dev/null)
    fi
    if [ -z "$_mode" ] || [ "$_mode" = "unknown" ]; then
        grep -q "nameserver 10.255.255.254" /etc/resolv.conf 2>/dev/null && _mode="nat"
    fi
    [ -z "$_mode" ] || [ "$_mode" = "unknown" ] && _mode="?"
    _mode=$(echo "$_mode" | tr '[:lower:]' '[:upper:]')

    local _dot_on="${GREEN}●${NC}" _dot_off="${RED}●${NC}" _dns _ngx
    if pgrep -x dnsmasq >/dev/null 2>&1; then _dns="${_dot_on} dnsmasq · ${_mode}"; else _dns="${_dot_off} dnsmasq · ${_mode}"; fi
    if pgrep -x nginx >/dev/null 2>&1; then _ngx="${_dot_on} nginx"; else _ngx="${_dot_off} nginx"; fi

    _dbg_row "user"     "${USER}@${HOSTNAME:-nexa}"
    _dbg_row "OS"       "${_os:-unknown}"
    _dbg_row "Kernel"   "${_kernel}"
    _dbg_row "Shell"    "${_shell}"
    _dbg_row "Uptime"   "${_up:-unknown}"
    _dbg_row "CPU"      "${_cpu:-unknown}${_cores:+ (${_cores} cores)}"
    _dbg_row "Memory"   "${_mem:-unknown}"
    _dbg_row "Projects" "${_proj_desc}"
    _dbg_row "NEXA"     "${NEXA_VERSION:-unknown} · source ${NEXA_BRANCH:-main}"
    _dbg_row "Services" "${_dns}  ${_ngx}"
    echo ""

    list_sites
}

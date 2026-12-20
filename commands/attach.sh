run_attachsite() {
    # ══════════════════════════════════════════════════════════════
    #  attach — Attach existing project folder to Nginx + SSL + Hosts
    #
    # Usage:
    #  attach <n> --cat=<category> [options]
    #    attach            (TUI: pick project, category & optional settings)
    #
    #  Categories (required):
    #    --cat=dev       ~/projects/dev/<n>     → https://<n>.dev.test
    #    --cat=stag      ~/projects/stag/<n> → https://<n>.stag.test
    #    --cat=study     ~/projects/study/<n>   → https://<n>.study.test
    #
    #  Options:
    #    --php=7.4|8.1|8.2|8.3|8.4   PHP version (default: 8.2)
    #    --js                          JS project (reverse proxy mode)
    #    --python                      Python project (reverse proxy mode)
    #    --django | --flask | --fastapi Python framework (implies --python;
    #                                  sets the matching default port and
    #                                  start instructions)
    #    --port=XXXX                   Dev server port (default: 3000, Vite: 5173, Python: 8000)
    #    --wildcard                    Wildcard SSL cert + server_name (*.domain)
    #    --no-ssl                      Plain HTTP only (port 80, no cert).
    #                                  Default serves BOTH http:// and https://.
    #
    #  Examples:
    #    attach myapp --cat=dev
    #    attach myapp --cat=dev --php=8.1
    #    attach myapp --cat=dev --js --port=5173
    #    attach myapp --cat=stag --js --port=3000
    #    attach myapp --cat=dev --python
    #    attach myapp --cat=dev --wildcard
    # ══════════════════════════════════════════════════════════════

    local VALID_CATEGORIES="dev stag study"
    local PROJECTS_BASE="${NEXA_PROJECTS_REAL:-/var/www/projects}"
    local CERTS_DIR="$HOME/.local/share/mkcert"

# ── Show help ─────────────────────────────────────────────────
if [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
        nexa_header "NOVA NEXA - ATTACH SITE"
        echo -e "\nUsage: ${YELLOW}attach${NC} <name> --cat=<category> [options]\n"

        echo -e "${YELLOW}Categories (required):${NC}"
        printf "  ${GREEN}%-15s${NC} %-40s\n" "--cat=dev" "~/projects/dev/<name>     → <name>.dev.test"
        printf "  ${YELLOW}%-15s${NC} %-40s\n" "--cat=stag" "~/projects/stag/<name> → <name>.stag.test"
        printf "  ${BLUE}%-15s${NC} %-40s\n" "--cat=study" "~/projects/study/<name>   → <name>.study.test"

        echo -e "\n${YELLOW}Options:${NC}"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--php=8.2" "Specify PHP version (default: 8.2)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--js" "JS project (uses reverse proxy instead of PHP-FPM)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--python" "Python project (reverse proxy mode, port 8000)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--django" "Django project (implies --python, port 8000)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--flask" "Flask project (implies --python, port 5000)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--fastapi" "FastAPI project (implies --python, port 8000)"
        printf "  ${WHITE}%-15s${NC} %-40s\n" "--port=XXXX" "Dev server port (default: 3000, Vite: 5173, Python: 8000)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--wildcard" "Wildcard SSL cert + server_name (*.domain)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--no-ssl" "Plain HTTP only (port 80, no cert). Default: both"

        echo -e "\n${CYAN}Examples:${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev --php=8.1${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev --js --port=5173${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=stag --js --port=3000${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev --python${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev --django${NC}"
        echo -e "  nexa > ${YELLOW}attach myapp --cat=dev --wildcard${NC}"
        echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}\n"
    return 0
fi

    # ── Ensure projects tree (/var/www/projects + ~/projects link) ────
    # Runs before the folder picker below so legacy ~/projects projects
    # are migrated into the real tree and appear in the picks.
    if ! ensure_projects_tree; then
        return 1
    fi

    # ── Interactive project resolution (TTY only) ─────────────────
    # No name given: pick an existing folder under ~/projects/<cat>/<n>
    # (its parent folder becomes the category), or type a name manually
    # (category picker follows). Non-TTY callers keep the original
    # name-required behaviour below.
    local PROJECT_NAME=""
    local PICKED_CATEGORY=""
    if [ -z "$1" ] && [ -t 0 ]; then
        local _opts=("Type a project name manually…")
        local _d
        for _d in "$PROJECTS_BASE"/*/*/; do
            [ -d "$_d" ] || continue
            _opts+=("$(basename "$(dirname "${_d%/}")")/$(basename "${_d%/}")")
        done

        local _pick=""
        if ! _pick=$(nexa_pick "Project: " "${_opts[@]}"); then
            echo "Cancelled."
            return 0
        fi

        case $_pick in
            "Type a project name manually…")
                read -p "Project name: " PROJECT_NAME
                [ -z "$PROJECT_NAME" ] && { echo "Cancelled."; return 0; }
                ;;
            */*)
                PICKED_CATEGORY="${_pick%%/*}"
                PROJECT_NAME="${_pick#*/}"
                ;;
        esac
    fi

    # ── Validate basic input ──────────────────────────────────────
    [ -z "$PROJECT_NAME" ] && PROJECT_NAME="$1"
    if [ -z "$PROJECT_NAME" ] || [[ "$PROJECT_NAME" == --* ]]; then
        echo -e "\n${RED}Error: Project name is required and cannot start with '--'${NC}"
        echo "Usage: attach <name> --cat=<category> [options]"
        echo "Example: attach myapp --cat=dev"
        return 1
    fi

    # PROJECT_NAME resolved above (arg, folder picker, or manual input)

    # ── Parse arguments ───────────────────────────────────────────
    local CATEGORY=""
    local PHP_VERSION="8.2"
    local IS_JS=false
    local IS_PY=false
    local PY_FRAMEWORK=""
    local DEV_PORT="3000"
    local WILDCARD=false
    local USE_SSL=true
    # Which settings were explicitly given as flags (their TUI picker,
    # if any, is then skipped — flags always win over the picker).
    local PHP_SET=false JS_SET=false PORT_SET=false WILDCARD_SET=false

    for arg in "$@"; do
        case $arg in
            --cat=*)      CATEGORY="${arg#*=}" ;;
            --php=*)      PHP_VERSION="${arg#*=}"; PHP_SET=true ;;
            --js)         IS_JS=true; JS_SET=true ;;
            --python)     IS_PY=true ;;
            --django)     IS_PY=true; PY_FRAMEWORK="django" ;;
            --flask)      IS_PY=true; PY_FRAMEWORK="flask" ;;
            --fastapi)    IS_PY=true; PY_FRAMEWORK="fastapi" ;;
            --port=*)     DEV_PORT="${arg#*=}"; PORT_SET=true ;;
            --wildcard)   WILDCARD=true; WILDCARD_SET=true ;;
            --no-ssl)     USE_SSL=false ;;
        esac
    done

    # Category from a picked folder (explicit --cat flag wins over it)
    if [ -z "$CATEGORY" ] && [ -n "$PICKED_CATEGORY" ]; then
        CATEGORY="$PICKED_CATEGORY"
    fi

    # ── Resolve category (interactive picker when missing + TTY) ───
    if [ -z "$CATEGORY" ] && [ -t 0 ]; then
        CATEGORY=$(nexa_pick "Category: " "dev" "stag" "study") || CATEGORY=""
    fi

    # ── Validate category ─────────────────────────────────────────
    if [ -z "$CATEGORY" ]; then
        echo ""
        echo "Error: --cat is required."
        echo "  --cat=dev | --cat=stag | --cat=study"
        echo ""
        echo "Example: attach $PROJECT_NAME --cat=dev"
        return 1
    fi

    if [[ ! " $VALID_CATEGORIES " =~ " $CATEGORY " ]]; then
        echo ""
        echo "Error: Invalid category '$CATEGORY'. Valid: dev, stag, study"
        return 1
    fi

    # ── Optional TUI settings (TTY only; skipped when flag given) ──
    # Flags always win: a setting already passed on the command line is
    # never asked about. Esc at an optional prompt keeps the default.
    if [ -t 0 ]; then
        local _opt=""

        if [ "$JS_SET" = false ]; then
            if _opt=$(nexa_pick "Mode: " "PHP (auto-detect Laravel / plain)" "JS (reverse proxy)" "Python (reverse proxy)"); then
                case $_opt in
                    "JS"*)   IS_JS=true ;;
                    "Python"*) IS_PY=true ;;
                esac
            fi
        fi

        # Python framework (port default + start instructions differ)
        if [ "$IS_PY" = true ] && [ -z "$PY_FRAMEWORK" ]; then
            if _opt=$(nexa_pick "Python framework: " "Django" "Flask" "FastAPI" "Vanilla Python"); then
                case $_opt in
                    Django*)  PY_FRAMEWORK="django" ;;
                    Flask*)   PY_FRAMEWORK="flask" ;;
                    FastAPI*) PY_FRAMEWORK="fastapi" ;;
                    *)        PY_FRAMEWORK="python" ;;
                esac
            fi
        fi

        if [ "$IS_JS" = true ]; then
            if [ "$PORT_SET" = false ]; then
                if _opt=$(nexa_pick "Dev server port: " "3000 — default" "5173 — Vite default" "Custom — type a port"); then
                    case $_opt in
                        "5173"*)   DEV_PORT=5173 ;;
                        "Custom"*)
                            local _custom_port=""
                            read -p "Port: " _custom_port
                            [[ "$_custom_port" =~ ^[0-9]+$ ]] && DEV_PORT="$_custom_port"
                            ;;
                        *)         DEV_PORT=3000 ;;
                    esac
                fi
            fi
        elif [ "$IS_PY" = true ]; then
            if [ "$PORT_SET" = false ]; then
                # Framework-aware default: Flask listens on 5000,
                # Django/FastAPI/vanilla on 8000.
                local _py_default=8000
                [ "$PY_FRAMEWORK" = "flask" ] && _py_default=5000
                if _opt=$(nexa_pick "Dev server port: " "${_py_default} — default" "Custom — type a port"); then
                    case $_opt in
                        "Custom"*)
                            local _custom_port=""
                            read -p "Port: " _custom_port
                            [[ "$_custom_port" =~ ^[0-9]+$ ]] && DEV_PORT="$_custom_port" || DEV_PORT=$_py_default
                            ;;
                        *) DEV_PORT=$_py_default ;;
                    esac
                else
                    DEV_PORT=$_py_default
                fi
            fi
        elif [ "$PHP_SET" = false ]; then
            if _opt=$(nexa_pick "PHP version: " "8.2 — default" "8.3" "8.4" "8.1" "7.4"); then
                PHP_VERSION="${_opt%% *}"
            fi
        fi

        if [ "$WILDCARD_SET" = false ] && [ "$USE_SSL" = true ]; then
            if _opt=$(nexa_pick "Wildcard SSL (*.domain)? " "No" "Yes — wildcard cert + server_name"); then
                case $_opt in "Yes"*) WILDCARD=true ;; esac
            fi
        fi
    fi

    # Non-interactive fallback: Python without an explicit port gets the
    # framework-aware default instead of the JS-oriented 3000.
    if [ "$IS_PY" = true ] && [ "$PORT_SET" = false ] && [ "$DEV_PORT" = "3000" ]; then
        if [ "$PY_FRAMEWORK" = "flask" ]; then DEV_PORT=5000; else DEV_PORT=8000; fi
    fi

    # ── Resolve paths & domain ────────────────────────────────────
    local PROJECT_DIR="$PROJECTS_BASE/$CATEGORY/$PROJECT_NAME"
    local DOMAIN="${PROJECT_NAME}.${CATEGORY}.test"
    local USER=$(whoami)

    # ── Check folder exists ───────────────────────────────────────
    if [ ! -d "$PROJECT_DIR" ]; then
        echo ""
        echo "Error: Folder not found: $PROJECT_DIR"
        echo ""
        echo "Make sure your project is at the correct path:"
        echo "  ~/projects/$CATEGORY/$PROJECT_NAME"
        return 1
    fi

    # ── Check domain not already configured ──────────────────────
    if [ -f "/etc/nginx/sites-available/${DOMAIN}.conf" ]; then
        echo ""
        echo "Error: Domain '$DOMAIN' is already configured."
        echo "  Config: /etc/nginx/sites-available/${DOMAIN}.conf"
        echo ""
        echo "To remove it first, run: del $DOMAIN"
        return 1
    fi

    # ── Detect web root ───────────────────────────────────────────
    # Laravel: has both public/ AND storage/ → use public/ as web root
    # Plain PHP with public/index.php: use public/
    # Everything else: use project root
    local WEB_ROOT="$PROJECT_DIR"
    local IS_LARAVEL=false

    if [ -d "$PROJECT_DIR/public" ] && [ -d "$PROJECT_DIR/storage" ]; then
        IS_LARAVEL=true
        WEB_ROOT="$PROJECT_DIR/public"
    elif [ -d "$PROJECT_DIR/public" ] && [ -f "$PROJECT_DIR/public/index.php" ]; then
        WEB_ROOT="$PROJECT_DIR/public"
    fi

    # ── Summary ───────────────────────────────────────────────────
    echo ""
    echo "════════════════════════════════════════"
    echo "  Attaching : $DOMAIN"
    echo "  Category  : $CATEGORY"
    echo "  Path      : $PROJECT_DIR"
    if [ "$IS_JS" = true ]; then
        echo "  Mode      : JS (reverse proxy → localhost:$DEV_PORT)"
    elif [ "$IS_PY" = true ]; then
        echo "  Mode      : Python${PY_FRAMEWORK:+ ($PY_FRAMEWORK)} (reverse proxy → localhost:$DEV_PORT)"
    elif [ "$IS_LARAVEL" = true ]; then
        echo "  Mode      : Laravel (PHP $PHP_VERSION)"
        echo "  Web root  : $WEB_ROOT"
    else
        echo "  Mode      : PHP $PHP_VERSION"
        echo "  Web root  : $WEB_ROOT"
    fi
    [ "$WILDCARD" = true ] && echo "  Wildcard : *.${DOMAIN} (cert + server_name)"
    [ "$USE_SSL" = false ] && echo "  SSL      : off (plain HTTP port 80)"
    echo "════════════════════════════════════════"
    echo ""

    # ── Set permissions ───────────────────────────────────────────
    sudo chown -R $USER:www-data "$PROJECT_DIR"
    sudo chmod -R 775 "$PROJECT_DIR"

    if [ "$IS_LARAVEL" = true ]; then
        chmod -R 775 "$PROJECT_DIR/storage"
        chmod -R 775 "$PROJECT_DIR/bootstrap/cache"
    fi

    # ══════════════════════════════════════════
    #  GENERATE SSL CERTIFICATE
    # ══════════════════════════════════════════
    mkdir -p "$CERTS_DIR"
    cd "$CERTS_DIR"
    if [ "$USE_SSL" = true ]; then
        if [ "$WILDCARD" = true ]; then
            generate_wildcard_cert "$DOMAIN" "$CERTS_DIR"
        else
            mkcert "$DOMAIN"
        fi
    else
        echo "  (No SSL — plain HTTP on port 80, no certificate)"
    fi

    # ══════════════════════════════════════════
    #  CREATE NGINX CONFIG & RELOAD SERVICES
    # ══════════════════════════════════════════
    if [ "$IS_JS" = true ] || [ "$IS_PY" = true ]; then
        generate_nginx_js_conf "$DOMAIN" "$DEV_PORT" "$CERTS_DIR" "$WILDCARD" "$USE_SSL"
        reload_web_services "" || return 1
    else
        generate_nginx_php_conf "$DOMAIN" "$WEB_ROOT" "$CERTS_DIR" "$PHP_VERSION" "$WILDCARD" "$USE_SSL"
        reload_web_services "$PHP_VERSION" || return 1
    fi

    # ══════════════════════════════════════════
    #  AUTO-UPDATE WINDOWS HOSTS FILE
    # ══════════════════════════════════════════
    HOSTS_MSG=$(update_windows_hosts "ADD" "$DOMAIN")

    # ══════════════════════════════════════════
    #  FINAL SUMMARY
    # ══════════════════════════════════════════
    echo ""
    echo "════════════════════════════════════════"
    echo "  ✓ Site attached successfully!"
    echo "════════════════════════════════════════"
    echo ""
    if [ "$USE_SSL" = true ]; then
        echo "  URL      : https://${DOMAIN}  (http://${DOMAIN} also works)"
    else
        echo "  URL      : http://${DOMAIN}  (plain HTTP, no SSL)"
    fi
    echo "  Category : $CATEGORY"
    echo "  Path     : ${PROJECT_DIR}"
    echo ""

    if [ "$IS_JS" = true ]; then
        echo "  ⚡ Start your dev server FIRST, on port ${DEV_PORT}:"
        echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
        echo "     npm run dev -- --host --port ${DEV_PORT}   # Vite (React/Vue)"
        echo "     npm run dev -- --port ${DEV_PORT}          # Next / Nuxt"
        echo "     PORT=${DEV_PORT} node index.js            # Express (if it reads PORT)"
        echo ""
        echo -e "  ${YELLOW}⚠ PORT MUST MATCH: your dev server must listen on port ${DEV_PORT}.${NC}"
        echo -e "  ${YELLOW}  Nginx proxies to 127.0.0.1:${DEV_PORT} — a different port = 502 Bad Gateway.${NC}"
        echo -e "  ${YELLOW}  Set the same port in your app (CLI flag, vite.config, .env, PORT env...).${NC}"
        echo ""
        if [ "$USE_SSL" = true ]; then
            echo "  Nginx forwards https://${DOMAIN} and http://${DOMAIN} → 127.0.0.1:${DEV_PORT}"
        else
            echo "  Nginx forwards http://${DOMAIN} → 127.0.0.1:${DEV_PORT}"
        fi
        echo ""
    elif [ "$IS_PY" = true ]; then
        echo "  ⚡ Start your dev server FIRST, on port ${DEV_PORT}:"
        echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
        echo "     source .venv/bin/activate"
        case $PY_FRAMEWORK in
            django)
                echo "     python manage.py runserver 0.0.0.0:${DEV_PORT}" ;;
            flask)
                echo "     flask run --host=0.0.0.0 --port ${DEV_PORT}" ;;
            fastapi)
                echo "     uvicorn main:app --host 0.0.0.0 --port ${DEV_PORT}" ;;
            python)
                echo "     python main.py" ;;
            *)
                echo "     python manage.py runserver 0.0.0.0:${DEV_PORT}     # Django"
                echo "     flask run --host=0.0.0.0 --port ${DEV_PORT}       # Flask"
                echo "     uvicorn main:app --host 0.0.0.0 --port ${DEV_PORT} # FastAPI"
                echo "     python main.py                                     # Vanilla Python" ;;
        esac
        echo ""
        echo -e "  ${YELLOW}⚠ PORT MUST MATCH: your dev server must listen on port ${DEV_PORT}.${NC}"
        echo -e "  ${YELLOW}  Nginx proxies to 127.0.0.1:${DEV_PORT} — a different port = 502 Bad Gateway.${NC}"
        echo -e "  ${YELLOW}  Set the same port in your app (CLI flag, .env, PORT env...).${NC}"
        echo ""
        if [ "$USE_SSL" = true ]; then
            echo "  Nginx forwards https://${DOMAIN} and http://${DOMAIN} → 127.0.0.1:${DEV_PORT}"
        else
            echo "  Nginx forwards http://${DOMAIN} → 127.0.0.1:${DEV_PORT}"
        fi
        echo ""
    fi

    echo "  $HOSTS_MSG"
    echo ""
}
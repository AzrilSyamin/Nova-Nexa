run_newsite() {
    # ══════════════════════════════════════════════════════════════
    #  new — Create a new PHP or JS project with SSL + Nginx + Hosts
    #
    #  Usage:
    #    new <name> --cat=<category> [options]
    #
    #  Categories (required):
    #    --cat=dev       ~/projects/dev/<name>     → https://<name>.dev.test
    #    --cat=stag      ~/projects/stag/<name> → https://<name>.stag.test
    #    --cat=study     ~/projects/study/<name>   → https://<name>.study.test
    #
    #  PHP options:
    #    (no flag)            Plain PHP project
    #    --laravel            Latest Laravel
    #    --laravel=9|10|11|12 Specific Laravel version
    #    --php=7.4|8.1|8.2|8.3|8.4
    #
    #  JS options:
    #    --react    React + Vite   (port 5173)
    #    --next     Next.js        (port 3000)
    #    --vue      Vue + Vite     (port 5173)
    #    --nuxt     Nuxt.js        (port 3000)
    #    --express  Express.js     (port 3000)
    #    --port=XXXX  Override dev port
    #
    #  Extra:
    #    --wildcard   Wildcard SSL cert + server_name (*.domain — every
    #                 subdomain resolves, nginx matches one level)
    #    --no-ssl     Plain HTTP only (port 80, no mkcert certificate).
    #                 Default serves BOTH http:// and https://.
    #
    #  Examples:
    #    new myapp --cat=dev --laravel=11
    #    new myapp --cat=study --react
    #    new myapp --cat=stag --next --port=3001
    #    new myapp --cat=dev --laravel=11 --wildcard
    # ══════════════════════════════════════════════════════════════

    local VALID_CATEGORIES="dev stag study"
    local PROJECTS_BASE="${NEXA_PROJECTS_REAL:-/var/www/projects}"
    local CERTS_DIR="$HOME/.local/share/mkcert"

    # ── Show help ─────────────────────────────────────────────────
    if [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
        nexa_header "NOVA NEXA - NEW SITE"
        echo -e "\nUsage: ${GREEN}new${NC} <name> --cat=<category> [options]\n"

        echo -e "${YELLOW}Categories (required):${NC}"
        printf "  ${GREEN}%-15s${NC} %-40s\n" "--cat=dev" "~/projects/dev/<name>     → <name>.dev.test"
        printf "  ${YELLOW}%-15s${NC} %-40s\n" "--cat=stag" "~/projects/stag/<name> → <name>.stag.test"
        printf "  ${BLUE}%-15s${NC} %-40s\n" "--cat=study" "~/projects/study/<name>   → <name>.study.test"

        echo -e "\n${YELLOW}PHP Options:${NC}"
        printf "  %-15s %-40s\n" "(no flag)" "Plain PHP project"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--laravel" "Install latest Laravel"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--laravel=11" "Install specific Laravel version"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--php=8.3" "Specify PHP version (default: 8.2)"

        echo -e "\n${YELLOW}JavaScript Options (Reverse Proxy):${NC}"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--react" "React + Vite   (port 5173)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--next" "Next.js        (port 3000)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--vue" "Vue + Vite     (port 5173)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--nuxt" "Nuxt.js        (port 3000)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--express" "Express.js     (port 3000)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--python" "Python (vanilla/Django/Flask/FastAPI) (port 8000, Flask 5000)"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--django" "Django project"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--flask" "Flask project"
        printf "  ${MAGENTA}%-15s${NC} %-40s\n" "--fastapi" "FastAPI project"
        printf "  ${WHITE}%-15s${NC} %-40s\n" "--port=XXXX" "Override development port manually"

        echo -e "\n${YELLOW}Extra Options:${NC}"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--wildcard" "Wildcard SSL cert + server_name (*.domain)"
        printf "  ${CYAN}%-15s${NC} %-40s\n" "--no-ssl" "Plain HTTP only (port 80, no cert). Default: both"

        echo -e "\n${CYAN}Examples:${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=dev --laravel=11 --php=8.3${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=study --react${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=stag --next --port=3001${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=dev --laravel=11 --wildcard${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=dev --django${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=dev --flask${NC}"
        echo -e "  nexa > ${GREEN}new myapp --cat=dev --fastapi${NC}"
        echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}\n"
        return 0
    fi

    # ── Interactive name prompt (bare 'new' on a TTY) ────────────
    # Mirrors attach: no name given → ask for one; the category and
    # project-type pickers below then engage automatically.
    # Non-TTY callers keep the original name-required error.
    local PROJECT_NAME=""
    if [ -z "$1" ] && [ -t 0 ]; then
        read -p "Project name: " PROJECT_NAME
        [ -z "$PROJECT_NAME" ] && { echo "Cancelled."; return 0; }
    fi
    [ -z "$PROJECT_NAME" ] && PROJECT_NAME="$1"

    # ── Validate basic input ──────────────────────────────────────
    if [ -z "$PROJECT_NAME" ] || [[ "$PROJECT_NAME" == --* ]]; then
        echo -e "\n${RED}Error: Project name is required and cannot start with '--'${NC}"
        echo "Usage: new <name> --cat=<category> [options]"
        echo "Example: new myapp --cat=dev"
        return 1
    fi

    # ── Parse arguments ───────────────────────────────────────────
    local CATEGORY=""
    local LARAVEL=false
    local LARAVEL_VERSION=""
    local PHP_VERSION="8.2"
    local JS_FRAMEWORK=""
    local PY_FRAMEWORK=""
    local DEV_PORT=""
    local WILDCARD=false
    local USE_SSL=true

    for arg in "$@"; do
        case $arg in
            --cat=*)         CATEGORY="${arg#*=}" ;;
            --laravel)       LARAVEL=true ;;
            --laravel=*)     LARAVEL=true; LARAVEL_VERSION="${arg#*=}" ;;
            --php=*)         PHP_VERSION="${arg#*=}" ;;
            --react)         JS_FRAMEWORK="react" ;;
            --next)          JS_FRAMEWORK="next" ;;
            --vue)           JS_FRAMEWORK="vue" ;;
            --nuxt)          JS_FRAMEWORK="nuxt" ;;
            --express)       JS_FRAMEWORK="express" ;;
            --python)        PY_FRAMEWORK="python" ;;
            --django)        PY_FRAMEWORK="django" ;;
            --flask)         PY_FRAMEWORK="flask" ;;
            --fastapi)       PY_FRAMEWORK="fastapi" ;;
            --port=*)        DEV_PORT="${arg#*=}" ;;
            --wildcard)      WILDCARD=true ;;
            --no-ssl)        USE_SSL=false ;;
        esac
    done

    # ── Resolve category (interactive picker when missing + TTY) ───
    # Only engage interactively when stdin is a terminal (REPL use).
    # In pipes/scripts the original error behaviour below is preserved.
    if [ -z "$CATEGORY" ] && [ -t 0 ]; then
        CATEGORY=$(nexa_pick "Category: " "dev" "stag" "study") || CATEGORY=""
    fi

    # ── Validate category ─────────────────────────────────────────
    if [ -z "$CATEGORY" ]; then
        echo ""
        echo "Error: --cat is required."
        echo ""
        echo "  --cat=dev      Active development"
        echo "  --cat=stag     Staging / pre-production"
        echo "  --cat=study    Learning & experiments"
        echo ""
        echo "Example: new $PROJECT_NAME --cat=dev"
        return 1
    fi

    if [[ ! " $VALID_CATEGORIES " =~ " $CATEGORY " ]]; then
        echo ""
        echo "Error: Invalid category '$CATEGORY'."
        echo "Valid options: dev, stag, study"
        return 1
    fi

    # ── Interactive type picker (TTY only, no type flag given) ─────
    # "php" is first and equals the previous default (plain PHP site),
    # so existing `new name --cat=dev` REPL usage just gains one prompt.
    if [ "$LARAVEL" = false ] && [ -z "$JS_FRAMEWORK" ] && [ -z "$PY_FRAMEWORK" ] && [ -t 0 ]; then
        local _type=""
        if _type=$(nexa_pick "Project type: " \
                "php — Plain PHP site" \
                "laravel — Latest Laravel" \
                "laravel11 — Laravel 11" \
                "react — React + Vite (5173)" \
                "vue — Vue + Vite (5173)" \
                "next — Next.js (3000)" \
                "nuxt — Nuxt.js (3000)" \
                "express — Express.js (3000)" \
                "python — Vanilla Python (8000)" \
                "django — Django (8000)" \
                "flask — Flask (5000)" \
                "fastapi — FastAPI (8000)"); then
            case $_type in
                "laravel11"*) LARAVEL=true; LARAVEL_VERSION="11" ;;
                "laravel"*)   LARAVEL=true ;;
                "react"*)     JS_FRAMEWORK="react" ;;
                "vue"*)       JS_FRAMEWORK="vue" ;;
                "next"*)      JS_FRAMEWORK="next" ;;
                "nuxt"*)      JS_FRAMEWORK="nuxt" ;;
                "express"*)   JS_FRAMEWORK="express" ;;
                "python"*)    PY_FRAMEWORK="python" ;;
                "django"*)    PY_FRAMEWORK="django" ;;
                "flask"*)     PY_FRAMEWORK="flask" ;;
                "fastapi"*)   PY_FRAMEWORK="fastapi" ;;
                "php"*)       : ;;
            esac
        fi
    fi

    # ── Resolve dev port (JS picker when TTY, no --port given) ───
    # The picker only chooses the nginx upstream port; the project
    # itself must still be run on the same port (see final summary).
    # Esc/invalid input keeps the framework default set below.
    if [ -n "$JS_FRAMEWORK" ] && [ -z "$DEV_PORT" ] && [ -t 0 ]; then
        local _defport=3000
        case $JS_FRAMEWORK in react|vue) _defport=5173 ;; esac
        local _altport=5173
        [ "$_defport" = 5173 ] && _altport=3000
        local _popt=""
        if _popt=$(nexa_pick "Dev server port: " \
                "${_defport} — default" \
                "${_altport} — common alternative" \
                "Custom — type a port"); then
            case $_popt in
                "Custom"*)
                    local _cport=""
                    read -p "Port: " _cport
                    [[ "$_cport" =~ ^[0-9]+$ ]] && DEV_PORT="$_cport"
                    ;;
                *) DEV_PORT="${_popt%% *}" ;;
            esac
        fi
    fi

    # Python port picker (same idea as JS above): useful when running two
    # projects at once and the default port is already taken.
    if [ -n "$PY_FRAMEWORK" ] && [ -z "$DEV_PORT" ] && [ -t 0 ]; then
        local _pyport=8000
        [ "$PY_FRAMEWORK" = "flask" ] && _pyport=5000
        local _pypopt=""
        if _pypopt=$(nexa_pick "Dev server port: " \
                "${_pyport} — default" \
                "Custom — type a port"); then
            case $_pypopt in
                "Custom"*)
                    local _pycport=""
                    read -p "Port: " _pycport
                    [[ "$_pycport" =~ ^[0-9]+$ ]] && DEV_PORT="$_pycport"
                    ;;
                *) DEV_PORT="$_pyport" ;;
            esac
        fi
    fi

    # ── Ensure projects tree (/var/www/projects + ~/projects link) ────
    if ! ensure_projects_tree; then
        return 1
    fi

    # ── Resolve paths & domain ────────────────────────────────────
    local PROJECT_DIR="$PROJECTS_BASE/$CATEGORY/$PROJECT_NAME"
    local DOMAIN="${PROJECT_NAME}.${CATEGORY}.test"
    local USER=$(whoami)

    # ── Set default dev port ──────────────────────────────────────
    if [ -n "$JS_FRAMEWORK" ] && [ -z "$DEV_PORT" ]; then
        case $JS_FRAMEWORK in
            react|vue)         DEV_PORT=5173 ;;
            next|nuxt|express) DEV_PORT=3000 ;;
        esac
    fi
    if [ -n "$PY_FRAMEWORK" ] && [ -z "$DEV_PORT" ]; then
        [ "$PY_FRAMEWORK" = "flask" ] && DEV_PORT=5000 || DEV_PORT=8000
    fi

    # ── Check project doesn't already exist ──────────────────────
    if [ -d "$PROJECT_DIR" ]; then
        echo ""
        echo "Error: Project '$PROJECT_NAME' already exists at $PROJECT_DIR"
        return 1
    fi

    # ── Ensure category directory exists ─────────────────────────
    mkdir -p "$PROJECTS_BASE/$CATEGORY"

    # ── Summary ───────────────────────────────────────────────────
    echo ""
    echo "═══════════════════════════════════════"
    echo "  Creating : $DOMAIN"
    echo "  Category : $CATEGORY"
    echo "  Path     : $PROJECT_DIR"
    if [ -n "$JS_FRAMEWORK" ]; then
        echo "  Framework: $JS_FRAMEWORK"
        echo "  Dev port : $DEV_PORT"
    elif [ -n "$PY_FRAMEWORK" ]; then
        echo "  Framework: $PY_FRAMEWORK"
        echo "  Dev port : $DEV_PORT"
    else
        echo "  PHP      : $PHP_VERSION"
        if [ "$LARAVEL" = true ]; then
            [ -n "$LARAVEL_VERSION" ] && echo "  Laravel  : ${LARAVEL_VERSION}.x" || echo "  Laravel  : latest"
        else
            echo "  Type     : Plain PHP"
        fi
    fi
    [ "$WILDCARD" = true ] && echo "  Wildcard : *.${DOMAIN} (cert + server_name)"
    [ "$USE_SSL" = false ] && echo "  SSL      : off (plain HTTP port 80)"
    echo "═══════════════════════════════════════"
    echo ""

# ══════════════════════════════════════════
#  CREATE PROJECT
# ══════════════════════════════════════════

if [ -n "$JS_FRAMEWORK" ]; then

    cd "$PROJECTS_BASE/$CATEGORY"

    case $JS_FRAMEWORK in
        react)
            echo "Creating React + Vite project..."
            npm create vite@latest $PROJECT_NAME -- --template react
            ;;
        next)
            echo "Creating Next.js project..."
            npx create-next-app@latest $PROJECT_NAME --yes
            ;;
        vue)
            echo "Creating Vue + Vite project..."
            npm create vite@latest $PROJECT_NAME -- --template vue
            ;;
        nuxt)
            echo "Creating Nuxt.js project..."
            npx nuxi@latest init $PROJECT_NAME
            ;;
        express)
            echo "Creating Express.js project..."
            mkdir -p $PROJECT_NAME && cd $PROJECT_NAME
            npm init -y
            npm install express
            cat > index.js << 'EXPRESSEOF'
const express = require('express')
const app = express()
const port = process.env.PORT || 3000

app.use(express.json())

app.get('/', (req, res) => {
  res.json({
    message: 'Express server is running!',
    domain: process.env.DOMAIN || 'localhost'
  })
})

app.listen(port, () => {
  console.log(`Server running at http://localhost:${port}`)
})
EXPRESSEOF
            cd ..
            ;;
    esac

    if [ $? -ne 0 ]; then
        echo "Error: Failed to create $JS_FRAMEWORK project"
        return 1
    fi

    if [ "$JS_FRAMEWORK" != "express" ]; then
        cd "$PROJECT_DIR" && npm install
    fi

    local WEB_ROOT="$PROJECT_DIR"

    elif [ -n "$PY_FRAMEWORK" ]; then

        cd "$PROJECTS_BASE/$CATEGORY"
        mkdir -p "$PROJECT_NAME" && cd "$PROJECT_NAME"
        python3 -m venv .venv
        # Use the venv's binaries directly instead of 'source activate':
        # activation leaks into the caller shell and never deactivates.
        local VPY="$PWD/.venv/bin/python"

        # Ensure pip is available in venv
        # Debian/Ubuntu python3 may not include pip in venv
        if ! "$VPY" -m pip --version >/dev/null 2>&1; then
            echo -e "  ${YELLOW}Installing pip in venv...${NC}"
            curl -sSL https://bootstrap.pypa.io/get-pip.py -o /tmp/get-pip.py 2>/dev/null || {
                echo -e "  ${RED}⚠ Could not download pip installer${NC}"
                return 1
            }
            "$VPY" /tmp/get-pip.py 2>/dev/null || {
                echo -e "  ${RED}⚠ pip installation failed${NC}"
                return 1
            }
            rm -f /tmp/get-pip.py
        fi

        case $PY_FRAMEWORK in
            django)
                echo "Installing Django..."
                "$VPY" -m pip install django
                if [ $? -ne 0 ]; then
                    echo "Error: Failed to install Django"
                    return 1
                fi
                "$VPY" -m django startproject core .
                if [ $? -ne 0 ]; then
                    echo "Error: Failed to create Django project"
                    return 1
                fi
                ;;
            flask)
                echo "Installing Flask..."
                "$VPY" -m pip install flask
                if [ $? -ne 0 ]; then
                    echo "Error: Failed to install Flask"
                    return 1
                fi
                cat > app.py << FLASKEOF
from flask import Flask
app = Flask(__name__)

@app.route('/')
def hello():
    return {'message': 'Flask server is running!'}

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=${DEV_PORT})
FLASKEOF
                echo "flask" > requirements.txt
                ;;
            fastapi)
                echo "Installing FastAPI + Uvicorn..."
                "$VPY" -m pip install fastapi uvicorn
                if [ $? -ne 0 ]; then
                    echo "Error: Failed to install FastAPI/Uvicorn"
                    return 1
                fi
                cat > main.py << 'FASTAPIEOF'
from fastapi import FastAPI
app = FastAPI()

@app.get('/')
def hello():
    return {'message': 'FastAPI server is running!'}
FASTAPIEOF
                echo -e "fastapi\nuvicorn" > requirements.txt
                ;;
            python|*)
                cat > main.py << PYEOF
from http.server import HTTPServer, BaseHTTPRequestHandler
import json

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.end_headers()
        self.wfile.write(json.dumps({'message': 'Python server is running!'}).encode())

HTTPServer(('0.0.0.0', ${DEV_PORT}), Handler).serve_forever()
PYEOF
                ;;
        esac

        # Verify project was created successfully
        if [ ! -f "$PROJECT_DIR/manage.py" ] && [ ! -f "$PROJECT_DIR/app.py" ] && [ ! -f "$PROJECT_DIR/main.py" ]; then
            echo "Error: Python project files were not created"
            return 1
        fi

        cd "$PROJECTS_BASE/$CATEGORY"

        local WEB_ROOT="$PROJECT_DIR"
        # Keep the port resolved earlier (--port / picker / default) so the
        # scaffolded app, nginx proxy and instructions all agree.
        [ -z "$DEV_PORT" ] && { [ "$PY_FRAMEWORK" = "flask" ] && DEV_PORT=5000 || DEV_PORT=8000; }

    elif [ "$LARAVEL" = true ]; then

        cd "$PROJECTS_BASE/$CATEGORY"
        if [ -n "$LARAVEL_VERSION" ]; then
            composer create-project laravel/laravel:^$LARAVEL_VERSION $PROJECT_NAME
        else
            composer create-project laravel/laravel $PROJECT_NAME
        fi

        if [ $? -ne 0 ]; then
            echo "Error: Failed to create Laravel project"
            return 1
        fi

        local WEB_ROOT="$PROJECT_DIR/public"

    else

        mkdir -p "$PROJECT_DIR"
        echo "<?php phpinfo();" > "$PROJECT_DIR/index.php"
        local WEB_ROOT="$PROJECT_DIR"

    fi

    # ── Set permissions ───────────────────────────────────────────
    sudo chown -R $USER:www-data "$PROJECT_DIR"
    sudo chmod -R 775 "$PROJECT_DIR"

    if [ "$LARAVEL" = true ]; then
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

    if [ -n "$JS_FRAMEWORK" ] || [ -n "$PY_FRAMEWORK" ]; then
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
    echo "  ✓ Project created successfully!"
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

        if [ -n "$JS_FRAMEWORK" ]; then
            echo "  ⚡ Start your dev server FIRST, on port ${DEV_PORT}:"
            echo ""
            case $JS_FRAMEWORK in
                react|vue)
                    echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
                    echo "     npm run dev -- --host --port ${DEV_PORT}"
                    ;;
                next|nuxt)
                    echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
                    echo "     npm run dev -- --port ${DEV_PORT}"
                    ;;
                express)
                    echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
                    echo "     PORT=${DEV_PORT} node index.js"
                    ;;
            esac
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
        elif [ -n "$PY_FRAMEWORK" ]; then
            echo "  ⚡ Start your dev server FIRST, on port ${DEV_PORT}:"
            echo "     cd ~/projects/$CATEGORY/$PROJECT_NAME"
            case $PY_FRAMEWORK in
                django)
                    echo "     source .venv/bin/activate"
                    echo "     python manage.py runserver 0.0.0.0:${DEV_PORT}"
                    ;;
                flask)
                    echo "     source .venv/bin/activate"
                    echo "     flask run --host=0.0.0.0 --port ${DEV_PORT}"
                    ;;
                fastapi)
                    echo "     source .venv/bin/activate"
                    echo "     uvicorn main:app --host 0.0.0.0 --port ${DEV_PORT}"
                    ;;
                python|*)
                    echo "     source .venv/bin/activate"
                    echo "     python main.py"
                    ;;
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
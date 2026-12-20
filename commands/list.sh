show_list() {

    # Function to list sites (with clickable domain hyperlinks via OSC 8)
    list_sites() {
        # OSC 8 escape sequences for clickable hyperlinks in modern terminals
        # kitty, iTerm2, Windows Terminal, VS Code terminal, Linux GNOME Terminal
        # Start: ESC]8;;URL ESC\  End: ESC]8;; ESC\
        local LINK_START=$'\e]8;;'
        local LINK_END=$'\e]8;;'
        local ST=$'\e\\'

        clear
        echo -e "${BLUE}=================================================================================${NC}"
        printf "${BLUE}%-20s %-30s %-10s %-10s %-10s${NC}\n" "PROJECT" "DOMAIN" "CATEGORY" "PORT/VER" "TYPE"
        echo -e "${BLUE}=================================================================================${NC}"

        for file in /etc/nginx/sites-available/*.conf; do
            [ -e "$file" ] || continue
            # Strip the trailing .test + category suffix only (anchored), so
            # a project name containing "test"/"dev"/... is never mangled.
            local PROJECT
            PROJECT=$(basename "$file" .conf)
            local _suf
            for _suf in .test .staging .stag .dev .study; do
                PROJECT=${PROJECT%$_suf}
            done
            local DOMAIN=$(grep "server_name" "$file" | head -n 1 | awk '{print $2}' | tr -d ';')

            # Extract CATEGORY from domain: format is <name>.<cat>.test
            # (taken from the end so dotted project names still work)
            local CATEGORY=$(echo "$DOMAIN" | awk -F. '{print $(NF-1)}')

            local TYPE PORT COLOR
            if grep -q "proxy_pass" "$file"; then
                TYPE="JS"; COLOR=$GREEN
                PORT=$(grep "proxy_pass" "$file" | head -n 1 | grep -oP '127\.0\.0\.1:\K[0-9]+')
                # Python projects use proxy_pass too; tell them apart by the
                # .venv folder that new/attach creates for them.
                local _parts=(${DOMAIN//./ })
                local _folder="${NEXA_PROJECTS_REAL:-/var/www/projects}/${_parts[1]}/${_parts[0]}"
                if [ -d "$_folder/.venv" ]; then TYPE="Python"; COLOR=$MAGENTA; fi
            elif grep -q "fastcgi_pass" "$file"; then
                TYPE="PHP"; COLOR=$YELLOW
                PORT=$(grep -oE "php[0-9.]+" "$file" | head -n 1 | sed 's/php//')
            else
                TYPE="Static"; PORT="-"; COLOR=$NC
            fi

            # Pad domain to 30 chars so the column width is consistent
            local DOMAIN_PADDED=$(printf "%-30s" "$DOMAIN")

            # Print PROJECT column (fixed 20)
            printf "%-20s " "$PROJECT"
            # Print DOMAIN column: clickable link whose visible text is the
            # padded domain (30 chars), so subsequent columns align
            # Use %s format specifiers to avoid printf interpreting backslash
            # escapes in ST when followed by domain text (e.g. \a, \b)
            printf "%s%s%s%s%s%s" "$LINK_START" "https://$DOMAIN" "$ST" "$DOMAIN_PADDED" "$LINK_END" "$ST"
            # Print CATEGORY column (10 chars, plain)
            printf " %-10s " "$CATEGORY"
            # Print PORT (colored by TYPE) and TYPE columns
            printf "${COLOR}%-10s${NC} %-10s\n" "$PORT" "$TYPE"
        done
        echo -e "${BLUE}=================================================================================${NC}"
        echo -e "Available commands: ${GREEN}new${NC} | ${YELLOW}attach${NC} | ${RED}del${NC} | ${CYAN}settings${NC} | ${WHITE}menu${NC} | help | exit"
    }
    list_sites
}

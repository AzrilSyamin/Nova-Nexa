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
            local PROJECT=$(basename "$file" .conf | sed 's/.test//' | sed 's/.staging//' | sed 's/.dev//' | sed 's/.study//')
            local DOMAIN=$(grep "server_name" "$file" | head -n 1 | awk '{print $2}' | tr -d ';')

            # Extract CATEGORY from domain: format is <name>.<cat>.test
            local CATEGORY=$(echo "$DOMAIN" | awk -F. '{print $2}')

            if grep -q "proxy_pass" "$file"; then
                local TYPE="JS"; COLOR=$GREEN
                local PORT=$(grep "proxy_pass" "$file" | head -n 1 | grep -oP '127\.0\.0\.1:\K[0-9]+')
            elif grep -q "fastcgi_pass" "$file"; then
                local TYPE="PHP"; COLOR=$YELLOW
                local PORT=$(grep -oE "php[0-9.]+" "$file" | head -n 1 | sed 's/php//')
            else
                local TYPE="Static"; PORT="-"; COLOR=$NC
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

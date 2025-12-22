# =============================================================================
# HISTORY ANALYZER - Shell history analysis and search utilities
# =============================================================================

# Main history stats
history-stats() {
    local count=${1:-20}
    echo "Top $count Most Used Commands:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ -f ${HISTFILE:-~/.zsh_history} ]]; then
        /bin/cat ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | awk '{print $1}' | \
            /usr/bin/grep -v "^$" | sort | uniq -c | sort -rn | head -n "$count" | nl
    else
        echo "No history file found"
    fi
}

# Show history for specific command
history-for() {
    local tool="$1"
    local count=${2:-15}
    [[ -z "$tool" ]] && { echo "Usage: history-for <command> [count]"; return 1; }

    echo "History for: $tool (last $count)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ -f ${HISTFILE:-~/.zsh_history} ]]; then
        /usr/bin/grep " $tool " ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | tail -n "$count"
    fi
}

# Search history with pattern
history-search() {
    local query="$1"
    local max=${2:-50}
    [[ -z "$query" ]] && { echo "Usage: history-search <query> [max_results]"; return 1; }

    echo "Searching for: '$query' (last $max matches)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ -f ${HISTFILE:-~/.zsh_history} ]]; then
        /usr/bin/grep -i "$query" ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | tail -n "$max"
    fi
}

# Show recent commands
history-recent() {
    local count=${1:-50}
    echo "Recent Commands (last $count):"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ -f ${HISTFILE:-~/.zsh_history} ]]; then
        tail -n "$count" ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | nl
    fi
}

# History growth stats
history-growth() {
    echo "History Statistics:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ -f ${HISTFILE:-~/.zsh_history} ]]; then
        local total=$(wc -l < ${HISTFILE:-~/.zsh_history} | tr -d ' ')
        local unique=$(/bin/cat ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | awk '{print $1}' | sort -u | wc -l | tr -d ' ')
        local size=$(du -h ${HISTFILE:-~/.zsh_history} | awk '{print $1}')

        echo "Total commands: $total"
        echo "Unique commands: $unique"
        echo "History file size: $size"
    fi
}

# Interactive history browser with fzf
history-browse() {
    command -v fzf &>/dev/null || { echo "fzf not installed"; return 1; }
    [[ ! -f ${HISTFILE:-~/.zsh_history} ]] && { echo "No history file found"; return 1; }

    local selected=$(/bin/cat ${HISTFILE:-~/.zsh_history} | cut -d';' -f2- | \
        fzf --tac --no-sort --height 40% --reverse \
        --preview 'echo {}' \
        --preview-window up:3:wrap \
        --bind 'ctrl-y:execute-silent(echo {} | pbcopy)+abort')

    if [[ -n "$selected" ]]; then
        echo "Selected: $selected"
        echo -n "Execute? (y/N): "
        read -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            eval "$selected"
        else
            echo "$selected" | pbcopy
            echo "Copied to clipboard"
        fi
    fi
}

# Aliases
alias hs='history-stats'
alias hf='history-for'
alias hr='history-recent'
alias hb='history-browse'

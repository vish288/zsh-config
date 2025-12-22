# =============================================================================
# PRODUCTIVITY FUNCTIONS - Notes, todos, bookmarks, archives
# =============================================================================

# Note: extract() provided by OMZ extract plugin if using oh-my-zsh
# Standalone extract function for non-OMZ setups
if ! type extract &>/dev/null; then
    extract() {
        [[ ! -f "$1" ]] && { echo "'$1' is not a valid file"; return 1; }
        case $1 in
            *.tar.bz2) tar xjf "$1" ;;
            *.tar.gz)  tar xzf "$1" ;;
            *.tar.xz)  tar xJf "$1" ;;
            *.bz2)     bunzip2 "$1" ;;
            *.rar)     unrar e "$1" ;;
            *.gz)      gunzip "$1" ;;
            *.tar)     tar xf "$1" ;;
            *.tbz2)    tar xjf "$1" ;;
            *.tgz)     tar xzf "$1" ;;
            *.zip)     unzip "$1" ;;
            *.Z)       uncompress "$1" ;;
            *.7z)      7z x "$1" ;;
            *)         echo "'$1' cannot be extracted via extract()" ;;
        esac
    }
fi

# Quick notes with timestamps
note() {
    local note_file="$HOME/.notes.txt"
    if [[ -z "$1" ]]; then
        [[ -f "$note_file" ]] && tail -20 "$note_file" || echo "No notes. Usage: note <message>"
    else
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$note_file"
        echo "Note saved"
    fi
}

# Simple TODO list
todo() {
    local todo_file="$HOME/.todo.txt"
    case "$1" in
        add|a) shift; echo "[ ] $*" >> "$todo_file"; echo "Added" ;;
        done|d) [[ -f "$todo_file" ]] && sed -i '' "s/\[ \] ${2//\//\\/}/[x] ${2//\//\\/}/" "$todo_file"; echo "Done" ;;
        list|l|"") [[ -f "$todo_file" ]] && /bin/cat "$todo_file" || echo "No TODOs. Usage: todo add <task>" ;;
        clear|c) [[ -f "$todo_file" ]] && rm "$todo_file"; echo "Cleared" ;;
        *) echo "Usage: todo [add|done|list|clear] <message>" ;;
    esac
}

# Directory bookmarks
bookmark() {
    local bookmark_file="$HOME/.bookmarks"
    case "$1" in
        add|a) echo "$2=$(pwd)" >> "$bookmark_file"; echo "Bookmarked '$(pwd)' as '$2'" ;;
        list|l|"") [[ -f "$bookmark_file" ]] && /bin/cat "$bookmark_file" || echo "No bookmarks" ;;
        go|g) local path=$(/usr/bin/grep "^$2=" "$bookmark_file" 2>/dev/null | cut -d= -f2); [[ -n "$path" ]] && cd "$path" || echo "Not found: $2" ;;
        del|d) [[ -f "$bookmark_file" ]] && sed -i '' "/^$2=/d" "$bookmark_file"; echo "Deleted '$2'" ;;
        *) echo "Usage: bookmark [add <name>|go <name>|list|del <name>]" ;;
    esac
}
alias bm='bookmark go'

# FZF file editor
fe() {
    command -v fzf &>/dev/null || { echo "fzf not installed"; return 1; }
    local file
    file=$(fzf --height 40% --reverse) && ${EDITOR:-code} "$file"
}

# FZF process killer (default SIGTERM for graceful shutdown)
fkill() {
    command -v fzf &>/dev/null || { echo "fzf not installed"; return 1; }
    local pid
    pid=$(ps -ef | sed 1d | fzf -m | awk '{print $2}')
    [[ -n "$pid" ]] && echo "$pid" | xargs kill -${1:-15}
}

# Note: mkcd() defined in functions/core.zsh

# ESC-ESC to prefix command with sudo
sudo-command-line() {
    [[ -z $BUFFER ]] && zle up-history
    [[ $BUFFER != sudo\ * ]] && BUFFER="sudo $BUFFER"
    zle end-of-line
}
zle -N sudo-command-line
bindkey '\e\e' sudo-command-line

# =============================================================================
# CORE ALIASES - Essential system shortcuts
# =============================================================================

# File listing (eza if available, fallback to ls)
if command -v eza &>/dev/null; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -l --icons --group-directories-first --git'
    alias la='eza -la --icons --group-directories-first --git'
    alias lt='eza --tree --icons --level=3'
    alias lz='eza -la --icons --sort=size --reverse'
    alias lr='eza -la --icons --sort=modified --reverse'
else
    alias ll='ls -alF'
    alias la='ls -A'
    alias lt='ls -altr'
    alias lss='ls -alhS'
fi

# Navigation
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'
alias -- -='cd -'

# System shortcuts
alias reload='source ~/.zshrc && echo "🔄 .zshrc reloaded!"'
alias cl='clear'
alias h='history'
alias j='jobs'

# Safety aliases
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
alias mkdir='mkdir -pv'

# System information (macOS optimized)
alias df='df -h'
alias du='du -h'
alias mem='vm_stat'
alias cpu='top -l 1 | head -n 10'

# Network (macOS compatible)
alias ping='ping -c 5'
# Note: ports() and myip() functions in system.zsh provide more detail

# Quick editors
alias v='vim'
alias nano='nano -c'

# Productivity
alias wget='wget -c'
alias json='jq .'

# Modern CLI replacements (if installed)
command -v bat &>/dev/null && alias cat='bat --style=numbers,changes'
command -v rg &>/dev/null && alias grep='rg --smart-case'
command -v fd &>/dev/null && alias find='fd'
command -v procs &>/dev/null && alias ps='procs'

# Network utilities
alias ip='curl -s ipinfo.io | jq'
alias localip='ipconfig getifaddr en0'
# Note: ports() function defined in functions/system.zsh

# macOS utilities
alias showHidden='defaults write com.apple.finder AppleShowAllFiles YES; killall Finder'
alias hideHidden='defaults write com.apple.finder AppleShowAllFiles NO; killall Finder'
alias copyPath='pwd | pbcopy'

# Homebrew
alias brewdump='brew bundle dump --force --describe'
alias brewinstall='brew bundle install'
alias brewclean='brew cleanup --prune=all && brew autoremove'

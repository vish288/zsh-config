# =============================================================================
# ZSH CONFIGURATION - Optimized & Clean
# =============================================================================

# =============================================================================
# PERFORMANCE OPTIMIZATIONS
# =============================================================================

HISTSIZE=50000
SAVEHIST=50000
HISTFILE=~/.zsh_history
setopt HIST_VERIFY SHARE_HISTORY APPEND_HISTORY INC_APPEND_HISTORY
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE
setopt HIST_SAVE_NO_DUPS HIST_REDUCE_BLANKS HIST_FCNTL_LOCK

setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT

# =============================================================================
# PATH CONFIGURATION (minimal - most tools via mise)
# =============================================================================

# JetBrains Toolbox scripts
[[ -d "$HOME/Library/Application Support/JetBrains/Toolbox/scripts" ]] && \
    export PATH="$PATH:$HOME/Library/Application Support/JetBrains/Toolbox/scripts"

# =============================================================================
# VERSION MANAGER (mise handles: node, python, pnpm, java, gcloud, lazygit)
# Lazy-loaded for faster shell startup (~100-200ms savings)
# =============================================================================

_mise_activated=0
_activate_mise() {
    (( _mise_activated )) && return
    command -v mise &>/dev/null && eval "$(mise activate zsh)"
    _mise_activated=1
}
# Wrap common mise-managed commands to trigger lazy activation
for _cmd in node npm npx pnpm yarn python python3 pip3 ruby gem java javac gradle gcloud lazygit; do
    eval "$_cmd() { _activate_mise; unset -f $_cmd; command $_cmd \"\$@\"; }"
done
unset _cmd

# =============================================================================
# SSH AGENT (1Password)
# =============================================================================

export SSH_AUTH_SOCK="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

# Fallback to system SSH agent if 1Password socket unavailable
if [[ ! -S "$SSH_AUTH_SOCK" ]]; then
    unset SSH_AUTH_SOCK
    eval "$(ssh-agent -s)" >/dev/null 2>&1
    ssh-add --apple-use-keychain 2>/dev/null || true
fi

# =============================================================================
# MODULAR CONFIGURATION LOADING
# =============================================================================

# Powerlevel10k instant prompt (must be first)
source ~/.config/zsh/plugins/powerlevel10k.zsh

# Oh My Zsh and plugins
source ~/.config/zsh/plugins/oh-my-zsh.zsh

# Modern tools (zoxide, fzf)
source ~/.config/zsh/plugins/modern-tools.zsh

# Aliases
for f in ~/.config/zsh/aliases/*.zsh; do [[ -f "$f" ]] && source "$f"; done

# Functions
for f in ~/.config/zsh/functions/*.zsh; do [[ -f "$f" ]] && source "$f"; done

# Secrets. secrets/ is gitignored, so it can be empty or missing; (N) makes an
# empty match expand to nothing instead of printing "no matches found".
for f in ~/.config/zsh/secrets/*.zsh(N); do [[ -f "$f" ]] && source "$f"; done

# Claude Code aliases
[[ -f ~/.zshrc_claude_aliases ]] && source ~/.zshrc_claude_aliases

# =============================================================================
# SECURITY
# =============================================================================

umask 022

# =============================================================================
# USER LOCAL CUSTOMIZATIONS
# =============================================================================
# Add your personal settings to ~/.zshrc.local (preserved across updates)

[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local

# =============================================================================
# WELCOME (repo-aware cowsay)
# =============================================================================

_show_welcome

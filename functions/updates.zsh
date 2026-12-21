# =============================================================================
# SYSTEM UPDATE FUNCTIONS - Unified update management
# =============================================================================
# Usage:
#   update-all           - Update everything (graceful, retry on failure)
#   update-brew          - Homebrew packages (zsh plugins via brew if installed)
#   update-mise          - mise-managed tools (node, python, ruby, pnpm, java, etc)
#   update-omz           - Oh My Zsh + plugins only
#   update-pnpm-globals  - Global pnpm packages only
#   update-gems          - Ruby gems (mise-managed ruby)
#   update-zsh-config    - ZSH configuration repo
#   update-status        - Check what needs updating
#   cleanup-all          - Cleanup all caches (brew, pnpm, npm, gem, pip, mise)

# Color codes
_UPD_RED='\033[0;31m'
_UPD_GREEN='\033[0;32m'
_UPD_YELLOW='\033[1;33m'
_UPD_BLUE='\033[0;34m'
_UPD_NC='\033[0m'

# State tracking
typeset -gA _UPDATE_RESULTS

_upd_log() { echo -e "${_UPD_BLUE}▶${_UPD_NC} $1"; }
_upd_ok() { echo -e "${_UPD_GREEN}✓${_UPD_NC} $1"; }
_upd_warn() { echo -e "${_UPD_YELLOW}⚠${_UPD_NC} $1"; }
_upd_err() { echo -e "${_UPD_RED}✗${_UPD_NC} $1"; }

# Retry wrapper with exponential backoff
# Usage: _retry <max_attempts> <initial_delay> <command>
# Delay doubles after each failure: 2s -> 4s -> 8s -> 16s...
_retry() {
    local max_attempts=${1:-3}
    local delay=${2:-2}
    shift 2
    local cmd="$@"
    local attempt=1
    local current_delay=$delay

    while (( attempt <= max_attempts )); do
        if eval "$cmd"; then
            return 0
        fi
        if (( attempt < max_attempts )); then
            _upd_warn "Attempt $attempt/$max_attempts failed, retrying in ${current_delay}s..."
            sleep $current_delay
            # Exponential backoff: double the delay, cap at 60s
            current_delay=$((current_delay * 2))
            (( current_delay > 60 )) && current_delay=60
        fi
        ((attempt++))
    done
    _upd_err "All $max_attempts attempts failed"
    return 1
}

# =============================================================================
# INDIVIDUAL UPDATE FUNCTIONS
# =============================================================================

update-brew() {
    _upd_log "Updating Homebrew packages..."
    local failed=0

    if ! _retry 3 2 "brew update"; then
        _upd_err "brew update failed"
        _UPDATE_RESULTS[brew]="failed"
        return 1
    fi

    local outdated=$(brew outdated --formula 2>/dev/null)
    local cask_outdated=$(brew outdated --cask 2>/dev/null)

    if [[ -z "$outdated" && -z "$cask_outdated" ]]; then
        _upd_ok "All brew packages up to date"
        _UPDATE_RESULTS[brew]="up-to-date"
        return 0
    fi

    [[ -n "$outdated" ]] && echo "Outdated formulae: $outdated"
    [[ -n "$cask_outdated" ]] && echo "Outdated casks: $cask_outdated"

    # Upgrade formulae
    if [[ -n "$outdated" ]]; then
        if ! _retry 3 2 "brew upgrade"; then
            _upd_err "brew upgrade failed"
            failed=1
        fi
    fi

    # Upgrade casks (with greedy for auto-updating apps)
    if [[ -n "$cask_outdated" ]]; then
        if ! _retry 3 2 "brew upgrade --cask"; then
            _upd_warn "Some cask upgrades failed"
        fi
    fi

    # Cleanup: remove old versions, cache, and orphaned dependencies
    _upd_log "Cleaning up Homebrew..."
    brew cleanup -s 2>/dev/null
    brew autoremove 2>/dev/null

    if (( failed )); then
        _UPDATE_RESULTS[brew]="partial"
        return 1
    fi
    _upd_ok "Homebrew updated"
    _UPDATE_RESULTS[brew]="updated"
    return 0
}

update-mise() {
    _upd_log "Updating mise-managed tools (node, python, ruby, pnpm, java, gcloud, lazygit)..."

    if ! command -v mise &>/dev/null; then
        _upd_warn "mise not installed"
        _UPDATE_RESULTS[mise]="skipped"
        return 0
    fi

    # Self-update mise first
    _upd_log "Updating mise itself..."
    if ! _retry 3 2 "mise self-update -y 2>/dev/null"; then
        _upd_warn "mise self-update failed (may require manual update)"
    fi

    # Show what's outdated
    _upd_log "Checking outdated tools..."
    mise outdated 2>/dev/null || true

    # Upgrade all tools to latest versions
    if ! _retry 3 2 "mise upgrade -y"; then
        _upd_err "mise upgrade failed"
        _UPDATE_RESULTS[mise]="failed"
        return 1
    fi

    # Cleanup: prune old versions and cache
    _upd_log "Cleaning up mise..."
    mise prune -y 2>/dev/null
    mise cache clear 2>/dev/null

    _upd_ok "mise tools updated"
    _UPDATE_RESULTS[mise]="updated"
    return 0
}

update-omz() {
    _upd_log "Updating Oh My Zsh and plugins..."
    local failed=0

    # Update Oh My Zsh
    if [[ -d "$HOME/.oh-my-zsh/.git" ]]; then
        if ! git -C "$HOME/.oh-my-zsh" pull --rebase origin master 2>/dev/null; then
            _upd_warn "Oh My Zsh update failed"
            failed=1
        else
            _upd_ok "Oh My Zsh updated"
        fi
    fi

    # Update custom plugins
    local plugins_dir="$HOME/.oh-my-zsh/custom/plugins"
    setopt local_options null_glob  # no plugins is not an error
    for plugin_dir in "$plugins_dir"/*; do
        if [[ -d "$plugin_dir/.git" ]]; then
            local plugin_name=$(basename "$plugin_dir")
            if git -C "$plugin_dir" pull --rebase 2>/dev/null; then
                _upd_ok "$plugin_name updated"
            else
                _upd_warn "$plugin_name update failed"
                failed=1
            fi
        fi
    done

    # Update Powerlevel10k
    local p10k_dir="$HOME/.oh-my-zsh/custom/themes/powerlevel10k"
    if [[ -d "$p10k_dir/.git" ]]; then
        if git -C "$p10k_dir" pull --rebase 2>/dev/null; then
            _upd_ok "Powerlevel10k updated"
        else
            _upd_warn "Powerlevel10k update failed"
            failed=1
        fi
    fi

    if (( failed )); then
        _UPDATE_RESULTS[omz]="partial"
        return 1
    fi
    _UPDATE_RESULTS[omz]="updated"
    return 0
}

update-pnpm-globals() {
    _upd_log "Updating global pnpm packages..."

    if ! command -v pnpm &>/dev/null; then
        _upd_warn "pnpm not found (should be managed by mise)"
        _UPDATE_RESULTS[pnpm]="skipped"
        return 0
    fi

    # List global packages
    local globals=$(command pnpm list -g --depth=0 2>/dev/null | tail -n +2)
    if [[ -z "$globals" ]]; then
        _upd_ok "No global pnpm packages installed"
        _UPDATE_RESULTS[pnpm]="up-to-date"
        return 0
    fi

    echo "Global packages: "
    echo "$globals"

    if ! _retry 3 2 "command pnpm update -g"; then
        _upd_err "pnpm global update failed"
        _UPDATE_RESULTS[pnpm]="failed"
        return 1
    fi

    # Cleanup: prune store
    _upd_log "Pruning pnpm store..."
    command pnpm store prune 2>/dev/null

    _upd_ok "Global pnpm packages updated"
    _UPDATE_RESULTS[pnpm]="updated"
    return 0
}

update-gems() {
    _upd_log "Updating Ruby gems (mise-managed)..."

    if ! command -v gem &>/dev/null; then
        _upd_warn "gem not found"
        _UPDATE_RESULTS[gems]="skipped"
        return 0
    fi

    # Show Ruby version being used
    _upd_log "Using Ruby: $(ruby --version 2>/dev/null | cut -d' ' -f1-2)"

    # Update rubygems itself
    _upd_log "Updating RubyGems..."
    if ! _retry 3 2 "gem update --system --no-document 2>/dev/null"; then
        _upd_warn "gem system update skipped (may need different permissions)"
    fi

    # Update all gems
    local outdated=$(gem outdated 2>/dev/null)
    if [[ -z "$outdated" ]]; then
        _upd_ok "All gems up to date"
        _UPDATE_RESULTS[gems]="up-to-date"
        return 0
    fi

    echo "Outdated gems:"
    echo "$outdated"

    if ! _retry 3 2 "gem update --no-document"; then
        _upd_err "gem update failed"
        _UPDATE_RESULTS[gems]="failed"
        return 1
    fi

    # Cleanup: remove old gem versions
    _upd_log "Cleaning up old gem versions..."
    gem cleanup 2>/dev/null

    _upd_ok "Ruby gems updated"
    _UPDATE_RESULTS[gems]="updated"
    return 0
}

update-zsh-config() {
    _upd_log "Updating ZSH configuration..."

    local config_dir="$HOME/.config/zsh"
    if [[ ! -d "$config_dir/.git" ]]; then
        _upd_warn "ZSH config not a git repo, skipping"
        _UPDATE_RESULTS[zsh-config]="skipped"
        return 0
    fi

    cd "$config_dir"

    # Stash local changes
    local had_changes=0
    if ! git diff --quiet; then
        git stash push -m "auto-stash before update" 2>/dev/null
        had_changes=1
    fi

    if ! git pull --rebase origin main 2>/dev/null && ! git pull --rebase origin master 2>/dev/null; then
        _upd_err "ZSH config update failed"
        [[ $had_changes -eq 1 ]] && git stash pop 2>/dev/null
        _UPDATE_RESULTS[zsh-config]="failed"
        return 1
    fi

    [[ $had_changes -eq 1 ]] && git stash pop 2>/dev/null

    _upd_ok "ZSH configuration updated"
    _UPDATE_RESULTS[zsh-config]="updated"
    cd - >/dev/null
    return 0
}

# =============================================================================
# STATUS CHECK
# =============================================================================

update-status() {
    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"
    echo -e "${_UPD_BLUE}  📊 SYSTEM UPDATE STATUS${_UPD_NC}"
    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"

    # Homebrew
    local brew_outdated=$(brew outdated --formula 2>/dev/null | wc -l | tr -d ' ')
    if (( brew_outdated > 0 )); then
        echo -e "${_UPD_YELLOW}🍺 Homebrew:${_UPD_NC} $brew_outdated packages outdated"
    else
        echo -e "${_UPD_GREEN}🍺 Homebrew:${_UPD_NC} up to date"
    fi

    # mise
    if command -v mise &>/dev/null; then
        local mise_outdated=$(mise outdated 2>/dev/null | grep -v "^Tool" | grep -v "^$" | wc -l | tr -d ' ')
        if (( mise_outdated > 0 )); then
            echo -e "${_UPD_YELLOW}📦 mise:${_UPD_NC} $mise_outdated tools outdated"
            mise outdated 2>/dev/null | head -5
        else
            echo -e "${_UPD_GREEN}📦 mise:${_UPD_NC} up to date"
        fi
    fi

    # pnpm globals
    if command -v pnpm &>/dev/null; then
        local pnpm_globals=$(command pnpm list -g --depth=0 2>/dev/null | tail -n +2 | wc -l | tr -d ' ')
        echo -e "${_UPD_BLUE}📦 pnpm globals:${_UPD_NC} $pnpm_globals packages"
    fi

    # Ruby gems
    if command -v gem &>/dev/null; then
        local gem_outdated=$(gem outdated 2>/dev/null | wc -l | tr -d ' ')
        if (( gem_outdated > 0 )); then
            echo -e "${_UPD_YELLOW}💎 Ruby gems:${_UPD_NC} $gem_outdated outdated"
        else
            echo -e "${_UPD_GREEN}💎 Ruby gems:${_UPD_NC} up to date"
        fi
    fi

    # OMZ
    if [[ -d "$HOME/.oh-my-zsh/.git" ]]; then
        cd "$HOME/.oh-my-zsh"
        git fetch origin master 2>/dev/null
        local behind=$(git rev-list HEAD..origin/master --count 2>/dev/null || echo 0)
        if (( behind > 0 )); then
            echo -e "${_UPD_YELLOW}🐚 Oh My Zsh:${_UPD_NC} $behind commits behind"
        else
            echo -e "${_UPD_GREEN}🐚 Oh My Zsh:${_UPD_NC} up to date"
        fi
        cd - >/dev/null
    fi

    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"
}

# =============================================================================
# CLEANUP FUNCTION
# =============================================================================

cleanup-all() {
    _upd_log "Running cleanup for all package managers..."
    local freed=0

    # Homebrew cleanup
    if command -v brew &>/dev/null; then
        _upd_log "Cleaning Homebrew..."
        brew cleanup -s 2>/dev/null
        brew autoremove 2>/dev/null
        # Remove old downloads
        local brew_cache="$(brew --cache)"
        # null_glob: an already empty cache is not an error; ${:?} refuses an empty path
        setopt local_options null_glob
        rm -rf "${brew_cache:?}"/* 2>/dev/null
        _upd_ok "Homebrew cleaned"
    fi

    # pnpm cache
    if command -v pnpm &>/dev/null; then
        _upd_log "Cleaning pnpm cache..."
        local pnpm_cache_before=$(du -sh "$(pnpm store path 2>/dev/null)" 2>/dev/null | cut -f1)
        command pnpm store prune 2>/dev/null
        local pnpm_cache_after=$(du -sh "$(pnpm store path 2>/dev/null)" 2>/dev/null | cut -f1)
        _upd_ok "pnpm store pruned ($pnpm_cache_before -> $pnpm_cache_after)"
    fi

    # npm cache
    if command -v npm &>/dev/null; then
        _upd_log "Cleaning npm cache..."
        npm cache clean --force 2>/dev/null
        _upd_ok "npm cache cleaned"
    fi

    # gem cleanup
    if command -v gem &>/dev/null; then
        _upd_log "Cleaning old gem versions..."
        gem cleanup 2>/dev/null
        _upd_ok "Gems cleaned"
    fi

    # pip cache
    if command -v pip &>/dev/null; then
        _upd_log "Cleaning pip cache..."
        pip cache purge 2>/dev/null
        _upd_ok "pip cache cleaned"
    fi

    # mise prune
    if command -v mise &>/dev/null; then
        _upd_log "Pruning mise old versions..."
        mise prune -y 2>/dev/null
        _upd_ok "mise pruned"
    fi

    _upd_ok "Cleanup complete"
    _UPDATE_RESULTS[cleanup]="completed"
    return 0
}

# =============================================================================
# UNIFIED UPDATE COMMAND
# =============================================================================

update-all() {
    local start_time=$(date +%s)
    _UPDATE_RESULTS=()

    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"
    echo -e "${_UPD_BLUE}  🔄 SYSTEM UPDATE${_UPD_NC}"
    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"
    echo ""

    local failed_count=0

    # Run updates in order of importance
    # 1. Homebrew first (system packages, zsh if installed via brew)
    update-brew || ((failed_count++))
    echo ""

    # 2. mise (manages node, python, pnpm, java, gcloud, lazygit)
    update-mise || ((failed_count++))
    echo ""

    # 3. Oh My Zsh and plugins
    update-omz || ((failed_count++))
    echo ""

    # 4. pnpm global packages
    update-pnpm-globals || ((failed_count++))
    echo ""

    # 5. ZSH config repo
    update-zsh-config || ((failed_count++))
    echo ""

    # 6. Ruby gems (mise-managed ruby)
    update-gems || ((failed_count++))
    echo ""

    # 7. Final cleanup phase
    cleanup-all

    # Summary
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    echo ""
    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"
    echo -e "${_UPD_BLUE}  📊 UPDATE SUMMARY (${duration}s)${_UPD_NC}"
    echo -e "${_UPD_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_UPD_NC}"

    for component result in ${(kv)_UPDATE_RESULTS}; do
        case "$result" in
            updated)     echo -e "${_UPD_GREEN}✓${_UPD_NC} $component: updated" ;;
            up-to-date)  echo -e "${_UPD_GREEN}✓${_UPD_NC} $component: already up to date" ;;
            partial)     echo -e "${_UPD_YELLOW}⚠${_UPD_NC} $component: partially updated" ;;
            failed)      echo -e "${_UPD_RED}✗${_UPD_NC} $component: failed" ;;
            skipped)     echo -e "${_UPD_BLUE}○${_UPD_NC} $component: skipped" ;;
        esac
    done

    echo ""
    if (( failed_count > 0 )); then
        _upd_warn "Some updates had issues. Run individual commands to retry."
        echo "Commands: update-brew, update-mise, update-omz, update-pnpm-globals, update-gems"
        return 1
    else
        _upd_ok "All updates complete"
        echo ""
        echo "Reload shell: exec zsh"
        return 0
    fi
}

# Alias for convenience
alias sysupdate='update-all'
alias upd='update-all'

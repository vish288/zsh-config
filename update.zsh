#!/usr/bin/env zsh

# =============================================================================
# ZSH CONFIGURATION UPDATER
# =============================================================================
# Updates the zsh configuration from the GitHub repository
# Usage: ./update.zsh [--yes|-y]
#   --yes, -y   do not ask; local changes are stashed and re-applied after the update

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

CONFIG_DIR="$HOME/.config/zsh"
BACKUP_DIR="$HOME/.zsh-update-backup-$(date +%Y%m%d_%H%M%S)"

print_header() {
    echo -e "${BLUE}===============================================${NC}"
    echo -e "${BLUE}🔄 ZSH Configuration Updater${NC}"
    echo -e "${BLUE}===============================================${NC}"
}

print_step() {
    echo -e "${GREEN}▶${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Ask a question; the answer is left in REPLY. zsh has no `read -p` (that means
# "read from the coprocess") and no `-n 1`, so this reads one line with
# read "VAR?prompt", from the controlling terminal when standard input is a
# pipe. With --yes the answer is $2 and nothing is asked. No terminal and no
# --yes: stop with a non-zero status.
ASSUME_YES=0
ask() {
    if (( ASSUME_YES )); then
        REPLY=$2
    elif [[ -t 0 ]]; then
        read -r "REPLY?$1" || REPLY=""
    elif ( : </dev/tty ) 2>/dev/null; then
        read -r "REPLY?$1" </dev/tty || REPLY=""
    else
        print_error "No terminal to ask on. Run again with --yes to update without a prompt."
        exit 1
    fi
}

check_git_repo() {
    if [[ ! -d "$CONFIG_DIR/.git" ]]; then
        print_error "Configuration directory is not a git repository"
        echo "Run the installer first: curl -fsSL https://raw.githubusercontent.com/vish288/zsh-config/main/install.zsh | zsh"
        exit 1
    fi
}

backup_current() {
    print_step "Creating backup before update..."

    mkdir -p "$BACKUP_DIR"

    # Backup current configuration
    if [[ -d "$CONFIG_DIR" ]]; then
        cp -r "$CONFIG_DIR" "$BACKUP_DIR/"
        print_success "Configuration backed up"
    fi

    echo -e "${GREEN}📦 Backup created at: $BACKUP_DIR${NC}"
}

# Commit id of the stash THIS run made; empty if it made none.
STASH_SHA=""

# Staged or unstaged changes to tracked files (git diff alone misses staged ones)
has_local_changes() {
    ! git diff --quiet || ! git diff --cached --quiet
}

# Put back exactly the stash this run made, then drop it. If it does not apply
# cleanly, stop with a non-zero status and leave the stash where it is.
reapply_stash() {
    [[ -n "$STASH_SHA" ]] || return 0

    echo ""
    ask "Apply your stashed changes? (y/N): " y
    if [[ "$REPLY" == [Yy] || "$REPLY" == [Yy][Ee][Ss] ]]; then
        # --index puts staged changes back as staged; when upstream touched the
        # same file git refuses it before changing anything, so fall back to a
        # plain (merging) apply, which keeps the content but not the staging.
        if git stash apply --index "$STASH_SHA" 2>/dev/null || git stash apply "$STASH_SHA"; then
            local ref
            ref=$(git stash list --format='%gd %H' | awk -v sha="$STASH_SHA" '$2 == sha { print $1; exit }')
            if [[ -n "$ref" ]]; then
                git stash drop -q "$ref"
            fi
            STASH_SHA=""
            print_success "Stashed changes applied"
        else
            print_error "Your changes did not apply cleanly on top of the update."
            echo "They are still in the stash $STASH_SHA (see: git -C \"$CONFIG_DIR\" stash list)."
            echo "Resolve the conflicts in the working tree, then drop the stash."
            exit 1
        fi
    else
        print_warning "Your changes are still in the stash $STASH_SHA"
    fi
}

update_configuration() {
    print_step "Updating configuration from repository..."

    cd "$CONFIG_DIR"

    # Fetch first: with nothing to pull, local changes are left exactly as they are
    git fetch origin

    local local_commit=$(git rev-parse HEAD)
    local remote_commit=$(git rev-parse origin/main)

    if [[ "$local_commit" == "$remote_commit" ]]; then
        print_success "Configuration is already up to date"
        return 0
    fi

    # Check for local changes, staged and unstaged
    if has_local_changes; then
        print_warning "Local changes detected!"
        echo "You have uncommitted changes. Options:"
        echo "1. Stash changes and update"
        echo "2. Commit changes first"
        echo "3. Cancel update"
        ask "Choose (1-3): " 1

        case $REPLY in
            1)
                # Remember the stash this run makes by its commit id. It is
                # re-applied by that id, never by position or by label, so a
                # stash from an earlier run is never touched.
                local before
                before=$(git rev-parse -q --verify refs/stash || true)
                git stash push -m "Auto-stash before update $(date)"
                STASH_SHA=$(git rev-parse -q --verify refs/stash || true)
                if [[ "$STASH_SHA" == "$before" ]]; then
                    STASH_SHA=""
                fi
                print_success "Changes stashed"
                ;;
            2)
                print_warning "Please commit your changes and run update again"
                exit 0
                ;;
            3|*)
                print_warning "Update cancelled"
                exit 0
                ;;
        esac
    fi

    print_step "Applying updates..."
    if ! git pull origin main; then
        if [[ -n "$STASH_SHA" ]]; then
            print_error "Update failed. Your changes are safe in stash $STASH_SHA"
            echo "Get them back with: git -C \"$CONFIG_DIR\" stash apply $STASH_SHA"
        fi
        exit 1
    fi

    reapply_stash

    print_success "Configuration updated successfully"
}

update_plugins() {
    print_step "Updating Oh My Zsh and plugins..."

    # Update Oh My Zsh
    if [[ -d "$HOME/.oh-my-zsh" ]]; then
        cd "$HOME/.oh-my-zsh"
        git pull origin master 2>/dev/null || print_warning "Oh My Zsh update failed"
        print_success "Oh My Zsh updated"
    fi

    # Update plugins
    local plugins_dir="$HOME/.oh-my-zsh/custom/plugins"

    # null_glob: a plugins folder with nothing in it is not an error
    setopt local_options null_glob
    for plugin_dir in "$plugins_dir"/*; do
        if [[ -d "$plugin_dir/.git" ]]; then
            local plugin_name=$(basename "$plugin_dir")
            cd "$plugin_dir"
            git pull origin master 2>/dev/null || git pull origin main 2>/dev/null || print_warning "$plugin_name update failed"
            print_success "$plugin_name updated"
        fi
    done

    # Update Powerlevel10k
    local p10k_dir="$HOME/.oh-my-zsh/custom/themes/powerlevel10k"
    if [[ -d "$p10k_dir/.git" ]]; then
        cd "$p10k_dir"
        git pull origin master 2>/dev/null || print_warning "Powerlevel10k update failed"
        print_success "Powerlevel10k updated"
    fi
}

test_configuration() {
    print_step "Testing updated configuration..."

    if zsh -l -c "source ~/.zshrc && echo 'Configuration test passed'" >/dev/null 2>&1; then
        print_success "Configuration loads correctly"
    else
        print_error "Configuration test failed"
        echo "Check the backup at: $BACKUP_DIR"
        return 1
    fi
}

show_changelog() {
    print_step "Recent changes:"

    cd "$CONFIG_DIR"
    echo ""
    git log --oneline -10 --pretty=format:"  %C(green)%h%C(reset) %s %C(dim)(%cr)%C(reset)"
    echo ""
}

main() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --yes|-y) ASSUME_YES=1 ;;
            *) print_error "Unknown option: $arg (usage: update.zsh [--yes|-y])"; exit 2 ;;
        esac
    done

    print_header

    check_git_repo
    backup_current
    update_configuration
    update_plugins
    test_configuration
    show_changelog

    echo ""
    echo -e "${GREEN}🎉 Update completed successfully!${NC}"
    echo ""
    echo "What was updated:"
    echo "✓ ZSH configuration from repository"
    echo "✓ Oh My Zsh and plugins"
    echo "✓ Powerlevel10k theme"
    echo ""
    echo -e "${BLUE}Backup location: $BACKUP_DIR${NC}"
    echo ""
    echo "Restart your terminal to use the updated configuration."
}

main "$@"

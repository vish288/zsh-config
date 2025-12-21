# =============================================================================
# ZSH PROFILE - Login shell configuration
# =============================================================================

# Homebrew environment setup (supports both Apple Silicon and Intel)
if [[ -f "/opt/homebrew/bin/brew" ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f "/usr/local/bin/brew" ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
fi

# Performance measurement (uncomment for debugging)
# zmodload zsh/zprof

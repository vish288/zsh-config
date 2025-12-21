#!/usr/bin/env zsh

# =============================================================================
# ZSH CONFIGURATION TEST SCRIPT
# =============================================================================

echo "🧪 Testing ZSH configuration..."
echo "==============================="

# Test 1: Basic aliases
echo "\n1. Testing aliases..."
source ~/.config/zsh/aliases/core.zsh
if alias ll &>/dev/null; then
    echo "✅ Core aliases loaded"
else
    echo "❌ Core aliases failed"
fi

# Test 2: Git aliases
source ~/.config/zsh/aliases/git.zsh
if alias gs &>/dev/null; then
    echo "✅ Git aliases loaded"
else
    echo "❌ Git aliases failed"
fi

# Test 3: Functions
echo "\n2. Testing functions..."
source ~/.config/zsh/functions/core.zsh
if type killport &>/dev/null; then
    echo "✅ Core functions loaded"
else
    echo "❌ Core functions failed"
fi

# Test 4: mise functionality
echo "\n3. Testing mise..."
if command -v mise &>/dev/null; then
    echo "✅ mise available: $(mise --version)"
    if mise list node &>/dev/null 2>&1; then
        echo "✅ mise working: Node $(mise current node 2>/dev/null || echo 'not set')"
    else
        echo "⚠️  mise installed but no node versions"
    fi
else
    echo "❌ mise not found"
fi

# Test 5: System commands
echo "\n4. Testing system commands..."
if command -v op &>/dev/null; then
    echo "✅ 1Password CLI available"
else
    echo "⚠️  1Password CLI not found"
fi

if [[ -n "$JAVA_HOME" ]]; then
    echo "✅ Java configured: $JAVA_HOME"
else
    echo "⚠️  Java not configured"
fi

# Test 6: PATH configuration
echo "\n5. Testing PATH..."
if echo "$PATH" | grep -q pnpm; then
    echo "✅ pnpm in PATH"
else
    echo "❌ pnpm not in PATH"
fi

if echo "$PATH" | grep -q mise; then
    echo "✅ mise shims in PATH"
else
    echo "❌ mise shims not in PATH"
fi

# Test 6: Update functions
echo "\n6. Testing update functions..."
source ~/.config/zsh/functions/updates.zsh 2>/dev/null

# Test function existence
if type update-all &>/dev/null; then
    echo "✅ update-all function loaded"
else
    echo "❌ update-all function missing"
fi

if type update-brew &>/dev/null; then
    echo "✅ update-brew function loaded"
else
    echo "❌ update-brew function missing"
fi

if type update-mise &>/dev/null; then
    echo "✅ update-mise function loaded"
else
    echo "❌ update-mise function missing"
fi

if type update-gems &>/dev/null; then
    echo "✅ update-gems function loaded"
else
    echo "❌ update-gems function missing"
fi

if type cleanup-all &>/dev/null; then
    echo "✅ cleanup-all function loaded"
else
    echo "❌ cleanup-all function missing"
fi

if type _retry &>/dev/null; then
    echo "✅ _retry helper loaded (exponential backoff)"
else
    echo "❌ _retry helper missing"
fi

# Test 7: Verify package managers
echo "\n7. Testing package manager availability..."
command -v brew &>/dev/null && echo "✅ brew: $(brew --version | head -1 | cut -d' ' -f2)" || echo "⚠️  brew not found"
command -v mise &>/dev/null && echo "✅ mise: $(mise --version | cut -d' ' -f1)" || echo "⚠️  mise not found"
command -v pnpm &>/dev/null && echo "✅ pnpm: $(pnpm --version)" || echo "⚠️  pnpm not found"
command -v gem &>/dev/null && echo "✅ gem: $(gem --version 2>/dev/null)" || echo "⚠️  gem not found"
command -v pip &>/dev/null && echo "✅ pip: $(pip --version 2>/dev/null | cut -d' ' -f2)" || echo "⚠️  pip not found"

echo "\n🎉 Configuration test completed!"

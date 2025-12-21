#!/usr/bin/env zsh
# =============================================================================
# COMPREHENSIVE TEST SUITE - All Functions and Components
# =============================================================================
# Usage: ./tests/test_all.zsh [--verbose] [--output-json]
#
# This script tests:
# - Function definitions and loading
# - Alias availability
# - Syntax validation
# - Component coverage
#
# Exit codes:
#   0 - All tests passed
#   1 - Some tests failed

set -o pipefail

# Parse arguments
VERBOSE=false
OUTPUT_JSON=false
for arg in "$@"; do
    case "$arg" in
        --verbose|-v) VERBOSE=true ;;
        --output-json|-j) OUTPUT_JSON=true ;;
    esac
done

# Colors (only if not outputting JSON)
if [[ "$OUTPUT_JSON" != "true" ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m'
else
    RED='' GREEN='' YELLOW='' BLUE='' NC=''
fi

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_SKIPPED=0

# Coverage tracking
declare -A COVERAGE

log_test() { ((TESTS_RUN++)); [[ "$VERBOSE" == "true" ]] && echo -e "${BLUE}TEST${NC} $1"; }
log_pass() { ((TESTS_PASSED++)); echo -e "${GREEN}PASS${NC} $1"; COVERAGE[$2]="passed"; }
log_fail() { ((TESTS_FAILED++)); echo -e "${RED}FAIL${NC} $1"; COVERAGE[$2]="failed"; }
log_skip() { ((TESTS_SKIPPED++)); echo -e "${YELLOW}SKIP${NC} $1"; COVERAGE[$2]="skipped"; }

CONFIG_DIR="${0:A:h:h}"  # Parent of tests/ dir

# =============================================================================
# SYNTAX VALIDATION
# =============================================================================

test_syntax() {
    echo -e "\n${BLUE}━━━ SYNTAX VALIDATION ━━━${NC}"

    local files=(
        "zshrc"
        "zprofile"
        "functions/core.zsh"
        "functions/git.zsh"
        "functions/system.zsh"
        "functions/helpers.zsh"
        "functions/updates.zsh"
        "functions/welcome.zsh"
        "functions/kubernetes.zsh"
        "aliases/core.zsh"
        "aliases/git.zsh"
        "aliases/docker.zsh"
        "aliases/tools.zsh"
    )

    for file in "${files[@]}"; do
        log_test "Syntax: $file"
        if [[ -f "$CONFIG_DIR/$file" ]]; then
            if zsh -n "$CONFIG_DIR/$file" 2>/dev/null; then
                log_pass "Syntax valid: $file" "syntax:$file"
            else
                log_fail "Syntax error: $file" "syntax:$file"
            fi
        else
            log_skip "File not found: $file" "syntax:$file"
        fi
    done
}

# =============================================================================
# FUNCTION LOADING TESTS
# =============================================================================

test_function_loading() {
    echo -e "\n${BLUE}━━━ FUNCTION LOADING ━━━${NC}"

    # Source all function files
    for f in "$CONFIG_DIR"/functions/*.zsh; do
        [[ -f "$f" ]] && source "$f" 2>/dev/null
    done

    # Core functions
    local core_funcs=("cdl" "mkcd" "ff" "psg" "killport" "backup")
    for func in "${core_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:core:$func"
        else
            log_fail "Missing: $func" "func:core:$func"
        fi
    done

    # Git functions
    local git_funcs=("ginit" "gnew" "gdel" "gsync" "gstats" "gfind" "gfile" "gcof" "gcompare" "grebase" "gcontrib" "gprune" "grecent" "gundo-n" "gdiff-branch" "gfixup" "gignore-create")
    for func in "${git_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:git:$func"
        else
            log_fail "Missing: $func" "func:git:$func"
        fi
    done

    # System functions
    local sys_funcs=("ports" "myip" "weather" "sysinfo" "cpu_usage" "mem_usage" "disk_usage" "cleanup_logs" "cleanup_downloads")
    for func in "${sys_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:system:$func"
        else
            log_fail "Missing: $func" "func:system:$func"
        fi
    done

    # Helper functions
    local helper_funcs=("alias-help" "alias-show" "alias-find")
    for func in "${helper_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:helper:$func"
        else
            log_fail "Missing: $func" "func:helper:$func"
        fi
    done

    # Update functions
    local update_funcs=("update-all" "update-brew" "update-mise" "update-omz" "update-pnpm-globals" "update-gems" "update-zsh-config" "update-status" "cleanup-all" "_retry")
    for func in "${update_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:update:$func"
        else
            log_fail "Missing: $func" "func:update:$func"
        fi
    done

    # Welcome function
    log_test "Function: _show_welcome"
    if type "_show_welcome" &>/dev/null; then
        log_pass "Loaded: _show_welcome" "func:welcome:_show_welcome"
    else
        log_fail "Missing: _show_welcome" "func:welcome:_show_welcome"
    fi

    # Kubernetes functions
    local k8s_funcs=("cloud-db" "gke-auth" "_cloud_db_connect" "_cloud_db_help")
    for func in "${k8s_funcs[@]}"; do
        log_test "Function: $func"
        if type "$func" &>/dev/null; then
            log_pass "Loaded: $func" "func:k8s:$func"
        else
            log_fail "Missing: $func" "func:k8s:$func"
        fi
    done
}

# =============================================================================
# ALIAS LOADING TESTS
# =============================================================================

test_alias_loading() {
    echo -e "\n${BLUE}━━━ ALIAS LOADING ━━━${NC}"

    # Source all alias files
    for f in "$CONFIG_DIR"/aliases/*.zsh; do
        [[ -f "$f" ]] && source "$f" 2>/dev/null
    done

    # Core aliases
    local core_aliases=("ll" "la" "lt" "reload" "cl" "h")
    for a in "${core_aliases[@]}"; do
        log_test "Alias: $a"
        if alias "$a" &>/dev/null; then
            log_pass "Loaded: $a" "alias:core:$a"
        else
            log_fail "Missing: $a" "alias:core:$a"
        fi
    done

    # Git aliases
    local git_aliases=("gs" "ga" "gc" "gp" "gpl" "glog" "gb" "gd" "gco")
    for a in "${git_aliases[@]}"; do
        log_test "Alias: $a"
        if alias "$a" &>/dev/null; then
            log_pass "Loaded: $a" "alias:git:$a"
        else
            log_fail "Missing: $a" "alias:git:$a"
        fi
    done

    # Docker aliases
    local docker_aliases=("d" "dc" "dps")
    for a in "${docker_aliases[@]}"; do
        log_test "Alias: $a"
        if alias "$a" &>/dev/null; then
            log_pass "Loaded: $a" "alias:docker:$a"
        else
            log_fail "Missing: $a" "alias:docker:$a"
        fi
    done

    # Tool aliases
    local tool_aliases=("pn" "pni" "pnr")
    for a in "${tool_aliases[@]}"; do
        log_test "Alias: $a"
        if alias "$a" &>/dev/null; then
            log_pass "Loaded: $a" "alias:tools:$a"
        else
            log_fail "Missing: $a" "alias:tools:$a"
        fi
    done
}

# =============================================================================
# REQUIRED FILES TEST
# =============================================================================

test_required_files() {
    echo -e "\n${BLUE}━━━ REQUIRED FILES ━━━${NC}"

    local required=(
        "zshrc"
        "zprofile"
        "install.zsh"
        "uninstall.zsh"
        "update.zsh"
        "release.zsh"
        "test_config.zsh"
        "quick_test.zsh"
        "manage_secrets.zsh"
        "README.md"
        "LICENSE"
        "docs/CHANGELOG.md"
        "themes/p10k.zsh"
    )

    for file in "${required[@]}"; do
        log_test "File: $file"
        if [[ -f "$CONFIG_DIR/$file" ]]; then
            log_pass "Exists: $file" "file:$file"
        else
            log_fail "Missing: $file" "file:$file"
        fi
    done
}

# =============================================================================
# DIRECTORY STRUCTURE TEST
# =============================================================================

test_directory_structure() {
    echo -e "\n${BLUE}━━━ DIRECTORY STRUCTURE ━━━${NC}"

    local required_dirs=("aliases" "functions" "plugins" "themes" "docs")

    for dir in "${required_dirs[@]}"; do
        log_test "Directory: $dir"
        if [[ -d "$CONFIG_DIR/$dir" ]]; then
            log_pass "Exists: $dir/" "dir:$dir"
        else
            log_fail "Missing: $dir/" "dir:$dir"
        fi
    done
}

# =============================================================================
# FUNCTION BEHAVIOR TESTS (non-destructive)
# =============================================================================

test_function_behavior() {
    echo -e "\n${BLUE}━━━ FUNCTION BEHAVIOR ━━━${NC}"

    # Source functions
    source "$CONFIG_DIR/functions/helpers.zsh" 2>/dev/null
    source "$CONFIG_DIR/functions/updates.zsh" 2>/dev/null
    source "$CONFIG_DIR/functions/core.zsh" 2>/dev/null

    # Test alias-help returns output
    log_test "alias-help output"
    if alias-help 2>/dev/null | grep -q "SHELL ALIASES"; then
        log_pass "alias-help produces output" "behavior:alias-help"
    else
        log_fail "alias-help no output" "behavior:alias-help"
    fi

    # Test _retry with successful command
    log_test "_retry with success"
    if _retry 2 1 "true" 2>/dev/null; then
        log_pass "_retry succeeds on true" "behavior:_retry:success"
    else
        log_fail "_retry failed on true" "behavior:_retry:success"
    fi

    # Test _retry with failing command
    log_test "_retry with failure"
    if ! _retry 1 0 "false" 2>/dev/null; then
        log_pass "_retry fails on false" "behavior:_retry:failure"
    else
        log_fail "_retry succeeded on false" "behavior:_retry:failure"
    fi

    # Test ff with no args shows usage
    log_test "ff usage message"
    local ff_output=$(ff 2>&1)
    if [[ "$ff_output" == *"Usage:"* ]]; then
        log_pass "ff shows usage" "behavior:ff:usage"
    else
        log_fail "ff no usage message" "behavior:ff:usage"
    fi

    # Test killport with no args shows usage
    log_test "killport usage message"
    local killport_output=$(killport 2>&1)
    if [[ "$killport_output" == *"Usage:"* ]]; then
        log_pass "killport shows usage" "behavior:killport:usage"
    else
        log_fail "killport no usage message" "behavior:killport:usage"
    fi
}

# =============================================================================
# COVERAGE REPORT
# =============================================================================

generate_coverage_report() {
    local total=${#COVERAGE[@]}
    local passed=$(echo "${COVERAGE[@]}" | tr ' ' '\n' | grep -c "passed" || echo 0)
    local failed=$(echo "${COVERAGE[@]}" | tr ' ' '\n' | grep -c "failed" || echo 0)
    local skipped=$(echo "${COVERAGE[@]}" | tr ' ' '\n' | grep -c "skipped" || echo 0)

    local coverage_pct=0
    if (( total > 0 )); then
        coverage_pct=$(( (passed * 100) / total ))
    fi

    if [[ "$OUTPUT_JSON" == "true" ]]; then
        cat << EOF
{
  "total": $TESTS_RUN,
  "passed": $TESTS_PASSED,
  "failed": $TESTS_FAILED,
  "skipped": $TESTS_SKIPPED,
  "coverage": $coverage_pct,
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
    else
        echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "${BLUE}  TEST SUMMARY${NC}"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "Total:   $TESTS_RUN"
        echo -e "${GREEN}Passed:  $TESTS_PASSED${NC}"
        echo -e "${RED}Failed:  $TESTS_FAILED${NC}"
        echo -e "${YELLOW}Skipped: $TESTS_SKIPPED${NC}"
        echo -e ""
        echo -e "Coverage: ${coverage_pct}%"

        # Coverage badge color
        local badge_color="red"
        if (( coverage_pct >= 90 )); then
            badge_color="brightgreen"
        elif (( coverage_pct >= 80 )); then
            badge_color="green"
        elif (( coverage_pct >= 70 )); then
            badge_color="yellow"
        elif (( coverage_pct >= 50 )); then
            badge_color="orange"
        fi

        echo -e ""
        echo -e "Badge URL: https://img.shields.io/badge/coverage-${coverage_pct}%25-${badge_color}"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    fi
}

# =============================================================================
# MAIN
# =============================================================================

main() {
    [[ "$OUTPUT_JSON" != "true" ]] && echo -e "${BLUE}ZSH Configuration Test Suite${NC}"
    [[ "$OUTPUT_JSON" != "true" ]] && echo -e "${BLUE}Config dir: $CONFIG_DIR${NC}"

    test_syntax
    test_required_files
    test_directory_structure
    test_function_loading
    test_alias_loading
    test_function_behavior

    generate_coverage_report

    if (( TESTS_FAILED > 0 )); then
        exit 1
    fi
    exit 0
}

main "$@"

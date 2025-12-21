# =============================================================================
# KUBERNETES FUNCTIONS - GKE/Kubernetes utilities
# =============================================================================

# Colors
_K8S_BLUE='\033[0;34m'
_K8S_GREEN='\033[0;32m'
_K8S_YELLOW='\033[1;33m'
_K8S_RED='\033[0;31m'
_K8S_NC='\033[0m'

# =============================================================================
# CONFIGURATION - Load from external config (gitignored)
# =============================================================================
# To customize, copy the template:
#   cp functions/kubernetes.config.template.zsh functions/kubernetes.config.zsh

_K8S_CONFIG_DIR="${0:A:h}"
if [[ -f "$_K8S_CONFIG_DIR/kubernetes.config.zsh" ]]; then
    source "$_K8S_CONFIG_DIR/kubernetes.config.zsh"
else
    # Defaults if no config file exists
    typeset -gA CLOUD_ENVS
    CLOUD_ENVS=()

    typeset -gA CLOUD_WORKSPACES
    CLOUD_WORKSPACES=()

    CLOUD_DB_POD_PATTERN="sql-proxy"
fi

# =============================================================================
# INTERACTIVE DATABASE CONNECTION
# =============================================================================

# Interactive Cloud database connection with fzf selection
# Usage: cloud-db [--env <lower|upper>] [--workspace <name>] [--port <local_port>]
cloud-db() {
    local env=""
    local workspace=""
    local local_port=""

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --env|-e) env="$2"; shift 2 ;;
            --workspace|-w) workspace="$2"; shift 2 ;;
            --port|-p) local_port="$2"; shift 2 ;;
            --help|-h) _cloud_db_help; return 0 ;;
            *) echo -e "${_K8S_RED}Unknown option: $1${_K8S_NC}"; _cloud_db_help; return 1 ;;
        esac
    done

    # Check for fzf
    if ! command -v fzf &>/dev/null; then
        echo -e "${_K8S_RED}Error: fzf is required for interactive mode${_K8S_NC}"
        echo "Install with: brew install fzf"
        echo "Or use: cloud-db --env <env> --workspace <ws> --port <port>"
        return 1
    fi

    # Select environment if not provided
    if [[ -z "$env" ]]; then
        echo -e "${_K8S_BLUE}Select environment:${_K8S_NC}"
        env=$(echo "lower\nupper" | fzf --height=5 --prompt="Environment > " --header="GKE Environment")
        [[ -z "$env" ]] && { echo "Cancelled"; return 1; }
    fi

    # Validate environment
    if [[ -z "${CLOUD_ENVS[$env]}" ]]; then
        echo -e "${_K8S_RED}Invalid environment: $env${_K8S_NC}"
        echo "Valid environments: ${(k)CLOUD_ENVS}"
        return 1
    fi

    # Select workspace if not provided
    if [[ -z "$workspace" ]]; then
        echo -e "${_K8S_BLUE}Select workspace:${_K8S_NC}"

        # Build workspace list with port info
        local ws_list=""
        for ws in ${(k)CLOUD_WORKSPACES}; do
            local ws_config="${CLOUD_WORKSPACES[$ws]}"
            local remote_port="${ws_config#*|}"
            ws_list+="$ws (port $remote_port)\n"
        done

        local selection=$(echo -e "$ws_list" | fzf --height=10 --prompt="Workspace > " --header="Workspace")
        [[ -z "$selection" ]] && { echo "Cancelled"; return 1; }
        workspace="${selection%% *}"
    fi

    # Validate workspace
    if [[ -z "${CLOUD_WORKSPACES[$workspace]}" ]]; then
        echo -e "${_K8S_RED}Invalid workspace: $workspace${_K8S_NC}"
        echo "Valid workspaces: ${(k)CLOUD_WORKSPACES}"
        return 1
    fi

    # Get workspace config
    local ws_config="${CLOUD_WORKSPACES[$workspace]}"
    local namespace="${ws_config%|*}"
    local remote_port="${ws_config#*|}"

    # Suggest local port if not provided
    if [[ -z "$local_port" ]]; then
        local suggested_port=$((remote_port + 1000))  # e.g., 5432 -> 6432
        echo -e "${_K8S_BLUE}Local port [${suggested_port}]:${_K8S_NC} "
        read -r local_port
        [[ -z "$local_port" ]] && local_port=$suggested_port
    fi

    # Parse environment config
    local env_config="${CLOUD_ENVS[$env]}"
    local project="${env_config%%|*}"
    local rest="${env_config#*|}"
    local region="${rest%%|*}"
    local cluster="${rest#*|}"

    # Show connection summary
    echo ""
    echo -e "${_K8S_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_K8S_NC}"
    echo -e "${_K8S_BLUE}  CLOUD DATABASE CONNECTION${_K8S_NC}"
    echo -e "${_K8S_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_K8S_NC}"
    echo -e "Environment: ${_K8S_GREEN}$env${_K8S_NC}"
    echo -e "Workspace:   ${_K8S_GREEN}$workspace${_K8S_NC}"
    echo -e "Namespace:   ${_K8S_GREEN}$namespace${_K8S_NC}"
    echo -e "Cluster:     ${_K8S_GREEN}$cluster${_K8S_NC}"
    echo -e "Tunnel:      ${_K8S_YELLOW}localhost:$local_port${_K8S_NC} -> ${_K8S_YELLOW}$remote_port${_K8S_NC}"
    echo -e "${_K8S_BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_K8S_NC}"
    echo ""

    # Connect
    _cloud_db_connect "$project" "$region" "$cluster" "$namespace" "$local_port" "$remote_port"
}

_cloud_db_help() {
    cat << 'EOF'
Cloud Database Connection Tool

Usage: cloud-db [options]

Options:
  --env, -e <env>           Environment (from CLOUD_ENVS)
  --workspace, -w <name>    Workspace (from CLOUD_WORKSPACES)
  --port, -p <port>         Local port for tunnel
  --help, -h                Show this help

Interactive mode (no args):
  cloud-db                  Select all parameters interactively

Direct mode:
  cloud-db -e <env> -w <workspace> -p <port>

Configuration:
  Create kubernetes.config.zsh from template to define:
  - CLOUD_ENVS: Environment -> project|region|cluster mappings
  - CLOUD_WORKSPACES: Workspace -> namespace|port mappings

Examples:
  cloud-db                              # Interactive selection
  cloud-db -w myworkspace               # Select workspace, prompt rest
  cloud-db -e myenv -w myws -p 6432     # Full direct mode
EOF
}

# =============================================================================
# CONNECTION HELPER
# =============================================================================

_cloud_db_connect() {
    local project="$1"
    local region="$2"
    local cluster="$3"
    local namespace="$4"
    local local_port="$5"
    local remote_port="$6"

    # Get the pod name
    echo -e "${_K8S_BLUE}▶${_K8S_NC} Getting database proxy pod..."
    local pod_name=$(kubectl get pods -n "$namespace" 2>/dev/null | grep "$CLOUD_DB_POD_PATTERN" | awk '{print $1}' | head -n 1)

    if [[ -z "$pod_name" ]]; then
        echo -e "${_K8S_YELLOW}⚠${_K8S_NC} No pod found, authenticating with cluster..."
        gcloud container clusters get-credentials "$cluster" --region "$region" --project "$project"

        pod_name=$(kubectl get pods -n "$namespace" 2>/dev/null | grep "$CLOUD_DB_POD_PATTERN" | awk '{print $1}' | head -n 1)

        if [[ -z "$pod_name" ]]; then
            echo -e "${_K8S_RED}✗${_K8S_NC} Cannot find $CLOUD_DB_POD_PATTERN pod in $namespace"
            return 1
        fi
    fi

    echo -e "${_K8S_GREEN}✓${_K8S_NC} Found pod: $pod_name"
    echo -e "${_K8S_BLUE}▶${_K8S_NC} Starting port forward..."
    echo ""
    echo -e "${_K8S_GREEN}Connection ready at: localhost:$local_port${_K8S_NC}"
    echo -e "${_K8S_YELLOW}Press Ctrl+C to disconnect${_K8S_NC}"
    echo ""

    kubectl port-forward "$pod_name" -n "$namespace" "$local_port:$remote_port"
}

# =============================================================================
# QUICK GKE AUTHENTICATION
# =============================================================================

# Authenticate with GKE cluster
# Usage: gke-auth [lower|upper]
gke-auth() {
    local env="${1:-lower}"
    local env_config="${CLOUD_ENVS[$env]}"

    if [[ -z "$env_config" ]]; then
        echo "Usage: gke-auth <${(k)CLOUD_ENVS// /|}>"
        return 1
    fi

    local project="${env_config%%|*}"
    local rest="${env_config#*|}"
    local region="${rest%%|*}"
    local cluster="${rest#*|}"

    echo "Authenticating with $env cluster ($cluster)..."
    gcloud container clusters get-credentials "$cluster" --region "$region" --project "$project"
}

# =============================================================================
# KUBERNETES SHORTCUTS
# =============================================================================

# Context and namespace
alias kctx='kubectl config get-contexts'
alias kuse='kubectl config use-context'
alias kns='kubectl config set-context --current --namespace'

# Resource viewing
alias kpods='kubectl get pods'
alias ksvc='kubectl get svc'
alias kdep='kubectl get deployments'
alias king='kubectl get ingress'

# Logs and exec
alias klogs='kubectl logs -f'
alias kexec='kubectl exec -it'
alias kdesc='kubectl describe'

# Quick operations
alias kwatch='kubectl get pods -w'
alias kevents='kubectl get events --sort-by=.metadata.creationTimestamp'

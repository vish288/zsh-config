# =============================================================================
# KUBERNETES CONFIGURATION TEMPLATE
# =============================================================================
# Copy this file to kubernetes.config.zsh and customize for your environment:
#   cp functions/kubernetes.config.template.zsh functions/kubernetes.config.zsh
#
# The config file is gitignored and will not be committed.

# Environment configurations: env -> project|region|cluster
# Format: [name]="gcp-project|region|cluster-name"
typeset -gA CLOUD_ENVS
CLOUD_ENVS=(
    [lower]="my-project-lower|us-central1|my-cluster-lower"
    [upper]="my-project-upper|us-central1|my-cluster-upper"
)

# Workspace configurations: workspace -> namespace|remote_port
# Format: [name]="kubernetes-namespace|database-port"
typeset -gA CLOUD_WORKSPACES
CLOUD_WORKSPACES=(
    [dev]="my-app-dev|5432"
    [staging]="my-app-staging|5432"
    [prod]="my-app-prod|5432"
)

# Pod pattern for database proxy (e.g., sql-proxy, cloudsql-proxy, pgbouncer)
CLOUD_DB_POD_PATTERN="sql-proxy"

# zsh-config

A zsh setup for macOS, split into small files under `~/.config/zsh`: aliases, functions, Oh My Zsh with Powerlevel10k, mise for language versions, and 1Password for secrets. An installer sets it up and a few scripts update, test and remove it.

[![License](https://img.shields.io/github/license/vish288/zsh-config)](LICENSE)
[![Version](https://img.shields.io/github/v/release/vish288/zsh-config?label=version)](https://github.com/vish288/zsh-config/releases/latest)
[![CI](https://github.com/vish288/zsh-config/actions/workflows/ci.yml/badge.svg)](https://github.com/vish288/zsh-config/actions/workflows/ci.yml)
[![npm](https://img.shields.io/npm/v/@vish288/zsh-config)](https://www.npmjs.com/package/@vish288/zsh-config)

## Install

Clone the repository to where the config lives, then run the installer from there:

```zsh
git clone https://github.com/vish288/zsh-config.git ~/.config/zsh
~/.config/zsh/install.zsh
```

The installer asks once before it starts. Pass `--yes` (or `-y`) to skip the question.

What it does:

- Installs what is missing: Homebrew, Oh My Zsh, Powerlevel10k, zsh-autosuggestions, zsh-syntax-highlighting, you-should-use, mise, fzf, zoxide and the 1Password CLI.
- Copies your current `~/.zshrc`, `~/.zprofile`, `~/.p10k.zsh`, `~/.zsh_history` and `~/.config/zsh` to `~/.zsh-backup-<timestamp>`.
- If `~/.zshrc` is a regular file and `~/.zshrc.local` does not exist, moves it to `~/.zshrc.local`, which the new config still reads.
- Links `~/.zshrc`, `~/.zprofile` and `~/.p10k.zsh` to the files in `~/.config/zsh`.
- Creates `~/.config/zsh/secrets/` (mode 700) with a template `secrets.zsh` (mode 600). An existing secrets file is not touched.

Other ways in. In each of them the installer clones this repository into `~/.config/zsh` and links from there, so the copy that Homebrew or npm delivers is only the installer:

```zsh
# Homebrew
brew tap vish288/zsh-config
brew install zsh-config
cd "$(brew --prefix)/share/zsh-config" && ./install.zsh

# npm
npm install -g @vish288/zsh-config
cd "$(npm root -g)/@vish288/zsh-config" && ./install.zsh

# curl, no terminal needed because of --yes
curl -fsSL https://raw.githubusercontent.com/vish288/zsh-config/main/install.zsh | zsh -s -- --yes
```

Without `--yes`, a piped install asks on the terminal. If there is no terminal at all, it stops before changing anything and tells you to use `--yes`.

To undo: run `~/.config/zsh/uninstall.zsh`. It backs up to `~/.zsh-uninstall-backup-<timestamp>`, removes the three links, writes a minimal `~/.zshrc` and `~/.zprofile`, and asks whether to delete `~/.config/zsh` and Oh My Zsh. Your earlier `~/.zshrc` is in `~/.zshrc.local` and in the install backup.

## What you get

Aliases and functions are plain files in `aliases/` and `functions/`. `alias-help` prints a short list, `alias-show <core|git|docker|tools|all>` lists a category and `alias-find <term>` searches.

Git: 93 aliases and 17 functions.

```zsh
gs          # git status -sb
ga gc gp    # add, commit, push
glog        # one-line graph of all branches
gup         # pull --rebase --autostash
gac "msg"   # git add . and commit
gacp "msg"  # the same, then push
gprune      # list merged branches and offer to delete them
gstats      # commit, contributor, branch and tag counts; gcontrib adds per-author lines
```

Docker and Kubernetes:

```zsh
d dps dlogs dsh        # docker, a formatted docker ps, logs -f, exec -it
dc dcu dcd             # docker compose, up, down
k kgp kgs kdp kl kx    # kubectl, get pods, get services, describe pod, logs -f, exec -it
kctx kuse kns          # list contexts, switch context, set namespace
```

Files and system:

```zsh
ll la lt     # eza when installed (with icons and git status), plain ls otherwise
killport 8080
backup file  # copies to file.backup.<timestamp>
mkcd dir     # make a directory and enter it
ports        # listening sockets
sysinfo      # CPU, memory, disk, load
weather Oslo # one line from wttr.in, Toronto by default
extract a.tgz  # from the Oh My Zsh extract plugin, with a fallback in functions/productivity.zsh
```

Tools and notes:

```zsh
pn pni pnr pnb     # pnpm, install, run, build
grd grdb           # ./gradlew, build
nx-new my-repo     # create an Nx workspace with pnpm dlx
proj name          # cd ~/Workspace/name; without a name, list ~/Workspace
note "text"        # append to ~/.notes.txt; no argument shows the last 20
todo add "text"    # also: todo list, todo done <text>, todo clear
bookmark add name  # bookmark go name (alias bm), bookmark list, bookmark del name
history-stats      # also history-for, history-search, history-recent, history-growth, history-browse
update-all         # Homebrew, mise, Oh My Zsh, pnpm globals, this config, gems
```

`rm`, `cp` and `mv` ask before overwriting, and `mkdir` creates parents. When installed, `bat`, `rg`, `fd` and `procs` stand in for `cat`, `grep`, `find` and `ps`. Use `command grep` or `\grep` for the original.

The rest: 50,000 history entries without duplicates, mise loaded the first time you run node, python and similar, and a short repository line on shell start (`ZSH_WELCOME=0` turns it off).

## Customising

Put personal settings in `~/.zshrc.local`; it is read last and survives updates.

```zsh
echo 'export MY_VAR="value"' >> ~/.zshrc.local
echo 'alias gst="git status"' >> ~/.zshrc.local
```

To keep aliases or functions as files, add `*.zsh` files under `~/.config/zsh/aliases/` or `~/.config/zsh/functions/`; every `*.zsh` in those folders is loaded. `~/.config/zsh` is a git clone, so new files there are untracked and an update leaves them alone. Edits to tracked files make `update.zsh` offer to stash them first.

## Kubernetes and Cloud SQL helper

`cloud-db` opens a port-forward to a Cloud SQL proxy pod on a GKE cluster, and `gke-auth` fetches cluster credentials with `gcloud`. Both read your environments from a file that is not tracked:

```zsh
cp ~/.config/zsh/functions/kubernetes.config.template.zsh \
   ~/.config/zsh/functions/kubernetes.config.zsh
```

Edit the copy:

```zsh
# env -> project|region|cluster
typeset -gA CLOUD_ENVS
CLOUD_ENVS=(
    [lower]="my-gcp-project-lower|us-central1|my-cluster-lower"
    [upper]="my-gcp-project-upper|us-central1|my-cluster-upper"
)

# workspace -> namespace|remote_port
typeset -gA CLOUD_WORKSPACES
CLOUD_WORKSPACES=(
    [dev]="my-app-dev|5432"
    [prod]="my-app-prod|5432"
)

# name pattern of the proxy pod
CLOUD_DB_POD_PATTERN="sql-proxy"
```

```zsh
cloud-db                          # pick environment and workspace with fzf
cloud-db -w dev                   # workspace given
cloud-db -e lower -w dev -p 6432  # everything given, local port 6432
gke-auth lower                    # gcloud container clusters get-credentials for that environment
```

## Secrets with 1Password

`install.zsh` leaves a template at `~/.config/zsh/secrets/secrets.zsh`. Every `*.zsh` file in `secrets/` is sourced at shell start, and `secrets.zsh` is gitignored. Load values from 1Password rather than writing them in:

```zsh
export GITLAB_TOKEN=$(op item get "GitLab Token" --field credential --vault "Development")
```

`manage_secrets.zsh` wraps the `op` calls for items in a vault named `Development`:

```zsh
~/.config/zsh/manage_secrets.zsh list
~/.config/zsh/manage_secrets.zsh add "my_api_token" "value"
~/.config/zsh/manage_secrets.zsh update "my_api_token" "new value"
~/.config/zsh/manage_secrets.zsh get "my_api_token"
~/.config/zsh/manage_secrets.zsh test     # sources secrets.zsh, shows the start of GITLAB_TOKEN, GITHUB_TOKEN, NPM_TOKEN if set
~/.config/zsh/manage_secrets.zsh backup   # writes the item list (as JSON) into secrets/
```

You need to be signed in with `op signin` first.

## Maintenance

```zsh
~/.config/zsh/update.zsh     # git pull, then Oh My Zsh and plugins; backs up first. With --yes, local changes are stashed and put back
~/.config/zsh/test_config.zsh    # loads aliases and functions, checks mise, op and PATH
~/.config/zsh/quick_test.zsh     # checks that the tools, files and links are in place
~/.config/zsh/tests/test_all.zsh # the repository's test suite
~/.config/zsh/uninstall.zsh
```

## Troubleshooting

If the shell does not start cleanly, run `~/.config/zsh/quick_test.zsh`, then check the links:

```zsh
ls -l ~/.zshrc ~/.zprofile ~/.p10k.zsh
```

If mise is not found, `brew install mise` and open a new shell; `eval "$(mise activate zsh)"` activates it in the current one.

If the installer stops with "No terminal to ask on", run it from a terminal or add `--yes`.

## Layout

```
~/.config/zsh/
├── zshrc                 # linked to ~/.zshrc
├── zprofile              # linked to ~/.zprofile (Homebrew environment)
├── install.zsh  uninstall.zsh  update.zsh
├── manage_secrets.zsh    # 1Password helper
├── test_config.zsh  quick_test.zsh
├── release.zsh           # maintainers only: tags a release
├── aliases/              # core, git, docker, tools
├── functions/
│   ├── core.zsh  dev.zsh  git.zsh  helpers.zsh  history.zsh
│   ├── kubernetes.zsh  kubernetes.config.template.zsh
│   ├── productivity.zsh  system.zsh  updates.zsh  welcome.zsh
├── plugins/              # completions, modern-tools (zoxide, fzf), oh-my-zsh, powerlevel10k
├── themes/p10k.zsh       # linked to ~/.p10k.zsh
├── secrets/              # created by the installer; not in git
├── tests/                # test_all.zsh, test_install.zsh, test_update.zsh
└── docs/CHANGELOG.md
```

## Contributing

Pull requests are welcome. Open them as drafts: CI runs when a pull request is marked ready for review; to get a new run after more pushes, mark it as draft and ready again. The same checks run locally:

```zsh
env HOME="$(mktemp -d)" ./tests/test_all.zsh   # loads every alias and function file; a throwaway HOME keeps it away from yours
./tests/test_install.zsh                       # runs install.zsh and uninstall.zsh against stand-ins in a temporary home
./tests/test_update.zsh                        # runs update.zsh against a local bare repository
```

`test_install.zsh` and `test_update.zsh` check, before and after, that your real shell files were not touched.

## Licence

MIT, see [LICENSE](LICENSE).

## Acknowledgements

- [Oh My Zsh](https://ohmyz.sh/), the zsh framework
- [Powerlevel10k](https://github.com/romkatv/powerlevel10k), the theme
- [mise](https://mise.jdx.dev/), the version manager
- [1Password CLI](https://developer.1password.com/docs/cli), secrets

#!/usr/bin/env zsh
# =============================================================================
# INSTALLER TEST - runs the real install.zsh inside a sandbox
# =============================================================================
# Usage: ./tests/test_install.zsh
#
# Everything the installer would fetch or install (brew, git, curl, sh, op,
# mise, fzf, zoxide, sysctl, ssh-agent, ssh-add) is replaced by a stand-in that
# logs its arguments and does the minimum the installer needs afterwards. The
# installer runs with a temporary HOME and a PATH that holds the stand-ins plus
# the system directories only. No network and no package installs.
#
# What is NOT fully replaced, said plainly: the installer's own last step runs
# `zsh -l -c "source ~/.zshrc"`. A login shell reads /etc/zprofile, whose
# path_helper (macOS) puts /usr/bin ahead of the stand-ins, and the installed
# zprofile, which runs the real `brew shellenv` (read-only) if Homebrew is
# there; the installed zshrc may reach the real ssh-agent and ssh-add. None of
# writes to the real HOME; the only thing it could create outside the
# temporary HOME is an ssh-agent socket in the system temp directory, and the
# run asserts afterwards that it left no new ssh-agent process behind.
#
# Isolation is checked, not assumed: the real $HOME locations the installer can
# touch are fingerprinted (existence, type, link target, size, mode, mtime;
# never contents) before and after, and any change fails the test.
#
# CI runs on Linux, so the installer's macOS check is skipped through
# ZSH_CONFIG_INSTALL_TEST=1, which only this test sets.
#
# Exit codes: 0 all passed, 1 a check failed, 130 INT, 143 TERM.

zmodload zsh/stat zsh/zpty

SRC=${0:A:h:h}
REAL_HOME=$HOME
ZSH_REAL=${commands[zsh]:-}
PERL=${commands[perl]:-}

if [[ -z "$ZSH_REAL" || -z "$PERL" ]]; then
    print -u2 "test_install: needs zsh and perl on PATH"
    exit 1
fi

SB=$(mktemp -d "${TMPDIR:-/tmp}/zsh-config-install-test.XXXXXX") || exit 1
TREE=$SB/tree
LOG=$SB/standin.log
PREFIX=$SB/brew
BIN=$SB/bin
STUB_PATH=$BIN:/usr/bin:/bin:/usr/sbin:/sbin
: > $LOG

cleanup() {
    zpty -d inst 2>/dev/null
    rm -rf "$SB"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Snapshot of the tree under test: tracked files plus untracked ones that are
# not ignored, so uncommitted edits are tested and nothing ignored (secrets/,
# editor or tool folders) is copied. Outside a git checkout, copy everything.
mkdir -p $TREE
if git -C $SRC rev-parse --git-dir >/dev/null 2>&1; then
    git -C $SRC ls-files -co --exclude-standard -z | tar -C $SRC --null -T - -cf - | tar -C $TREE -xf -
else
    tar -C $SRC -cf - . | tar -C $TREE -xf -
fi

# ssh-agent processes that exist before the run, to prove none is left behind
agents() { pgrep -x ssh-agent 2>/dev/null | sort; }
AGENTS_BEFORE=$(agents)

PASSED=0
FAILED=0
ok()   { (( PASSED++ )); print -r -- "PASS $1"; }
bad()  { (( FAILED++ )); print -r -- "FAIL $1"; [[ -n "${2:-}" ]] && print -r -- "     $2"; }
check() { # check <description> <command...>
    local d=$1; shift
    if "$@"; then ok "$d"; else bad "$d"; fi
}

# -----------------------------------------------------------------------------
# Stand-ins
# -----------------------------------------------------------------------------
mkdir -p $BIN
cat > $BIN/standin <<'EOF'
#!/bin/sh
# Stand-in for a tool the installer would fetch or install. Logs "name args".
name=${0##*/}
line=$name
for a in "$@"; do line="$line $a"; done
printf '%s\n' "$line" >> "$ZC_TEST_LOG"
case $name in
  brew)
    case $1 in
      --prefix) echo "$ZC_TEST_PREFIX" ;;
      list) [ -d "$ZC_TEST_PREFIX/share/$2" ]; exit $? ;;
      install)
        shift
        for p in "$@"; do
          case $p in -*|1password-cli) ;; *) mkdir -p "$ZC_TEST_PREFIX/share/$p" ;; esac
        done ;;
    esac ;;
  git)
    case $1 in
      clone)
        shift
        for dest in "$@"; do :; done
        mkdir -p "$dest/.git"
        case " $* " in
          *vish288/zsh-config*)
            tar -C "$ZC_TEST_TREE" -cf - . | tar -C "$dest" -xf - ;;
        esac ;;
    esac ;;
  sh)
    case " $* " in
      *" --unattended "*)
        mkdir -p "$HOME/.oh-my-zsh/custom/themes" "$HOME/.oh-my-zsh/custom/plugins"
        : > "$HOME/.oh-my-zsh/oh-my-zsh.sh" ;;
    esac ;;
  curl) echo ':' ;;
  sysctl) echo 0 ;;
  mise) [ "$1" = "--version" ] && echo "mise 0.0.0-standin" ;;
esac
exit 0
EOF
chmod +x $BIN/standin
for t in brew git curl sh op mise fzf zoxide sysctl ssh-agent ssh-add; do
    ln -s standin $BIN/$t
done
ln -s $ZSH_REAL $BIN/zsh

# -----------------------------------------------------------------------------
# Fingerprint of the real locations the installer can touch
# -----------------------------------------------------------------------------
fingerprint() {
    local root=${1:-$REAL_HOME} name p kind
    local -A st
    for name in .zshrc .zprofile .p10k.zsh .zshrc.local .config/zsh .oh-my-zsh; do
        p=$root/$name
        if [[ ! -e $p && ! -L $p ]]; then
            print -r -- "$p absent"
            continue
        fi
        if [[ -L $p ]]; then kind=link
        elif [[ -d $p ]]; then kind=dir
        else kind=file
        fi
        zstat -L -H st -- $p
        print -r -- "$p $kind link=${st[link]} size=${st[size]} mode=${st[mode]} mtime=${st[mtime]}"
    done
    print -r -- "backups: $(print -rl -- $root/.zsh-backup-*(N) | wc -l)"
}

# -----------------------------------------------------------------------------
# Runners
# -----------------------------------------------------------------------------
# Environment of every sandboxed run: nothing is inherited from the caller
# (no XDG_*, ZDOTDIR, SSH_AUTH_SOCK, HOMEBREW_*).
sandbox_env() { # sandbox_env <home>
    print -rl -- /usr/bin/env -i HOME=$1 PATH=$STUB_PATH TERM=dumb LANG=C USER=sandbox \
        ZC_TEST_LOG=$LOG ZC_TEST_TREE=$TREE ZC_TEST_PREFIX=$PREFIX ZSH_CONFIG_INSTALL_TEST=1
}

# Run the installer with no controlling terminal and stdin from /dev/null,
# which is what CI and `curl ... | zsh` without a tty look like.
OUT="" RC=0
run_installer() { # run_installer <home> <args...>
    local home=$1; shift
    local -a envcmd=("${(@f)$(sandbox_env $home)}")
    OUT=$($envcmd $PERL -MPOSIX -e 'POSIX::setsid(); exec @ARGV or die "exec: $!"' \
        $ZSH_REAL $SRC/${TARGET:-install.zsh} "$@" </dev/null 2>&1)
    RC=$?
}

# Run the installer on a pseudo-terminal, wait for the prompt, send an answer.
# stdin_null=1 makes standard input /dev/null so only /dev/tty can be read.
run_installer_pty() { # run_installer_pty <home> <answer> <stdin_null>
    local home=$1 answer=$2 stdin_null=$3 redir=""
    local rcfile=$SB/pty.rc outfile=$SB/pty.out
    rm -f $rcfile $outfile
    (( stdin_null )) && redir="</dev/null"
    local -a envcmd=("${(@f)$(sandbox_env $home)}")
    # The installer's output goes to a file, the pty is only its terminal; the
    # test never reads the pty (zpty reads can block), it polls the file.
    zpty -b inst "( ${(j: :)envcmd} $ZSH_REAL $SRC/install.zsh $redir >$outfile 2>&1; echo \$? > $rcfile )"
    local i sent=0
    # 30 s ceiling, then RC=999: an installer that never prompts cannot hang the test.
    for (( i = 0; i < 300; i++ )); do
        if (( ! sent )) && [[ -f $outfile && "$(<$outfile)" == *'(y/N): '* ]]; then
            zpty -w inst "$answer"
            sent=1
        fi
        [[ -f $rcfile ]] && break
        sleep 0.1
    done
    OUT=$([[ -f $outfile ]] && cat $outfile)
    RC=$([[ -f $rcfile ]] && cat $rcfile || print 999)
    zpty -d inst 2>/dev/null
}

perm() { # perm <path> -> octal permission bits
    local -A st
    zstat -L -H st -- $1 2>/dev/null || return 1
    printf '%o' $(( st[mode] & 8#777 ))
}

# =============================================================================
print -r -- "Installer test (sandbox: stand-ins, temporary HOME)"
BEFORE=$(fingerprint)

# Negative control: the fingerprint must notice a file appearing, a link
# changing and a file growing, or "unchanged" below proves nothing.
CTL=$SB/control
mkdir -p $CTL
ctl0=$(fingerprint $CTL)
: > $CTL/.p10k.zsh
check "fingerprint control: a new file is noticed" [ "$ctl0" != "$(fingerprint $CTL)" ]
ctl1=$(fingerprint $CTL)
print -r -- x >> $CTL/.p10k.zsh
check "fingerprint control: a changed size is noticed" [ "$ctl1" != "$(fingerprint $CTL)" ]
ctl2=$(fingerprint $CTL)
ln -s /nonexistent $CTL/.zshrc
check "fingerprint control: a new link is noticed" [ "$ctl2" != "$(fingerprint $CTL)" ]
mkdir -p $CTL/.config/zsh
ctl_has_dir() { [[ "$(fingerprint $CTL)" == *"/.config/zsh dir"* ]]; }
check "fingerprint control: a new .config/zsh is noticed" ctl_has_dir

# --- 1. No terminal, no --yes: stop, change nothing --------------------------
H=$SB/home-noyes
mkdir -p $H
print -r -- '# existing zshrc' > $H/.zshrc
SNAP_BEFORE="$(find $H | sort) $(cksum < $H/.zshrc)"
run_installer $H
SNAP_AFTER="$(find $H | sort) $(cksum < $H/.zshrc)"
check "no terminal and no --yes: exits non-zero" [ $RC -ne 0 ]
check "no terminal and no --yes: one-line message names --yes" \
    [ "$(print -r -- "$OUT" | grep -c -e '--yes')" = 1 ]
check "no terminal and no --yes: sandbox home untouched" [ "$SNAP_BEFORE" = "$SNAP_AFTER" ]
check "no terminal and no --yes: no tool was called" [ ! -s $LOG ]

# --- 2. --yes: first install over an existing ~/.zshrc -----------------------
H=$SB/home
mkdir -p $H
print -r -- '# my old zshrc' > $H/.zshrc
run_installer $H --yes
check "--yes: exits 0" [ $RC -eq 0 ]
[[ $RC -ne 0 ]] && print -r -- "$OUT" | tail -15
C=$H/.config/zsh
check "~/.zshrc links to the installed zshrc" [ "$(readlink $H/.zshrc)" = "$C/zshrc" ]
check "~/.zprofile links to the installed zprofile" [ "$(readlink $H/.zprofile)" = "$C/zprofile" ]
check "~/.p10k.zsh links to the installed theme" [ "$(readlink $H/.p10k.zsh)" = "$C/themes/p10k.zsh" ]
check "old ~/.zshrc kept as ~/.zshrc.local" \
    [ -f $H/.zshrc.local -a ! -L $H/.zshrc.local -a "$(cat $H/.zshrc.local 2>/dev/null)" = "# my old zshrc" ]
backup_has_zshrc() { local f=($H/.zsh-backup-*/.zshrc(N)); (( $#f )) }
check "old ~/.zshrc backed up" backup_has_zshrc
check "secrets/ is mode 700" [ "$(perm $C/secrets)" = 700 ]
check "secrets template is mode 600" [ "$(perm $C/secrets/secrets.zsh)" = 600 ]

# --- 3. A shell started with the config prints no glob errors -----------------
# Built from a copy of the tree under test, not from the installer's output, so
# the check holds even if the install step above failed. secrets/ is gitignored,
# so the copy has none: that is the fresh-clone state.
shell_stderr() { # shell_stderr <home> -> stderr of `source ~/.zshrc`
    local -a envcmd=("${(@f)$(sandbox_env $1)}")
    $envcmd $ZSH_REAL -c 'source "$HOME/.zshrc"' 2>&1 >/dev/null </dev/null
}
G=$SB/home-glob
mkdir -p $G/.config/zsh
tar -C $TREE -cf - . | tar -C $G/.config/zsh -xf -
rm -rf "${G:?}/.config/zsh/secrets"
ln -s $G/.config/zsh/zshrc $G/.zshrc
check "shell start, secrets/ absent: no 'no matches found'" \
    [ -z "$(shell_stderr $G | grep 'no matches found')" ]
mkdir -m 700 $G/.config/zsh/secrets
check "shell start, secrets/ empty: no 'no matches found'" \
    [ -z "$(shell_stderr $G | grep 'no matches found')" ]
print -r -- ':' > $G/.config/zsh/secrets/secrets.zsh
check "shell start, secrets/ with a file: no 'no matches found'" \
    [ -z "$(shell_stderr $G | grep 'no matches found')" ]
check "shell start in the installed home: no 'no matches found', zshrc was read" \
    [ -L $H/.zshrc -a -z "$(shell_stderr $H | grep -e 'no matches found' -e 'no such file')" ]

# --- 4. Second run keeps a hand-edited secrets file ---------------------------
[[ -f $C/secrets/secrets.zsh ]] && print -r -- '# hand edit' >> $C/secrets/secrets.zsh
SECRETS_SUM=$(cksum $C/secrets/secrets.zsh 2>/dev/null)
run_installer $H --yes
check "second run: exits 0" [ $RC -eq 0 ]
check "second run: hand-edited secrets file kept" \
    [ -f $C/secrets/secrets.zsh -a "$(cksum $C/secrets/secrets.zsh 2>/dev/null)" = "$SECRETS_SUM" ]
check "second run: secrets file still mode 600" [ "$(perm $C/secrets/secrets.zsh)" = 600 ]
check "second run: ~/.zshrc.local still the old zshrc" \
    [ "$(cat $H/.zshrc.local 2>/dev/null)" = "# my old zshrc" ]
check "second run: ~/.zshrc still a link" [ "$(readlink $H/.zshrc)" = "$C/zshrc" ]

# --- 4b. uninstall.zsh has the same prompt rules ------------------------------
# It touches only $HOME/.zshrc, .zprofile, .config/zsh, .oh-my-zsh and its own
# backup folder, all inside the sandbox home here.
TARGET=uninstall.zsh
SNAP_BEFORE="$(find $H | sort)"
run_installer $H
SNAP_AFTER="$(find $H | sort)"
check "uninstall, no terminal and no --yes: exits non-zero with the --yes message" \
    [ $RC -ne 0 -a "$(print -r -- "$OUT" | grep -c -e '--yes')" = 1 ]
check "uninstall, no terminal and no --yes: sandbox home untouched" [ "$SNAP_BEFORE" = "$SNAP_AFTER" ]
run_installer $H --yes
check "uninstall --yes: exits 0" [ $RC -eq 0 ]
check "uninstall --yes: ~/.config/zsh removed, Oh My Zsh kept" \
    [ ! -e $C -a -d $H/.oh-my-zsh ]
check "uninstall --yes: ~/.zshrc is a plain file again" [ -f $H/.zshrc -a ! -L $H/.zshrc ]
TARGET=install.zsh

# --- 5. Prompt on a terminal ---------------------------------------------------
H=$SB/home-pty-no
mkdir -p $H
run_installer_pty $H n 0
out_has() { [[ $OUT == *$1* ]] }
check "terminal prompt, answer n: cancelled" out_has "Installation cancelled"
check "terminal prompt, answer n: exit 0" [ $RC -eq 0 ]
check "terminal prompt, answer n: nothing installed" [ ! -e $H/.config -a ! -e $H/.zshrc ]

H=$SB/home-pty-yes
mkdir -p $H
run_installer_pty $H y 1
check "stdin not a terminal, /dev/tty available, answer y: installs" \
    [ $RC -eq 0 -a "$(readlink $H/.zshrc)" = "$H/.config/zsh/zshrc" ]

# --- 6. Stand-in log: expected calls, nothing else ----------------------------
LOGTXT=$(<$LOG)
has() { print -r -- "$LOGTXT" | grep -qE -e "$1"; }
check "log: Oh My Zsh fetched through the stand-ins" \
    has '^curl .*ohmyzsh/ohmyzsh/master/tools/install.sh$'
check "log: Powerlevel10k cloned into the sandbox" \
    has "^git clone --depth=1 https://github.com/romkatv/powerlevel10k.git $SB/home/"
check "log: configuration cloned into the sandbox" \
    has "^git clone https://github.com/vish288/zsh-config.git $SB/home/.config/zsh$"
check "log: brew installs the two zsh plugins" \
    has '^brew install zsh-syntax-highlighting$'
BAD=$(print -r -- "$LOGTXT" | grep -vE \
    -e '^curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh$' \
    -e '^sh -c : +--unattended$' \
    -e '^sysctl -n sysctl.proc_translated$' \
    -e "^git clone (--depth=1 )?https://github.com/[A-Za-z0-9./_-]+ $SB/home[A-Za-z0-9./_-]*$" \
    -e '^git pull origin main$' \
    -e '^brew (list|install) zsh-(autosuggestions|syntax-highlighting)$' \
    -e '^brew --prefix$' \
    -e '^mise --version$' \
    -e '^zoxide init zsh$' \
    -e '^ssh-agent -s$' \
    -e '^ssh-add --apple-use-keychain$' )
check "log: no call outside the expected set" [ -z "$BAD" ]
[[ -n "$BAD" ]] && print -r -- "$BAD" | sed 's/^/     unexpected: /'
check "log: nothing outside the sandbox is named in any call" \
    [ -z "$(print -r -- "$LOGTXT" | grep -F -e "$REAL_HOME")" ]

# --- 6b. No process left behind -----------------------------------------------
new_agents() { comm -13 <(print -r -- "$AGENTS_BEFORE") <(agents); }
check "no ssh-agent process was left running by the run" [ -z "$(new_agents)" ]

# --- 7. Real locations unchanged ---------------------------------------------
AFTER=$(fingerprint)
check "real home fingerprints unchanged (.zshrc .zprofile .p10k.zsh .zshrc.local .config/zsh .oh-my-zsh, backups)" \
    [ "$BEFORE" = "$AFTER" ]
if [[ "$BEFORE" != "$AFTER" ]]; then
    diff <(print -r -- "$BEFORE") <(print -r -- "$AFTER") | sed 's/^/     /'
fi

print -r -- ""
print -r -- "Passed: $PASSED  Failed: $FAILED"
(( FAILED == 0 ))

#!/usr/bin/env zsh
# =============================================================================
# UPDATER TEST - runs the real update.zsh against a local bare "remote"
# =============================================================================
# Usage: ./tests/test_update.zsh
#
# Every case builds a throwaway git repository with a bare repository standing
# in for GitHub, clones it to <temporary HOME>/.config/zsh, and runs update.zsh
# with that HOME. No network. Git runs with no system or global configuration
# (so no signing, hooks or identity of the person running the test) and with a
# fixed identity from the environment.
#
# Isolation is checked, not assumed: the real $HOME locations the updater could
# reach (.config/zsh, .oh-my-zsh, .zshrc, .zprofile, .p10k.zsh, .zshrc.local,
# .zsh-update-backup-*) are fingerprinted before and after (existence, type,
# link target, size, mode, mtime; never contents) and any change fails the test.
#
# Cases (all with local edits to a tracked file unless stated):
#   a  --yes, already up to date          -> the edit is still there, no stash left
#   b  --yes, remote has a new commit     -> pulled, the edit is back, no stash left
#   c  --yes, NO edits, an older stash labelled "Auto-stash before update"
#                                         -> that stash is not touched or applied
#   d  --yes, staged-only change          -> treated as a local change
#   e  --yes, edit conflicts with upstream-> stops, non-zero, names the stash, keeps it
#   f  no terminal, no --yes              -> stops before changing anything
#   g  --yes, no edits, new commit        -> plain update
#
# Exit codes: 0 all passed, 1 a check failed, 130 INT, 143 TERM.

zmodload zsh/stat

SRC=${0:A:h:h}
REAL_HOME=$HOME
ZSH_REAL=${commands[zsh]:-}
PERL=${commands[perl]:-}
GIT_REAL=${commands[git]:-}

if [[ -z "$ZSH_REAL" || -z "$PERL" || -z "$GIT_REAL" ]]; then
    print -u2 "test_update: needs zsh, perl and git on PATH"
    exit 1
fi

SB=$(mktemp -d "${TMPDIR:-/tmp}/zsh-config-update-test.XXXXXX") || exit 1
cleanup() { rm -rf "$SB"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

PASSED=0
FAILED=0
ok()  { (( PASSED++ )); print -r -- "PASS $1"; }
bad() { (( FAILED++ )); print -r -- "FAIL $1"; }
check() { # check <description> <command...>
    local d=$1; shift
    if "$@"; then ok "$d"; else bad "$d"; fi
}

# git with nothing from the person running the test
mkdir -p $SB/githome
G() {
    /usr/bin/env -i HOME=$SB/githome PATH=${GIT_REAL:h}:/usr/bin:/bin GIT_CONFIG_NOSYSTEM=1 \
        GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 \
        GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid \
        GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid \
        $GIT_REAL "$@"
}

fingerprint() {
    local root=$REAL_HOME name p kind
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
    print -r -- "backups: $(print -rl -- $root/.zsh-update-backup-*(N) | wc -l)"
}

# new_case <name>: remote.git, a work clone to push from, and HOME/.config/zsh
new_case() {
    local n=$1
    R=$SB/$n/remote.git W=$SB/$n/work H=$SB/$n/home C=$SB/$n/home/.config/zsh
    mkdir -p $SB/$n $H/.config
    G init -q --bare -b main $R
    G init -q -b main $W
    print -rl -- top middle bottom > $W/zshrc
    print -r -- readme > $W/README.md
    G -C $W add .
    G -C $W commit -q -m initial
    G -C $W remote add origin $R
    G -C $W push -q origin main
    G clone -q $R $C
    : > $H/.zshrc   # update.zsh finishes by sourcing it in a login shell
}
upstream_commit() { # change line 1 upstream and push
    print -rl -- top-upstream middle bottom > $W/zshrc
    G -C $W commit -q -am "upstream change"
    G -C $W push -q origin main
}
local_edit() { print -r -- 'local edit' >> $C/zshrc; }
nstash() { G -C $C stash list | wc -l | tr -d ' '; }
head_is_remote() { [[ "$(G -C $C rev-parse HEAD)" == "$(G -C $R rev-parse main)" ]]; }
file_has() { grep -qx -e "$2" "$1"; }
out_has() { [[ -n "$1" && "$OUT" == *"$1"* ]]; }

OUT="" RC=0
# Run update.zsh in its own session (no controlling terminal) with stdin from /dev/null.
run_update() { # run_update <args...>
    OUT=$(/usr/bin/env -i HOME=$H PATH=${GIT_REAL:h}:/usr/bin:/bin:/usr/sbin:/sbin TERM=dumb LANG=C \
        GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 \
        GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid \
        GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid \
        $PERL -MPOSIX -e 'POSIX::setsid(); exec @ARGV or die "exec: $!"' \
        $ZSH_REAL $SRC/update.zsh "$@" </dev/null 2>&1)
    RC=$?
}

print -r -- "Updater test (local bare remote, temporary HOME)"
BEFORE=$(fingerprint)

# --- a: already up to date ---------------------------------------------------
new_case a
local_edit
run_update --yes
check "a: up to date, --yes: exits 0" [ $RC -eq 0 ]
check "a: the local edit is still in the working tree" file_has $C/zshrc 'local edit'
check "a: no stash left behind" [ "$(nstash)" = 0 ]

# --- b: remote has a new commit ----------------------------------------------
new_case b
upstream_commit
local_edit
run_update --yes
check "b: new commit, --yes: exits 0" [ $RC -eq 0 ]
check "b: the new commit was pulled" head_is_remote
check "b: upstream change present" file_has $C/zshrc top-upstream
check "b: the local edit is back" file_has $C/zshrc 'local edit'
check "b: no stash left behind" [ "$(nstash)" = 0 ]

# --- c: an older, unrelated auto-stash and no local edits ---------------------
new_case c
print -r -- 'old stash change' >> $C/zshrc
G -C $C stash push -q -m "Auto-stash before update old"
OLD_SHA=$(G -C $C rev-parse refs/stash)
upstream_commit
run_update --yes
check "c: exits 0" [ $RC -eq 0 ]
check "c: the new commit was pulled" head_is_remote
check "c: the older stash is still there, unchanged" \
    [ "$(nstash)" = 1 -a "$(G -C $C rev-parse refs/stash)" = "$OLD_SHA" ]
check "c: the older stash was not applied" [ -z "$(grep -x 'old stash change' $C/zshrc)" ]

# --- d: staged-only change ----------------------------------------------------
new_case d
upstream_commit
local_edit
G -C $C add zshrc
run_update --yes
check "d: staged change, --yes: exits 0" [ $RC -eq 0 ]
check "d: the new commit was pulled" head_is_remote
check "d: the staged edit is back" file_has $C/zshrc 'local edit'
check "d: and still staged" [ -n "$(G -C $C diff --cached --name-only)" ]
check "d: no stash left behind" [ "$(nstash)" = 0 ]

# --- e: the edit conflicts with the upstream change ---------------------------
new_case e
upstream_commit
print -rl -- top-local middle bottom > $C/zshrc
run_update --yes
check "e: conflict: exits non-zero" [ $RC -ne 0 ]
check "e: the new commit was pulled" head_is_remote
check "e: the stash is kept" [ "$(nstash)" = 1 ]
E_SHA=$(G -C $C rev-parse -q --verify refs/stash)
check "e: the message names the stash" out_has "$E_SHA"
check "e: the stash still holds the local edit" \
    [ "$(G -C $C show ${E_SHA:-HEAD}:zshrc | head -1)" = top-local ]

# --- f: no terminal, no --yes -------------------------------------------------
new_case f
upstream_commit
local_edit
BEFORE_HEAD=$(G -C $C rev-parse HEAD)
run_update
check "f: no terminal and no --yes: exits non-zero" [ $RC -ne 0 ]
check "f: the message names --yes" out_has --yes
f_unchanged() {
    [[ "$(nstash)" = 0 && "$(G -C $C rev-parse HEAD)" = "$BEFORE_HEAD" ]] && file_has $C/zshrc 'local edit'
}
check "f: nothing stashed, nothing pulled, edit still there" f_unchanged

# --- g: plain update ----------------------------------------------------------
new_case g
upstream_commit
run_update --yes
g_ok() { (( RC == 0 )) && head_is_remote; }
check "g: no local edits: exits 0 and pulled" g_ok

# --- real locations unchanged -------------------------------------------------
AFTER=$(fingerprint)
check "real home fingerprints unchanged" [ "$BEFORE" = "$AFTER" ]
if [[ "$BEFORE" != "$AFTER" ]]; then
    diff <(print -r -- "$BEFORE") <(print -r -- "$AFTER") | sed 's/^/     /'
fi

print -r -- ""
print -r -- "Passed: $PASSED  Failed: $FAILED"
(( FAILED == 0 ))

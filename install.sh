#!/bin/sh
#
# install.sh - install what pshell uses, then set it up.
#
# Two halves, in this order:
#
#   1. Packages. Quickshell and git are all pshell itself needs; everything
#      else is a feature's program, listed in wiki/getting-started.md. Each
#      one is installed from the repos when the repos have it and from the
#      AUR (through yay or paru) when they do not, so the same list works on
#      Arch and on CachyOS, where more of it is packaged.
#
#   2. Setup. The checkout, config.json, the `pshell` command on PATH, the
#      AI usage helper, and walker's elephant service.
#
# What it will not do: start the bar, enable system services, or edit your
# Hyprland config without asking. A second bar next to a running one is two
# bars, and switching on NetworkManager on a machine that runs iwd takes the
# network down. It prints those steps instead.
#
# With --update it does neither: it brings the checkout up to date, rebuilds
# the AI usage helper and restarts the shell. `pshell self-update` runs that.
#
# Safe to run again. Anything already installed or already set up is left
# as it is, and config.json is never overwritten.

set -eu

usage() {
    cat <<'EOF'
usage: install.sh [options]

Installs the packages pshell uses, then sets it up.

  -y, --yes          do not ask before installing packages
  -n, --dry-run      print what would be done, change nothing
      --core         only install what pshell itself needs (quickshell, git)
      --no-aur       never use the AUR; report what is missing instead
      --skip-packages  only do the setup
      --skip-setup     only install packages
      --update         only update pshell: pull, rebuild and restart it
  -h, --help         show this

The checkout is the one this script sits in. Run from anywhere else (piped
from curl, say), it uses $PSHELL_DIR, then the checkout ~/.local/bin/pshell
links to, then ~/.config/quickshell/pshell. It clones if there is none, and
updates the one there is.
EOF
}

yes=0
dry=0
core=0
aur=1
packages=1
setup=1
update=0
bin=$HOME/.local/bin

while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) yes=1 ;;
        -n|--dry-run) dry=1 ;;
        --core) core=1 ;;
        --no-aur) aur=0 ;;
        --skip-packages) packages=0 ;;
        --skip-setup) setup=0 ;;
        --update) update=1 packages=0 setup=0 ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'install.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

say() { printf '==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'install.sh: %s\n' "$*" >&2; exit 1; }

# Runs a command, or in a dry run only shows it.
act() {
    if [ "$dry" = 1 ]; then
        printf '    would run: %s\n' "$*"
    else
        "$@"
    fi
}

have() { command -v "$1" >/dev/null 2>&1; }

# sudo is for pacman alone, so running the whole script as root would put
# the checkout, config.json and the symlinks in root's home instead of yours.
[ "$(id -u)" != 0 ] || die "run this as yourself, not root; it asks for sudo when it needs it"

# ---------------------------------------------------------------- packages

# One line per thing to install: the packages that can provide it, best
# first, separated by |, then what it is for. The first of them already
# installed means there is nothing to do; otherwise the first the repos
# carry wins, and failing that the first one goes to the AUR. That is why
# walker is listed before walker-bin and cachy-update before arch-update:
# each is the packaged name where it is packaged.
CORE='
quickshell              pshell itself
git                     pshell itself
'

FEATURES='
matugen|matugen-bin     colours from the wallpaper
brightnessctl           screen and keyboard backlight
wl-clipboard            clipboard history
wtype                   clipboard history (pasting)
perl                    clipboard history
util-linux              clipboard history and nightlight (setpriv)
psmisc                  the privacy indicator (fuser)
hyprsunset              nightlight
cachy-update|arch-update  the update count
walker|walker-bin       the app launcher
elephant-all-bin        the app launcher (walker'"'"'s backend)
swayosd                 the volume and brightness popup
hypridle                locking on idle and before sleep
libvips|imagemagick     wallpaper thumbnails and sizes
pipewire                the volume tone (pw-play)
sound-theme-freedesktop the volume tone
glib2                   following the desktop'"'"'s light or dark setting
tailscale               the Tailscale widget
power-profiles-daemon   the power profile picker
networkmanager          the network widget and Wi-Fi tile
bluez                   the Bluetooth widget and tile
go                      building the AI usage helper
sqlite                  AI usage from opencode
'

aur_helper() {
    for h in yay paru; do
        if have "$h"; then
            printf '%s' "$h"
            return
        fi
    done
}

# pacman -T answers through provides as well as names, so tuned-ppd counts
# as power-profiles-daemon and elephant-all-bin as elephant.
installed() { pacman -T "$1" >/dev/null 2>&1; }
in_repos() { pacman -Si "$1" >/dev/null 2>&1; }

install_packages() {
    have pacman || die "pacman not found; this script is for Arch and Arch-based systems like CachyOS"

    list=$CORE
    [ "$core" = 1 ] || list="$list$FEATURES"

    repo=''
    from_aur=''
    missing=''

    say "Checking packages"
    # The here-document keeps the loop in this shell, so the lists it builds
    # survive it; a pipe would run it in a subshell and lose them.
    while read -r choices what; do
        [ -n "$choices" ] || continue

        # TLP and auto-cpufreq do the same job as power-profiles-daemon and
        # fight it if both run, so having either means you chose them.
        if [ "$choices" = power-profiles-daemon ]; then
            if installed tlp || installed auto-cpufreq; then
                note "skipping power-profiles-daemon: TLP or auto-cpufreq is installed"
                continue
            fi
        fi

        got=0
        for p in $(printf '%s' "$choices" | tr '|' ' '); do
            if installed "$p"; then
                got=1
                break
            fi
        done
        [ "$got" = 0 ] || continue

        pick=''
        for p in $(printf '%s' "$choices" | tr '|' ' '); do
            if in_repos "$p"; then
                pick=$p
                break
            fi
        done

        if [ -n "$pick" ]; then
            note "$pick ($what)"
            repo="$repo $pick"
        else
            first=${choices%%|*}
            if [ "$aur" = 1 ]; then
                note "$first, from the AUR ($what)"
                from_aur="$from_aur $first"
            else
                missing="$missing $first"
            fi
        fi
    done <<EOF
$list
EOF

    if [ -z "$repo$from_aur$missing" ]; then
        note "everything is already installed"
        return
    fi

    confirm=''
    [ "$yes" = 0 ] || confirm=--noconfirm

    if [ -n "$repo" ]; then
        say "Installing from the repos"
        # shellcheck disable=SC2086 # word splitting is the point
        act sudo pacman -S --needed $confirm $repo
    fi

    if [ -n "$from_aur" ]; then
        helper=$(aur_helper)
        if [ -n "$helper" ]; then
            say "Installing from the AUR with $helper"
            # shellcheck disable=SC2086
            act "$helper" -S --needed $confirm $from_aur
        else
            missing="$missing$from_aur"
        fi
    fi

    if [ -n "$missing" ]; then
        warn "not installed:$missing"
        warn "install yay or paru to get them from the AUR, or install them yourself; the features that use them hide until then"
    fi
}

# ---------------------------------------------------------------- setup

# Sets checkout, and old_install when it was there before and is not the one
# this script sits in.
find_checkout() {
    old_install=0
    # Piped into sh, $0 is "sh", which says nothing about where we are.
    case $0 in
        *install.sh)
            checkout=$(dirname "$(readlink -f "$0")")
            [ ! -f "$checkout/shell.qml" ] || return 0
            ;;
    esac

    checkout=${PSHELL_DIR:-}
    if [ -z "$checkout" ] && [ -L "$bin/pshell" ]; then
        checkout=$(dirname "$(dirname "$(readlink -f "$bin/pshell")")")
        [ -f "$checkout/shell.qml" ] || checkout=''
    fi
    checkout=${checkout:-$HOME/.config/quickshell/pshell}
    if [ -f "$checkout/shell.qml" ]; then
        old_install=1
        return
    fi
    [ "$update" = 0 ] || die "there is no pshell in $checkout to update"
    if [ -e "$checkout" ]; then
        die "$checkout exists but is not a pshell checkout; move it or set PSHELL_DIR"
    fi

    have git || die "git is needed to fetch pshell; install it, or run without --skip-packages"
    say "Cloning pshell into $checkout"
    act mkdir -p "$(dirname "$checkout")"
    act git clone https://github.com/hdprajwal/pshell "$checkout"
}

# A symlink at $2 pointing at $1. One that already points there is fine; one
# pointing elsewhere is replaced, since it is a link we put there or a stale
# one; a real file is left alone, because it is not ours to delete.
link() {
    target=$1
    at=$2
    if [ -L "$at" ]; then
        [ "$(readlink -f "$at")" != "$(readlink -f "$target")" ] || return 0
        act ln -sfn "$target" "$at"
    elif [ -e "$at" ]; then
        warn "$at exists and is not a symlink; leaving it alone"
        return 0
    else
        act ln -s "$target" "$at"
    fi
    note "$at -> $target"
}

# Go 1.24 or newer, read from `go env GOVERSION` (go1.27.1, with any suffix).
go_new_enough() {
    v=$(go env GOVERSION 2>/dev/null) || return 1
    v=${v#go}
    major=${v%%.*}
    rest=${v#*.}
    minor=${rest%%[!0-9]*}
    [ -n "$major" ] && [ -n "$minor" ] || return 1
    [ "$major" -gt 1 ] || { [ "$major" -eq 1 ] && [ "$minor" -ge 24 ]; }
}

# The one part of pshell that needs compiling. Without it the AI usage
# widget hides itself, so a missing or old Go is a note, not a failure.
# Go's cache makes this quick when nothing changed. The commit is left out of
# the binary, so the same source gives the same file.
build_helper() {
    helper=$bin/pshell-agents
    if ! have go || ! go_new_enough; then
        note "skipping the AI usage helper: it needs Go 1.24 or newer"
        return
    fi

    say "Building the AI usage helper"
    if [ "$dry" = 1 ]; then
        note "would run: go build -buildvcs=false -o $helper ./cmd/pshell-agents (in $checkout)"
        return
    fi
    before=$(cksum 2>/dev/null <"$helper") || before=''
    if ! (cd "$checkout" && go build -buildvcs=false -o "$helper" ./cmd/pshell-agents); then
        if [ -n "$before" ]; then
            warn "could not build pshell-agents; keeping the one you have"
        else
            warn "could not build pshell-agents; the AI usage widget stays hidden"
        fi
    elif [ "$before" = "$(cksum 2>/dev/null <"$helper")" ]; then
        note "no change to $helper"
    else
        note "built $helper"
    fi
}

do_setup() {
    conf=$HOME/.config/pshell

    say "Setting up pshell from $checkout"
    act mkdir -p "$conf" "$bin"

    if [ -e "$conf/config.json" ]; then
        note "keeping your $conf/config.json"
    else
        act cp "$checkout/config.example.json" "$conf/config.json"
        [ "$dry" = 1 ] || note "wrote $conf/config.json from config.example.json"
    fi

    link "$checkout/bin/pshell" "$bin/pshell"

    # An update has just built it.
    [ "$update" = 1 ] || build_helper

    # elephant is a user service. `elephant service enable` writes the unit
    # but does not start it, and walker without it finds nothing.
    if have elephant && have systemctl; then
        if systemctl --user is-active --quiet elephant.service 2>/dev/null; then
            note "elephant is already running"
        else
            say "Starting elephant, walker's backend"
            act elephant service enable
            act systemctl --user enable --now elephant.service || warn "could not start elephant.service"
        fi
    fi

    next_steps
}

# Offers to add the line that starts pshell with Hyprland, and prints it when
# there is nobody to ask, no config to add it to, or the answer is not yes.
autostart() {
    # Hyprland hands the command to sh, which needs quotes around a space.
    exe=$checkout/bin/pshell
    case $exe in *[!A-Za-z0-9_./-]*) exe="'$exe'" ;; esac
    conf_line="exec-once = $exe run"
    lua_line="hl.on(\"hyprland.start\", function() hl.exec_cmd(\"$exe run\") end)"

    # Hyprland reads hyprland.lua instead of hyprland.conf when it is there.
    file=''
    if [ -f "$hypr/hyprland.lua" ]; then
        # Lua allows nothing after a return at the end of the file.
        if ! grep -q '^return' "$hypr/hyprland.lua"; then
            file=$hypr/hyprland.lua
            line=$lua_line
            comment='--'
        fi
    elif [ -f "$hypr/hyprland.conf" ]; then
        file=$hypr/hyprland.conf
        line=$conf_line
        comment='#'
    fi

    if [ -n "$file" ] && [ "$dry" = 0 ] && [ -t 0 ]; then
        note "to start pshell with Hyprland, $file needs this line:"
        note "    $line"
        printf '    Add it now? [y/N] '
        read -r answer || answer=''
        case $answer in
            [Yy]|[Yy][Ee][Ss])
                if printf '\n%s pshell\n%s\n' "$comment" "$line" >>"$file"; then
                    note "added; pshell starts at your next login"
                    return
                fi
                warn "could not write to $file"
                ;;
        esac
        note "not added; you can add it yourself"
        return
    fi

    note "start pshell with Hyprland. In hyprland.conf:"
    note "    $conf_line"
    note "or in hyprland.lua (Hyprland 0.55 and later):"
    note "    $lua_line"
}

next_steps() {
    say "Next steps"

    case ":$PATH:" in
        *":$bin:"*) ;;
        *) note "add ~/.local/bin to your PATH, so the pshell command is found" ;;
    esac

    # Either way of starting it counts: qs pointed at a checkout, or the
    # pshell command's own `run`. A bare mention of pshell does not, since
    # hypridle.conf names it for the lock command.
    hypr=$HOME/.config/hypr
    if grep -rqsF --exclude-dir=.git -e "pshell run" -e "pshell' run" "$hypr" 2>/dev/null; then
        note "your Hyprland config already starts pshell"
    elif grep -rqsF --exclude-dir=.git -e "qs -p $checkout" -e "quickshell/pshell" "$hypr" 2>/dev/null; then
        note "your Hyprland config already starts pshell. If it uses \`qs -p\`, this uses less memory:"
        note "    $checkout/bin/pshell run"
    else
        autostart
    fi

    # pshell is the notification server, and only one can own the name.
    for d in mako swaync dunst; do
        if have pgrep && pgrep -x "$d" >/dev/null 2>&1; then
            note "$d is running; stop it, pshell serves notifications itself"
        fi
    done
    if have systemctl && systemctl --user is-active --quiet dms.service 2>/dev/null; then
        note "DankMaterialShell is running; stop it first: systemctl --user disable --now dms.service"
    fi

    # Active counts as well as enabled: power-profiles-daemon, for one, is
    # started over D-Bus and is never enabled at all.
    for unit in NetworkManager bluetooth power-profiles-daemon tailscaled; do
        if have systemctl \
            && systemctl cat "$unit.service" >/dev/null 2>&1 \
            && ! systemctl is-enabled --quiet "$unit.service" 2>/dev/null \
            && ! systemctl is-active --quiet "$unit.service" 2>/dev/null; then
            note "$unit is installed but not enabled; enable it if you want it: sudo systemctl enable --now $unit"
        fi
    done

    # Only fails when no shell is running from this checkout.
    if "$checkout/bin/pshell" lock isLocked >/dev/null 2>&1; then
        note "pshell is running"
    else
        case ":$PATH:" in
            *":$bin:"*) note "then start it: pshell run -d" ;;
            *) note "then start it: $bin/pshell run -d" ;;
        esac
    fi
}

# ---------------------------------------------------------------- update

in_checkout() { git -C "$checkout" "$@"; }

# Everything that can stop an update is checked before any file changes.
do_update() {
    have git || die "git is needed to update pshell"
    [ -e "$checkout/.git" ] || die "$checkout is not a git clone, so it cannot be updated"

    say "Updating pshell in $checkout"
    if [ "$dry" = 1 ]; then
        note "would pull, rebuild the AI usage helper and restart the shell"
        return
    fi

    branch=$(in_checkout symbolic-ref --quiet --short HEAD) || branch='no branch'
    [ "$branch" = main ] || die "nothing changed: the checkout is on $branch, not main. To switch:
    git -C $checkout switch main"
    in_checkout rev-parse --verify --quiet '@{upstream}' >/dev/null \
        || die "nothing changed: main does not follow a remote. To fix that:
    git -C $checkout branch --set-upstream-to=origin/main"

    # Prints true or false, and fails when no shell runs from this checkout.
    locked=$("$checkout/bin/pshell" lock isLocked 2>/dev/null) || locked=stopped
    [ "$locked" != true ] || die "nothing changed: the screen is locked, and an update restarts the shell"

    in_checkout fetch --quiet || die "nothing changed: could not fetch from the remote"
    old=$(in_checkout rev-parse HEAD)
    new=$(in_checkout rev-parse '@{upstream}')

    if in_checkout merge-base --is-ancestor "$new" "$old"; then
        note "already up to date, at $(in_checkout log -1 --format='%h %s')"
        mkdir -p "$bin"
        build_helper
        return
    fi
    in_checkout merge-base --is-ancestor "$old" "$new" \
        || die "nothing changed: the checkout has commits that are not on the remote. To put them on top of the update:
    git -C $checkout pull --rebase --autostash"

    check_edits
    # Not merge --autostash: it drops edits that are only staged. Ctrl-C has to
    # wait until the edits are back.
    trap : HUP INT TERM
    [ -z "$edits" ] || in_checkout reset --quiet --hard
    status=0
    out=$(in_checkout merge --ff-only --no-overwrite-ignore "$new" 2>&1) || status=$?
    put_back_edits
    trap - HUP INT TERM
    if [ "$status" != 0 ]; then
        printf '%s\n' "$out" >&2
        die "nothing changed: git could not update the checkout"
    fi
    note "new commits ($(in_checkout rev-list --count "$old..$new")):"
    in_checkout --no-pager log --no-decorate --format='      %h %s' "$old..$new"
    [ -z "$edits" ] || note "kept your local edits"

    mkdir -p "$bin"
    build_helper

    if [ "$locked" = stopped ]; then
        note "no shell is running from $checkout, so none was restarted"
        return
    fi
    say "Restarting the shell"
    "$checkout/bin/pshell" restart || restart_failed
}

# Tries the update on the local edits without touching a file. The commit
# that holds them is kept under refs/pshell/local-edits as a backup.
check_edits() {
    # Git does not save these two, and would then write over them.
    if in_checkout ls-files -v | grep -q '^[a-z]'; then
        die "nothing changed: some files are marked assume-unchanged, which hides edits to them:
$(in_checkout ls-files -v | sed -n 's/^[a-z] /    /p')
Undo it with: git -C $checkout update-index --no-assume-unchanged <file>"
    fi
    in_checkout -c core.quotePath=false diff --name-only --no-renames --diff-filter=D HEAD \
        | while IFS= read -r path; do
            [ ! -d "$checkout/$path" ] || [ -L "$checkout/$path" ] || die "nothing changed: $path is now a directory. Move it, then try again."
            while path=$(dirname "$path") && [ "$path" != . ]; do
                [ -d "$checkout/$path" ] && [ ! -L "$checkout/$path" ] || [ ! -e "$checkout/$path" ] \
                    || die "nothing changed: $path is no longer a directory. Move it, then try again."
            done
        done

    edits=$(in_checkout stash create) || die "nothing changed: git could not save your local edits"
    [ -n "$edits" ] || return 0
    in_checkout update-ref refs/pshell/local-edits "$edits"

    status=0
    out=$(in_checkout -c core.quotePath=false merge-tree --write-tree --name-only --no-messages \
        --merge-base="$old" "$edits" "$new" 2>&1) || status=$?
    case $status in
        0) ;;
        1) die "nothing changed: the update and your local edits change the same lines in:
$(printf '%s\n' "$out" | sed '1d; s/^/    /')
Commit or undo those edits, then try again." ;;
        *) die "nothing changed: git could not check your local edits against the update:
$out" ;;
    esac
}

# Staged edits stay staged, unless the update changed the lines around them.
# Then the edits also go in the stash, since the staged version is only there.
put_back_edits() {
    [ -n "$edits" ] || return 0
    ! in_checkout stash apply --quiet --index "$edits" >/dev/null 2>&1 || return 0
    in_checkout stash store -m "pshell update" "$edits"
    if in_checkout stash apply --quiet "$edits" >/dev/null 2>&1; then
        warn "your staged edits are no longer staged. A copy from before is in: git -C $checkout stash list"
    else
        warn "could not put your local edits back. They are safe in: git -C $checkout stash list"
    fi
}

restart_failed() {
    # It can also fail with the shell still up, such as when it just locked.
    case $("$checkout/bin/pshell" lock isLocked 2>/dev/null) in
        true|false) die "pshell is updated, but the shell was not restarted. Run: pshell restart" ;;
    esac

    say "The new version did not start, going back to the old one"
    # The old version may have no restart command, so the new one's is used.
    script=$(mktemp)
    in_checkout show "$new:bin/pshell" >"$script"
    trap : HUP INT TERM
    in_checkout reset --quiet --hard "$old"
    put_back_edits
    build_helper
    if PSHELL_DIR=$checkout sh "$script" restart; then
        rm -f "$script"
        die "the update was undone, because the new version did not start"
    fi
    rm -f "$script"
    die "the update was undone, but the old version did not start either. Run: pshell run"
}

# ---------------------------------------------------------------- main

# Called on the last line, so sh has read the whole script before anything
# runs. An update replaces this file, and a download can stop halfway.
main() {
    # Piped into sh, stdin is this script, so pacman's questions are asked
    # on the terminal.
    case $0 in
        *install.sh) steps ;;
        *)
            if [ ! -t 0 ] && (: </dev/tty) 2>/dev/null; then
                steps </dev/tty
            else
                steps
            fi
            ;;
    esac
}

steps() {
    [ "$dry" = 0 ] || say "Dry run: nothing will be changed"
    [ "$packages" = 0 ] || install_packages
    if [ "$setup" = 1 ] || [ "$update" = 1 ]; then
        find_checkout
        # Installing over an install that is already there updates it.
        if [ "$old_install" = 1 ] && [ -e "$checkout/.git" ]; then
            update=1
        fi
        [ "$update" = 0 ] || do_update
        [ "$setup" = 0 ] || do_setup
    fi
    say "Done"
}

main

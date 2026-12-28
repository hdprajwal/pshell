#!/bin/sh
#
# Whether a program has a camera open, for Widgets/Privacy/Privacy.qml.
#
#   camera.sh [<dev> <sys>]
#       Print "yes", "no", or "unknown" when there is a camera but no way to
#       check it. The tests pass their own /dev and /sys.
#
# fuser knows the answer, but it looks through the open files of every
# process, and the bar asks every couple of seconds. So the kernel is asked
# first. An open camera holds its driver's module, and a module held by
# nothing has a refcnt of 0. For a USB camera (uvcvideo) that 0 means closed,
# and reading it starts no other program.
#
# Everything else goes to fuser. A count above 0 is not proof: a program
# holding /dev/media0 raises it too. And a 0 is only trusted from uvcvideo,
# because another driver may keep its video nodes in a second module.
#
# fuser cannot look into every process: not another user's, and not one that
# hides its files. A USB camera held by one of those still counts as in use,
# because the count shows it. A camera on another driver does not.

dev="${1:-/dev}"
sys="${2:-/sys}"
uvc="$sys/module/uvcvideo"

# How many hold the USB camera driver, or nothing if that cannot be read.
count() {
    users=
    { read -r users <"$uvc/refcnt"; } 2>/dev/null
}

ask=no
held=no
for node in "$dev"/video*; do
    [ -e "$node" ] || continue
    users=
    if [ "$sys/class/video4linux/${node##*/}/device/driver/module" -ef "$uvc" ]; then
        count
        [ "${users:-0}" = 0 ] || held=yes
    fi
    [ "$users" = 0 ] || ask=yes
done

if [ $ask = no ]; then
    echo no
    exit
fi

if ! command -v fuser >/dev/null; then
    [ $held = yes ] && echo yes || echo unknown
    exit
fi

# fuser names each node it finds open on stderr, as "/dev/video0:".
set -- "$dev"/video*
for node in "$dev"/media*; do
    [ -e "$node" ] && set -- "$@" "$node"
done
open=$(fuser "$@" 2>&1 >/dev/null)

for node in "$dev"/video*; do
    case "$open" in *"$node:"*) echo yes; exit ;; esac
done
for node in "$dev"/media*; do
    case "$open" in *"$node:"*) echo no; exit ;; esac
done

# Held, by nobody fuser can see. Counted again, in case the camera was closed
# while fuser was looking.
[ $held = yes ] && count
[ $held = yes ] && [ "${users:-0}" != 0 ] && echo yes || echo no

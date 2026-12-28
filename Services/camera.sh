#!/bin/sh
#
# Whether a program has a camera open, for Widgets/Privacy/Privacy.qml.
#
#   camera.sh [<dev> <sys>]
#       Print "yes" or "no". The tests pass their own /dev and /sys.
#
# fuser knows the answer, but it looks through the open files of every
# process, and the bar asks every couple of seconds. So the kernel is asked
# first. An open camera holds its driver's module, and a module held by
# nothing has a refcnt of 0. For a USB camera (uvcvideo) that 0 means closed,
# and reading it starts no other program.
#
# Everything else goes to fuser. A count above 0 is not proof: a program
# holding /dev/media0 raises it too. And a 0 is only trusted from uvcvideo,
# because another driver may keep its video nodes in a second module. The
# worst a camera this does not know can do is cost more CPU, not go unseen.
#
# fuser only sees processes this user may look into, so a camera opened by
# another user or by root is not reported.

dev="${1:-/dev}"
sys="${2:-/sys}"
uvc="$sys/module/uvcvideo"

ask=no
held=no
for node in "$dev"/video*; do
    [ -e "$node" ] || continue
    users=
    if [ "$sys/class/video4linux/${node##*/}/device/driver/module" -ef "$uvc" ]; then
        { read -r users <"$uvc/refcnt"; } 2>/dev/null
        [ "${users:-0}" = 0 ] || held=yes
    fi
    [ "$users" = 0 ] || ask=yes
done

if [ $ask = no ]; then
    echo no
elif command -v fuser >/dev/null; then
    fuser "$dev"/video* >/dev/null 2>&1 && echo yes || echo no
else
    echo $held
fi

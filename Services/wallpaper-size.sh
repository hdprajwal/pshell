#!/bin/sh
# Prints a picture's own size as "<width> <height>", read from its header
# without decoding it. Prints nothing when that cannot be done: not an image,
# or neither ImageMagick nor libvips installed.
#
# usage: wallpaper-size.sh <path>
#
# The file goes in on stdin because both tools read more than a name out of a
# path: `a[0].jpg` is a frame number to one and a list of options to the
# other.

[ -r "$1" ] || exit 0

size=
if command -v magick >/dev/null; then
    # An animated picture prints a line per frame, hence the head.
    size=$(magick identify -ping -format '%w %h\n' - <"$1" 2>/dev/null | head -n 1)
fi
if [ -z "$size" ] && command -v vipsheader >/dev/null; then
    size=$(VIPS_WARNING=0 vipsheader stdin <"$1" 2>/dev/null |
        sed -n 's|^\([0-9][0-9]*\)x\([0-9][0-9]*\) .*$|\1 \2|p' | head -n 1)
fi
[ -z "$size" ] || printf '%s\n' "$size"

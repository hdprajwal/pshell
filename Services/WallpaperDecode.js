.pragma library

// The wallpaper's arithmetic and the crossfade's decisions, kept out of the
// QML so `node --test` can load them the way tests/load-qml-js.mjs loads the
// others.
//
// A picture is { url, width, height }: what to load and the sourceSize to
// load it at. -1 by -1 is Qt's "no sourceSize", the file's own size.

// "5760 3840" from Services/wallpaper-size.sh, or null for anything else.
function parseSize(text) {
    const parts = /^(\d+) (\d+)$/.exec(String(text || "").trim());
    if (!parts)
        return null;
    const width = Number(parts[1]);
    const height = Number(parts[2]);
    return width > 0 && height > 0 ? { width: width, height: height } : null;
}

// The sourceSize for a picture that has to cover a screen, both in physical
// pixels.
//
// Under PreserveAspectCrop Qt takes sourceSize as the area to cover and
// scales a decode up to it as well as down. So a picture that is short on
// either side is left at its own size, and so is one whose size nobody could
// read.
function decodeSize(own, screen) {
    if (!own || own.width < screen.width || own.height < screen.height)
        return { width: -1, height: -1 };
    return { width: screen.width, height: screen.height };
}

function same(a, b) {
    return a.url === b.url && a.width === b.width && a.height === b.height;
}

// What the background window should do next. `front` and `back` are the
// pictures in the slot on top and the hidden one, `loading` is whether the
// hidden one is still decoding.
//
//   wait     nothing yet: `wanted` is null while its size is being read, and
//            both slots are on screen during a fade
//   release  `wanted` is already on top, so the hidden slot can be emptied
//   load     put `wanted` in the hidden slot
//   show     the hidden slot has it: fade
//
// Asked again after every change, load and fade, always about the newest
// `wanted`. That is what makes quick back-to-back changes end on the last.
function nextStep(wanted, fading, front, back, loading) {
    if (!wanted || fading)
        return "wait";
    if (same(front, wanted))
        return "release";
    if (!same(back, wanted))
        return "load";
    return loading ? "wait" : "show";
}

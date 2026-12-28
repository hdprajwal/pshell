pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "WallpaperDecode.js" as Decode

// What size to decode a wallpaper at, for the desktop and the lock alike.
//
// A 5760x3840 picture is 88 MB decoded, whatever the screen. Decoded at the
// size of a 1080p screen it is about 9 MB. The two windows ask here rather
// than each working it out, because Qt only shares a decoded picture between
// two Images when the url, the size and the fill mode all match.
Singleton {
    id: root

    // Screen name -> its size in physical pixels, as { width, height }.
    //
    // Reported by the background window on that screen, which covers all of
    // it. ShellScreen cannot answer this: it rounds the scale up to a whole
    // number, so a 1080p screen at 1.5 reads as 2560x1440.
    property var screens: ({})

    function setScreen(name, width, height) {
        const known = root.screens[name];
        if (known && known.width === width && known.height === height)
            return;
        const next = Object.assign({}, root.screens);
        next[name] = { width: width, height: height };
        root.screens = next;
    }

    // The picture to load for `path` on that screen, in the shape
    // WallpaperDecode.js describes, or null while a size is still missing.
    // Decoding must wait for it: guessing first would decode the original,
    // which is the thing this avoids.
    function picture(path, screenName) {
        if (path === "")
            return { url: "", width: -1, height: -1 };
        const screen = root.screens[screenName];
        const probe = probes.instances.find(p => p.modelData === path);
        if (!screen || !probe || !probe.done)
            return null;
        const size = Decode.decodeSize(probe.size, screen);
        return { url: "file://" + path, width: size.width, height: size.height };
    }

    // One probe per wallpaper in use. A path that leaves takes its answer
    // with it, so a file changed since is measured again when it comes back.
    Variants {
        id: probes

        model: [...new Set([Config.wallpaperPath, Config.lock.wallpaperPath])].filter(p => p !== "")

        Process {
            required property string modelData

            property var size: null
            property bool done: false

            // timeout, because the wallpaper waits for this.
            command: ["timeout", "5", "sh", Quickshell.shellDir + "/Services/wallpaper-size.sh", modelData]
            running: true
            stdout: StdioCollector {
                id: out
            }
            onExited: {
                size = Decode.parseSize(out.text);
                done = true;
            }
        }
    }
}

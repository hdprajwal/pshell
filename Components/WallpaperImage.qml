import QtQuick
import "../Services/WallpaperDecode.js" as Decode

// A wallpaper, decoded at the size WallpaperDecode worked out for it. The
// desktop and the lock both draw with this one, so that their settings match
// and Qt can give them the same decoded picture.
Image {
    id: root

    // What is loaded, or loading. Set through take().
    property var picture: ({ url: "", width: -1, height: -1 })

    // Not bindings on source and sourceSize: each one starts a load when it
    // changes, and QML does not say which goes first. The wrong way round
    // decodes the picture at its own size, then again at the right one.
    function take(next) {
        if (Decode.same(root.picture, next))
            return;
        root.picture = next;
        root.source = "";
        root.sourceSize = Qt.size(next.width, next.height);
        root.source = next.url;
    }

    fillMode: Image.PreserveAspectCrop
    // Decoded off-thread so a 4K photograph never stalls the shell, and
    // cached because that is where the sharing happens.
    asynchronous: true
    cache: true
}

import QtQuick
import "../Services/WallpaperDecode.js" as Decode

// Shows one wallpaper at a time and crossfades to the next: two slots, one
// on top and one hidden. A slot with nothing in it, or with a file that is
// not an image, draws nothing, so whatever is underneath shows through.
//
// Apart from Wallpaper.qml so that tests/wallpaper-fade.test.mjs can run it
// without a compositor.
Item {
    id: root

    // What belongs on screen, as { url, width, height }, or null until its
    // size is known. Services/WallpaperDecode.js has the details.
    property var wanted: null

    // Which of the two slots is on top. Flipping it is the crossfade: both
    // opacities are bound to it and both carry the Behavior below.
    property bool frontIsA: true
    readonly property Slot front: frontIsA ? a : b
    readonly property Slot back: frontIsA ? b : a
    readonly property bool fading: front.opacity < 1

    onWantedChanged: advance()
    Component.onCompleted: advance()

    // Once the fade ends: empties the hidden slot, so the shell holds one
    // decoded picture and not two, or goes on to whatever was picked in the
    // meantime. Not sooner, because a slot still fading out cannot take a new
    // picture without a visible jump.
    onFadingChanged: advance()

    function step() {
        return Decode.nextStep(wanted, fading, front.picture, back.picture, back.status === Image.Loading);
    }

    function advance() {
        if (step() === "load")
            back.take(wanted);
        // Asked again, because a picture the lock already holds is ready at
        // once, and a cleared wallpaper has nothing to load. A file that is
        // not an image counts as done too.
        switch (step()) {
        case "release":
            back.clear();
            break;
        case "show":
            frontIsA = !frontIsA;
            break;
        }
    }

    Slot {
        id: a
        shown: root.frontIsA
    }

    Slot {
        id: b
        shown: !root.frontIsA
    }

    component Slot: WallpaperImage {
        // Whether this slot is the one on top. The Behavior turns every flip
        // of root.frontIsA into the crossfade -- one slot animates 0 to 1
        // while the other runs the same curve down, so no state machine is
        // needed.
        property bool shown: false

        function clear() {
            take({ url: "", width: -1, height: -1 });
        }

        anchors.fill: parent

        opacity: shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 400
                easing.type: Easing.InOutQuad
            }
        }

        // The fade starts only once the incoming image has decoded. Fading
        // toward an image that is not ready shows the fallback colour through
        // the gap and reads as a flash -- the exact thing the crossfade
        // exists to avoid. Later, not now: take() passes through statuses of
        // its own on the way to loading.
        onStatusChanged: Qt.callLater(root.advance)
    }
}

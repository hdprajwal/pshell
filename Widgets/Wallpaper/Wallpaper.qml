import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Components
import qs.Services
import qs.Commons
import qs.Commons as Commons
import "../../Services/WallpaperDecode.js" as Decode

// The desktop background, painted by pshell itself. Nothing else on this
// machine draws one -- no swww, no swaybg, no hyprpaper -- so this window is
// not decoration, it is the wallpaper.
//
// The middle of three weighed options: Omarchy restarts swaybg on every
// change, which is an extra process and a visible flash; DMS ships eleven
// hundred lines of shader transitions. This is one window per screen, two
// Images and an opacity crossfade -- no shaders, no process, no flash.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: bgWindow

        required property var modelData

        screen: modelData

        // Background, not Bottom: Bottom still sits above other layer
        // surfaces that expect to be on the floor. Background is the floor.
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "pshell:wallpaper"

        // Mandatory, and the trap of this whole file: an anchored layer
        // surface reserves the space it covers by default, and this one
        // covers the entire screen -- so without Ignore the compositor
        // pushes every other window into a zero-sized strip and the desktop
        // is gone. The wallpaper must occupy the screen without claiming it.
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"

        // Which of the two slots is on top. Flipping it is the crossfade:
        // both opacities are bound to it and both carry the Behavior below.
        property bool frontIsA: true
        readonly property Slot front: frontIsA ? a : b
        readonly property Slot back: frontIsA ? b : a
        readonly property bool fading: front.opacity < 1

        // What belongs on screen, or null until its size is known.
        //
        // From wallpaperPath, not wallpaper -- the same trap Theme.qml
        // records: the change signal for the key being edited arrives before
        // the property derived from it has re-evaluated.
        readonly property var wanted: WallpaperDecode.picture(Config.wallpaperPath, modelData.name)

        onWantedChanged: advance()
        Component.onCompleted: advance()

        // Emptied as the fade ends, so the shell holds one decoded picture
        // and not two. Then on to whatever was picked during the fade: a slot
        // still fading out cannot take a new picture without a visible jump.
        onFadingChanged: {
            if (fading)
                return;
            back.clear();
            advance();
        }

        function step() {
            return Decode.nextStep(wanted, fading, front.picture, back.picture, back.status === Image.Loading);
        }

        function advance() {
            if (step() === "load")
                back.take(wanted);
            // Asked again, because a picture the lock already holds is ready
            // at once, and a cleared wallpaper has nothing to load. A file
            // that is not an image counts as done too: it fades to the
            // colour below.
            switch (step()) {
            case "release":
                back.clear();
                break;
            case "show":
                frontIsA = !frontIsA;
                break;
            }
        }

        // The size the compositor settled on, in physical pixels. On a timer
        // because a new surface goes through a few sizes and scales on its
        // way there, and each would be a decode.
        onWidthChanged: settle.restart()
        onHeightChanged: settle.restart()
        onDevicePixelRatioChanged: settle.restart()

        Timer {
            id: settle

            interval: 50
            onTriggered: {
                if (bgWindow.width > 0 && bgWindow.height > 0)
                    WallpaperDecode.setScreen(bgWindow.modelData.name, Math.round(bgWindow.width * bgWindow.devicePixelRatio), Math.round(bgWindow.height * bgWindow.devicePixelRatio));
            }
        }

        // Underneath both images, always. An unset wallpaper, a typo in the
        // path and a file that is not an image all land here, and all three
        // must leave a desktop in the theme's colour rather than a black
        // hole.
        Rectangle {
            anchors.fill: parent
            color: Commons.Color.background
        }

        Slot {
            id: a
            shown: bgWindow.frontIsA
        }

        Slot {
            id: b
            shown: !bgWindow.frontIsA
        }

        component Slot: WallpaperImage {
            // Whether this slot is the one on top. The Behavior turns every
            // flip of bgWindow.frontIsA into the crossfade -- one slot animates
            // 0 to 1 while the other runs the same curve down, so no state
            // machine is needed.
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

            // The fade starts only once the incoming image has decoded.
            // Fading toward an image that is not ready shows the fallback
            // colour through the gap and reads as a flash -- the exact thing
            // the crossfade exists to avoid. Later, not now: take() passes
            // through statuses of its own on the way to loading.
            onStatusChanged: Qt.callLater(bgWindow.advance)
        }
    }
}

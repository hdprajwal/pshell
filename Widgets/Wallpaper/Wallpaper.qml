import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Components
import qs.Services
import qs.Commons
import qs.Commons as Commons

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

        // The size the compositor settled on, in physical pixels. On a timer
        // because a new surface goes through a few sizes and scales on its
        // way there, and each would be a decode.
        onWidthChanged: settle.restart()
        onHeightChanged: settle.restart()
        onDevicePixelRatioChanged: settle.restart()
        Component.onDestruction: WallpaperDecode.dropScreen(modelData.name)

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

        WallpaperFade {
            anchors.fill: parent
            // wallpaperPath, not wallpaper -- the same trap Theme.qml
            // records: the change signal for the key being edited arrives
            // before the property derived from it has re-evaluated.
            wanted: WallpaperDecode.picture(Config.wallpaperPath, bgWindow.modelData.name)
        }
    }
}

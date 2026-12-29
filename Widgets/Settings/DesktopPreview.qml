import QtQuick
import Quickshell.Widgets
import qs.Services
import qs.Commons
import qs.Commons as Commons

// The desktop in miniature: the wallpaper, and the bar on whichever edge it
// is on. Anything put in `scene` is drawn over them.
Item {
    id: root

    property bool showBar: true
    property alias scene: sceneItem.data

    readonly property int barSize: Style.space(9)
    // How far a bar on that edge reaches in, for a scene that stays clear.
    readonly property int sceneTop: showBar && Config.position === "top" ? barSize : 0
    readonly property int sceneBottom: showBar && Config.position === "bottom" ? barSize : 0

    implicitHeight: Math.round(width * 9 / 16)
    height: implicitHeight

    ClippingRectangle {
        anchors.fill: parent
        radius: Style.cornerRadius
        color: Style.normalFill

        Image {
            // The cached copy. The original is only for a wallpaper from
            // outside the folder, which has none.
            readonly property string cached: Wallpaper.preview(Wallpaper.current) || Wallpaper.thumb(Wallpaper.current)
            readonly property bool foreign: Wallpaper.current !== "" && Wallpaper.entries.indexOf(Wallpaper.current) < 0

            anchors.fill: parent
            source: cached !== "" ? "file://" + cached : (foreign ? "file://" + Wallpaper.current : "")
            sourceSize.width: 640
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }

        Rectangle {
            id: bar

            readonly property bool upright: Config.position === "left" || Config.position === "right"

            visible: root.showBar
            x: Config.position === "right" ? parent.width - width : 0
            y: Config.position === "bottom" ? parent.height - height : 0
            width: upright ? root.barSize : parent.width
            height: upright ? parent.height : root.barSize
            color: Commons.Color.bar.background

            Repeater {
                model: 3

                Rectangle {
                    required property int index

                    readonly property int along: (bar.upright ? bar.height : bar.width) - 2 * Style.space(5) - Style.space(16)
                    readonly property int at: Style.space(5) + Math.round(along * index / 2)

                    x: bar.upright ? Math.round((bar.width - width) / 2) : at
                    y: bar.upright ? at : Math.round((bar.height - height) / 2)
                    width: bar.upright ? Style.space(3) : Style.space(16)
                    height: bar.upright ? Style.space(16) : Style.space(3)
                    color: index === 0 ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.75)
                }
            }
        }

        Item {
            id: sceneItem

            anchors.fill: parent
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: Style.cornerRadius
        border.width: 1
        border.color: Util.alpha(Commons.Color.foreground, 0.25)
    }
}

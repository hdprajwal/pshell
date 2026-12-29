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

    // Drawn thicker than to scale, or it would be three pixels.
    readonly property real barScale: 0.36
    readonly property int barSize: Math.max(Style.space(4), Math.min(Style.space(30), Style.space(Config.size * barScale)))
    // How far a bar on that edge reaches in, for a scene that stays clear.
    readonly property int sceneTop: showBar && Config.position === "top" ? barSize + _margin("top") : 0
    readonly property int sceneBottom: showBar && Config.position === "bottom" ? barSize + _margin("bottom") : 0

    function _margin(side) {
        return Math.min(Style.space(30), Style.space(Config.margin[side] * barScale));
    }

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
            x: Config.position === "right" ? parent.width - width - root._margin("right") : root._margin("left")
            y: Config.position === "bottom" ? parent.height - height - root._margin("bottom") : root._margin("top")
            width: upright ? root.barSize : parent.width - root._margin("left") - root._margin("right")
            height: upright ? parent.height - root._margin("top") - root._margin("bottom") : root.barSize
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

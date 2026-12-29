pragma Singleton
import QtQuick

// Fixed sizes under the names the real Style.qml uses.
QtObject {
    readonly property QtObject font: QtObject {
        readonly property string family: "sans-serif"
        readonly property string symbolFamily: "sans-serif"
        readonly property int caption: 10
        readonly property int body: 12
    }
    readonly property QtObject spacing: QtObject {
        readonly property int barGap: 12
        readonly property int sm: 4
    }
    readonly property QtObject bar: QtObject {
        readonly property int sizeHorizontal: 26
        readonly property int sizeVertical: 28
        readonly property int iconSlot: 27
        readonly property int iconCanvas: 16
        readonly property int iconFont: 14
        readonly property int statusSlot: 20
    }
    function spaceReal(px) { return px; }
}

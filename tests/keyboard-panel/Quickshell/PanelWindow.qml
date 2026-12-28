import QtQuick

// A plain window with the names KeyboardPanel uses on a layer surface.
Window {
    property int exclusionMode: 0
    property QtObject mask: null
    readonly property bool backingWindowVisible: visible
    readonly property Edges anchors: Edges {}

    component Edges: QtObject {
        property bool top
        property bool bottom
        property bool left
        property bool right
    }

    width: 800
    height: 600
}

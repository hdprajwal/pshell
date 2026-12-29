pragma Singleton
import QtQuick

// Fixed colours, so the tests need neither Quickshell nor a config.
QtObject {
    property var shellValues: ({})
    readonly property color foreground: "#ffffff"
    readonly property color background: "#000000"
    readonly property color accent: "#3388ff"
    readonly property color urgent: "#ff3333"
    readonly property color muted: "#888888"
    readonly property QtObject tooltip: QtObject {
        readonly property color text: "#ffffff"
        readonly property color background: "#111111"
        readonly property color border: "#888888"
    }
    readonly property QtObject popups: QtObject {
        readonly property color text: "#ffffff"
        readonly property color background: "#111111"
        readonly property color border: "#888888"
    }
}

pragma Singleton
import QtQuick

// Fixed sizes under the names the real Style.qml uses.
QtObject {
    property var styleOverrides: ({})
    readonly property int cornerRadius: 8
    readonly property int gapsOut: 10
    readonly property real normalBorderWidth: 1
    readonly property real hoverBorderWidth: 1
    readonly property real focusBorderWidth: 1
    readonly property real selectedBorderWidth: 1
    readonly property real normalBorderAlpha: 1
    readonly property real hoverBorderAlpha: 1
    readonly property real focusBorderAlpha: 1
    readonly property real selectedBorderAlpha: 1

    readonly property QtObject font: QtObject {
        readonly property string family: "sans-serif"
        readonly property int caption: 10
        readonly property int body: 12
        readonly property int title: 14
        readonly property int bodySmall: 11
        readonly property int icon: 14
        readonly property string symbolFamily: "sans-serif"
    }

    readonly property QtObject spacing: QtObject {
        readonly property int hairline: 1
        readonly property int xxs: 2
        readonly property int xs: 3
        readonly property int labelGap: 4
        readonly property int popupPadding: 12
        readonly property int inputPaddingY: 4
        readonly property int sm: 4
        readonly property int md: 6
        readonly property int lg: 8
        readonly property int controlPaddingY: 4
        readonly property int controlGap: 8
        readonly property int rowGap: 8
        readonly property int controlPaddingX: 10
        readonly property int rowPaddingX: 10
        readonly property int huge: 18
        readonly property int controlHeight: 28
        readonly property int popupRowHeight: 28
        readonly property int dropdownWidth: 240
        readonly property int searchableDropdownWidth: 240
        readonly property int searchablePopupMinHeight: 160
    }

    readonly property color hoverFill: "#333333"
    readonly property color selectedFill: "#444444"
    readonly property color selectionFill: "#444444"
    readonly property color pressedFill: "#555555"

    function space(px) { return px; }
    function normalStateColor(fg, accent) { return fg; }
    function hoverStateColor(fg, accent) { return accent; }
    function focusStateColor(fg, accent) { return accent; }
    function selectedStateColor(fg, accent) { return accent; }
    function normalFillFor(fg, accent) { return "#222222"; }
    function hoverFillFor(fg, accent) { return "#333333"; }
    function selectedFillFor(fg, accent) { return "#444444"; }
    function selectionFillFor(fg, accent) { return "#444444"; }
    function controlFill(focused, hot, fg, accent) { return "#222222"; }
}

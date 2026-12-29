import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A bordered button with a Material symbol and a word. Button's own iconText
// draws in the text font, which has no such symbols.
Button {
    id: root

    property string label: ""
    property string icon: ""
    readonly property string settingLabel: label

    bordered: true
    focusable: true
    implicitWidth: content.implicitWidth + 2 * horizontalPadding
    implicitHeight: Style.spacing.controlHeight
    opacity: enabled ? 1 : 0.4

    Row {
        id: content

        anchors.centerIn: parent
        spacing: Style.spacing.md

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            name: root.icon
            size: Style.font.icon
            color: Commons.Color.foreground
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.body
        }
    }

    FocusRing {
        visible: root.activeFocus
    }
}

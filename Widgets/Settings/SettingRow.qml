import QtQuick
import qs.Commons
import qs.Commons as Commons

// One setting: its name on the left, its control on the right, and a line
// above it unless it is the first in its card.
Item {
    id: row

    property string label: ""
    property string help: ""
    readonly property string settingLabel: label

    default property alias control: slot.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(Style.space(42), slot.height + Style.spacing.lg * 2)
    opacity: enabled ? 1 : 0.4

    Rectangle {
        width: parent.width
        height: Style.spacing.hairline
        visible: row.y > 0
        color: Util.alpha(Commons.Color.foreground, 0.1)
    }

    Text {
        id: labelText

        anchors.left: parent.left
        anchors.leftMargin: Style.spacing.xxl
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, slot.x - x - Style.spacing.lg - (helpIcon.visible ? helpIcon.width + Style.spacing.md : 0))
        textFormat: Text.PlainText
        text: row.label
        color: Commons.Color.foreground
        elide: Text.ElideRight
        font.family: Style.font.family
        font.pixelSize: Style.font.body
    }

    HelpIcon {
        id: helpIcon

        anchors.left: labelText.right
        anchors.leftMargin: Style.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        help: row.help
    }

    Item {
        id: slot

        anchors.right: parent.right
        anchors.rightMargin: Style.spacing.xxl
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}

import QtQuick
import qs.Commons
import qs.Commons as Commons

// Where the keyboard is, drawn just outside the control it fills. Set
// `visible` to the control's activeFocus.
Rectangle {
    anchors.fill: parent
    anchors.margins: -Style.spacing.xs
    color: "transparent"
    radius: Style.cornerRadius > 0 ? Style.cornerRadius + Style.spacing.xxs : 0
    border.width: 1
    border.color: Commons.Color.accent
}

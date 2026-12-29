import QtQuick
import qs.Commons
import qs.Commons as Commons

// A setting beside a page's preview: the name above its control.
Column {
    id: field

    property string label: ""
    readonly property string settingLabel: label

    spacing: Style.spacing.md

    Text {
        text: field.label
        color: Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.body
    }
}

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A caption over a flat card of SettingRows.
Column {
    id: section

    property string title: ""
    property string help: ""
    // What search looks for on the page.
    readonly property string settingLabel: title

    default property alias rows: body.data

    width: parent ? parent.width : 0
    spacing: Style.spacing.md

    Row {
        visible: section.title !== ""
        spacing: Style.spacing.md

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: section.title
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.body
        }

        HelpIcon {
            anchors.verticalCenter: parent.verticalCenter
            help: section.help
        }
    }

    BorderSurface {
        width: parent.width
        height: body.implicitHeight
        radius: Style.cornerRadius
        color: Style.normalFill
        borderSpec: Border.none()

        Column {
            id: body

            width: parent.width
        }
    }
}

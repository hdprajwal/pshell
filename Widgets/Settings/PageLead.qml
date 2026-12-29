import QtQuick
import qs.Commons

// The top of a page: a small picture of the desktop, and beside it the
// settings that change what the picture shows.
Item {
    id: lead

    // Drawn over the wallpaper, in the preview's own coordinates.
    property alias scene: preview.scene
    property alias showBar: preview.showBar
    readonly property alias sceneTop: preview.sceneTop
    readonly property alias sceneBottom: preview.sceneBottom
    default property alias content: beside.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(preview.height, beside.implicitHeight)

    DesktopPreview {
        id: preview

        anchors.verticalCenter: parent.verticalCenter
        width: lead.width < Style.space(560) ? Style.space(200) : Style.space(240)
    }

    Column {
        id: beside

        anchors.left: preview.right
        anchors.leftMargin: Style.spacing.huge
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.spacing.xxl
    }
}

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Pick one of a few, as one bordered strip. One Tab stop: Left and Right (or
// h and l) walk the choices and Enter or Space takes one.
//
// `options` is a list of { value, label }.
BorderSurface {
    id: root

    property var options: []
    property string value: ""

    signal changed(string value)

    property int _cursor: 0

    function _take(index) {
        if (index >= 0 && index < options.length && options[index].value !== value)
            root.changed(options[index].value);
    }

    implicitWidth: strip.implicitWidth + 2 * strip.x
    implicitHeight: Style.spacing.controlHeight
    radius: Style.cornerRadius
    color: "transparent"
    borderSpec: Border.controlSpec("normal", Commons.Color.foreground, Commons.Color.accent)
    activeFocusOnTab: true

    onActiveFocusChanged: if (activeFocus)
        _cursor = Math.max(0, options.findIndex(o => o.value === value))

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            root._cursor = Math.max(0, root._cursor - 1);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            root._cursor = Math.min(root.options.length - 1, root._cursor + 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            root._take(root._cursor);
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    Row {
        id: strip

        x: Math.max(root.borderLeft, root.borderTop)
        y: x
        height: root.height - 2 * y

        Repeater {
            model: root.options

            Rectangle {
                id: cell

                required property var modelData
                required property int index

                readonly property bool current: modelData.value === root.value
                readonly property bool hot: mouse.containsMouse || (root.activeFocus && root._cursor === index)
                readonly property real corner: Math.max(0, root.radius - strip.x)
                readonly property bool last: index === root.options.length - 1

                width: label.implicitWidth + 2 * Style.spacing.controlPaddingX
                height: strip.height
                color: current ? Style.selectedFill : (hot ? Style.hoverFill : "transparent")
                topLeftRadius: index === 0 ? corner : 0
                bottomLeftRadius: topLeftRadius
                topRightRadius: last ? corner : 0
                bottomRightRadius: topRightRadius

                Text {
                    id: label

                    anchors.centerIn: parent
                    text: cell.modelData.label
                    color: cell.current ? Commons.Color.accent : Commons.Color.foreground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    font.underline: root.activeFocus && root._cursor === cell.index
                }

                Rectangle {
                    anchors.right: parent.right
                    visible: !cell.last
                    width: Style.spacing.hairline
                    height: parent.height
                    color: Border.color(root.borderSpec)
                }

                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._take(cell.index)
                }
            }
        }
    }

    FocusRing {
        visible: root.activeFocus
    }
}

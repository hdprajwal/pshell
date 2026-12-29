import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One section of the bar as a row of icons, with a plus at the end. One Tab
// stop: Left and Right (or h and l) walk the icons, Enter or Space takes one.
//
// `items` is a list of { name, icon }.
Flow {
    id: root

    property var items: []
    property int selected: -1
    // Wraps past this.
    property real maxWidth: 0

    signal picked(int index)
    signal addRequested

    property int _cursor: 0
    // Names the icon under the cursor, but only for somebody using the keys:
    // after a click it would hang over whatever the click opened.
    property bool _keyed: false
    readonly property int _cell: Style.space(28)
    readonly property int _count: items.length + 1

    function _take(index) {
        if (index < items.length)
            root.picked(index);
        else
            root.addRequested();
    }

    // Puts the keyboard on one icon.
    function focusItem(index) {
        forceActiveFocus(Qt.TabFocusReason);
        _cursor = Math.max(0, Math.min(_count - 1, index));
    }

    // Where the plus is, for whatever opens from it.
    function plusPosition() {
        const plus = cells.itemAt(_count - 1);
        return plus ? Qt.point(plus.x + plus.width, plus.y + plus.height) : Qt.point(width, height);
    }

    width: Math.min(_count, Math.max(1, Math.floor(maxWidth / _cell))) * _cell
    activeFocusOnTab: true

    onActiveFocusChanged: if (activeFocus)
        _cursor = Math.max(0, selected)
    on_CountChanged: _cursor = Math.min(_cursor, _count - 1)

    Keys.onPressed: event => {
        root._keyed = true;
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            root._cursor = Math.max(0, root._cursor - 1);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            root._cursor = Math.min(root._count - 1, root._cursor + 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!event.isAutoRepeat)
                root._take(root._cursor);
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    Repeater {
        id: cells

        model: root._count

        Rectangle {
            id: cell

            required property int index

            readonly property bool plus: index >= root.items.length
            readonly property bool current: index === root.selected
            readonly property bool cursor: root.activeFocus && index === root._cursor

            width: root._cell
            height: root._cell
            radius: Style.cornerRadius
            color: mouse.pressed ? Style.pressedFill : (current ? Style.selectedFill : (mouse.containsMouse || cursor ? Style.hoverFill : "transparent"))

            MaterialIcon {
                anchors.centerIn: parent
                name: cell.plus ? Glyphs.add : root.items[cell.index].icon
                size: Style.space(17)
                color: cell.current ? Commons.Color.accent : (cell.plus && !mouse.containsMouse && !cell.cursor ? Commons.Color.muted : Commons.Color.foreground)
            }

            Rectangle {
                anchors.fill: parent
                visible: cell.cursor
                color: "transparent"
                radius: Style.cornerRadius
                border.width: 1
                border.color: Commons.Color.accent
            }

            MouseArea {
                id: mouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // On the press, so a field being typed in is saved to its own
                // widget before the click chooses another.
                onPressed: {
                    root._keyed = false;
                    root.focusItem(cell.index);
                }
                onClicked: root._take(cell.index)
            }

            PanelToolTip {
                visible: (mouse.containsMouse && !mouse.pressed) || (cell.cursor && root._keyed)
                text: cell.plus ? "Add a widget" : root.items[cell.index].name
            }
        }
    }
}

import QtQuick
import QtQuick.Controls as QQC
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The list a section's plus opens: type to narrow it, Up and Down to walk it,
// Enter to add. The keyboard stays in the search field throughout.
//
// `choices` is a list of { name, icon, entry }.
QQC.Popup {
    id: root

    property var choices: []

    signal picked(var entry)

    readonly property var _border: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    readonly property var _found: {
        const typed = search.text.trim().toLowerCase();
        return choices.filter(c => c.name.toLowerCase().indexOf(typed) >= 0);
    }

    // Under a corner of `item`, given in its own coordinates.
    function openAt(item, corner) {
        parent = item;
        x = corner.x - width;
        y = corner.y + Style.spacing.sm;
        open();
    }

    function _take(index) {
        const choice = _found[index];
        if (!choice)
            return;
        close();
        root.picked(choice.entry);
    }

    width: Style.space(250)
    height: Style.space(270)
    // Kept inside the window.
    margins: Style.spacing.lg
    padding: Style.spacing.md
    focus: true

    onAboutToShow: {
        search.text = "";
        list.currentIndex = 0;
        list.positionViewAtBeginning();
    }
    onOpened: search.forceActiveFocus()

    background: BorderSurface {
        color: Commons.Color.popups.background
        borderSpec: root._border
        radius: Style.cornerRadius
    }

    contentItem: Item {
        TextField {
            id: search

            width: parent.width
            height: Style.spacing.controlHeight
            placeholderText: "Add a widget"
            onTextChanged: list.currentIndex = 0

            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Down:
                    list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1);
                    break;
                case Qt.Key_Up:
                    list.currentIndex = Math.max(0, list.currentIndex - 1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root._take(list.currentIndex);
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }
        }

        Text {
            anchors.centerIn: list
            visible: list.count === 0
            text: "Nothing matches"
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.body
        }

        ListView {
            id: list

            anchors.top: search.bottom
            anchors.topMargin: Style.spacing.md
            anchors.bottom: parent.bottom
            width: parent.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root._found

            delegate: Rectangle {
                id: choice

                required property var modelData
                required property int index

                width: ListView.view.width
                height: Style.spacing.controlHeight
                radius: Style.cornerRadius
                color: ListView.isCurrentItem ? Style.hoverFill : "transparent"

                MaterialIcon {
                    id: icon

                    anchors.left: parent.left
                    anchors.leftMargin: Style.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    name: choice.modelData.icon
                    size: Style.font.icon
                }

                Text {
                    anchors.left: icon.right
                    anchors.leftMargin: Style.spacing.lg
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: choice.modelData.name
                    color: Commons.Color.foreground
                    elide: Text.ElideRight
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: list.currentIndex = choice.index
                    onClicked: root._take(choice.index)
                }
            }
        }
    }
}

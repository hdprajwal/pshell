import QtQuick
import Quickshell
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SettingsIndex.js" as Index

// The search box and the page list. While something is typed, the list shows
// the settings that match instead of the pages.
Item {
    id: sidebar

    // The keyboard should move on into the page.
    signal pageEntered

    readonly property var pages: Index.pages()
    readonly property var topPages: pages.filter(p => p.group !== "")
    readonly property var footPages: pages.filter(p => p.group === "")
    readonly property var hits: Index.search(search.text)
    readonly property bool searching: search.text.trim() !== ""
    property int hitCursor: 0

    onHitsChanged: hitCursor = 0

    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }

    function clearSearch() {
        search.text = "";
    }

    // Where the keyboard rests when no page has claimed it.
    function takeFocus() {
        keys.forceActiveFocus();
    }

    // Does not take the keyboard itself. The page being left has to drop a
    // half-typed number first, and moving the focus here would save it; the
    // window hands it over once the page is hidden.
    function pick(tabId) {
        SettingsApp.browsing = false;
        SettingsApp.setTab(tabId);
        clearSearch();
    }

    function openHit(index) {
        if (index < 0 || index >= hits.length)
            return;
        const hit = hits[index];
        clearSearch();
        takeFocus();
        SettingsApp.showSetting(hit.page, hit.label);
    }

    function _step(by) {
        const at = pages.findIndex(p => p.id === SettingsApp.currentTab);
        SettingsApp.browsing = true;
        SettingsApp.setTab(pages[(at + by + pages.length) % pages.length].id);
    }

    Rectangle {
        anchors.fill: parent
        color: Style.normalFill
    }

    TextField {
        id: search

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Style.spacing.lg
        anchors.topMargin: Style.spacing.xxl
        placeholderText: "Search"
        placeholderTextColor: Commons.Color.muted
        leftPadding: searchIcon.x + searchIcon.width + Style.spacing.lg

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Slash:
                // The key that got you here starts the search over.
                search.selectAll();
                break;
            case Qt.Key_Escape:
                sidebar.clearSearch();
                sidebar.takeFocus();
                break;
            case Qt.Key_Down:
                if (sidebar.searching)
                    sidebar.hitCursor = Math.min(sidebar.hits.length - 1, sidebar.hitCursor + 1);
                else
                    sidebar.takeFocus();
                break;
            case Qt.Key_Up:
                sidebar.hitCursor = Math.max(0, sidebar.hitCursor - 1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                sidebar.openHit(sidebar.hitCursor);
                break;
            default:
                return;
            }
            event.accepted = true;
        }

        FocusRing {
            visible: search.activeFocus
        }

        MaterialIcon {
            id: searchIcon

            x: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            name: Glyphs.search
            size: Style.font.icon
            color: Commons.Color.muted
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            visible: !search.activeFocus && !sidebar.searching
            text: "/"
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
        }
    }

    Item {
        id: keys

        // The current row shows a ring for the keyboard, not after a click.
        property bool ring: false

        anchors.top: search.bottom
        anchors.topMargin: Style.spacing.xxl
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Style.spacing.lg
        anchors.rightMargin: Style.spacing.lg
        anchors.bottomMargin: Style.spacing.xxl
        activeFocusOnTab: true
        focus: true

        onActiveFocusChanged: if (!activeFocus)
            ring = true

        Keys.onPressed: event => {
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                return;
            switch (event.key) {
            case Qt.Key_Down:
            case Qt.Key_J:
                sidebar._step(1);
                break;
            case Qt.Key_Up:
            case Qt.Key_K:
                sidebar._step(-1);
                break;
            case Qt.Key_Right:
            case Qt.Key_L:
            case Qt.Key_Return:
            case Qt.Key_Enter:
                sidebar.pageEntered();
                break;
            default:
                return;
            }
            keys.ring = true;
            event.accepted = true;
        }

        Flickable {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: sidebar.searching ? parent.bottom : foot.top
            contentWidth: width
            contentHeight: sidebar.searching ? results.implicitHeight : tree.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: tree

                width: parent.width
                visible: !sidebar.searching
                spacing: Style.spacing.xxs

                Repeater {
                    model: sidebar.topPages

                    Column {
                        id: entry

                        required property var modelData
                        required property int index

                        readonly property bool opensGroup: index === 0 || sidebar.topPages[index - 1].group !== modelData.group

                        width: tree.width

                        Text {
                            visible: entry.opensGroup
                            leftPadding: Style.spacing.lg
                            topPadding: entry.index > 0 ? Style.spacing.xxxl : 0
                            bottomPadding: Style.spacing.sm
                            text: entry.modelData.group
                            color: Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.bodySmall
                        }

                        SidebarRow {
                            width: parent.width
                            page: entry.modelData
                        }
                    }
                }
            }

            Column {
                id: results

                width: parent.width
                visible: sidebar.searching
                spacing: Style.spacing.xxs

                Text {
                    visible: sidebar.hits.length === 0
                    leftPadding: Style.spacing.lg
                    text: "Nothing matches"
                    color: Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                }

                Repeater {
                    model: sidebar.hits

                    Rectangle {
                        id: hit

                        required property var modelData
                        required property int index

                        width: results.width
                        height: Style.space(42)
                        radius: Style.cornerRadius
                        color: sidebar.hitCursor === index ? Style.selectedFill : (hitMouse.containsMouse ? Style.hoverFill : "transparent")

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: Style.spacing.lg
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                width: parent.width
                                text: hit.modelData.label
                                elide: Text.ElideRight
                                color: Commons.Color.foreground
                                font.family: Style.font.family
                                font.pixelSize: Style.font.body
                            }

                            Text {
                                width: parent.width
                                text: Index.pageLabel(hit.modelData.page)
                                elide: Text.ElideRight
                                color: Commons.Color.muted
                                font.family: Style.font.family
                                font.pixelSize: Style.font.bodySmall
                            }
                        }

                        MouseArea {
                            id: hitMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sidebar.openHit(hit.index)
                        }
                    }
                }
            }
        }

        Column {
            id: foot

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: !sidebar.searching

            Repeater {
                model: sidebar.footPages

                SidebarRow {
                    required property var modelData

                    width: foot.width
                    page: modelData
                }
            }
        }
    }

    component SidebarRow: Rectangle {
        id: row

        property var page: ({})

        readonly property bool current: SettingsApp.currentTab === page.id

        height: Style.space(32)
        radius: Style.cornerRadius
        color: row.current ? Style.selectedFill : (hover.containsMouse ? Style.hoverFill : "transparent")
        border.width: row.current && keys.activeFocus && keys.ring ? 1 : 0
        border.color: Commons.Color.accent

        MaterialIcon {
            id: rowIcon

            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            name: Glyphs[row.page.icon] || ""
            filled: row.current
            size: Math.round(Style.font.body * 1.3)
            color: row.current ? Commons.Color.accent : Commons.Color.foreground
        }

        Text {
            anchors.left: rowIcon.right
            anchors.leftMargin: Style.spacing.xl
            anchors.right: digit.left
            anchors.rightMargin: Style.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            text: row.page.label
            color: row.current ? Commons.Color.accent : Commons.Color.foreground
            elide: Text.ElideRight
            font.family: Style.font.family
            font.pixelSize: Style.font.body
        }

        // The key that opens this page.
        Text {
            id: digit

            anchors.right: parent.right
            anchors.rightMargin: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            text: Index.tabIds().indexOf(row.page.id) + 1
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                sidebar.pick(row.page.id);
                keys.ring = false;
            }
        }
    }
}

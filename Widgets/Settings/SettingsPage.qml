import QtQuick
import Quickshell
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The shell every settings page sits in: a title with the page's buttons beside
// it, an error banner and a scrolling column. A page declares its sections as children and never thinks
// about the Flickable.
//
// The banner's height comes from `error !== ""` and never from the banner
// child's `visible`. QML inherits `visible` down the tree, so a container
// sized from a child's visibility drives its own input -- the same trap
// Components/Section.qml records for bar slots, and it bites the same way
// here.
Item {
    id: page

    property string title: ""
    property string error: ""

    // False for a page that lays itself out in exactly the space it is given
    // instead of growing a column -- the wallpaper picker, which pages its
    // grid rather than scrolling it. The Flickable stays, so every page sits
    // in the same place under the header, but it stops scrolling, and the
    // page sizes its one child from bodyHeight. Every other page leaves this
    // alone and keeps the scrolling column.
    property bool scrolls: true
    readonly property alias bodyHeight: body.height

    // A page outlives its turn on screen: switching tabs hides it, closing the
    // window hides the window. This is true only while somebody can see it,
    // and it turning true is the page being opened again.
    //
    // `visible` alone is the tab half of that. It stays true when the window
    // closes, so closing does not drop an edit the way a tab switch does: it
    // is kept, or saved if another window then takes the keyboard.
    readonly property bool onScreen: visible && SettingsApp.visible

    // Leaving a tab drops an unfinished edit, it does not save it. A number
    // field saves when it loses focus, and it is about to; only the one
    // being typed in can be half done.
    onVisibleChanged: {
        if (visible)
            return;
        for (let item = Window.activeFocusItem; item; item = item.parent) {
            if (item instanceof Stepper) {
                item.revert();
                return;
            }
        }
    }

    // `data` and not `children`: a page declares Connections, Timers and
    // inline Components alongside its sections, and a `children` alias
    // refuses anything that is not a QQuickItem. `data` takes both and the
    // Column still only lays out the visual half.
    default property alias content: column.data

    // Buttons for the whole page, at the right of its title.
    property alias actions: actionRow.data

    // The keyboard moving into the page: onto its first control, unless the
    // page has somewhere better. False if there is nothing to land on.
    function takeFocus() {
        const first = _firstControl(column) || _firstControl(actionRow);
        if (first)
            first.forceActiveFocus(Qt.TabFocusReason);
        return first !== null;
    }

    function _firstControl(item) {
        if (!item.visible || !item.enabled)
            return null;
        if (item.activeFocusOnTab)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = _firstControl(item.children[i]);
            if (found)
                return found;
        }
        return null;
    }

    function _findSetting(item, label) {
        if (!item.visible)
            return null;
        if (item.settingLabel === label)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = _findSetting(item.children[i], label);
            if (found)
                return found;
        }
        return null;
    }

    // Scrolls to a setting, lights it up for a moment and puts the keyboard on
    // its control. False if the page has no control there to take it.
    function reveal(label) {
        const target = _findSetting(column, label) || _findSetting(actionRow, label);
        if (!target)
            return false;
        if (body.interactive) {
            const y = target.mapToItem(column, 0, 0).y;
            const middle = y - (body.height - target.height) / 2;
            body.contentY = Math.max(0, Math.min(body.contentHeight - body.height, middle));
        }
        const at = target.mapToItem(page, 0, 0);
        found.x = at.x - Style.spacing.md;
        found.y = at.y - Style.spacing.md;
        found.width = target.width + 2 * Style.spacing.md;
        found.height = target.height + 2 * Style.spacing.md;
        foundFade.restart();
        const control = _firstControl(target);
        if (control)
            control.forceActiveFocus(Qt.TabFocusReason);
        return control !== null;
    }

    // Behind the page, whose cards are see-through.
    Rectangle {
        id: found

        z: -1
        opacity: 0
        radius: Style.cornerRadius
        color: Style.selectedFill

        SequentialAnimation {
            id: foundFade

            PropertyAction {
                target: found
                property: "opacity"
                value: 1
            }
            PauseAnimation {
                duration: 700
            }
            NumberAnimation {
                target: found
                property: "opacity"
                to: 0
                duration: 600
            }
        }
    }

    Item {
        id: header

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Style.spacing.panelPadding
        anchors.rightMargin: Style.spacing.panelPadding
        height: Style.space(54)

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: page.title
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.iconLarge
        }

        Row {
            id: actionRow

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.spacing.md
        }
    }

    // nmcli's own words, verbatim, on the surface that caused them. Never a
    // modal: a failed save is information, not an interruption, and a dialog
    // over the field you were editing hides the thing you need to fix.
    BorderSurface {
        id: banner
        anchors.top: header.bottom
                anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Style.spacing.panelPadding
        anchors.rightMargin: Style.spacing.panelPadding
        height: page.error !== "" ? errorText.implicitHeight + Style.spacing.xxl : 0
        clip: true
        radius: Style.cornerRadius
        color: Util.alpha(Commons.Color.urgent, 0.12)
        borderSpec: Border.none()

        Text {
            id: errorText
            anchors.fill: parent
            anchors.margins: Style.spacing.lg
            text: page.error
            color: Commons.Color.urgent
            wrapMode: Text.WordWrap
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
        }
    }

    Flickable {
        id: body
        anchors.top: banner.bottom
        anchors.topMargin: page.error !== "" ? Style.spacing.xxl : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Style.spacing.panelPadding
        anchors.rightMargin: Style.spacing.panelPadding
        // A page that scrolls runs to the window's edge, and has the margin
        // at the end of its content instead.
        anchors.bottomMargin: page.scrolls ? 0 : Style.spacing.panelPadding
        contentWidth: width
        contentHeight: page.scrolls ? column.implicitHeight + Style.spacing.panelPadding : height
        clip: page.scrolls
        interactive: page.scrolls && contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: parent.width
            spacing: Style.spacing.huge
        }
    }

    // Anything that has to cover the page rather than take a place in the
    // scrolling column -- a ConfirmDialog, in practice.
    //
    // It needs a slot of its own because the default property is an alias
    // into that Column, and a Column does two unhelpful things to a dialog
    // dropped into it: it lays it out as another row, and it refuses
    // `anchors.fill` on a child outright. Declared last so it stacks above
    // the Flickable, and empty of anything that grabs input, so it costs
    // nothing on a page with no dialog.
    property alias overlay: overlayItem.data

    Item {
        id: overlayItem
        anchors.fill: parent
    }
}

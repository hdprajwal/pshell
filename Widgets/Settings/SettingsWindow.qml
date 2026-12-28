import QtQuick
import Quickshell
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A plain xdg-toplevel, not a layer-shell surface. The settings window is an
// application window and should behave like one: placed by whatever Hyprland
// rule the user already has for application windows, with their own
// decoration. pshell deliberately passes no floating hint of its own --
// guessing at window management is the compositor's job.
FloatingWindow {
    id: win

    title: "pshell settings"
    color: Commons.Color.background
    visible: SettingsApp.visible

    // Prefs remembers the last size; zero means never opened.
    implicitWidth: Prefs.settingsWidth > 0 ? Prefs.settingsWidth : Style.space(960)
    implicitHeight: Prefs.settingsHeight > 0 ? Prefs.settingsHeight : Style.space(680)
    minimumSize: Qt.size(Style.space(720), Style.space(460))

    // Closing from the titlebar is the same as closing from the bar button:
    // hidden, not destroyed. Rebuilding would throw away the scroll position
    // for no gain.
    onClosed: SettingsApp.close()

    // A resize is a stream of width changes, and writing state.json on each
    // one would hammer the disk for the length of a drag.
    onWidthChanged: sizeSaver.restart()
    onHeightChanged: sizeSaver.restart()

    Timer {
        id: sizeSaver
        interval: 500
        repeat: false
        onTriggered: Prefs.setSettingsSize(win.width, win.height)
    }

    SettingsSidebar {
        id: sidebar
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: implicitWidth
    }

    PanelSeparator {
        id: divider
        anchors.left: sidebar.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Style.spacing.hairline
    }

    // Every page there is, by tab id. A later phase's page is one sidebar
    // entry, one tab id and one line here. An id this build does not know
    // still lands on About rather than on a blank pane.
    readonly property var pages: ({
            wallpaper: wallpaperPage,
            theme: themePage,
            notifications: notificationsPage,
            weather: weatherPage,
            about: aboutPage
        })
    readonly property string shownTab: pages.hasOwnProperty(SettingsApp.currentTab) ? SettingsApp.currentTab : "about"

    // A page is built the first time its tab is chosen and then kept, hidden,
    // for as long as the window is. A single Loader swapping pages rebuilt
    // one on every switch, which held up the UI thread -- the bar's too --
    // for up to 80ms each time.
    //
    // The price is that a page no longer starts afresh when you come back to
    // it. SettingsPage has the two things a page needs for that: `visible`
    // going false is where it drops an unfinished edit, and `onScreen` is
    // what work nobody can see should wait for.
    Item {
        id: pane

        anchors.left: divider.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        // Where the keyboard rests when no page has claimed it. Hiding an
        // item does not take focus off it, so without this the keys would
        // still go to a field on the page you just left.
        Item {
            id: rest
        }

        Repeater {
            model: Object.keys(win.pages)

            Loader {
                required property string modelData

                readonly property bool current: win.shownTab === modelData
                property bool seen: false

                // Let go of the pane while hidden: the page keeps its size,
                // and dragging the window's edge lays out one page, not five.
                anchors.fill: current ? parent : undefined
                visible: current
                active: current || seen
                sourceComponent: win.pages[modelData]

                onLoaded: seen = true
                // The page hears about this first, so an edit it wants to
                // drop is gone before losing focus could save it.
                onVisibleChanged: if (!visible)
                    rest.forceActiveFocus()
            }
        }
    }

    Component {
        id: wallpaperPage

        WallpaperPage {}
    }

    Component {
        id: themePage

        ThemePage {}
    }

    Component {
        id: notificationsPage

        NotificationsPage {}
    }

    Component {
        id: weatherPage

        WeatherPage {}
    }

    Component {
        id: aboutPage

        AboutPage {}
    }
}

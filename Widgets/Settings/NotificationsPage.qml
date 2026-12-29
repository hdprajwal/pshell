import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../../Services/NotificationHistory.js" as History

// Notification behaviour: toast lifetimes, how many stack up, which corner,
// how much history is kept, and which apps are muted. Everything writes
// through Config.set() into the `notifications` group, so the server and the
// toast stacks pick a change up on the next notification with no restart.
SettingsPage {
    id: page

    title: "Notifications"

    // One write per edit, and always the whole timeout object: the three
    // urgencies live under one `timeout` key, and writing "the low value"
    // alone would need a third path level that ConfigPath deliberately does
    // not have.
    function setTimeout(key, seconds) {
        const next = {
            low: Config.notifications.timeoutLow,
            normal: Config.notifications.timeoutNormal,
            critical: Config.notifications.timeoutCritical
        };
        next[key] = seconds;
        Config.set("notifications.timeout", next);
    }

    // The mute list is keys, the page shows apps: everything seen in
    // history, plus anything already muted even when its notifications have
    // aged out -- an app you cannot see cannot be unmuted.
    //
    // Kept up to date only while the page can be seen. The history changes
    // with every notification, and rebuilding these rows behind a closed
    // window each time would be work for nobody.
    readonly property var freshRows: onScreen ? listApps() : null
    property var muteRows: []

    // Unchanged rows stay as they are, so coming back to the tab does not
    // rebuild the list.
    onFreshRowsChanged: {
        if (freshRows !== null && JSON.stringify(freshRows) !== JSON.stringify(muteRows))
            muteRows = freshRows;
    }

    function listApps() {
        const rows = [];
        const seen = {};
        const groups = History.groupByApp(Notifications.history);
        for (var i = 0; i < groups.length; i++) {
            rows.push({
                key: groups[i].key,
                label: groups[i].appName
            });
            seen[groups[i].key] = true;
        }
        const muted = Config.notifications.muted;
        for (var j = 0; j < muted.length; j++) {
            const key = String(muted[j] || "").toLowerCase();
            if (key !== "" && !seen[key]) {
                rows.push({
                    key: key,
                    label: String(muted[j])
                });
                seen[key] = true;
            }
        }
        return rows;
    }

    function toggleMute(key) {
        const list = Config.notifications.muted.slice();
        var at = -1;
        for (var i = 0; i < list.length; i++) {
            if (String(list[i] || "").toLowerCase() === key)
                at = i;
        }
        if (at >= 0)
            list.splice(at, 1);
        else
            list.push(key);
        Config.set("notifications.muted", list);
    }

    // Where ToastStack puts them: "auto" is the edge the bar is not on.
    readonly property bool toastsAtTop: {
        const p = Config.notifications.position;
        return p === "auto" ? Config.position === "bottom" : p === "top";
    }

    PageLead {
        id: lead

        scene: Column {
            id: toasts

            readonly property int gap: Style.space(3)
            readonly property int toastHeight: Style.space(17)
            readonly property int room: parent.height - lead.sceneTop - lead.sceneBottom - 2 * Style.space(5)

            anchors.right: parent.right
            anchors.rightMargin: Style.space(5)
            y: page.toastsAtTop ? lead.sceneTop + Style.space(5) : parent.height - height - lead.sceneBottom - Style.space(5)
            width: Math.round(parent.width * 0.31)
            spacing: gap

            Repeater {
                model: Math.max(0, Math.min(Config.notifications.maxVisible, Math.floor((toasts.room + toasts.gap) / (toasts.toastHeight + toasts.gap))))

                Rectangle {
                    width: toasts.width
                    height: toasts.toastHeight
                    radius: Style.cornerRadius > 0 ? Style.space(2) : 0
                    color: Commons.Color.notifications.background
                    border.width: 1
                    border.color: Commons.Color.notifications.border

                    Rectangle {
                        x: Style.space(5)
                        y: Style.space(5)
                        width: Math.round(parent.width * 0.6)
                        height: Style.space(2)
                        color: Commons.Color.foreground
                    }

                    Rectangle {
                        x: Style.space(5)
                        y: Style.space(10)
                        width: Math.round(parent.width * 0.78)
                        height: Style.space(2)
                        color: Commons.Color.muted
                    }
                }
            }
        }

        LeadField {
            label: "Show at"

            Segmented {
                options: [
                    {
                        value: "top",
                        label: "Top"
                    },
                    {
                        value: "bottom",
                        label: "Bottom"
                    },
                    {
                        value: "auto",
                        label: "Away from bar"
                    }
                ]
                value: Config.notifications.position
                onChanged: v => Config.set("notifications.position", v)
            }
        }

        LeadField {
            label: "Visible at once"

            Stepper {
                from: 1
                to: 20
                value: Config.notifications.maxVisible
                onModified: v => Config.set("notifications.maxVisible", v)
            }
        }
    }

    SettingSection {
        title: "Seconds on screen"
        help: "0 stays until dismissed."

        SettingRow {
            label: "Low"

            Stepper {
                from: 0
                to: 3600
                value: Math.round(Config.notifications.timeoutLow)
                onModified: v => page.setTimeout("low", v)
            }
        }

        SettingRow {
            label: "Normal"

            Stepper {
                from: 0
                to: 3600
                value: Math.round(Config.notifications.timeoutNormal)
                onModified: v => page.setTimeout("normal", v)
            }
        }

        SettingRow {
            label: "Critical"

            Stepper {
                from: 0
                to: 3600
                value: Math.round(Config.notifications.timeoutCritical)
                onModified: v => page.setTimeout("critical", v)
            }
        }
    }

    SettingSection {
        title: "History"

        SettingRow {
            label: "History kept"

            Stepper {
                from: 0
                to: 1000
                value: Config.notifications.historyDepth
                onModified: v => Config.set("notifications.historyDepth", v)
            }
        }
    }

    SettingSection {
        title: "Muted apps"
        help: "Muted apps still reach history, they just never toast."

        SettingRow {
            visible: page.muteRows.length === 0
            enabled: false
            label: "No apps yet"
        }

        Repeater {
            model: page.muteRows

            SettingRow {
                id: appRow

                required property var modelData

                label: modelData.label

                SettingSwitch {
                    checked: History.isMuted({
                        desktopEntry: appRow.modelData.key
                    }, Config.notifications.muted)
                    onToggled: page.toggleMute(appRow.modelData.key)
                }
            }
        }
    }
}

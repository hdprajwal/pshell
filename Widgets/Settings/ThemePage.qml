import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The matugen palette, picked visually. Scheme, prefer and mode go through
// the Theme service's own setters, never Config.set() from here: the setters
// validate against matugen's real value lists, and writing the key directly
// would route around that validation and leave the page free to store a value
// matugen rejects on every refresh.
//
// The preview is drawn in the live palette, so it needs no logic of its own:
// it restyles when the shell does.
SettingsPage {
    id: page

    title: "Theme"

    readonly property bool wallpaperTheme: Config.theme === "wallpaper"

    // Dropdown labels derived from the service's list, never a list of their
    // own: "scheme-tonal-spot" reads as "tonal spot", but the value emitted
    // is the exact string the setter validates.
    function schemeOptions() {
        return Theme.schemes.map(s => ({
            value: s,
            label: s.replace("scheme-", "").replace(/-/g, " ")
        }));
    }

    function inkOn(hex) {
        const c = Qt.color(hex);
        return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55 ? "#111111" : "#eeeeee";
    }

    PageLead {
        id: lead

        // A window on the desktop, with one line in each colour.
        scene: Rectangle {
            x: Math.round(parent.width * 0.09)
            y: lead.sceneTop + Math.round((parent.height - lead.sceneTop - lead.sceneBottom - height) / 2)
            width: Math.round(parent.width * 0.52)
            height: Math.round(parent.height * 0.62)
            radius: Style.cornerRadius > 0 ? Style.space(2) : 0
            color: Commons.Color.background
            border.width: 1
            border.color: Commons.Color.accent

            Column {
                anchors.fill: parent
                anchors.margins: Style.space(9)
                spacing: Style.space(6)

                Repeater {
                    model: [
                        {
                            color: Commons.Color.accent,
                            share: 0.45
                        },
                        {
                            color: Commons.Color.foreground,
                            share: 0.9
                        },
                        {
                            color: Commons.Color.foreground,
                            share: 0.75
                        },
                        {
                            color: Commons.Color.muted,
                            share: 0.82
                        },
                        {
                            color: Commons.Color.urgent,
                            share: 0.3
                        }
                    ]

                    Rectangle {
                        required property var modelData

                        width: Math.round(parent.width * modelData.share)
                        height: Style.space(4)
                        color: modelData.color
                    }
                }
            }
        }

        // Two states of one key, so a choice of two instead of a switch: a
        // switch says "on or off", and the config file's colours are not the
        // wallpaper switched off -- they are a palette of their own.
        LeadField {
            label: "Colours from"

            Segmented {
                options: [
                    {
                        value: "wallpaper",
                        label: "Wallpaper"
                    },
                    {
                        value: "manual",
                        label: "config.json"
                    }
                ]
                value: page.wallpaperTheme ? "wallpaper" : "manual"
                onChanged: v => Config.set("theme", v)
            }
        }

        // Live even on manual colours: mode is not matugen's alone -- the AI
        // usage widget picks its provider marks by it.
        //
        // config.json says what is pinned, not Config.mode, which has already
        // resolved "follow the desktop" to light or dark.
        LeadField {
            label: "Mode"

            Segmented {
                options: [
                    {
                        value: "light",
                        label: "Light"
                    },
                    {
                        value: "dark",
                        label: "Dark"
                    },
                    {
                        value: "auto",
                        label: "Desktop"
                    }
                ]
                value: Config.data.mode === "light" || Config.data.mode === "dark" ? Config.data.mode : "auto"
                onChanged: v => Theme.setMode(v)
            }
        }
    }

    // Faded on manual colours, not hidden: a control that vanishes reads as a
    // missing feature, and one that looks live but does nothing is worse than
    // either.
    SettingSection {
        title: "From the wallpaper"

        SettingRow {
            label: "Scheme"
            enabled: page.wallpaperTheme

            // Picking an option assigns to `value`, which ends its binding,
            // and the page is not rebuilt to restore it. Bound again, the row
            // keeps following `pshell theme setScheme`.
            Dropdown {
                width: Style.space(190)
                showLabel: false
                options: page.schemeOptions()
                value: Config.matugenScheme
                onChanged: v => {
                    Theme.setScheme(v);
                    value = Qt.binding(() => Config.matugenScheme);
                }
            }
        }

        SettingRow {
            label: "Prefer"
            help: "Which colour matugen picks when the wallpaper has several."
            enabled: page.wallpaperTheme

            Dropdown {
                width: Style.space(190)
                showLabel: false
                options: Theme.prefers
                value: Config.matugenPrefer
                onChanged: v => {
                    Theme.setPrefer(v);
                    value = Qt.binding(() => Config.matugenPrefer);
                }
            }
        }
    }

    SettingSection {
        title: "Palette"

        Item {
            width: parent.width
            height: strip.height

            Row {
                id: strip

                readonly property var colours: [
                    {
                        name: "background",
                        value: Config.bg
                    },
                    {
                        name: "foreground",
                        value: Config.fg
                    },
                    {
                        name: "accent",
                        value: Config.accent
                    },
                    {
                        name: "urgent",
                        value: Config.urgent
                    },
                    {
                        name: "dim",
                        value: Config.dim
                    }
                ]

                width: parent.width

                Repeater {
                    model: strip.colours

                    Rectangle {
                        id: swatch

                        required property var modelData
                        required property int index

                        readonly property bool last: index === strip.colours.length - 1

                        width: Math.floor(strip.width / strip.colours.length) + (last ? strip.width % strip.colours.length : 0)
                        height: Style.space(58)
                        color: modelData.value
                        topLeftRadius: index === 0 ? Style.cornerRadius : 0
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: last ? Style.cornerRadius : 0
                        bottomRightRadius: topRightRadius

                        Column {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: Style.spacing.lg

                            Repeater {
                                model: [swatch.modelData.name, swatch.modelData.value]

                                Text {
                                    required property string modelData

                                    text: modelData
                                    color: page.inkOn(swatch.modelData.value)
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.bodySmall
                                }
                            }
                        }
                    }
                }
            }

            // The background's own swatch would melt into the page without it.
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: Style.cornerRadius
                border.width: 1
                border.color: Util.alpha(Commons.Color.foreground, 0.1)
            }
        }
    }
}

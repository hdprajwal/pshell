import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Where the forecast comes from, in what units, and how often. Everything on
// this page is the `weather` block of config.json, which the service reads
// through Config.weather -- so a change here reaches the widget on the next
// binding evaluation and the next fetch, with no restart.
//
// The writes that carry a rule go through Services/Weather.qml's own functions
// rather than Config.set(): `pshell weather setLocation` and this page are two
// ways of asking for the same thing, and the rule that a name clears explicit
// coordinates has to live in one place or the two surfaces will eventually
// disagree about it.
SettingsPage {
    id: page

    title: "Weather"

    // The service's own words, on the page that caused them. A geocoding miss
    // names the string that missed, so a name that resolved to nothing says so
    // here rather than only in the bar's panel, which the settings window is
    // probably covering.
    error: Weather.lastError

    readonly property bool fixed: Config.weather.hasCoordinates

    // Which kind of place the page is asking for. It runs ahead of the config
    // between choosing Coordinates and applying a pair of them.
    property bool byCoordinates: fixed

    function findBy(kind) {
        byCoordinates = kind === "coordinates";
        if (!byCoordinates)
            Weather.clearCoordinates();
    }

    // Leaving the tab puts the fields back to what is saved: anything typed
    // and not entered is dropped. Bound again rather than just set, because
    // typing in a field ends its binding.
    onVisibleChanged: {
        if (visible)
            return;
        byCoordinates = Qt.binding(() => page.fixed);
        locationField.text = Qt.binding(() => Config.weather.location);
        latitudeField.text = Qt.binding(() => page.fixed ? String(Config.weather.latitude) : "");
        longitudeField.text = Qt.binding(() => page.fixed ? String(Config.weather.longitude) : "");
    }

    actions: ActionButton {
        label: Weather.busy ? "Fetching…" : "Refresh"
        icon: Glyphs.refresh
        enabled: Weather.configured && !Weather.busy
        onClicked: Weather.refresh()
    }

    BorderSurface {
        width: parent.width
        height: reading.height + 2 * Style.spacing.huge
        radius: Style.cornerRadius
        color: Style.normalFill
        borderSpec: Border.none()

        MaterialIcon {
            id: sky

            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.huge
            anchors.verticalCenter: parent.verticalCenter
            name: Weather.summary.icon
            size: Style.space(44)
            color: Commons.Color.accent
        }

        Column {
            id: reading

            anchors.left: sky.right
            anchors.leftMargin: Style.spacing.huge
            anchors.right: parent.right
            anchors.rightMargin: Style.spacing.huge
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.spacing.xs

            Text {
                width: parent.width
                text: Weather.reading !== null ? Weather.summary.temp : (Weather.configured ? "Waiting for the first reading" : "No location set")
                color: Commons.Color.foreground
                elide: Text.ElideRight
                font.family: Style.font.family
                font.pixelSize: Weather.reading !== null ? Style.font.displayLarge : Style.font.title
            }

            Text {
                width: parent.width
                visible: Weather.reading !== null
                textFormat: Text.PlainText
                text: [Weather.summary.label, Weather.place, "updated " + Weather.age].filter(part => part).join(" · ")
                color: Commons.Color.muted
                elide: Text.ElideRight
                font.family: Style.font.family
                font.pixelSize: Style.font.body
            }
        }
    }

    SettingSection {
        title: "Location"
        // Resolved through Open-Meteo's geocoder once and then remembered;
        // only the name is sent, and only when it changes.
        help: "A name is looked up once with Open-Meteo, which needs no API key."

        SettingRow {
            label: "Find by"

            Segmented {
                options: [
                    {
                        value: "name",
                        label: "Name"
                    },
                    {
                        value: "coordinates",
                        label: "Coordinates"
                    }
                ]
                value: page.byCoordinates ? "coordinates" : "name"
                onChanged: v => page.findBy(v)
            }
        }

        SettingRow {
            label: "Place"
            visible: !page.byCoordinates

            TextField {
                id: locationField

                width: Style.space(220)
                height: Style.spacing.controlHeight
                text: Config.weather.location
                placeholderText: "Bengaluru"

                onEditingFinished: {
                    const next = locationField.text.trim();
                    // Leaving the field is not a change, and setLocation would
                    // clear coordinates even for the name already saved.
                    if (next === Config.weather.location)
                        return;
                    if (next === "") {
                        // setLocation refuses an empty name, since from a
                        // command line it is a mistake. Here it is the way to
                        // turn the weather off.
                        Config.set("weather.location", "");
                        return;
                    }
                    Weather.setLocation(next);
                }

                FocusRing {
                    visible: locationField.activeFocus
                }
            }
        }

        SettingRow {
            label: "Latitude"
            help: "Round them off to keep your street private."
            visible: page.byCoordinates

            TextField {
                id: latitudeField

                width: Style.spacing.numberFieldWidth
                height: Style.spacing.controlHeight
                text: page.fixed ? String(Config.weather.latitude) : ""
                placeholderText: "12.97"
                onAccepted: page.applyCoordinates()

                validator: DoubleValidator {
                    bottom: -90
                    top: 90
                    decimals: 6
                    notation: DoubleValidator.StandardNotation
                }

                FocusRing {
                    visible: latitudeField.activeFocus
                }
            }
        }

        SettingRow {
            label: "Longitude"
            visible: page.byCoordinates

            // Apply is drawn first but comes after the field, so that Tab goes
            // from one coordinate to the other.
            Row {
                spacing: Style.spacing.lg
                layoutDirection: Qt.RightToLeft

                TextField {
                    id: longitudeField

                    width: Style.spacing.numberFieldWidth
                    height: Style.spacing.controlHeight
                    text: page.fixed ? String(Config.weather.longitude) : ""
                    placeholderText: "77.59"
                    onAccepted: page.applyCoordinates()

                    validator: DoubleValidator {
                        bottom: -180
                        top: 180
                        decimals: 6
                        notation: DoubleValidator.StandardNotation
                    }

                    FocusRing {
                        visible: longitudeField.activeFocus
                    }
                }

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Apply"
                    enabled: page.coordinatesReady
                    onClicked: page.applyCoordinates()
                }
            }
        }
    }

    // Saved as a pair: half of one is not a place.
    readonly property bool coordinatesReady: latitudeField.acceptableInput && longitudeField.acceptableInput && (!fixed || Number(latitudeField.text) !== Config.weather.latitude || Number(longitudeField.text) !== Config.weather.longitude)

    function applyCoordinates() {
        if (coordinatesReady)
            Weather.setCoordinates(latitudeField.text, longitudeField.text);
    }

    SettingSection {
        title: "Forecast"

        SettingRow {
            label: "Units"

            Segmented {
                options: [
                    {
                        value: "metric",
                        label: "°C, km/h"
                    },
                    {
                        value: "imperial",
                        label: "°F, mph"
                    }
                ]
                value: Config.weather.units
                onChanged: v => Config.set("weather.units", v)
            }
        }

        SettingRow {
            label: "Refresh, minutes"
            help: "5 at least. Only bars with the weather widget refresh."

            Stepper {
                from: 5
                to: 1440
                value: Config.weather.intervalMin
                onModified: v => Config.set("weather.intervalMin", v)
            }
        }

        SettingRow {
            label: "Hourly forecast, hours"
            help: "0 hides the hourly row."

            Stepper {
                from: 0
                to: 24
                value: Config.weather.hourlyHours
                onModified: v => Config.set("weather.hourlyHours", v)
            }
        }
    }
}

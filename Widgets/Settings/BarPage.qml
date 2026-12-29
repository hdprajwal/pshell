import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "BarWidgets.js" as BarWidgets

// Where the bar is, what is on it, and how large and how far apart it is
// drawn. The bar reads the same keys, so it changes as they are written.
SettingsPage {
    id: page

    title: "Bar"

    readonly property bool upright: Config.position === "left" || Config.position === "right"
    readonly property var sections: ["left", "center", "right"]

    function sectionName(section) {
        const names = upright ? ["Top", "Middle", "Bottom"] : ["Left", "Centre", "Right"];
        return names[sections.indexOf(section)];
    }

    function entriesOf(section) {
        const list = Config[section];
        return Array.isArray(list) ? list : [];
    }

    // ---------------------------------------------------- the chosen widget

    // A place on the bar and the kind of widget it held. An edit to
    // config.json can put something else there, and then nothing is chosen.
    property var chosen: null
    readonly property var entry: {
        if (chosen === null)
            return null;
        const e = entriesOf(chosen.section)[chosen.index];
        return e && BarWidgets.kindOf(e, WidgetRegistry.widgets) === chosen.kind ? e : null;
    }
    readonly property var about: BarWidgets.describe(entry, WidgetRegistry.widgets)
    // A string, so that editing the entry does not count as a change here and
    // rebuild the row being edited.
    readonly property string kind: entry !== null ? chosen.kind : ""
    readonly property var options: BarWidgets.options(kind)

    // The last widget taken off. `rest` is what it left in its section, and
    // once that is not what is there, putting it back could make two of it.
    property var removed: null
    readonly property bool undoable: removed !== null && JSON.stringify(entriesOf(removed.section)) === removed.rest

    function choose(section, index) {
        removed = null;
        chosen = {
            section: section,
            index: index,
            kind: BarWidgets.kindOf(entriesOf(section)[index], WidgetRegistry.widgets)
        };
    }

    function pick(section, index) {
        if (entry !== null && chosen.section === section && chosen.index === index)
            chosen = null;
        else
            choose(section, index);
    }

    function setOption(option, value) {
        if (entry !== null)
            Config.setEntry(chosen.section, chosen.index, option.key, BarWidgets.saved(option, value));
    }

    function add(section, entry) {
        const index = entriesOf(section).length;
        if (!Config.insertEntry(section, index, entry))
            return;
        choose(section, index);
        strips.itemAt(sections.indexOf(section)).strip.focusItem(index);
    }

    function move(step) {
        const to = Config.stepFrom(chosen.section, chosen.index, step);
        if (to !== null && Config.moveEntry(chosen.section, chosen.index, to))
            choose(to.section, to.index);
    }

    function remove() {
        const gone = {
            section: chosen.section,
            index: chosen.index,
            entry: entry,
            name: about.name,
            rest: ""
        };
        if (!Config.removeEntry(gone.section, gone.index))
            return;
        gone.rest = JSON.stringify(entriesOf(gone.section));
        chosen = null;
        removed = gone;
        undoButton.forceActiveFocus(Qt.TabFocusReason);
    }

    function undo() {
        // The button keeps the keyboard when it is hidden.
        if (!undoable)
            return;
        const back = removed;
        if (!Config.insertEntry(back.section, back.index, back.entry))
            return;
        choose(back.section, back.index);
        strips.itemAt(sections.indexOf(back.section)).strip.focusItem(back.index);
    }

    onOnScreenChanged: if (!onScreen)
        removed = null

    // ------------------------------------------------------------- the page

    PageLead {
        LeadField {
            label: "Position"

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
                        value: "left",
                        label: "Left"
                    },
                    {
                        value: "right",
                        label: "Right"
                    }
                ]
                value: Config.position
                onChanged: v => Config.set("position", v)
            }
        }

        LeadField {
            label: "Thickness"

            Stepper {
                from: 16
                to: 100
                value: Config.size
                onModified: v => Config.set("size", v)
            }
        }
    }

    SettingSection {
        title: "Widgets"

        Repeater {
            id: strips

            model: page.sections

            SettingRow {
                id: sectionRow

                required property string modelData
                readonly property alias strip: strip

                label: page.sectionName(modelData)

                WidgetStrip {
                    id: strip

                    maxWidth: sectionRow.width - Style.space(100)
                    items: page.entriesOf(sectionRow.modelData).map(e => BarWidgets.describe(e, WidgetRegistry.widgets))
                    selected: page.entry !== null && page.chosen.section === sectionRow.modelData ? page.chosen.index : -1
                    onPicked: index => page.pick(sectionRow.modelData, index)
                    onAddRequested: {
                        picker.section = sectionRow.modelData;
                        picker.openAt(strip, strip.plusPosition());
                    }
                }
            }
        }
    }

    WidgetPicker {
        id: picker

        property string section: ""

        choices: BarWidgets.addable(page.sections.reduce((all, s) => all.concat(page.entriesOf(s)), []), WidgetRegistry.widgets)
        onPicked: entry => page.add(section, entry)
    }

    SettingSection {
        visible: page.undoable

        SettingRow {
            label: page.removed !== null ? page.removed.name + " removed" : ""

            ActionButton {
                id: undoButton

                label: "Undo"
                icon: Glyphs.undo
                onClicked: page.undo()
            }
        }
    }

    SettingSection {
        visible: page.entry !== null

        Item {
            width: parent.width
            height: Style.space(42)

            MaterialIcon {
                id: widgetIcon

                anchors.left: parent.left
                anchors.leftMargin: Style.spacing.xxl
                anchors.verticalCenter: parent.verticalCenter
                name: page.about.icon
                size: Style.space(17)
            }

            Text {
                anchors.left: widgetIcon.right
                anchors.leftMargin: Style.spacing.lg
                anchors.right: buttons.left
                anchors.rightMargin: Style.spacing.lg
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: page.about.name
                color: Commons.Color.foreground
                elide: Text.ElideRight
                font.family: Style.font.family
                font.pixelSize: Style.font.body
            }

            Row {
                id: buttons

                anchors.right: parent.right
                anchors.rightMargin: Style.spacing.xxl
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.spacing.xs

                // At the end of the bar an arrow dims but stays enabled:
                // disabling it would take the keyboard off it.
                CardButton {
                    icon: Glyphs.back
                    tooltipText: "Move back"
                    live: page.entry !== null && Config.stepFrom(page.chosen.section, page.chosen.index, -1) !== null
                    onClicked: page.move(-1)
                }

                CardButton {
                    icon: Glyphs.forward
                    tooltipText: "Move forward"
                    live: page.entry !== null && Config.stepFrom(page.chosen.section, page.chosen.index, 1) !== null
                    onClicked: page.move(1)
                }

                CardButton {
                    icon: Glyphs.remove
                    tooltipText: "Remove"
                    onClicked: page.remove()
                }
            }
        }

        Repeater {
            model: page.options

            SettingRow {
                id: option

                required property var modelData
                readonly property var current: {
                    const value = BarWidgets.valueOf(page.entry, modelData);
                    const unset = page.entry === null || !page.entry[modelData.key];
                    return modelData.scaled && unset ? Style.space(value) : value;
                }

                label: modelData.label

                Loader {
                    sourceComponent: ({
                            "switch": switchControl,
                            member: memberControl,
                            number: numberControl,
                            choice: choiceControl,
                            text: textControl
                        })[option.modelData.kind]
                }

                Component {
                    id: switchControl

                    SettingSwitch {
                        checked: option.current === true
                        onToggled: page.setOption(option.modelData, !checked)
                    }
                }

                Component {
                    id: memberControl

                    SettingSwitch {
                        checked: option.current.indexOf(option.modelData.item) >= 0
                        onToggled: page.setOption(option.modelData, BarWidgets.toggled(page.entry, option.modelData))
                    }
                }

                Component {
                    id: numberControl

                    Stepper {
                        from: option.modelData.from
                        to: option.modelData.to
                        value: option.current
                        onModified: v => page.setOption(option.modelData, v)
                    }
                }

                Component {
                    id: choiceControl

                    Segmented {
                        options: BarWidgets.choices(option.modelData, option.current)
                        value: option.current
                        onChanged: v => page.setOption(option.modelData, v)
                    }
                }

                Component {
                    id: textControl

                    TextField {
                        id: field

                        // What is saved, not the default, which is the hint.
                        readonly property string saved: page.entry !== null && page.entry[option.modelData.key] ? String(page.entry[option.modelData.key]) : ""

                        // Typing ends the binding, so it is made again.
                        function follow() {
                            text = Qt.binding(() => saved);
                        }

                        width: Style.space(220)
                        height: Style.spacing.controlHeight
                        text: saved
                        placeholderText: option.modelData.hint
                        // Going to another window also counts as finishing.
                        // It is not: a script's command runs once saved, and
                        // half of one could do anything. What was typed waits.
                        onEditingFinished: {
                            if (!Window.active)
                                return;
                            const typed = text.trim() === "" ? "" : text;
                            follow();
                            if (typed !== saved)
                                page.setOption(option.modelData, typed);
                        }

                        // Leaving the page, or closing the window, drops what
                        // was not entered.
                        Connections {
                            target: page

                            function onOnScreenChanged() {
                                if (!page.onScreen)
                                    field.follow();
                            }
                        }

                        FocusRing {
                            visible: field.activeFocus
                        }
                    }
                }
            }
        }
    }

    SettingSection {
        title: "Text and icons"

        SettingRow {
            label: "Font"

            // Picking one assigns to `value`, which ends its binding.
            SearchableDropdown {
                width: Style.space(190)
                showLabel: false
                options: ["monospace"].concat(Qt.fontFamilies().filter(f => f !== "monospace"))
                value: Config.fontFamily
                onChanged: v => {
                    Config.set("font", v);
                    value = Qt.binding(() => Config.fontFamily);
                }
            }
        }

        SettingRow {
            label: "Text size"
            help: "Panels and this window grow with it."

            Stepper {
                from: 8
                to: 32
                value: Config.fontSize
                onModified: v => Config.set("fontSize", v)
            }
        }

        SettingRow {
            label: "Bar text size"

            Stepper {
                from: 6
                to: 48
                value: Config.barFontSize
                onModified: v => Config.set("barFontSize", v)
            }
        }

        SettingRow {
            label: "Bar icon size"

            Stepper {
                from: 6
                to: 64
                value: Config.barIconSize
                onModified: v => Config.set("barIconSize", v)
            }
        }
    }

    SettingSection {
        title: "Spacing"

        SettingRow {
            label: "Between widgets"

            Stepper {
                from: 0
                to: 100
                value: Config.gap
                onModified: v => Config.set("gap", v)
            }
        }

        SettingRow {
            label: "At the ends"

            Stepper {
                from: 0
                to: 200
                value: Config.padding
                onModified: v => Config.set("padding", v)
            }
        }

        SettingRow {
            label: "From the screen edge"
            // config.json can also set each side on its own.
            help: Config.data.margin && typeof Config.data.margin === "object" ? "Each side has its own now. Changing this sets all four." : ""

            Stepper {
                from: 0
                to: 200
                value: Config.margin[Config.position] ?? 0
                onModified: v => Config.set("margin", v)
            }
        }
    }

    component CardButton: Button {
        id: cardButton

        property string icon: ""
        property bool live: true

        focusable: true
        implicitWidth: Style.space(28)
        implicitHeight: Style.space(28)

        MaterialIcon {
            anchors.centerIn: parent
            name: cardButton.icon
            size: Style.space(17)
            opacity: cardButton.live ? 1 : 0.4
        }

        FocusRing {
            visible: cardButton.activeFocus
        }
    }
}

import QtQuick
import QtQuick.Controls as QQC
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A number between a minus and a plus. Type it, step it with the buttons, or
// hold one down.
QQC.SpinBox {
    id: root

    signal modified(int value)

    // Throws away digits typed but not yet entered. The field reads them back
    // when it loses focus, so without this there is no way to leave it
    // without saving.
    function revert() {
        // From the value: displayText already holds what was typed. Setting
        // the text corrects displayText too, and then the two can be bound
        // again.
        contentItem.text = textFromValue(value, locale);
        contentItem.text = Qt.binding(() => root.displayText);
    }

    readonly property var _border: Border.controlSpec("normal", Commons.Color.foreground, Commons.Color.accent)
    readonly property int _edge: Math.max(Border.left(_border), Border.top(_border))
    readonly property int _button: Style.spacing.controlHeight

    implicitWidth: Style.space(120)
    implicitHeight: Style.spacing.controlHeight
    padding: 0
    leftPadding: _button
    rightPadding: _button
    editable: true
    font.family: Style.font.family
    font.pixelSize: Style.font.body

    // Plain digits: a locale's "1,000" does not fit the field, and the config
    // file has no commas in it either.
    textFromValue: (value, locale) => String(value)
    valueFromText: (text, locale) => {
        const n = parseInt(text, 10);
        return isFinite(n) ? n : root.value;
    }

    onValueModified: root.modified(value)

    background: BorderSurface {
        color: "transparent"
        borderSpec: root._border
        radius: Style.cornerRadius

        FocusRing {
            visible: root.activeFocus
        }
    }

    contentItem: TextInput {
        text: root.displayText
        font: root.font
        color: Commons.Color.foreground
        selectionColor: Style.selectionFill
        selectedTextColor: Commons.Color.foreground
        horizontalAlignment: Qt.AlignHCenter
        verticalAlignment: Qt.AlignVCenter
        validator: root.validator
        inputMethodHints: Qt.ImhFormattedNumbersOnly
        selectByMouse: true
        clip: true
    }

    down.indicator: StepButton {
        x: 0
        symbol: "−"
        hovered: root.down.hovered
        pressed: root.down.pressed
        live: root.value > root.from
        topLeftRadius: radius
        bottomLeftRadius: radius
        dividerX: width - divider
    }

    up.indicator: StepButton {
        x: root.width - width
        symbol: "+"
        hovered: root.up.hovered
        pressed: root.up.pressed
        live: root.value < root.to
        topRightRadius: radius
        bottomRightRadius: radius
        dividerX: 0
    }

    component StepButton: Item {
        id: button

        property string symbol: ""
        property bool hovered: false
        property bool pressed: false
        property bool live: true
        property real dividerX: 0
        readonly property real divider: Style.spacing.hairline
        readonly property real radius: Math.max(0, Style.cornerRadius - root._edge)
        property real topLeftRadius: 0
        property real bottomLeftRadius: 0
        property real topRightRadius: 0
        property real bottomRightRadius: 0

        implicitWidth: root._button
        implicitHeight: root.height
        height: root.height

        Rectangle {
            anchors.fill: parent
            anchors.margins: root._edge
            topLeftRadius: button.topLeftRadius
            bottomLeftRadius: button.bottomLeftRadius
            topRightRadius: button.topRightRadius
            bottomRightRadius: button.bottomRightRadius
            color: button.live && button.pressed ? Style.pressedFill : (button.live && button.hovered ? Style.hoverFill : "transparent")
        }

        Rectangle {
            x: button.dividerX
            y: root._edge
            width: button.divider
            height: parent.height - 2 * y
            color: Border.color(root._border)
        }

        Text {
            anchors.centerIn: parent
            text: button.symbol
            color: Commons.Color.foreground
            opacity: button.live ? 1 : 0.4
            font.family: Style.font.family
            font.pixelSize: Style.font.title
        }
    }
}

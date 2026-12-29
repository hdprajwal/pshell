import QtQuick
import QtTest

Item {
    id: scene
    width: 520
    height: 400

    Component {
        id: segmented
        Segmented {
            x: 20
            y: 20
            options: [
                { value: "a", label: "First" },
                { value: "b", label: "Second" },
                { value: "c", label: "Third" }
            ]
            value: "a"
            onChanged: next => value = next
        }
    }

    Component {
        id: stepper
        Stepper {
            x: 20
            y: 20
            from: 0
            to: 20
            value: 5
        }
    }

    Component {
        id: toggle
        SettingSwitch {
            x: 20
            y: 20
        }
    }

    Component {
        id: strip
        WidgetStrip {
            x: 20
            y: 20
            maxWidth: 400
            items: [
                { name: "One", icon: "a" },
                { name: "Two", icon: "b" },
                { name: "Three", icon: "c" }
            ]
        }
    }

    Component {
        id: picker
        WidgetPicker {
            choices: ["Battery", "Clock", "Clipboard"].map(n => ({ name: n, icon: "a", entry: n }))
        }
    }

    Item {
        id: elsewhere
    }

    SignalSpy {
        id: spy
    }

    TestCase {
        name: "SettingsControls"
        when: windowShown

        function make(component, signalName) {
            const item = createTemporaryObject(component, scene);
            verify(item !== null);
            spy.target = item;
            spy.signalName = signalName;
            spy.clear();
            waitForRendering(item);
            return item;
        }

        function test_segmented_click() {
            const item = make(segmented, "changed");
            mouseClick(item, item.width - 10, item.height / 2);
            compare(item.value, "c");
            // The one already chosen is not chosen again.
            mouseClick(item, item.width - 10, item.height / 2);
            compare(spy.count, 1);
        }

        function test_segmented_keys() {
            const item = make(segmented, "changed");
            item.forceActiveFocus();
            keyClick(Qt.Key_Right);
            compare(item.value, "a");
            keyClick(Qt.Key_Return);
            compare(item.value, "b");
            keyClick(Qt.Key_Left);
            keyClick(Qt.Key_Left);
            keyClick(Qt.Key_Space);
            compare(item.value, "a");
        }

        function test_stepper_buttons() {
            const item = make(stepper, "modified");
            mouseClick(item, item.width - 10, item.height / 2);
            compare(item.value, 6);
            mouseClick(item, 10, item.height / 2);
            mouseClick(item, 10, item.height / 2);
            compare(item.value, 4);
            compare(spy.count, 3);
        }

        function test_stepper_stops_at_its_ends() {
            const item = make(stepper, "modified");
            item.value = 20;
            mouseClick(item, item.width - 10, item.height / 2);
            compare(item.value, 20);
            compare(spy.count, 0);
        }

        function type(item, digits) {
            item.contentItem.forceActiveFocus();
            item.contentItem.selectAll();
            for (const digit of digits)
                keyClick(digit);
        }

        function test_stepper_typing() {
            const item = make(stepper, "modified");
            type(item, "12");
            keyClick(Qt.Key_Return);
            compare(item.value, 12);
            compare(spy.count, 1);
        }

        // Leaving a page drops a number nobody entered.
        function test_stepper_revert() {
            const item = make(stepper, "modified");
            type(item, "17");
            item.revert();
            elsewhere.forceActiveFocus();
            compare(item.value, 5);
            compare(item.contentItem.text, "5");
            compare(spy.count, 0);
            // And it still follows its value afterwards.
            item.value = 9;
            compare(item.contentItem.text, "9");
        }

        function test_strip_click() {
            const item = make(strip, "picked");
            compare(item.width, 4 * 28);
            mouseClick(item, 28 + 14, 14);
            compare(spy.count, 1);
            compare(spy.signalArguments[0][0], 1);
            spy.signalName = "addRequested";
            spy.clear();
            mouseClick(item, 3 * 28 + 14, 14);
            compare(spy.count, 1);
            compare(item.plusPosition().x, 4 * 28);
        }

        function test_strip_keys() {
            const item = make(strip, "picked");
            item.selected = 1;
            item.forceActiveFocus();
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Return);
            compare(spy.signalArguments[0][0], 2);
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Right);
            spy.signalName = "addRequested";
            spy.clear();
            keyClick(Qt.Key_Space);
            compare(spy.count, 1);
        }

        function test_strip_wraps() {
            const item = make(strip, "picked");
            item.maxWidth = 60;
            tryCompare(item, "height", 2 * 28);
            mouseClick(item, 14, 28 + 14);
            compare(spy.signalArguments[0][0], 2);
        }

        function test_picker() {
            const popup = createTemporaryObject(picker, scene);
            spy.target = popup;
            spy.signalName = "picked";
            spy.clear();
            popup.openAt(elsewhere, Qt.point(300, 10));
            tryCompare(popup, "opened", true);
            keyClick("c");
            keyClick("l");
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            compare(spy.signalArguments[0][0], "Clipboard");
            tryCompare(popup, "opened", false);
            // Opened again, it starts from the whole list.
            popup.openAt(elsewhere, Qt.point(300, 10));
            tryCompare(popup, "opened", true);
            keyClick(Qt.Key_Return);
            compare(spy.signalArguments[1][0], "Battery");
        }

        function test_switch() {
            const item = make(toggle, "toggled");
            mouseClick(item);
            compare(spy.count, 1);
            item.forceActiveFocus();
            keyClick(Qt.Key_Space);
            compare(spy.count, 2);
        }
    }
}

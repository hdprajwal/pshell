import QtQuick
import QtTest
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
    id: scene
    width: 520
    height: 650

    Component {
        id: dropdown
        Dropdown {}
    }
    Component {
        id: searchable
        SearchableDropdown {}
    }
    Component {
        id: multi
        MultiSelect {}
    }

    // Taller than its clip, to stand in for a long settings page.
    Component {
        id: scrolled
        Flickable {
            property alias control: control
            width: 400
            height: 300
            contentHeight: 1200
            contentY: 100
            clip: true
            MultiSelect {
                id: control
                x: 60
                y: 200
                width: 320
                options: ["One", "Two", "Three"]
            }
        }
    }

    TestCase {
        name: "Dropdowns"
        when: windowShown

        // The Popup is not an item, so it has to be looked for in `data`.
        function findPopup(item) {
            if (item.contentItem !== undefined && item.opened !== undefined)
                return item;
            const data = item.data || [];
            for (let i = 0; i < data.length; i++) {
                const found = findPopup(data[i]);
                if (found)
                    return found;
            }
            return null;
        }

        function init() {
            mouseMove(scene, 510, 640);
        }

        function cleanup() {
            Commons.Color.shellValues = {};
        }

        function make(component, props) {
            const control = createTemporaryObject(component, scene, Object.assign({
                x: 60,
                y: 40,
                width: 320,
                options: ["One", "Two", "Three"]
            }, props || {}));
            verify(control !== null);
            return control;
        }

        function test_trigger_data() {
            return [
                { tag: "Dropdown", component: dropdown },
                { tag: "SearchableDropdown", component: searchable },
                { tag: "MultiSelect", component: multi }
            ];
        }

        function test_trigger(data) {
            const control = make(data.component);
            for (let round = 0; round < 2; round++) {
                mouseClick(control, 40, control.height / 2);
                tryCompare(control, "popupOpen", true);
                wait(50);
                mouseClick(control, 40, control.height / 2);
                wait(50);
                compare(control.popupOpen, false, "a second click closes the list and leaves it closed");
            }
        }

        function test_outsideAndEscape_data() {
            return test_trigger_data();
        }

        function test_outsideAndEscape(data) {
            const control = make(data.component);
            control.open();
            tryCompare(control, "popupOpen", true);
            mouseClick(scene, 500, 600);
            tryCompare(control, "popupOpen", false);

            control.open();
            tryCompare(control, "popupOpen", true);
            wait(50);
            keyClick(Qt.Key_Escape);
            tryCompare(control, "popupOpen", false);
        }

        function test_height_data() {
            const cases = [];
            for (const width of ["1", "2", "3 2 5 4"]) {
                for (const count of [0, 1, 4, 8, 12])
                    cases.push({ tag: count + " rows, border " + width, width: width, count: count });
            }
            return cases;
        }

        function test_height(data) {
            Commons.Color.shellValues = { "popups.border-width": data.width };
            const options = [];
            for (let i = 0; i < data.count; i++)
                options.push("Option " + i);
            const control = make(dropdown, { options: options });
            control.open();
            tryCompare(control, "popupOpen", true);
            const popup = findPopup(control);
            const list = popup.contentItem;
            const rows = Math.min(data.count, 8);
            const wanted = rows * control.popupRowHeight + Math.max(0, rows - 1) * Style.spacing.labelGap;
            tryCompare(list, "height", wanted);
            compare(popup.height, wanted + popup.topPadding + popup.bottomPadding);
        }

        // MultiSelect works out its own position and room.
        function test_multiPosition() {
            const control = make(multi, { y: 100 });
            control.open();
            tryCompare(control, "popupOpen", true);
            const popup = findPopup(control);
            const at = popup.contentItem.mapToItem(scene, 0, 0);
            compare(at.x - popup.leftPadding, control.x);
            compare(at.y - popup.topPadding, control.y + control.height + Style.spacing.xxs);
            compare(popup.width, control.width);
        }

        function test_multiFitsBelow() {
            const options = [];
            for (let i = 0; i < 20; i++)
                options.push("Option " + i);
            const control = make(multi, { y: 500, options: options });
            control.open();
            tryCompare(control, "popupOpen", true);
            const popup = findPopup(control);
            const top = control.y + control.height + Style.spacing.xxs;
            tryCompare(popup, "height", scene.height - top - 12);
        }

        function test_multiInScrolledPage() {
            const page = createTemporaryObject(scrolled, scene);
            page.control.open();
            tryCompare(page.control, "popupOpen", true);
            const popup = findPopup(page.control);
            const trigger = page.control.mapToItem(scene, 0, page.control.height);
            const at = popup.contentItem.mapToItem(scene, 0, 0);
            compare(at.x - popup.leftPadding, trigger.x);
            compare(at.y - popup.topPadding, trigger.y + Style.spacing.xxs);
        }
    }
}

import QtQuick
import QtTest
import qs.Components
import qs.Services

Item {
    id: scene
    width: 400
    height: 400

    // What shell.qml hands a section, as far as these widgets ask.
    QtObject {
        id: host
        readonly property bool vertical: Config.position === "left" || Config.position === "right"
        readonly property int barSize: vertical ? 28 : 26
        readonly property string fontFamily: "sans-serif"
        readonly property int fontSize: 12
        readonly property color barForeground: "#ffffff"
        readonly property color urgent: "#ff3333"
        readonly property bool foregroundAnimationEnabled: false
        property var widgets: ({})
        function registerModuleWidget(name, item) { widgets[name] = item; }
        function unregisterModuleWidget(name, item) {}
        function showTooltip(item, text) {}
        function hideTooltip(item) {}
    }

    // Stands in for whatever holds the bar.
    Item {
        id: holder
        width: 400
        height: 400

        Loader {
            id: loader
            active: false
            sourceComponent: Section {
                bar: host
            }
        }
    }

    TestCase {
        name: "BarSection"
        when: windowShown

        function build(position, middle) {
            loader.active = false;
            holder.visible = true;
            Audio.source = null;
            Config.position = position;
            mouseMove(scene, 390, 390);
            loader.active = true;
            loader.item.entries = [{ id: "Plain" }, middle, { id: "Plain" }];
            waitForRendering(scene);
        }

        // From the end of the first widget to the start of the last.
        function between() {
            const slots = loader.item.children.filter(c => c.widgetId !== undefined);
            compare(slots.length, 3);
            return host.vertical ? slots[2].y - slots[0].y - slots[0].height : slots[2].x - slots[0].x - slots[0].width;
        }

        function test_hidden_widget_data() {
            return ["top", "bottom", "left", "right"].map(p => ({ tag: p, position: p }));
        }

        function test_hidden_widget(data) {
            build(data.position, { type: "microphone" });
            tryVerify(() => between() === 12, 1000, "hidden from the start");

            Audio.source = {};
            tryVerify(() => between() === 12 + 27 + 12, 1000, "shown");
            Audio.source = null;
            tryVerify(() => between() === 12, 1000, "hidden again");
            Audio.source = {};
            tryVerify(() => between() === 12 + 27 + 12, 1000, "shown again");
        }

        function test_bar_hidden_and_shown() {
            build("top", { type: "microphone" });
            Audio.source = {};
            tryVerify(() => between() === 51);
            holder.visible = false;
            wait(50);
            holder.visible = true;
            tryVerify(() => between() === 51, 1000, "comes back with the bar");
            tryCompare(loader.item, "width", 20 + 51 + 20);

            Audio.source = null;
            holder.visible = false;
            wait(50);
            holder.visible = true;
            tryCompare(loader.item, "width", 20 + 12 + 20, 1000, "still hidden");
            compare(between(), 12);
        }

        function test_concealed_indicator_data() {
            return [{ tag: "top", position: "top" }, { tag: "left", position: "left" }];
        }

        function test_concealed_indicator(data) {
            build(data.position, { id: "Indicator" });
            tryVerify(() => between() === 12, 1000, "concealed");
            mouseMove(loader.item, 5, 5);
            tryVerify(() => between() === 12 + 20 + 12, 1000, "revealed by a hover");
            compare(host.widgets.Indicator.interactive, true);
            tryCompare(host.widgets.Indicator, "opacity", 0.45);
            mouseMove(scene, 390, 390);
            tryVerify(() => between() === 12, 1000, "concealed again");
        }
    }
}

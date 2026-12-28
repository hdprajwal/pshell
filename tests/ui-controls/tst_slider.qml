import QtQuick
import QtTest
import qs.Ui

Item {
    id: scene
    width: 520
    height: 200

    Component {
        id: component
        PanelSlider {
            x: 60
            y: 40
            width: 300
            onMoved: next => value = next
        }
    }

    SignalSpy {
        id: moved
        signalName: "moved"
    }

    TestCase {
        name: "PanelSlider"
        when: windowShown

        function make(props) {
            const slider = createTemporaryObject(component, scene, props || {});
            verify(slider !== null);
            moved.target = slider;
            moved.clear();
            return slider;
        }

        // Children in the order the file draws them: track, fill, ticks, knob.
        function track(slider) {
            return slider.children[0];
        }
        function fill(slider) {
            return slider.children[1];
        }
        function knob(slider) {
            for (let i = 2; i < slider.children.length; i++) {
                const c = slider.children[i];
                if (c.width === slider.knobSize && c.height === slider.knobSize)
                    return c;
            }
            return null;
        }

        function test_wheel_data() {
            return [
                { tag: "up", x: 0, y: 120, value: 0.55 },
                { tag: "down", x: 0, y: -120, value: 0.45 },
                { tag: "left", x: 120, y: 0, value: 0.5 },
                { tag: "right", x: -120, y: 0, value: 0.5 },
                { tag: "mostly down", x: 40, y: -120, value: 0.45 },
                { tag: "mostly left", x: 120, y: -8, value: 0.5 },
                { tag: "mostly right", x: -120, y: 8, value: 0.5 }
            ];
        }

        function test_wheel(data) {
            const slider = make({ value: 0.5 });
            mouseWheel(slider, 150, slider.height / 2, data.x, data.y);
            fuzzyCompare(slider.value, data.value, 0.0001);
            compare(moved.count, data.value === 0.5 ? 0 : 1);
        }

        function test_knobSitsOnFillEnd_data() {
            return [0, 0.02, 0.25, 0.5, 0.98, 1].map(v => ({ tag: String(v), value: v }));
        }

        function test_knobSitsOnFillEnd(data) {
            const slider = make({ value: data.value });
            wait(200);
            const k = knob(slider);
            const f = fill(slider);
            fuzzyCompare(k.x + k.width / 2, f.x + f.width, 0.01);
            verify(k.x >= -0.01 && k.x + k.width <= slider.width + 0.01, "the knob stays inside the slider");
        }

        // Pressing the middle of the knob must not move it.
        function test_pressOnKnob_data() {
            return test_knobSitsOnFillEnd_data();
        }

        function test_pressOnKnob(data) {
            const slider = make({ value: data.value });
            wait(200);
            const k = knob(slider);
            mousePress(slider, k.x + k.width / 2, slider.height / 2);
            fuzzyCompare(slider.liveValue, data.value, 0.005);
            mouseRelease(slider, k.x + k.width / 2, slider.height / 2);
        }

        function test_edgesReachBothEnds() {
            const slider = make({ value: 0.5 });
            mouseClick(slider, 0, slider.height / 2);
            compare(slider.value, 0);
            mouseClick(slider, slider.width - 1, slider.height / 2);
            compare(slider.value, 1);
        }

        function test_ticksMatchKnob() {
            const slider = make({ value: 0, tickCount: 5, minimum: 0, maximum: 4, integer: true });
            const ticks = [];
            for (let i = 2; i < slider.children.length; i++) {
                const c = slider.children[i];
                if (c.index !== undefined)
                    ticks.push(c);
            }
            compare(ticks.length, 5);
            const k = knob(slider);
            for (let i = 0; i < 5; i++) {
                slider.value = i;
                wait(200);
                fuzzyCompare(ticks[i].x + ticks[i].width / 2, k.x + k.width / 2, 0.01);
            }
        }

        function test_noRoom() {
            const slider = make({ value: 0.5, width: 8 });
            mouseClick(slider, 4, slider.height / 2);
            verify(!isNaN(slider.value));
        }
    }
}

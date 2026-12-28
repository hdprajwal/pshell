import test from "node:test";
import assert from "node:assert/strict";
import { loadQmlJs } from "./load-qml-js.mjs";

const B = loadQmlJs("Services/BatteryAlert.js");
const next = (percent, last) => B.nextAlert(percent, last, 20, 5);

test("alertLevel groups a charge into its five-point step", () => {
    assert.equal(B.alertLevel(21, 20, 5), -1);
    assert.equal(B.alertLevel(20, 20, 5), 20);
    assert.equal(B.alertLevel(16, 20, 5), 20);
    assert.equal(B.alertLevel(15, 20, 5), 15);
    assert.equal(B.alertLevel(11, 20, 5), 15);
    assert.equal(B.alertLevel(10, 20, 5), 10);
    assert.equal(B.alertLevel(0, 20, 5), 0);
});

test("nextAlert stays quiet above the threshold", () => {
    assert.equal(next(50, -1), -1);
    assert.equal(next(21, -1), -1);
});

test("nextAlert warns once per step as the charge falls", () => {
    let last = -1;
    const sent = [];
    for (let p = 25; p >= 3; p--) {
        const level = next(p, last);
        if (level >= 0) {
            sent.push(p);
            last = level;
        }
    }
    assert.deepEqual(sent, [20, 15, 10, 5]);
});

test("nextAlert gives one warning for a jump across several steps", () => {
    assert.equal(next(12, -1), 15);
    assert.equal(next(12, 15), -1);
    assert.equal(next(10, 15), 10);
});

test("nextAlert does not repeat when the charge wobbles back up", () => {
    assert.equal(next(19, 15), -1);
    assert.equal(next(15, 15), -1);
});

// Feeds readings through update() the way the service does, one after another,
// and returns the charges a warning went out at. A bare number is a reading on
// battery, "+n" one on the charger, "?n" one with neither state set.
function warnings(readings, last = -1) {
    const sent = [];
    for (const reading of readings) {
        const state = typeof reading === "string" ? reading[0] : "-";
        const percent = Number(typeof reading === "string" ? reading.slice(1) : reading);
        const next = B.update(percent, state === "+", state === "-", last, 20, 5);
        last = next.last;
        if (next.level >= 0)
            sent.push(percent);
    }
    return sent;
}

test("a charger that flickers does not repeat the warning", () => {
    assert.deepEqual(warnings([20, "+20", 20, "+20", 20]), [20]);
    assert.deepEqual(warnings([9, "+9", 9, "+10", 10, 9]), [9]);
    assert.deepEqual(warnings([5, "+5", "+9", 9, 5]), [5]);
});

test("the next step still warns after a flicker", () => {
    assert.deepEqual(warnings([20, "+20", 19, 16, 15, "+15", 14, 10, "+11", 10, 5]), [20, 15, 10, 5]);
});

test("charging above the threshold arms every warning again", () => {
    assert.deepEqual(warnings([20, 15, "+15", "+20", "+21", 21, 20, 15]), [20, 15, 20, 15]);
    assert.deepEqual(warnings([5, "+5", "+80", 80, 20]), [5, 20]);
});

test("a real charge below the threshold arms the steps it climbed past", () => {
    assert.deepEqual(warnings([5, "+5", "+10", "+15", 15, 11, 10, 5]), [5, 10, 5]);
    assert.deepEqual(warnings([5, "+10", 10, 6, 5]), [5, 5]);
    // 15 itself is only 4 points behind, so it stays quiet.
    assert.deepEqual(warnings([15, "+19", 19, 15, 10]), [15, 10]);
});

test("a charge while the machine slept counts, though no charging was seen", () => {
    assert.deepEqual(warnings([10, 60, 20]), [10, 20]);
    // Just over the threshold arms the lower steps, but not the 20% one.
    assert.deepEqual(warnings([20, 23, 20, 15]), [20, 15]);
    assert.deepEqual(warnings([5, 23, 9, 8, 5]), [5, 9, 5]);
});

test("a reading that wobbles over the threshold on battery does not repeat", () => {
    assert.deepEqual(warnings([20, 21, 20, 24, 20]), [20]);
    assert.deepEqual(warnings([20, 25, 20]), [20, 20]);
});

test("a missing or zero reading neither warns nor forgets", () => {
    assert.deepEqual(warnings([-1, 0, "?-1", "+-1", "+0"]), []);
    assert.deepEqual(warnings([10, -1, 10, 0, 10, "?0", 10, "+0", 10, "+-1", 10]), [10]);
    // Still warns once the real number arrives.
    assert.deepEqual(warnings([0, 12]), [12]);
    assert.deepEqual(warnings([NaN, 12]), [12]);
});

test("a shell started on a low battery warns once", () => {
    assert.deepEqual(warnings([8, 8, 7]), [8]);
    // Started on the charger: quiet until it is unplugged.
    assert.deepEqual(warnings(["+8", "+9", 9, "+9", 9]), [9]);
});

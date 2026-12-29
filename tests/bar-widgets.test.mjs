import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { loadQmlJs } from "./load-qml-js.mjs";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const Bar = loadQmlJs("Widgets/Settings/BarWidgets.js");
const read = path => readFileSync(join(repo, path), "utf8");
const plain = value => JSON.parse(JSON.stringify(value));

const DISK = {
    "me.gpu": { id: "me.gpu", manifest: { name: "GPU" }, allowMultiple: false },
    "me.gap": { id: "me.gap", manifest: { name: "x", barWidget: { displayName: "Gap" } }, allowMultiple: true }
};
const option = (kind, key) => Bar.options(kind).find(o => o.key === key);

test("the page knows every built-in type and no others", () => {
    const list = read("Components/Section.qml").match(/builtinTypes: (\[.*\])/)[1];
    assert.deepEqual(plain(Bar.types()).sort(), JSON.parse(list).sort());
});

test("every setting offered is one the widget reads", () => {
    const file = kind => ({
        capsLock: "CapsLockIndicator/CapsLockIndicator",
        power: "PowerMenu/PowerMenu",
        script: "ProcWidget/ProcWidget"
    })[kind] || [kind, kind].map(k => k[0].toUpperCase() + k.slice(1)).join("/");
    for (const kind of [...plain(Bar.types()), "script"]) {
        const source = read(`Widgets/${file(kind)}.qml`);
        for (const o of Bar.options(kind))
            assert.match(source, new RegExp(`cfg\\.${o.key}\\b`), `${kind}.${o.key}`);
    }
});

test("an entry is what the bar makes of it", () => {
    assert.equal(Bar.kindOf({ type: "battery" }, DISK), "battery");
    assert.equal(Bar.kindOf({ id: "me.gpu" }, DISK), "id:me.gpu");
    assert.equal(Bar.kindOf({ exec: "date" }, DISK), "script");
    assert.equal(Bar.describe({ id: "me.gap" }, DISK).name, "Gap");
    // Not installed, or a type this build does not have.
    assert.equal(Bar.describe({ id: "me.gone" }, DISK).name, "me.gone");
    assert.equal(Bar.describe({ type: "toString" }, DISK).name, "toString");
    assert.equal(Bar.describe(null, DISK).name, "Unknown");
});

test("only what is not on the bar can be added, and always a script", () => {
    const names = Bar.addable([{ type: "clock" }, { id: "me.gpu" }, { id: "me.gap" }, { exec: "a" }], DISK).map(c => c.name);
    assert.ok(!names.includes("Clock"));
    assert.ok(!names.includes("GPU"));
    assert.ok(names.includes("Gap"));
    assert.ok(names.includes("Battery"));
    assert.equal(names.at(-1), "Script");
});

test("a missing or unusable value reads as the default", () => {
    assert.equal(Bar.valueOf({}, option("battery", "lowThreshold")), 20);
    assert.equal(Bar.valueOf({ lowThreshold: "15" }, option("battery", "lowThreshold")), 15);
    assert.equal(Bar.valueOf({ lowThreshold: "x" }, option("battery", "lowThreshold")), 20);
    assert.equal(Bar.valueOf({ showPercent: false }, option("battery", "showPercent")), false);
    assert.equal(Bar.valueOf({ showPercent: "no" }, option("battery", "showPercent")), true);
    assert.equal(Bar.valueOf({ interval: 0 }, option("script", "interval")), 0);
    assert.equal(Bar.valueOf(null, option("calendar", "format")), "ddd dd MMM  HH:mm");
});

test("system monitor readings switch one at a time, and the last one stays", () => {
    const [cpu, ram, , disk] = Bar.options("systemMonitor");
    assert.deepEqual(plain(Bar.toggled({}, disk)), ["cpu", "ram", "temp", "disk"]);
    assert.deepEqual(plain(Bar.toggled({ metrics: "net, cpu" }, cpu)), ["net"]);
    assert.deepEqual(plain(Bar.toggled({ metrics: ["cpu"] }, cpu)), ["cpu"]);
    assert.deepEqual(plain(Bar.toggled({ metrics: ["cpu"] }, ram)), ["cpu", "ram"]);
});

test("an emptied setting is left out of the file, but a script keeps its command key", () => {
    assert.equal(Bar.saved(option("clock", "format"), ""), undefined);
    assert.equal(Bar.saved(option("clock", "format"), "HH"), "HH");
    assert.equal(Bar.saved(option("battery", "showPercent"), false), false);
    assert.equal(Bar.saved(option("script", "exec"), ""), "");
    assert.equal(Bar.kindOf({ exec: "" }, {}), "script");
});

test("a value set by hand is one of the choices", () => {
    const source = option("aiUsage", "barSource");
    assert.equal(Bar.choices(source, "all").length, 2);
    assert.deepEqual(plain(Bar.choices(source, "claude")).at(-1), { value: "claude", label: "claude" });
});

test("a default that grows with the font is marked where the widget scales it", () => {
    const files = { aiUsage: "AiUsage", weather: "Weather", controlCenter: "ControlCenter", systemMonitor: "SystemMonitor", power: "PowerMenu", keybinds: "Keybinds", battery: "Battery", notifications: "Notifications" };
    for (const [kind, name] of Object.entries(files)) {
        const source = read(`Widgets/${name}/${name}.qml`);
        for (const o of Bar.options(kind).filter(o => /width|height/i.test(o.key)))
            assert.equal(!!o.scaled, source.includes(`cfg.${o.key} || Style.space(${o.value})`), `${kind}.${o.key}`);
    }
});

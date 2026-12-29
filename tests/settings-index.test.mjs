import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { loadQmlJs } from "./load-qml-js.mjs";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const Index = loadQmlJs("Widgets/Settings/SettingsIndex.js");
const read = path => readFileSync(join(repo, path), "utf8");
const pageFile = id => `Widgets/Settings/${id[0].toUpperCase()}${id.slice(1)}Page.qml`;

test("every page has a file, a loader and an icon", () => {
    const window = read("Widgets/Settings/SettingsWindow.qml");
    const glyphs = read("Services/Glyphs.qml");
    for (const page of Index.pages()) {
        assert.match(read(pageFile(page.id)), /^SettingsPage \{/m);
        assert.match(window, new RegExp(`^\\s+${page.id}: ${page.id}Page,?$`, "m"));
        assert.match(glyphs, new RegExp(`readonly property string ${page.icon}: `));
    }
});

// Search jumps to a setting by the text on the page, so a label changed there
// and not in the index would open the page and then find nothing.
test("every setting in the index is on its page under that name", () => {
    for (const setting of Index.settings()) {
        const source = read(pageFile(setting.page));
        const named = ["label", "title"].some(key => source.includes(`${key}: "${setting.label}"`));
        assert.ok(named, `${setting.label} is not on the ${setting.page} page`);
    }
});

test("an empty search finds nothing", () => {
    assert.deepEqual(Index.search(""), []);
    assert.deepEqual(Index.search("   "), []);
    assert.deepEqual(Index.search(undefined), []);
});

test("a setting is found by part of its name, in any case", () => {
    assert.equal(Index.search("HIST")[0].label, "History kept");
});

test("a setting is found by its other words and by its page", () => {
    assert.deepEqual(Index.search("latitude").map(s => s.label), ["Location"]);
    assert.ok(Index.search("sound").some(s => s.label === "Tone after a volume change"));
});

test("a match on the name comes before a match on other words", () => {
    // Theme's "Colours from" also has "wallpaper" among its other words.
    assert.equal(Index.search("mode")[0].label, "Mode");
    const labels = Index.search("volume").map(s => s.label);
    assert.deepEqual(labels, ["Tone after a volume change", "Volume keys and other apps"]);
});

test("every word typed has to match", () => {
    assert.deepEqual(Index.search("weather units").map(s => s.label), ["Units"]);
    assert.deepEqual(Index.search("weather carousel"), []);
});

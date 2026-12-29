import test from "node:test";
import assert from "node:assert/strict";
import { loadConfigPath } from "./load-qml-js.mjs";

const Cfg = loadConfigPath();

test("setPath writes a top-level key", () => {
  const next = Cfg.setPath({ position: "top" }, "position", "bottom");
  assert.equal(next.position, "bottom");
});

test("setPath does not mutate the object it was given", () => {
  const before = { position: "top" };
  Cfg.setPath(before, "position", "bottom");
  assert.equal(before.position, "top");
});

test("setPath writes into an existing nested object", () => {
  const next = Cfg.setPath({ shell: { "popups.border": "foreground" } }, "shell.popups.border", "accent");
  assert.equal(next.shell["popups.border"], "accent");
});

test("setPath creates the intermediate object when it is missing", () => {
  const next = Cfg.setPath({}, "shell.popups.border", "accent");
  assert.deepEqual(next, { shell: { "popups.border": "accent" } });
});

test("setPath copies siblings rather than dropping them", () => {
  const next = Cfg.setPath({ size: 30, shell: { a: 1 } }, "shell.b", 2);
  assert.equal(next.size, 30);
  assert.equal(next.shell.a, 1);
  assert.equal(next.shell.b, 2);
});

test("setPath refuses to walk through a non-object and leaves the config alone", () => {
  const before = { margin: 4 };
  const next = Cfg.setPath(before, "margin.top", 8);
  assert.deepEqual(next, { margin: 4 });
});

test("getPath reads a nested value and returns undefined for a missing one", () => {
  assert.equal(Cfg.getPath({ shell: { a: 1 } }, "shell.a"), 1);
  assert.equal(Cfg.getPath({ shell: { a: 1 } }, "shell.b"), undefined);
  assert.equal(Cfg.getPath({}, "a.b.c"), undefined);
});

// ---------------------------------------------------------- widget entries

const LAYOUT = {
  left: [{ type: "workspaces" }],
  center: [{ type: "calendar", format: "HH:mm" }],
  right: [{ type: "network", showName: true }, { type: "clock" }]
};

test("findWidget locates a built-in by its type", () => {
  assert.deepEqual(Cfg.findWidget(LAYOUT, "network"), { section: "right", index: 0 });
  assert.deepEqual(Cfg.findWidget(LAYOUT, "workspaces"), { section: "left", index: 0 });
});

test("findWidget locates an on-disk widget by its id", () => {
  const data = { right: [{ id: "acme.weather", type: "weather" }] };
  assert.deepEqual(Cfg.findWidget(data, "acme.weather"), { section: "right", index: 0 });
});

test("findWidget returns null for a widget that is not in the bar", () => {
  assert.equal(Cfg.findWidget(LAYOUT, "bluetooth"), null);
});

test("setWidgetSetting rewrites only the entry it found", () => {
  const next = Cfg.setWidgetSetting(LAYOUT, "network", "maxNetworks", 12);
  assert.equal(next.right[0].maxNetworks, 12);
  assert.equal(next.right[0].showName, true);
  assert.equal(next.right[1].type, "clock");
  assert.equal(next.center[0].format, "HH:mm");
});

test("setWidgetSetting does not mutate the config it was given", () => {
  Cfg.setWidgetSetting(LAYOUT, "network", "maxNetworks", 12);
  assert.equal(LAYOUT.right[0].maxNetworks, undefined);
});

test("setWidgetSetting on an absent widget returns the config unchanged", () => {
  const next = Cfg.setWidgetSetting(LAYOUT, "bluetooth", "x", 1);
  assert.deepEqual(next, LAYOUT);
});

test("parseObject returns the object a valid file holds", () => {
  assert.deepEqual(Cfg.parseObject('{"position": "top", "right": []}'), { position: "top", right: [] });
  assert.deepEqual(Cfg.parseObject("{}"), {});
});

test("parseObject rejects text that is not JSON", () => {
  assert.equal(Cfg.parseObject('{"position": "top",}'), null);
  assert.equal(Cfg.parseObject(""), null);
  assert.equal(Cfg.parseObject("{"), null);
});

test("parseObject rejects valid JSON that is not an object", () => {
  for (const text of ["null", "42", '"top"', "true", "[]", '[{"type": "clock"}]'])
    assert.equal(Cfg.parseObject(text), null, text);
});

// ------------------------------------------------------ places on the bar

const TWO_SCRIPTS = {
  size: 30,
  left: [{ exec: "a" }, { exec: "b", interval: 5 }],
  center: [],
  right: [{ type: "clock" }]
};

test("setEntry changes the widget at that place and no other", () => {
  const next = Cfg.setEntry(TWO_SCRIPTS, "left", 1, "interval", 9);
  assert.deepEqual(next.left, [{ exec: "a" }, { exec: "b", interval: 9 }]);
  assert.equal(TWO_SCRIPTS.left[1].interval, 5);
  assert.equal(next.size, 30);
});

test("setEntry takes the key out for undefined but keeps false, 0 and empty", () => {
  assert.deepEqual(Cfg.setEntry(TWO_SCRIPTS, "left", 1, "interval", undefined).left[1], { exec: "b" });
  assert.equal(Cfg.setEntry(TWO_SCRIPTS, "left", 1, "exec", "").left[1].exec, "");
  assert.equal(Cfg.setEntry(TWO_SCRIPTS, "left", 1, "interval", 0).left[1].interval, 0);
  assert.equal(Cfg.setEntry(TWO_SCRIPTS, "right", 0, "x", false).right[0].x, false);
});

test("setEntry and removeEntry leave the config alone for a place that is not there", () => {
  assert.equal(Cfg.setEntry(TWO_SCRIPTS, "center", 0, "x", 1), TWO_SCRIPTS);
  assert.equal(Cfg.removeEntry(TWO_SCRIPTS, "left", 2), TWO_SCRIPTS);
});

test("a removed widget goes back where it was", () => {
  const without = Cfg.removeEntry(TWO_SCRIPTS, "left", 0);
  assert.deepEqual(without.left, [{ exec: "b", interval: 5 }]);
  assert.deepEqual(Cfg.insertEntry(without, "left", 0, { exec: "a" }), TWO_SCRIPTS);
});

test("insertEntry makes a section the config does not have", () => {
  assert.deepEqual(Cfg.insertEntry({}, "right", 5, { type: "clock" }), { right: [{ type: "clock" }] });
  assert.deepEqual(Cfg.insertEntry({}, "middle", 0, { type: "clock" }), {});
});

test("stepping walks the whole bar and stops at its ends", () => {
  let data = TWO_SCRIPTS;
  let at = { section: "left", index: 0 };
  const seen = [];
  for (let to; (to = Cfg.stepFrom(data, at.section, at.index, 1)); at = to) {
    data = Cfg.moveEntry(data, at.section, at.index, to);
    assert.equal(data[to.section][to.index].exec, "a");
    seen.push(`${to.section}${to.index}`);
  }
  assert.deepEqual(seen, ["left1", "center0", "right0", "right1"]);
  assert.equal(Cfg.stepFrom(data, "left", 0, -1), null);
  assert.deepEqual(Cfg.stepFrom(TWO_SCRIPTS, "center", 0, -1), { section: "left", index: 2 });
});

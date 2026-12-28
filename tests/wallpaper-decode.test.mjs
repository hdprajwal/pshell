import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { loadQmlJs } from "./load-qml-js.mjs";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const script = join(repo, "Services", "wallpaper-size.sh");
const { parseSize, decodeSize, same, nextStep } = loadQmlJs("Services/WallpaperDecode.js");

const screen = { width: 1920, height: 1080 };
const own = { width: -1, height: -1 };

// ------------------------------------------------------------ decode size

test("a picture larger than the screen decodes at the screen's size", () => {
    assert.deepEqual(decodeSize({ width: 5760, height: 3840 }, screen), screen);
    assert.deepEqual(decodeSize({ width: 1920, height: 1080 }, screen), screen);
    // A rotated screen is taller than it is wide.
    assert.deepEqual(decodeSize({ width: 5760, height: 3840 }, { width: 1080, height: 1920 }), { width: 1080, height: 1920 });
});

test("a picture short on either side keeps its own size", () => {
    assert.deepEqual(decodeSize({ width: 675, height: 1199 }, screen), own);
    assert.deepEqual(decodeSize({ width: 6000, height: 1000 }, screen), own);
    assert.deepEqual(decodeSize({ width: 1000, height: 6000 }, screen), own);
});

test("a picture whose size could not be read keeps its own size", () => {
    assert.deepEqual(decodeSize(null, screen), own);
});

test("parseSize takes two positive numbers and nothing else", () => {
    assert.deepEqual(parseSize("5760 3840\n"), { width: 5760, height: 3840 });
    for (const text of ["", undefined, "5760", "0 0", "5760 x", "1 2 3", "-1 5"])
        assert.equal(parseSize(text), null, JSON.stringify(text));
});

// -------------------------------------------------------------- crossfade

// The decisions on their own. tests/wallpaper-fade.test.mjs runs them in the
// real QML.
test("nextStep", () => {
    const none = { url: "", ...own };
    const a = { url: "a", ...screen };
    const b = { url: "b", ...screen };
    // Not known yet, or in the middle of a fade.
    assert.equal(nextStep(null, false, a, none, false), "wait");
    assert.equal(nextStep(b, true, a, none, false), "wait");
    assert.equal(nextStep(b, false, a, none, false), "load");
    assert.equal(nextStep(b, false, a, b, true), "wait");
    assert.equal(nextStep(b, false, a, b, false), "show");
    // Back to the one on top while another loads.
    assert.equal(nextStep(a, false, a, b, true), "release");
    // Nothing to load for a cleared wallpaper.
    assert.equal(nextStep(none, false, a, none, false), "show");
    // The same file at another size is another picture.
    assert.equal(nextStep({ ...a, width: 3840 }, false, a, none, false), "load");
    assert.ok(!same(a, { url: "a", ...own }));
});

// ------------------------------------------------------- wallpaper-size.sh

function sandbox(t) {
    const root = mkdtempSync(join(tmpdir(), "pshell-size-"));
    t.after(() => rmSync(root, { recursive: true, force: true }));
    return root;
}

function image(root, name, size) {
    const path = join(root, name);
    const made = spawnSync("magick", ["-size", size, "xc:red", path]);
    assert.equal(made.status, 0, made.stderr.toString());
    return path;
}

// A PATH with only what the script needs, and the given tools.
function path(root, tools) {
    const bin = join(root, "bin-" + tools.join("-"));
    mkdirSync(bin);
    for (const tool of ["sh", "head", "sed", ...tools]) {
        const real = spawnSync("sh", ["-c", 'command -v "$1"', "sh", tool]).stdout.toString().trim();
        assert.ok(real !== "", `${tool} is not installed`);
        symlinkSync(real, join(bin, tool));
    }
    return bin;
}

function run(file, PATH = process.env.PATH) {
    const out = spawnSync("/bin/sh", [script, file], { env: { PATH, HOME: "/nonexistent" } });
    assert.equal(out.status, 0, out.stderr.toString());
    return out.stdout.toString();
}

for (const tools of [["magick"], ["vipsheader"]]) {
    test(`reads the size with ${tools[0]}`, t => {
        const root = sandbox(t);
        const bin = path(root, tools);
        for (const name of ["a.png", "a.jpg", "a.webp", "a [0].jpg", "it's $(odd) %w *.png"])
            assert.equal(run(image(root, name, "300x200"), bin), "300 200\n", name);
    });
}

test("prints nothing for what it cannot read", t => {
    const root = sandbox(t);
    const bad = join(root, "bad.png");
    writeFileSync(bad, "not a png\n");
    assert.equal(run(bad), "");
    assert.equal(run(join(root, "gone.png")), "");
    assert.equal(run(image(root, "a.png", "300x200"), path(root, [])), "");
});

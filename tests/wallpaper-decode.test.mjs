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

// The background window's two slots, driven the way Wallpaper.qml drives
// them, with loads and fades that end when a test says so.
function win() {
    const none = { url: "", ...own };
    const w = {
        wanted: null, front: none, back: none, loading: false, fading: false, shown: [],
        step: () => nextStep(w.wanted, w.fading, w.front, w.back, w.loading),
        advance() {
            if (w.step() === "load") {
                w.back = w.wanted;
                w.loading = w.wanted.url !== "";
            }
            const step = w.step();
            if (step === "release") {
                w.back = none;
                w.loading = false;
            } else if (step === "show") {
                [w.front, w.back] = [w.back, w.front];
                w.fading = true;
                w.shown.push(w.front.url);
            }
        },
        want(url, size = screen) {
            w.wanted = url === null ? null : { url, ...(url === "" ? own : size) };
            w.advance();
        },
        loaded() {
            w.loading = false;
            w.advance();
        },
        faded() {
            w.fading = false;
            w.back = none;
            w.advance();
        },
        held: () => [w.front.url, w.back.url],
    };
    return w;
}

function showing(url) {
    const w = win();
    w.want(url);
    w.loaded();
    w.faded();
    w.shown.length = 0;
    return w;
}

test("one change fades once and lets go of the old picture", () => {
    const w = showing("a");
    assert.deepEqual(w.held(), ["a", ""]);
    w.want("b");
    assert.deepEqual(w.shown, []);
    w.loaded();
    assert.deepEqual(w.shown, ["b"]);
    assert.deepEqual(w.held(), ["b", "a"]);
    w.faded();
    assert.deepEqual(w.held(), ["b", ""]);
});

test("the same picture again does nothing", () => {
    const w = showing("a");
    w.want("a");
    assert.deepEqual(w.shown, []);
    assert.deepEqual(w.held(), ["a", ""]);
});

test("changing back while the next picture loads stays on the first", () => {
    const w = showing("a");
    w.want("b");
    w.want("a");
    w.loaded();
    assert.deepEqual(w.shown, []);
    assert.deepEqual(w.held(), ["a", ""]);
});

test("a change during a load only shows the last one", () => {
    const w = showing("a");
    w.want("b");
    w.want(null);
    // b finishes while c's size is still being read.
    w.loaded();
    w.want("c");
    w.loaded();
    assert.deepEqual(w.shown, ["c"]);
});

test("changes during a fade wait for it, then go to the last one", () => {
    const w = showing("a");
    w.want("b");
    w.loaded();
    w.want("c");
    w.want("d");
    // The slot fading out keeps its picture until it is gone.
    assert.deepEqual(w.held(), ["b", "a"]);
    w.faded();
    w.loaded();
    w.faded();
    assert.deepEqual(w.shown, ["b", "d"]);
    assert.deepEqual(w.held(), ["d", ""]);
});

test("clearing the wallpaper fades at once, with nothing to load", () => {
    const w = showing("a");
    w.want("");
    assert.deepEqual(w.shown, [""]);
    w.faded();
    assert.deepEqual(w.held(), ["", ""]);
});

test("the same file at another size is another picture", () => {
    const w = showing("a");
    w.want("a", { width: 3840, height: 2160 });
    w.loaded();
    assert.deepEqual(w.shown, ["a"]);
    assert.ok(!same({ url: "a", ...screen }, { url: "a", ...own }));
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

import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, chmodSync, symlinkSync, existsSync, openSync, closeSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const script = join(repo, "Services", "camera.sh");
// By absolute path, so the test that empties PATH can still start it.
const sh = spawnSync("sh", ["-c", "command -v sh"]).stdout.toString().trim();

// The real Services/camera.sh against a made-up /dev and /sys, and a fake
// fuser that writes down what it was asked. No test looks at a real camera.
function sandbox(t) {
    const root = mkdtempSync(join(tmpdir(), "pshell-camera-"));
    t.after(() => rmSync(root, { recursive: true, force: true }));
    const box = { root, dev: join(root, "dev"), sys: join(root, "sys"), bin: join(root, "bin"), log: join(root, "fuser.log") };
    for (const d of [box.dev, box.bin, join(box.sys, "module"), join(box.sys, "class", "video4linux")])
        mkdirSync(d, { recursive: true });
    fuser(box);
    return box;
}

// A fuser that finds the named nodes open, and like the real one says so on
// stderr as "/dev/video0:", with the process ids on stdout. It only finds
// what it was asked about.
function fuser(box, ...open) {
    const path = join(box.bin, "fuser");
    const cases = open.map(n => `${join(box.dev, n)}) echo "$f:" >&2; echo 1234; found=0 ;;`).join("\n");
    writeFileSync(path, `#!${sh}
printf '%s\\n' "$@" >> "${box.log}"
found=1
for f; do
case "$f" in
${cases}
*) ;;
esac
done
exit $found
`);
    chmodSync(path, 0o755);
}

// `users` is what the module's refcnt file holds; null leaves the file out.
function module(box, name, users) {
    const dir = join(box.sys, "module", name);
    mkdirSync(dir, { recursive: true });
    if (users !== null)
        writeFileSync(join(dir, "refcnt"), `${users}\n`);
}

// The links /sys has: class/video4linux/videoN/device/driver/module. A
// driver of null is a node with no driver behind it, as a virtual camera has.
function camera(box, node, driver) {
    writeFileSync(join(box.dev, node), "");
    const dir = join(box.sys, "class", "video4linux", node);
    mkdirSync(dir);
    if (driver === null)
        return;
    mkdirSync(join(dir, "device", "driver"), { recursive: true });
    symlinkSync(join(box.sys, "module", driver), join(dir, "device", "driver", "module"));
}

function run(box, path = box.bin) {
    rmSync(box.log, { force: true });
    const out = spawnSync(sh, [script, box.dev, box.sys], { env: { PATH: path } });
    assert.equal(out.status, 0, out.stderr.toString());
    assert.equal(out.stderr.toString(), "");
    return { answer: out.stdout.toString().trim(), scanned: existsSync(box.log) };
}

test("an idle USB camera is not in use, and fuser is not run", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 0);
    camera(box, "video0", "uvcvideo");
    camera(box, "video1", "uvcvideo");
    fuser(box, "video0");
    assert.deepEqual(run(box), { answer: "no", scanned: false });
});

test("no camera at all is not in use, and fuser is not run", t => {
    assert.deepEqual(run(sandbox(t)), { answer: "no", scanned: false });
});

test("a USB camera whose driver is held is in use when fuser finds it open", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    fuser(box, "video0");
    assert.deepEqual(run(box), { answer: "yes", scanned: true });
});

test("a USB camera held only through its media node is not in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    writeFileSync(join(box.dev, "media0"), "");
    fuser(box, "media0");
    assert.deepEqual(run(box), { answer: "no", scanned: true });
    fuser(box, "video0", "media0");
    assert.deepEqual(run(box), { answer: "yes", scanned: true });
});

test("a USB camera held by nobody fuser can see is in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    writeFileSync(join(box.dev, "media0"), "");
    assert.deepEqual(run(box), { answer: "yes", scanned: true });
});

test("a USB camera closed while fuser was looking is not in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    const path = join(box.bin, "fuser");
    writeFileSync(path, `#!${sh}\necho 0 > "${join(box.sys, "module", "uvcvideo", "refcnt")}"\nexit 1\n`);
    assert.equal(run(box).answer, "no");
});

test("a count that cannot be read asks fuser", t => {
    for (const users of [null, ""]) {
        const box = sandbox(t);
        module(box, "uvcvideo", users);
        camera(box, "video0", "uvcvideo");
        fuser(box, "video0");
        assert.deepEqual(run(box), { answer: "yes", scanned: true }, String(users));
        fuser(box);
        assert.deepEqual(run(box), { answer: "no", scanned: true }, String(users));
    }
});

test("a camera on another driver asks fuser, whatever that driver's count", t => {
    for (const driver of ["other", null]) {
        const box = sandbox(t);
        module(box, "other", 0);
        camera(box, "video0", driver);
        fuser(box, "video0");
        assert.deepEqual(run(box), { answer: "yes", scanned: true }, String(driver));
        fuser(box);
        assert.equal(run(box).answer, "no", String(driver));
    }
});

test("every node counts, not only the first ones", t => {
    // A virtual camera beside a USB one, which has two nodes of its own.
    for (const open of ["video2", "video10"]) {
        const box = sandbox(t);
        module(box, "uvcvideo", 0);
        camera(box, "video0", "uvcvideo");
        camera(box, "video1", "uvcvideo");
        camera(box, open, null);
        fuser(box, open);
        assert.deepEqual(run(box), { answer: "yes", scanned: true }, open);
        const asked = readFileSync(box.log, "utf8").trim().split("\n");
        for (const node of ["video0", "video1", open])
            assert.ok(asked.includes(join(box.dev, node)), node);
    }
});

test("video1 is not mistaken for video10", t => {
    const box = sandbox(t);
    camera(box, "video1", null);
    const path = join(box.bin, "fuser");
    writeFileSync(path, `#!${sh}\necho "Specified filename ${box.dev}/video1 does not exist." >&2\necho "${box.dev}/video10:" >&2\nexit 1\n`);
    assert.equal(run(box).answer, "no");
});

test("without fuser, a held USB driver counts as in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    assert.equal(run(box, "/nonexistent").answer, "yes");
    module(box, "uvcvideo", 0);
    assert.equal(run(box, "/nonexistent").answer, "no");
});

test("without fuser, a camera that cannot be checked is unknown, not idle", t => {
    const other = sandbox(t);
    camera(other, "video0", null);
    assert.equal(run(other, "/nonexistent").answer, "unknown");

    const unread = sandbox(t);
    module(unread, "uvcvideo", null);
    camera(unread, "video0", "uvcvideo");
    assert.equal(run(unread, "/nonexistent").answer, "unknown");
});

test("with no arguments it looks at the real /dev and /sys", t => {
    // The fake fuser answers, so this reads /sys and opens nothing.
    const box = sandbox(t);
    const out = spawnSync(sh, ["-x", script], { env: { PATH: box.bin } });
    assert.equal(out.status, 0);
    assert.match(out.stderr.toString(), /^\+ dev=\/dev$/m);
    assert.match(out.stderr.toString(), /^\+ sys=\/sys$/m);
});

test("the real fuser sees a node held open", t => {
    const real = spawnSync("sh", ["-c", "command -v fuser"]).stdout.toString().trim();
    if (real === "")
        return t.skip("fuser is not installed");
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    writeFileSync(join(box.dev, "media0"), "");
    const media = openSync(join(box.dev, "media0"));
    assert.equal(run(box, dirname(real)).answer, "no");
    const video = openSync(join(box.dev, "video0"));
    assert.equal(run(box, dirname(real)).answer, "yes");
    closeSync(video);
    assert.equal(run(box, dirname(real)).answer, "no");
    closeSync(media);
});

test("the privacy widget runs the script and logs an answer it does not know", () => {
    const source = readFileSync(join(repo, "Widgets", "Privacy", "Privacy.qml"), "utf8");
    assert.match(source, /command: \["sh", Quickshell\.shellDir \+ "\/Services\/camera\.sh"\]/);
    assert.match(source, /answer === "unknown"\)\s*root\.cameraWarn\(/);
    assert.match(source, /answer !== "yes" && answer !== "no"\)\s*root\.cameraWarn\(/);
});

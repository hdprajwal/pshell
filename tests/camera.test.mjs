import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync, chmodSync, symlinkSync, existsSync, openSync, closeSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const script = join(repo, "Services", "camera.sh");
// By absolute path, so the test that empties PATH can still start it.
const sh = spawnSync("sh", ["-c", "command -v sh"]).stdout.toString().trim();

// The real Services/camera.sh against a made-up /dev and /sys, and a fake
// fuser that writes down that it ran. No test looks at a real camera.
function sandbox(t) {
    const root = mkdtempSync(join(tmpdir(), "pshell-camera-"));
    t.after(() => rmSync(root, { recursive: true, force: true }));
    const box = { root, dev: join(root, "dev"), sys: join(root, "sys"), bin: join(root, "bin"), log: join(root, "fuser.log") };
    for (const d of [box.dev, box.bin, join(box.sys, "module"), join(box.sys, "class", "video4linux")])
        mkdirSync(d, { recursive: true });
    fuser(box, false);
    return box;
}

function fuser(box, found) {
    const path = join(box.bin, "fuser");
    writeFileSync(path, `#!${sh}\necho "$@" >> "${box.log}"\nexit ${found ? 0 : 1}\n`);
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
    fuser(box, true);
    assert.deepEqual(run(box), { answer: "no", scanned: false });
});

test("no camera at all is not in use, and fuser is not run", t => {
    assert.deepEqual(run(sandbox(t)), { answer: "no", scanned: false });
});

test("a USB camera whose driver is held is in use when fuser finds it open", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    fuser(box, true);
    assert.deepEqual(run(box), { answer: "yes", scanned: true });
});

test("a USB camera whose driver is held for something else is not in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    assert.deepEqual(run(box), { answer: "no", scanned: true });
});

test("a count that cannot be read asks fuser", t => {
    for (const users of [null, ""]) {
        const box = sandbox(t);
        module(box, "uvcvideo", users);
        camera(box, "video0", "uvcvideo");
        fuser(box, true);
        assert.deepEqual(run(box), { answer: "yes", scanned: true }, String(users));
    }
});

test("a camera on another driver asks fuser, whatever that driver's count", t => {
    for (const driver of ["other", null]) {
        const box = sandbox(t);
        module(box, "other", 0);
        camera(box, "video0", driver);
        fuser(box, true);
        assert.deepEqual(run(box), { answer: "yes", scanned: true }, String(driver));
        fuser(box, false);
        assert.equal(run(box).answer, "no", String(driver));
    }
});

test("an idle USB camera does not hide another camera in use", t => {
    for (const [usb, other] of [["video0", "video1"], ["video1", "video0"]]) {
        const box = sandbox(t);
        module(box, "uvcvideo", 0);
        camera(box, usb, "uvcvideo");
        camera(box, other, null);
        fuser(box, true);
        assert.deepEqual(run(box), { answer: "yes", scanned: true });
    }
});

test("without fuser, a held USB driver counts as in use", t => {
    const box = sandbox(t);
    module(box, "uvcvideo", 1);
    camera(box, "video0", "uvcvideo");
    assert.equal(run(box, "/nonexistent").answer, "yes");
    module(box, "uvcvideo", 0);
    assert.equal(run(box, "/nonexistent").answer, "no");
});

test("the real fuser sees a node held open", t => {
    const real = spawnSync("sh", ["-c", "command -v fuser"]).stdout.toString().trim();
    if (real === "")
        return t.skip("fuser is not installed");
    const box = sandbox(t);
    camera(box, "video0", null);
    const fd = openSync(join(box.dev, "video0"));
    assert.equal(run(box, dirname(real)).answer, "yes");
    closeSync(fd);
    assert.equal(run(box, dirname(real)).answer, "no");
});

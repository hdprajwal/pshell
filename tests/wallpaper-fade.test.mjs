import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const runner = ["/usr/lib/qt6/bin/qmltestrunner", "/usr/lib/qt6/qmltestrunner"].find(existsSync);
const skip = runner ? false : "qmltestrunner is not installed";

// The shipped WallpaperImage and WallpaperFade, loading real pictures
// offscreen. Qt's image log is on, so the size of each
// load can be checked too.
test("wallpaper crossfade", { skip }, () => {
    const dir = mkdtempSync(join(tmpdir(), "pshell-wallpaper-fade-"));
    try {
        for (const file of ["Components/WallpaperImage.qml", "Components/WallpaperFade.qml", "Services/WallpaperDecode.js"]) {
            mkdirSync(dirname(join(dir, file)), { recursive: true });
            cpSync(join(repo, file), join(dir, file));
        }
        cpSync(join(repo, "tests/wallpaper-fade/tst_fade.qml"), join(dir, "tests/tst_fade.qml"));
        for (const [name, colour] of [["a", "red"], ["b", "lime"], ["c", "blue"], ["d", "white"], ["e", "cyan"], ["f", "magenta"]]) {
            const made = spawnSync("magick", ["-size", "400x300", `xc:${colour}`, `PNG24:${join(dir, "tests", name + ".png")}`]);
            assert.equal(made.status, 0, made.stderr.toString());
        }

        const run = spawnSync(runner, ["-input", join(dir, "tests/tst_fade.qml")], {
            encoding: "utf8",
            timeout: 60000,
            env: {
                PATH: process.env.PATH,
                HOME: dir,
                XDG_RUNTIME_DIR: dir,
                QT_QPA_PLATFORM: "offscreen",
                QT_QUICK_BACKEND: "software",
                QT_LOGGING_RULES: "qt.quick.image.debug=true"
            }
        });
        const output = `${run.stdout}${run.stderr}`;
        assert.equal(run.status, 0, output);
        assert.doesNotMatch(output, /ReferenceError|TypeError/, output);

        // Every load asked for the size it was given. One without a size
        // would mean source was set before sourceSize.
        const loads = [...output.matchAll(/adding QQuickPixmapKey\(.*?( size=(\d+), (\d+))?\)/g)].map(m => `${m[2]}x${m[3]}`);
        assert.ok(loads.length > 0, output);
        assert.deepEqual([...new Set(loads)], ["100x75"], output);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
});

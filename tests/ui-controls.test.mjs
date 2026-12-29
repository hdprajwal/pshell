import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const fixture = join(repo, "tests/ui-controls");
const runner = ["/usr/lib/qt6/bin/qmltestrunner", "/usr/lib/qt6/qmltestrunner"].find(existsSync);

// Real clicks and wheel events on the shipped Ui/ controls, and on the settings
// app's own, drawn offscreen.
// Style, Color and Quickshell.Io are stand-ins from tests/ui-controls, so
// nothing here reads a config or talks to a compositor.
const skip = runner ? false : "qmltestrunner is not installed";

for (const suite of ["dropdowns", "slider", "settings"]) {
    test(`Ui controls: ${suite}`, { skip }, () => {
        const dir = mkdtempSync(join(tmpdir(), "pshell-ui-controls-"));
        try {
            cpSync(fixture, dir, { recursive: true });
            for (const file of ["Border.qml", "BorderGeometry.js"])
                cpSync(join(repo, "Commons", file), join(dir, "qs/Commons", file));
            cpSync(join(repo, "Services/Proc.js"), join(dir, "qs/Services/Proc.js"));
            cpSync(join(repo, "Ui"), join(dir, "qs/Ui"), { recursive: true });
            for (const file of ["FocusRing.qml", "Segmented.qml", "SettingSwitch.qml", "Stepper.qml", "WidgetPicker.qml", "WidgetStrip.qml"])
                cpSync(join(repo, "Widgets/Settings", file), join(dir, file));

            const run = spawnSync(runner, ["-import", dir, "-input", join(dir, `tst_${suite}.qml`)], {
                encoding: "utf8",
                timeout: 60000,
                env: {
                    PATH: process.env.PATH,
                    HOME: dir,
                    XDG_RUNTIME_DIR: dir,
                    QT_QPA_PLATFORM: "offscreen",
                    QT_QUICK_BACKEND: "software",
                    QT_QUICK_CONTROLS_STYLE: "Basic"
                }
            });
            const output = `${run.stdout}${run.stderr}`;
            assert.equal(run.status, 0, output);
            assert.doesNotMatch(output, /ReferenceError|TypeError/, output);
        } finally {
            rmSync(dir, { recursive: true, force: true });
        }
    });
}

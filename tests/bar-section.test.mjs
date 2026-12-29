import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const runner = ["/usr/lib/qt6/bin/qmltestrunner", "/usr/lib/qt6/qmltestrunner"].find(existsSync);
const skip = runner ? false : "qmltestrunner is not installed";

function addModule(dir, uri, type) {
    writeFileSync(join(dir, "qmldir"), `module ${uri}\n${type} 1.0 ${type}.qml\n`);
}

// The shipped Section, Microphone and Ui/, drawn offscreen. The other
// built-in widgets are empty items: Section only has to be able to name them.
test("a bar section gives no space to a widget that hides itself", { skip }, () => {
    const dir = mkdtempSync(join(tmpdir(), "pshell-bar-section-"));
    try {
        for (const fixture of ["ui-controls", "keyboard-panel", "bar-section"])
            cpSync(join(repo, "tests", fixture), dir, { recursive: true });
        for (const file of ["Border.qml", "BorderGeometry.js"])
            cpSync(join(repo, "Commons", file), join(dir, "qs/Commons", file));
        cpSync(join(repo, "Ui"), join(dir, "qs/Ui"), { recursive: true });

        const section = readFileSync(join(repo, "Components/Section.qml"), "utf8");
        for (const [, name] of section.matchAll(/^import qs\.Widgets\.(\w+)/gm)) {
            const to = join(dir, "qs/Widgets", name);
            mkdirSync(to, { recursive: true });
            addModule(to, `qs.Widgets.${name}`, name);
            writeFileSync(join(to, `${name}.qml`), "import QtQuick\nItem {}\n");
        }
        cpSync(join(repo, "Widgets/Microphone/Microphone.qml"), join(dir, "qs/Widgets/Microphone/Microphone.qml"));
        mkdirSync(join(dir, "qs/Components"));
        addModule(join(dir, "qs/Components"), "qs.Components", "Section");
        writeFileSync(join(dir, "qs/Components/Section.qml"), section);

        const run = spawnSync(runner, ["-import", dir, "-input", join(dir, "tst_section.qml")], {
            encoding: "utf8",
            timeout: 60000,
            env: {
                PATH: process.env.PATH,
                HOME: dir,
                XDG_RUNTIME_DIR: dir,
                QT_QPA_PLATFORM: "offscreen",
                QT_QUICK_BACKEND: "software"
            }
        });
        const output = `${run.stdout}${run.stderr}`;
        assert.equal(run.status, 0, output);
        assert.doesNotMatch(output, /ReferenceError|TypeError|Binding loop|Unable to assign/, output);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
});

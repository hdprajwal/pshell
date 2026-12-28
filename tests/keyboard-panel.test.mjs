import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
const runner = ["/usr/lib/qt6/bin/qmltestrunner", "/usr/lib/qt6/qmltestrunner"].find(existsSync);
const skip = runner ? false : "qmltestrunner is not installed";

// The shipped KeyboardPanel in a plain offscreen window. Its layer-shell
// lines are dropped: an attached type cannot be stood in for from QML.
test("KeyboardPanel builds its content on first open", { skip }, () => {
    const dir = mkdtempSync(join(tmpdir(), "pshell-keyboard-panel-"));
    try {
        cpSync(join(repo, "tests/ui-controls"), dir, { recursive: true });
        cpSync(join(repo, "tests/keyboard-panel"), dir, { recursive: true });
        for (const file of ["Border.qml", "BorderGeometry.js"])
            cpSync(join(repo, "Commons", file), join(dir, "qs/Commons", file));
        cpSync(join(repo, "Services/PopoutKey.js"), join(dir, "qs/Services/PopoutKey.js"));
        cpSync(join(repo, "Ui"), join(dir, "qs/Ui"), { recursive: true });

        const panel = join(dir, "qs/Ui/KeyboardPanel.qml");
        const source = readFileSync(panel, "utf8");
        const plain = source.replace(/^import Quickshell\.Wayland\n/m, "").replace(/^ *WlrLayershell\..*\n(?: +[?:] .*\n)*/gm, "").replace(/ExclusionMode\.(\w)/g, (_, c) => "ExclusionMode." + c.toLowerCase());
        assert.notEqual(plain, source);
        writeFileSync(panel, plain);

        const run = spawnSync(runner, ["-import", dir, "-input", join(dir, "tst_panel.qml")], {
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
        assert.doesNotMatch(output, /ReferenceError|TypeError|Binding loop|Unable to assign/, output);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
});

function qmlFiles(dir, out = []) {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
        const p = join(dir, entry.name);
        if (entry.isDirectory())
            qmlFiles(p, out);
        else if (entry.name.endsWith(".qml"))
            out.push(p);
    }
    return out;
}

// Comments and strings blanked, so braces and names in them do not count.
function code(source) {
    return source.replace(/\/\/.*|\/\*[\s\S]*?\*\/|"(?:\\.|[^"\\\n])*"/g, m => m.replace(/[^\n]/g, " "));
}

// Where the block opened by the match of `re` starts and ends.
function block(source, re) {
    const m = re.exec(source);
    if (!m)
        return null;
    let i = m.index + m[0].length;
    for (let depth = 1; i < source.length && depth > 0; i++)
        depth += source[i] === "{" ? 1 : source[i] === "}" ? -1 : 0;
    return { start: m.index, end: i, text: source.slice(m.index, i) };
}

// The Wi-Fi password prompt declares its children directly: it lives in the
// network list, which is itself lazy content, so there is nothing to save.
const direct = ["Widgets/Network/PasswordPrompt.qml"];

const panels = qmlFiles(join(repo, "Widgets"))
    .map(file => ({ name: relative(repo, file), source: code(readFileSync(file, "utf8")) }))
    .filter(f => /\bKeyboardPanel\s*\{/.test(f.source) && !direct.includes(f.name));

test("the built-in panels use lazy content", () => {
    assert.ok(panels.length >= 13, `found ${panels.length}`);
    for (const { name, source } of panels) {
        const panel = block(source, /\bKeyboardPanel\s*\{/);
        assert.match(panel.text, /^\s*content:\s*\w+\s*\{/m, name);
    }
});

// An id inside a component cannot be seen from outside it. QML only says so
// when the line runs, as a ReferenceError, which may be on the first close.
test("nothing outside a lazy panel uses an id from inside it", () => {
    for (const { name, source } of panels) {
        const inner = block(source, /^\s*content:\s*\w+\s*\{/m);
        const outside = source.slice(0, inner.start) + source.slice(inner.end);
        for (const [, id] of inner.text.matchAll(/^\s*id:\s*(\w+)/gm)) {
            // `x.id` is a property of something else, and `id:` is a key.
            const bare = new RegExp(`(?<![\\w.])${id}\\b(?!\\s*:)`);
            for (const line of outside.split("\n"))
                assert.doesNotMatch(line, bare, `${name}: ${id} is inside the lazy content`);
        }
    }
});

// A singleton is built the first time something reads it. One that only lazy
// content reads has no IPC target until the panel is opened.
test("a service with an IPC target is not left to the lazy content to build", () => {
    const services = qmlFiles(join(repo, "Services"))
        .filter(file => /\bIpcHandler\s*\{/.test(code(readFileSync(file, "utf8"))))
        .map(file => basename(file, ".qml"));
    assert.ok(services.includes("Brightness"));
    // Handlers and functions only run later, so a mention in one does not count.
    const atStartup = source => {
        for (let b; (b = block(source, /^\s*(?:function\s+\w+\s*\(.*|on[A-Z]\w*:.*)\{$/m));)
            source = source.slice(0, b.start) + source.slice(b.end);
        return source.replace(/^\s*on[A-Z]\w*:.*$/gm, "");
    };
    const reads = (source, name) => new RegExp(`(?<![\\w.])${name}\\b(?!\\s*[:{])`).test(source);
    const shell = atStartup(code(readFileSync(join(repo, "shell.qml"), "utf8")));
    for (const { name, source } of panels) {
        const inner = block(source, /^\s*content:\s*\w+\s*\{/m);
        const outside = atStartup(source.slice(0, inner.start) + source.slice(inner.end));
        for (const service of services.filter(s => reads(inner.text, s)))
            assert.ok(reads(shell, service) || reads(outside, service), `${name}: only the lazy content reads ${service}`);
    }
});

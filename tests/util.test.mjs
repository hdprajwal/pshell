import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");
// Util.qml is a QML file, so the one function is lifted out of it.
const source = readFileSync(join(repo, "Commons/Util.qml"), "utf8").match(/function stackWords\(text\) \{[\s\S]*?\n    \}/)[0];
const stackWords = new Function(`${source}; return stackWords;`)();

test("a time for a side bar has each part on its own line", () => {
    assert.equal(stackWords("Mon 28 Dec  21:47"), "Mon\n28\nDec\n21\n47");
    assert.equal(stackWords("28 - 21:47"), "28\n21\n47");
    assert.equal(stackWords("2026-12-28, 9.05 PM"), "2026\n12\n28\n9\n05\nPM");
    assert.equal(stackWords(""), "");
    assert.equal(stackWords(undefined), "");
});

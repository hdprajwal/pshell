import test from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync, execFileSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, existsSync, copyFileSync, chmodSync, symlinkSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..");

// The real install.sh and bin/pshell, on a real git clone in a fake home.
//
// Only qs and go are fakes. The fake shell is a `sleep` whose pid is in a
// file, so a restart can stop it, read its environment and start another. It
// does not start when shell.qml has the word "broken" in it, and still exits
// 0, as the real one does.
function sandbox(t) {
    const root = mkdtempSync(join(tmpdir(), "pshell-update-"));
    const stub = join(root, "stub");
    const home = join(root, "home");
    const runtime = join(root, "runtime");
    const upstream = join(root, "upstream");
    const checkout = join(home, ".config", "quickshell", "pshell");
    const pidFile = join(root, "pid");
    for (const d of [stub, home, runtime, join(upstream, "bin")])
        mkdirSync(d, { recursive: true });

    writeFileSync(join(stub, "qs"), `#!/bin/sh
pid=$(cat "${pidFile}" 2>/dev/null) && kill -0 "$pid" 2>/dev/null || pid=
case "$*" in
list*) [ -z "$pid" ] || printf 'Instance x:\\n  Process ID: %s\\n' "$pid" ;;
kill*) [ -e "${root}/stuck" ] || { kill "$pid"; rm "${pidFile}"; } ;;
*isLocked)
    [ -n "$pid" ] || { echo "No running instances"; exit 255; }
    if grep -q unready "$2/shell.qml"; then echo "Not ready to accept queries yet."; exit 0; fi
    if [ -e "${root}/locked" ]; then echo true; else echo false; fi ;;
*--daemonize)
    if grep -q broken "$2/shell.qml"; then echo "Failed to load configuration"; exit 0; fi
    env > "${root}/started.env"
    sleep 300 >/dev/null 2>&1 &
    echo $! > "${pidFile}" ;;
esac
`);
    // The "binary" is the source, so it changes only when the source does.
    writeFileSync(join(stub, "go"), `#!/bin/sh
if [ "$1" = env ]; then echo go1.27.1; exit 0; fi
[ ! -e "${root}/go-fails" ] || exit 1
cp cmd/pshell-agents/main.go "$4"
`);
    for (const f of ["qs", "go"])
        chmodSync(join(stub, f), 0o755);

    const env = {
        PATH: `${stub}:/usr/bin:/bin`,
        HOME: home,
        XDG_RUNTIME_DIR: runtime,
        WAYLAND_DISPLAY: "wayland-0",
        GIT_CONFIG_NOSYSTEM: "1",
        FROM_TERMINAL: "yes",
    };
    const git = (dir, ...args) => execFileSync("git",
        ["-C", dir, "-c", "user.name=t", "-c", "user.email=t@example.com", ...args],
        { encoding: "utf8", env, stdio: ["ignore", "pipe", "pipe"] }).trim();

    const box = { root, home, runtime, upstream, checkout, pidFile, env, git };

    box.commit = (message, files) => {
        for (const [name, content] of Object.entries(files)) {
            mkdirSync(dirname(join(upstream, name)), { recursive: true });
            writeFileSync(join(upstream, name), content);
        }
        git(upstream, "add", "-A");
        git(upstream, "commit", "-q", "-m", message);
    };

    git(upstream, "init", "-q", "-b", "main");
    for (const f of ["install.sh", "bin/pshell"]) {
        copyFileSync(join(repo, f), join(upstream, f));
        chmodSync(join(upstream, f), 0o755);
    }
    box.commit("First", {
        "shell.qml": "// one\n",
        "Widget.qml": lines(),
        "Other.qml": "other\n",
        "cmd/pshell-agents/main.go": "// helper one\n",
        ".gitignore": "config.json\nnotes\n",
    });
    git(root, "clone", "-q", upstream, checkout);
    mkdirSync(join(home, ".local", "bin"), { recursive: true });
    symlinkSync(join(checkout, "bin", "pshell"), join(home, ".local", "bin", "pshell"));
    writeFileSync(join(home, ".local", "bin", "pshell-agents"), "// helper one\n");
    mkdirSync(join(home, ".config", "pshell"));
    writeFileSync(join(home, ".config", "pshell", "config.json"), "{\"mine\": true}\n");

    t.after(() => {
        const pid = running(box);
        if (pid)
            process.kill(pid);
        rmSync(root, { recursive: true, force: true });
    });
    return box;
}

// Thirty lines, so edits at each end merge and edits to one line do not.
function lines(changes = {}) {
    return Array.from({ length: 30 }, (_, i) => (changes[i + 1] ?? `line ${i + 1}`) + "\n").join("");
}

// The shell that is running before the update, started by "Hyprland".
function startShell(box) {
    const child = spawn("sleep", ["300"], {
        detached: true,
        stdio: "ignore",
        env: { PATH: box.env.PATH, HOME: box.home, FROM_HYPRLAND: "a b\nc", MALLOC_CONF: "old", __QUICKSHELL_CRASH_INFO_FD: "9" },
    });
    writeFileSync(box.pidFile, `${child.pid}\n`);
    return child.pid;
}

function running(box) {
    if (!existsSync(box.pidFile))
        return 0;
    const pid = Number(readFileSync(box.pidFile, "utf8"));
    try {
        process.kill(pid, 0);
        return pid;
    } catch {
        return 0;
    }
}

function pshell(box, args, env = {}) {
    return spawnSync(join(box.home, ".local", "bin", "pshell"), args,
        { encoding: "utf8", env: { ...box.env, ...env } });
}

// install.sh piped into sh, as with curl.
function piped(box, args, cwd = box.root) {
    return spawnSync("sh", ["-s", "--", ...args],
        { encoding: "utf8", env: box.env, cwd, input: readFileSync(join(repo, "install.sh")) });
}

const head = box => box.git(box.checkout, "rev-parse", "HEAD");
const latest = box => box.git(box.upstream, "rev-parse", "HEAD");
const read = (box, name) => readFileSync(join(box.checkout, name), "utf8");
const helper = box => readFileSync(join(box.home, ".local", "bin", "pshell-agents"), "utf8");

// Nothing an update refuses to do may leave a trace.
function assertUntouched(box, before, pid) {
    assert.equal(head(box), before.head);
    assert.equal(box.git(box.checkout, "status", "--porcelain"), before.status);
    assert.equal(box.git(box.checkout, "diff", "HEAD"), before.diff);
    assert.equal(running(box), pid);
}

function snapshot(box) {
    return {
        head: head(box),
        status: box.git(box.checkout, "status", "--porcelain"),
        diff: box.git(box.checkout, "diff", "HEAD"),
    };
}

test("self-update pulls, rebuilds the helper, restarts and says so", t => {
    const box = sandbox(t);
    const pid = startShell(box);
    box.commit("Second", { "shell.qml": "// two\n", "cmd/pshell-agents/main.go": "// helper two\n" });

    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), latest(box));
    assert.equal(helper(box), "// helper two\n");
    assert.ok(running(box) && running(box) !== pid);
    assert.match(r.stdout, /new commits \(1\):\n\s+\w+ Second/);
    assert.match(r.stdout, /built .*pshell-agents/);
    assert.match(r.stdout, /restarted/);
    assert.equal(readFileSync(join(box.home, ".config", "pshell", "config.json"), "utf8"), "{\"mine\": true}\n");
});

test("the new shell gets the old one's environment, not the terminal's", t => {
    const box = sandbox(t);
    startShell(box);
    const r = pshell(box, ["restart"]);
    assert.equal(r.status, 0, r.stderr);

    const env = readFileSync(join(box.root, "started.env"), "utf8");
    assert.match(env, /^FROM_HYPRLAND=a b\nc$/m);
    assert.doesNotMatch(env, /FROM_TERMINAL/);
    assert.doesNotMatch(env, /__QUICKSHELL/);
    // The old default must not stand in for a new one.
    assert.match(env, /^MALLOC_CONF=narenas/m);
    assert.ok(!existsSync(join(box.runtime, "pshell-restart.env")));
});

test("restart keeps a MALLOC_CONF set by the caller, even an empty one", t => {
    const box = sandbox(t);
    startShell(box);
    const r = pshell(box, ["restart"], { MALLOC_CONF: "" });
    assert.equal(r.status, 0, r.stderr);
    assert.match(readFileSync(join(box.root, "started.env"), "utf8"), /^MALLOC_CONF=$/m);
});

test("restart with no shell running says how to start one", t => {
    const box = sandbox(t);
    const r = pshell(box, ["restart"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /not running.*pshell run/);
});

test("restart leaves a locked shell alone", t => {
    const box = sandbox(t);
    const pid = startShell(box);
    writeFileSync(join(box.root, "locked"), "");
    const r = pshell(box, ["restart"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /locked/);
    assert.equal(running(box), pid);
});

test("a failed restart can be tried again", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.checkout, "shell.qml"), "broken\n");
    let r = pshell(box, ["restart"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /Failed to load configuration/);
    assert.match(r.stderr, /did not start/);

    writeFileSync(join(box.checkout, "shell.qml"), "// fixed\n");
    r = pshell(box, ["restart"]);
    assert.equal(r.status, 0, r.stderr);
    assert.match(readFileSync(join(box.root, "started.env"), "utf8"), /FROM_HYPRLAND/);
});

test("local edits are kept, also in a file the update changes", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.checkout, "Widget.qml"), lines({ 29: "mine" }));
    writeFileSync(join(box.checkout, "Other.qml"), "mine too\n");
    writeFileSync(join(box.checkout, "untracked.txt"), "note\n");
    // Staged in one version, with another in the working tree.
    writeFileSync(join(box.checkout, ".gitignore"), "staged\n");
    box.git(box.checkout, "add", ".gitignore");
    writeFileSync(join(box.checkout, ".gitignore"), "config.json\nnotes\n");
    box.commit("Second", { "Widget.qml": lines({ 2: "theirs" }) });

    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), latest(box));
    assert.equal(read(box, "Widget.qml"), lines({ 2: "theirs", 29: "mine" }));
    assert.equal(read(box, "Other.qml"), "mine too\n");
    assert.equal(read(box, "untracked.txt"), "note\n");
    assert.equal(box.git(box.checkout, "show", ":.gitignore"), "staged");
    assert.equal(read(box, ".gitignore"), "config.json\nnotes\n");
    assert.equal(box.git(box.checkout, "stash", "list"), "");
    assert.match(r.stdout, /kept your local edits/);
});

test("edits that conflict with the update stop it before anything changes", t => {
    const box = sandbox(t);
    const pid = startShell(box);
    writeFileSync(join(box.checkout, "Widget.qml"), lines({ 2: "mine" }));
    box.commit("Second", { "Widget.qml": lines({ 2: "theirs" }) });
    const before = snapshot(box);

    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /nothing changed.*same lines in:\n\s+Widget\.qml/);
    assertUntouched(box, before, pid);
});

test("a new file that would replace an untracked or ignored one stops it", t => {
    for (const name of ["untracked.txt", "notes"]) {
        const box = sandbox(t);
        const pid = startShell(box);
        writeFileSync(join(box.checkout, name), "mine\n");
        writeFileSync(join(box.checkout, "Other.qml"), "edited\n");
        box.git(box.checkout, "add", "Other.qml");
        writeFileSync(join(box.upstream, name), "theirs\n");
        box.git(box.upstream, "add", "-f", name);
        box.commit("Second", {});
        const before = snapshot(box);

        const r = pshell(box, ["self-update"]);
        assert.equal(r.status, 1);
        assert.ok(r.stderr.includes(name), r.stderr);
        assert.match(r.stderr, /nothing changed/);
        assert.equal(read(box, name), "mine\n");
        assertUntouched(box, before, pid);
    }
});

test("a staged version that no longer applies is kept in the stash", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.checkout, "Widget.qml"), lines({ 2: "staged" }));
    box.git(box.checkout, "add", "Widget.qml");
    writeFileSync(join(box.checkout, "Widget.qml"), lines({ 29: "mine" }));
    box.commit("Second", { "Widget.qml": lines({ 2: "theirs" }) });

    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(read(box, "Widget.qml"), lines({ 2: "theirs", 29: "mine" }));
    assert.match(r.stderr, /no longer staged/);
    assert.equal(box.git(box.checkout, "show", "stash@{0}^2:Widget.qml") + "\n", lines({ 2: "staged" }));
});

test("edits git would not save stop the update", t => {
    const cases = [
        [box => {
            box.git(box.checkout, "update-index", "--assume-unchanged", "Other.qml");
            writeFileSync(join(box.checkout, "Other.qml"), "hidden\n");
        }, "Other.qml", "hidden\n", /assume-unchanged.*\n\s+Other\.qml/],
        [box => {
            rmSync(join(box.checkout, "Other.qml"));
            mkdirSync(join(box.checkout, "Other.qml"));
            writeFileSync(join(box.checkout, "Other.qml", "inner"), "mine\n");
        }, "Other.qml/inner", "mine\n", /Other\.qml is now a directory/],
        [box => {
            rmSync(join(box.checkout, "cmd"), { recursive: true });
            writeFileSync(join(box.checkout, "cmd"), "mine\n");
        }, "cmd", "mine\n", /cmd is no longer a directory/],
    ];
    for (const [arrange, file, content, message] of cases) {
        const box = sandbox(t);
        const pid = startShell(box);
        writeFileSync(join(box.checkout, "Widget.qml"), lines({ 29: "mine" }));
        arrange(box);
        box.commit("Second", { "shell.qml": "// two\n" });
        const before = snapshot(box);

        const r = pshell(box, ["self-update"]);
        assert.equal(r.status, 1, r.stdout);
        assert.match(r.stderr, message);
        assert.equal(read(box, file), content);
        assertUntouched(box, before, pid);
    }
});

test("a new version that runs but never answers is undone too", t => {
    const box = sandbox(t);
    startShell(box);
    box.commit("Second", { "shell.qml": "unready\n" });
    const before = snapshot(box);
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /the update was undone/);
    assertUntouched(box, before, running(box));
    assert.ok(running(box));
});

test("a very large environment still starts one shell", t => {
    const box = sandbox(t);
    writeFileSync(join(box.runtime, "pshell-restart.env"),
        Object.entries({ PATH: box.env.PATH, HOME: box.home }).map(([k, v]) => `${k}=${v}\0`).join("")
        + Array.from({ length: 4000 }, (_, i) => `V${i}=${"x".repeat(50)}\0`).join(""));
    const r = pshell(box, ["restart"]);
    assert.equal(r.status, 0, r.stderr);
    const env = readFileSync(join(box.root, "started.env"), "utf8");
    assert.match(env, /^V0=/m);
    assert.match(env, /^V3999=/m);
});

test("another branch, local commits, no remote and a locked screen each stop it", t => {
    const cases = [
        [box => box.git(box.checkout, "switch", "-q", "-c", "topic"), /on topic, not main/],
        [box => box.git(box.checkout, "switch", "-q", "--detach"), /on no branch, not main/],
        [box => box.git(box.checkout, "commit", "-q", "--allow-empty", "-m", "Mine"), /commits that are not on the remote/],
        [box => box.git(box.checkout, "branch", "--unset-upstream"), /does not follow a remote/],
        [box => box.git(box.checkout, "remote", "set-url", "origin", "/nowhere"), /could not fetch/],
        [box => writeFileSync(join(box.root, "locked"), ""), /screen is locked/],
    ];
    for (const [arrange, message] of cases) {
        const box = sandbox(t);
        const pid = startShell(box);
        box.commit("Second", { "shell.qml": "// two\n" });
        arrange(box);
        const before = snapshot(box);

        const r = pshell(box, ["self-update"]);
        assert.equal(r.status, 1, r.stdout);
        assert.match(r.stderr, message);
        assert.match(r.stderr, /nothing changed/);
        assertUntouched(box, before, pid);
    }
});

test("with nothing new it does not restart", t => {
    const box = sandbox(t);
    const pid = startShell(box);
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.match(r.stdout, /already up to date/);
    assert.match(r.stdout, /no change to .*pshell-agents/);
    assert.equal(running(box), pid);
});

test("with no shell running from the checkout it updates and says none was restarted", t => {
    const box = sandbox(t);
    box.commit("Second", { "shell.qml": "// two\n" });
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), latest(box));
    assert.match(r.stdout, /no shell is running from .*none was restarted/);
    assert.equal(running(box), 0);
});

test("a helper that was never built is built, without an error about the missing one", t => {
    const box = sandbox(t);
    rmSync(join(box.home, ".local", "bin", "pshell-agents"));
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0);
    assert.equal(r.stderr, "");
    assert.equal(helper(box), "// helper one\n");
});

test("a helper that does not build keeps the old one and does not stop the update", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.root, "go-fails"), "");
    box.commit("Second", { "cmd/pshell-agents/main.go": "// helper two\n" });
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.match(r.stderr, /could not build pshell-agents; keeping the one you have/);
    assert.equal(helper(box), "// helper one\n");
    assert.match(r.stdout, /restarted/);
});

test("a new version that does not start is undone, with the local edits back", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.checkout, "Widget.qml"), lines({ 29: "mine" }));
    writeFileSync(join(box.checkout, "Other.qml"), "staged\n");
    box.git(box.checkout, "add", "Other.qml");
    box.commit("Second", {
        "shell.qml": "broken\n",
        "Widget.qml": lines({ 2: "theirs" }),
        "cmd/pshell-agents/main.go": "// helper two\n",
    });
    const before = snapshot(box);

    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /the update was undone/);
    assert.ok(running(box));
    assertUntouched(box, before, running(box));
    assert.equal(helper(box), "// helper one\n");
});

test("a shell that will not stop is left running, on the new checkout", t => {
    const box = sandbox(t);
    const pid = startShell(box);
    writeFileSync(join(box.root, "stuck"), "");
    box.commit("Second", { "shell.qml": "// two\n" });
    const r = pshell(box, ["self-update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /updated, but the shell was not restarted/);
    assert.equal(running(box), pid);
    assert.equal(head(box), latest(box));
});

// An install from before self-update: its own scripts know neither command.
function makeOld(box) {
    const now = {};
    for (const f of ["install.sh", "bin/pshell"])
        now[f] = readFileSync(join(box.upstream, f), "utf8");
    box.commit("Old scripts", {
        "install.sh": "#!/bin/sh\nexit 9\n",
        "bin/pshell": now["bin/pshell"].replace(/^restart\)$/m, "was-restart)").replace(/^self-update\)$/m, "was-self-update)"),
    });
    box.git(box.checkout, "pull", "-q", "--ff-only");
    return now;
}

test("an older install is updated by piping install.sh --update", t => {
    const box = sandbox(t);
    const now = makeOld(box);
    const pid = startShell(box);
    assert.equal(pshell(box, ["self-update"]).status, 1);
    box.commit("New scripts", now);

    const r = piped(box, ["--update"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), latest(box));
    assert.ok(running(box) && running(box) !== pid);
    assert.equal(pshell(box, ["self-update"]).status, 0);
});

test("an older install goes back to its own version when the new one does not start", t => {
    const box = sandbox(t);
    const now = makeOld(box);
    startShell(box);
    box.commit("New scripts", { ...now, "shell.qml": "broken\n" });
    const before = snapshot(box);

    const r = piped(box, ["--update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /the update was undone/);
    assert.ok(running(box));
    assertUntouched(box, before, running(box));
});

test("piped, it updates the install the pshell command links to, not the directory it is run in", t => {
    const box = sandbox(t);
    const elsewhere = join(box.root, "elsewhere");
    const dev = join(box.root, "dev");
    box.git(box.root, "clone", "-q", box.upstream, dev);
    box.git(box.root, "clone", "-q", box.upstream, elsewhere);
    const link = join(box.home, ".local", "bin", "pshell");
    rmSync(link);
    symlinkSync(join(elsewhere, "bin", "pshell"), link);
    const old = head(box);
    box.commit("Second", { "shell.qml": "// two\n" });

    const r = piped(box, ["--update"], dev);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(box.git(elsewhere, "rev-parse", "HEAD"), latest(box));
    assert.equal(box.git(dev, "rev-parse", "HEAD"), old);
    assert.equal(head(box), old);
});

test("installing over an existing install updates it and keeps config.json", t => {
    const box = sandbox(t);
    startShell(box);
    writeFileSync(join(box.checkout, "Other.qml"), "mine\n");
    box.commit("Second", { "shell.qml": "// two\n" });

    const r = piped(box, ["--skip-packages"]);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), latest(box));
    assert.equal(read(box, "Other.qml"), "mine\n");
    assert.equal(readFileSync(join(box.home, ".config", "pshell", "config.json"), "utf8"), "{\"mine\": true}\n");
    assert.match(r.stdout, /restarted/);
    assert.match(r.stdout, /pshell is running/);
    assert.equal(r.stdout.match(/Building the AI usage helper/g).length, 1);
});

test("running a checkout's own install.sh does not pull", t => {
    const box = sandbox(t);
    const old = head(box);
    box.commit("Second", { "shell.qml": "// two\n" });
    const r = spawnSync(join(box.checkout, "install.sh"), ["--skip-packages"], { encoding: "utf8", env: box.env });
    assert.equal(r.status, 0, r.stderr);
    assert.equal(head(box), old);
});

test("--update with no install says so and clones nothing", t => {
    const box = sandbox(t);
    rmSync(join(box.home, ".local"), { recursive: true });
    rmSync(box.checkout, { recursive: true });
    const r = piped(box, ["--update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /there is no pshell in/);
    assert.ok(!existsSync(box.checkout));
});

test("half a downloaded install.sh does nothing", t => {
    const box = sandbox(t);
    const whole = readFileSync(join(repo, "install.sh"), "utf8");
    const r = spawnSync("sh", ["-s", "--", "--update"],
        { encoding: "utf8", env: box.env, input: whole.slice(0, whole.lastIndexOf("\nmain\n") + 1) });
    assert.equal(r.status, 0, r.stderr);
    assert.equal(r.stdout, "");
});

test("pshell update points at both commands it could mean", t => {
    const box = sandbox(t);
    const r = pshell(box, ["update"]);
    assert.equal(r.status, 1);
    assert.match(r.stderr, /pshell self-update/);
    assert.match(r.stderr, /pshell updates/);
});

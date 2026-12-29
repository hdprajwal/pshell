.pragma library

// What the Bar page knows about each widget: a name, a Material symbol, and
// the settings worth a control. wiki/widgets.md has them all; a setting left
// out here is kept as it is in config.json.
//
// `value` is what the widget itself uses when the key is missing. A `text`
// with `hint` instead of `value` has no single default to name.
var FORMAT = "ddd dd MMM  HH:mm";
var METRICS = ["cpu", "ram", "temp", "disk", "net"];

function toggle(key, label, value) {
    return { kind: "switch", key: key, label: label, value: value };
}

function number(key, label, value, from, to) {
    return { kind: "number", key: key, label: label, value: value, from: from, to: to };
}

// A size the widget gives to Style.space() when it is not set, so its default
// grows with the font.
function scaled(key, label, value, from, to) {
    return { kind: "number", key: key, label: label, value: value, from: from, to: to, scaled: true };
}

function text(key, label, value, hint) {
    return { kind: "text", key: key, label: label, value: value, hint: hint || value };
}

function choice(key, label, value, options) {
    return { kind: "choice", key: key, label: label, value: value, options: options };
}

function metric(item, label) {
    return { kind: "member", key: "metrics", label: label, value: ["cpu", "ram", "temp"], item: item };
}

var BUILTINS = {
    workspaces: { name: "Workspaces", icon: "grid_view" },
    activeWindow: { name: "Active window", icon: "web_asset", options: [
        number("maxWidth", "Longest title, pixels", 400, 50, 2000),
        toggle("showIcon", "App icon", true),
        toggle("showAppName", "App name", true)
    ] },
    clock: { name: "Clock", icon: "schedule", options: [
        text("format", "Format", FORMAT)
    ] },
    calendar: { name: "Calendar", icon: "calendar_month", options: [
        text("format", "Format", FORMAT),
        text("timeFormat", "Time in the panel", "HH:mm"),
        text("dateFormat", "Date in the panel", "dddd, d MMMM yyyy"),
        choice("firstDayOfWeek", "Week starts on", "", [
            { value: "", label: "Auto" },
            { value: "monday", label: "Monday" },
            { value: "sunday", label: "Sunday" }
        ])
    ] },
    capsLock: { name: "Caps lock", icon: "keyboard_capslock" },
    privacy: { name: "Privacy", icon: "shield", options: [
        toggle("showCamera", "Watch the camera", true),
        number("interval", "Camera check, seconds", 2, 1, 60)
    ] },
    idleInhibitor: { name: "Keep awake", icon: "coffee" },
    nightlight: { name: "Nightlight", icon: "nightlight" },
    updates: { name: "Updates", icon: "update" },
    aiUsage: { name: "AI usage", icon: "smart_toy", options: [
        choice("barSource", "Show", "max", [
            { value: "max", label: "Tightest limit" },
            { value: "all", label: "All" }
        ]),
        toggle("hideWhenIdle", "Hide until something is used", false),
        number("warnThreshold", "Red from, percent", 85, 1, 100),
        number("refreshIntervalSec", "Refresh, seconds", 900, 60, 86400),
        scaled("width", "Panel width", 360, 200, 1000)
    ] },
    weather: { name: "Weather", icon: "partly_cloudy_day", options: [
        toggle("showLabel", "Show the condition", false),
        scaled("panelWidth", "Panel width", 300, 200, 1000)
    ] },
    tailscale: { name: "Tailscale", icon: "hub", options: [
        toggle("showName", "Show this machine", false),
        number("interval", "Check every, seconds", 10, 1, 3600),
        number("maxNodes", "Machines listed", 8, 1, 100)
    ] },
    microphone: { name: "Microphone", icon: "mic", options: [
        toggle("showVolume", "Show the level", false),
        text("onRightClick", "Right click runs", "", "a command")
    ] },
    tray: { name: "Tray", icon: "apps", options: [
        number("spacing", "Between icons", 6, 0, 50),
        text("hide", "Hidden items", "", "ids, comma separated")
    ] },
    battery: { name: "Battery", icon: "battery_full", options: [
        toggle("showPercent", "Show the percentage", true),
        number("lowThreshold", "Low at, percent", 20, 1, 100),
        number("panelWidth", "Panel width", 360, 200, 1000)
    ] },
    controlCenter: { name: "Control centre", icon: "tune", options: [
        text("name", "Name", "", "your user name"),
        text("avatar", "Picture", "", "path to an image"),
        text("audioSettings", "Audio settings runs", "", "a command"),
        scaled("width", "Panel width", 380, 200, 1000)
    ] },
    systemMonitor: { name: "System monitor", icon: "monitoring", options: [
        metric("cpu", "CPU"),
        metric("ram", "Memory"),
        metric("temp", "Temperature"),
        metric("disk", "Disk"),
        metric("net", "Network speed"),
        text("diskPath", "Disk to measure", "/"),
        scaled("panelWidth", "Panel width", 300, 200, 1000)
    ] },
    network: { name: "Network", icon: "wifi", options: [
        toggle("showName", "Show the Wi-Fi name", false),
        number("maxNetworks", "Networks listed", 8, 1, 100)
    ] },
    bluetooth: { name: "Bluetooth", icon: "bluetooth", options: [
        toggle("showCount", "Show how many are connected", false),
        number("maxDevices", "Devices listed", 8, 1, 100)
    ] },
    notifications: { name: "Notifications", icon: "notifications", options: [
        number("panelWidth", "Panel width", 400, 200, 1000)
    ] },
    power: { name: "Power", icon: "power_settings_new", options: [
        scaled("panelWidth", "Panel width", 220, 150, 1000)
    ] },
    keybinds: { name: "Keybinds", icon: "keyboard_command_key", options: [
        scaled("panelWidth", "Panel width", 520, 200, 2000),
        scaled("listHeight", "List height", 420, 100, 2000)
    ] },
    settings: { name: "Settings", icon: "settings" }
};

var SCRIPT = { name: "Script", icon: "terminal", options: [
    text("exec", "Command", "", "date +%H:%M"),
    number("interval", "Every, seconds", 0, 0, 86400),
    text("onClick", "Click runs", "", "a command")
] };

function types() {
    return Object.keys(BUILTINS);
}

function has(map, key) {
    return Object.prototype.hasOwnProperty.call(map || {}, key);
}

function diskName(widget) {
    var manifest = widget.manifest || {};
    return String((manifest.barWidget || {}).displayName || manifest.name || widget.id);
}

// What an entry is, decided the way Components/Section.qml does: a built-in
// type, then a widget on disk, then a script. `disk` is WidgetRegistry's map.
function kindOf(entry, disk) {
    var e = entry || {};
    if (has(BUILTINS, e.type))
        return e.type;
    if (has(disk, e.id))
        return "id:" + e.id;
    return e.exec !== undefined ? "script" : "?" + (e.id || e.type || "");
}

function describe(entry, disk) {
    var kind = kindOf(entry, disk);
    if (has(BUILTINS, kind))
        return { name: BUILTINS[kind].name, icon: BUILTINS[kind].icon };
    if (kind === "script")
        return { name: SCRIPT.name, icon: SCRIPT.icon };
    if (kind.charAt(0) === "?")
        return { name: kind.substring(1) || "Unknown", icon: "extension" };
    return { name: diskName(disk[entry.id]), icon: "extension" };
}

function options(kind) {
    if (kind === "script")
        return SCRIPT.options;
    return has(BUILTINS, kind) ? BUILTINS[kind].options || [] : [];
}

// Everything that can be added, by name, with a script at the end. `entries`
// is what is on the bar already, in any section.
function addable(entries, disk) {
    var used = {};
    entries.forEach(function (e) {
        used[kindOf(e, disk)] = true;
    });
    var out = [];
    var kind;
    for (kind in BUILTINS) {
        if (!used[kind])
            out.push({ name: BUILTINS[kind].name, icon: BUILTINS[kind].icon, entry: { type: kind } });
    }
    for (var id in disk) {
        if (!used["id:" + id] || disk[id].allowMultiple)
            out.push({ name: diskName(disk[id]), icon: "extension", entry: { id: id } });
    }
    out.sort(function (a, b) {
        return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1;
    });
    out.push({ name: SCRIPT.name, icon: SCRIPT.icon, entry: { exec: "", interval: 60 } });
    return out;
}

// --------------------------------------------------------------- values

function valueOf(entry, option) {
    var v = entry ? entry[option.key] : undefined;
    if (v === undefined || v === null || v === "")
        return option.value;
    if (option.kind === "number")
        return isFinite(Number(v)) ? Number(v) : option.value;
    if (option.kind === "switch")
        return typeof v === "boolean" ? v : option.value;
    if (option.kind === "member")
        return members(v, option);
    return String(v);
}

// `metrics` may be a list or a comma-separated string, and falls back to the
// default when it names nothing known, as Services/SystemMonitor.js has it.
function members(value, option) {
    var names = (Array.isArray(value) ? value : String(value).split(",")).map(function (n) {
        return String(n).trim().toLowerCase();
    });
    var picked = METRICS.filter(function (m) {
        return names.indexOf(m) >= 0;
    });
    return picked.length > 0 ? picked : option.value;
}

// What goes in the file for a value from the page. Empty is the default, so the
// key goes, except for a script's command: an entry without one is not a script.
function saved(option, value) {
    return value === "" && option.key !== "exec" ? undefined : value;
}

// A choice's options, with one for a value set by hand that is not among them.
function choices(option, current) {
    if (option.options.some(function (o) { return o.value === current; }))
        return option.options;
    return option.options.concat([{ value: current, label: current }]);
}

// The list with the option's item switched. The last one stays: an empty list
// means the default, so switching it off would switch three on.
function toggled(entry, option) {
    var now = valueOf(entry, option);
    var next = METRICS.filter(function (m) {
        return (now.indexOf(m) >= 0) !== (m === option.item);
    });
    return next.length > 0 ? next : now;
}

.pragma library

// Every page of the settings app and every setting its search finds. The
// sidebar, SettingsApp's list of valid tab ids and the search box all read
// from here, so a new page or setting is added once.
//
// `icon` is a name in Services/Glyphs.qml. A page with no `group` goes to the
// foot of the sidebar.
function pages() {
    return [
        { id: "wallpaper", label: "Wallpaper", icon: "wallpaper", group: "Appearance" },
        { id: "theme", label: "Theme", icon: "palette", group: "Appearance" },
        { id: "bar", label: "Bar", icon: "bar", group: "Appearance" },
        { id: "notifications", label: "Notifications", icon: "notifications", group: "System" },
        { id: "sound", label: "Sound", icon: "sound", group: "System" },
        { id: "weather", label: "Weather", icon: "weather", group: "System" },
        { id: "about", label: "About", icon: "info", group: "" }
    ];
}

// `label` is the exact text on the page: it is how the page finds the thing
// to scroll to. `words` are other things somebody might type for it.
function settings() {
    return [
        { page: "wallpaper", label: "Folder", words: "directory path images" },
        { page: "wallpaper", label: "Shuffle", words: "random" },
        { page: "wallpaper", label: "Carousel", words: "fullscreen picker" },
        { page: "theme", label: "Colours from", words: "colors source wallpaper manual config matugen" },
        { page: "theme", label: "Mode", words: "light dark desktop" },
        { page: "theme", label: "Scheme", words: "matugen colours colors" },
        { page: "theme", label: "Prefer", words: "matugen colours colors" },
        { page: "theme", label: "Palette", words: "colours colors swatches" },
        { page: "bar", label: "Position", words: "top bottom left right edge vertical" },
        { page: "bar", label: "Thickness", words: "size height width" },
        { page: "bar", label: "Widgets", words: "add remove move order modules clock battery tray script" },
        { page: "bar", label: "Font", words: "family typeface" },
        { page: "bar", label: "Text size", words: "font panels" },
        { page: "bar", label: "Bar text size", words: "font" },
        { page: "bar", label: "Bar icon size", words: "" },
        { page: "bar", label: "Between widgets", words: "gap spacing" },
        { page: "bar", label: "At the ends", words: "padding spacing" },
        { page: "bar", label: "From the screen edge", words: "margin floating spacing" },
        { page: "notifications", label: "Show at", words: "position top bottom toast corner" },
        { page: "notifications", label: "Visible at once", words: "toast count stack" },
        { page: "notifications", label: "Seconds on screen", words: "timeout duration toast low normal critical urgency" },
        { page: "notifications", label: "History kept", words: "depth" },
        { page: "notifications", label: "Muted apps", words: "silence block" },
        { page: "sound", label: "Tone after a volume change", words: "beep click" },
        { page: "sound", label: "Volume keys and other apps", words: "tone beep click" },
        { page: "weather", label: "Location", words: "place city name coordinates latitude longitude" },
        { page: "weather", label: "Units", words: "celsius fahrenheit metric imperial" },
        { page: "weather", label: "Refresh, minutes", words: "interval update" },
        { page: "weather", label: "Hourly forecast, hours", words: "" },
        { page: "about", label: "pshell", words: "config state font version" },
        { page: "about", label: "System", words: "kernel os cpu gpu memory uptime packages" }
    ];
}

function tabIds() {
    return pages().map(p => p.id);
}

function pageLabel(id) {
    const page = pages().find(p => p.id === id);
    return page ? page.label : "";
}

// Settings matching every word typed. One whose own name matches comes before
// one found through its page or its other words.
function search(query) {
    const words = String(query || "").trim().toLowerCase().split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return [];
    const named = [];
    const others = [];
    settings().forEach(s => {
        const label = s.label.toLowerCase();
        const all = label + " " + pageLabel(s.page).toLowerCase() + " " + s.words;
        if (words.every(w => label.indexOf(w) >= 0))
            named.push(s);
        else if (words.every(w => all.indexOf(w) >= 0))
            others.push(s);
    });
    return named.concat(others);
}

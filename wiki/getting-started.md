# Getting started

This page covers installing pshell, updating it, starting it, installing the `pshell` command, and starting pshell with Hyprland.

## Install

On Arch or CachyOS, install it and then start it:

```sh
curl -fsSL https://raw.githubusercontent.com/hdprajwal/pshell/main/install.sh | sh
pshell run -d
```

`-d` runs it in the background, so you can close the terminal.

The install script works in two halves:

1. **Packages.** Quickshell, git, and every program in [Other programs](#other-programs). Each comes from the repos when the repos have it, and from the AUR through yay or paru when they do not. Anything already installed is skipped. It leaves power-profiles-daemon out when TLP or auto-cpufreq is installed, since those do the same job.
2. **Setup.** It clones pshell into `~/.config/quickshell/pshell`, or [updates](#updating) the copy you have. It writes `~/.config/pshell/config.json` from `config.example.json` (never over one you have), links the `pshell` command into `~/.local/bin`, builds the [AI usage](ai-usage.md) helper when Go 1.24 or newer is installed, and starts walker's elephant service.

If your Hyprland config does not start pshell yet, it shows the line for it and asks whether to add it. It only adds it if you say yes.

It does not start the bar, or enable system services such as NetworkManager or bluetooth. At the end it prints what is left for you: services that are installed but off, and any other notification daemon or shell that is running.

It is safe to run again. To read it first, or to keep the checkout somewhere else, clone the repository and run its `install.sh`. That one sets up the checkout it is in, and does not pull.

Options go after `sh -s --`, for example `curl ... | sh -s -- --core`, or straight after `install.sh`.

| Option | What it does |
|---|---|
| `-y`, `--yes` | Install without asking. |
| `-n`, `--dry-run` | Show what it would do, and change nothing. |
| `--core` | Install only Quickshell and git. Every feature that needs something else hides itself. |
| `--no-aur` | Install only from the repos, and list what it could not get. |
| `--skip-packages` | Only do the setup. |
| `--skip-setup` | Only install packages. |
| `--update` | Only update pshell, see [Updating](#updating). |

### By hand

You need [Quickshell](https://quickshell.org) installed. The command it gives you is `qs`.

```sh
git clone https://github.com/hdprajwal/pshell ~/.config/quickshell/pshell
mkdir -p ~/.config/pshell ~/.local/bin
cp ~/.config/quickshell/pshell/config.example.json ~/.config/pshell/config.json
ln -s ~/.config/quickshell/pshell/bin/pshell ~/.local/bin/pshell
pshell run
```

`~/.local/bin` must be on your `PATH` for the last line to work. The symlink installs the `pshell` command, described [below](#the-pshell-command). `pshell run` starts the shell, with [settings that make it use less memory](#memory-use). You should see a bar at the top of the screen. Your settings live in `~/.config/pshell/config.json`, and the bar reloads by itself when you save it. See [Configuration](configuration.md).

## Updating

```sh
pshell self-update
```

This pulls the new commits from GitHub and lists them, rebuilds the [AI usage](ai-usage.md) helper, and restarts the shell. It updates the checkout the `pshell` command [belongs to](#where-it-looks-for-the-shell), wherever that is.

If it answers `self-update needs a method`, your version is from before the command existed. Run this once instead. It does the same, and gives you the command:

```sh
curl -fsSL https://raw.githubusercontent.com/hdprajwal/pshell/main/install.sh | sh -s -- --update
```

- `config.json` is not touched.
- Local edits to pshell's own files are kept. If an edit and the update change the same lines, the update stops before it changes anything and names the files.
- It also stops, and says why, when the checkout is not on `main`, when it has commits that are not on GitHub, or when the screen is locked.
- If the new version does not start, the update is undone and the old version is started again.
- It does not install packages. If a new feature needs one, run `install.sh` again.

`pshell updates` is something else: it is about [system packages](session.md#system-updates).

If you pulled by hand, `pshell restart` starts the new version. Saving a file reloads the shell too, but some settings are only read when it starts.

## Other programs

pshell itself only needs Quickshell. Some features use other programs, and each one hides itself or says what is missing when its program is not installed.

| Program | Used for |
|---|---|
| `matugen` | Colours from the wallpaper. See [Theming](theming.md). |
| `brightnessctl` | Screen and keyboard backlight. See [Control centre](control-centre.md). |
| `wl-clipboard`, `wtype`, `perl`, `setpriv` | Clipboard history. See [Clipboard](clipboard.md). |
| `fuser` (psmisc) | The camera half of the privacy indicator. |
| `hyprsunset` | Nightlight. See [Session](session.md#nightlight). |
| `cachy-update` or `arch-update` | Update count. See [Session](session.md#system-updates). |
| `walker` and `elephant` | The app launcher. See [Session](session.md#launcher). |
| `swayosd` | The popup for volume and brightness keys. See [Keybinds](keybinds.md#volume-brightness-and-media-keys). |
| `hypridle` | Locking on idle and before sleep. See [Lockscreen](lockscreen.md#locking-on-idle-and-before-sleep). |
| `vipsthumbnail` (libvips) or `magick` (ImageMagick) | Wallpaper thumbnails, and loading the wallpaper at screen size. See [Wallpaper](wallpaper.md). |
| `pw-play`, `paplay` or `canberra-gtk-play`, plus `sound-theme-freedesktop` | The volume tone. See [Session](session.md#volume-tone). |
| `gsettings` | Following the desktop's light or dark setting. See [Theming](theming.md#scheme-and-mode). |
| `tailscale` | The Tailscale widget. |
| `power-profiles-daemon` | The power profile picker in the battery panel. |
| NetworkManager | The network widget and the Wi-Fi tile. |
| `bluez` | The Bluetooth widget and tile. |
| Go 1.24 or newer, and `sqlite3` | The AI usage widget. See [AI usage](ai-usage.md). |

## The `pshell` command

Every way into the running shell is an IPC call. Typing the full `qs` command each time is slow, so `bin/pshell` is a small wrapper around it. The install steps above put it on your `PATH` with a symlink into `~/.local/bin`. Try it:

```sh
pshell help
pshell settings toggle
```

Without the wrapper, every `pshell x y` on this wiki is:

```sh
qs -p ~/.config/quickshell/pshell ipc call pshell.x y
```

[Commands](commands.md) lists everything it can do.

### Memory use

Quickshell uses the jemalloc memory allocator. `pshell run` sets `MALLOC_CONF` so that it holds less memory it is not using:

```sh
MALLOC_CONF="narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,thp:never"
```

- Starting the shell with `qs -p ~/.config/quickshell/pshell` skips this. It works the same, but uses more memory.
- It is only read at startup. A reload keeps it, and a change needs a restart of the shell.
- If `MALLOC_CONF` is already set, `pshell run` uses your value. Set it to nothing for jemalloc's own defaults: `MALLOC_CONF= pshell run`.
- If the shell crashes and Quickshell restarts it, it runs with jemalloc's defaults until the next `pshell run`.

Programs you start from the shell do not get `MALLOC_CONF`, not even a value you set yourself. That covers script widgets, clicks, links and the updater. If one of them needs it, set it in the command: `"onClick": "MALLOC_CONF=narenas:4 blender"`. The small tools pshell runs for itself, such as `nmcli`, still get it, but they do not use jemalloc. A [QML widget](qml-widgets.md#writing-one) that starts programs in its own way passes it on too.

### Where it looks for the shell

The command looks for the shell in three places, in this order:

1. The checkout the script sits in. A symlink is followed first, so `<checkout>/bin/pshell` always talks to its own checkout. This makes it safe to try a second clone or a branch without uninstalling anything.
2. `$PSHELL_DIR`.
3. `~/.config/quickshell/pshell`.

If you would rather keep the script next to your config, copy it out and tell it where the checkout is:

```sh
cp ~/.config/quickshell/pshell/bin/pshell ~/.config/pshell/pshell
ln -s ~/.config/pshell/pshell ~/.local/bin/pshell
export PSHELL_DIR=~/.config/quickshell/pshell   # in your shell rc
```

`PSHELL_DIR` only matters for a copy that lives outside a checkout. It cannot point one checkout's own command at another.

### Running it from a TTY

`pshell` works from a TTY too. A TTY has no `WAYLAND_DISPLAY`, so the command finds the display your shell is running on by itself. This matters for `pshell unlock`, which is how you get back in if the lockscreen will not take your password. See [Lockscreen](lockscreen.md#if-you-get-stuck).

## Start it with Hyprland

The installer offers to add this for you. By hand, add this to `~/.config/hypr/hyprland.conf`:

```text
exec-once = ~/.config/quickshell/pshell/bin/pshell run
```

Or, with a Lua config (Hyprland 0.55 and later), to `~/.config/hypr/hyprland.lua`:

```lua
hl.on("hyprland.start", function()
	hl.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/pshell/bin/pshell run")
end)
```

If your config has the older `qs -p ~/.config/quickshell/pshell` line, replace it. That one skips the [memory settings](#memory-use).

If another shell also starts at login, stop it, or you will get two bars. DankMaterialShell, for example, starts from a systemd unit rather than from the Hyprland config:

```sh
systemctl --user disable --now dms.service
```

pshell also serves notifications itself, so stop any other notification daemon (mako, swaync, dunst). See [Notifications](notifications.md).

## Next steps

- Add keybinds: [Keybinds](keybinds.md).
- Choose what goes in the bar: [Configuration](configuration.md) and [Widgets](widgets.md).
- Set a wallpaper and let it colour everything: [Wallpaper](wallpaper.md) and [Theming](theming.md).
- Point hypridle at the lockscreen: [Lockscreen](lockscreen.md).

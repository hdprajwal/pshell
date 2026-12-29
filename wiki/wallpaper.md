# Wallpaper

pshell draws the desktop background itself. You do not need swaybg or hyprpaper. There is one background window per screen, under everything else. Changing the wallpaper fades to the new picture.

## Settings

| Key | What it does | Default |
|---|---|---|
| `wallpaper` | The image on screen | none, so the background is a flat `bg` colour |
| `wallpaperDir` | The folder to pick wallpapers from | `~/wallpapers` |

```json
{
  "wallpaper": "~/wallpapers/black.jpg",
  "wallpaperDir": "~/wallpapers"
}
```

If `wallpaper` is not set, or the path is not an image, the background is a flat colour rather than a hole.

Every way of changing the wallpaper writes the `wallpaper` key in `config.json`. With `"theme": "wallpaper"`, that also recolours the bar and your apps. See [Theming](theming.md).

## Three ways to pick one

### The settings page

`pshell settings open wallpaper` shows `wallpaperDir` as a grid of thumbnails, in pages that fit the window.

- Click a thumbnail to set it.
- The wallpaper you have now is shown at the top. Click the folder path beside it to change the folder.
- The scroll wheel, a swipe, or the arrows under the grid turn pages.
- The Shuffle button sets a random wallpaper.
- The Carousel button opens the fullscreen picker.

The keyboard works too. See [Keybinds](keybinds.md#wallpaper-page-in-settings).

### The fullscreen carousel

```sh
pshell wallpaper carousel
```

A row of large cards over the whole screen. The highlighted image is in the middle, with its neighbours on each side. Use the arrow keys (or h and l) to move, Enter to set it, and Escape to leave without changing anything. Clicking outside the cards also closes it.

Moving through the carousel does not change the desktop until you press Enter. Every change re-runs matugen and rewrites the theme files, so pshell only does that once, for the one you pick.

The carousel opens on the focused screen, above fullscreen windows. It is a good fit for a keybind; see [Keybinds](keybinds.md#a-keymap-to-start-from).

### Commands

```sh
pshell wallpaper set ~/wallpapers/foo.png
pshell wallpaper next          # the next image in the folder, wrapping around
pshell wallpaper previous
pshell wallpaper random        # never the one already up
pshell wallpaper current
pshell wallpaper list          # one path per line
pshell wallpaper rescan        # after adding files to the folder
```

See [Commands](commands.md#wallpaper) for the full list.

## Thumbnails

The settings grid and the carousel show small copies of your images, not the originals. They are kept in `~/.cache/pshell/wallpaper-thumbs`.

pshell makes them with `vipsthumbnail` (from libvips) if it is installed, or ImageMagick's `magick` if not. Each image is done once, and again only when it changes.

With neither installed, there are no thumbnails. The grid shows empty tiles, and the carousel loads the full images, which is slow on a big folder.

## Memory use

pshell loads the wallpaper at the size of your screen, not at the size of the file. A 5760x3840 picture takes 88 MB at its own size and about 10 MB on a 1920x1080 screen. The scale and rotation of the screen are counted, so it stays sharp. A picture smaller than the screen is loaded at its own size. Once a fade ends, the old picture is let go.

pshell reads the size of the file first, with `magick` or `vipsheader` (from libvips). With neither installed, the picture is loaded at its own size, which uses more memory.

## The lockscreen

The lockscreen uses the same wallpaper by default, blurred and dimmed. It then shares the picture the desktop has already loaded. See [Lockscreen](lockscreen.md#settings).

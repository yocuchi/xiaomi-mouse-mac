# xiaomi-mouse-mac

Side buttons, chords and gestures for the **Xiaomi Mi Silent Mouse** (Bluetooth LE) on macOS, with a small
menu-bar app to configure them. Pure Swift, no dependencies.

*[Leer en español](README.es.md)*

## Why this exists

The Mi Silent Mouse has two side buttons, but its HID descriptor **doesn't declare them** (macOS only sees 3 buttons).
They arrive as bits `0x08` and `0x10` of HID input report #3. The service reads that raw report with
`IOHIDManager` and re-injects them as buttons 4/5 (back/forward), or runs whatever action you pick.

## What it does

| Gesture | Configurable |
|---|---|
| Side button back / forward | yes (default: normal back/forward) |
| ⌘ + side button | yes (default: switch tabs) |
| Middle button + side button / left click / right click | yes |
| Right button + side button / middle click | yes |
| Middle button: hold ½ s, double click | yes |
| Drag with the middle or right button (←→↑↓) | yes (switch desktops, Mission Control…) |

Actions: keyboard shortcuts (`ctrl+shift+tab`, `cmd+w`…), media keys (volume, play/pause…), "normal" or "nothing".
When gestures are active, a plain middle/right click is replayed when you release the button.

## Install

```bash
./install.sh
```

This builds everything, copies the service to `~/.local/bin`, creates the LaunchAgent and opens the app. Then you
have to grant **by hand** (macOS doesn't allow it from the terminal) these permissions to
`~/.local/bin/xiaomi-side-buttons`, in *System Settings → Privacy & Security*:

- **Accessibility** (to inject events)
- **Input Monitoring** (to read the raw HID report)

The service retries every 3 s, so no restart is needed. Log: `/tmp/xiaomi-side-buttons.log`.
`build.sh` signs the binary with a stable code requirement so the permissions survive rebuilds.

## Configuration

The "Ratón Xiaomi" app (mouse icon in the menu bar) edits `~/.config/xiaomi-side-buttons/config.json`, which the
service reloads automatically. You can also edit it by hand:

```json
{ "step": 120, "actions": { "middle+back": "ctrl+left", "drag-up": "ctrl+up", "back": "default" } }
```

Trigger ids: `back`, `forward`, `cmd+back`, `cmd+forward`, `middle+back`, `middle+forward`, `middle+left`,
`middle+right`, `right+back`, `right+forward`, `right+middle`, `middle-hold`, `middle-double`,
`drag-left|right|up|down` (middle button), `rdrag-left|right|up|down` (right button).
Values: `default`, `none`, a shortcut such as `cmd+shift+t`, or `media:volup|voldown|mute|play|next|prev`.

## Other mice

Change `VID`/`PID` in `src/main.swift`, and the report id/bits in `sideMap`/`hidCB`
(visible with `ioreg -r -c IOHIDDevice -l` or any HID report dump tool).

## License

MIT

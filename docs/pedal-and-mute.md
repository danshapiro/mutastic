# USB Foot Pedal (iKKEGOL triple, USB ID 3553:b001)

## Firmware key mapping (persists in the pedal itself)

| Pedal | Key | Used by |
|-------|-----|---------|
| Left | `F13` | Unbound in Mutastic (firmware still emits `F13`) |
| Center | `F14` | Unbound in Mutastic (firmware still emits `F14`) |
| Right | `F15` | Winpepper push-to-talk hold hotkey |

Evidence: `footswitch -r` readback in Amplifier session `e1940e46` (2026-08-03):
`[switch 1]: f13 / [switch 2]: f14 / [switch 3]: f15`.
Winpepper hotkeys confirmed in `C:\Users\dan\AppData\Local\Winpepper\settings.json`
(`holdHotkey: F15`, `toggleHotkey: RightCtrl+RightShift+Space`).

Mutastic no longer runs AutoHotkey or consumes `F13`/`F14` in software. To
reprogram or blank those keys in the pedal firmware, use the
`reprogram-foot-pedal` skill in `~/code/pedal` (uses rgerganov/footswitch via
usbipd attach to WSL).

## Active mute flow

Mutastic controls the **Blue Yeti X hardware mute** only — it does not send
synthetic keystrokes or toggle meeting applications:

- **Physical Yeti X mute button** — the mic toggles its own hardware mute and
  emits a `0x21` HID event. The daemon observes `0x21`, updates its tracked
  state, and persists it to `%LOCALAPPDATA%\mutastic\mic-state.json`.
- **Stream Deck Mutastic Mute** — the OpenDeck plugin sends `toggle` to the
  daemon over UDP and updates the key icon from the reply (plus periodic status
  polling).
- **Tray icon / web panel / CLI** — `mutastic mute`, `mutastic unmute`, and
  `mutastic toggle` drive the Yeti X hardware mute directly through the daemon.

Light control remains available through the browser UI, the Stream Deck Lights
action, the tray menu, and `mutastic light ...` commands.

## Deployment and automatic startup

The canonical source is `/home/dan/code/mutastic`. Build from WSL with
`./build.sh`, then run the checkout's `deploy\deploy.cmd` on Windows. That
script is the supported rebuild/redeploy path; AutoHotkey and the retired
meeting-sync helpers (`MuteAllMeetings.ahk`, `SendF24.ahk`, `zoom-mute.exe`,
`mute-everything.cmd`) are removed on deploy.

Runtime files are deployed to:

```text
C:\Users\dan\code\mutastic-deploy\
```

This includes `mutastic.exe` and `mutastic-daemon.vbs`.

The deploy script manages two user Startup shortcuts:

- **`Mutastic Daemon.lnk`** runs the deployed `mutastic-daemon.vbs` through
  `wscript.exe`. That hidden asynchronous launcher starts `mutastic.exe daemon`,
  `mutastic.exe ui --no-open`, and `mutastic.exe tray`.
- **`OpenDeck.lnk`** launches OpenDeck, which hosts the Mutastic Stream Deck
  plugin.

Any legacy `MuteAllMeetings.lnk` Startup shortcut (and its `StartupApproved`
entry) is removed by `deploy\deploy.cmd`.

Thus Mutastic restarts after Windows login, hidden, without opening Chrome or
another browser. Later, plain `mutastic ui` (or
`C:\Users\dan\code\mutastic-deploy\mutastic.exe ui`) opens or focuses the
already-running control panel.

Windows remembers disabled Startup items by shortcut filename. After updating
`Mutastic Daemon.lnk`, `deploy\deploy.cmd` removes its exact value from:

```text
HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder
```

It then verifies that `Mutastic Daemon.lnk` is absent from that key and fails
deployment if it remains. Running deployment therefore intentionally
re-enables Mutastic login startup.

To disable Mutastic startup intentionally, turn off **Mutastic Daemon** in
Windows Settings → Apps → Startup (or Task Manager's Startup apps), or delete
that shortcut from `shell:startup`. A later `deploy\deploy.cmd` run recreates
and re-enables the entry, so disable it again after deployment if desired.

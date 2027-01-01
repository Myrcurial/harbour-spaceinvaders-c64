# C64 Space Invaders for Sailfish OS

Space Invaders with an 8-bit home computer look, made for the Commodore
Callback 8020. Keypad-first: hold 7/9 (or the D-pad) to slide the cannon and
press OK to fire a single shot.

The invader formation marches side to side and drops at the edges, accelerating
as you destroy invaders. Four bunkers erode in chunks under fire, a UFO crosses
the top for a bonus, and each cleared wave starts lower and marches faster.

| C64 blue | Green phosphor |
| --- | --- |
| ![C64 blue gameplay](docs/c64-blue.png) | ![Green phosphor gameplay](docs/green-phosphor.png) |

## Controls

| Input | Does |
| --- | --- |
| Hold D-pad left/right or 7/9 | Slide the cannon; release to coast to a stop |
| OK or 0 | Fire (one shot at a time) |
| 6 | Insert an arcade credit |
| OK or 0 (when ready) | Start a game |
| 4 | Open or close the top-ten table without losing an active game |
| 5 | Add an extra life; continue after a game over |
| 2, then 2 again | Start a new game |
| 3 | Switch between C64 blue and green phosphor |
| # | Sound on or off |

While idle, the title, an invader preview and the high-score table cycle. A
qualifying game-over score asks for three initials: use 7/9 to change the
selected letter and 5 to accept it. High scores are stored locally on this
device.

This game is keypad-first; it does not use the accelerometer or request the
Camera permission.

## Gamepad and screen keep-alive

The game also supports Bluetooth/USB gamepads and keeps the screen on while a
game is in progress. Its launcher reads controllers directly from
`/dev/input/event*` (evdev), because Qt on Sailfish does not turn gamepad
buttons into key events. Controllers that connect or reconnect while the game
is open are picked up within about two seconds. Detected controllers and button
presses are logged to stderr. Gamepad input is ignored while the app is in the
background.

| Gamepad | Does |
| --- | --- |
| Hold D-pad left/right | Slide the cannon while held, like holding 7/9 |
| A | OK: fire, start when ready, confirm a high-score initial |
| Start | Start when ready; during play, pause/resume (opens the high-score table, like 4) |
| Select or X | Pause/resume (like 4) |
| Y | Sound on or off (like #) |
| B | Back: close the high-score table, pause during play, leave game over, quit from the title/attract screens |
| D-pad left/right on initials | Change the selected letter |

All keypad controls work alongside the gamepad.

The screen stays on only while a game is in progress and the app is in the
foreground (`Nemo.KeepAlive 1.2` `DisplayBlanking`). The title/attract screens,
ready, the high-score table (pause), initials entry, game over and the
background let the normal timeout run. If the screen has dimmed, a gamepad
press asks the display to turn back on.

The launcher is compiled, so the package is `aarch64` and requires
`libkeepalive >= 1.8`.

## Install on the phone

Download the `.aarch64.rpm` from
[Releases](https://github.com/Myrcurial/harbour-spaceinvaders-c64/releases).

1. In Settings, allow untrusted software.
2. Copy the RPM to the phone and open it.

## Develop

- `./build.sh` cross-builds the aarch64 launcher and RPM into `dist/` (needs
  `rpmbuild`, `aarch64-linux-gnu-g++`, `qemu-aarch64` and a Sailfish sysroot).
  Set `SYSROOT` to the sysroot location (default `/workspace/sfos-sdk-sysroot`)
- `./tests/run.sh` checks the Space Invaders logic, keys, and QML rendering
- `python3 tools/make-assets.py` regenerates the sound effects and icons
- Qt 5.6 compatibility is required on the phone

## License

[MIT](LICENSE). The bundled Press Start 2P font is under the SIL Open Font
License; see `qml/fonts/OFL.txt`.
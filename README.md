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

## Install on the phone

Download the `.noarch.rpm` from
[Releases](https://github.com/Myrcurial/harbour-spaceinvaders-c64/releases).

1. In Settings, allow untrusted software.
2. Copy the RPM to the phone and open it.

## Develop

- `./build.sh` builds the RPM into `dist/` (needs `rpmbuild`)
- `./tests/run.sh` checks the Space Invaders logic, keys, and QML rendering
- `python3 tools/make-assets.py` regenerates the sound effects and icons
- Qt 5.6 compatibility is required on the phone

## License

[MIT](LICENSE). The bundled Press Start 2P font is under the SIL Open Font
License; see `qml/fonts/OFL.txt`.
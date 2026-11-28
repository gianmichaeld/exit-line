# Exit Line

A 3D puzzle game for Android. Arrows are drawn as lines on the faces of a cube.
Tap an arrow and it slides head-first along its own path; if nothing is in its
way to the edge of the face, it flies off the cube. If another arrow is
in the way, it bumps into it and costs you points. Clear every arrow to win.

Every level is generated procedurally and is guaranteed to be solvable.

## Controls

- **Drag** to rotate the cube
- **Tap** an arrow to send it
- **Pinch** to zoom, **two-finger drag** to pan
- **☰ menu** (top right): Resume, Hint, Restart, Sound on/off

## Scoring

Scores are per level, and the best score for each level is saved.

Each arrow is worth 10 points times its place in a combo. Tap the next arrow
while the previous one is still flying off to keep the combo going:
a 4-arrow combo scores 10 + 20 + 30 + 40 = 100 points instead of 40.

A blocked tap costs 100 points times the number of misses on that level
(-100, then -200, then -300, ...), and the score can go negative. While you
wait between moves, a positive score drains by 1 point per second.

## Building

Built with [Defold](https://defold.com) 1.14.1.

- Open `game.project` in the Defold editor, or
- build from the command line with `bob.jar` (Java 25):

```sh
./build-android.sh            # build a debug APK into bundle/
./build-android.sh install    # build, install and launch on a connected device
./build-android.sh emu        # start the emulator if needed, then install and launch
```

The debug APK contains `armv7`, `arm64` and `x86_64` (for the emulator).

### Release builds

```sh
./build-release.sh            # signed, ARM-only release APK -> dist/ExitLine-<version>.apk
```

Set the version in `game.project` (`[project] version`, and bump `[android] version_code`
for every release). Signing uses a keystore kept outside the repo
(`~/.config/exitline/release.keystore` by default; see the script for overrides).

Release certificate SHA-256 (to verify downloads):
`7C:0D:08:2D:18:72:70:38:D2:A5:36:B1:CC:EE:97:20:CA:DA:28:62:1B:7C:BC:3E:7D:67:FE:B1:10:89:08:9D`

### Level generator settings

In `game.project`, section `[exitline]`:

| Setting | Default | Effect |
|---|---|---|
| `complexity` | `2.0` | Higher = longer, more winding lines (and fewer of them) |
| `density` | `1.0` | Share of cells covered by lines; `1.0` fills every cell where possible |

Override them for a single build: `COMPLEXITY=1.5 DENSITY=0.9 ./build-android.sh emu`

## Project layout

| Path | What |
|---|---|
| `main/levelgen.lua` | Level generation, solvability and shape-rule checks (pure Lua) |
| `main/game.script` | Board meshes, input (rotate, tap, pinch), animation, scoring |
| `main/hud/hud.gui_script` | Score and its effects, combo, menu, level-clear screen |
| `main/render/game.render_script` | Render pipeline |
| `main/mesh/` | Flat-shaded material and the runtime mesh template |
| `main/sfx/` | Sound effects and the `sfx.script` player (sound on/off is saved) |

## License

The game's source code is licensed under the [GNU GPL v3.0](LICENSE).

Sound effects are "Menu SFX" by Kevin Fowler, licensed CC BY; see [CREDITS.md](CREDITS.md).

The Defold engine is distributed under the
[Defold License](https://defold.com/license/) (Apache 2.0 based, with an
additional restriction), which is not an OSI-approved open-source license.

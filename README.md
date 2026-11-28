# Line of Sight

A 3D puzzle game for Android. Arrows are drawn as lines on the faces of a cube.
Tap an arrow and it slides head-first along its own path; if nothing is in its
line of sight to the edge of the face, it flies off the cube. If another arrow is
in the way, it bumps into it and you lose a life. Clear every arrow to win.

Every level is generated procedurally and is guaranteed to be solvable.

## Controls

- **Drag** to rotate the cube
- **Tap** an arrow to send it
- **Pinch** to zoom, **two-finger drag** to pan
- **☰ menu** (top right): Restart, Hint

## Scoring

Each arrow is worth 10 points times its place in a combo. Tap the next arrow
while the previous one is still flying off to keep the combo going:
a 4-arrow combo scores 10 + 20 + 30 + 40 = 100 points instead of 40.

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

### Level generator settings

In `game.project`, section `[lineofsight]`:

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
| `main/hud/hud.gui_script` | Lives, score, combo, menu, win/lose screens |
| `main/render/game.render_script` | Render pipeline |
| `main/mesh/` | Flat-shaded material and the runtime mesh template |

## License

The game's source code is licensed under the [GNU GPL v3.0](LICENSE).

The Defold engine is distributed under the
[Defold License](https://defold.com/license/) (Apache 2.0 based, with an
additional restriction), which is not an OSI-approved open-source license.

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
- **☰ menu** (top right): Resume, Levels, Leaderboard, Restart, Sound on/off, Online scores (shows your initials when on)
- **Levels**: replay any level you've beaten (with your best score), or jump back to your furthest level
- **Leaderboard**: the current level's world top 50 (your row is highlighted)

## Scoring

Scores are per level, and the best score for each level is saved.

Each arrow is worth 10 points times its place in a combo. Tap the next arrow
while the previous one is still flying off to keep the combo going:
a 4-arrow combo scores 10 + 20 + 30 + 40 = 100 points instead of 40.

A blocked tap costs 1% of your current score, rounded up, and at least
1 point. The score never goes below zero. While you wait between moves,
a positive score drains by 1 point per second.

## Online scores

Off by default. While they're off, the game offers them at every start and after each cleared
level, and from the ☰ menu. Turning them on asks for your initials: two or three letters, like old
arcade games (required; they're shown on the leaderboards). Each cleared level's score is then sent to
[exit-line-svc](https://github.com/gianmichaeld/exit-line-svc) and ranked against everyone's
best for that level. The level-clear screen shows your rank (top 50). The leaderboards are
public files at `https://scores.exit-line.net/v{gen}/{level}.json`, where `gen` is the level
generator's version (`VERSION` in `main/levelgen.lua`; raise it whenever a change alters any board).

What's sent: your initials, a random player ID (made by the server the first time, with a token
that proves the ID is yours), the generator version, level, score, game version, and a replay (the
time and arrow of each tap). No real name, account, device ID or location. The ID and token are kept only in
the app's private storage; clearing the app's data starts you as a new anonymous player. Scores
that can't be sent (offline) are kept and retried.

During the pre-release, scores are not verified on the server.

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

For testing the level-clear screen, a build with `[exitline] debug_clear = 1` (pass a settings
file to bob with `--settings`) shows a **DEBUG CLEAR** button that ends the level with 3000 points.
Nothing is saved or sent online, and a world rank is faked. Release builds never set it.

## Project layout

| Path | What |
|---|---|
| `main/levelgen.lua` | Level generation, solvability and shape-rule checks (pure Lua) |
| `main/game.script` | Board meshes, input (rotate, tap, pinch), animation, scoring |
| `main/online.lua` | Online scores: opt-in, player ID/token, sending scores and retrying |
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

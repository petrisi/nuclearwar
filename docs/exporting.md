# Exporting & shipped-build verification

Presets: `export_presets.cfg` — **Linux** (x86_64, embedded PCK), **Windows Desktop**
(x86_64, embedded PCK, exe metadata/icon from project) and **Android** (arm64-v8a,
standard non-Gradle APK export).
Templates: Godot 4.7.2-stable official export templates in
`~/.local/share/godot/export_templates/4.7.2.stable/`.

```bash
godot --headless --path . --export-release "Linux" build/linux/nuclearwar.x86_64
godot --headless --path . --export-release "Windows Desktop" build/windows/nuclearwar.exe
```
Outputs land in `build/` (gitignored).

## Verifying the shipped binary
Official export templates are compiled **without path overrides**: `-s script`
and positional scene paths do not work (and `-s` + autoload resource preloads
deadlocks the threaded loader). Instead the game has a built-in selftest /
attract mode driven by command-line *user* args (after `++`):

```bash
./build/linux/nuclearwar.x86_64 --headless ++ autoplay          # full 92-turn game, prints AUTOPLAY DONE
WINEDEBUG=-all wine build/windows/nuclearwar.exe --headless ++ autoplay
xvfb-run -a ./build/linux/nuclearwar.x86_64 --rendering-driver opengl3 \
    ++ autoplay shotdir=/tmp/export_shots                       # PNG per phase change
```
`autoplay` = two hotseat humans on AI autopilot + three AIs, seed 42; monitors
auto-continue at 0.02 s/event; quits after the game-over screen. `shotdir=`
captures the viewport on every phase swap (pass / diplomacy / monitor /
game over), which is how we catch export-only rendering bugs.

## Export-only traps we hit (keep in mind when editing)
- `FileAccess.file_exists("res://x.png")` is **false inside an exported PCK**
  (sources are remapped to `.godot/imported/*.ctex`). Use
  `ResourceLoader.exists()` for runtime texture guards, else all art silently
  vanishes in shipped builds while the editor looks fine.
- Headless has no audio device: `NWAudio` skips stream/player creation when
  `DisplayServer.get_name() == "headless"` (also avoids exit-time resource
  leak warnings from the dummy audio server).
- Non-resource files (`data/*.json`) ARE included by `export_filter=all_resources`
  in 4.7 — verified by grep in the binary; keep them under `res://`.

## Android

Preset "Android": arm64-v8a, package `com.petrisi.nuclearwar`, landscape
(sensor) locked in `project.godot`, immersive mode, icon from
`assets/sprites/icon.png`. Mobile-only differences are feature-tagged or
`NWUi.is_mobile()` guarded, so desktop builds are unchanged:

- `display/window/stretch/scale_mode.mobile="fractional"` — fills the phone
  screen height instead of desktop's integer scaling.
- `display/window/stretch/aspect.mobile="expand"` + `scenes/bezel.gd` — the
  viewport grows to the device aspect and the 640x400 console stays centered;
  `main.gd` centers a fixed-size holder and the bezel paints every leftover
  margin as console furniture: tiled gunmetal plate
  (`assets/sprites/bezel_metal.png`, regenerate with
  `tools/pixelate_bezel.py <source.png>`), hazard-stripe trim, embossed screen
  opening, vent grilles, screws, data plates, trefoil/barcode plates and a
  blinking status LED. Decorations appear only when the margin is wide/tall
  enough (side consoles on 20:9/16:9, nameplate caps on 4:3); with zero margins
  (desktop integer scaling) the bezel draws nothing.
- `rendering/textures/vram_compression/import_etc2_astc=true` — required for
  Android export; 2D textures stay lossless (default import mode), pixel art
  is untouched.
- Touch: Godot's `emulate_mouse_from_touch` covers all click interaction.
  Leader cards and corner monitors are whole-panel buttons; the item picker is
  a full-screen button list on mobile (no scroll gestures needed); attitude
  names are visible labels (tooltips don't exist on touch).
- Android back gesture shows a quit-confirm dialog
  (`SceneTree.quit_on_go_back = false` + `NOTIFICATION_WM_GO_BACK_REQUEST`).

Debug export needs only the export templates + a debug keystore (auto-generated
by the editor) + adb; no NDK / Gradle / cmdline-tools required:

```sh
godot --headless --path . --export-debug "Android" build/android/nuclearwar.apk
adb install -r build/android/nuclearwar.apk
adb shell monkey -p com.petrisi.nuclearwar -c android.intent.category.LAUNCHER 1
```

Release signing: the release keystore and its password live in
`tools/keystore/` inside the repo but are **gitignored** (local-only working
copies; the adaptation machine keeps a backup at
`K:\ql-android-nuclearwar\tools\keystore\`). `tools/release_android.ps1`
injects the keystore settings into `export_presets.cfg` only for the export
and restores the file afterwards, so no secret is ever committed:

```sh
pwsh -File tools/release_android.ps1   # -> build/android/nuclearwar-release.apk
```

**Back up `release.keystore` + its password**: Android only accepts updates
signed with the same key. Losing them means uninstall/reinstall, never update.

On-device verification done for the adaptation: full hotseat game flow via adb
taps (leader select, BUILD/READY/LOAD/PROPAGANDA pickers, city targeting,
attitude cycling, monitor playback, tutorial, pass screen, back-gesture
dialog), screenshots per screen.
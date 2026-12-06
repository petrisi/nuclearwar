# Exporting & shipped-build verification

Presets: `export_presets.cfg` — **Linux** (x86_64, embedded PCK) and
**Windows Desktop** (x86_64, embedded PCK, exe metadata/icon from project).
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
# CShess

Tactical 3D chess-piece shooter for Godot 4.3+, designed for landscape Android screens. The project is asset-based: external CC0 models, PBR textures and audio are loaded at runtime through `AssetManager`; missing files produce warnings and safe proxy/silent fallbacks instead of crashes.

## Run

1. Open this folder in Godot 4.3+ and let the editor import resources.
2. Press F5. The main scene is `res://main.tscn`.
3. Add assets using the exact manifest in [`assets/README.md`](assets/README.md).
4. For Android, use the Godot Android export template and keep `Sensor Landscape` plus `canvas_items` stretch mode from `project.godot`.

## Code map

- `scripts/core/GameEngine.gd` — match states, rounds, C4, pickups, pooled effects.
- `scripts/core/AssetManager.gd` — model/PBR/audio loading, caching and fallbacks.
- `scripts/core/AudioEngine.gd` — pooled real-audio playback and bus routing.
- `scripts/core/SettingsManager.gd` — `user://settings.cfg` persistence.
- `scripts/world/MapBuilder.gd` — four multi-level maps, sites, callouts and AStar graphs.
- `scripts/world/PhysicsHelper.gd` — collision layers, penetration and surface queries.
- `scripts/combat/` — weapons, grenades and economy.
- `scripts/ai/BotAI.gd` — navigation, perception, bursts and radio behavior.
- `scripts/player/PlayerController.gd` — movement, FPS/TPS, hitboxes and damage.
- `scripts/ui/HUDManager.gd` — menu, HUD, touch controls, buy menu and settings editors.

PC testing: WASD, mouse, LMB/RMB, R reload, G grenade, E interact, B buy, V camera, Tab scoreboard, Esc pause. Touch controls are created at runtime: the left side moves, the right side looks, and the buttons cover fire, walk, crouch, jump, grenades, interaction, buy, radio, camera and pause.

## Validation

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script tools/validate.gd
godot --headless --path . --quit-after 120
```

The project uses Godot 4.3 GDScript with static typing. Missing external assets are reported once per path and replaced by proxy meshes, flat PBR colors or silence; see [`assets/README.md`](assets/README.md) for the complete manifest and CC0 source links.

## Android debug APK

Requirements: Godot 4.3+, JDK 17, Android SDK (platform 34 and build-tools 34.0.0), Gradle 8.x, and Godot 4.3 Android export templates.

```bash
export GODOT_BIN=/path/to/godot
export JAVA_HOME=/path/to/jdk17
export ANDROID_HOME=/path/to/android-sdk
./tools/build_android.sh
```

The script imports the project, exports `build/cshess-debug.apk`, and prints its SHA-256 checksum. It uses the standard local Android debug keystore and does not include signing credentials in the repository. Set `OUTPUT_DIR` to change the output directory or `XDG_DATA_HOME` if Godot templates are installed in a custom location.

GitHub Actions runs `tools/validate.gd` and the Android export on pull requests. The signed debug APK is available as the `cshess-debug-apk` workflow artifact; no release is created.

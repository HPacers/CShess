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

PC testing: WASD, mouse, LMB/RMB, R reload, G grenade, E interact, B buy, V camera, Tab scoreboard, Esc pause. Touch controls are created at runtime.

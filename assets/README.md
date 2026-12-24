# CShess asset manifest

The game does not bundle third-party assets. Put downloaded files in the paths below and let the Godot editor import them. `AssetManager` caches loaded resources. If a file is absent, the game logs one warning and uses a proxy mesh, flat PBR fallback color, or silence instead of stopping.

Supported model extensions: `.glb`, `.gltf`, `.scene`

Supported texture extensions: `.png`, `.jpg`, `.jpeg`, `.webp`

Supported audio extensions: `.ogg`, `.wav`

## Models

### Chess figures — `res://assets/models/chess/`

| File | Figure |
|---|---|
| `pawn.glb` | Пешка |
| `knight.glb` | Конь |
| `bishop.glb` | Слон |
| `rook.glb` | Ладья |
| `queen.glb` | Ферзь |
| `king.glb` | Король |

The same names also work with `.gltf` or `.scene`. Models are normalized to figure height and receive the team PBR material. A `WeaponSocket` node is added at runtime.

### Tactical gear — `res://assets/models/gear/`

- `vest_t.glb` — black/olive plate carrier for team T.
- `vest_ct.glb` — blue-gray tactical vest for team CT.
- `helmet.glb` — helmet/headset.

### Weapons and grenades — `res://assets/models/weapons/`

- `glock18.glb`, `usps.glb`, `p250.glb`, `deagle.glb`
- `mp9.glb`, `mac10.glb`, `p90.glb`, `nova.glb`
- `ak47.glb`, `m4a4.glb`, `m4a1s.glb`, `awp.glb`, `knife.glb`
- `c4.glb`, `smoke.glb`, `flashbang.glb`, `he_grenade.glb`, `molotov.glb`

Optional nodes in a weapon model: `MuzzlePoint` (or `Muzzle`) and `EjectPoint`. The loader adds `MuzzlePoint` when the model does not provide one. Per-weapon world and viewmodel transforms are configured in `WeaponSystem.WORLD_TRANSFORMS` and `WeaponSystem.VIEW_TRANSFORMS`; the runtime viewmodel is isolated in a `SubViewport`.

### Modular map props — `res://assets/models/props/`

- `crate.glb`, `barrel.glb`, `container.glb`
- `column.glb`, `fountain.glb`, `door.glb`
- Additional props can be added and referenced through `MapBuilder.add_prop()`.

## PBR textures — `res://assets/textures/`

For every set below, provide `albedo`, `normal`, and `roughness` images. Both folder and flat-file layouts are accepted:

```text
res://assets/textures/cobblestone/albedo.png
res://assets/textures/cobblestone/normal.png
res://assets/textures/cobblestone/roughness.png

# Equivalent flat layout:
res://assets/textures/cobblestone_albedo.png
res://assets/textures/cobblestone_normal.png
res://assets/textures/cobblestone_roughness.png
```

Required set names used by the maps and figures:

- `cobblestone`, `plaster`, `sandstone`, `sandstone_plaster`
- `brick`, `concrete`, `wood`, `darkwood`, `metal`, `roof`
- `marble`, `chess_marble`, `chess_dark_wood`
- `graffiti_a`, `graffiti_b` (site decals/signs)

`color`, `diffuse`, and `basecolor` are accepted aliases for `albedo`; `norm`/`nl` for `normal`; `rough`/`orm` for `roughness`. For ORM textures, connect the roughness channel in the imported material or provide a separate grayscale roughness map.

## Audio — `res://assets/audio/`

The audio loader also accepts `_1`, `_2`, `_3` suffixes for random variants, for example `ak47.ogg`, `ak47_1.ogg`, `ak47_2.ogg`.

### `res://assets/audio/weapons/`

`ak47`, `m4a4`, `m4a1s`, `awp`, `deagle`, `usps`, `glock18`, `p250`, `mp9`, `mac10`, `p90`, `nova`, `knife`, `reload`, `empty`, `draw` (или `equip`), `awp_zoom` (или `zoom`).

### `res://assets/audio/combat/`

`hit` (or `body`), `headshot` (or `dink`), `shatter` (or `destroy`).

### `res://assets/audio/grenades/`

`explosion` (or `he`), `smoke` (or `smoke_hiss`), `flash` (or `ring`), `fire` (or `molotov`), `bounce` (or `grenade_bounce`).

### `res://assets/audio/footsteps/`

`stone` (or `cobblestone`), `sand` (or `sandstone`), `wood`, `metal`.

### `res://assets/audio/c4_ui/`

`beep` (or `c4_beep`), `explosion`, `plant` (or `code`), `defuse`, `radio` (or `radio_click`), `round_win` (or `victory`), `round_lose` (or `defeat`), `buy` (or `purchase`), `click` (or `ui_click`), `empty`.

## Recommended free sources

Check the license and attribution terms of each individual download; CC0 is preferred, CC-BY requires attribution.

| Need | Recommended source / search |
|---|---|
| Staunton chess figures | [Quaternius](https://quaternius.com/), [Poly Pizza](https://poly.pizza/), Sketchfab with CC0 filter; search `chess set Staunton pawn bishop knight rook queen king glb` |
| Tactical gear and modular props | [Kenney](https://kenney.nl/assets) (nature/industry/hero packs), [Quaternius](https://quaternius.com/) modular packs, Poly Pizza |
| Weapons | Quaternius/Kenney low-poly packs or Sketchfab CC0 `rifle pistol sniper glb`; rename files to the manifest names |
| PBR materials | [AmbientCG](https://ambientcg.com/) — PavingStones, Plaster, Sandstone, Bricks, Concrete, Wood, Metal, RoofingTiles, Marble; [Poly Haven](https://polyhaven.com/textures) |
| Weapon/impact/grenade sounds | [Freesound](https://freesound.org/) with CC0 filter; [OpenGameArt](https://opengameart.org/) — search `gun shot`, `explosion`, `footsteps`, `radio click` |
| Sky/HDRI (optional) | [Poly Haven](https://polyhaven.com/hdris) CC0 outdoor daytime HDRI |

After adding files, open the project in Godot and allow the import scan to finish. No procedural chess-model or PCM-sound generation is used by this asset-based version.

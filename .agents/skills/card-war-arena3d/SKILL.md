---
name: card-war-arena3d
description: >-
  Authoring standard, scene contract, validation checklist, and packaging workflow for
  Card War 3D Battle Arenas (Godot 4.8 GL Compatibility / Single-Threaded Web Export).
  Use whenever creating or modifying any 3D battle map under games/card-war/client/arena3d/.
---

# Card War Arena 3D Standard (`card-war-arena3d`)

## 1. Strict Architectural Boundaries
- Arena 3D is **presentation-only**. Never modify `scripts/core/`, Java backend, Flyway migrations, or `contracts/`.
- 2D maps and 3D maps are **independent map entries** in `BattlefieldMapDef` (`render_mode = "2D" | "3D"`).
- All 10 Land pads are **3D meshes flat on the arena floor**; all creatures remain **2D billboard overlays** positioned via `Camera3D.unproject_position()` from 10 3D `Marker3D` anchors.

## 2. Required Scene Contract (`res://arena3d/<theme>/<theme>_arena.tscn`)
Root node (`Node3D`, script extending `Arena3DSceneBase` or exposing the standard nodes):
- `CameraRig` (`Node3D`) → `YawPivot` (`Node3D`) → `PitchPivot` (`Node3D`) → `BattleCamera` (`Camera3D`)
  - Default: `yaw = 0°`, `pitch = 42°`, `zoom = 1.0`
  - Bounds: `yaw ∈ [-38°, +38°]`, `pitch ∈ [28°, 62°]`, `zoom ∈ [0.72, 1.35]`
  - Spring-back: releasing right-mouse orbit smoothly eases `yaw`/`pitch` back to default (`~0.35s`); scroll zoom persists with a `100%` reference indicator and `R` / button reset.
- `LandAnchors` (`Node3D`) containing exact 10 `Marker3D` children:
  - `Enemy0`, `Enemy1`, `Enemy2`, `Enemy3`, `Enemy4` (back row, `-Z`)
  - `Player0`, `Player1`, `Player2`, `Player3`, `Player4` (front row, `+Z`)
  - Each anchor's `global_position` is the **exact center of the top surface** of its Land pad (where the creature's feet touch).
- `LandPads` (`Node3D`) containing 10 pad nodes (`EnemyPad0..4`, `PlayerPad0..4`) supporting:
  - `set_highlight(active: bool, color: Color)`
  - `set_hover(active: bool)`
  - `set_land_statuses(statuses: Array)` (`LAND_HAZARD`, `LAND_SEAL`, `LAND_BLESSING`)
  - `set_occupied(occupied: bool)` (toggles contact blob shadow)
- `Props` (`Node3D`) organized into `Background`, `Midground`, `Foreground` (tagged with quality metadata or groups `quality_high`, `quality_medium`).
- `Environment` (`WorldEnvironment` + `DirectionalLight3D`, Compatibility-safe: max 1 directional shadow light, no particle trails/sub-emitters/SDF colliders).

## 3. Desktop WebGL2 Budgets
| Metric | High | Medium | Low |
| :--- | :---: | :---: | :---: |
| Render Scale | 1.0 | 0.8 | 0.6 |
| Draw Calls | ≤ 120 | ≤ 90 | ≤ 60 |
| Triangles | ≤ 150k | ≤ 100k | ≤ 60k |
| Lazy `.pck` Size | ≤ 12 MB | ≤ 12 MB | ≤ 12 MB |

## 4. Automated Validation
Run before committing any Arena 3D scene:
```powershell
$godot = "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path games/card-war/client --script res://tools/validate_arena3d.gd -- --scene=res://arena3d/candy/candy_arena.tscn
```
Then capture and visually inspect screenshots using the `godot-visual-qa` skill.

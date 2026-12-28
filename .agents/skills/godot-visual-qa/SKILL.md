---
name: godot-visual-qa
description: >-
  Capture real OpenGL3/Compatibility screenshots and rendering metrics (FPS, draw calls,
  primitives) of Godot 4.8 3D arenas and BattleScene views so the agent can visually inspect
  and verify 3D layout, lighting, toon styling, billboard alignment, and performance.
---

# Godot Visual QA (`godot-visual-qa`)

Use this skill whenever you build, edit, or polish a 3D arena (`res://arena3d/**`), `Arena3DView`, shaders, lighting, or `BattleScene` layout.

## 1. Capture Script
The reusable capture runner lives at:
`games/card-war/client/tools/visual_qa_capture.gd`

Run it **with a real window** using `--rendering-driver opengl3` (matches WebGL2 Compatibility renderer):

```powershell
$godot = "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --path games/card-war/client --rendering-driver opengl3 --windowed --resolution 1280x720 `
  --script res://tools/visual_qa_capture.gd -- `
  --scene=res://arena3d/candy/candy_arena.tscn `
  --out-dir="C:/Users/PC/.gemini/antigravity/brain/<conv-id>/scratch/qa" `
  --preset=all
```

Supported flags (passed after `--`):
- `--scene=<res://...tscn>` — Either an Arena3D scene (`Node3D` with `BattleCamera` + `LandAnchors`) or `res://scenes/battle/battle_scene.tscn`.
- `--map-code=<code>` — Optional map code when capturing `battle_scene.tscn` (e.g. `map_candy_3d` or `map_classic_meadow`).
- `--out-dir=<abs_path>` — Directory where `.png` screenshots and `metrics.json` are written.
- `--preset=default|all|battle` — `default` captures default angle; `all` captures `default`, `yaw_left`, `yaw_right`, `pitch_low`, `pitch_high`, `zoom_in`, `zoom_out`; `battle` captures a mock battle with 10 creatures on the 10 lands.
- `--warmup=<int>` — Frames to warm up before capturing (default `20`).

## 2. Visual Inspection Checklist
After running the capture, **always open the generated PNGs with `read_file`** and verify:
1. **Framing & Safe Area:** All 10 Land pads sit cleanly between top HUD (~60px) and bottom hand bar (~130px) with no clipping.
2. **Silhouette & Readability:** 2D billboard creatures stand crisply on the center of each 3D Land pad (foot pivot aligned, no floating/sinking, blob shadow visible).
3. **Depth & Z-Order:** Player row (near) always draws in front of Enemy row (far); scale decreases naturally with depth.
4. **Art Direction:** Anime/Cartoon toon palette matches reference (`assets/lane/candy/candy1.png`..`candy7.png`); world saturation is ~10–15% calmer than creatures so creatures pop.
5. **Performance Budget (`metrics.json`):**
   - High: draw calls ≤ 120, primitives ≤ 150k
   - Medium: draw calls ≤ 90, primitives ≤ 100k
   - Low: draw calls ≤ 60, primitives ≤ 60k

class_name Creature3DHost
extends Node3D

## Trình nạp & điều khiển Model 3D có xương (Armature + AnimationPlayer) cho Quái Vật đứng trực tiếp trên bệ 3D.
## Mỗi lá bài có file .glb riêng với 6 clip animation độc lập theo hình dáng (Idle, Attack, Skill, Hit, Summon, Death).

const SHADER_CREATURE_TOON := preload("res://arena3d/creatures/shaders/creature_toon_3d.gdshader")
const PEGASUS_CODE := "custom_candy_pegasus_unit"
const GUARD_CODE := "custom_candy_sieulinhgac_unit"
const GOLDEN_SWABLU_CODE := "custom_candy_goldenswablu_unit"
const SWABLU_CODE := "custom_candy_swablu_unit"
const ROWLET_CODE := "custom_candy_rowlet_unit"
const CLOUDY_CODE := "custom_candy_cloudy_unit"
const MINTBIRD_CODE := "custom_candy_mintbird_unit"
const SUNBIRD_CODE := "custom_candy_sunbird_unit"
const CHIMXANH_CODE := "custom_candy_chimxanh_unit"
const SWABLU_FEMALE_CODE := "custom_candy_swablu_female_unit"
const RELEASED_CODES := [
	PEGASUS_CODE,
	GUARD_CODE,
	SWABLU_CODE,
	GOLDEN_SWABLU_CODE,
	ROWLET_CODE,
	CLOUDY_CODE,
	MINTBIRD_CODE,
	SUNBIRD_CODE,
	CHIMXANH_CODE,
	SWABLU_FEMALE_CODE,
]
## Cấu hình Hướng C (bóng mềm + viền màu mảnh) dùng chung cho nhóm quái thú Kẹo dựng mới.
const SWABLU_CONFIG := {"player_rot_y": -34.0, "footprint_radius": 0.20, "outline_width": 0.0031}
const SOFT_CEL_CONFIGS := {
	SWABLU_CODE: SWABLU_CONFIG,
	GOLDEN_SWABLU_CODE: SWABLU_CONFIG,
	ROWLET_CODE: {"player_rot_y": -30.0, "footprint_radius": 0.26, "outline_width": 0.0024},
	CLOUDY_CODE: {"player_rot_y": -26.0, "footprint_radius": 0.22, "outline_width": 0.0026},
	MINTBIRD_CODE: {"player_rot_y": -34.0, "footprint_radius": 0.20, "outline_width": 0.0031},
	SUNBIRD_CODE: {"player_rot_y": -34.0, "footprint_radius": 0.20, "outline_width": 0.0031},
	CHIMXANH_CODE: {"player_rot_y": -42.0, "footprint_radius": 0.18, "outline_width": 0.0024},
	SWABLU_FEMALE_CODE: {"player_rot_y": -34.0, "footprint_radius": 0.20, "outline_width": 0.0031},
}
const SHADER_PEGASUS := preload("res://arena3d/creatures/shaders/pegasus.gdshader")
const SHADER_GUARD := preload("res://arena3d/creatures/shaders/sieulinhgac.gdshader")
const SHADER_SWABLU := preload("res://arena3d/creatures/shaders/swablu.gdshader")
const SHADER_SWABLU_INK := preload("res://arena3d/creatures/shaders/swablu_ink.gdshader")
const SHADER_OUTLINE := preload("res://arena3d/creatures/shaders/toon_outline.gdshader")

## Góc quay mặc định:
## - Phe Địch (hàng xa): quay thẳng mặt về phía Người chơi (0°)
## - Phe Ta (hàng gần): xoay chéo 3/4 (~38° về phía địch nhưng vẫn thấy rõ mặt đáng yêu thay vì chỉ thấy lưng)
const ENEMY_FACING_Y_DEG := 0.0
const PLAYER_FACING_Y_DEG := -38.0
# Hàng xa cần bù phối cảnh. Hàng gần chừa chỗ cho chỉ số của ô đối diện.
const GUARD_PLAYER_SCALE := 1.22
const GUARD_ENEMY_SCALE := 1.40

var creature_id: String = ""
var team: String = GameState.TEAM_PLAYER
var model_path: String = ""

var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _toon_materials: Array[ShaderMaterial] = []
var _base_scale: Vector3 = Vector3.ONE
var _base_rot_y_deg: float = 0.0
var _active_tween: Tween = null
var _flash_tween: Tween = null
var _is_dead: bool = false
var _is_pegasus := false
var _is_guard := false
var _soft_cel_cfg: Dictionary = {}

static var _shared_outline_mat: ShaderMaterial = null


func setup(p_creature: CreatureInstance, p_model_path: String, with_outline: bool = true) -> bool:
	clear_model()
	if p_creature == null or p_model_path.is_empty() or not ResourceLoader.exists(p_model_path):
		return false

	var packed := load(p_model_path) as PackedScene
	if packed == null:
		return false

	creature_id = p_creature.id
	team = p_creature.team
	model_path = p_model_path
	_is_dead = false

	_model_root = packed.instantiate() as Node3D
	if _model_root == null:
		return false

	# Tính tỷ lệ 3D dựa theo model_scale_level (1..40) sao cho cân đối, nổi bật trên bệ 3D
	var factor := p_creature.def.get_model_scale_factor() if p_creature.def != null else 1.0
	var s := clampf(1.18 + (factor - 1.0) * 0.38, 0.96, 1.95)
	_base_scale = Vector3.ONE * s
	_base_rot_y_deg = PLAYER_FACING_Y_DEG if team == GameState.TEAM_PLAYER else ENEMY_FACING_Y_DEG

	_is_pegasus = p_creature.def != null and p_creature.def.code == PEGASUS_CODE
	_is_guard = p_creature.def != null and p_creature.def.code == GUARD_CODE
	_soft_cel_cfg = SOFT_CEL_CONFIGS.get(p_creature.def.code, {}) if p_creature.def != null else {}
	if _is_guard:
		_base_scale *= GUARD_PLAYER_SCALE if team == GameState.TEAM_PLAYER else GUARD_ENEMY_SCALE
		_base_rot_y_deg = -26.0 if team == GameState.TEAM_PLAYER else ENEMY_FACING_Y_DEG
	if _is_pegasus:
		# Mẫu đứng đối xứng. Xoay hàng gần để thấy được mặt, cánh và đuôi.
		_base_rot_y_deg = -54.0 if team == GameState.TEAM_PLAYER else ENEMY_FACING_Y_DEG
	if not _soft_cel_cfg.is_empty():
		_base_rot_y_deg = float(_soft_cel_cfg["player_rot_y"]) if team == GameState.TEAM_PLAYER else ENEMY_FACING_Y_DEG
	_model_root.scale = _base_scale
	_model_root.rotation_degrees = Vector3(0.0, _base_rot_y_deg, 0.0)
	add_child(_model_root)

	_apply_creature_toon_materials(_model_root, with_outline and not _is_guard)
	_anim_player = _find_animation_player(_model_root)
	_configure_animations()
	play_idle()
	return true


func clear_model() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	_anim_player = null
	_toon_materials.clear()
	creature_id = ""
	model_path = ""


func has_model() -> bool:
	return _model_root != null and is_instance_valid(_model_root)


func get_pad_depth_offset() -> float:
	# Đứng giữa ô để chóp kẹo không che chỉ số của quân phía sau.
	if _is_guard and team == GameState.TEAM_PLAYER:
		return 0.0
	return -get_footprint_radius()


func get_footprint_radius() -> float:
	if _is_guard and has_model():
		return 0.228 * _base_scale.x
	if not _soft_cel_cfg.is_empty() and has_model():
		return float(_soft_cel_cfg["footprint_radius"]) * _base_scale.x
	# Bán kính tính từ tâm bánh đến vành ngoài móng (77 đơn vị trong mẫu).
	return 0.42 * _base_scale.x if _is_pegasus and has_model() else 0.0


func get_animation_names() -> PackedStringArray:
	if _anim_player == null:
		return PackedStringArray()
	return _anim_player.get_animation_list()


func _configure_animations() -> void:
	if _anim_player == null:
		return
	var idle_anim := _resolve_clip_name("Idle")
	if not idle_anim.is_empty():
		var a := _anim_player.get_animation(idle_anim)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
	if not _anim_player.animation_finished.is_connected(_on_anim_finished):
		_anim_player.animation_finished.connect(_on_anim_finished)


func _resolve_clip_name(wanted: String) -> String:
	if _anim_player == null:
		return ""
	if _anim_player.has_animation(wanted):
		return wanted
	var low := wanted.to_lower()
	for n in _anim_player.get_animation_list():
		if str(n).to_lower() == low or str(n).to_lower().begins_with(low):
			return str(n)
	return ""


func play_idle() -> void:
	if _is_dead or _anim_player == null:
		return
	var clip := _resolve_clip_name("Idle")
	if not clip.is_empty():
		_anim_player.play(clip, 0.15)


func _on_anim_finished(anim_name: StringName) -> void:
	if _is_dead:
		return
	if str(anim_name).to_lower() != "idle":
		play_idle()


func play_summon_anim() -> void:
	if not has_model():
		return
	var clip := _resolve_clip_name("Summon")
	if _anim_player != null and not clip.is_empty():
		_anim_player.play(clip, 0.05)


func play_attack_anim(lunge_world_offset: Vector3) -> void:
	if not has_model():
		return
	var clip := _resolve_clip_name("Attack")
	if _anim_player != null and not clip.is_empty():
		_anim_player.play(clip, 0.06)
	# Kết hợp lao thật trong không gian 3D hướng về ô đối diện rồi bật về bệ
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var lunge_dir := lunge_world_offset * 0.45
	_active_tween = create_tween()
	_active_tween.tween_property(_model_root, "position", lunge_dir, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_active_tween.tween_property(_model_root, "position", Vector3.ZERO, 0.26).set_ease(Tween.EASE_IN_OUT)


func play_skill_anim() -> void:
	if not has_model():
		return
	var clip := _resolve_clip_name("Skill")
	if _anim_player != null and not clip.is_empty():
		_anim_player.play(clip, 0.08)
	_flash(Color(1.0, 0.90, 0.35), 0.55, 0.42)


func play_buff_anim(accent: Color = Color(0.45, 1.0, 0.60)) -> void:
	if not has_model():
		return
	_flash(accent, 0.48, 0.36)
	var clip := _resolve_clip_name("Buff")
	if not clip.is_empty():
		_anim_player.play(clip, 0.05)
		return
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.tween_property(_model_root, "scale", _base_scale * Vector3(1.12, 1.15, 1.12), 0.14).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(_model_root, "scale", _base_scale, 0.20).set_ease(Tween.EASE_OUT)


func play_hit_anim() -> void:
	if not has_model():
		return
	var clip := _resolve_clip_name("Hit")
	if _anim_player != null and not clip.is_empty():
		_anim_player.play(clip, 0.04)
	_flash(Color(1.0, 0.32, 0.28), 0.72, 0.26)


func play_death_anim() -> void:
	if not has_model():
		return
	_is_dead = true
	var clip := _resolve_clip_name("Death")
	if _anim_player != null and not clip.is_empty():
		_anim_player.play(clip, 0.05)
	_flash(Color(1.0, 1.0, 1.0), 0.60, 0.32)


func _flash(col: Color, peak: float, dur: float) -> void:
	if _toon_materials.is_empty() or not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	for m in _toon_materials:
		m.set_shader_parameter("flash_color", col)
		m.set_shader_parameter("flash_amount", peak)
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(v: float):
		for m in _toon_materials:
			m.set_shader_parameter("flash_amount", v)
	, peak, 0.0, dur)


func _apply_creature_toon_materials(node: Node, with_outline: bool) -> void:
	if with_outline and _shared_outline_mat == null:
		_shared_outline_mat = ShaderMaterial.new()
		_shared_outline_mat.shader = SHADER_OUTLINE
		_shared_outline_mat.set_shader_parameter("outline_color", Color(0.24, 0.12, 0.16))
		_shared_outline_mat.set_shader_parameter("outline_width", 0.016)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				if _is_pegasus:
					var glaze := ShaderMaterial.new()
					glaze.shader = SHADER_PEGASUS
					if with_outline:
						var ink := _shared_outline_mat.duplicate() as ShaderMaterial
						ink.set_shader_parameter("outline_width", 0.0045)
						ink.set_shader_parameter("outline_color", Color(0.39, 0.19, 0.18))
						glaze.next_pass = ink
					mi.set_surface_override_material(s, glaze)
					_toon_materials.append(glaze)
					continue
				if not _soft_cel_cfg.is_empty():
					var cel := ShaderMaterial.new()
					cel.shader = SHADER_SWABLU
					cel.set_shader_parameter("use_colors", true)
					cel.set_shader_parameter("material_rgb", Vector3.ONE)
					var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
					if base != null and base.albedo_texture != null:
						cel.set_shader_parameter("pattern", base.albedo_texture)
					if with_outline:
						var ink := ShaderMaterial.new()
						ink.shader = SHADER_SWABLU_INK
						ink.set_shader_parameter("use_colors", true)
						ink.set_shader_parameter("material_rgb", Vector3.ONE)
						ink.set_shader_parameter("outline_width", float(_soft_cel_cfg["outline_width"]))
						cel.next_pass = ink
					mi.set_surface_override_material(s, cel)
					_toon_materials.append(cel)
					continue
				var orig := mi.mesh.surface_get_material(s)
				if _is_guard:
					var guard_mat := ShaderMaterial.new()
					guard_mat.shader = SHADER_GUARD
					if orig is BaseMaterial3D:
						var rgb := (orig as BaseMaterial3D).albedo_color.srgb_to_linear()
						guard_mat.set_shader_parameter("material_rgb", Vector3(rgb.r, rgb.g, rgb.b))
					mi.set_surface_override_material(s, guard_mat)
					_toon_materials.append(guard_mat)
					continue
				var col := Color(1.0, 0.82, 0.88)
				var em_boost := 0.0
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					col = bm.albedo_color.darkened(0.22)
					if bm.emission_enabled:
						em_boost = clampf(bm.emission_energy_multiplier, 0.0, 1.0)
				var tmat := ShaderMaterial.new()
				tmat.shader = SHADER_CREATURE_TOON
				tmat.set_shader_parameter("albedo_color", col)
				tmat.set_shader_parameter("emission_boost", em_boost)
				if with_outline and _shared_outline_mat != null:
					tmat.next_pass = _shared_outline_mat
				mi.set_surface_override_material(s, tmat)
				_toon_materials.append(tmat)
	for ch in node.get_children():
		_apply_creature_toon_materials(ch, with_outline)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_animation_player(ch)
		if found != null:
			return found
	return null

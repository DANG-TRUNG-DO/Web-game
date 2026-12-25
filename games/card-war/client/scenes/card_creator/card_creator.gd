extends Control

## Công cụ Tạo & Sửa Thẻ Bài (Card Creator) — Tiếng Việt 100%.
## - Mã thẻ tự động sinh (không cần nhập tay).
## - Tách riêng: Ảnh Model (tự động tách nền để đưa lên sân) & Ảnh trên Card (dùng theo Model hoặc tự import riêng).
## - Hỗ trợ Sửa thẻ đã lưu, Preview Model (Idle/Attack/Hit), xuất PNG & JSON.

const CUSTOM_ART_DIR := "user://custom_art"

var _session: GameSession
var _api: ApiClient
var _editing_code: String = "" # Rỗng = tạo mới; Có giá trị = đang sửa thẻ (cả thẻ khởi tạo lẫn tự tạo)
var _editing_creature_code: String = ""
var _list_filter_mode: String = "ALL" # "ALL" | "DEFAULT" | "CUSTOM"

# Form chung
var _name_edit: LineEdit
var _type_opt: OptionButton
var _rarity_opt: OptionButton
var _desc_edit: TextEdit
var _status_lbl: Label
var _save_btn: Button
var _new_mode_btn: Button

# Ảnh Minh Họa Trên Mặt Thẻ (Card Artwork)
var _card_use_model_art_chk: CheckBox
var _card_art_path_edit: LineEdit
var _card_pick_btn: Button
var _card_clear_btn: Button
var _card_art_transform_row: HBoxContainer
var _card_zoom_slider: HSlider
var _card_zoom_lbl: Label
var _raw_card_image: Image = null
var _card_art_flip_h: bool = false
var _card_art_flip_v: bool = false
var _card_art_rot_deg: int = 0
var _card_art_zoom: float = 1.0

# Nhóm Quái vật & Ảnh Tách Nền Tạo Model
var _creature_box: VBoxContainer
var _faction_opt: OptionButton
var _sprite_opt: OptionButton
var _sprite_choices: Array[Dictionary] = []
var _model_art_row: HBoxContainer
var _model_bg_row: HBoxContainer
var _model_bg_detail_row: HBoxContainer
var _model_wand_row: HBoxContainer
var _model_art_path_edit: LineEdit
var _auto_bg_chk: CheckBox
var _bg_mode_opt: OptionButton
var _bg_tol_slider: HSlider
var _bg_tol_lbl: Label
var _bg_wand_open_btn: Button
var _bg_wand_undo_btn: Button
var _bg_wand_reset_btn: Button
var _bg_wand_count_lbl: Label
var _raw_model_image: Image = null
var _processed_model_image: Image = null
var _bg_wand_points: Array[Vector2] = []
var _last_bg_crop_rect: Rect2i = Rect2i()
var _last_bg_base_size: Vector2i = Vector2i.ZERO
var _wand_overlay: ColorRect
var _wand_canvas: _MagicWandCanvas
var _wand_tol_slider: HSlider
var _wand_tol_lbl: Label
var _wand_undo_btn: Button
var _wand_reset_btn: Button
var _wand_hint_lbl: Label

var _archetype_opt: OptionButton
var _random_stats_btn: Button
var _hp_spin: SpinBox
var _atk_spin: SpinBox
var _def_spin: SpinBox
var _budget_lbl: Label
var _stat_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _model_scale_slider: HSlider
var _model_scale_lbl: Label
var _anim_idle_opt: OptionButton
var _anim_attack_opt: OptionButton
var _anim_hit_opt: OptionButton
var _anim_death_opt: OptionButton
var _anim_skill_ready_opt: OptionButton
var _anim_skill_cast_opt: OptionButton
var _anim_summon_opt: OptionButton
var _anim_buff_opt: OptionButton
var _passive_opt: OptionButton
var _passive_name_edit: LineEdit
var _passive_desc_edit: LineEdit
var _custom_passive_box: VBoxContainer
var _ps_trigger_opt: OptionButton
var _ps_effect_opt: OptionButton
var _ps_target_opt: OptionButton
var _ps_hp_wrap: Dictionary = {}
var _ps_max_hp_wrap: Dictionary = {}
var _ps_atk_wrap: Dictionary = {}
var _ps_def_wrap: Dictionary = {}
var _ps_turns_wrap: Dictionary = {}
var _ps_charges_wrap: Dictionary = {}
var _ps_dur_mode_opt: OptionButton
var _ps_pierce_chk: CheckBox
var _ps_status_opt: OptionButton
var _ps_status_turns_wrap: Dictionary = {}
var _ps_status_val_wrap: Dictionary = {}

var _skill_opt: OptionButton
var _skill_name_edit: LineEdit
var _skill_desc_edit: LineEdit
var _skill_cond_opt: OptionButton
var _custom_skill_box: VBoxContainer
var _sk_usage_opt: OptionButton
var _sk_cooldown_wrap: Dictionary = {}
var _sk_cond_opt: OptionButton
var _sk_cond_val_wrap: Dictionary = {}
var _sk_effect_opt: OptionButton
var _sk_target_opt: OptionButton
var _sk_hp_wrap: Dictionary = {}
var _sk_max_hp_wrap: Dictionary = {}
var _sk_atk_wrap: Dictionary = {}
var _sk_def_wrap: Dictionary = {}
var _sk_pierce_chk: CheckBox
var _sk_dur_mode_opt: OptionButton
var _sk_turns_wrap: Dictionary = {}
var _sk_charges_wrap: Dictionary = {}
var _sk_status_opt: OptionButton
var _sk_status_turns_wrap: Dictionary = {}
var _sk_status_val_wrap: Dictionary = {}

# Nhóm Bài phép (Spell Engine v2)
var _spell_box: VBoxContainer
var _sp_preset_opt: OptionButton
var _sp_cond_type_opt: OptionButton
var _sp_cond_val_wrap: Dictionary = {}
var _sp_cond_faction_opt: OptionButton
var _sp_vfx_opt: OptionButton
var _sp_t0_opt: OptionButton
var _sp_t1_opt: OptionButton
var _sp_t1_distinct_chk: CheckBox
var _sp_add_step_btn: Button
var _spell_steps_container: VBoxContainer
var _spell_steps_data: Array[Dictionary] = []
var _suppress_spell_sync: bool = false

# Xem trước & Danh sách thẻ đã tạo
var _preview_holder: Control
var _preview_card: CardUI
var _preview_model_host: CreatureModelHost
var _preview_anim_token: int = 0
var _preview_mode: String = "CARD" # "CARD" | "MODEL"
var _pv_test_flow: HFlowContainer
var _btn_pv_card: Button
var _btn_pv_model: Button
var _btn_test_atk: Button
var _btn_test_hit: Button
var _btn_test_death: Button
var _btn_test_skill_ready: Button
var _btn_test_skill_cast: Button
var _btn_test_summon: Button
var _btn_test_buff: Button
var _saved_list_box: VBoxContainer

var _file_dialog: FileDialog
var _file_dialog_target: String = "MODEL" # "MODEL" | "CARD"
var _export_png_dialog: FileDialog
var _web_file_js_cb: JavaScriptObject

const FACTIONS := ["NGÔ", "LỬA", "ĐẦM LẦY", "ĐỒNG BẰNG", "NƯỚC", "KẸO"]
const RARITIES := ["THƯỜNG", "HIẾM", "SỬ THI", "HUYỀN THOẠI", "THẦN THOẠI"]
const RARITY_LABELS := [
	"THƯỜNG (1★)",
	"HIẾM (2★)",
	"SỬ THI (3★)",
	"HUYỀN THOẠI (4★)",
	"THẦN THOẠI (5★)",
]
const STAT_WEIGHT_HP := 1
const STAT_WEIGHT_ATK := 3
const STAT_WEIGHT_DEF := 4
const STAT_BUDGET_TOLERANCE := 3
const CREATURE_ARCHETYPES: Array[Dictionary] = [
	{
		"code": "BALANCED",
		"label": "Cân bằng (Balanced)",
		"tiers": {
			1: {"budget": 100, "hp": [40, 45], "atk": [10, 12], "def": [5, 6]},
			2: {"budget": 118, "hp": [47, 53], "atk": [12, 14], "def": [6, 8]},
			3: {"budget": 140, "hp": [56, 63], "atk": [15, 17], "def": [7, 9]},
			4: {"budget": 165, "hp": [66, 74], "atk": [18, 20], "def": [8, 11]},
			5: {"budget": 195, "hp": [78, 88], "atk": [21, 24], "def": [10, 13]},
		},
	},
	{
		"code": "STRIKER",
		"label": "Tấn công (Striker)",
		"tiers": {
			1: {"budget": 100, "hp": [28, 34], "atk": [17, 20], "def": [2, 4]},
			2: {"budget": 118, "hp": [34, 40], "atk": [20, 24], "def": [3, 4]},
			3: {"budget": 140, "hp": [40, 48], "atk": [24, 28], "def": [3, 5]},
			4: {"budget": 165, "hp": [47, 56], "atk": [29, 33], "def": [4, 6]},
			5: {"budget": 195, "hp": [56, 66], "atk": [34, 39], "def": [5, 7]},
		},
	},
	{
		"code": "TANK",
		"label": "Phòng thủ giáp dày (Tank)",
		"tiers": {
			1: {"budget": 100, "hp": [38, 44], "atk": [5, 7], "def": [9, 11]},
			2: {"budget": 118, "hp": [45, 52], "atk": [6, 8], "def": [11, 13]},
			3: {"budget": 140, "hp": [53, 62], "atk": [7, 10], "def": [13, 15]},
			4: {"budget": 165, "hp": [63, 73], "atk": [9, 12], "def": [15, 18]},
			5: {"budget": 195, "hp": [74, 86], "atk": [10, 14], "def": [18, 21]},
		},
	},
	{
		"code": "HP_TANK",
		"label": "Nhiều máu (HP-Tank)",
		"tiers": {
			1: {"budget": 100, "hp": [55, 65], "atk": [7, 9], "def": [3, 4]},
			2: {"budget": 118, "hp": [65, 76], "atk": [8, 11], "def": [3, 5]},
			3: {"budget": 140, "hp": [78, 90], "atk": [9, 13], "def": [4, 6]},
			4: {"budget": 165, "hp": [92, 106], "atk": [11, 15], "def": [5, 7]},
			5: {"budget": 195, "hp": [108, 126], "atk": [13, 18], "def": [6, 8]},
		},
	},
	{
		"code": "BRUISER",
		"label": "Đấu sĩ (Bruiser)",
		"tiers": {
			1: {"budget": 100, "hp": [44, 50], "atk": [12, 15], "def": [3, 4]},
			2: {"budget": 118, "hp": [52, 59], "atk": [14, 17], "def": [3, 5]},
			3: {"budget": 140, "hp": [62, 70], "atk": [17, 21], "def": [4, 6]},
			4: {"budget": 165, "hp": [73, 82], "atk": [20, 24], "def": [4, 7]},
			5: {"budget": 195, "hp": [86, 98], "atk": [23, 28], "def": [5, 8]},
		},
	},
	{
		"code": "SUPPORT",
		"label": "Hỗ trợ (Support -10%)",
		"tiers": {
			1: {"budget": 90, "hp": [38, 43], "atk": [7, 9], "def": [6, 7]},
			2: {"budget": 106, "hp": [45, 51], "atk": [8, 11], "def": [7, 8]},
			3: {"budget": 126, "hp": [53, 60], "atk": [10, 13], "def": [8, 10]},
			4: {"budget": 149, "hp": [63, 71], "atk": [12, 15], "def": [9, 12]},
			5: {"budget": 176, "hp": [74, 84], "atk": [14, 18], "def": [11, 14]},
		},
	},
	{
		"code": "GLASS_CANNON",
		"label": "[Cực đoan] Siêu Tấn công (Glass Cannon)",
		"tiers": {
			1: {"budget": 100, "hp": [16, 20], "atk": [25, 27], "def": [0, 2]},
			2: {"budget": 118, "hp": [19, 24], "atk": [29, 32], "def": [0, 2]},
			3: {"budget": 140, "hp": [23, 28], "atk": [35, 38], "def": [1, 2]},
			4: {"budget": 165, "hp": [27, 33], "atk": [41, 45], "def": [1, 3]},
			5: {"budget": 195, "hp": [32, 39], "atk": [48, 53], "def": [1, 3]},
		},
	},
	{
		"code": "COLOSSUS",
		"label": "[Cực đoan] Siêu Nhiều máu (Colossus)",
		"tiers": {
			1: {"budget": 100, "hp": [76, 84], "atk": [4, 6], "def": [0, 2]},
			2: {"budget": 118, "hp": [90, 99], "atk": [5, 7], "def": [0, 2]},
			3: {"budget": 140, "hp": [108, 118], "atk": [6, 8], "def": [1, 2]},
			4: {"budget": 165, "hp": [126, 138], "atk": [7, 10], "def": [1, 3]},
			5: {"budget": 195, "hp": [150, 164], "atk": [9, 12], "def": [1, 3]},
		},
	},
	{
		"code": "FORTRESS",
		"label": "[Cực đoan] Siêu Phòng thủ (Fortress)",
		"tiers": {
			1: {"budget": 100, "hp": [23, 29], "atk": [3, 4], "def": [15, 17]},
			2: {"budget": 118, "hp": [27, 34], "atk": [3, 5], "def": [18, 20]},
			3: {"budget": 140, "hp": [32, 40], "atk": [4, 6], "def": [21, 24]},
			4: {"budget": 165, "hp": [38, 47], "atk": [5, 7], "def": [25, 28]},
			5: {"budget": 195, "hp": [46, 56], "atk": [6, 8], "def": [30, 33]},
		},
	},
]
const SPRITE_KEYS := [
	{"code": "corn_knight", "label": "Hiệp Sĩ Bắp"},
	{"code": "flame_imp", "label": "Tiểu Quỷ Lửa"},
	{"code": "swamp_toad", "label": "Ếch Đầm Lầy"},
	{"code": "plains_pup", "label": "Cún Cỏ Ba Lá"},
	{"code": "flame_drake", "label": "Hỏa Long"},
]
const PASSIVES := [
	{"code": "NONE", "name": "Không có Nội tại", "desc": ""},
	{"code": "TOUGH_HUSK", "name": "Vỏ Giáp Cứng", "desc": "Khi đặt xuống tăng +8 HP tối đa và miễn nhiễm Thiêu Đốt."},
	{"code": "BLAZING_AURA", "name": "Hào Quang Lửa", "desc": "Khi đặt xuống tăng +2 ATK và kháng Độc."},
	{"code": "VENOM_SKIN", "name": "Da Độc", "desc": "Kháng Độc; kẻ đánh trực diện bị Trúng Độc (3 ST, 2 lượt)."},
	{"code": "PACK_SPIRIT", "name": "Tinh Thần Bầy Đàn", "desc": "Hồi 4 HP và +2 ATK cho đồng minh Land bên cạnh."},
	{"code": "PYRO_SCALE", "name": "Vảy Rồng Lửa", "desc": "Tăng +3 ATK, +2 DEF và miễn nhiễm mọi hiệu ứng."},
	{"code": "CUSTOM_PASSIVE", "name": "★ Tùy chỉnh Nội tại...", "desc": "Tự thiết lập điều kiện kích hoạt, hiệu ứng và mục tiêu."},
]
const SKILLS := [
	{"code": "NONE", "name": "Không có Kĩ năng", "desc": "", "cond": "ALWAYS"},
	{"code": "SHIELD_BASH", "name": "Húc Giáp", "desc": "Tăng +4 ATK trong lượt này.", "cond": "ALWAYS"},
	{"code": "EMBER_SPARK", "name": "Tia Lửa Đốt", "desc": "Gây Thiêu Đốt (4/lượt, 2 lượt) lên địch đối diện.", "cond": "NEED_OPPOSITE_ENEMY"},
	{"code": "TOXIC_SPIT", "name": "Phun Độc", "desc": "Gây 6 ST xuyên giáp & Độc lên địch đối diện.", "cond": "LOW_HP_70"},
	{"code": "HOWL_HEAL", "name": "Tiếng Hú Hồi Phục", "desc": "Hồi 6 HP cho toàn bộ đồng minh.", "cond": "NEED_ALLY"},
	{"code": "DRAGON_ROAR", "name": "Long Hống", "desc": "+5 ATK vĩnh viễn và gây 6 ST toàn bộ địch.", "cond": "ONCE_PER_MATCH"},
	{"code": "CUSTOM_SKILL", "name": "★ Tùy chỉnh Kĩ năng...", "desc": "Tự thiết lập loại kĩ năng, chọn mục tiêu và thông số.", "cond": "ALWAYS"},
]
const SKILL_EFFECT_TYPES := [
	{"code": "DAMAGE_DEBUFF", "label": "Gây sát thương / Giảm chỉ số / Hiệu ứng"},
	{"code": "BUFF", "label": "Buff chỉ số (Hồi HP / MaxHP / ATK / DEF)"},
	{"code": "DAMAGE_IMMUNE", "label": "Miễn sát thương N lần tới"},
	{"code": "SPELL_IMMUNE", "label": "Kháng phép & Kĩ năng địch"},
	{"code": "SKILL_LOCK", "label": "Khóa kĩ năng đối thủ"},
]
const SKILL_USAGE_MODES := [
	{"code": "COOLDOWN", "label": "Dùng lại sau hồi chiêu"},
	{"code": "ONCE_PER_MATCH", "label": "Chỉ dùng 1 lần / trận"},
]
const CUSTOM_SKILL_CONDS := [
	{"code": "NONE", "label": "Luôn dùng được"},
	{"code": "HP_BELOW_PCT", "label": "Khi HP dưới X%"},
	{"code": "MIN_ALLIES", "label": "Cần ít nhất X đồng minh khác"},
	{"code": "NEED_OPPOSITE_ENEMY", "label": "Cần có quái địch đối diện"},
	{"code": "FROM_TURN", "label": "Chỉ dùng từ Lượt X trở đi"},
]
const SKILL_STATUS_OPTIONS := [
	{"code": "", "label": "Không có hiệu ứng"},
	{"code": "BURN", "label": "Thiêu Đốt (BURN)"},
	{"code": "POISON", "label": "Độc (POISON)"},
	{"code": "WET", "label": "Ướt (WET)"},
	{"code": "CHILL", "label": "Giá Lạnh (CHILL)"},
	{"code": "SHOCK", "label": "Nhiễm Điện (SHOCK)"},
	{"code": "REGEN", "label": "Hồi Phục (REGEN)"},
	{"code": "STUN", "label": "Choáng (STUN)"},
	{"code": "DISARM", "label": "Cấm Đánh (DISARM)"},
	{"code": "SKILL_LOCK", "label": "Khóa KN (SKILL_LOCK)"},
	{"code": "SILENCE", "label": "Câm Lặng (SILENCE)"},
	{"code": "ROOT", "label": "Trói Chân (ROOT)"},
	{"code": "ANTI_HEAL", "label": "Cấm Hồi (ANTI_HEAL)"},
	{"code": "VULNERABLE", "label": "Trọng Thương (VULNERABLE)"},
	{"code": "FORTIFY", "label": "Kiên Cố (FORTIFY)"},
]
const SKILL_TARGET_MODES := [
	{"code": "MANUAL_ENEMY", "label": "[Tự chọn] 1 Quái địch", "group": "ENEMY"},
	{"code": "MANUAL_ALLY", "label": "[Tự chọn] 1 Quái phe ta", "group": "ALLY"},
	{"code": "MANUAL_ANY", "label": "[Tự chọn] Bất kỳ quái nào", "group": "ANY"},
	{"code": "SELF", "label": "[Vị trí] Bản thân", "group": "ALLY"},
	{"code": "TARGET_OF_EVENT", "label": "[Sự kiện] Kẻ vừa đánh / Mục tiêu bị đánh", "group": "EVENT"},
	{"code": "OPPOSITE_ENEMY", "label": "[Vị trí] Quái địch đối diện", "group": "ENEMY"},
	{"code": "LEFT_ALLY", "label": "[Vị trí] Lá bên trái", "group": "ALLY"},
	{"code": "RIGHT_ALLY", "label": "[Vị trí] Lá bên phải", "group": "ALLY"},
	{"code": "ADJACENT_ALLIES", "label": "[Vị trí] 2 lá trái & phải", "group": "ALLY"},
	{"code": "ALL_ENEMIES", "label": "[Vị trí] Toàn bộ quái địch", "group": "ENEMY"},
	{"code": "ALL_ALLIES", "label": "[Vị trí] Toàn bộ phe ta", "group": "ALLY"},
	{"code": "ENEMY_HERO", "label": "[Vị trí] Chủ tướng địch", "group": "HERO"},
	{"code": "LOWEST_HP_ALLY", "label": "[Chỉ số] Phe ta HP thấp nhất", "group": "ALLY"},
	{"code": "LOWEST_ATK_ALLY", "label": "[Chỉ số] Phe ta ATK thấp nhất", "group": "ALLY"},
	{"code": "LOWEST_DEF_ALLY", "label": "[Chỉ số] Phe ta DEF thấp nhất", "group": "ALLY"},
	{"code": "LOWEST_HP_ENEMY", "label": "[Chỉ số] Địch HP thấp nhất", "group": "ENEMY"},
	{"code": "HIGHEST_ATK_ENEMY", "label": "[Chỉ số] Địch ATK cao nhất", "group": "ENEMY"},
	{"code": "LOWEST_DEF_ENEMY", "label": "[Chỉ số] Địch DEF thấp nhất", "group": "ENEMY"},
]
const PASSIVE_TRIGGERS := [
	{"code": "ON_SUMMON", "label": "Khi vừa triệu hồi (khóa sau đặt)"},
	{"code": "ON_TURN_START", "label": "Đầu mỗi lượt"},
	{"code": "ON_ATTACK", "label": "Khi tấn công"},
	{"code": "ON_HIT", "label": "Khi chịu đòn"},
	{"code": "ON_DEATH", "label": "Khi bị phá hủy"},
]
const IMMUNE_DURATION_MODES := [
	{"code": "TURNS", "label": "Theo N lượt"},
	{"code": "HITS", "label": "Theo N lần tác động"},
]
const SKILL_CONDS := [
	{"code": "ALWAYS", "label": "Luôn kích hoạt được"},
	{"code": "LOW_HP_70", "label": "Khi HP dưới 70%"},
	{"code": "NEED_ALLY", "label": "Cần có đồng minh khác trên sân"},
	{"code": "NEED_OPPOSITE_ENEMY", "label": "Cần có quái địch đối diện"},
	{"code": "ONCE_PER_MATCH", "label": "Chỉ dùng 1 lần mỗi trận"},
]
const SPELL_VFX_OPTS := [
	{"code": "ARCANE", "label": "Ma Pháp (Tím)"},
	{"code": "FIRE", "label": "Hỏa Diễm (Đỏ/Cam)"},
	{"code": "POISON", "label": "Độc Dược (Xanh Lục)"},
	{"code": "LIGHTNING", "label": "Lôi Điện (Vàng)"},
	{"code": "HOLY", "label": "Thánh Quang (Xanh Ngọc)"},
	{"code": "SHADOW", "label": "Hắc Ám (Tím Đậm)"},
	{"code": "ICE", "label": "Băng Giá (Xanh Băng)"},
]
const SPELL_CONDS := [
	{"code": "NONE", "label": "Không điều kiện"},
	{"code": "FROM_TURN", "label": "Từ lượt X trở đi"},
	{"code": "MIN_ALLIES", "label": "Có ít nhất X đồng minh"},
	{"code": "HAS_FACTION", "label": "Có đồng minh thuộc Hệ"},
	{"code": "HERO_HP_BELOW_PCT", "label": "HP Chủ Tướng dưới X%"},
]
const SPELL_SLOT_OPTS := [
	{"code": "NONE", "label": "Không chọn thủ công"},
	{"code": "ENEMY_CREATURE", "label": "1 Quái Địch"},
	{"code": "ALLY_CREATURE", "label": "1 Đồng Minh"},
	{"code": "ANY_CREATURE", "label": "1 Quái Bất Kỳ"},
	{"code": "ENEMY_LAND", "label": "1 Ô Đất Địch"},
	{"code": "ALLY_LAND", "label": "1 Ô Đất Ta"},
	{"code": "ANY_LAND", "label": "1 Ô Đất Bất Kỳ"},
]
const SPELL_FACTION_OPTS := [
	{"code": "CORN", "label": "NGÔ"},
	{"code": "FLAME", "label": "LỬA"},
	{"code": "SWAMP", "label": "ĐẦM LẦY"},
	{"code": "PLAINS", "label": "ĐỒNG BẰNG"},
	{"code": "WATER", "label": "NƯỚC"},
	{"code": "CANDY", "label": "KẸO"},
]
const SPELL_ROLES := [
	{"code": "EFFECT", "label": "Tác động (EFFECT)"},
	{"code": "COST", "label": "Trả giá (COST)"},
]
const SPELL_RUN_IFS := [
	{"code": "ALWAYS", "label": "Luôn chạy"},
	{"code": "ON_HIT", "label": "Nếu đã gây ST"},
	{"code": "ON_KILL", "label": "Nếu đã hạ gục"},
]
const SPELL_EFFECT_LABELS := {
	"PAY_HERO_HP": "Trừ HP Chủ Tướng",
	"SACRIFICE_ALLY": "Hiến tế đồng minh",
	"DAMAGE": "Gây sát thương (quái)",
	"DAMAGE_HERO": "Gây sát thương (Tướng)",
	"EXECUTE": "Kết liễu theo %HP",
	"HEAL": "Hồi HP (quái)",
	"HEAL_HERO": "Hồi HP (Tướng)",
	"STAT_BUFF": "Tăng chỉ số (Buff)",
	"STAT_DEBUFF": "Giảm/Đặt chỉ số (Debuff)",
	"APPLY_STATUS": "Gây trạng thái (StatusRegistry)",
	"CLEANSE": "Thanh tẩy hiệu ứng xấu",
	"DISPEL": "Xóa buff (xuyên kháng phép)",
	"MODIFY_COOLDOWN": "Đổi hồi chiêu kĩ năng",
	"BOUNCE": "Đẩy quái về tay",
	"DRAW": "Rút bài",
	"APPLY_LAND_STATUS": "Gây hiệu ứng Ô Đất",
	"CLEAR_LAND_STATUS": "Xóa hiệu ứng Ô Đất",
	"SWAP_LAND": "Đổi vị trí 2 Ô Đất",
	"REVIVE": "Hồi sinh quái từ Mộ",
	"REVEAL_ZONE": "Soi bài trên tay địch",
	"PEEK_AND_DISCARD": "Xem tay địch & loại 1 lá",
	"SEARCH_DECK": "Tìm & rút 1 lá từ bộ bài",
}
const SPELL_TARGET_LABELS := {
	"T0": "Mục tiêu T0",
	"T1": "Mục tiêu T1",
	"ADJACENT_TO_T0": "2 ô cạnh T0",
	"ALL_ENEMIES": "Tất cả quái địch",
	"ALL_ALLIES": "Tất cả đồng minh",
	"ALL_CREATURES": "Toàn bộ quái trên sân",
	"ALL_ENEMY_LANDS": "5 Ô Đất địch",
	"ALL_ALLY_LANDS": "5 Ô Đất phe ta",
	"ALL_LANDS": "Toàn bộ 10 Ô Đất",
	"FACTION_ALLIES": "Đồng minh theo Hệ",
	"FACTION_ENEMIES": "Địch theo Hệ",
	"LOWEST_HP_ALLY": "Đồng minh HP thấp nhất",
	"LOWEST_ATK_ALLY": "Đồng minh ATK thấp nhất",
	"LOWEST_DEF_ALLY": "Đồng minh DEF thấp nhất",
	"HIGHEST_ATK_ALLY": "Đồng minh ATK cao nhất",
	"LOWEST_HP_ENEMY": "Địch HP thấp nhất",
	"HIGHEST_ATK_ENEMY": "Địch ATK cao nhất",
	"LOWEST_DEF_ENEMY": "Địch DEF thấp nhất",
	"ENEMY_HERO": "Chủ Tướng địch",
	"SELF_HERO": "Chủ Tướng ta",
	"SELF_PLAYER": "Bản thân (Rút bài)",
}
const SPELL_LAND_STATUS_OPTS := [
	{"code": "LAND_SEAL", "label": "Phong Ấn — cấm đặt quái (LAND_SEAL)"},
	{"code": "LAND_HAZARD", "label": "Đất Độc — ST đầu lượt (LAND_HAZARD)"},
	{"code": "BURN", "label": "Thiêu Đốt — nguyên tố Lửa, lây lên quái (BURN)"},
	{"code": "POISON", "label": "Độc — nguyên tố Độc, lây lên quái (POISON)"},
	{"code": "WET", "label": "Ướt — nguyên tố Nước, chất dẫn phản ứng (WET)"},
	{"code": "CHILL", "label": "Giá Lạnh — nguyên tố Băng, giảm ATK (CHILL)"},
	{"code": "SHOCK", "label": "Nhiễm Điện — nguyên tố Sét, DoT & +1 CD (SHOCK)"},
	{"code": "LAND_BLESSING", "label": "Thánh Địa — aura chỉ số (LAND_BLESSING)"},
]
const SPELL_LAND_CLEAR_OPTS := [
	{"code": "", "label": "Tất cả hiệu ứng đất"},
	{"code": "DEBUFF", "label": "Hiệu ứng xấu (Phong Ấn, Đất Độc & Nguyên tố xấu)"},
	{"code": "ELEMENTAL", "label": "Nhóm Nguyên tố (Lửa, Độc, Nước, Băng, Sét)"},
	{"code": "BUFF", "label": "Thánh Địa (Buff đất)"},
	{"code": "LAND_SEAL", "label": "Chỉ Phong Ấn"},
	{"code": "LAND_HAZARD", "label": "Chỉ Đất Độc"},
	{"code": "BURN", "label": "Chỉ Thiêu Đốt"},
	{"code": "POISON", "label": "Chỉ Độc"},
	{"code": "WET", "label": "Chỉ Ướt"},
	{"code": "CHILL", "label": "Chỉ Giá Lạnh"},
	{"code": "SHOCK", "label": "Chỉ Nhiễm Điện"},
	{"code": "LAND_BLESSING", "label": "Chỉ Thánh Địa"},
]
const SPELL_TAG_OPTS := [
	{"code": "", "label": "Tất cả"},
	{"code": "ELEMENTAL", "label": "Nguyên tố (Lửa, Độc, Nước, Băng, Sét)"},
	{"code": "DOT", "label": "DOT (Sát thương theo lượt)"},
	{"code": "CROWD_CONTROL", "label": "Khống chế (CC)"},
	{"code": "IMMUNITY", "label": "Miễn nhiễm / Kháng"},
	{"code": "HEAL_BLOCK", "label": "Cấm hồi máu"},
	{"code": "DAMAGE_AMP", "label": "Tăng ST nhận vào"},
	{"code": "DAMAGE_REDUCE", "label": "Giảm ST nhận vào"},
	{"code": "HOT", "label": "Hồi theo lượt (HOT)"},
]
const SPELL_PRESETS := [
	{"code": "CUSTOM", "label": "★ Tùy chỉnh nhiều bước..."},
	{"code": "DAMAGE", "label": "Phép Sát Thương (1 địch)"},
	{"code": "BUFF_HEAL", "label": "Hồi HP & Buff đồng minh"},
	{"code": "CONTROL", "label": "Khống chế & Trạng thái"},
	{"code": "DISPEL_NUKE", "label": "Combo: Xóa Buff → Gây ST"},
	{"code": "CLEANSE_GUARD", "label": "Thanh tẩy & Bảo vệ"},
	{"code": "COST_DRAW", "label": "Trả HP Tướng → Rút 3 lá"},
	{"code": "TWO_TARGET", "label": "2 Mục tiêu: Buff T0 + ST T1"},
	{"code": "LAND_SEAL", "label": "Ô Đất: Phong Ấn Đất Địch"},
	{"code": "LAND_HAZARD", "label": "Ô Đất: Đầm Lầy Độc Địa"},
	{"code": "LAND_BLESS_SWAP", "label": "Ô Đất: Thánh Địa & Đổi Chỗ"},
	{"code": "REVIVE", "label": "Hồi Sinh: Gọi Quái Từ Mộ"},
	{"code": "REVEAL_HAND", "label": "Soi Bài: Nhìn Tay Đối Thủ"},
	{"code": "SEARCH_DECK", "label": "Tìm Bài: Chọn 1 Lá Từ Bộ Bài"},
]


func _ready() -> void:
	_stat_rng.randomize()
	_session = GameSession.get_or_create()
	_api = ApiClient.new(_session.base_url, _session.access_token)
	add_child(_api)
	_build_ui()
	_on_type_changed(0)
	if not _session.is_admin():
		_save_btn.disabled = true
		_status_lbl.text = "Chỉ tài khoản Admin mới có quyền tạo và sửa thẻ!"
		_refresh_preview()
		_refresh_saved_list()
		return
	if not _session.pending_edit_card_code.is_empty():
		var target_code := _session.pending_edit_card_code
		_session.pending_edit_card_code = ""
		var entry := _session.catalog.get_editable_entry(target_code)
		if not entry.is_empty():
			_load_entry_for_edit(entry)
	else:
		_refresh_preview()
	_refresh_saved_list()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()
	add_child(CartoonUITheme.create_paper_backdrop())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# Thanh tiêu đề
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(16, 10))
	root.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_bar)

	var back_btn := Button.new()
	back_btn.text = "Quay Lại Menu"
	back_btn.custom_minimum_size = Vector2(154, 38)
	CartoonUITheme.style_button(back_btn, "paper", "back", 17)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	top_bar.add_child(back_btn)

	var dict_btn := Button.new()
	dict_btn.text = "Từ Điển Thẻ"
	dict_btn.custom_minimum_size = Vector2(134, 38)
	CartoonUITheme.style_button(dict_btn, "blue", "search", 17)
	dict_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_dictionary/card_dictionary.tscn"))
	top_bar.add_child(dict_btn)

	var banner := CartoonUITheme.create_ribbon_banner("TẠO & SỬA THẺ BÀI", Vector2(264, 46), 16)
	top_bar.add_child(banner)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.clip_text = true
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
	top_bar.add_child(_status_lbl)

	# Thân chính chia 2 cột
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# CỘT TRÁI: Form nhập liệu trong khung card.png (khóa scroll ngang + đệm phải tránh cắt UI)
	var form_panel := PanelContainer.new()
	form_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form_panel.size_flags_stretch_ratio = 1.55
	form_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(14, 12))
	body.add_child(form_panel)

	var form_scroll := ScrollContainer.new()
	form_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form_panel.add_child(form_scroll)

	var form_pad := MarginContainer.new()
	form_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_pad.add_theme_constant_override("margin_right", 14)
	form_scroll.add_child(form_pad)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 9)
	form_pad.add_child(form)

	_name_edit = _add_line_row(form, "Tên thẻ hiển thị:", "Chiến Binh Bắp Vàng")

	# Loại thẻ & Độ hiếm
	var row_type := HBoxContainer.new()
	row_type.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_type.add_theme_constant_override("separation", 8)
	form.add_child(row_type)
	var lbl_t := Label.new()
	lbl_t.text = "Loại thẻ:"
	lbl_t.custom_minimum_size = Vector2(138, 0)
	row_type.add_child(lbl_t)

	_type_opt = OptionButton.new()
	_type_opt.add_item("Quái Vật (CREATURE)")
	_type_opt.add_item("Bài Phép (SPELL)")
	_type_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_opt.clip_text = true
	_type_opt.item_selected.connect(_on_type_changed)
	row_type.add_child(_type_opt)

	var lbl_r := Label.new()
	lbl_r.text = "Độ hiếm:"
	row_type.add_child(lbl_r)
	_rarity_opt = OptionButton.new()
	_rarity_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rarity_opt.clip_text = true
	for r_lbl in RARITY_LABELS:
		_rarity_opt.add_item(r_lbl)
	_rarity_opt.item_selected.connect(func(_i):
		_update_budget_display()
		_refresh_preview()
	)
	row_type.add_child(_rarity_opt)

	# Nhóm thông số Quái Vật (bao gồm phần tạo Model từ ảnh tách nền)
	_creature_box = VBoxContainer.new()
	_creature_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_creature_box.add_theme_constant_override("separation", 8)
	form.add_child(_creature_box)
	_build_creature_fields(_creature_box)

	# Nhóm thông số Bài Phép
	_spell_box = VBoxContainer.new()
	_spell_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_box.add_theme_constant_override("separation", 8)
	form.add_child(_spell_box)
	_build_spell_fields(_spell_box)

	# Ảnh Minh Họa Trên Mặt Thẻ (tùy chọn lấy theo ảnh Model hoặc tự import riêng)
	var row_card_art := HBoxContainer.new()
	row_card_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_card_art.add_theme_constant_override("separation", 8)
	form.add_child(row_card_art)
	var lbl_cart := Label.new()
	lbl_cart.text = "Ảnh trên Card:"
	lbl_cart.custom_minimum_size = Vector2(138, 0)
	row_card_art.add_child(lbl_cart)

	_card_use_model_art_chk = CheckBox.new()
	_card_use_model_art_chk.text = "Lấy theo ảnh Model"
	_card_use_model_art_chk.button_pressed = true
	_card_use_model_art_chk.toggled.connect(_on_card_use_model_toggled)
	row_card_art.add_child(_card_use_model_art_chk)

	_card_art_path_edit = LineEdit.new()
	_card_art_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_art_path_edit.placeholder_text = "Ảnh riêng cho mặt thẻ (không tách nền)..."
	_card_art_path_edit.text_changed.connect(func(_t): _refresh_preview())
	row_card_art.add_child(_card_art_path_edit)

	_card_pick_btn = Button.new()
	_card_pick_btn.text = "Chọn Ảnh Card..."
	_card_pick_btn.pressed.connect(func(): _open_art_picker("CARD"))
	row_card_art.add_child(_card_pick_btn)

	_card_clear_btn = Button.new()
	_card_clear_btn.text = "Xóa"
	_card_clear_btn.pressed.connect(func():
		_raw_card_image = null
		_reset_card_art_transform_state()
		_card_art_path_edit.text = ""
		_refresh_preview()
	)
	row_card_art.add_child(_card_clear_btn)

	# Thanh chỉnh sửa ảnh Card: Lật ngang / Lật dọc / Xoay 90° / Zoom (50% .. 200%)
	_card_art_transform_row = HBoxContainer.new()
	_card_art_transform_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_art_transform_row.add_theme_constant_override("separation", 6)
	form.add_child(_card_art_transform_row)
	var lbl_ct := Label.new()
	lbl_ct.text = "Chỉnh ảnh Card:"
	lbl_ct.custom_minimum_size = Vector2(138, 0)
	_card_art_transform_row.add_child(lbl_ct)

	var flip_h_btn := Button.new()
	flip_h_btn.text = "Lật Ngang"
	flip_h_btn.pressed.connect(func():
		if _ensure_raw_card_image_loaded():
			_card_art_flip_h = not _card_art_flip_h
			_reprocess_card_art_image()
	)
	_card_art_transform_row.add_child(flip_h_btn)

	var flip_v_btn := Button.new()
	flip_v_btn.text = "Lật Dọc"
	flip_v_btn.pressed.connect(func():
		if _ensure_raw_card_image_loaded():
			_card_art_flip_v = not _card_art_flip_v
			_reprocess_card_art_image()
	)
	_card_art_transform_row.add_child(flip_v_btn)

	var rot_btn := Button.new()
	rot_btn.text = "Xoay 90°"
	rot_btn.pressed.connect(func():
		if _ensure_raw_card_image_loaded():
			_card_art_rot_deg = (_card_art_rot_deg + 90) % 360
			_reprocess_card_art_image()
	)
	_card_art_transform_row.add_child(rot_btn)

	var zoom_title := Label.new()
	zoom_title.text = "Zoom:"
	_card_art_transform_row.add_child(zoom_title)

	_card_zoom_slider = HSlider.new()
	_card_zoom_slider.min_value = 0.50
	_card_zoom_slider.max_value = 2.00
	_card_zoom_slider.step = 0.05
	_card_zoom_slider.value = 1.00
	_card_zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_zoom_slider.custom_minimum_size = Vector2(88, 24)
	_card_zoom_slider.value_changed.connect(func(v: float):
		_card_art_zoom = clampf(v, 0.50, 2.00)
		if _card_zoom_lbl != null:
			_card_zoom_lbl.text = "%d%%" % int(round(_card_art_zoom * 100.0))
		if _ensure_raw_card_image_loaded():
			_reprocess_card_art_image()
	)
	_card_art_transform_row.add_child(_card_zoom_slider)

	_card_zoom_lbl = Label.new()
	_card_zoom_lbl.text = "100%"
	_card_zoom_lbl.custom_minimum_size = Vector2(42, 0)
	_card_art_transform_row.add_child(_card_zoom_lbl)

	var reset_art_btn := Button.new()
	reset_art_btn.text = "Reset"
	reset_art_btn.pressed.connect(func():
		if _ensure_raw_card_image_loaded():
			_reset_card_art_transform_state()
			_reprocess_card_art_image()
	)
	_card_art_transform_row.add_child(reset_art_btn)

	# Mô tả thẻ
	var row_desc := HBoxContainer.new()
	row_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_desc.add_theme_constant_override("separation", 8)
	form.add_child(row_desc)
	var lbl_d := Label.new()
	lbl_d.text = "Mô tả trên thẻ:"
	lbl_d.custom_minimum_size = Vector2(138, 0)
	row_desc.add_child(lbl_d)
	_desc_edit = TextEdit.new()
	_desc_edit.custom_minimum_size = Vector2(0, 60)
	_desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_edit.text_changed.connect(_refresh_preview)
	row_desc.add_child(_desc_edit)

	var auto_desc_btn := Button.new()
	auto_desc_btn.text = "Tự Gợi Ý\nMô Tả"
	auto_desc_btn.custom_minimum_size = Vector2(90, 60)
	auto_desc_btn.pressed.connect(_auto_fill_description)
	row_desc.add_child(auto_desc_btn)

	# CỘT PHẢI: Live Preview + Nút Lưu / Sửa / Xuất + Danh sách thẻ tự tạo
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var pv_bar := HBoxContainer.new()
	pv_bar.add_theme_constant_override("separation", 6)
	pv_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_child(pv_bar)

	_btn_pv_card = Button.new()
	_btn_pv_card.text = "Xem Thẻ Bài"
	_btn_pv_card.pressed.connect(func(): _set_preview_mode("CARD"))
	pv_bar.add_child(_btn_pv_card)

	_btn_pv_model = Button.new()
	_btn_pv_model.text = "Preview Model"
	_btn_pv_model.pressed.connect(func(): _set_preview_mode("MODEL"))
	pv_bar.add_child(_btn_pv_model)

	var pv_panel := PanelContainer.new()
	pv_panel.custom_minimum_size = Vector2(0, 206)
	pv_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_notebook_panel_style(16, 6, 6))
	right_col.add_child(pv_panel)

	var pv_inner := HBoxContainer.new()
	pv_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	pv_inner.add_theme_constant_override("separation", 8)
	pv_panel.add_child(pv_inner)

	var pv_center := CenterContainer.new()
	pv_inner.add_child(pv_center)
	_preview_holder = Control.new()
	_preview_holder.custom_minimum_size = Vector2(154, 194)
	pv_center.add_child(_preview_holder)

	_pv_test_flow = HFlowContainer.new()
	_pv_test_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pv_test_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pv_test_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_pv_test_flow.add_theme_constant_override("h_separation", 4)
	_pv_test_flow.add_theme_constant_override("v_separation", 4)
	_pv_test_flow.visible = false
	pv_inner.add_child(_pv_test_flow)
	var pv_test_flow := _pv_test_flow

	var _run_preview_anim := func(state_name: String, fallback_sec: float, flash_hit: bool = false) -> void:
		if not is_instance_valid(_preview_model_host):
			return
		_preview_anim_token += 1
		var tok := _preview_anim_token
		_preview_model_host.set_anim_state(state_name)
		if flash_hit:
			_preview_model_host.trigger_hit_flash()
		if _preview_model_host._anim_player != null or _preview_model_host._anim_sprite != null:
			await _preview_model_host.wait_current_anim_finished()
			if state_name == "Death" and tok == _preview_anim_token and is_inside_tree():
				await get_tree().create_timer(0.22).timeout
		else:
			await get_tree().create_timer(fallback_sec).timeout
		if tok == _preview_anim_token and is_instance_valid(_preview_model_host):
			_preview_model_host.set_anim_state("Idle")

	_btn_test_atk = Button.new()
	_btn_test_atk.text = "Đánh"
	_btn_test_atk.visible = false
	_btn_test_atk.pressed.connect(func(): _run_preview_anim.call("Attack", 0.45, false))
	pv_test_flow.add_child(_btn_test_atk)

	_btn_test_hit = Button.new()
	_btn_test_hit.text = "Trúng Đòn"
	_btn_test_hit.visible = false
	_btn_test_hit.pressed.connect(func(): _run_preview_anim.call("Hit", 0.40, true))
	pv_test_flow.add_child(_btn_test_hit)

	_btn_test_death = Button.new()
	_btn_test_death.text = "Hủy"
	_btn_test_death.visible = false
	_btn_test_death.pressed.connect(func(): _run_preview_anim.call("Death", 0.60, false))
	pv_test_flow.add_child(_btn_test_death)

	_btn_test_skill_ready = Button.new()
	_btn_test_skill_ready.text = "Nạp KN"
	_btn_test_skill_ready.visible = false
	_btn_test_skill_ready.pressed.connect(func(): _run_preview_anim.call("SkillReady", 0.48, false))
	pv_test_flow.add_child(_btn_test_skill_ready)

	_btn_test_skill_cast = Button.new()
	_btn_test_skill_cast.text = "Dùng KN"
	_btn_test_skill_cast.visible = false
	_btn_test_skill_cast.pressed.connect(func(): _run_preview_anim.call("SkillCast", 0.52, false))
	pv_test_flow.add_child(_btn_test_skill_cast)

	_btn_test_summon = Button.new()
	_btn_test_summon.text = "Triệu Hồi"
	_btn_test_summon.visible = false
	_btn_test_summon.pressed.connect(func(): _run_preview_anim.call("Summon", 0.54, false))
	pv_test_flow.add_child(_btn_test_summon)

	_btn_test_buff = Button.new()
	_btn_test_buff.text = "Buff"
	_btn_test_buff.visible = false
	_btn_test_buff.pressed.connect(func(): _run_preview_anim.call("Buff", 0.48, false))
	pv_test_flow.add_child(_btn_test_buff)

	# Hàng nút Lưu / Tạo Mới / Xuất
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	right_col.add_child(btn_row)

	_save_btn = Button.new()
	_save_btn.text = "Lưu Thẻ Mới"
	_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_btn.custom_minimum_size = Vector2(0, 34)
	CartoonUITheme.style_button(_save_btn, "green", "save", 16)
	_save_btn.pressed.connect(_on_save_card_pressed)
	btn_row.add_child(_save_btn)

	_new_mode_btn = Button.new()
	_new_mode_btn.text = "Tạo Mới"
	_new_mode_btn.visible = false
	_new_mode_btn.custom_minimum_size = Vector2(94, 34)
	CartoonUITheme.style_button(_new_mode_btn, "sun", "plus", 15)
	_new_mode_btn.pressed.connect(_reset_to_create_mode)
	btn_row.add_child(_new_mode_btn)

	var export_png_btn := Button.new()
	export_png_btn.text = "Xuất PNG"
	export_png_btn.custom_minimum_size = Vector2(88, 34)
	CartoonUITheme.style_button(export_png_btn, "blue")
	export_png_btn.pressed.connect(func(): _export_png_dialog.popup_centered_ratio(0.60))
	btn_row.add_child(export_png_btn)

	var copy_json_btn := Button.new()
	copy_json_btn.text = "JSON"
	copy_json_btn.custom_minimum_size = Vector2(60, 34)
	CartoonUITheme.style_button(copy_json_btn, "paper")
	copy_json_btn.pressed.connect(_on_copy_json_pressed)
	btn_row.add_child(copy_json_btn)

	var saved_header := HBoxContainer.new()
	saved_header.add_theme_constant_override("separation", 6)
	right_col.add_child(saved_header)

	var saved_title := Label.new()
	saved_title.text = "Danh Sách Thẻ:"
	saved_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saved_title.clip_text = true
	saved_title.add_theme_font_size_override("font_size", 13)
	saved_header.add_child(saved_title)

	for f_info in [
		{"mode": "ALL", "label": "Tất Cả"},
		{"mode": "DEFAULT", "label": "Khởi Tạo"},
		{"mode": "CUSTOM", "label": "Tự Tạo"},
	]:
		var f_btn := Button.new()
		f_btn.text = str(f_info["label"])
		f_btn.custom_minimum_size = Vector2(56, 26)
		var m := str(f_info["mode"])
		f_btn.pressed.connect(func():
			_list_filter_mode = m
			_refresh_saved_list()
		)
		saved_header.add_child(f_btn)

	var saved_scroll := ScrollContainer.new()
	saved_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	saved_scroll.custom_minimum_size = Vector2(0, 180)
	saved_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(saved_scroll)

	_saved_list_box = VBoxContainer.new()
	_saved_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saved_list_box.add_theme_constant_override("separation", 6)
	saved_scroll.add_child(_saved_list_box)

	# FileDialog chọn ảnh
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Hình ảnh"])
	_file_dialog.file_selected.connect(_on_art_file_selected)
	add_child(_file_dialog)

	# FileDialog xuất PNG
	_export_png_dialog = FileDialog.new()
	_export_png_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_png_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_png_dialog.filters = PackedStringArray(["*.png ; Ảnh PNG"])
	_export_png_dialog.file_selected.connect(_on_export_png_selected)
	add_child(_export_png_dialog)

	# Modal Magic Wand (chấm xóa lỗ nền bên trong nhân vật)
	_build_wand_overlay()
	_sync_bg_controls()


func _build_creature_fields(parent: VBoxContainer) -> void:
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	parent.add_child(r1)
	var l1 := Label.new()
	l1.text = "Hệ & Nguồn Model:"
	l1.custom_minimum_size = Vector2(138, 0)
	r1.add_child(l1)

	_faction_opt = OptionButton.new()
	_faction_opt.custom_minimum_size = Vector2(118, 0)
	_faction_opt.clip_text = true
	for f in FACTIONS:
		_faction_opt.add_item(f)
	_faction_opt.item_selected.connect(func(_i): _refresh_preview())
	r1.add_child(_faction_opt)

	_sprite_opt = OptionButton.new()
	_sprite_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprite_opt.clip_text = true
	_sprite_choices.clear()
	_sprite_choices.append({"code": "__from_image__", "label": "Tạo Model Từ Ảnh Tách Nền"})
	_sprite_opt.add_item("Tạo Model Từ Ảnh Tách Nền")
	for custom_model in CreatureModelHost.list_available_custom_models():
		_sprite_choices.append({"code": custom_model, "label": "Model .tscn: " + custom_model})
		_sprite_opt.add_item("Model .tscn: " + custom_model)
	for s in SPRITE_KEYS:
		_sprite_choices.append(s)
		_sprite_opt.add_item(str(s["label"]))
	_sprite_opt.item_selected.connect(_on_sprite_choice_changed)
	r1.add_child(_sprite_opt)

	# Ảnh để tách nền tạo Model
	_model_art_row = HBoxContainer.new()
	_model_art_row.add_theme_constant_override("separation", 8)
	parent.add_child(_model_art_row)
	var l_mart := Label.new()
	l_mart.text = "Ảnh tạo Model:"
	l_mart.custom_minimum_size = Vector2(138, 0)
	_model_art_row.add_child(l_mart)

	_model_art_path_edit = LineEdit.new()
	_model_art_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_art_path_edit.placeholder_text = "Import ảnh nhân vật để tự động tách nền..."
	_model_art_path_edit.editable = false
	_model_art_row.add_child(_model_art_path_edit)

	var pick_model_btn := Button.new()
	pick_model_btn.text = "Chọn Ảnh Model..."
	pick_model_btn.pressed.connect(func(): _open_art_picker("MODEL"))
	_model_art_row.add_child(pick_model_btn)

	var clear_model_btn := Button.new()
	clear_model_btn.text = "Xóa"
	clear_model_btn.pressed.connect(func():
		_raw_model_image = null
		_processed_model_image = null
		_bg_wand_points.clear()
		_last_bg_crop_rect = Rect2i()
		_last_bg_base_size = Vector2i.ZERO
		_model_art_path_edit.text = ""
		_sync_bg_controls()
		_refresh_preview()
	)
	_model_art_row.add_child(clear_model_btn)

	# Thanh chỉnh tách nền: bật/tắt + chọn 1 trong 3 thuật toán
	_model_bg_row = HBoxContainer.new()
	_model_bg_row.add_theme_constant_override("separation", 8)
	parent.add_child(_model_bg_row)
	var lbl_bg := Label.new()
	lbl_bg.text = "Tách nền Model:"
	lbl_bg.custom_minimum_size = Vector2(138, 0)
	_model_bg_row.add_child(lbl_bg)

	_auto_bg_chk = CheckBox.new()
	_auto_bg_chk.text = "Tự tách nền"
	_auto_bg_chk.button_pressed = true
	_auto_bg_chk.toggled.connect(func(_b):
		_sync_bg_controls()
		if _ensure_raw_model_image_loaded():
			_reprocess_raw_model_image()
	)
	_model_bg_row.add_child(_auto_bg_chk)

	_bg_mode_opt = OptionButton.new()
	_bg_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_mode_opt.clip_text = true
	_bg_mode_opt.fit_to_longest_item = false
	for m_info in ImageBgRemover.BG_MODES:
		_bg_mode_opt.add_item(str(m_info["label"]))
	_bg_mode_opt.item_selected.connect(func(_idx):
		_sync_bg_controls()
		if _ensure_raw_model_image_loaded():
			_reprocess_raw_model_image()
	)
	_model_bg_row.add_child(_bg_mode_opt)

	# Hàng độ nhạy tách nền
	_model_bg_detail_row = HBoxContainer.new()
	_model_bg_detail_row.add_theme_constant_override("separation", 8)
	parent.add_child(_model_bg_detail_row)
	var tol_title := Label.new()
	tol_title.text = "↳ Độ nhạy nền:"
	tol_title.custom_minimum_size = Vector2(138, 0)
	_model_bg_detail_row.add_child(tol_title)

	_bg_tol_slider = HSlider.new()
	_bg_tol_slider.min_value = 0.05
	_bg_tol_slider.max_value = 0.42
	_bg_tol_slider.step = 0.01
	_bg_tol_slider.value = 0.16
	_bg_tol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_tol_slider.custom_minimum_size = Vector2(140, 24)
	_bg_tol_slider.value_changed.connect(func(v: float):
		_set_bg_tolerance_labels(v)
		if _wand_tol_slider != null:
			_wand_tol_slider.set_value_no_signal(v)
		if _ensure_raw_model_image_loaded():
			_reprocess_raw_model_image()
	)
	_model_bg_detail_row.add_child(_bg_tol_slider)

	_bg_tol_lbl = Label.new()
	_bg_tol_lbl.text = "16%"
	_bg_tol_lbl.custom_minimum_size = Vector2(40, 0)
	_model_bg_detail_row.add_child(_bg_tol_lbl)

	# Hàng công cụ Magic Wand (chỉ hiện khi chọn chế độ 3: Hybrid + Magic Wand)
	_model_wand_row = HBoxContainer.new()
	_model_wand_row.add_theme_constant_override("separation", 6)
	_model_wand_row.visible = false
	parent.add_child(_model_wand_row)
	var lbl_wand := Label.new()
	lbl_wand.text = "↳ Magic Wand:"
	lbl_wand.custom_minimum_size = Vector2(138, 0)
	_model_wand_row.add_child(lbl_wand)

	_bg_wand_open_btn = Button.new()
	_bg_wand_open_btn.text = "Chấm Xóa Lỗ..."
	CartoonUITheme.style_button(_bg_wand_open_btn, "sun")
	_bg_wand_open_btn.pressed.connect(_open_wand_editor)
	_model_wand_row.add_child(_bg_wand_open_btn)

	_bg_wand_undo_btn = Button.new()
	_bg_wand_undo_btn.text = "Hoàn Tác"
	_bg_wand_undo_btn.disabled = true
	_bg_wand_undo_btn.pressed.connect(_undo_wand_point)
	_model_wand_row.add_child(_bg_wand_undo_btn)

	_bg_wand_reset_btn = Button.new()
	_bg_wand_reset_btn.text = "Đặt Lại Lỗ"
	_bg_wand_reset_btn.disabled = true
	_bg_wand_reset_btn.pressed.connect(_reset_wand_points)
	_model_wand_row.add_child(_bg_wand_reset_btn)

	_bg_wand_count_lbl = Label.new()
	_bg_wand_count_lbl.text = "(0 lỗ)"
	_bg_wand_count_lbl.add_theme_font_size_override("font_size", 12)
	_bg_wand_count_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
	_model_wand_row.add_child(_bg_wand_count_lbl)

	# Chọn nhóm nhân vật & nút Random chỉ số theo nhóm + số sao
	var r_arch := HBoxContainer.new()
	r_arch.add_theme_constant_override("separation", 8)
	parent.add_child(r_arch)
	var l_arch := Label.new()
	l_arch.text = "Nhóm nhân vật:"
	l_arch.custom_minimum_size = Vector2(138, 0)
	r_arch.add_child(l_arch)

	_archetype_opt = OptionButton.new()
	_archetype_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archetype_opt.clip_text = true
	_archetype_opt.fit_to_longest_item = false
	for arch in CREATURE_ARCHETYPES:
		_archetype_opt.add_item(str(arch["label"]))
	_archetype_opt.item_selected.connect(func(_i): _update_budget_display())
	r_arch.add_child(_archetype_opt)

	_random_stats_btn = Button.new()
	_random_stats_btn.text = "Random Chỉ Số"
	_random_stats_btn.custom_minimum_size = Vector2(126, 30)
	CartoonUITheme.style_button(_random_stats_btn, "sun")
	_random_stats_btn.pressed.connect(_on_random_stats_pressed)
	r_arch.add_child(_random_stats_btn)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	parent.add_child(r2)
	var l2 := Label.new()
	l2.text = "Chỉ số (HP/ATK/DEF):"
	l2.custom_minimum_size = Vector2(138, 0)
	r2.add_child(l2)
	var lbl_hp := Label.new()
	lbl_hp.text = "HP"
	r2.add_child(lbl_hp)
	_hp_spin = _add_spin(r2, 10, 200, 43)
	var lbl_atk := Label.new()
	lbl_atk.text = "ATK"
	r2.add_child(lbl_atk)
	_atk_spin = _add_spin(r2, 1, 80, 11)
	var lbl_def := Label.new()
	lbl_def.text = "DEF"
	r2.add_child(lbl_def)
	_def_spin = _add_spin(r2, 0, 50, 6)

	for sb in [_hp_spin, _atk_spin, _def_spin]:
		sb.value_changed.connect(func(_v): _update_budget_display())

	# Hiển thị Điểm sức mạnh (Stat Budget = HP + 3*ATK + 4*DEF)
	var r_budget := HBoxContainer.new()
	r_budget.add_theme_constant_override("separation", 8)
	parent.add_child(r_budget)
	var l_budget := Label.new()
	l_budget.text = "↳ Điểm sức mạnh:"
	l_budget.custom_minimum_size = Vector2(138, 0)
	r_budget.add_child(l_budget)

	_budget_lbl = Label.new()
	_budget_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_budget_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_budget_lbl.add_theme_font_size_override("font_size", 12)
	r_budget.add_child(_budget_lbl)
	_update_budget_display()

	# Thang kích thước Model khi đặt xuống sân (20 mức: 1 = 50% .. 20 = 200%)
	var r_scale := HBoxContainer.new()
	r_scale.add_theme_constant_override("separation", 10)
	parent.add_child(r_scale)
	var l_scale := Label.new()
	l_scale.text = "Cỡ Model trên sân:"
	l_scale.custom_minimum_size = Vector2(138, 0)
	r_scale.add_child(l_scale)

	_model_scale_slider = HSlider.new()
	_model_scale_slider.min_value = 1
	_model_scale_slider.max_value = CreatureDef.MODEL_SCALE_STEPS
	_model_scale_slider.step = 1
	_model_scale_slider.value = CreatureDef.DEFAULT_MODEL_SCALE_LEVEL
	_model_scale_slider.tick_count = CreatureDef.MODEL_SCALE_STEPS
	_model_scale_slider.ticks_on_borders = true
	_model_scale_slider.custom_minimum_size = Vector2(180, 24)
	_model_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_scale_slider.value_changed.connect(func(_v):
		_update_model_scale_label()
		_refresh_preview()
	)
	r_scale.add_child(_model_scale_slider)

	_model_scale_lbl = Label.new()
	_model_scale_lbl.custom_minimum_size = Vector2(148, 0)
	_model_scale_lbl.clip_text = true
	_model_scale_lbl.add_theme_font_size_override("font_size", 12)
	_model_scale_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	r_scale.add_child(_model_scale_lbl)
	_update_model_scale_label()

	# Chọn kiểu Animation (4 kiểu mỗi loại: Đứng yên, Tấn công, Chịu đòn, Bị phá hủy)
	var r_anim1 := HBoxContainer.new()
	r_anim1.add_theme_constant_override("separation", 8)
	parent.add_child(r_anim1)
	var l_anim1 := Label.new()
	l_anim1.text = "Anim Đứng / Đánh:"
	l_anim1.custom_minimum_size = Vector2(138, 0)
	r_anim1.add_child(l_anim1)
	_anim_idle_opt = OptionButton.new()
	_anim_idle_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_idle_opt.clip_text = true
	_anim_idle_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_IDLE_STYLES:
		_anim_idle_opt.add_item(str(a["label"]))
	_anim_idle_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim1.add_child(_anim_idle_opt)
	_anim_attack_opt = OptionButton.new()
	_anim_attack_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_attack_opt.clip_text = true
	_anim_attack_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_ATTACK_STYLES:
		_anim_attack_opt.add_item(str(a["label"]))
	_anim_attack_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim1.add_child(_anim_attack_opt)

	var r_anim2 := HBoxContainer.new()
	r_anim2.add_theme_constant_override("separation", 8)
	parent.add_child(r_anim2)
	var l_anim2 := Label.new()
	l_anim2.text = "Anim Đau / Hủy:"
	l_anim2.custom_minimum_size = Vector2(138, 0)
	r_anim2.add_child(l_anim2)
	_anim_hit_opt = OptionButton.new()
	_anim_hit_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_hit_opt.clip_text = true
	_anim_hit_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_HIT_STYLES:
		_anim_hit_opt.add_item(str(a["label"]))
	_anim_hit_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim2.add_child(_anim_hit_opt)
	_anim_death_opt = OptionButton.new()
	_anim_death_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_death_opt.clip_text = true
	_anim_death_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_DEATH_STYLES:
		_anim_death_opt.add_item(str(a["label"]))
	_anim_death_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim2.add_child(_anim_death_opt)

	var r_anim3 := HBoxContainer.new()
	r_anim3.add_theme_constant_override("separation", 8)
	parent.add_child(r_anim3)
	var l_anim3 := Label.new()
	l_anim3.text = "Anim Nạp / Dùng KN:"
	l_anim3.custom_minimum_size = Vector2(138, 0)
	r_anim3.add_child(l_anim3)
	_anim_skill_ready_opt = OptionButton.new()
	_anim_skill_ready_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_skill_ready_opt.clip_text = true
	_anim_skill_ready_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_SKILL_READY_STYLES:
		_anim_skill_ready_opt.add_item(str(a["label"]))
	_anim_skill_ready_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim3.add_child(_anim_skill_ready_opt)
	_anim_skill_cast_opt = OptionButton.new()
	_anim_skill_cast_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_skill_cast_opt.clip_text = true
	_anim_skill_cast_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_SKILL_CAST_STYLES:
		_anim_skill_cast_opt.add_item(str(a["label"]))
	_anim_skill_cast_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim3.add_child(_anim_skill_cast_opt)

	var r_anim4 := HBoxContainer.new()
	r_anim4.add_theme_constant_override("separation", 8)
	parent.add_child(r_anim4)
	var l_anim4 := Label.new()
	l_anim4.text = "Anim Triệu hồi / Buff:"
	l_anim4.custom_minimum_size = Vector2(138, 0)
	r_anim4.add_child(l_anim4)
	_anim_summon_opt = OptionButton.new()
	_anim_summon_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_summon_opt.clip_text = true
	_anim_summon_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_SUMMON_STYLES:
		_anim_summon_opt.add_item(str(a["label"]))
	_anim_summon_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim4.add_child(_anim_summon_opt)
	_anim_buff_opt = OptionButton.new()
	_anim_buff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anim_buff_opt.clip_text = true
	_anim_buff_opt.fit_to_longest_item = false
	for a in CreatureDef.ANIM_BUFF_STYLES:
		_anim_buff_opt.add_item(str(a["label"]))
	_anim_buff_opt.item_selected.connect(func(_i): _refresh_preview())
	r_anim4.add_child(_anim_buff_opt)

	var r3 := HBoxContainer.new()
	r3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_theme_constant_override("separation", 8)
	parent.add_child(r3)
	var l3 := Label.new()
	l3.text = "Nội tại (Thụ động):"
	l3.custom_minimum_size = Vector2(138, 0)
	r3.add_child(l3)
	_passive_opt = OptionButton.new()
	_passive_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_opt.clip_text = true
	for p in PASSIVES:
		_passive_opt.add_item(str(p["name"]))
	_passive_opt.item_selected.connect(_on_passive_preset_selected)
	r3.add_child(_passive_opt)

	_passive_name_edit = _add_line_row(parent, "Tên Nội tại:", PASSIVES[0]["name"])
	_passive_desc_edit = _add_line_row(parent, "Mô tả Nội tại:", PASSIVES[0]["desc"])
	_build_custom_passive_box(parent)

	var r4 := HBoxContainer.new()
	r4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r4.add_theme_constant_override("separation", 8)
	parent.add_child(r4)
	var l4 := Label.new()
	l4.text = "Kĩ năng đặc biệt:"
	l4.custom_minimum_size = Vector2(138, 0)
	r4.add_child(l4)
	_skill_opt = OptionButton.new()
	_skill_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_opt.clip_text = true
	_skill_opt.fit_to_longest_item = false
	for sk in SKILLS:
		_skill_opt.add_item(str(sk["name"]))
	_skill_opt.item_selected.connect(_on_skill_preset_selected)
	r4.add_child(_skill_opt)

	_skill_cond_opt = OptionButton.new()
	_skill_cond_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_cond_opt.clip_text = true
	_skill_cond_opt.fit_to_longest_item = false
	for sc in SKILL_CONDS:
		_skill_cond_opt.add_item(str(sc["label"]))
	_skill_cond_opt.item_selected.connect(func(_i): _refresh_preview())
	r4.add_child(_skill_cond_opt)

	_skill_name_edit = _add_line_row(parent, "Tên Kĩ năng:", SKILLS[0]["name"])
	_skill_desc_edit = _add_line_row(parent, "Mô tả Kĩ năng:", SKILLS[0]["desc"])
	_build_custom_skill_box(parent)


func _build_custom_passive_box(parent: VBoxContainer) -> void:
	_custom_passive_box = VBoxContainer.new()
	_custom_passive_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_passive_box.add_theme_constant_override("separation", 5)
	_custom_passive_box.visible = false
	parent.add_child(_custom_passive_box)

	var r_tr := HBoxContainer.new()
	r_tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_tr.add_theme_constant_override("separation", 8)
	_custom_passive_box.add_child(r_tr)
	var lt := Label.new()
	lt.text = "↳ Kích hoạt NT:"
	lt.custom_minimum_size = Vector2(138, 0)
	r_tr.add_child(lt)
	_ps_trigger_opt = OptionButton.new()
	_ps_trigger_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ps_trigger_opt.clip_text = true
	for tr in PASSIVE_TRIGGERS:
		_ps_trigger_opt.add_item(str(tr["label"]))
	_ps_trigger_opt.item_selected.connect(func(_i):
		_sync_custom_passive_ui()
		_refresh_preview()
	)
	r_tr.add_child(_ps_trigger_opt)

	var r_ef := HBoxContainer.new()
	r_ef.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_ef.add_theme_constant_override("separation", 8)
	_custom_passive_box.add_child(r_ef)
	var le := Label.new()
	le.text = "↳ Hiệu ứng NT:"
	le.custom_minimum_size = Vector2(138, 0)
	r_ef.add_child(le)
	_ps_effect_opt = OptionButton.new()
	_ps_effect_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ps_effect_opt.clip_text = true
	for ef in SKILL_EFFECT_TYPES:
		_ps_effect_opt.add_item(str(ef["label"]))
	_ps_effect_opt.item_selected.connect(func(_i):
		_sync_custom_passive_ui()
		_refresh_preview()
	)
	r_ef.add_child(_ps_effect_opt)

	var r_tg := HBoxContainer.new()
	r_tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_tg.add_theme_constant_override("separation", 8)
	_custom_passive_box.add_child(r_tg)
	var ltg := Label.new()
	ltg.text = "↳ Mục tiêu NT:"
	ltg.custom_minimum_size = Vector2(138, 0)
	r_tg.add_child(ltg)
	_ps_target_opt = OptionButton.new()
	_ps_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ps_target_opt.clip_text = true
	_ps_target_opt.item_selected.connect(func(_i): _refresh_preview())
	r_tg.add_child(_ps_target_opt)

	var r_val := HFlowContainer.new()
	r_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_val.add_theme_constant_override("h_separation", 8)
	r_val.add_theme_constant_override("v_separation", 4)
	_custom_passive_box.add_child(r_val)
	_ps_hp_wrap = _add_compact_spin_wrap(r_val, "Hồi HP:", 0, 99, 0)
	_ps_max_hp_wrap = _add_compact_spin_wrap(r_val, "+Max HP:", 0, 99, 0)
	_ps_atk_wrap = _add_compact_spin_wrap(r_val, "+ATK:", 0, 50, 2)
	_ps_def_wrap = _add_compact_spin_wrap(r_val, "+DEF:", 0, 50, 0)
	_ps_dur_mode_opt = OptionButton.new()
	for dm in IMMUNE_DURATION_MODES:
		_ps_dur_mode_opt.add_item(str(dm["label"]))
	_ps_dur_mode_opt.item_selected.connect(func(_i):
		_sync_custom_passive_ui()
		_refresh_preview()
	)
	r_val.add_child(_ps_dur_mode_opt)
	_ps_turns_wrap = _add_compact_spin_wrap(r_val, "Số lượt:", 1, 10, 1)
	_ps_charges_wrap = _add_compact_spin_wrap(r_val, "Số lần:", 1, 10, 1)
	_ps_pierce_chk = CheckBox.new()
	_ps_pierce_chk.text = "Xuyên giáp"
	r_val.add_child(_ps_pierce_chk)
	_ps_status_opt = OptionButton.new()
	for st in SKILL_STATUS_OPTIONS:
		_ps_status_opt.add_item(str(st["label"]))
	_ps_status_opt.item_selected.connect(func(_i):
		var picked_st := str(SKILL_STATUS_OPTIONS[_ps_status_opt.selected]["code"])
		var dv := StatusRegistry.get_default_value(picked_st)
		if dv > 0:
			(_ps_status_val_wrap["spin"] as SpinBox).value = dv
		_sync_custom_passive_ui()
		_refresh_preview()
	)
	r_val.add_child(_ps_status_opt)
	_ps_status_turns_wrap = _add_compact_spin_wrap(r_val, "Lượt hiệu ứng:", 1, 10, 2)
	_ps_status_val_wrap = _add_compact_spin_wrap(r_val, "ST/lượt:", 1, 30, 3)
	_sync_custom_passive_ui()


func _build_custom_skill_box(parent: VBoxContainer) -> void:
	_custom_skill_box = VBoxContainer.new()
	_custom_skill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_skill_box.add_theme_constant_override("separation", 5)
	_custom_skill_box.visible = false
	parent.add_child(_custom_skill_box)

	var r_use := HFlowContainer.new()
	r_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_use.add_theme_constant_override("h_separation", 8)
	r_use.add_theme_constant_override("v_separation", 4)
	_custom_skill_box.add_child(r_use)
	var lu := Label.new()
	lu.text = "↳ Cách dùng:"
	lu.custom_minimum_size = Vector2(138, 0)
	r_use.add_child(lu)
	_sk_usage_opt = OptionButton.new()
	_sk_usage_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sk_usage_opt.clip_text = true
	for um in SKILL_USAGE_MODES:
		_sk_usage_opt.add_item(str(um["label"]))
	_sk_usage_opt.item_selected.connect(func(_i):
		_sync_custom_skill_ui()
		_refresh_preview()
	)
	r_use.add_child(_sk_usage_opt)
	_sk_cooldown_wrap = _add_compact_spin_wrap(r_use, "Hồi chiêu:", 0, 10, 1)

	var r_cond := HFlowContainer.new()
	r_cond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_cond.add_theme_constant_override("h_separation", 8)
	r_cond.add_theme_constant_override("v_separation", 4)
	_custom_skill_box.add_child(r_cond)
	var lc := Label.new()
	lc.text = "↳ Điều kiện:"
	lc.custom_minimum_size = Vector2(138, 0)
	r_cond.add_child(lc)
	_sk_cond_opt = OptionButton.new()
	_sk_cond_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sk_cond_opt.clip_text = true
	for sc in CUSTOM_SKILL_CONDS:
		_sk_cond_opt.add_item(str(sc["label"]))
	_sk_cond_opt.item_selected.connect(func(_i):
		_sync_custom_skill_ui()
		_refresh_preview()
	)
	r_cond.add_child(_sk_cond_opt)
	_sk_cond_val_wrap = _add_compact_spin_wrap(r_cond, "Giá trị:", 1, 99, 70)

	var r_ef := HBoxContainer.new()
	r_ef.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_ef.add_theme_constant_override("separation", 8)
	_custom_skill_box.add_child(r_ef)
	var le := Label.new()
	le.text = "↳ Loại KN:"
	le.custom_minimum_size = Vector2(138, 0)
	r_ef.add_child(le)
	_sk_effect_opt = OptionButton.new()
	_sk_effect_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sk_effect_opt.clip_text = true
	for ef in SKILL_EFFECT_TYPES:
		_sk_effect_opt.add_item(str(ef["label"]))
	_sk_effect_opt.item_selected.connect(func(_i):
		_sync_custom_skill_ui()
		_refresh_preview()
	)
	r_ef.add_child(_sk_effect_opt)

	var r_tg := HBoxContainer.new()
	r_tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_tg.add_theme_constant_override("separation", 8)
	_custom_skill_box.add_child(r_tg)
	var ltg := Label.new()
	ltg.text = "↳ Mục tiêu KN:"
	ltg.custom_minimum_size = Vector2(138, 0)
	r_tg.add_child(ltg)
	_sk_target_opt = OptionButton.new()
	_sk_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sk_target_opt.clip_text = true
	_sk_target_opt.item_selected.connect(func(_i): _refresh_preview())
	r_tg.add_child(_sk_target_opt)

	var r_val := HFlowContainer.new()
	r_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_val.add_theme_constant_override("h_separation", 8)
	r_val.add_theme_constant_override("v_separation", 4)
	_custom_skill_box.add_child(r_val)
	_sk_hp_wrap = _add_compact_spin_wrap(r_val, "Sát thương:", 0, 99, 6)
	_sk_max_hp_wrap = _add_compact_spin_wrap(r_val, "+Max HP:", 0, 99, 0)
	_sk_atk_wrap = _add_compact_spin_wrap(r_val, "ATK:", 0, 50, 0)
	_sk_def_wrap = _add_compact_spin_wrap(r_val, "DEF:", 0, 50, 0)
	_sk_dur_mode_opt = OptionButton.new()
	for dm in IMMUNE_DURATION_MODES:
		_sk_dur_mode_opt.add_item(str(dm["label"]))
	_sk_dur_mode_opt.item_selected.connect(func(_i):
		_sync_custom_skill_ui()
		_refresh_preview()
	)
	r_val.add_child(_sk_dur_mode_opt)
	_sk_turns_wrap = _add_compact_spin_wrap(r_val, "Số lượt:", 1, 10, 1)
	_sk_charges_wrap = _add_compact_spin_wrap(r_val, "Số lần:", 1, 10, 1)
	_sk_pierce_chk = CheckBox.new()
	_sk_pierce_chk.text = "Xuyên giáp"
	r_val.add_child(_sk_pierce_chk)
	_sk_status_opt = OptionButton.new()
	for st in SKILL_STATUS_OPTIONS:
		_sk_status_opt.add_item(str(st["label"]))
	_sk_status_opt.item_selected.connect(func(_i):
		var picked_st := str(SKILL_STATUS_OPTIONS[_sk_status_opt.selected]["code"])
		var dv := StatusRegistry.get_default_value(picked_st)
		if dv > 0:
			(_sk_status_val_wrap["spin"] as SpinBox).value = dv
		_sync_custom_skill_ui()
		_refresh_preview()
	)
	r_val.add_child(_sk_status_opt)
	_sk_status_turns_wrap = _add_compact_spin_wrap(r_val, "Lượt hiệu ứng:", 1, 10, 2)
	_sk_status_val_wrap = _add_compact_spin_wrap(r_val, "ST/lượt:", 1, 30, 3)
	_sync_custom_skill_ui()


func _add_compact_spin_wrap(parent: Control, label_txt: String, min_v: int, max_v: int, def_v: int) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	parent.add_child(hb)
	var l := Label.new()
	l.text = label_txt
	l.add_theme_font_size_override("font_size", 12)
	hb.add_child(l)
	var sp := SpinBox.new()
	sp.min_value = min_v
	sp.max_value = max_v
	sp.value = def_v
	sp.custom_minimum_size = Vector2(68, 28)
	sp.value_changed.connect(func(_v): _refresh_preview())
	hb.add_child(sp)
	return {"box": hb, "label": l, "spin": sp}


func _refill_target_opt(opt: OptionButton, eff_code: String, is_passive: bool, trigger_code: String = "") -> void:
	var prev_code := ""
	if opt.item_count > 0 and opt.selected >= 0:
		prev_code = str(opt.get_item_metadata(opt.selected))
	opt.clear()
	for tm in SKILL_TARGET_MODES:
		var code := str(tm["code"])
		var grp := str(tm["group"])
		if is_passive and code.begins_with("MANUAL_"):
			continue
		if grp == "EVENT" and (not is_passive or (trigger_code != "ON_HIT" and trigger_code != "ON_ATTACK")):
			continue
		var allowed := false
		match eff_code:
			"BUFF", "DAMAGE_IMMUNE", "SPELL_IMMUNE":
				allowed = (grp == "ALLY" or grp == "ANY")
			"DAMAGE_DEBUFF":
				allowed = (grp == "ENEMY" or grp == "ANY" or grp == "HERO" or grp == "EVENT")
			"SKILL_LOCK":
				allowed = (grp == "ENEMY" or grp == "ANY" or grp == "EVENT")
			_:
				allowed = true
		if allowed:
			opt.add_item(str(tm["label"]))
			opt.set_item_metadata(opt.item_count - 1, code)
	var found := 0
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == prev_code:
			found = i
			break
	if opt.item_count > 0:
		opt.select(found)


func _sync_custom_skill_ui() -> void:
	if _sk_effect_opt == null:
		return
	var usage := str(SKILL_USAGE_MODES[_sk_usage_opt.selected]["code"])
	(_sk_cooldown_wrap["box"] as Control).visible = (usage == "COOLDOWN")

	var cond := str(CUSTOM_SKILL_CONDS[_sk_cond_opt.selected]["code"])
	var cv_box := _sk_cond_val_wrap["box"] as Control
	var cv_lbl := _sk_cond_val_wrap["label"] as Label
	var cv_sp := _sk_cond_val_wrap["spin"] as SpinBox
	match cond:
		"HP_BELOW_PCT":
			cv_box.visible = true
			cv_lbl.text = "% HP dưới:"
			cv_sp.min_value = 5
			cv_sp.max_value = 99
			if cv_sp.value < 5 or cv_sp.value > 99:
				cv_sp.value = 70
		"MIN_ALLIES":
			cv_box.visible = true
			cv_lbl.text = "Đồng minh ≥:"
			cv_sp.min_value = 1
			cv_sp.max_value = 4
			if cv_sp.value > 4:
				cv_sp.value = 1
		"FROM_TURN":
			cv_box.visible = true
			cv_lbl.text = "Từ lượt ≥:"
			cv_sp.min_value = 2
			cv_sp.max_value = 20
			if cv_sp.value < 2:
				cv_sp.value = 2
		_:
			cv_box.visible = false

	var eff := str(SKILL_EFFECT_TYPES[_sk_effect_opt.selected]["code"])
	_refill_target_opt(_sk_target_opt, eff, false)
	var dm := str(IMMUNE_DURATION_MODES[_sk_dur_mode_opt.selected]["code"])
	var st := str(SKILL_STATUS_OPTIONS[_sk_status_opt.selected]["code"])

	var is_dmg := (eff == "DAMAGE_DEBUFF")
	var is_buff := (eff == "BUFF")
	(_sk_hp_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_sk_hp_wrap["label"] as Label).text = "Sát thương:" if is_dmg else "Hồi HP:"
	(_sk_max_hp_wrap["box"] as Control).visible = is_buff
	(_sk_atk_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_sk_atk_wrap["label"] as Label).text = "Trừ ATK:" if is_dmg else "+ATK:"
	(_sk_def_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_sk_def_wrap["label"] as Label).text = "Trừ DEF:" if is_dmg else "+DEF:"
	_sk_pierce_chk.visible = is_dmg
	var meta_sk := StatusRegistry.get_status_meta(st) if not st.is_empty() else {}
	var sk_needs_val := (not st.is_empty()) and (meta_sk.get("input_fields", []) as Array).has("value")
	_sk_status_opt.visible = is_dmg
	(_sk_status_turns_wrap["box"] as Control).visible = (is_dmg and not st.is_empty())
	(_sk_status_val_wrap["box"] as Control).visible = (is_dmg and sk_needs_val)
	if sk_needs_val:
		var sk_lbl := "ST/lượt:"
		if st == StatusRegistry.REGEN:
			sk_lbl = "Hồi/lượt:"
		elif st == StatusRegistry.CHILL:
			sk_lbl = "-ATK:"
		elif st == StatusRegistry.VULNERABLE or st == StatusRegistry.FORTIFY:
			sk_lbl = "% giá trị:"
		(_sk_status_val_wrap["label"] as Label).text = sk_lbl
		var sk_sp := _sk_status_val_wrap["spin"] as SpinBox
		sk_sp.max_value = 100 if (st == StatusRegistry.VULNERABLE or st == StatusRegistry.FORTIFY) else 30
	_sk_dur_mode_opt.visible = (eff == "SPELL_IMMUNE")
	(_sk_turns_wrap["box"] as Control).visible = (eff == "SKILL_LOCK" or (eff == "SPELL_IMMUNE" and dm == "TURNS"))
	(_sk_turns_wrap["label"] as Label).text = "Lượt khóa:" if eff == "SKILL_LOCK" else "Số lượt:"
	(_sk_charges_wrap["box"] as Control).visible = (eff == "DAMAGE_IMMUNE" or (eff == "SPELL_IMMUNE" and dm == "HITS"))
	(_sk_charges_wrap["label"] as Label).text = "Số lần miễn:" if eff == "DAMAGE_IMMUNE" else "Số lần kháng:"


func _sync_custom_passive_ui() -> void:
	if _ps_effect_opt == null:
		return
	var trig := str(PASSIVE_TRIGGERS[_ps_trigger_opt.selected]["code"])
	var eff := str(SKILL_EFFECT_TYPES[_ps_effect_opt.selected]["code"])
	_refill_target_opt(_ps_target_opt, eff, true, trig)
	var dm := str(IMMUNE_DURATION_MODES[_ps_dur_mode_opt.selected]["code"])
	var st := str(SKILL_STATUS_OPTIONS[_ps_status_opt.selected]["code"])

	var is_dmg := (eff == "DAMAGE_DEBUFF")
	var is_buff := (eff == "BUFF")
	(_ps_hp_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_ps_hp_wrap["label"] as Label).text = "Sát thương:" if is_dmg else "Hồi HP:"
	(_ps_max_hp_wrap["box"] as Control).visible = is_buff
	(_ps_atk_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_ps_atk_wrap["label"] as Label).text = "Trừ ATK:" if is_dmg else "+ATK:"
	(_ps_def_wrap["box"] as Control).visible = (is_dmg or is_buff)
	(_ps_def_wrap["label"] as Label).text = "Trừ DEF:" if is_dmg else "+DEF:"
	_ps_pierce_chk.visible = is_dmg
	var meta_ps := StatusRegistry.get_status_meta(st) if not st.is_empty() else {}
	var ps_needs_val := (not st.is_empty()) and (meta_ps.get("input_fields", []) as Array).has("value")
	_ps_status_opt.visible = is_dmg
	(_ps_status_turns_wrap["box"] as Control).visible = (is_dmg and not st.is_empty())
	(_ps_status_val_wrap["box"] as Control).visible = (is_dmg and ps_needs_val)
	if ps_needs_val:
		var ps_lbl := "ST/lượt:"
		if st == StatusRegistry.REGEN:
			ps_lbl = "Hồi/lượt:"
		elif st == StatusRegistry.CHILL:
			ps_lbl = "-ATK:"
		elif st == StatusRegistry.VULNERABLE or st == StatusRegistry.FORTIFY:
			ps_lbl = "% giá trị:"
		(_ps_status_val_wrap["label"] as Label).text = ps_lbl
		var ps_sp := _ps_status_val_wrap["spin"] as SpinBox
		ps_sp.max_value = 100 if (st == StatusRegistry.VULNERABLE or st == StatusRegistry.FORTIFY) else 30
	_ps_dur_mode_opt.visible = (eff == "SPELL_IMMUNE")
	(_ps_turns_wrap["box"] as Control).visible = (eff == "SKILL_LOCK" or (eff == "SPELL_IMMUNE" and dm == "TURNS"))
	(_ps_turns_wrap["label"] as Label).text = "Lượt khóa:" if eff == "SKILL_LOCK" else "Số lượt:"
	(_ps_charges_wrap["box"] as Control).visible = (eff == "DAMAGE_IMMUNE" or (eff == "SPELL_IMMUNE" and dm == "HITS"))
	(_ps_charges_wrap["label"] as Label).text = "Số lần miễn:" if eff == "DAMAGE_IMMUNE" else "Số lần kháng:"


func _update_model_scale_label() -> void:
	if _model_scale_lbl == null or _model_scale_slider == null:
		return
	var lv := clampi(int(_model_scale_slider.value), 1, CreatureDef.MODEL_SCALE_STEPS)
	var pct := int(round(CreatureDef.scale_level_to_factor(lv) * 100.0))
	var tag := ""
	if lv == 1:
		tag = " • Nhỏ nhất"
	elif lv == CreatureDef.MODEL_SCALE_STEPS:
		tag = " • Lớn nhất"
	_model_scale_lbl.text = "Mức %d/%d (%d%%%s)" % [lv, CreatureDef.MODEL_SCALE_STEPS, pct, tag]


func _build_spell_fields(parent: VBoxContainer) -> void:
	# Hàng 1: Preset nhanh
	var r_preset := HBoxContainer.new()
	r_preset.add_theme_constant_override("separation", 8)
	parent.add_child(r_preset)
	var lp := Label.new()
	lp.text = "Mẫu phép nhanh:"
	lp.custom_minimum_size = Vector2(138, 0)
	r_preset.add_child(lp)
	_sp_preset_opt = OptionButton.new()
	_sp_preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sp_preset_opt.clip_text = true
	for p in SPELL_PRESETS:
		_sp_preset_opt.add_item(str(p["label"]))
	_sp_preset_opt.select(1)
	_sp_preset_opt.item_selected.connect(func(i: int):
		var code := str(SPELL_PRESETS[i]["code"])
		if code != "CUSTOM":
			_apply_spell_preset(code)
	)
	r_preset.add_child(_sp_preset_opt)

	# Hàng 2: Điều kiện kích hoạt & VFX
	var r_cond := HFlowContainer.new()
	r_cond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_cond.add_theme_constant_override("h_separation", 8)
	r_cond.add_theme_constant_override("v_separation", 4)
	parent.add_child(r_cond)
	var lc := Label.new()
	lc.text = "Điều kiện dùng:"
	lc.custom_minimum_size = Vector2(138, 0)
	r_cond.add_child(lc)
	_sp_cond_type_opt = OptionButton.new()
	_sp_cond_type_opt.custom_minimum_size = Vector2(180, 30)
	_sp_cond_type_opt.clip_text = true
	for c_opt in SPELL_CONDS:
		_sp_cond_type_opt.add_item(str(c_opt["label"]))
	_sp_cond_type_opt.item_selected.connect(func(_i):
		_sync_spell_global_ui()
		if not _suppress_spell_sync:
			_refresh_preview()
	)
	r_cond.add_child(_sp_cond_type_opt)
	_sp_cond_val_wrap = _add_compact_spin_wrap(r_cond, "Giá trị:", 1, 99, 2)
	(_sp_cond_val_wrap["spin"] as SpinBox).value_changed.connect(func(_v):
		if not _suppress_spell_sync:
			_refresh_preview()
	)
	_sp_cond_faction_opt = OptionButton.new()
	for f_opt in SPELL_FACTION_OPTS:
		_sp_cond_faction_opt.add_item(str(f_opt["label"]))
	_sp_cond_faction_opt.item_selected.connect(func(_i):
		if not _suppress_spell_sync:
			_refresh_preview()
	)
	r_cond.add_child(_sp_cond_faction_opt)

	var r_vfx := HBoxContainer.new()
	r_vfx.add_theme_constant_override("separation", 8)
	parent.add_child(r_vfx)
	var lv := Label.new()
	lv.text = "Hiệu ứng hình ảnh:"
	lv.custom_minimum_size = Vector2(138, 0)
	r_vfx.add_child(lv)
	_sp_vfx_opt = OptionButton.new()
	_sp_vfx_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sp_vfx_opt.clip_text = true
	for v_opt in SPELL_VFX_OPTS:
		_sp_vfx_opt.add_item(str(v_opt["label"]))
	_sp_vfx_opt.item_selected.connect(func(_i):
		if not _suppress_spell_sync:
			_refresh_preview()
	)
	r_vfx.add_child(_sp_vfx_opt)

	# Hàng 3: Mục tiêu chọn thủ công T0 / T1
	var r_slots := HFlowContainer.new()
	r_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_slots.add_theme_constant_override("h_separation", 8)
	r_slots.add_theme_constant_override("v_separation", 4)
	parent.add_child(r_slots)
	var ls := Label.new()
	ls.text = "Mục tiêu T0 / T1:"
	ls.custom_minimum_size = Vector2(138, 0)
	r_slots.add_child(ls)
	_sp_t0_opt = OptionButton.new()
	_sp_t0_opt.custom_minimum_size = Vector2(150, 30)
	for s_opt in SPELL_SLOT_OPTS:
		_sp_t0_opt.add_item(str(s_opt["label"]))
	_sp_t0_opt.select(1)
	_sp_t0_opt.item_selected.connect(func(_i):
		_sync_spell_global_ui()
		if not _suppress_spell_sync:
			_prune_removed_slot_targets()
			_rebuild_spell_steps_ui()
			_refresh_preview()
	)
	r_slots.add_child(_sp_t0_opt)

	_sp_t1_opt = OptionButton.new()
	_sp_t1_opt.custom_minimum_size = Vector2(150, 30)
	for s_opt in SPELL_SLOT_OPTS:
		_sp_t1_opt.add_item(str(s_opt["label"]))
	_sp_t1_opt.select(0)
	_sp_t1_opt.item_selected.connect(func(_i):
		_sync_spell_global_ui()
		if not _suppress_spell_sync:
			_prune_removed_slot_targets()
			_rebuild_spell_steps_ui()
			_refresh_preview()
	)
	r_slots.add_child(_sp_t1_opt)

	_sp_t1_distinct_chk = CheckBox.new()
	_sp_t1_distinct_chk.text = "T1 khác T0"
	_sp_t1_distinct_chk.toggled.connect(func(_b):
		if not _suppress_spell_sync:
			_refresh_preview()
	)
	r_slots.add_child(_sp_t1_distinct_chk)

	# Thanh tiêu đề danh sách tác động (1..4 bước)
	var steps_hdr := HBoxContainer.new()
	steps_hdr.add_theme_constant_override("separation", 8)
	parent.add_child(steps_hdr)
	var steps_lbl := Label.new()
	steps_lbl.text = "Danh sách tác động theo thứ tự (tối đa 4):"
	steps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steps_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	steps_hdr.add_child(steps_lbl)
	_sp_add_step_btn = Button.new()
	_sp_add_step_btn.text = "+ Thêm tác động"
	_sp_add_step_btn.custom_minimum_size = Vector2(132, 30)
	CartoonUITheme.style_button(_sp_add_step_btn, "green")
	_sp_add_step_btn.pressed.connect(func():
		if _spell_steps_data.size() >= SpellSpec.MAX_STEPS:
			return
		var t_def := "T0" if _sp_t0_opt.selected > 0 else "ALL_ENEMIES"
		_spell_steps_data.append(_default_spell_step_for_type("DAMAGE", "EFFECT", t_def))
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	steps_hdr.add_child(_sp_add_step_btn)

	_spell_steps_container = VBoxContainer.new()
	_spell_steps_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_steps_container.add_theme_constant_override("separation", 6)
	parent.add_child(_spell_steps_container)

	_apply_spell_preset("DAMAGE", false)


func _select_spell_slot_code(opt: OptionButton, code: String) -> void:
	if opt == null:
		return
	for i in range(SPELL_SLOT_OPTS.size()):
		if str(SPELL_SLOT_OPTS[i]["code"]) == code:
			opt.select(i)
			return


func _ensure_swap_land_slots_in_ui() -> void:
	if _sp_t0_opt == null or _sp_t1_opt == null:
		return
	var has_swap := false
	for st in _spell_steps_data:
		if str(st.get("effectType", "")).to_upper() == "SWAP_LAND":
			has_swap = true
			break
	if not has_swap:
		return
	var t0_code := str(SPELL_SLOT_OPTS[_sp_t0_opt.selected]["code"])
	var land_code := t0_code if SpellSpec.is_land_slot_filter(t0_code) else "ALLY_LAND"
	if not SpellSpec.is_land_slot_filter(t0_code):
		_select_spell_slot_code(_sp_t0_opt, land_code)
	var t1_code := str(SPELL_SLOT_OPTS[_sp_t1_opt.selected]["code"])
	if t1_code != land_code:
		_select_spell_slot_code(_sp_t1_opt, land_code)
	if _sp_t1_distinct_chk != null:
		_sp_t1_distinct_chk.button_pressed = true
	_sync_spell_global_ui()


func _prune_removed_slot_targets() -> void:
	_ensure_swap_land_slots_in_ui()
	var has_t0 := _sp_t0_opt != null and _sp_t0_opt.selected > 0
	var has_t1 := has_t0 and _sp_t1_opt != null and _sp_t1_opt.selected > 0
	for i in range(_spell_steps_data.size()):
		var st: Dictionary = _spell_steps_data[i]
		var tm := str(st.get("targetMode", "")).to_upper()
		var needs_replace := ((tm == "T0" or tm == "ADJACENT_TO_T0") and not has_t0) or (tm == "T1" and not has_t1)
		if not needs_replace:
			continue
		var eff_type := str(st.get("effectType", "")).to_upper()
		if eff_type == "SWAP_LAND":
			st["targetMode"] = "T0"
		elif eff_type in ["APPLY_LAND_STATUS", "CLEAR_LAND_STATUS"]:
			if has_t0:
				st["targetMode"] = "T0"
			else:
				st["targetMode"] = "ALL_ENEMY_LANDS" if SpellSpec.is_step_offensive(st) else "ALL_ALLY_LANDS"
		elif eff_type == "SACRIFICE_ALLY":
			st["targetMode"] = "LOWEST_HP_ALLY"
		elif SpellSpec.is_step_hostile(st) or eff_type == "DISPEL":
			st["targetMode"] = "T0" if has_t0 else "ALL_ENEMIES"
		else:
			st["targetMode"] = "T0" if has_t0 else "ALL_ALLIES"
		_spell_steps_data[i] = st


func _sync_spell_global_ui() -> void:
	if _sp_cond_type_opt == null:
		return
	var ct := str(SPELL_CONDS[_sp_cond_type_opt.selected]["code"])
	var cv_box: Control = _sp_cond_val_wrap["box"]
	var cv_lbl: Label = _sp_cond_val_wrap["label"]
	var cv_sp: SpinBox = _sp_cond_val_wrap["spin"]
	match ct:
		"FROM_TURN":
			cv_box.visible = true
			cv_lbl.text = "Từ lượt ≥:"
			cv_sp.min_value = 1
			cv_sp.max_value = 30
		"MIN_ALLIES":
			cv_box.visible = true
			cv_lbl.text = "Đồng minh ≥:"
			cv_sp.min_value = 1
			cv_sp.max_value = 5
		"HERO_HP_BELOW_PCT":
			cv_box.visible = true
			cv_lbl.text = "HP < %:"
			cv_sp.min_value = 1
			cv_sp.max_value = 99
		_:
			cv_box.visible = false
	_sp_cond_faction_opt.visible = (ct == "HAS_FACTION")

	var has_t0 := _sp_t0_opt.selected > 0
	_sp_t1_opt.visible = has_t0
	if not has_t0 and _sp_t1_opt.selected != 0:
		_sp_t1_opt.select(0)
	_sp_t1_distinct_chk.visible = has_t0 and _sp_t1_opt.selected > 0
	if _sp_add_step_btn != null:
		_sp_add_step_btn.disabled = _spell_steps_data.size() >= SpellSpec.MAX_STEPS


func _default_spell_step_for_type(eff_type: String, role: String = "EFFECT", default_tm: String = "T0") -> Dictionary:
	var tm := default_tm
	var has_t0 := _sp_t0_opt != null and _sp_t0_opt.selected > 0
	match eff_type:
		"DRAW", "REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK":
			tm = "SELF_PLAYER"
		"PAY_HERO_HP", "HEAL_HERO":
			tm = "SELF_HERO"
		"DAMAGE_HERO":
			tm = "ENEMY_HERO"
		"SACRIFICE_ALLY":
			tm = "T0" if (_sp_t0_opt != null and _sp_t0_opt.selected == 2) else "LOWEST_HP_ALLY"
		"SWAP_LAND":
			tm = "T0"
		"APPLY_LAND_STATUS":
			tm = "T0" if has_t0 else "ALL_ENEMY_LANDS"
		"CLEAR_LAND_STATUS":
			tm = "T0" if has_t0 else "ALL_ALLY_LANDS"
	var step := {
		"role": role,
		"runIf": "ALWAYS",
		"effectType": eff_type,
		"targetMode": tm,
	}
	match eff_type:
		"PAY_HERO_HP":
			step["amount"] = 10
		"DAMAGE":
			step["amount"] = 12
			step["armorPierce"] = false
		"DAMAGE_HERO":
			step["amount"] = 10
		"EXECUTE":
			step["thresholdPct"] = 30
			step["fallbackDamage"] = 6
			step["armorPierce"] = false
		"HEAL", "HEAL_HERO":
			step["amount"] = 10
		"STAT_BUFF":
			step["stat"] = "ATK"
			step["amount"] = 4
			step["turns"] = 0
		"STAT_DEBUFF":
			step["stat"] = "ATK"
			step["op"] = "ADD"
			step["amount"] = 3
			step["turns"] = 2
		"APPLY_STATUS":
			var st_def := StatusRegistry.BURN
			step["status"] = st_def
			step["turns"] = 2
			step["value"] = StatusRegistry.get_default_value(st_def)
			step["charges"] = 1
		"CLEANSE", "DISPEL":
			step["tag"] = ""
			step["maxRemove"] = 0
		"MODIFY_COOLDOWN":
			step["mode"] = "DELTA"
			step["delta"] = -1
			step["restoreOncePerMatch"] = false
		"DRAW":
			step["amount"] = 2
		"APPLY_LAND_STATUS":
			step["landStatus"] = LandState.LAND_HAZARD
			step["turns"] = 2
			step["value"] = LandState.DEFAULT_HAZARD_DAMAGE
			step["stat"] = "ATK"
		"CLEAR_LAND_STATUS":
			step["landStatus"] = "DEBUFF"
		"SWAP_LAND":
			pass
		"REVIVE":
			step["revivePool"] = "SELF"
			step["hpPct"] = 100
			step["atkBonus"] = 0
			step["defBonus"] = 0
		"REVEAL_ZONE":
			step["turns"] = 1
		"PEEK_AND_DISCARD", "SEARCH_DECK":
			pass
	return step


func _apply_spell_preset(code: String, do_refresh: bool = true) -> void:
	var preset_spec: Dictionary = {}
	match code:
		"BUFF_HEAL":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "HOLY",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ALLY_CREATURE", "label": "1 Đồng Minh", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "HEAL", "targetMode": "T0", "amount": 10},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "STAT_BUFF", "targetMode": "T0", "stat": "ATK", "amount": 3, "turns": 2},
				],
			}
		"CONTROL":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "ICE",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE", "label": "1 Quái Địch", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "STUN", "turns": 1, "value": 0, "charges": 0},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "VULNERABLE", "turns": 2, "value": 30, "charges": 0},
				],
			}
		"DISPEL_NUKE":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "SHADOW",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE", "label": "1 Quái Địch", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DISPEL", "targetMode": "T0", "tag": "", "maxRemove": 0},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 14, "armorPierce": true},
				],
			}
		"CLEANSE_GUARD":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "HOLY",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ALLY_CREATURE", "label": "1 Đồng Minh", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "CLEANSE", "targetMode": "T0", "tag": "", "maxRemove": 0},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "SPELL_IMMUNE", "turns": 0, "value": 0, "charges": 1},
				],
			}
		"COST_DRAW":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "SHADOW",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [],
				"steps": [
					{"role": "COST", "runIf": "ALWAYS", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 10},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 3},
				],
			}
		"TWO_TARGET":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "LIGHTNING",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [
					{"id": "T0", "filter": "ALLY_CREATURE", "label": "1 Đồng Minh", "distinct": false},
					{"id": "T1", "filter": "ENEMY_CREATURE", "label": "1 Quái Địch", "distinct": true},
				],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "STAT_BUFF", "targetMode": "T0", "stat": "ATK", "amount": 4, "turns": 0},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T1", "amount": 10, "armorPierce": false},
				],
			}
		"LAND_SEAL":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "SHADOW",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_SEAL", "turns": 2, "value": 0, "stat": ""},
				],
			}
		"LAND_HAZARD":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "POISON",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_HAZARD", "turns": 3, "value": 5, "stat": ""},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_LAND_STATUS", "targetMode": "ADJACENT_TO_T0", "landStatus": "LAND_HAZARD", "turns": 2, "value": 3, "stat": ""},
				],
			}
		"LAND_BLESS_SWAP":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "HOLY",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [
					{"id": "T0", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": false},
					{"id": "T1", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": true},
				],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_BLESSING", "turns": 3, "value": 4, "stat": "ATK"},
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "SWAP_LAND", "targetMode": "T0"},
				],
			}
		"REVIVE":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "HOLY",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "REVIVE", "targetMode": "SELF_PLAYER", "revivePool": "SELF", "hpPct": 80, "atkBonus": 2, "defBonus": 0},
				],
			}
		"REVEAL_HAND":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "ARCANE",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "REVEAL_ZONE", "targetMode": "SELF_PLAYER", "turns": 2},
				],
			}
		"SEARCH_DECK":
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "ARCANE",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "SEARCH_DECK", "targetMode": "SELF_PLAYER"},
				],
			}
		_:
			preset_spec = {
				"schemaVersion": 2,
				"vfxStyle": "FIRE",
				"castCondition": {"type": "NONE", "value": 0, "faction": ""},
				"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE", "label": "1 Quái Địch", "distinct": false}],
				"steps": [
					{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 12, "armorPierce": false},
				],
			}
	_load_spell_spec_into_ui(preset_spec, false)
	if do_refresh:
		_refresh_preview()


func _select_opt_by_meta(opt: OptionButton, target_val: String) -> void:
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == target_val:
			opt.select(i)
			return
	if opt.item_count > 0:
		opt.select(0)


func _allowed_target_modes_for_effect(eff_type: String) -> Array[String]:
	var out: Array[String] = []
	match eff_type:
		"DRAW", "REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK":
			out.append("SELF_PLAYER")
		"PAY_HERO_HP":
			out.append("SELF_HERO")
		"HEAL_HERO":
			out.append("SELF_HERO")
			out.append("ENEMY_HERO")
		"DAMAGE_HERO":
			out.append("ENEMY_HERO")
			out.append("SELF_HERO")
		"SWAP_LAND":
			out.append("T0")
		"APPLY_LAND_STATUS", "CLEAR_LAND_STATUS":
			if _sp_t0_opt != null and _sp_t0_opt.selected > 0:
				out.append("T0")
				out.append("ADJACENT_TO_T0")
			if _sp_t1_opt != null and _sp_t1_opt.selected > 0:
				out.append("T1")
			out.append("ALL_ENEMY_LANDS")
			out.append("ALL_ALLY_LANDS")
			out.append("ALL_LANDS")
		"SACRIFICE_ALLY":
			if _sp_t0_opt != null and _sp_t0_opt.selected > 0:
				out.append("T0")
			if _sp_t1_opt != null and _sp_t1_opt.selected > 0:
				out.append("T1")
			out.append("LOWEST_HP_ALLY")
			out.append("ALL_ALLIES")
		_:
			if _sp_t0_opt != null and _sp_t0_opt.selected > 0:
				out.append("T0")
			if _sp_t1_opt != null and _sp_t1_opt.selected > 0:
				out.append("T1")
			if _sp_t0_opt != null and _sp_t0_opt.selected > 0:
				out.append("ADJACENT_TO_T0")
			for tm in [
				"ALL_ENEMIES", "ALL_ALLIES", "ALL_CREATURES",
				"FACTION_ALLIES", "FACTION_ENEMIES",
				"LOWEST_HP_ALLY", "LOWEST_ATK_ALLY", "LOWEST_DEF_ALLY", "HIGHEST_ATK_ALLY",
				"LOWEST_HP_ENEMY", "HIGHEST_ATK_ENEMY", "LOWEST_DEF_ENEMY",
			]:
				out.append(tm)
	return out


func _rebuild_spell_steps_ui() -> void:
	if _spell_steps_container == null:
		return
	for ch in _spell_steps_container.get_children():
		ch.queue_free()
	if _sp_add_step_btn != null:
		_sp_add_step_btn.disabled = _spell_steps_data.size() >= SpellSpec.MAX_STEPS
	for i in range(_spell_steps_data.size()):
		var card_panel := _build_single_spell_step_card(i, _spell_steps_data[i])
		_spell_steps_container.add_child(card_panel)


func _build_single_spell_step_card(idx: int, step: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st_box := StyleBoxFlat.new()
	var is_cost := str(step.get("role", "EFFECT")) == "COST"
	st_box.bg_color = Color(0.99, 0.93, 0.91, 1.0) if is_cost else Color(0.95, 0.96, 1.0, 1.0)
	st_box.border_width_left = 2
	st_box.border_width_top = 2
	st_box.border_width_right = 2
	st_box.border_width_bottom = 2
	st_box.border_color = Color(0.76, 0.34, 0.30) if is_cost else Color(0.42, 0.54, 0.78)
	st_box.corner_radius_top_left = 8
	st_box.corner_radius_top_right = 8
	st_box.corner_radius_bottom_left = 8
	st_box.corner_radius_bottom_right = 8
	st_box.content_margin_left = 8
	st_box.content_margin_right = 8
	st_box.content_margin_top = 6
	st_box.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", st_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header: #N, role, runIf, ▲, ▼, ✕
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var num_lbl := Label.new()
	num_lbl.text = "#%d" % (idx + 1)
	num_lbl.custom_minimum_size = Vector2(24, 0)
	num_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	hdr.add_child(num_lbl)

	var role_opt := OptionButton.new()
	for r_opt in SPELL_ROLES:
		role_opt.add_item(str(r_opt["label"]))
		role_opt.set_item_metadata(role_opt.item_count - 1, str(r_opt["code"]))
	_select_opt_by_meta(role_opt, str(step.get("role", "EFFECT")))
	role_opt.item_selected.connect(func(sel: int):
		var new_role := str(role_opt.get_item_metadata(sel))
		if new_role == "COST":
			_spell_steps_data[idx] = _default_spell_step_for_type("PAY_HERO_HP", "COST", "SELF_HERO")
		else:
			_spell_steps_data[idx] = _default_spell_step_for_type("DAMAGE", "EFFECT", "T0" if _sp_t0_opt.selected > 0 else "ALL_ENEMIES")
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	hdr.add_child(role_opt)

	var run_opt := OptionButton.new()
	run_opt.visible = not is_cost
	for ri in SPELL_RUN_IFS:
		run_opt.add_item(str(ri["label"]))
		run_opt.set_item_metadata(run_opt.item_count - 1, str(ri["code"]))
	_select_opt_by_meta(run_opt, str(step.get("runIf", "ALWAYS")))
	run_opt.item_selected.connect(func(sel: int):
		_spell_steps_data[idx]["runIf"] = str(run_opt.get_item_metadata(sel))
		_sp_preset_opt.select(0)
		_refresh_preview()
	)
	hdr.add_child(run_opt)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(spacer)

	var up_btn := Button.new()
	up_btn.text = "▲"
	up_btn.disabled = (idx == 0)
	up_btn.custom_minimum_size = Vector2(28, 26)
	up_btn.pressed.connect(func():
		if idx <= 0:
			return
		var tmp: Dictionary = _spell_steps_data[idx - 1]
		_spell_steps_data[idx - 1] = _spell_steps_data[idx]
		_spell_steps_data[idx] = tmp
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	hdr.add_child(up_btn)

	var down_btn := Button.new()
	down_btn.text = "▼"
	down_btn.disabled = (idx >= _spell_steps_data.size() - 1)
	down_btn.custom_minimum_size = Vector2(28, 26)
	down_btn.pressed.connect(func():
		if idx >= _spell_steps_data.size() - 1:
			return
		var tmp: Dictionary = _spell_steps_data[idx + 1]
		_spell_steps_data[idx + 1] = _spell_steps_data[idx]
		_spell_steps_data[idx] = tmp
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	hdr.add_child(down_btn)

	var rm_btn := Button.new()
	rm_btn.text = "✕"
	rm_btn.disabled = (_spell_steps_data.size() <= 1)
	rm_btn.custom_minimum_size = Vector2(28, 26)
	rm_btn.pressed.connect(func():
		if _spell_steps_data.size() <= 1:
			return
		_spell_steps_data.remove_at(idx)
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	hdr.add_child(rm_btn)

	# Row 2: effectType & targetMode (+ faction if FACTION_*)
	var row2 := HFlowContainer.new()
	row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_theme_constant_override("h_separation", 6)
	row2.add_theme_constant_override("v_separation", 4)
	vbox.add_child(row2)

	var eff_type := str(step.get("effectType", "DAMAGE"))
	var eff_opt := OptionButton.new()
	eff_opt.custom_minimum_size = Vector2(180, 28)
	eff_opt.clip_text = true
	var eff_pool: Array = SpellSpec.COST_EFFECT_TYPES if is_cost else SpellSpec.MAIN_EFFECT_TYPES
	for ec in eff_pool:
		var ec_str := str(ec)
		eff_opt.add_item(str(SPELL_EFFECT_LABELS.get(ec_str, ec_str)))
		eff_opt.set_item_metadata(eff_opt.item_count - 1, ec_str)
	_select_opt_by_meta(eff_opt, eff_type)
	eff_opt.item_selected.connect(func(sel: int):
		var new_eff := str(eff_opt.get_item_metadata(sel))
		var cur_run := str(_spell_steps_data[idx].get("runIf", "ALWAYS"))
		var def_tm := "T0" if _sp_t0_opt.selected > 0 else "ALL_ENEMIES"
		var fresh := _default_spell_step_for_type(new_eff, "COST" if is_cost else "EFFECT", def_tm)
		fresh["runIf"] = cur_run
		_spell_steps_data[idx] = fresh
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	row2.add_child(eff_opt)

	var tm_cur := str(step.get("targetMode", "T0"))
	var allowed_tms := _allowed_target_modes_for_effect(eff_type)
	if not allowed_tms.has(tm_cur) and not tm_cur.is_empty():
		allowed_tms.insert(0, tm_cur)
	var tm_opt := OptionButton.new()
	tm_opt.custom_minimum_size = Vector2(170, 28)
	tm_opt.clip_text = true
	for tm_c in allowed_tms:
		tm_opt.add_item(str(SPELL_TARGET_LABELS.get(tm_c, tm_c)))
		tm_opt.set_item_metadata(tm_opt.item_count - 1, tm_c)
	_select_opt_by_meta(tm_opt, tm_cur)
	tm_opt.item_selected.connect(func(sel: int):
		_spell_steps_data[idx]["targetMode"] = str(tm_opt.get_item_metadata(sel))
		if str(tm_opt.get_item_metadata(sel)) in ["FACTION_ALLIES", "FACTION_ENEMIES"] and str(_spell_steps_data[idx].get("faction", "")).is_empty():
			_spell_steps_data[idx]["faction"] = "CORN"
		_sp_preset_opt.select(0)
		_rebuild_spell_steps_ui()
		_refresh_preview()
	)
	row2.add_child(tm_opt)

	if tm_cur in ["FACTION_ALLIES", "FACTION_ENEMIES"]:
		var f_opt := OptionButton.new()
		for fo in SPELL_FACTION_OPTS:
			f_opt.add_item(str(fo["label"]))
			f_opt.set_item_metadata(f_opt.item_count - 1, str(fo["code"]))
		_select_opt_by_meta(f_opt, SpellSpec.normalize_faction(str(step.get("faction", "CORN"))))
		f_opt.item_selected.connect(func(sel: int):
			_spell_steps_data[idx]["faction"] = str(f_opt.get_item_metadata(sel))
			_refresh_preview()
		)
		row2.add_child(f_opt)

	# Row 3: Dynamic parameter controls by effectType
	var params := HFlowContainer.new()
	params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params.add_theme_constant_override("h_separation", 8)
	params.add_theme_constant_override("v_separation", 4)
	vbox.add_child(params)

	match eff_type:
		"PAY_HERO_HP":
			var w := _add_compact_spin_wrap(params, "HP trả:", 1, 99, maxi(1, int(step.get("amount", 10))))
			(w["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
		"DAMAGE":
			var w_amt := _add_compact_spin_wrap(params, "ST:", 1, 99, maxi(1, int(step.get("amount", 10))))
			(w_amt["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
			var chk := CheckBox.new()
			chk.text = "Xuyên giáp"
			chk.button_pressed = bool(step.get("armorPierce", false))
			chk.toggled.connect(func(b: bool):
				_spell_steps_data[idx]["armorPierce"] = b
				_refresh_preview()
			)
			params.add_child(chk)
		"DAMAGE_HERO":
			var wh := _add_compact_spin_wrap(params, "ST tướng:", 1, 99, maxi(1, int(step.get("amount", 10))))
			(wh["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
		"EXECUTE":
			var w_pct := _add_compact_spin_wrap(params, "Ngưỡng %HP:", 1, 100, clampi(int(step.get("thresholdPct", 30)), 1, 100))
			(w_pct["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["thresholdPct"] = int(v)
				_refresh_preview()
			)
			var w_fb := _add_compact_spin_wrap(params, "ST phụ:", 0, 99, maxi(0, int(step.get("fallbackDamage", 0))))
			(w_fb["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["fallbackDamage"] = int(v)
				_refresh_preview()
			)
			var chk_ex := CheckBox.new()
			chk_ex.text = "Xuyên giáp"
			chk_ex.button_pressed = bool(step.get("armorPierce", false))
			chk_ex.toggled.connect(func(b: bool):
				_spell_steps_data[idx]["armorPierce"] = b
				_refresh_preview()
			)
			params.add_child(chk_ex)
		"HEAL", "HEAL_HERO":
			var wl := "Hồi HP tướng:" if eff_type == "HEAL_HERO" else "Hồi HP:"
			var w_heal := _add_compact_spin_wrap(params, wl, 1, 99, maxi(1, int(step.get("amount", 10))))
			(w_heal["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
		"STAT_BUFF":
			var stat_opt := OptionButton.new()
			for sc in [["ATK", "ATK"], ["DEF", "DEF"], ["MAX_HP", "HP Tối Đa"]]:
				stat_opt.add_item(str(sc[1]))
				stat_opt.set_item_metadata(stat_opt.item_count - 1, str(sc[0]))
			var cur_stat := str(step.get("stat", "ATK")).to_upper()
			_select_opt_by_meta(stat_opt, cur_stat)
			stat_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["stat"] = str(stat_opt.get_item_metadata(sel))
				if str(stat_opt.get_item_metadata(sel)) == "MAX_HP":
					_spell_steps_data[idx]["turns"] = 0
				_rebuild_spell_steps_ui()
				_refresh_preview()
			)
			params.add_child(stat_opt)
			var w_bv := _add_compact_spin_wrap(params, "+Giá trị:", 1, 99, maxi(1, int(step.get("amount", 4))))
			(w_bv["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
			if cur_stat != "MAX_HP":
				var w_bt := _add_compact_spin_wrap(params, "Lượt (0=vv):", 0, 10, maxi(0, int(step.get("turns", 0))))
				(w_bt["spin"] as SpinBox).value_changed.connect(func(v: float):
					_spell_steps_data[idx]["turns"] = int(v)
					_refresh_preview()
				)
		"STAT_DEBUFF":
			var d_stat_opt := OptionButton.new()
			for sc in [["ATK", "ATK"], ["DEF", "DEF"]]:
				d_stat_opt.add_item(str(sc[1]))
				d_stat_opt.set_item_metadata(d_stat_opt.item_count - 1, str(sc[0]))
			_select_opt_by_meta(d_stat_opt, str(step.get("stat", "ATK")).to_upper())
			d_stat_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["stat"] = str(d_stat_opt.get_item_metadata(sel))
				_refresh_preview()
			)
			params.add_child(d_stat_opt)
			var op_opt := OptionButton.new()
			op_opt.add_item("- Trừ")
			op_opt.set_item_metadata(0, "ADD")
			op_opt.add_item("= Đặt về")
			op_opt.set_item_metadata(1, "SET")
			_select_opt_by_meta(op_opt, str(step.get("op", "ADD")).to_upper())
			op_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["op"] = str(op_opt.get_item_metadata(sel))
				_refresh_preview()
			)
			params.add_child(op_opt)
			var w_dv := _add_compact_spin_wrap(params, "Giá trị:", 0, 99, maxi(0, int(step.get("amount", 3))))
			(w_dv["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
			var w_dt := _add_compact_spin_wrap(params, "Lượt (0=vv):", 0, 10, maxi(0, int(step.get("turns", 2))))
			(w_dt["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["turns"] = int(v)
				_refresh_preview()
			)
		"APPLY_STATUS":
			var st_opt := OptionButton.new()
			st_opt.custom_minimum_size = Vector2(180, 28)
			st_opt.clip_text = true
			for s_code in StatusRegistry.list_all_codes():
				st_opt.add_item("%s (%s)" % [StatusRegistry.get_label(s_code), s_code])
				st_opt.set_item_metadata(st_opt.item_count - 1, s_code)
			var cur_st := str(step.get("status", StatusRegistry.BURN)).to_upper()
			if cur_st.is_empty():
				cur_st = StatusRegistry.BURN
				step["status"] = cur_st
			_select_opt_by_meta(st_opt, cur_st)
			st_opt.item_selected.connect(func(sel: int):
				var picked_st := str(st_opt.get_item_metadata(sel))
				_spell_steps_data[idx]["status"] = picked_st
				var dv := StatusRegistry.get_default_value(picked_st)
				_spell_steps_data[idx]["value"] = dv
				if picked_st == StatusRegistry.DAMAGE_IMMUNE:
					_spell_steps_data[idx]["turns"] = 0
					_spell_steps_data[idx]["charges"] = maxi(1, int(_spell_steps_data[idx].get("charges", 1)))
				elif picked_st == StatusRegistry.SPELL_IMMUNE:
					_spell_steps_data[idx]["turns"] = 0
					_spell_steps_data[idx]["charges"] = 1
				else:
					_spell_steps_data[idx]["turns"] = maxi(1, int(_spell_steps_data[idx].get("turns", 2)))
					_spell_steps_data[idx]["charges"] = 0
				_rebuild_spell_steps_ui()
				_refresh_preview()
			)
			params.add_child(st_opt)
			var meta := StatusRegistry.get_status_meta(cur_st)
			var fields: Array = meta.get("input_fields", ["turns"]) if meta.get("input_fields", ["turns"]) is Array else ["turns"]
			var sp_turns_ref: Array = [null]
			var sp_charges_ref: Array = [null]
			var init_turns := int(step.get("turns", 2))
			var init_charges := int(step.get("charges", 1))
			if cur_st == StatusRegistry.SPELL_IMMUNE:
				if init_charges > 0:
					init_turns = 0
					step["turns"] = 0
				elif init_turns <= 0:
					init_turns = 1
					step["turns"] = 1
					init_charges = 0
					step["charges"] = 0
			if fields.has("turns"):
				var t_min := 0 if cur_st == StatusRegistry.SPELL_IMMUNE else 1
				var w_st := _add_compact_spin_wrap(params, "Số lượt:", t_min, 10, maxi(t_min, init_turns))
				var t_spin: SpinBox = w_st["spin"]
				sp_turns_ref[0] = t_spin
				t_spin.value_changed.connect(func(v: float):
					var tv := int(v)
					if cur_st == StatusRegistry.SPELL_IMMUNE:
						if tv > 0:
							_spell_steps_data[idx]["turns"] = tv
							_spell_steps_data[idx]["charges"] = 0
							if sp_charges_ref[0] != null:
								(sp_charges_ref[0] as SpinBox).set_value_no_signal(0)
						elif int(_spell_steps_data[idx].get("charges", 0)) <= 0:
							_spell_steps_data[idx]["turns"] = 1
							t_spin.set_value_no_signal(1)
						else:
							_spell_steps_data[idx]["turns"] = 0
					else:
						_spell_steps_data[idx]["turns"] = tv
					_refresh_preview()
				)
			if fields.has("charges"):
				var ch_min := 0 if cur_st == StatusRegistry.SPELL_IMMUNE else 1
				var w_ch := _add_compact_spin_wrap(params, "Số lần:", ch_min, 10, maxi(ch_min, init_charges))
				var ch_spin: SpinBox = w_ch["spin"]
				sp_charges_ref[0] = ch_spin
				ch_spin.value_changed.connect(func(v: float):
					var cv := int(v)
					if cur_st == StatusRegistry.SPELL_IMMUNE:
						if cv > 0:
							_spell_steps_data[idx]["charges"] = cv
							_spell_steps_data[idx]["turns"] = 0
							if sp_turns_ref[0] != null:
								(sp_turns_ref[0] as SpinBox).set_value_no_signal(0)
						elif int(_spell_steps_data[idx].get("turns", 0)) <= 0:
							_spell_steps_data[idx]["charges"] = 1
							ch_spin.set_value_no_signal(1)
						else:
							_spell_steps_data[idx]["charges"] = 0
					else:
						_spell_steps_data[idx]["charges"] = cv
					_refresh_preview()
				)
			if fields.has("value"):
				var w_sv := _add_compact_spin_wrap(params, "Giá trị:", 0, 99, maxi(0, int(step.get("value", StatusRegistry.get_default_value(cur_st)))))
				(w_sv["spin"] as SpinBox).value_changed.connect(func(v: float):
					_spell_steps_data[idx]["value"] = int(v)
					_refresh_preview()
				)
		"CLEANSE", "DISPEL":
			var tag_opt := OptionButton.new()
			tag_opt.custom_minimum_size = Vector2(150, 28)
			for tg in SPELL_TAG_OPTS:
				tag_opt.add_item(str(tg["label"]))
				tag_opt.set_item_metadata(tag_opt.item_count - 1, str(tg["code"]))
			_select_opt_by_meta(tag_opt, str(step.get("tag", "")).to_upper())
			tag_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["tag"] = str(tag_opt.get_item_metadata(sel))
				_refresh_preview()
			)
			params.add_child(tag_opt)
			var w_mr := _add_compact_spin_wrap(params, "Tối đa (0=hết):", 0, 10, maxi(0, int(step.get("maxRemove", 0))))
			(w_mr["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["maxRemove"] = int(v)
				_refresh_preview()
			)
		"MODIFY_COOLDOWN":
			var cd_opt := OptionButton.new()
			cd_opt.add_item("Cộng/Trừ lượt")
			cd_opt.set_item_metadata(0, "DELTA")
			cd_opt.add_item("Đặt lại (RESET)")
			cd_opt.set_item_metadata(1, "RESET")
			var cur_cd_mode := str(step.get("mode", "DELTA")).to_upper()
			_select_opt_by_meta(cd_opt, cur_cd_mode)
			cd_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["mode"] = str(cd_opt.get_item_metadata(sel))
				_rebuild_spell_steps_ui()
				_refresh_preview()
			)
			params.add_child(cd_opt)
			if cur_cd_mode == "RESET":
				var once_chk := CheckBox.new()
				once_chk.text = "Mở lại 1 lần/trận"
				once_chk.button_pressed = bool(step.get("restoreOncePerMatch", false))
				once_chk.toggled.connect(func(b: bool):
					_spell_steps_data[idx]["restoreOncePerMatch"] = b
					_refresh_preview()
				)
				params.add_child(once_chk)
			else:
				var w_cd := _add_compact_spin_wrap(params, "Lượt (+/-):", -10, 10, int(step.get("delta", -1)))
				(w_cd["spin"] as SpinBox).value_changed.connect(func(v: float):
					_spell_steps_data[idx]["delta"] = int(v)
					_refresh_preview()
				)
		"DRAW":
			var w_dr := _add_compact_spin_wrap(params, "Số lá:", 1, 7, maxi(1, int(step.get("amount", 2))))
			(w_dr["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["amount"] = int(v)
				_refresh_preview()
			)
		"APPLY_LAND_STATUS":
			var ls_opt := OptionButton.new()
			ls_opt.custom_minimum_size = Vector2(220, 28)
			ls_opt.clip_text = true
			for lo in SPELL_LAND_STATUS_OPTS:
				ls_opt.add_item(str(lo["label"]))
				ls_opt.set_item_metadata(ls_opt.item_count - 1, str(lo["code"]))
			var cur_ls := str(step.get("landStatus", LandState.LAND_HAZARD)).to_upper()
			if not LandState.is_valid_status(cur_ls):
				cur_ls = LandState.LAND_HAZARD
				step["landStatus"] = cur_ls
			_select_opt_by_meta(ls_opt, cur_ls)
			ls_opt.item_selected.connect(func(sel: int):
				var picked_ls := str(ls_opt.get_item_metadata(sel))
				_spell_steps_data[idx]["landStatus"] = picked_ls
				_spell_steps_data[idx]["value"] = LandState.get_default_value(picked_ls)
				if picked_ls == LandState.LAND_BLESSING and str(_spell_steps_data[idx].get("stat", "")).is_empty():
					_spell_steps_data[idx]["stat"] = "ATK"
				_rebuild_spell_steps_ui()
				_refresh_preview()
			)
			params.add_child(ls_opt)
			var w_lt := _add_compact_spin_wrap(params, "Số lượt:", 1, 10, maxi(1, int(step.get("turns", 2))))
			(w_lt["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["turns"] = int(v)
				_refresh_preview()
			)
			if cur_ls == LandState.LAND_HAZARD or (StatusRegistry.is_elemental(cur_ls) and StatusRegistry.get_default_value(cur_ls) > 0):
				var def_lv := maxi(1, LandState.get_default_value(cur_ls))
				var lv_lbl := "-ATK:" if cur_ls == StatusRegistry.CHILL else "ST/lượt:"
				var w_lv := _add_compact_spin_wrap(params, lv_lbl, 1, 50, maxi(1, int(step.get("value", def_lv))))
				(w_lv["spin"] as SpinBox).value_changed.connect(func(v: float):
					_spell_steps_data[idx]["value"] = int(v)
					_refresh_preview()
				)
			elif cur_ls == LandState.LAND_BLESSING:
				var b_stat_opt := OptionButton.new()
				for sc in [["ATK", "ATK"], ["DEF", "DEF"]]:
					b_stat_opt.add_item(str(sc[1]))
					b_stat_opt.set_item_metadata(b_stat_opt.item_count - 1, str(sc[0]))
				var cur_bs := "DEF" if str(step.get("stat", "ATK")).to_upper() == "DEF" else "ATK"
				_select_opt_by_meta(b_stat_opt, cur_bs)
				b_stat_opt.item_selected.connect(func(sel: int):
					_spell_steps_data[idx]["stat"] = str(b_stat_opt.get_item_metadata(sel))
					_refresh_preview()
				)
				params.add_child(b_stat_opt)
				var w_bv := _add_compact_spin_wrap(params, "+Aura:", 1, 50, maxi(1, int(step.get("value", LandState.DEFAULT_BLESSING_VALUE))))
				(w_bv["spin"] as SpinBox).value_changed.connect(func(v: float):
					_spell_steps_data[idx]["value"] = int(v)
					_refresh_preview()
				)
		"CLEAR_LAND_STATUS":
			var clr_opt := OptionButton.new()
			clr_opt.custom_minimum_size = Vector2(220, 28)
			clr_opt.clip_text = true
			for co in SPELL_LAND_CLEAR_OPTS:
				clr_opt.add_item(str(co["label"]))
				clr_opt.set_item_metadata(clr_opt.item_count - 1, str(co["code"]))
			_select_opt_by_meta(clr_opt, str(step.get("landStatus", "")).to_upper())
			clr_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["landStatus"] = str(clr_opt.get_item_metadata(sel))
				_refresh_preview()
			)
			params.add_child(clr_opt)
		"SWAP_LAND":
			var sw_hint := Label.new()
			sw_hint.text = "Đổi vị trí quái vật giữa Ô Đất T0 và T1 (cùng một phe)."
			sw_hint.add_theme_font_size_override("font_size", 11)
			sw_hint.add_theme_color_override("font_color", Color(0.28, 0.34, 0.48))
			params.add_child(sw_hint)
		"REVIVE":
			var rp_opt := OptionButton.new()
			rp_opt.custom_minimum_size = Vector2(150, 28)
			for po in [["SELF", "Mộ Phe Ta"], ["ENEMY", "Mộ Đối Thủ"], ["ANY", "Cả 2 Mộ"]]:
				rp_opt.add_item(str(po[1]))
				rp_opt.set_item_metadata(rp_opt.item_count - 1, str(po[0]))
			_select_opt_by_meta(rp_opt, str(step.get("revivePool", "SELF")).to_upper())
			rp_opt.item_selected.connect(func(sel: int):
				_spell_steps_data[idx]["revivePool"] = str(rp_opt.get_item_metadata(sel))
				_refresh_preview()
			)
			params.add_child(rp_opt)
			var w_hp := _add_compact_spin_wrap(params, "% HP hồi sinh:", 1, 100, clampi(int(step.get("hpPct", 100)), 1, 100))
			(w_hp["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["hpPct"] = int(v)
				_refresh_preview()
			)
			var w_ra := _add_compact_spin_wrap(params, "+ATK:", -10, 30, int(step.get("atkBonus", 0)))
			(w_ra["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["atkBonus"] = int(v)
				_refresh_preview()
			)
			var w_rd := _add_compact_spin_wrap(params, "+DEF:", -10, 30, int(step.get("defBonus", 0)))
			(w_rd["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["defBonus"] = int(v)
				_refresh_preview()
			)
		"REVEAL_ZONE":
			var w_rv := _add_compact_spin_wrap(params, "Số lượt soi:", 1, 5, clampi(int(step.get("turns", 1)), 1, 5))
			(w_rv["spin"] as SpinBox).value_changed.connect(func(v: float):
				_spell_steps_data[idx]["turns"] = int(v)
				_refresh_preview()
			)
		"PEEK_AND_DISCARD":
			var pk_hint := Label.new()
			pk_hint.text = "Mở lựa chọn xem bài trên tay đối thủ và loại bỏ 1 lá."
			pk_hint.add_theme_font_size_override("font_size", 11)
			pk_hint.add_theme_color_override("font_color", Color(0.28, 0.34, 0.48))
			params.add_child(pk_hint)
		"SEARCH_DECK":
			var sd_hint := Label.new()
			sd_hint.text = "Mở lựa chọn tìm và đưa 1 lá từ bộ bài lên tay."
			sd_hint.add_theme_font_size_override("font_size", 11)
			sd_hint.add_theme_color_override("font_color", Color(0.28, 0.34, 0.48))
			params.add_child(sd_hint)
	return panel


func _collect_spell_spec() -> Dictionary:
	if _sp_cond_type_opt == null:
		return SpellSpec.normalize({}, 0)
	var ct := str(SPELL_CONDS[_sp_cond_type_opt.selected]["code"])
	var cond := {
		"type": ct,
		"value": int((_sp_cond_val_wrap["spin"] as SpinBox).value) if ct in ["FROM_TURN", "MIN_ALLIES", "HERO_HP_BELOW_PCT"] else 0,
		"faction": str(SPELL_FACTION_OPTS[_sp_cond_faction_opt.selected]["code"]) if ct == "HAS_FACTION" else "",
	}
	var slots: Array = []
	var t0_code := str(SPELL_SLOT_OPTS[_sp_t0_opt.selected]["code"])
	if t0_code != "NONE":
		slots.append({
			"id": "T0",
			"filter": t0_code,
			"label": SpellSpec.slot_filter_label(t0_code),
			"distinct": false,
		})
		var t1_code := str(SPELL_SLOT_OPTS[_sp_t1_opt.selected]["code"])
		if t1_code != "NONE":
			slots.append({
				"id": "T1",
				"filter": t1_code,
				"label": SpellSpec.slot_filter_label(t1_code),
				"distinct": _sp_t1_distinct_chk.button_pressed,
			})
	var copied_steps: Array = []
	for s in _spell_steps_data:
		var s_copy: Dictionary = s.duplicate(true)
		copied_steps.append(s_copy)
	var raw_v2 := {
		"schemaVersion": SpellSpec.SCHEMA_VERSION,
		"category": SpellSpec.CATEGORY_INSTANT,
		"vfxStyle": str(SPELL_VFX_OPTS[_sp_vfx_opt.selected]["code"]),
		"castCondition": cond,
		"targetSlots": slots,
		"steps": copied_steps,
	}
	return SpellSpec.normalize(raw_v2, 0)


func _load_spell_spec_into_ui(spec: Dictionary, mark_custom: bool = true) -> void:
	if _sp_cond_type_opt == null:
		return
	_suppress_spell_sync = true
	var norm := SpellSpec.normalize(spec, 0)
	if mark_custom and _sp_preset_opt != null:
		_sp_preset_opt.select(0)

	var vfx := str(norm.get("vfxStyle", "ARCANE")).to_upper()
	for i in range(SPELL_VFX_OPTS.size()):
		if str(SPELL_VFX_OPTS[i]["code"]) == vfx:
			_sp_vfx_opt.select(i)
			break

	var cond: Dictionary = norm.get("castCondition", {}) if norm.get("castCondition", {}) is Dictionary else {}
	var ct := str(cond.get("type", "NONE")).to_upper()
	for i in range(SPELL_CONDS.size()):
		if str(SPELL_CONDS[i]["code"]) == ct:
			_sp_cond_type_opt.select(i)
			break
	# Đồng bộ min/max_value của SpinBox theo ct TRƯỚC khi gán value để tránh bị clamp sai
	_sync_spell_global_ui()
	var raw_cv := int(cond.get("value", 0))
	var cond_spin: SpinBox = _sp_cond_val_wrap["spin"]
	if ct == "HERO_HP_BELOW_PCT":
		cond_spin.set_value_no_signal(clampi(raw_cv if raw_cv > 0 else 50, 1, 99))
	elif ct == "FROM_TURN":
		cond_spin.set_value_no_signal(clampi(raw_cv if raw_cv > 0 else 1, 1, 30))
	elif ct == "MIN_ALLIES":
		cond_spin.set_value_no_signal(clampi(raw_cv if raw_cv > 0 else 1, 1, 5))
	else:
		cond_spin.set_value_no_signal(maxi(1, raw_cv))
	var cf := SpellSpec.normalize_faction(str(cond.get("faction", "CORN")))
	for i in range(SPELL_FACTION_OPTS.size()):
		if str(SPELL_FACTION_OPTS[i]["code"]) == cf:
			_sp_cond_faction_opt.select(i)
			break

	var slots: Array = norm.get("targetSlots", []) if norm.get("targetSlots", []) is Array else []
	_sp_t0_opt.select(0)
	_sp_t1_opt.select(0)
	_sp_t1_distinct_chk.button_pressed = false
	if slots.size() >= 1 and slots[0] is Dictionary:
		var f0 := str((slots[0] as Dictionary).get("filter", "ENEMY_CREATURE"))
		for i in range(SPELL_SLOT_OPTS.size()):
			if str(SPELL_SLOT_OPTS[i]["code"]) == f0:
				_sp_t0_opt.select(i)
				break
	if slots.size() >= 2 and slots[1] is Dictionary:
		var f1 := str((slots[1] as Dictionary).get("filter", "ENEMY_CREATURE"))
		for i in range(SPELL_SLOT_OPTS.size()):
			if str(SPELL_SLOT_OPTS[i]["code"]) == f1:
				_sp_t1_opt.select(i)
				break
		_sp_t1_distinct_chk.button_pressed = bool((slots[1] as Dictionary).get("distinct", false))

	_spell_steps_data.clear()
	var raw_steps: Variant = norm.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if item is Dictionary:
				var st_copy: Dictionary = (item as Dictionary).duplicate(true)
				_spell_steps_data.append(st_copy)
	if _spell_steps_data.is_empty():
		_spell_steps_data.append(_default_spell_step_for_type("DAMAGE", "EFFECT", "T0" if _sp_t0_opt.selected > 0 else "ALL_ENEMIES"))

	_sync_spell_global_ui()
	_rebuild_spell_steps_ui()
	_suppress_spell_sync = false


func _add_line_row(parent: VBoxContainer, label_text: String, default_val: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(138, 0)
	row.add_child(lbl)
	var edit := LineEdit.new()
	edit.text = default_val
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(_t): _refresh_preview())
	row.add_child(edit)
	return edit


func _add_spin(parent: Control, min_v: int, max_v: int, val: int) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.value = val
	sb.custom_minimum_size = Vector2(76, 30)
	sb.value_changed.connect(func(_v): _refresh_preview())
	parent.add_child(sb)
	return sb


static func compute_stat_budget(hp: int, atk: int, def_val: int) -> int:
	return hp * STAT_WEIGHT_HP + atk * STAT_WEIGHT_ATK + def_val * STAT_WEIGHT_DEF


static func get_archetype_tier_spec(archetype_code: String, star_level: int) -> Dictionary:
	var clamped_star := clampi(star_level, 1, 5)
	for arch in CREATURE_ARCHETYPES:
		if str(arch["code"]) == archetype_code:
			var tiers: Dictionary = arch["tiers"]
			return tiers.get(clamped_star, tiers[1])
	var fallback_tiers: Dictionary = CREATURE_ARCHETYPES[0]["tiers"]
	return fallback_tiers.get(clamped_star, fallback_tiers[1])


static func generate_random_stats_for_archetype(archetype_code: String, star_level: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var spec := get_archetype_tier_spec(archetype_code, star_level)
	var target_budget := int(spec["budget"])
	var hp_range: Array = spec["hp"]
	var atk_range: Array = spec["atk"]
	var def_range: Array = spec["def"]
	var hp_min := int(hp_range[0])
	var hp_max := int(hp_range[1])
	var atk_min := int(atk_range[0])
	var atk_max := int(atk_range[1])
	var def_min := int(def_range[0])
	var def_max := int(def_range[1])

	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()

	var valid_combos: Array[Dictionary] = []
	for atk in range(atk_min, atk_max + 1):
		for def_val in range(def_min, def_max + 1):
			var spent := atk * STAT_WEIGHT_ATK + def_val * STAT_WEIGHT_DEF
			var lo_hp := maxi(hp_min, target_budget - STAT_BUDGET_TOLERANCE - spent)
			var hi_hp := mini(hp_max, target_budget + STAT_BUDGET_TOLERANCE - spent)
			if lo_hp <= hi_hp:
				valid_combos.append({
					"atk": atk,
					"def": def_val,
					"hp_lo": lo_hp,
					"hp_hi": hi_hp,
				})

	if not valid_combos.is_empty():
		var picked: Dictionary = valid_combos[gen.randi_range(0, valid_combos.size() - 1)]
		var final_atk := int(picked["atk"])
		var final_def := int(picked["def"])
		var final_hp := gen.randi_range(int(picked["hp_lo"]), int(picked["hp_hi"]))
		return {
			"hp": final_hp,
			"atk": final_atk,
			"def": final_def,
			"budget": compute_stat_budget(final_hp, final_atk, final_def),
			"target_budget": target_budget,
		}

	# Fallback an toàn (không bao giờ xảy ra với bảng chuẩn): lấy điểm gần nhất với target_budget
	var mid_atk := int(floor((atk_min + atk_max) * 0.5))
	var mid_def := int(floor((def_min + def_max) * 0.5))
	var fallback_hp := clampi(target_budget - mid_atk * STAT_WEIGHT_ATK - mid_def * STAT_WEIGHT_DEF, hp_min, hp_max)
	return {
		"hp": fallback_hp,
		"atk": mid_atk,
		"def": mid_def,
		"budget": compute_stat_budget(fallback_hp, mid_atk, mid_def),
		"target_budget": target_budget,
	}


func _get_selected_star_level() -> int:
	if _rarity_opt == null:
		return 1
	return clampi(_rarity_opt.selected + 1, 1, 5)


func _get_selected_archetype_code() -> String:
	if _archetype_opt == null or _archetype_opt.selected < 0 or _archetype_opt.selected >= CREATURE_ARCHETYPES.size():
		return "BALANCED"
	return str(CREATURE_ARCHETYPES[_archetype_opt.selected]["code"])


func _on_random_stats_pressed() -> void:
	if _hp_spin == null or _atk_spin == null or _def_spin == null:
		return
	var star_level := _get_selected_star_level()
	var arch_code := _get_selected_archetype_code()
	var res := generate_random_stats_for_archetype(arch_code, star_level, _stat_rng)
	_hp_spin.set_value_no_signal(int(res["hp"]))
	_atk_spin.set_value_no_signal(int(res["atk"]))
	_def_spin.set_value_no_signal(int(res["def"]))
	_update_budget_display()
	_refresh_preview()


func _update_budget_display() -> void:
	if _budget_lbl == null or _hp_spin == null or _atk_spin == null or _def_spin == null:
		return
	var hp := int(_hp_spin.value)
	var atk := int(_atk_spin.value)
	var def_val := int(_def_spin.value)
	var budget := compute_stat_budget(hp, atk, def_val)
	var star_level := _get_selected_star_level()
	var arch_code := _get_selected_archetype_code()
	var spec := get_archetype_tier_spec(arch_code, star_level)
	var target_budget := int(spec["budget"])
	var lo := target_budget - STAT_BUDGET_TOLERANCE
	var hi := target_budget + STAT_BUDGET_TOLERANCE
	var diff := budget - target_budget

	var hp_range: Array = spec["hp"]
	var atk_range: Array = spec["atk"]
	var def_range: Array = spec["def"]
	var in_arch_range := (
		hp >= int(hp_range[0]) and hp <= int(hp_range[1])
		and atk >= int(atk_range[0]) and atk <= int(atk_range[1])
		and def_val >= int(def_range[0]) and def_val <= int(def_range[1])
	)

	if abs(diff) <= STAT_BUDGET_TOLERANCE:
		var range_note := "Đạt chuẩn %d★" % star_level if in_arch_range else "Đạt Budget %d★ (lệch khoảng nhóm)" % star_level
		_budget_lbl.text = "%d / %dđ (Chuẩn: %d–%d) · %s" % [budget, target_budget, lo, hi, range_note]
		_budget_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN if in_arch_range else CartoonUITheme.ACCENT_AMBER)
	else:
		var sign_txt := "+%d" % diff if diff > 0 else "%d" % diff
		_budget_lbl.text = "%d / %dđ (%s so với chuẩn %d★: %d–%d)" % [budget, target_budget, sign_txt, star_level, lo, hi]
		_budget_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER if abs(diff) <= 10 else CartoonUITheme.ACCENT_RED)


func _on_type_changed(idx: int) -> void:
	var is_creature := (idx == 0)
	_creature_box.visible = is_creature
	_spell_box.visible = not is_creature
	_card_use_model_art_chk.visible = is_creature
	_btn_pv_model.visible = is_creature
	if not is_creature and _preview_mode == "MODEL":
		_set_preview_mode("CARD")
	_sync_card_art_controls()
	if _editing_code.is_empty():
		_auto_fill_description()
	_refresh_preview()


func _on_sprite_choice_changed(_idx: int) -> void:
	var is_from_image := str(_sprite_choices[_sprite_opt.selected]["code"]) == "__from_image__"
	_model_art_row.visible = is_from_image
	_model_bg_row.visible = is_from_image
	_sync_bg_controls()
	_refresh_preview()


func _on_card_use_model_toggled(_pressed: bool) -> void:
	_sync_card_art_controls()
	_refresh_preview()


func _sync_card_art_controls() -> void:
	var use_model: bool = (_type_opt.selected == 0) and _card_use_model_art_chk.button_pressed
	_card_art_path_edit.visible = not use_model
	_card_pick_btn.visible = not use_model
	_card_clear_btn.visible = not use_model
	if _card_art_transform_row != null:
		_card_art_transform_row.visible = not use_model


func _on_passive_preset_selected(idx: int) -> void:
	var p: Dictionary = PASSIVES[idx]
	var code := str(p["code"])
	var is_custom := code == "CUSTOM_PASSIVE"
	var is_none := code == "NONE"
	if _custom_passive_box != null:
		_custom_passive_box.visible = is_custom
	if _passive_name_edit != null:
		_passive_name_edit.editable = not is_none
	if _passive_desc_edit != null:
		_passive_desc_edit.editable = not is_none
	if not is_custom:
		_passive_name_edit.text = "" if is_none else str(p["name"])
		_passive_desc_edit.text = "" if is_none else str(p["desc"])
	else:
		_sync_custom_passive_ui()
	_refresh_preview()


func _on_skill_preset_selected(idx: int) -> void:
	var sk: Dictionary = SKILLS[idx]
	var code := str(sk["code"])
	var is_custom := code == "CUSTOM_SKILL"
	var is_none := code == "NONE"
	if _custom_skill_box != null:
		_custom_skill_box.visible = is_custom
	if _skill_cond_opt != null:
		_skill_cond_opt.visible = (not is_custom and not is_none)
	if _skill_name_edit != null:
		_skill_name_edit.editable = not is_none
	if _skill_desc_edit != null:
		_skill_desc_edit.editable = not is_none
	if not is_custom:
		_skill_name_edit.text = "" if is_none else str(sk["name"])
		_skill_desc_edit.text = "" if is_none else str(sk["desc"])
	else:
		_sync_custom_skill_ui()
	for i in range(SKILL_CONDS.size()):
		if str(SKILL_CONDS[i]["code"]) == str(sk["cond"]):
			_skill_cond_opt.select(i)
			break
	_refresh_preview()


func _collect_skill_spec() -> Dictionary:
	if _skill_opt == null or str(SKILLS[_skill_opt.selected]["code"]) != "CUSTOM_SKILL":
		return {}
	var usage := str(SKILL_USAGE_MODES[_sk_usage_opt.selected]["code"])
	var cond := str(CUSTOM_SKILL_CONDS[_sk_cond_opt.selected]["code"])
	var eff := str(SKILL_EFFECT_TYPES[_sk_effect_opt.selected]["code"])
	var tm_code := str(_sk_target_opt.get_item_metadata(_sk_target_opt.selected)) if _sk_target_opt.item_count > 0 else "SELF"
	var dm := str(IMMUNE_DURATION_MODES[_sk_dur_mode_opt.selected]["code"])
	var st := str(SKILL_STATUS_OPTIONS[_sk_status_opt.selected]["code"])
	var spec := {
		"usageMode": usage,
		"condition": cond,
		"conditionValue": int((_sk_cond_val_wrap["spin"] as SpinBox).value) if cond in ["HP_BELOW_PCT", "MIN_ALLIES", "FROM_TURN"] else 0,
		"effectType": eff,
		"targetMode": tm_code,
	}
	if usage == "COOLDOWN":
		spec["cooldown"] = int((_sk_cooldown_wrap["spin"] as SpinBox).value)
	if eff == "DAMAGE_DEBUFF":
		spec["hpValue"] = int((_sk_hp_wrap["spin"] as SpinBox).value)
		spec["atkValue"] = int((_sk_atk_wrap["spin"] as SpinBox).value)
		spec["defValue"] = int((_sk_def_wrap["spin"] as SpinBox).value)
		spec["armorPierce"] = _sk_pierce_chk.button_pressed
		if not st.is_empty():
			spec["status"] = st
			spec["statusTurns"] = int((_sk_status_turns_wrap["spin"] as SpinBox).value)
			var sk_meta := StatusRegistry.get_status_meta(st)
			if (sk_meta.get("input_fields", []) as Array).has("value"):
				spec["statusValue"] = int((_sk_status_val_wrap["spin"] as SpinBox).value)
			else:
				spec["statusValue"] = 0
	elif eff == "BUFF":
		spec["hpValue"] = int((_sk_hp_wrap["spin"] as SpinBox).value)
		spec["maxHpValue"] = int((_sk_max_hp_wrap["spin"] as SpinBox).value)
		spec["atkValue"] = int((_sk_atk_wrap["spin"] as SpinBox).value)
		spec["defValue"] = int((_sk_def_wrap["spin"] as SpinBox).value)
	elif eff == "DAMAGE_IMMUNE":
		spec["charges"] = int((_sk_charges_wrap["spin"] as SpinBox).value)
	elif eff == "SPELL_IMMUNE":
		spec["durationMode"] = dm
		if dm == "HITS":
			spec["charges"] = int((_sk_charges_wrap["spin"] as SpinBox).value)
		else:
			spec["turns"] = int((_sk_turns_wrap["spin"] as SpinBox).value)
	elif eff == "SKILL_LOCK":
		spec["turns"] = int((_sk_turns_wrap["spin"] as SpinBox).value)
	return spec


func _collect_passive_spec() -> Dictionary:
	if _passive_opt == null or str(PASSIVES[_passive_opt.selected]["code"]) != "CUSTOM_PASSIVE":
		return {}
	var trig := str(PASSIVE_TRIGGERS[_ps_trigger_opt.selected]["code"])
	var eff := str(SKILL_EFFECT_TYPES[_ps_effect_opt.selected]["code"])
	var tm_code := str(_ps_target_opt.get_item_metadata(_ps_target_opt.selected)) if _ps_target_opt.item_count > 0 else "SELF"
	var dm := str(IMMUNE_DURATION_MODES[_ps_dur_mode_opt.selected]["code"])
	var st := str(SKILL_STATUS_OPTIONS[_ps_status_opt.selected]["code"])
	var spec := {
		"trigger": trig,
		"effectType": eff,
		"targetMode": tm_code,
	}
	if eff == "DAMAGE_DEBUFF":
		spec["hpValue"] = int((_ps_hp_wrap["spin"] as SpinBox).value)
		spec["atkValue"] = int((_ps_atk_wrap["spin"] as SpinBox).value)
		spec["defValue"] = int((_ps_def_wrap["spin"] as SpinBox).value)
		spec["armorPierce"] = _ps_pierce_chk.button_pressed
		if not st.is_empty():
			spec["status"] = st
			spec["statusTurns"] = int((_ps_status_turns_wrap["spin"] as SpinBox).value)
			var ps_meta := StatusRegistry.get_status_meta(st)
			if (ps_meta.get("input_fields", []) as Array).has("value"):
				spec["statusValue"] = int((_ps_status_val_wrap["spin"] as SpinBox).value)
			else:
				spec["statusValue"] = 0
	elif eff == "BUFF":
		spec["hpValue"] = int((_ps_hp_wrap["spin"] as SpinBox).value)
		spec["maxHpValue"] = int((_ps_max_hp_wrap["spin"] as SpinBox).value)
		spec["atkValue"] = int((_ps_atk_wrap["spin"] as SpinBox).value)
		spec["defValue"] = int((_ps_def_wrap["spin"] as SpinBox).value)
	elif eff == "DAMAGE_IMMUNE":
		spec["charges"] = int((_ps_charges_wrap["spin"] as SpinBox).value)
	elif eff == "SPELL_IMMUNE":
		spec["durationMode"] = dm
		if dm == "HITS":
			spec["charges"] = int((_ps_charges_wrap["spin"] as SpinBox).value)
		else:
			spec["turns"] = int((_ps_turns_wrap["spin"] as SpinBox).value)
	elif eff == "SKILL_LOCK":
		spec["turns"] = int((_ps_turns_wrap["spin"] as SpinBox).value)
	return spec


func _load_skill_spec_into_ui(spec: Dictionary) -> void:
	var usage := str(spec.get("usageMode", "COOLDOWN"))
	for i in range(SKILL_USAGE_MODES.size()):
		if str(SKILL_USAGE_MODES[i]["code"]) == usage:
			_sk_usage_opt.select(i)
			break
	(_sk_cooldown_wrap["spin"] as SpinBox).value = int(spec.get("cooldown", 1))
	var cond := str(spec.get("condition", "NONE"))
	for i in range(CUSTOM_SKILL_CONDS.size()):
		if str(CUSTOM_SKILL_CONDS[i]["code"]) == cond:
			_sk_cond_opt.select(i)
			break
	var eff := str(spec.get("effectType", "DAMAGE_DEBUFF"))
	for i in range(SKILL_EFFECT_TYPES.size()):
		if str(SKILL_EFFECT_TYPES[i]["code"]) == eff:
			_sk_effect_opt.select(i)
			break
	var dm := str(spec.get("durationMode", "TURNS"))
	for i in range(IMMUNE_DURATION_MODES.size()):
		if str(IMMUNE_DURATION_MODES[i]["code"]) == dm:
			_sk_dur_mode_opt.select(i)
			break
	var st := str(spec.get("status", ""))
	for i in range(SKILL_STATUS_OPTIONS.size()):
		if str(SKILL_STATUS_OPTIONS[i]["code"]) == st:
			_sk_status_opt.select(i)
			break
	_sync_custom_skill_ui()
	if int(spec.get("conditionValue", 0)) > 0:
		(_sk_cond_val_wrap["spin"] as SpinBox).value = int(spec.get("conditionValue", 70))
	var tm := str(spec.get("targetMode", "MANUAL_ENEMY"))
	for i in range(_sk_target_opt.item_count):
		if str(_sk_target_opt.get_item_metadata(i)) == tm:
			_sk_target_opt.select(i)
			break
	(_sk_hp_wrap["spin"] as SpinBox).value = int(spec.get("hpValue", 0))
	(_sk_max_hp_wrap["spin"] as SpinBox).value = int(spec.get("maxHpValue", 0)) + int(spec.get("shieldValue", 0))
	(_sk_atk_wrap["spin"] as SpinBox).value = int(spec.get("atkValue", 0))
	(_sk_def_wrap["spin"] as SpinBox).value = int(spec.get("defValue", 0))
	_sk_pierce_chk.button_pressed = bool(spec.get("armorPierce", false))
	(_sk_turns_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("turns", 1)))
	(_sk_charges_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("charges", 1)))
	(_sk_status_turns_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("statusTurns", 2)))
	(_sk_status_val_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("statusValue", 3)))


func _load_passive_spec_into_ui(spec: Dictionary) -> void:
	var tr := str(spec.get("trigger", "ON_SUMMON"))
	for i in range(PASSIVE_TRIGGERS.size()):
		if str(PASSIVE_TRIGGERS[i]["code"]) == tr:
			_ps_trigger_opt.select(i)
			break
	var eff := str(spec.get("effectType", "BUFF"))
	for i in range(SKILL_EFFECT_TYPES.size()):
		if str(SKILL_EFFECT_TYPES[i]["code"]) == eff:
			_ps_effect_opt.select(i)
			break
	var dm := str(IMMUNE_DURATION_MODES[0]["code"])
	dm = str(spec.get("durationMode", "TURNS"))
	for i in range(IMMUNE_DURATION_MODES.size()):
		if str(IMMUNE_DURATION_MODES[i]["code"]) == dm:
			_ps_dur_mode_opt.select(i)
			break
	var st := str(spec.get("status", ""))
	for i in range(SKILL_STATUS_OPTIONS.size()):
		if str(SKILL_STATUS_OPTIONS[i]["code"]) == st:
			_ps_status_opt.select(i)
			break
	_sync_custom_passive_ui()
	var tm := str(spec.get("targetMode", "SELF"))
	for i in range(_ps_target_opt.item_count):
		if str(_ps_target_opt.get_item_metadata(i)) == tm:
			_ps_target_opt.select(i)
			break
	(_ps_hp_wrap["spin"] as SpinBox).value = int(spec.get("hpValue", 0))
	(_ps_max_hp_wrap["spin"] as SpinBox).value = int(spec.get("maxHpValue", 0)) + int(spec.get("shieldValue", 0))
	(_ps_atk_wrap["spin"] as SpinBox).value = int(spec.get("atkValue", 0))
	(_ps_def_wrap["spin"] as SpinBox).value = int(spec.get("defValue", 0))
	_ps_pierce_chk.button_pressed = bool(spec.get("armorPierce", false))
	(_ps_turns_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("turns", 1)))
	(_ps_charges_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("charges", 1)))
	(_ps_status_turns_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("statusTurns", 2)))
	(_ps_status_val_wrap["spin"] as SpinBox).value = maxi(1, int(spec.get("statusValue", 3)))


func _format_spec_summary(spec: Dictionary, is_passive: bool) -> String:
	if spec.is_empty():
		return ""
	var parts := PackedStringArray()
	if is_passive:
		var trig := str(spec.get("trigger", "ON_SUMMON"))
		for t in PASSIVE_TRIGGERS:
			if str(t["code"]) == trig:
				parts.append(str(t["label"]))
				break
	else:
		if str(spec.get("usageMode", "COOLDOWN")) == "ONCE_PER_MATCH":
			parts.append("1 lần/trận")
		elif int(spec.get("cooldown", 0)) > 0:
			parts.append("Hồi %d lượt" % int(spec.get("cooldown", 0)))
		var cond := str(spec.get("condition", "NONE"))
		var cv := int(spec.get("conditionValue", 0))
		match cond:
			"HP_BELOW_PCT": parts.append("HP<%d%%" % cv)
			"MIN_ALLIES": parts.append("≥%d đồng minh" % cv)
			"NEED_OPPOSITE_ENEMY": parts.append("có địch đối diện")
			"FROM_TURN": parts.append("từ lượt %d" % cv)
	var eff := str(spec.get("effectType", ""))
	match eff:
		"DAMAGE_DEBUFF":
			var d := PackedStringArray()
			if int(spec.get("hpValue", 0)) > 0:
				d.append("%d ST%s" % [int(spec["hpValue"]), " xuyên giáp" if bool(spec.get("armorPierce", false)) else ""])
			if int(spec.get("atkValue", 0)) > 0:
				d.append("-%d ATK" % int(spec["atkValue"]))
			if int(spec.get("defValue", 0)) > 0:
				d.append("-%d DEF" % int(spec["defValue"]))
			var st := str(spec.get("status", "")).to_upper()
			if not st.is_empty():
				var st_lbl := StatusRegistry.get_label(st)
				var st_meta := StatusRegistry.get_status_meta(st)
				var st_t := maxi(1, int(spec.get("statusTurns", 2)))
				if (st_meta.get("input_fields", []) as Array).has("value"):
					var st_v := int(spec.get("statusValue", StatusRegistry.get_default_value(st)))
					if st == StatusRegistry.VULNERABLE or st == StatusRegistry.FORTIFY:
						d.append("%s %d%%/%dL" % [st_lbl, st_v, st_t])
					elif st == StatusRegistry.CHILL:
						d.append("%s -%d ATK/%dL" % [st_lbl, st_v, st_t])
					else:
						d.append("%s %d/%dL" % [st_lbl, st_v, st_t])
				else:
					d.append("%s %dL" % [st_lbl, st_t])
			parts.append(", ".join(d))
		"BUFF":
			var b := PackedStringArray()
			if int(spec.get("hpValue", 0)) > 0:
				b.append("Hồi %d HP" % int(spec["hpValue"]))
			if int(spec.get("maxHpValue", 0)) > 0:
				b.append("+%d MaxHP" % int(spec["maxHpValue"]))
			if int(spec.get("atkValue", 0)) > 0:
				b.append("+%d ATK" % int(spec["atkValue"]))
			if int(spec.get("defValue", 0)) > 0:
				b.append("+%d DEF" % int(spec["defValue"]))
			parts.append(", ".join(b))
		"DAMAGE_IMMUNE":
			parts.append("Miễn ST %d lần" % int(spec.get("charges", 1)))
		"SPELL_IMMUNE":
			if str(spec.get("durationMode", "TURNS")) == "HITS":
				parts.append("Kháng phép %d lần" % int(spec.get("charges", 1)))
			else:
				parts.append("Kháng phép %d lượt" % int(spec.get("turns", 1)))
		"SKILL_LOCK":
			parts.append("Khóa KN %d lượt" % int(spec.get("turns", 1)))
	return " • ".join(parts)


func _auto_fill_description() -> void:
	if _type_opt.selected == 0:
		var ps_spec := _collect_passive_spec()
		var sk_spec := _collect_skill_spec()
		if not ps_spec.is_empty():
			_passive_desc_edit.text = _format_spec_summary(ps_spec, true)
		if not sk_spec.is_empty():
			_skill_desc_edit.text = _format_spec_summary(sk_spec, false)
		var chunks := PackedStringArray()
		if not _passive_name_edit.text.strip_edges().is_empty():
			chunks.append("NT [%s]: %s" % [_passive_name_edit.text, _passive_desc_edit.text])
		if not _skill_name_edit.text.strip_edges().is_empty():
			chunks.append("KN [%s]: %s" % [_skill_name_edit.text, _skill_desc_edit.text])
		_desc_edit.text = " | ".join(chunks)
	else:
		_desc_edit.text = SpellSpec.describe_vietnamese(_collect_spell_spec())
	_refresh_preview()


func _open_art_picker(target: String) -> void:
	_file_dialog_target = target
	if OS.has_feature("web"):
		_open_web_image_picker()
	else:
		_file_dialog.popup_centered_ratio(0.65)


func _open_web_image_picker() -> void:
	if _web_file_js_cb == null:
		_web_file_js_cb = JavaScriptBridge.create_callback(_on_web_art_file_selected)
	var win := JavaScriptBridge.get_interface("window")
	if win != null:
		win.__cardwarPickImageCb = _web_file_js_cb
	_status_lbl.text = "Đang mở hộp thoại chọn ảnh từ máy..."
	JavaScriptBridge.eval("""
		(function() {
			var existing = document.getElementById('cardwar-img-picker');
			if (existing) existing.remove();
			var input = document.createElement('input');
			input.id = 'cardwar-img-picker';
			input.type = 'file';
			input.accept = 'image/png,image/jpeg,image/webp';
			input.style.display = 'none';
			input.onchange = function(ev) {
				var file = ev.target && ev.target.files && ev.target.files[0];
				if (!file) { input.remove(); return; }
				var reader = new FileReader();
				reader.onload = function() {
					var res = String(reader.result || '');
					var idx = res.indexOf('base64,');
					var b64 = idx >= 0 ? res.slice(idx + 7) : '';
					if (window.__cardwarPickImageCb && b64) {
						window.__cardwarPickImageCb(file.name, b64);
					}
					input.remove();
				};
				reader.onerror = function() { input.remove(); };
				reader.readAsDataURL(file);
			};
			document.body.appendChild(input);
			input.click();
		})();
	""")


func _on_web_art_file_selected(args: Array) -> void:
	if args.size() < 2:
		_status_lbl.text = "Không nhận được dữ liệu ảnh từ trình duyệt."
		return
	var file_name := str(args[0])
	var b64 := str(args[1])
	var bytes := Marshalls.base64_to_raw(b64)
	if bytes.is_empty():
		_status_lbl.text = "File ảnh rỗng hoặc không hợp lệ: %s" % file_name
		return
	var ext := file_name.get_extension().to_lower()
	var img := _decode_image_from_bytes(bytes, ext)
	if img == null or img.is_empty():
		_status_lbl.text = "Không đọc được file ảnh: %s" % file_name
		return
	if _file_dialog_target == "MODEL":
		_apply_model_image(img, file_name)
	else:
		if ext not in ["png", "jpg", "jpeg", "webp"]:
			bytes = img.save_png_to_buffer()
			ext = "png"
		if not _apply_card_art_bytes(bytes, ext, file_name):
			_status_lbl.text = "Không thể lưu ảnh vào bộ nhớ trình duyệt: %s" % file_name


func _decode_image_from_bytes(bytes: PackedByteArray, ext: String) -> Image:
	var img := Image.new()
	var order: Array[String] = []
	if ext in ["png", "jpg", "jpeg", "webp"]:
		order.append("jpg" if ext == "jpeg" else ext)
	for candidate in ["png", "jpg", "webp"]:
		if not order.has(candidate):
			order.append(candidate)
	for fmt in order:
		var err := ERR_INVALID_DATA
		if fmt == "png":
			err = img.load_png_from_buffer(bytes)
		elif fmt == "jpg":
			err = img.load_jpg_from_buffer(bytes)
		elif fmt == "webp":
			err = img.load_webp_from_buffer(bytes)
		if err == OK and not img.is_empty():
			return img
	return null


func _apply_model_image(raw: Image, orig_name: String) -> void:
	_raw_model_image = raw
	_processed_model_image = null
	_bg_wand_points.clear()
	_last_bg_crop_rect = Rect2i()
	_last_bg_base_size = Vector2i.ZERO
	_reprocess_raw_model_image(orig_name)
	if _type_opt.selected == 0 and _sprite_opt != null:
		_sprite_opt.select(0)
		_on_sprite_choice_changed(0)
		_set_preview_mode("MODEL")


func _apply_card_art_bytes(bytes: PackedByteArray, ext: String, orig_name: String) -> bool:
	if bytes.is_empty():
		return false
	var decoded := _decode_image_from_bytes(bytes, ext)
	if decoded != null and not decoded.is_empty():
		_raw_card_image = decoded
		_reset_card_art_transform_state()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_ART_DIR))
	var safe_ext := ext if ext in ["png", "jpg", "jpeg", "webp"] else "png"
	var uid := "card_%d" % Time.get_ticks_msec()
	var dest_virtual := "%s/%s.%s" % [CUSTOM_ART_DIR, uid, safe_ext]
	var f := FileAccess.open(ProjectSettings.globalize_path(dest_virtual), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	CardUI._custom_tex_cache.erase(dest_virtual)
	_card_art_path_edit.text = dest_virtual
	_status_lbl.text = "Đã nạp ảnh mặt thẻ: %s" % orig_name
	_refresh_preview()
	return true


func _reset_card_art_transform_state() -> void:
	_card_art_flip_h = false
	_card_art_flip_v = false
	_card_art_rot_deg = 0
	_card_art_zoom = 1.0
	if _card_zoom_slider != null:
		_card_zoom_slider.set_value_no_signal(1.0)
	if _card_zoom_lbl != null:
		_card_zoom_lbl.text = "100%"


func _ensure_raw_card_image_loaded() -> bool:
	if _raw_card_image != null and not _raw_card_image.is_empty():
		return true
	var cur_path := _card_art_path_edit.text.strip_edges() if _card_art_path_edit != null else ""
	if cur_path.is_empty():
		_status_lbl.text = "Vui lòng chọn ảnh Card trước khi lật, xoay hoặc zoom!"
		return false
	var tex := CardUI._load_custom_texture(cur_path)
	if tex == null:
		_status_lbl.text = "Không nạp được ảnh Card để chỉnh sửa!"
		return false
	var img := tex.get_image()
	if img == null or img.is_empty():
		return false
	_raw_card_image = img
	return true


func _reprocess_card_art_image() -> void:
	if _raw_card_image == null or _raw_card_image.is_empty():
		return
	var img: Image = _raw_card_image.duplicate()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if _card_art_flip_h:
		img.flip_x()
	if _card_art_flip_v:
		img.flip_y()
	var rot_steps := int((_card_art_rot_deg % 360) / 90)
	for _i in range(rot_steps):
		img.rotate_90(CLOCKWISE)

	var w := img.get_width()
	var h := img.get_height()
	var z := clampf(_card_art_zoom, 0.50, 2.00)
	if not is_equal_approx(z, 1.0) and w > 4 and h > 4:
		var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
		if z > 1.0:
			var crop_w := maxi(4, int(round(float(w) / z)))
			var crop_h := maxi(4, int(round(float(h) / z)))
			var crop_x := maxi(0, int((w - crop_w) / 2))
			var crop_y := maxi(0, int((h - crop_h) / 2))
			var sub := img.get_region(Rect2i(crop_x, crop_y, crop_w, crop_h))
			sub.resize(w, h, Image.INTERPOLATE_LANCZOS)
			img = sub
		else:
			var scaled_w := maxi(4, int(round(float(w) * z)))
			var scaled_h := maxi(4, int(round(float(h) * z)))
			img.resize(scaled_w, scaled_h, Image.INTERPOLATE_LANCZOS)
			var dst_x := int((w - scaled_w) / 2)
			var dst_y := int((h - scaled_h) / 2)
			canvas.blit_rect(img, Rect2i(0, 0, scaled_w, scaled_h), Vector2i(dst_x, dst_y))
			img = canvas

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_ART_DIR))
	var tag := _editing_code if not _editing_code.is_empty() else "preview"
	var dest_virtual := "%s/%s_card_edit.png" % [CUSTOM_ART_DIR, tag]
	var dest_abs := ProjectSettings.globalize_path(dest_virtual)
	if img.save_png(dest_abs) == OK:
		CardUI._custom_tex_cache.erase(dest_virtual)
		_card_art_path_edit.text = dest_virtual
		_status_lbl.text = "Đã chỉnh ảnh Card (Xoay %d°, Zoom %d%%)" % [_card_art_rot_deg, int(round(z * 100.0))]
	_refresh_preview()


func _on_art_file_selected(src_path: String) -> void:
	if _file_dialog_target == "MODEL":
		var raw := Image.load_from_file(src_path)
		if raw == null or raw.is_empty():
			_status_lbl.text = "Không đọc được file ảnh: %s" % src_path.get_file()
			return
		_apply_model_image(raw, src_path.get_file())
	else:
		var ext := src_path.get_extension().to_lower()
		var bytes := FileAccess.get_file_as_bytes(src_path)
		if _apply_card_art_bytes(bytes, ext, src_path.get_file()):
			return
		_card_art_path_edit.text = src_path
		_refresh_preview()


func _get_selected_bg_mode() -> String:
	if _bg_mode_opt == null or _bg_mode_opt.selected < 0 or _bg_mode_opt.selected >= ImageBgRemover.BG_MODES.size():
		return ImageBgRemover.MODE_EDGE_FLOOD
	return str(ImageBgRemover.BG_MODES[_bg_mode_opt.selected]["code"])


func _get_selected_bg_mode_short_label() -> String:
	match _get_selected_bg_mode():
		ImageBgRemover.MODE_GLOBAL_KEY:
			return "Chroma Key toàn ảnh"
		ImageBgRemover.MODE_HYBRID_WAND:
			return "Hybrid + Magic Wand"
		_:
			return "Flood-Fill viền"


func _set_bg_tolerance_labels(v: float) -> void:
	var txt := "%d%%" % int(round(v * 100.0))
	if _bg_tol_lbl != null:
		_bg_tol_lbl.text = txt
	if _wand_tol_lbl != null:
		_wand_tol_lbl.text = txt


func _sync_bg_controls() -> void:
	var is_from_image := (
		_sprite_opt != null
		and _sprite_opt.selected >= 0
		and _sprite_opt.selected < _sprite_choices.size()
		and str(_sprite_choices[_sprite_opt.selected]["code"]) == "__from_image__"
	)
	var bg_enabled := _auto_bg_chk != null and _auto_bg_chk.button_pressed
	var is_hybrid := (_get_selected_bg_mode() == ImageBgRemover.MODE_HYBRID_WAND)

	if _bg_mode_opt != null:
		_bg_mode_opt.disabled = not bg_enabled
	if _model_bg_detail_row != null:
		_model_bg_detail_row.visible = is_from_image and bg_enabled
	if _model_wand_row != null:
		_model_wand_row.visible = is_from_image and bg_enabled and is_hybrid

	var no_points := _bg_wand_points.is_empty()
	if _bg_wand_undo_btn != null:
		_bg_wand_undo_btn.disabled = no_points
	if _bg_wand_reset_btn != null:
		_bg_wand_reset_btn.disabled = no_points
	if _wand_undo_btn != null:
		_wand_undo_btn.disabled = no_points
	if _wand_reset_btn != null:
		_wand_reset_btn.disabled = no_points
	if _bg_wand_count_lbl != null:
		_bg_wand_count_lbl.text = "(%d lỗ)" % _bg_wand_points.size()


func _ensure_raw_model_image_loaded(silent: bool = true) -> bool:
	if _raw_model_image != null and not _raw_model_image.is_empty():
		return true
	var cur_path := _model_art_path_edit.text.strip_edges() if _model_art_path_edit != null else ""
	if cur_path.is_empty():
		if not silent and _status_lbl != null:
			_status_lbl.text = "Vui lòng chọn Ảnh Model trước khi tách nền hoặc chấm xóa lỗ!"
		return false
	var tex := CardUI._load_custom_texture(cur_path)
	if tex == null:
		if not silent and _status_lbl != null:
			_status_lbl.text = "Không nạp được ảnh Model để tách nền!"
		return false
	var img := tex.get_image()
	if img == null or img.is_empty():
		return false
	if img.is_compressed():
		img.decompress()
	_raw_model_image = img
	return true


func _reprocess_raw_model_image(orig_name: String = "") -> void:
	if _raw_model_image == null or _raw_model_image.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_ART_DIR))
	var tag := _editing_code if not _editing_code.is_empty() else ("mdl_%d" % Time.get_ticks_msec())
	var dest_virtual := "%s/%s_model.png" % [CUSTOM_ART_DIR, tag]
	var dest_abs := ProjectSettings.globalize_path(dest_virtual)

	var tol := _bg_tol_slider.value if _bg_tol_slider != null else 0.16
	var enabled := _auto_bg_chk.button_pressed if _auto_bg_chk != null else true
	var mode := _get_selected_bg_mode()
	var meta := ImageBgRemover.process_image_with_meta(
		_raw_model_image,
		tol,
		enabled,
		mode,
		_bg_wand_points
	)
	var processed := meta.get("image", null) as Image
	if processed == null or processed.is_empty():
		return
	_processed_model_image = processed
	_last_bg_crop_rect = meta.get("crop_rect", Rect2i(0, 0, processed.get_width(), processed.get_height()))
	_last_bg_base_size = meta.get("base_size", Vector2i(processed.get_width(), processed.get_height()))

	if processed.save_png(dest_abs) == OK:
		var prev_path := _model_art_path_edit.text.strip_edges()
		if not prev_path.is_empty():
			CardUI._custom_tex_cache.erase(prev_path)
		CardUI._custom_tex_cache.erase(dest_virtual)
		_model_art_path_edit.text = dest_virtual
		var label_part := orig_name if not orig_name.is_empty() else "model"
		if not enabled:
			_status_lbl.text = "Giữ nguyên nền %s (%dx%d)." % [label_part, processed.get_width(), processed.get_height()]
		elif mode == ImageBgRemover.MODE_HYBRID_WAND:
			_status_lbl.text = "Đã tách nền [%s] %s (%dx%d, %d lỗ đã chấm)." % [
				_get_selected_bg_mode_short_label(),
				label_part,
				processed.get_width(),
				processed.get_height(),
				_bg_wand_points.size(),
			]
		else:
			_status_lbl.text = "Đã tách nền [%s] %s (%dx%d)!" % [
				_get_selected_bg_mode_short_label(),
				label_part,
				processed.get_width(),
				processed.get_height(),
			]
	_sync_bg_controls()
	_refresh_wand_canvas()
	_refresh_preview()


func _build_wand_overlay() -> void:
	_wand_overlay = ColorRect.new()
	_wand_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wand_overlay.color = Color(0.05, 0.07, 0.12, 0.78)
	_wand_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_wand_overlay.visible = false
	_wand_overlay.z_index = 220
	add_child(_wand_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wand_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 560)
	panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(16, 14))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "Magic Wand — Click Vào Lỗ Nền Kín Để Xóa"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.custom_minimum_size = Vector2(72, 30)
	CartoonUITheme.style_button(close_btn, "paper")
	close_btn.pressed.connect(_close_wand_editor)
	header.add_child(close_btn)

	_wand_hint_lbl = Label.new()
	_wand_hint_lbl.text = "Click trực tiếp vào các vùng nền trắng/màu bị kẹt bên trong nhân vật để xóa. Bấm Hoàn Tác (Ctrl+Z) nếu click nhầm."
	_wand_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wand_hint_lbl.add_theme_font_size_override("font_size", 12)
	_wand_hint_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
	vbox.add_child(_wand_hint_lbl)

	_wand_canvas = _MagicWandCanvas.new()
	_wand_canvas.custom_minimum_size = Vector2(510, 390)
	_wand_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wand_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wand_canvas.pixel_clicked.connect(_on_wand_pixel_clicked)
	vbox.add_child(_wand_canvas)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	vbox.add_child(bar)

	var tol_lbl := Label.new()
	tol_lbl.text = "Độ nhạy:"
	bar.add_child(tol_lbl)

	_wand_tol_slider = HSlider.new()
	_wand_tol_slider.min_value = 0.05
	_wand_tol_slider.max_value = 0.42
	_wand_tol_slider.step = 0.01
	_wand_tol_slider.value = 0.16
	_wand_tol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wand_tol_slider.custom_minimum_size = Vector2(120, 24)
	_wand_tol_slider.value_changed.connect(func(v: float):
		_set_bg_tolerance_labels(v)
		if _bg_tol_slider != null:
			_bg_tol_slider.set_value_no_signal(v)
		if _ensure_raw_model_image_loaded():
			_reprocess_raw_model_image()
	)
	bar.add_child(_wand_tol_slider)

	_wand_tol_lbl = Label.new()
	_wand_tol_lbl.text = "16%"
	_wand_tol_lbl.custom_minimum_size = Vector2(40, 0)
	bar.add_child(_wand_tol_lbl)

	_wand_undo_btn = Button.new()
	_wand_undo_btn.text = "Hoàn Tác"
	_wand_undo_btn.disabled = true
	_wand_undo_btn.pressed.connect(_undo_wand_point)
	bar.add_child(_wand_undo_btn)

	_wand_reset_btn = Button.new()
	_wand_reset_btn.text = "Đặt Lại Lỗ"
	_wand_reset_btn.disabled = true
	_wand_reset_btn.pressed.connect(_reset_wand_points)
	bar.add_child(_wand_reset_btn)

	var done_btn := Button.new()
	done_btn.text = "Xong"
	done_btn.custom_minimum_size = Vector2(76, 32)
	CartoonUITheme.style_button(done_btn, "green")
	done_btn.pressed.connect(_close_wand_editor)
	bar.add_child(done_btn)


func _open_wand_editor() -> void:
	if not _ensure_raw_model_image_loaded(false):
		return
	if _auto_bg_chk != null and not _auto_bg_chk.button_pressed:
		_auto_bg_chk.set_pressed_no_signal(true)
	if _bg_tol_slider != null and _wand_tol_slider != null:
		_wand_tol_slider.set_value_no_signal(_bg_tol_slider.value)
		_set_bg_tolerance_labels(_bg_tol_slider.value)
	if _processed_model_image == null or _processed_model_image.is_empty():
		_reprocess_raw_model_image()
	else:
		_refresh_wand_canvas()
		_sync_bg_controls()
	if _wand_overlay != null:
		_wand_overlay.visible = true


func _close_wand_editor() -> void:
	if _wand_overlay != null:
		_wand_overlay.visible = false


func _refresh_wand_canvas() -> void:
	if _wand_canvas == null:
		return
	if _processed_model_image == null or _processed_model_image.is_empty():
		_wand_canvas.set_preview_data(null, [], Rect2i(), Vector2i.ZERO)
		return
	var tex := ImageTexture.create_from_image(_processed_model_image)
	_wand_canvas.set_preview_data(tex, _bg_wand_points, _last_bg_crop_rect, _last_bg_base_size)
	if _wand_hint_lbl != null:
		_wand_hint_lbl.text = "Click trực tiếp vào lỗ nền kín bên trong nhân vật để xóa. (Đã chấm: %d vùng • Ctrl+Z để hoàn tác)" % _bg_wand_points.size()


func _on_wand_pixel_clicked(px: int, py: int) -> void:
	if _processed_model_image == null or _processed_model_image.is_empty():
		return
	if _last_bg_base_size.x <= 0 or _last_bg_base_size.y <= 0:
		return
	if px < 0 or px >= _processed_model_image.get_width() or py < 0 or py >= _processed_model_image.get_height():
		return
	var clicked := _processed_model_image.get_pixel(px, py)
	if clicked.a < 0.08:
		if _wand_hint_lbl != null:
			_wand_hint_lbl.text = "Vùng vừa click đã trong suốt — hãy click vào vùng nền màu/trắng còn sót bên trong nhân vật."
		return
	var base_x := float(_last_bg_crop_rect.position.x + px) + 0.5
	var base_y := float(_last_bg_crop_rect.position.y + py) + 0.5
	var uv := Vector2(
		clampf(base_x / float(_last_bg_base_size.x), 0.0, 0.9999),
		clampf(base_y / float(_last_bg_base_size.y), 0.0, 0.9999)
	)
	_bg_wand_points.append(uv)
	_reprocess_raw_model_image()


func _undo_wand_point() -> void:
	if _bg_wand_points.is_empty():
		return
	_bg_wand_points.pop_back()
	if _ensure_raw_model_image_loaded():
		_reprocess_raw_model_image()
	else:
		_sync_bg_controls()
		_refresh_wand_canvas()


func _reset_wand_points() -> void:
	if _bg_wand_points.is_empty():
		return
	_bg_wand_points.clear()
	if _ensure_raw_model_image_loaded():
		_reprocess_raw_model_image()
	else:
		_sync_bg_controls()
		_refresh_wand_canvas()


func _unhandled_input(event: InputEvent) -> void:
	if _wand_overlay == null or not _wand_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_ESCAPE:
			_close_wand_editor()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_Z and (kev.ctrl_pressed or kev.meta_pressed):
			_undo_wand_point()
			get_viewport().set_input_as_handled()


func _set_preview_mode(mode: String) -> void:
	_preview_mode = mode
	if _pv_test_flow != null:
		_pv_test_flow.visible = (mode == "MODEL")
	if _btn_test_atk != null:
		_btn_test_atk.visible = (mode == "MODEL")
	if _btn_test_hit != null:
		_btn_test_hit.visible = (mode == "MODEL")
	if _btn_test_death != null:
		_btn_test_death.visible = (mode == "MODEL")
	if _btn_test_skill_ready != null:
		_btn_test_skill_ready.visible = (mode == "MODEL")
	if _btn_test_skill_cast != null:
		_btn_test_skill_cast.visible = (mode == "MODEL")
	if _btn_test_summon != null:
		_btn_test_summon.visible = (mode == "MODEL")
	if _btn_test_buff != null:
		_btn_test_buff.visible = (mode == "MODEL")
	_refresh_preview()


func _generate_auto_code() -> String:
	var prefix := "mon" if _type_opt.selected == 0 else "spl"
	return "custom_%s_%d" % [prefix, Time.get_unix_time_from_system() * 100 + (Time.get_ticks_msec() % 100)]


func _build_entry_dict(for_save: bool = false) -> Dictionary:
	var code := _editing_code
	if code.is_empty():
		code = _generate_auto_code() if for_save else "preview_card"
	var display_name := _name_edit.text.strip_edges()
	if display_name.is_empty():
		display_name = "Thẻ Mới"
	var rarity: String = str(RARITIES[_rarity_opt.selected])
	var desc := _desc_edit.text.strip_edges()

	var model_art_path := _model_art_path_edit.text.strip_edges()
	var card_art_path := ""
	if _type_opt.selected == 0 and _card_use_model_art_chk.button_pressed:
		card_art_path = model_art_path
	else:
		card_art_path = _card_art_path_edit.text.strip_edges()

	if _type_opt.selected == 0:
		var creature_code := _editing_creature_code if not _editing_creature_code.is_empty() else (code + "_unit")
		var passive_code := str(PASSIVES[_passive_opt.selected]["code"])
		var skill_code := str(SKILLS[_skill_opt.selected]["code"])
		var skill_cond := str(SKILL_CONDS[_skill_cond_opt.selected]["code"])
		var sprite_key := str(_sprite_choices[_sprite_opt.selected]["code"])
		var effective_model_art := model_art_path if sprite_key == "__from_image__" else ""
		var effective_sprite_key := ("img_" + code) if sprite_key == "__from_image__" else sprite_key
		return {
			"creature": {
				"code": creature_code,
				"name": display_name,
				"faction": FACTIONS[_faction_opt.selected],
				"baseHp": int(_hp_spin.value),
				"baseAtk": int(_atk_spin.value),
				"baseDef": int(_def_spin.value),
				"rarity": rarity,
				"spriteKey": effective_sprite_key,
				"artworkPath": effective_model_art,
				"modelScaleLevel": int(_model_scale_slider.value) if _model_scale_slider != null else CreatureDef.DEFAULT_MODEL_SCALE_LEVEL,
				"animIdle": (_anim_idle_opt.selected + 1) if _anim_idle_opt != null else 1,
				"animAttack": (_anim_attack_opt.selected + 1) if _anim_attack_opt != null else 1,
				"animHit": (_anim_hit_opt.selected + 1) if _anim_hit_opt != null else 1,
				"animDeath": (_anim_death_opt.selected + 1) if _anim_death_opt != null else 1,
				"animSkillReady": (_anim_skill_ready_opt.selected + 1) if _anim_skill_ready_opt != null else 1,
				"animSkillCast": (_anim_skill_cast_opt.selected + 1) if _anim_skill_cast_opt != null else 1,
				"animSummon": (_anim_summon_opt.selected + 1) if _anim_summon_opt != null else 1,
				"animBuff": (_anim_buff_opt.selected + 1) if _anim_buff_opt != null else 1,
				"passiveCode": passive_code,
				"passiveName": _passive_name_edit.text.strip_edges(),
				"passiveDescription": _passive_desc_edit.text.strip_edges(),
				"passiveSpec": _collect_passive_spec(),
				"skillCode": skill_code,
				"skillName": _skill_name_edit.text.strip_edges(),
				"skillDescription": _skill_desc_edit.text.strip_edges(),
				"skillCondition": skill_cond,
				"skillSpec": _collect_skill_spec(),
			},
			"card": {
				"code": code,
				"name": display_name,
				"cardType": "CREATURE",
				"creatureCode": creature_code,
				"power": int(_atk_spin.value),
				"rarity": rarity,
				"artworkKey": code,
				"artworkPath": card_art_path,
				"description": desc,
				"effect": {"target": "EMPTY_LAND"},
			},
		}
	else:
		var spec := _collect_spell_spec()
		return {
			"card": {
				"code": code,
				"name": display_name,
				"cardType": "SPELL",
				"power": SpellSpec.extract_primary_power(spec),
				"rarity": rarity,
				"artworkKey": code,
				"artworkPath": card_art_path,
				"description": desc,
				"effect": spec,
			},
		}


func _refresh_preview() -> void:
	if _preview_holder == null:
		return
	for ch in _preview_holder.get_children():
		ch.queue_free()
	_preview_model_host = null

	var entry := _build_entry_dict(false)
	var temp_cat := CatalogData.new()
	temp_cat.register_custom_entry(entry)

	if _preview_mode == "MODEL" and entry.has("creature"):
		var cr: Dictionary = entry["creature"]
		var arena_bg := Panel.new()
		arena_bg.position = Vector2(0, 12)
		arena_bg.size = Vector2(154, 170)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.20, 0.44, 0.28, 1.0)
		st.border_width_left = 3
		st.border_width_top = 3
		st.border_width_right = 3
		st.border_width_bottom = 3
		st.border_color = Color(0.36, 0.88, 0.50)
		st.corner_radius_top_left = 12
		st.corner_radius_top_right = 12
		st.corner_radius_bottom_left = 12
		st.corner_radius_bottom_right = 12
		arena_bg.add_theme_stylebox_override("panel", st)
		_preview_holder.add_child(arena_bg)

		_preview_model_host = CreatureModelHost.new()
		var scale_lv := int(cr.get("modelScaleLevel", CreatureDef.DEFAULT_MODEL_SCALE_LEVEL))
		var sf := 0.96 * CreatureDef.scale_level_to_factor(scale_lv)
		var y_drop := (1.0 - CreatureDef.scale_level_to_factor(scale_lv)) * 22.0
		_preview_model_host.position = Vector2(77, 86 + y_drop)
		_preview_model_host.scale = Vector2(sf, sf)
		arena_bg.add_child(_preview_model_host)
		_preview_model_host.setup(
			str(cr.get("spriteKey", "")),
			str(cr.get("faction", "ĐỒNG BẰNG")),
			1.0,
			str(cr.get("artworkPath", "")),
			{
				"idle": int(cr.get("animIdle", 1)),
				"attack": int(cr.get("animAttack", 1)),
				"hit": int(cr.get("animHit", 1)),
				"death": int(cr.get("animDeath", 1)),
				"skill_ready": int(cr.get("animSkillReady", 1)),
				"skill_cast": int(cr.get("animSkillCast", 1)),
				"summon": int(cr.get("animSummon", 1)),
				"buff": int(cr.get("animBuff", 1)),
			}
		)
		return

	var card_def := CardDef.from_dict(entry["card"])
	_preview_card = CardUI.new()
	_preview_holder.add_child(_preview_card)
	_preview_card.setup(0, card_def, true, false, temp_cat)
	_preview_card.set_display_scale(1.0, false)


func _on_save_card_pressed() -> void:
	if not _session.is_admin():
		_status_lbl.text = "Từ chối truy cập: chỉ tài khoản Admin mới có quyền tạo và sửa thẻ!"
		return
	var is_update := not _editing_code.is_empty()
	var entry := _build_entry_dict(true)
	var card_code := str(entry["card"]["code"])

	if _session.online_mode:
		var payload: Dictionary = entry["card"].duplicate(true)
		if entry.has("creature"):
			payload["creature"] = entry["creature"].duplicate(true)
		_save_btn.disabled = true
		_status_lbl.text = "Đang đồng bộ ảnh & lưu thẻ lên máy chủ..."

		var uploaded_cache: Dictionary = {}
		var card_art := str(payload.get("artworkPath", ""))
		if card_art.begins_with("user://"):
			var up_url := await _upload_local_art_if_needed(card_art, uploaded_cache)
			if up_url.is_empty():
				_save_btn.disabled = false
				return
			payload["artworkPath"] = up_url
			entry["card"]["artworkPath"] = up_url
		if payload.has("creature") and payload["creature"] is Dictionary:
			var cr_art := str(payload["creature"].get("artworkPath", ""))
			if cr_art.begins_with("user://"):
				var up_cr_url := await _upload_local_art_if_needed(cr_art, uploaded_cache)
				if up_cr_url.is_empty():
					_save_btn.disabled = false
					return
				payload["creature"]["artworkPath"] = up_cr_url
				entry["creature"]["artworkPath"] = up_cr_url

		var res: Dictionary
		if is_update:
			res = await _api.update_admin_card(card_code, payload)
			if not res.get("ok", false) and int(res.get("status", 0)) == 404:
				res = await _api.create_admin_card(payload)
		else:
			res = await _api.create_admin_card(payload)
		_save_btn.disabled = false
		if not res.get("ok", false):
			_status_lbl.text = "Lỗi máy chủ (%d): %s" % [int(res.get("status", 0)), str(res.get("error", "Không thể lưu thẻ"))]
			return
		var data: Variant = res.get("data", null)
		if data is Dictionary:
			_session.catalog.upsert_remote_entry(data.get("card", {}), data.get("creature", null))
		else:
			_session.catalog.register_custom_entry(entry)
		_session.owned_cards[card_code] = maxi(3, int(_session.owned_cards.get(card_code, 3)))
		if entry.has("creature"):
			var c_code := str(entry["creature"]["code"])
			_editing_creature_code = c_code
			if not _session.owned_creatures.has(c_code):
				_session.owned_creatures.append(c_code)
		else:
			_editing_creature_code = ""
		_status_lbl.text = "%s thẻ [%s] thành công và đã đồng bộ cho mọi người chơi!" % ["Cập nhật" if is_update else "Đã tạo", str(entry["card"]["name"])]
		_editing_code = card_code
		_save_btn.text = "Cập Nhật Thẻ"
		_new_mode_btn.visible = true
		_refresh_saved_list()
		return

	if _session.catalog.save_custom_entry(entry):
		_session.owned_cards[card_code] = maxi(3, int(_session.owned_cards.get(card_code, 3)))
		if entry.has("creature"):
			var c_code := str(entry["creature"]["code"])
			_editing_creature_code = c_code
			if not _session.owned_creatures.has(c_code):
				_session.owned_creatures.append(c_code)
		else:
			_editing_creature_code = ""
		_status_lbl.text = "%s thẻ [%s] thành công!" % ["Cập nhật" if is_update else "Đã tạo", str(entry["card"]["name"])]
		_editing_code = card_code
		_save_btn.text = "Cập Nhật Thẻ"
		_new_mode_btn.visible = true
		_refresh_saved_list()
	else:
		_status_lbl.text = "Lỗi: không thể lưu file custom_cards.json!"


func _upload_local_art_if_needed(local_path: String, uploaded_cache: Dictionary) -> String:
	if uploaded_cache.has(local_path):
		return str(uploaded_cache[local_path])
	var abs_p := ProjectSettings.globalize_path(local_path)
	if not FileAccess.file_exists(abs_p):
		_status_lbl.text = "Không tìm thấy file ảnh cục bộ: %s" % local_path.get_file()
		return ""
	var bytes := FileAccess.get_file_as_bytes(abs_p)
	var ext := local_path.get_extension().to_lower()
	var ct := "image/jpeg" if ext in ["jpg", "jpeg"] else ("image/webp" if ext == "webp" else "image/png")
	var up_res := await _api.upload_admin_media(local_path.get_file(), ct, bytes)
	if not up_res.get("ok", false) or not (up_res.get("data", null) is Dictionary):
		_status_lbl.text = "Lỗi tải ảnh lên máy chủ (%d): %s" % [int(up_res.get("status", 0)), str(up_res.get("error", ""))]
		return ""
	var url := str(up_res["data"].get("url", ""))
	if url.is_empty():
		_status_lbl.text = "Máy chủ không trả về đường dẫn ảnh!"
		return ""
	uploaded_cache[local_path] = url
	return url


func _reset_to_create_mode() -> void:
	_editing_code = ""
	_editing_creature_code = ""
	_raw_model_image = null
	_processed_model_image = null
	_bg_wand_points.clear()
	_last_bg_crop_rect = Rect2i()
	_last_bg_base_size = Vector2i.ZERO
	_close_wand_editor()
	_raw_card_image = null
	_reset_card_art_transform_state()
	_model_art_path_edit.text = ""
	_card_art_path_edit.text = ""
	_card_use_model_art_chk.button_pressed = true
	_name_edit.text = "Thẻ Mới"
	if _bg_mode_opt != null:
		_bg_mode_opt.select(0)
	if _model_scale_slider != null:
		_model_scale_slider.value = CreatureDef.DEFAULT_MODEL_SCALE_LEVEL
		_update_model_scale_label()
	if _anim_idle_opt != null:
		_anim_idle_opt.select(0)
	if _anim_attack_opt != null:
		_anim_attack_opt.select(0)
	if _anim_hit_opt != null:
		_anim_hit_opt.select(0)
	if _anim_death_opt != null:
		_anim_death_opt.select(0)
	if _anim_skill_ready_opt != null:
		_anim_skill_ready_opt.select(0)
	if _anim_skill_cast_opt != null:
		_anim_skill_cast_opt.select(0)
	if _anim_summon_opt != null:
		_anim_summon_opt.select(0)
	if _anim_buff_opt != null:
		_anim_buff_opt.select(0)
	_save_btn.text = "Lưu Thẻ Mới"
	_new_mode_btn.visible = false
	_status_lbl.text = "Đang ở chế độ Tạo Thẻ Mới (mã tự động sinh)."
	if _sp_preset_opt != null:
		_sp_preset_opt.select(1)
		_apply_spell_preset("DAMAGE", false)
	if _archetype_opt != null:
		_archetype_opt.select(0)
	_update_budget_display()
	_sync_bg_controls()
	_sync_card_art_controls()
	_auto_fill_description()


func _load_entry_for_edit(entry: Dictionary) -> void:
	var c: Dictionary = entry.get("card", {})
	_editing_code = str(c.get("code", ""))
	_editing_creature_code = ""
	_name_edit.text = str(c.get("name", ""))
	_desc_edit.text = str(c.get("description", ""))
	_raw_model_image = null
	_processed_model_image = null
	_bg_wand_points.clear()
	_last_bg_crop_rect = Rect2i()
	_last_bg_base_size = Vector2i.ZERO
	_close_wand_editor()
	_raw_card_image = null
	_reset_card_art_transform_state()

	var rarity := str(c.get("rarity", "THƯỜNG"))
	var r_idx := clampi(CardUI.rarity_to_stars(rarity) - 1, 0, RARITIES.size() - 1)
	_rarity_opt.select(r_idx)

	var is_creature := str(c.get("cardType", "SPELL")) == "CREATURE"
	_type_opt.select(0 if is_creature else 1)
	_on_type_changed(0 if is_creature else 1)

	var card_art := str(c.get("artworkPath", ""))
	if is_creature and entry.has("creature"):
		var cr: Dictionary = entry["creature"]
		_editing_creature_code = str(cr.get("code", c.get("creatureCode", "")))
		var f_idx := FACTIONS.find(str(cr.get("faction", "NGÔ")))
		_faction_opt.select(f_idx if f_idx >= 0 else 0)
		_hp_spin.value = int(cr.get("baseHp", 40))
		_atk_spin.value = int(cr.get("baseAtk", 10))
		_def_spin.value = int(cr.get("baseDef", 2))
		if _model_scale_slider != null:
			_model_scale_slider.value = clampi(int(cr.get("modelScaleLevel", CreatureDef.DEFAULT_MODEL_SCALE_LEVEL)), 1, CreatureDef.MODEL_SCALE_STEPS)
			_update_model_scale_label()
		if _anim_idle_opt != null:
			_anim_idle_opt.select(clampi(int(cr.get("animIdle", 1)), 1, CreatureDef.ANIM_VARIANT_COUNT) - 1)
		if _anim_attack_opt != null:
			_anim_attack_opt.select(clampi(int(cr.get("animAttack", 1)), 1, CreatureDef.ANIM_VARIANT_COUNT) - 1)
		if _anim_hit_opt != null:
			_anim_hit_opt.select(clampi(int(cr.get("animHit", 1)), 1, CreatureDef.ANIM_VARIANT_COUNT) - 1)
		if _anim_death_opt != null:
			_anim_death_opt.select(clampi(int(cr.get("animDeath", 1)), 1, CreatureDef.ANIM_VARIANT_COUNT) - 1)
		if _anim_skill_ready_opt != null:
			_anim_skill_ready_opt.select(clampi(int(cr.get("animSkillReady", 1)), 1, CreatureDef.SKILL_ANIM_VARIANT_COUNT) - 1)
		if _anim_skill_cast_opt != null:
			_anim_skill_cast_opt.select(clampi(int(cr.get("animSkillCast", 1)), 1, CreatureDef.SKILL_ANIM_VARIANT_COUNT) - 1)
		if _anim_summon_opt != null:
			_anim_summon_opt.select(clampi(int(cr.get("animSummon", 1)), 1, CreatureDef.SUMMON_ANIM_VARIANT_COUNT) - 1)
		if _anim_buff_opt != null:
			_anim_buff_opt.select(clampi(int(cr.get("animBuff", 1)), 1, CreatureDef.BUFF_ANIM_VARIANT_COUNT) - 1)

		var p_spec: Dictionary = cr.get("passiveSpec", {}) if cr.get("passiveSpec", {}) is Dictionary else {}
		var p_code := "CUSTOM_PASSIVE" if (not p_spec.is_empty() and not str(p_spec.get("effectType", "")).is_empty()) else str(cr.get("passiveCode", ""))
		for i in range(PASSIVES.size()):
			if str(PASSIVES[i]["code"]) == p_code:
				_passive_opt.select(i)
				break
		if _custom_passive_box != null:
			_custom_passive_box.visible = (p_code == "CUSTOM_PASSIVE")
			if p_code == "CUSTOM_PASSIVE":
				_load_passive_spec_into_ui(p_spec)

		var sk_spec: Dictionary = cr.get("skillSpec", {}) if cr.get("skillSpec", {}) is Dictionary else {}
		var sk_code := "CUSTOM_SKILL" if (not sk_spec.is_empty() and not str(sk_spec.get("effectType", "")).is_empty()) else str(cr.get("skillCode", ""))
		for i in range(SKILLS.size()):
			if str(SKILLS[i]["code"]) == sk_code:
				_skill_opt.select(i)
				break
		if _custom_skill_box != null:
			_custom_skill_box.visible = (sk_code == "CUSTOM_SKILL")
			if sk_code == "CUSTOM_SKILL":
				_load_skill_spec_into_ui(sk_spec)

		var sc_code := str(cr.get("skillCondition", "ALWAYS"))
		for i in range(SKILL_CONDS.size()):
			if str(SKILL_CONDS[i]["code"]) == sc_code:
				_skill_cond_opt.select(i)
				break

		_passive_name_edit.text = str(cr.get("passiveName", ""))
		_passive_desc_edit.text = str(cr.get("passiveDescription", ""))
		_skill_name_edit.text = str(cr.get("skillName", ""))
		_skill_desc_edit.text = str(cr.get("skillDescription", ""))

		var model_art := str(cr.get("artworkPath", ""))
		_model_art_path_edit.text = model_art
		if not model_art.is_empty():
			_sprite_opt.select(0)
		else:
			var sk := str(cr.get("spriteKey", ""))
			var matched_sprite := false
			for i in range(_sprite_choices.size()):
				if str(_sprite_choices[i]["code"]) == sk:
					_sprite_opt.select(i)
					matched_sprite = true
					break
			if not matched_sprite and _sprite_choices.size() > 1:
				_sprite_opt.select(1)
		_on_sprite_choice_changed(_sprite_opt.selected)

		var same_art := (not model_art.is_empty() and card_art == model_art)
		_card_use_model_art_chk.button_pressed = same_art
		_card_art_path_edit.text = "" if same_art else card_art
	else:
		var eff: Dictionary = c.get("effect", {}) if c.get("effect", {}) is Dictionary else {}
		var norm := SpellSpec.normalize(eff, int(c.get("power", 0)))
		_load_spell_spec_into_ui(norm, true)
		_card_art_path_edit.text = card_art

	_sync_card_art_controls()
	_update_budget_display()
	_save_btn.text = "Cập Nhật Thẻ"
	_new_mode_btn.visible = true
	var origin_tag := "Thẻ Khởi Tạo" if _session.catalog.is_default_card(_editing_code) else "Thẻ Tự Tạo"
	_status_lbl.text = "Đang sửa %s: [%s]" % [origin_tag, _name_edit.text]
	_refresh_preview()


func _on_copy_json_pressed() -> void:
	var json_str := JSON.stringify(_build_entry_dict(true), "\t")
	DisplayServer.clipboard_set(json_str)
	_status_lbl.text = "Đã sao chép JSON của thẻ vào Clipboard!"


func _on_export_png_selected(dest_path: String) -> void:
	var final_path := dest_path if dest_path.to_lower().ends_with(".png") else dest_path + ".png"
	var vp := SubViewport.new()
	vp.size = Vector2i(276, 392)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var entry := _build_entry_dict(false)
	var temp_cat := CatalogData.new()
	temp_cat.register_custom_entry(entry)
	var card_def := CardDef.from_dict(entry["card"])

	var shot_card := CardUI.new()
	vp.add_child(shot_card)
	shot_card.setup(0, card_def, true, false, temp_cat)
	shot_card.set_display_scale(2.0, false)

	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(final_path)
		_status_lbl.text = "Đã xuất ảnh thẻ PNG: %s" % final_path.get_file()
	vp.queue_free()


func _refresh_saved_list() -> void:
	for ch in _saved_list_box.get_children():
		ch.queue_free()

	var all_codes := _session.catalog.get_all_card_codes()
	var shown := 0

	for c_code in all_codes:
		var is_default := _session.catalog.is_default_card(c_code)
		var is_modified := _session.catalog.has_custom_override(c_code)
		if _list_filter_mode == "DEFAULT" and not is_default:
			continue
		if _list_filter_mode == "CUSTOM" and is_default:
			continue

		var card := _session.catalog.get_card(c_code)
		if card == null:
			continue
		shown += 1

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_saved_list_box.add_child(row)

		var origin_badge := "[TỰ TẠO]"
		var lbl_col := CartoonUITheme.ACCENT_GREEN
		if is_default:
			if is_modified:
				origin_badge = "[GỐC•ĐÃ SỬA]"
				lbl_col = CartoonUITheme.ACCENT_AMBER
			else:
				origin_badge = "[GỐC]"
				lbl_col = CartoonUITheme.INK_DARK

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text = "%s [%s] %s (%s)" % [
			origin_badge,
			"QUÁI" if card.is_creature_card() else "PHÉP",
			card.display_name,
			CardUI.rarity_stars_text(card.rarity),
		]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", lbl_col)
		row.add_child(lbl)

		var edit_btn := Button.new()
		edit_btn.text = "Sửa"
		edit_btn.custom_minimum_size = Vector2(52, 28)
		var code_copy := c_code
		edit_btn.pressed.connect(func():
			var entry := _session.catalog.get_editable_entry(code_copy)
			if not entry.is_empty():
				_load_entry_for_edit(entry)
		)
		row.add_child(edit_btn)

		if is_default:
			if is_modified:
				var reset_btn := Button.new()
				reset_btn.text = "Khôi Phục"
				reset_btn.custom_minimum_size = Vector2(78, 28)
				reset_btn.pressed.connect(func():
					_session.catalog.delete_custom_entry(code_copy)
					_session.owned_cards[code_copy] = maxi(3, int(_session.owned_cards.get(code_copy, 3)))
					if _editing_code == code_copy:
						var restored := _session.catalog.get_editable_entry(code_copy)
						if not restored.is_empty():
							_load_entry_for_edit(restored)
					_refresh_saved_list()
					_status_lbl.text = "Đã khôi phục thẻ khởi tạo [%s] về mặc định!" % code_copy
				)
				row.add_child(reset_btn)
		else:
			var del_btn := Button.new()
			del_btn.text = "Xóa"
			del_btn.custom_minimum_size = Vector2(52, 28)
			del_btn.pressed.connect(func():
				_session.catalog.delete_custom_entry(code_copy)
				_session.owned_cards.erase(code_copy)
				if _editing_code == code_copy:
					_reset_to_create_mode()
				_refresh_saved_list()
				_status_lbl.text = "Đã xóa thẻ tự tạo!"
			)
			row.add_child(del_btn)

	if shown == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "Chưa có thẻ nào trong nhóm lọc này."
		empty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		_saved_list_box.add_child(empty_lbl)


class _MagicWandCanvas extends Control:
	signal pixel_clicked(px: int, py: int)

	var _tex: Texture2D = null
	var _wand_points: Array[Vector2] = []
	var _crop_rect: Rect2i = Rect2i()
	var _base_size: Vector2i = Vector2i.ZERO
	var _draw_rect: Rect2 = Rect2()

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		clip_contents = true

	func set_preview_data(tex: Texture2D, points: Array, crop_rect: Rect2i, base_size: Vector2i) -> void:
		_tex = tex
		_wand_points.clear()
		for pt in points:
			if pt is Vector2:
				_wand_points.append(pt)
		_crop_rect = crop_rect
		_base_size = base_size
		queue_redraw()

	func _compute_draw_rect() -> Rect2:
		if _tex == null:
			return Rect2()
		var ts := _tex.get_size()
		if ts.x <= 0.0 or ts.y <= 0.0:
			return Rect2()
		var pad := 12.0
		var avail := Vector2(maxf(16.0, size.x - pad * 2.0), maxf(16.0, size.y - pad * 2.0))
		var scale_f := minf(avail.x / ts.x, avail.y / ts.y)
		var dw := ts.x * scale_f
		var dh := ts.y * scale_f
		return Rect2((size.x - dw) * 0.5, (size.y - dh) * 0.5, dw, dh)

	func _draw() -> void:
		var tile := 14.0
		var col_a := Color(0.90, 0.92, 0.95, 1.0)
		var col_b := Color(0.79, 0.82, 0.87, 1.0)
		var cols := int(ceil(size.x / tile))
		var rows := int(ceil(size.y / tile))
		for r in range(rows):
			for c in range(cols):
				var col := col_a if ((r + c) % 2 == 0) else col_b
				draw_rect(Rect2(c * tile, r * tile, tile, tile), col, true)

		_draw_rect = _compute_draw_rect()
		if _tex != null and _draw_rect.size.x > 0.0 and _draw_rect.size.y > 0.0:
			draw_texture_rect(_tex, _draw_rect, false)
			draw_rect(_draw_rect, Color(0.12, 0.15, 0.27, 0.45), false, 1.5)

			if _base_size.x > 0 and _base_size.y > 0 and _crop_rect.size.x > 0 and _crop_rect.size.y > 0:
				for uv in _wand_points:
					var bx := uv.x * float(_base_size.x)
					var by := uv.y * float(_base_size.y)
					var cx := bx - float(_crop_rect.position.x)
					var cy := by - float(_crop_rect.position.y)
					if cx >= 0.0 and cx <= float(_crop_rect.size.x) and cy >= 0.0 and cy <= float(_crop_rect.size.y):
						var sx := _draw_rect.position.x + (cx / float(_crop_rect.size.x)) * _draw_rect.size.x
						var sy := _draw_rect.position.y + (cy / float(_crop_rect.size.y)) * _draw_rect.size.y
						var pt := Vector2(sx, sy)
						draw_circle(pt, 5.5, Color(1.0, 0.42, 0.12, 0.85))
						draw_arc(pt, 6.5, 0.0, TAU, 16, Color.WHITE, 1.5)

		draw_rect(Rect2(Vector2.ZERO, size), CartoonUITheme.INK_DARK, false, 2.0)

	func _gui_input(event: InputEvent) -> void:
		if _tex == null:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				_draw_rect = _compute_draw_rect()
				if _draw_rect.has_point(mb.position) and _draw_rect.size.x > 0.0 and _draw_rect.size.y > 0.0:
					var ts := _tex.get_size()
					var u := (mb.position.x - _draw_rect.position.x) / _draw_rect.size.x
					var v := (mb.position.y - _draw_rect.position.y) / _draw_rect.size.y
					var px := clampi(int(floor(u * ts.x)), 0, maxi(0, int(ts.x) - 1))
					var py := clampi(int(floor(v * ts.y)), 0, maxi(0, int(ts.y) - 1))
					pixel_clicked.emit(px, py)
					accept_event()


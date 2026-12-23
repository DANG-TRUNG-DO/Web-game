class_name ReactionSystem
extends RefCounted

## Hệ thống Phản Ứng Trạng Thái theo dữ liệu (Data-Driven) + hàng đợi FIFO giới hạn độ sâu.
## Đồng bộ 100% với PvpReactionSystem.java (MAX_REACTION_DEPTH = 4).

const MAX_REACTION_DEPTH := 4

const RULES := [
	{
		"id": "VENOM_EXPLOSION",
		"labelVi": "Nổ Độc",
		"existingStatus": StatusRegistry.POISON,
		"incomingStatus": StatusRegistry.BURN,
		"bonusDamage": 8,
		"consumeExisting": true,
		"consumeIncoming": false,
		"splashDamage": 0,
		"applyStatus": "",
		"applyTurns": 0,
		"applyValue": 0,
	},
	{
		"id": "THERMAL_SHOCK",
		"labelVi": "Sốc Nhiệt",
		"existingStatus": StatusRegistry.BURN,
		"incomingStatus": StatusRegistry.STUN,
		"bonusDamage": 6,
		"consumeExisting": false,
		"consumeIncoming": false,
		"splashDamage": 0,
		"applyStatus": StatusRegistry.VULNERABLE,
		"applyTurns": 1,
		"applyValue": 25,
	},
	{
		"id": "TOXIC_SHATTER",
		"labelVi": "Độc Toái",
		"existingStatus": StatusRegistry.POISON,
		"incomingStatus": StatusRegistry.VULNERABLE,
		"bonusDamage": 4,
		"consumeExisting": false,
		"consumeIncoming": false,
		"splashDamage": 0,
		"applyStatus": "",
		"applyTurns": 0,
		"applyValue": 0,
	},
	{
		"id": "VAPORIZE",
		"labelVi": "Bốc Hơi",
		"existingStatus": StatusRegistry.WET,
		"incomingStatus": StatusRegistry.BURN,
		"bonusDamage": 6,
		"consumeExisting": true,
		"consumeIncoming": true,
		"splashDamage": 0,
		"applyStatus": "",
		"applyTurns": 0,
		"applyValue": 0,
	},
	{
		"id": "VAPORIZE",
		"labelVi": "Bốc Hơi",
		"existingStatus": StatusRegistry.BURN,
		"incomingStatus": StatusRegistry.WET,
		"bonusDamage": 6,
		"consumeExisting": true,
		"consumeIncoming": true,
		"splashDamage": 0,
		"applyStatus": "",
		"applyTurns": 0,
		"applyValue": 0,
	},
	{
		"id": "FREEZE",
		"labelVi": "Đóng Băng",
		"existingStatus": StatusRegistry.WET,
		"incomingStatus": StatusRegistry.CHILL,
		"bonusDamage": 3,
		"consumeExisting": true,
		"consumeIncoming": false,
		"splashDamage": 0,
		"applyStatus": StatusRegistry.STUN,
		"applyTurns": 1,
		"applyValue": 0,
	},
	{
		"id": "FREEZE",
		"labelVi": "Đóng Băng",
		"existingStatus": StatusRegistry.CHILL,
		"incomingStatus": StatusRegistry.WET,
		"bonusDamage": 3,
		"consumeExisting": false,
		"consumeIncoming": true,
		"splashDamage": 0,
		"applyStatus": StatusRegistry.STUN,
		"applyTurns": 1,
		"applyValue": 0,
	},
	{
		"id": "ELECTRO_CHARGE",
		"labelVi": "Điện Giật",
		"existingStatus": StatusRegistry.WET,
		"incomingStatus": StatusRegistry.SHOCK,
		"bonusDamage": 6,
		"consumeExisting": false,
		"consumeIncoming": false,
		"splashDamage": 3,
		"applyStatus": StatusRegistry.SKILL_LOCK,
		"applyTurns": 1,
		"applyValue": 0,
	},
	{
		"id": "ELECTRO_CHARGE",
		"labelVi": "Điện Giật",
		"existingStatus": StatusRegistry.SHOCK,
		"incomingStatus": StatusRegistry.WET,
		"bonusDamage": 6,
		"consumeExisting": false,
		"consumeIncoming": false,
		"splashDamage": 3,
		"applyStatus": StatusRegistry.SKILL_LOCK,
		"applyTurns": 1,
		"applyValue": 0,
	},
	{
		"id": "MELT",
		"labelVi": "Tan Chảy",
		"existingStatus": StatusRegistry.CHILL,
		"incomingStatus": StatusRegistry.BURN,
		"bonusDamage": 6,
		"consumeExisting": true,
		"consumeIncoming": true,
		"splashDamage": 0,
		"applyStatus": StatusRegistry.WET,
		"applyTurns": 2,
		"applyValue": 0,
	},
	{
		"id": "MELT",
		"labelVi": "Tan Chảy",
		"existingStatus": StatusRegistry.BURN,
		"incomingStatus": StatusRegistry.CHILL,
		"bonusDamage": 6,
		"consumeExisting": true,
		"consumeIncoming": true,
		"splashDamage": 0,
		"applyStatus": StatusRegistry.WET,
		"applyTurns": 2,
		"applyValue": 0,
	},
]


static func find_triggered_rules(target: CreatureInstance, incoming_status: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if target == null or not target.is_alive() or incoming_status.is_empty():
		return out
	var norm_in := incoming_status.strip_edges().to_upper()
	for rule in RULES:
		if str(rule["incomingStatus"]) == norm_in and target.has_status(str(rule["existingStatus"])):
			out.append(rule)
	return out


static func create_initial_queue(target: CreatureInstance, incoming_status: String) -> Array[Dictionary]:
	var q: Array[Dictionary] = []
	for rule in find_triggered_rules(target, incoming_status):
		q.append({"rule": rule, "depth": 1})
	return q

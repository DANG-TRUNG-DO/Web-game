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
		"applyStatus": "",
		"applyTurns": 0,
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

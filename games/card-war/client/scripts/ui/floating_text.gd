class_name FloatingText
extends Node2D

## Bouncy cartoon floating combat text (damage, heal, shield, status).

var _label: Label


static func spawn(parent: Node, global_pos: Vector2, text: String, color: Color) -> void:
	var ft := FloatingText.new()
	parent.add_child(ft)
	ft.global_position = global_pos
	ft._start(text, color)


func _start(text: String, color: Color) -> void:
	z_index = 200
	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12, 1.0))
	_label.add_theme_constant_override("outline_size", 7)
	_label.position = Vector2(-60, -18)
	_label.custom_minimum_size = Vector2(120, 36)
	add_child(_label)

	scale = Vector2(0.55, 0.55)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "global_position:y", global_position.y - 54.0, 0.85).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(self, "modulate:a", 0.0, 0.25)
	tw.finished.connect(queue_free)

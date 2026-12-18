class_name FloatingText
extends Node3D

var _label: Label3D
var _life: float = 1.1
var _t: float = 0.0

static func spawn(parent: Node, pos: Vector3, text: String, col: Color = Color(1, 0.9, 0.3), sz: int = 44) -> void:
	var ft := FloatingText.new()
	parent.add_child(ft)
	ft.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3))
	ft._setup(text, col, sz)

func _setup(text: String, col: Color, sz: int) -> void:
	_label = Label3D.new()
	_label.text = text
	_label.modulate = col
	_label.font_size = sz
	_label.outline_size = 8
	_label.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	add_child(_label)

func _process(delta: float) -> void:
	_t += delta
	global_position.y += 1.45 * delta
	if _label != null:
		var a := clampf(1.0 - _t / _life, 0.0, 1.0)
		_label.modulate.a = a
		_label.outline_modulate.a = a
	if _t >= _life:
		queue_free()

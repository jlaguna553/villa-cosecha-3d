class_name IsoCamera
extends Node3D

signal world_clicked(hit_pos: Vector3, collider: Object)

var cam: Camera3D
var target_pos: Vector3 = Vector3(0, 0, 0)
var target_dist: float = 26.0
var is_dragging: bool = false
var drag_moved: float = 0.0
var shake_amt: float = 0.0

func _ready() -> void:
	rotation_degrees = Vector3(-38.0, 45.0, 0.0)
	cam = Camera3D.new()
	cam.fov = 28.0 # Crisp isometric perspective feel!
	cam.position = Vector3(0, 0, target_dist)
	cam.current = true
	add_child(cam)

func trigger_shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)

func focus_dramatic(world_pos: Vector3) -> void:
	target_pos = Vector3(clampf(world_pos.x, -16.0, 16.0), 0.0, clampf(world_pos.z, -16.0, 16.0))
	trigger_shake(0.35)

func _process(delta: float) -> void:
	# WASD / Arrow camera panning aligned with 45° isometric view
	var pan := Vector2(
		Input.get_action_strength("pan_right") - Input.get_action_strength("pan_left"),
		Input.get_action_strength("pan_down") - Input.get_action_strength("pan_up")
	)
	if pan.length() > 0.05:
		var yaw_basis := Basis(Vector3.UP, rotation.y)
		var world_dir := yaw_basis * Vector3(pan.x, 0, pan.y)
		world_dir.y = 0
		target_pos += world_dir.normalized() * 14.0 * delta
		target_pos.x = clampf(target_pos.x, -22.0, 22.0)
		target_pos.z = clampf(target_pos.z, -22.0, 22.0)

	global_position = global_position.lerp(target_pos, delta * 9.0)
	cam.position.z = lerpf(cam.position.z, target_dist, delta * 10.0)

	if shake_amt > 0.005:
		cam.h_offset = randf_range(-shake_amt, shake_amt)
		cam.v_offset = randf_range(-shake_amt, shake_amt)
		shake_amt = lerpf(shake_amt, 0.0, delta * 10.0)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_dist = clampf(target_dist - 2.2, 14.0, 40.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_dist = clampf(target_dist + 2.2, 14.0, 40.0)
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			is_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag_moved = 0.0
			elif drag_moved < 10.0:
				_raycast_screen(event.position)
	elif event is InputEventMouseMotion:
		if is_dragging:
			_apply_pan_delta(event.relative)
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			drag_moved += event.relative.length()
			if drag_moved > 10.0:
				_apply_pan_delta(event.relative)
	elif event is InputEventScreenDrag:
		drag_moved += event.relative.length()
		if drag_moved > 12.0:
			_apply_pan_delta(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed:
			drag_moved = 0.0
		elif drag_moved <= 12.0:
			_raycast_screen(event.position)

func _apply_pan_delta(rel: Vector2) -> void:
	var yaw_basis := Basis(Vector3.UP, rotation.y)
	var d := yaw_basis * Vector3(-rel.x, 0, -rel.y) * (target_dist * 0.0014)
	target_pos += Vector3(d.x, 0, d.z)
	target_pos.x = clampf(target_pos.x, -22.0, 22.0)
	target_pos.z = clampf(target_pos.z, -22.0, 22.0)

func _raycast_screen(screen_pos: Vector2) -> void:
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 140.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1 | 2 | 4
	var res := get_world_3d().direct_space_state.intersect_ray(q)
	if not res.is_empty():
		world_clicked.emit(res["position"], res["collider"])

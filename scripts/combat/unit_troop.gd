class_name UnitTroop
extends CharacterBody3D

@export var troop_id: String = "campesino"
var home_pos: Vector3
var anim_player: AnimationPlayer
var attack_cd: float = 0.0
var hp: int = 160
var max_hp: int = 160
var atk_dmg: int = 20
var atk_range: float = 2.6
var move_spd: float = 4.4
var atk_anim: String = "Attack"

func _ready() -> void:
	add_to_group("troops")
	collision_layer = 4
	collision_mask = 1
	home_pos = global_position

	var tdata: Dictionary = FarmData.TROOPS.get(troop_id, {})
	max_hp = int(tdata.get("hp", 160))
	hp = max_hp
	atk_dmg = int(tdata.get("dmg", 20))
	var is_ranged := troop_id in ["arquera", "canonero", "avion", "avioncombate", "marino"]
	atk_range = 10.5 if is_ranged else 2.6
	atk_anim = "Shoot" if troop_id in ["arquera", "canonero"] else ("Cast" if troop_id in ["avion", "avioncombate"] else "Attack")
	move_spd = 4.8 if is_ranged else 4.2

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	add_child(col)

	var model_key := "arquero" if troop_id in ["arquera", "canonero"] else ("mago" if troop_id in ["avion", "avioncombate", "marino"] else "caballero")
	var packed := AssetRegistry.get_scene(AssetRegistry.UNITS[model_key])
	if packed != null:
		var m := packed.instantiate() as Node3D
		add_child(m)
		anim_player = _find_ap(m)
		if anim_player != null:
			for ln in ["Idle", "Walk", "Run"]:
				var rn := AssetRegistry.resolve_anim(anim_player, ln)
				if rn != "" and anim_player.has_animation(rn):
					anim_player.get_animation(rn).loop_mode = Animation.LOOP_LINEAR
			anim_player.speed_scale = randf_range(0.90, 1.12)
			_play("Idle", true)
			anim_player.seek(randf_range(0.0, 1.0), true)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0

	attack_cd = maxf(0.0, attack_cd - delta)
	var furia_mult := 1.45 if GameState.active_buff_furia > 0.0 else 1.0
	var spd := move_spd * furia_mult

	var target := _find_nearest_enemy()
	if target != null:
		var diff := target.global_position - global_position
		diff.y = 0
		var dist := diff.length()
		if dist > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(diff.x, diff.z), delta * 10.0)
		if dist <= atk_range:
			velocity.x = 0.0
			velocity.z = 0.0
			if attack_cd <= 0.0:
				attack_cd = 1.05 / furia_mult
				_play(atk_anim, true)
				var cmd_bonus := 1.0 + float(GameState.talents["comandante"]) * 0.15
				var final_d := int(round(float(atk_dmg) * furia_mult * cmd_bonus))
				if target.has_method("take_damage"):
					target.take_damage(final_d, atk_anim == "Cast")
		else:
			var dir := diff.normalized()
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			_play("Run")
	else:
		var to_home := home_pos - global_position
		to_home.y = 0
		if to_home.length() > 1.2:
			var dir := to_home.normalized()
			velocity.x = dir.x * (spd * 0.6)
			velocity.z = dir.z * (spd * 0.6)
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 7.0)
			_play("Walk")
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			_play("Idle")
	move_and_slide()

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := 24.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and e.has_method("is_alive") and e.is_alive():
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _play(logical: String, force: bool = false) -> void:
	if anim_player == null:
		return
	var rn := AssetRegistry.resolve_anim(anim_player, logical)
	if rn == "":
		return
	if anim_player.current_animation == rn and not force and anim_player.is_playing():
		return
	anim_player.play(rn, 0.14)

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_ap(c)
		if f != null:
			return f
	return null

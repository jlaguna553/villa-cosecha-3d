class_name WaveEnemy
extends CharacterBody3D

const BOSS_SHADER := preload("res://shaders/boss_aura.gdshader")

var is_boss: bool = false
var enemy_id: String = "esqueleto"
var display_name: String = "Mini Esqueleto"
var subtitle: String = ""
var max_hp: int = 90
var hp: int = 90
var armor: int = 0
var max_armor: int = 0
var dmg: int = 12
var move_speed: float = 2.8
var reward_coins: int = 18
var reward_gems: int = 0
var reward_relic: String = ""
var boss_phase: int = 1
var aura_color: Color = Color(0.35, 0.85, 1.0)
var model_scale: float = 1.0

var alive: bool = true
var anim_player: AnimationPlayer
var model_root: Node3D
var name_lbl: Label3D
var shader_mats: Array[ShaderMaterial] = []
var telegraph_cd: float = 4.5
var summoned: bool = false
var attack_cd: float = 0.0
var freeze_timer: float = 0.0

func apply_freeze(secs: float) -> void:
	freeze_timer = maxf(freeze_timer, secs)
	FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.2 * model_scale, 0), "❄ CONGELADO", Color(0.45, 0.90, 1.0), 38)

func is_alive() -> bool:
	return alive

func setup_minion(kind: String, wave_num: int) -> void:
	is_boss = false
	enemy_id = kind
	display_name = "Mini Esqueleto" if kind == "esqueleto" else "Goblin Saqueador"
	max_hp = 75 + wave_num * 25
	hp = max_hp
	dmg = 10 + wave_num * 2
	move_speed = 2.9 + minf(1.2, wave_num * 0.1)
	reward_coins = 16 + wave_num * 4
	model_scale = 1.0

func setup_boss(bdata: Dictionary, wave_num: int) -> void:
	is_boss = true
	enemy_id = str(bdata["id"])
	display_name = str(bdata["name"])
	subtitle = str(bdata["subtitle"])
	max_hp = int(bdata["hp"]) + (wave_num - 1) * 140
	hp = max_hp
	max_armor = 120
	armor = max_armor
	dmg = int(bdata["dmg"])
	move_speed = float(bdata["speed"])
	model_scale = float(bdata["scale"])
	aura_color = bdata["aura"]
	reward_coins = int(bdata["reward_coins"])
	reward_gems = int(bdata["reward_gems"])
	reward_relic = str(bdata["reward_relic"])

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55 * model_scale
	cap.height = 1.85 * model_scale
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col)

	var boss_model_key := enemy_id if AssetRegistry.BOSSES.has(enemy_id) else "zombi_gigante"
	var path: String = AssetRegistry.BOSSES.get(boss_model_key, AssetRegistry.BOSSES["rey_esqueleto"]) if is_boss else AssetRegistry.UNITS.get(enemy_id, AssetRegistry.UNITS["esqueleto"])
	var packed := AssetRegistry.get_scene(path)
	if packed != null:
		model_root = packed.instantiate() as Node3D
		model_root.scale = Vector3.ONE * model_scale
		add_child(model_root)
		anim_player = _find_ap(model_root)
		if anim_player != null:
			for ln in ["Idle", "Walk", "Run"]:
				var rn := AssetRegistry.resolve_anim(anim_player, ln)
				if rn != "" and anim_player.has_animation(rn):
					anim_player.get_animation(rn).loop_mode = Animation.LOOP_LINEAR
			anim_player.speed_scale = randf_range(0.88, 1.14)
			_play("Run", true)
			anim_player.seek(randf_range(0.0, 0.9), true)
		if is_boss:
			_apply_boss_shader(model_root)
			var l := OmniLight3D.new()
			l.position = Vector3(0, 2.2, 0)
			l.light_color = aura_color
			l.light_energy = 2.4
			l.omni_range = 10.0
			add_child(l)
			GameState.set_active_boss(self)

	name_lbl = Label3D.new()
	name_lbl.position = Vector3(0, 2.2 * model_scale + 0.35, 0)
	name_lbl.font_size = 38 if is_boss else 28
	name_lbl.outline_size = 6
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(name_lbl)
	_update_label()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if freeze_timer > 0.0:
		freeze_timer = maxf(0.0, freeze_timer - delta)
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0

	attack_cd = maxf(0.0, attack_cd - delta)
	# March toward the village center (-4, 0, 0)
	var goal := Vector3(-4.0, 0.0, 0.0)
	var diff := goal - global_position
	diff.y = 0
	if diff.length() > 3.2:
		var dir := diff.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
		_play("Run")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_cd <= 0.0:
			attack_cd = 1.8
			_play("Attack", true)
			GameState.push_toast("¡%s está golpeando la aldea! Haz clic para atacarlo." % display_name, Color(1.0, 0.45, 0.35))

	if is_boss:
		if not summoned and hp <= int(max_hp * 0.5):
			summoned = true
			boss_phase = 2
			_summon_minions()
		telegraph_cd -= delta
		if telegraph_cd <= 0.0:
			telegraph_cd = 4.2 if boss_phase == 2 else 5.8
			_cast_telegraphed_slam()

	move_and_slide()

func take_damage(raw_amount: int, armor_pierce: bool = false) -> void:
	if not alive:
		return
	var is_crit := randf() < 0.20
	var final_dmg := int(round(float(raw_amount) * (1.75 if is_crit else 1.0)))

	# Authentic Villa Cosecha Boss Armor mechanic!
	if is_boss and armor > 0:
		var arm_dmg := final_dmg * (2 if armor_pierce else 1)
		armor = maxi(0, armor - arm_dmg)
		final_dmg = maxi(4, int(final_dmg * 0.35))
		if armor == 0:
			GameState.push_toast("¡ARMADURA DEL JEFE ROTA! Ahora recibe daño x2.", Color(0.45, 0.95, 1.0))
			AudioManager.play_sfx("fanfare")
	elif is_boss and max_armor > 0 and armor == 0:
		final_dmg *= 2

	hp = maxi(0, hp - final_dmg)
	_flash_hit()
	_update_label()

	if is_crit:
		AudioManager.play_sfx("crit")
		FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.2 * model_scale, 0), "¡CRÍTICO! -%d" % final_dmg, Color(1.0, 0.88, 0.18), 52)
	else:
		FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.0 * model_scale, 0), "-%d" % final_dmg, Color(1.0, 0.38, 0.28), 40)

	if hp <= 0:
		_die()
	else:
		_play("Hit", true)

func _flash_hit() -> void:
	for sm in shader_mats:
		if is_instance_valid(sm):
			sm.set_shader_parameter("hit_flash", 1.0)
			var tw := create_tween()
			tw.tween_method(func(v): if is_instance_valid(sm): sm.set_shader_parameter("hit_flash", v), 1.0, 0.0, 0.18)

func _cast_telegraphed_slam() -> void:
	_play("Cast", true)
	AudioManager.play_sfx("boss")
	var target_p := global_position + Vector3(randf_range(-4.5, 2.0), 0.15, randf_range(-3.5, 3.5))
	var radius := 3.6
	var root := Node3D.new()
	get_tree().current_scene.add_child(root)
	root.global_position = target_p

	var ring_m := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = radius - 0.16
	tor.outer_radius = radius
	ring_m.mesh = tor
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.18, 0.14)
	ring_m.material_override = rmat
	root.add_child(ring_m)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.05
	disc.mesh = cyl
	disc.scale = Vector3(0.08, 1.0, 0.08)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(1.0, 0.12, 0.12, 0.45)
	disc.material_override = dmat
	root.add_child(disc)

	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(disc, "scale", Vector3.ONE, 1.35)
	tw.tween_property(dmat, "albedo_color:a", 0.80, 1.35)
	tw.chain().tween_callback(func():
		if is_instance_valid(root):
			root.queue_free()
		if alive:
			AudioManager.play_sfx("crit")
			var cam := get_tree().get_first_node_in_group("iso_camera")
			if cam != null and cam.has_method("trigger_shake"):
				cam.trigger_shake(0.26)
	)

func _summon_minions() -> void:
	_play("Cast", true)
	AudioManager.play_sfx("boss")
	GameState.push_toast("¡FASE 2! %s invoca refuerzos de la horda." % display_name, Color(1.0, 0.45, 0.92))
	for off in [Vector3(0, 0.4, -2.8), Vector3(0, 0.4, 2.8)]:
		var m := WaveEnemy.new()
		m.setup_minion("esqueleto", GameState.wave)
		get_parent().add_child(m)
		m.global_position = global_position + off

func _die() -> void:
	alive = false
	velocity = Vector3.ZERO
	_play("Die", true)
	GameState.add_coins(reward_coins)
	GameState.add_xp(55 if is_boss else 10)
	GameState.stats["goblins"] = int(GameState.stats["goblins"]) + 1
	FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.5, 0), "+%d Monedas" % reward_coins, Color(1.0, 0.88, 0.25), 46)

	if is_boss:
		GameState.set_active_boss(null)
		GameState.add_gems(reward_gems)
		if reward_relic != "":
			GameState.add_relic(reward_relic)
		GameState.wave += 1
		GameState.state_changed.emit()
		AudioManager.play_sfx("fanfare")
		GameState.push_toast("¡JEFE DERROTADO! +%d Monedas, +%d Gemas y Reliquia: %s" % [reward_coins, reward_gems, reward_relic], Color(1.0, 0.86, 0.22))
		_spawn_victory_explosion()
	else:
		AudioManager.play_sfx("coin")

	get_tree().create_timer(1.2).timeout.connect(queue_free)

func _spawn_victory_explosion() -> void:
	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.amount = 42
	gp.lifetime = 1.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 3.5
	pm.initial_velocity_max = 7.5
	pm.gravity = Vector3(0, -8.0, 0)
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(1.0, 0.86, 0.22)
	sm.material = dm
	gp.draw_pass_1 = sm
	get_tree().current_scene.add_child(gp)
	gp.global_position = global_position + Vector3(0, 1.5, 0)
	gp.emitting = true
	get_tree().create_timer(1.8).timeout.connect(gp.queue_free)

func _apply_boss_shader(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for s in range(node.mesh.get_surface_count()):
			var sm := ShaderMaterial.new()
			sm.shader = BOSS_SHADER
			var orig: Material = node.mesh.surface_get_material(s)
			if orig is StandardMaterial3D and orig.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", orig.albedo_texture)
				sm.set_shader_parameter("use_albedo_tex", true)
			sm.set_shader_parameter("aura_color", aura_color)
			sm.set_shader_parameter("aura_intensity", 1.7)
			node.set_surface_override_material(s, sm)
			shader_mats.append(sm)
	for c in node.get_children():
		_apply_boss_shader(c)

func _update_label() -> void:
	if name_lbl == null:
		return
	var arm_txt := " [🛡%d]" % armor if armor > 0 else ""
	name_lbl.text = "%s%s\n%d / %d HP" % [display_name, arm_txt, hp, max_hp]
	name_lbl.modulate = Color(1.0, 0.78, 0.25) if is_boss else Color(1.0, 0.45, 0.40)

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

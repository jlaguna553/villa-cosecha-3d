class_name FarmPlot
extends StaticBody3D

const CROP_SHADER := preload("res://shaders/crop_glow.gdshader")

var grid_coord: Vector2i = Vector2i.ZERO
var crop_id: String = ""
var growth_progress: float = 0.0
var is_watered: bool = false
var is_fertilized: bool = false
var current_stage: int = -1 # -1 empty, 0 sprout, 1 growing, 2 ready

var soil_mesh: MeshInstance3D
var soil_mat: StandardMaterial3D
var crop_node: Node3D
var ready_particles: GPUParticles3D
var status_lbl: Label3D

func _ready() -> void:
	add_to_group("farm_plots")
	collision_layer = 4
	collision_mask = 0

	soil_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.25, 0.16, 2.25)
	soil_mesh.mesh = bm
	soil_mat = StandardMaterial3D.new()
	soil_mat.albedo_color = Color(0.34, 0.24, 0.14)
	soil_mat.roughness = 0.94
	soil_mesh.material_override = soil_mat
	soil_mesh.position = Vector3(0, 0.08, 0)
	add_child(soil_mesh)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.3, 0.35, 2.3)
	col.shape = bs
	col.position = Vector3(0, 0.16, 0)
	add_child(col)

	status_lbl = Label3D.new()
	status_lbl.position = Vector3(0, 1.45, 0)
	status_lbl.font_size = 26
	status_lbl.outline_size = 6
	status_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_lbl.visible = false
	add_child(status_lbl)

func _process(delta: float) -> void:
	if crop_id == "" or growth_progress >= 1.0:
		return
	var cdata := FarmData.get_plant(crop_id)
	if cdata.is_empty():
		return
	# Scale real-time seconds so fast crops take ~6-15s and late-game crops stay engaging
	var raw_time := float(cdata.get("time", 20.0))
	var effective_time := clampf(raw_time * GameState.time_scale_crops, 5.0, 90.0)
	var speed_mult := 1.0 + float(GameState.talents["agronomo"]) * 0.15
	if is_watered:
		speed_mult *= 2.0
	if is_fertilized:
		speed_mult *= 1.75
	# Season bonus/penalty from original Villa Cosecha
	var seas: Array = cdata.get("sea", [])
	if not seas.is_empty():
		speed_mult *= (1.25 if seas.has(GameState.get_season_id()) else 0.72)
	if crop_id == "calabaza" and GameState.is_night:
		speed_mult *= 2.0

	growth_progress = minf(1.0, growth_progress + (delta * speed_mult) / effective_time)
	var new_stage := 2 if growth_progress >= 1.0 else (1 if growth_progress >= 0.45 else 0)
	if new_stage != current_stage:
		current_stage = new_stage
		_rebuild_crop_visual()

func interact_with_tool(tool_name: String, selected_crop: String) -> void:
	if crop_id != "" and growth_progress >= 1.0:
		harvest()
		return
	if tool_name == "water":
		water()
		return
	if tool_name == "fertilize":
		fertilize()
		return
	if crop_id == "":
		plant(selected_crop)
	elif not is_watered:
		water()

func plant(cid: String) -> bool:
	if crop_id != "":
		return false
	var cdata := FarmData.get_plant(cid)
	if cdata.is_empty():
		return false
	var req_lvl := int(cdata.get("lvl", 1))
	if GameState.level < req_lvl:
		GameState.push_toast("%s requiere Nivel %d." % [str(cdata.get("name", cid)), req_lvl], Color(1.0, 0.65, 0.35))
		return false
	var cost := int(cdata.get("cost", 4))
	if cost > 0 and not GameState.spend_coins(cost):
		return false
	crop_id = cid
	growth_progress = 0.0
	current_stage = 0
	is_watered = false
	is_fertilized = false
	soil_mat.albedo_color = Color(0.34, 0.24, 0.14)
	_rebuild_crop_visual()
	_spawn_burst(Color(0.55, 0.85, 0.35))
	AudioManager.play_sfx("plant")
	return true

func water() -> void:
	if is_watered:
		return
	is_watered = true
	soil_mat.albedo_color = Color(0.18, 0.12, 0.07)
	soil_mat.roughness = 0.55
	_spawn_burst(Color(0.32, 0.78, 1.0))
	AudioManager.play_sfx("water")
	FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 0.8, 0), "Regado (x2)", Color(0.45, 0.88, 1.0), 28)

func fertilize() -> void:
	if is_fertilized:
		return
	if GameState.fertilizer_stock <= 0:
		if not GameState.spend_coins(12):
			return
	else:
		GameState.fertilizer_stock -= 1
	is_fertilized = true
	_spawn_burst(Color(0.52, 1.0, 0.42))
	AudioManager.play_sfx("plant")
	FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 0.9, 0), "Fertilizado!", Color(0.55, 1.0, 0.45), 28)
	GameState.state_changed.emit()

func harvest() -> void:
	if crop_id == "" or growth_progress < 1.0:
		return
	var cdata := FarmData.get_plant(crop_id)
	var qty := int(cdata.get("yield", 2))
	if is_fertilized:
		qty += 1
	var mutated_id := ""
	# Check Girasol neighbor synergy (+1) AND Hybrid Mutation discovery (12 real MUTS!)
	for p in get_tree().get_nodes_in_group("farm_plots"):
		if p is FarmPlot and p != self and p.crop_id != "":
			if (p.grid_coord - grid_coord).length() <= 1.5:
				if p.crop_id == "girasol":
					qty += 1
				var mut := FarmData.check_mutation_pair(crop_id, p.crop_id)
				if mut != "" and randf() < 0.38:
					mutated_id = mut

	if not GameState.add_item(crop_id, qty):
		return
	if mutated_id != "":
		GameState.register_mutation(mutated_id)
		GameState.add_item(mutated_id, 1)
		FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 1.8, 0), "🧬 MUTACIÓN: %s!" % FarmData.get_item_name(mutated_id), Color(0.95, 0.55, 1.0), 38)

	GameState.stats["harvest"] = int(GameState.stats["harvest"]) + qty
	GameState.add_xp(int(cdata.get("xp", 2)))
	FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 1.2, 0), "+%d %s" % [qty, str(cdata.get("name", crop_id))], Color(1.0, 0.88, 0.28), 36)
	_spawn_burst(Color(1.0, 0.86, 0.28))
	AudioManager.play_sfx("harvest")

	crop_id = ""
	growth_progress = 0.0
	current_stage = -1
	is_watered = false
	is_fertilized = false
	soil_mat.albedo_color = Color(0.34, 0.24, 0.14)
	soil_mat.roughness = 0.94
	_clear_crop_visual()

func _clear_crop_visual() -> void:
	if crop_node != null:
		crop_node.queue_free()
		crop_node = null
	if ready_particles != null:
		ready_particles.queue_free()
		ready_particles = null
	status_lbl.visible = false

func _rebuild_crop_visual() -> void:
	_clear_crop_visual()
	var cdata := FarmData.get_plant(crop_id)
	if cdata.is_empty():
		return
	var key := "sprout" if current_stage == 0 else ("growing" if current_stage == 1 else "mature")
	var packed := AssetRegistry.get_scene(AssetRegistry.CROPS[key])
	if packed == null:
		return
	crop_node = Node3D.new()
	crop_node.position = Vector3(0, 0.16, 0)
	add_child(crop_node)

	var sc := 0.85 if current_stage == 0 else (1.35 if current_stage == 1 else 1.85)
	var col := FarmData.get_crop_color(crop_id)
	var glow := 1.45 if current_stage == 2 else 0.0
	for off in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
		var inst := packed.instantiate() as Node3D
		inst.position = off
		inst.scale = Vector3.ONE * sc
		inst.rotation.y = randf_range(0, TAU)
		crop_node.add_child(inst)
		_apply_crop_shader(inst, col if current_stage >= 1 else Color(0.32, 0.65, 0.22), glow)

	if current_stage == 2:
		status_lbl.text = "★ %s ★" % str(cdata.get("name", crop_id)).to_upper()
		status_lbl.modulate = Color(1.0, 0.88, 0.28)
		status_lbl.visible = true
		ready_particles = GPUParticles3D.new()
		ready_particles.position = Vector3(0, 0.6, 0)
		ready_particles.amount = 10
		ready_particles.lifetime = 1.2
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.8, 0.2, 0.8)
		pm.direction = Vector3(0, 1, 0)
		pm.initial_velocity_min = 0.4
		pm.initial_velocity_max = 0.9
		pm.gravity = Vector3.ZERO
		ready_particles.process_material = pm
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color(1.0, 0.90, 0.32)
		sm.material = dm
		ready_particles.draw_pass_1 = sm
		add_child(ready_particles)

func _apply_crop_shader(node: Node, tint: Color, glow: float) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var sm := ShaderMaterial.new()
		sm.shader = CROP_SHADER
		sm.set_shader_parameter("tint_color", tint)
		sm.set_shader_parameter("glow_strength", glow)
		for s in range(node.mesh.get_surface_count()):
			node.set_surface_override_material(s, sm)
	for c in node.get_children():
		_apply_crop_shader(c, tint, glow)

func _spawn_burst(col: Color) -> void:
	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.amount = 12
	gp.lifetime = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 1.8
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3(0, -6.5, 0)
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = col
	sm.material = dm
	gp.draw_pass_1 = sm
	add_child(gp)
	gp.position = Vector3(0, 0.35, 0)
	gp.emitting = true
	get_tree().create_timer(0.8).timeout.connect(gp.queue_free)

extends Node3D

const TERRAIN_SHADER := preload("res://shaders/farm_terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")

var iso_cam: IsoCamera
var hud: FarmHud
var torch_lights: Array[OmniLight3D] = []
var grass_mm: MultiMeshInstance3D
var day_mode: int = 0 # 0=Day, 1=Sunset, 2=Night

func _ready() -> void:
	_build_valley_ground()
	_build_village_landmarks()
	_build_farm_plots()
	_build_multimesh_forest_and_fences()
	_spawn_starter_troops()

	iso_cam = IsoCamera.new()
	iso_cam.add_to_group("iso_camera")
	add_child(iso_cam)
	iso_cam.world_clicked.connect(_on_world_clicked)

	hud = FarmHud.new()
	add_child(hud)
	hud.setup(self)

	GameState.quality_changed.connect(_apply_quality)
	_apply_day_mode()

func _build_valley_ground() -> void:
	# Textured valley ground plane + Jolt StaticBody3D
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 96)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = TERRAIN_SHADER
	mi.material_override = sm
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(96, 0.4, 96)
	col.shape = bs
	col.position = Vector3(0, -0.2, 0)
	sb.add_child(col)
	add_child(sb)

	# Animated Valley Stream on the East side (x = 18)
	var water := MeshInstance3D.new()
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(7.5, 96)
	wpm.subdivide_width = 8
	wpm.subdivide_depth = 32
	water.mesh = wpm
	var wsm := ShaderMaterial.new()
	wsm.shader = WATER_SHADER
	water.material_override = wsm
	water.position = Vector3(18.0, 0.04, 0.0)
	add_child(water)

	# Wooden Bridge crossing the stream where enemy waves march in!
	_spawn_prop(AssetRegistry.ENV["bridge"], Vector3(18.0, 0.12, 0.0), Vector3.ONE * 3.8, PI * 0.5)

func _build_village_landmarks() -> void:
	# Real CC0 KayKit Medieval Farm Buildings surrounding the 4x4 Farm Grid!
	_spawn_prop(AssetRegistry.BUILDINGS["casa"],      Vector3(-12.5, 0, -10.0), Vector3.ONE * 3.6, 0.4)
	_spawn_prop(AssetRegistry.BUILDINGS["granero"],   Vector3(-3.0,  0, -11.5), Vector3.ONE * 3.6, 0.0)
	_spawn_prop(AssetRegistry.BUILDINGS["mercado"],   Vector3( 6.5,  0, -10.5), Vector3.ONE * 3.5, -0.4)
	_spawn_prop(AssetRegistry.BUILDINGS["molino"],    Vector3(-13.5, 0,   2.0), Vector3.ONE * 3.8, 1.2)
	_spawn_prop(AssetRegistry.BUILDINGS["panaderia"], Vector3(-12.0, 0,  11.0), Vector3.ONE * 3.5, 2.2)

	# Village Torches (automatically ignite brightly at Sunset/Night!)
	for tp in [Vector3(-9.5, 0, -6.5), Vector3(8.5, 0, -6.5), Vector3(13.0, 0, -2.8), Vector3(13.0, 0, 2.8), Vector3(-9.5, 0, 7.5)]:
		_spawn_prop(AssetRegistry.ENV["torch"], tp, Vector3.ONE * 1.05)
		var l := OmniLight3D.new()
		l.position = tp + Vector3(0, 1.7, 0)
		l.light_color = Color(1.0, 0.66, 0.26)
		l.light_energy = 0.0
		l.omni_range = 8.5
		add_child(l)
		torch_lights.append(l)

	# Starter Defense Tower guarding the bridge
	var tower := DefenseBuilding.new()
	tower.building_id = "torre_calabaza"
	tower.position = Vector3(10.5, 0, -4.5)
	add_child(tower)

func _build_farm_plots() -> void:
	# 4x4 Interactive 3D Farm Plots in the heart of Villa Cosecha
	for gx in range(4):
		for gz in range(4):
			var plot := FarmPlot.new()
			plot.grid_coord = Vector2i(gx, gz)
			plot.position = Vector3(-4.5 + gx * 2.75, 0.0, -4.2 + gz * 2.75)
			add_child(plot)
			# Pre-plant 4 starter wheat plots so the valley looks immediately alive!
			if gx == 0 and gz < 4:
				plot.crop_id = "trigo"
				plot.growth_progress = 0.65 if gz < 2 else 1.0
				plot.current_stage = 1 if gz < 2 else 2
				plot._rebuild_crop_visual()

func _build_multimesh_forest_and_fences() -> void:
	# MultiMeshInstance3D Trees (2 KayKit variants) + Rocks + Wooden Fences
	var tree_a := _extract_mesh(AssetRegistry.ENV["tree_a"])
	var tree_b := _extract_mesh(AssetRegistry.ENV["tree_b"])
	var rock_m := _extract_mesh(AssetRegistry.ENV["rock_a"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	for v in range(2):
		var tm := tree_a if v == 0 else tree_b
		if tm == null:
			continue
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tm
		mm.instance_count = 34
		for i in range(34):
			var ang := rng.randf_range(0, TAU)
			var dist := rng.randf_range(19.5, 38.0)
			var tx := cos(ang) * dist
			var tz := sin(ang) * dist
			if absf(tx - 18.0) < 5.0 or (absf(tz) < 3.8 and tx > 10.0):
				tz += 9.0
			var sc := rng.randf_range(2.6, 4.0)
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(tx, 0, tz)))
		mmi.multimesh = mm
		add_child(mmi)

	if rock_m != null:
		var rmmi := MultiMeshInstance3D.new()
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = rock_m
		rmm.instance_count = 20
		for i in range(20):
			var ang := rng.randf_range(0, TAU)
			var dist := rng.randf_range(16.0, 34.0)
			var sc := rng.randf_range(1.6, 2.8)
			rmm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(cos(ang) * dist, 0, sin(ang) * dist)))
		rmmi.multimesh = rmm
		add_child(rmmi)

	# Stylized Wooden Fence Perimeter around the farm fields via MultiMeshInstance3D
	var fence_m := _extract_mesh(AssetRegistry.ENV["fence_wood"])
	if fence_m != null:
		var fmmi := MultiMeshInstance3D.new()
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.mesh = fence_m
		var pts: Array[Transform3D] = []
		for i in range(7):
			pts.append(Transform3D(Basis().scaled(Vector3.ONE * 1.9), Vector3(-7.0 + i * 2.4, 0, 7.6)))
			pts.append(Transform3D(Basis().scaled(Vector3.ONE * 1.9), Vector3(-7.0 + i * 2.4, 0, -7.2)))
		fmm.instance_count = pts.size()
		for i in range(pts.size()):
			fmm.set_instance_transform(i, pts[i])
		fmmi.multimesh = fmm
		add_child(fmmi)

func _spawn_starter_troops() -> void:
	spawn_troop("caballero", Vector3(8.5, 0.2, 2.5), true)
	spawn_troop("arquero", Vector3(8.5, 0.2, -1.5), true)

func spawn_troop(troop_id: String, pos: Vector3, free_unit: bool = false) -> void:
	var tdata: Dictionary = FarmData.TROOPS.get(troop_id, {})
	if tdata.is_empty():
		return
	if not free_unit and not GameState.spend_coins(int(tdata["cost"])):
		return
	var u := UnitTroop.new()
	u.troop_id = troop_id
	u.position = pos
	add_child(u)
	if not free_unit:
		AudioManager.play_sfx("build")
		GameState.push_toast("¡%s reclutado para defender Villa Cosecha!" % tdata["name"], Color(0.55, 0.92, 1.0))

func spawn_wave(with_boss: bool = false) -> void:
	AudioManager.play_sfx("boss" if with_boss else "hit")
	var count := 3 + mini(5, GameState.wave)
	for i in range(count):
		var e := WaveEnemy.new()
		e.setup_minion("esqueleto" if i % 2 == 0 else "goblin", GameState.wave)
		e.position = Vector3(23.0 + i * 1.8, 0.3, randf_range(-2.6, 2.6))
		add_child(e)
	if with_boss:
		var bdata: Dictionary = FarmData.BOSSES[(GameState.wave - 1) % FarmData.BOSSES.size()]
		var boss := WaveEnemy.new()
		boss.setup_boss(bdata, GameState.wave)
		boss.position = Vector3(25.5, 0.4, 0.0)
		add_child(boss)
		iso_cam.focus_dramatic(boss.position)
		GameState.push_toast("¡ALERTA DE JEFE! %s emerge cruzando el puente!" % bdata["name"], Color(1.0, 0.38, 0.28))
	else:
		GameState.push_toast("¡Oleada %d en camino por el puente del Este!" % GameState.wave, Color(1.0, 0.78, 0.35))

func cycle_day_night() -> void:
	day_mode = (day_mode + 1) % 3
	GameState.is_night = (day_mode == 2)
	_apply_day_mode()

func _apply_day_mode() -> void:
	var sun := $SunLight as DirectionalLight3D
	var env := ($WorldEnvironment as WorldEnvironment).environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	match day_mode:
		0: # Calibrated Warm Day (ACES, no overexposure)
			sun.light_color = Color(1.0, 0.945, 0.839)
			sun.light_energy = 1.10
			env.ambient_light_color = Color(0.58, 0.68, 0.84)
			env.ambient_light_energy = 0.40
			sky.sky_top_color = Color(0.16, 0.38, 0.72)
			sky.sky_horizon_color = Color(0.54, 0.66, 0.80)
		1: # Golden Sunset
			sun.light_color = Color(1.0, 0.56, 0.26)
			sun.light_energy = 0.92
			env.ambient_light_color = Color(0.75, 0.52, 0.42)
			env.ambient_light_energy = 0.34
			sky.sky_top_color = Color(0.24, 0.20, 0.42)
			sky.sky_horizon_color = Color(0.92, 0.50, 0.28)
		2: # Deep Blue Night (Torches & Calabaza x2!)
			sun.light_color = Color(0.36, 0.52, 0.86)
			sun.light_energy = 0.42
			env.ambient_light_color = Color(0.24, 0.34, 0.58)
			env.ambient_light_energy = 0.30
			sky.sky_top_color = Color(0.04, 0.08, 0.18)
			sky.sky_horizon_color = Color(0.10, 0.16, 0.30)
	for tl in torch_lights:
		tl.light_energy = 1.65 if day_mode >= 1 else 0.0

func _apply_quality(q: String) -> void:
	var sun := $SunLight as DirectionalLight3D
	sun.shadow_enabled = (q != "low")
	sun.directional_shadow_max_distance = 75.0 if q == "high" else 42.0

func _on_world_clicked(hit_pos: Vector3, collider: Object) -> void:
	# 1. Click directly on Enemy / Boss -> Heroic click strike!
	if collider is WaveEnemy and collider.is_alive():
		collider.take_damage(24 + GameState.level * 5, false)
		iso_cam.trigger_shake(0.08)
		return
	# 2. Click on Farm Plot -> Plant / Water / Harvest
	if collider is FarmPlot:
		collider.interact_with_tool(GameState.active_tool, GameState.selected_crop)
		return
	# 3. Build Mode on open ground
	if GameState.active_tool == "build":
		var bdata: Dictionary = FarmData.BUILDINGS.get(GameState.selected_building, {})
		if not bdata.is_empty() and GameState.spend_coins(int(bdata["cost"])):
			var b := DefenseBuilding.new()
			b.building_id = GameState.selected_building
			b.position = Vector3(hit_pos.x, 0.0, hit_pos.z)
			add_child(b)
			AudioManager.play_sfx("build")
			GameState.push_toast("¡Construido: %s!" % bdata["name"], Color(0.55, 1.0, 0.65))

func _spawn_prop(path: String, pos: Vector3, sc: Vector3, rot_y: float = 0.0) -> void:
	var p := AssetRegistry.get_scene(path)
	if p == null:
		return
	var inst := p.instantiate() as Node3D
	inst.position = pos
	inst.scale = sc
	inst.rotation.y = rot_y
	add_child(inst)

func _extract_mesh(path: String) -> Mesh:
	var p := AssetRegistry.get_scene(path)
	if p == null:
		return null
	var inst := p.instantiate()
	var m := _find_mesh(inst)
	inst.free()
	return m

func _find_mesh(n: Node) -> Mesh:
	if n is MeshInstance3D and n.mesh != null:
		return n.mesh
	for c in n.get_children():
		var m := _find_mesh(c)
		if m != null:
			return m
	return null

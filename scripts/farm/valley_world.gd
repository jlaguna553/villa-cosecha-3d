extends Node3D

const TERRAIN_SHADER := preload("res://shaders/farm_terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")

var iso_cam: IsoCamera
var torch_lights: Array[OmniLight3D] = []
var day_mode: int = 0 # 0=Day, 1=Sunset, 2=Night

func _ready() -> void:
	_build_valley_ground()
	_build_initial_village()
	_build_initial_plots()
	_build_multimesh_forest()
	_spawn_starter_troops()
	_spawn_live_villagers()

	iso_cam = IsoCamera.new()
	iso_cam.add_to_group("iso_camera")
	add_child(iso_cam)
	iso_cam.world_clicked.connect(_on_world_clicked)

	GameState.quality_changed.connect(_apply_quality)
	_apply_day_mode()
	Bridge.register_world(self)

func _build_valley_ground() -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(110, 110)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = TERRAIN_SHADER
	mi.material_override = sm
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(110, 0.4, 110)
	col.shape = bs
	col.position = Vector3(0, -0.2, 0)
	sb.add_child(col)
	add_child(sb)

	# Animated Valley Stream on East edge (x = 18)
	var water := MeshInstance3D.new()
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(7.5, 110)
	wpm.subdivide_width = 8
	wpm.subdivide_depth = 32
	water.mesh = wpm
	var wsm := ShaderMaterial.new()
	wsm.shader = WATER_SHADER
	water.material_override = wsm
	water.position = Vector3(18.0, 0.04, 0.0)
	add_child(water)

	_spawn_prop(AssetRegistry.ENV["bridge"], Vector3(18.0, 0.12, 0.0), Vector3.ONE * 3.8, PI * 0.5)

func _build_initial_village() -> void:
	# Authentic interactive Villa Cosecha 3D landmarks (clicking any opens its real screen!)
	_place_building("casa",         Vector3(-12.5, 0, -10.0))
	_place_building("granero",      Vector3(-4.0,  0, -11.5))
	_place_building("mercado",      Vector3( 4.5,  0, -11.0))
	_place_building("tablon",       Vector3(10.5,  0, -10.0))
	_place_building("molinoharina", Vector3(-13.5, 0,  -1.0))
	_place_building("panaderia",    Vector3(-13.0, 0,   8.0))
	_place_building("gallinero",    Vector3(-4.5,  0,  11.0))
	_place_building("manzano",      Vector3( 3.0,  0,  11.0))
	_place_building("estanque",     Vector3(11.0,  0,  10.0))
	_place_building("herreria",     Vector3(-11.5, 0,  15.5))
	_place_building("canon",        Vector3(10.5,  0,  -4.2))
	_place_building("faro",         Vector3(10.5,  0,   4.2))

	for tp in [Vector3(-9.5, 0, -6.5), Vector3(8.5, 0, -6.5), Vector3(13.0, 0, -2.8), Vector3(13.0, 0, 2.8), Vector3(-9.5, 0, 7.5)]:
		_spawn_prop(AssetRegistry.ENV["torch"], tp, Vector3.ONE * 1.05)
		var l := OmniLight3D.new()
		l.position = tp + Vector3(0, 1.7, 0)
		l.light_color = Color(1.0, 0.66, 0.26)
		l.light_energy = 0.0
		l.omni_range = 8.5
		add_child(l)
		torch_lights.append(l)

func _place_building(btype: String, pos: Vector3) -> PlacedBuilding:
	var b := PlacedBuilding.new()
	b.building_type = btype
	b.position = pos
	add_child(b)
	return b

func _build_initial_plots() -> void:
	for gx in range(4):
		for gz in range(4):
			var plot := FarmPlot.new()
			plot.grid_coord = Vector2i(gx, gz)
			plot.position = Vector3(-4.5 + gx * 2.75, 0.0, -4.2 + gz * 2.75)
			add_child(plot)
			if gx == 0:
				plot.crop_id = "trigo"
				plot.growth_progress = 1.0 if gz < 2 else 0.55
				plot.current_stage = 2 if gz < 2 else 1
				plot._rebuild_crop_visual()
			elif gx == 1 and gz < 2:
				plot.crop_id = "zanahoria"
				plot.growth_progress = 1.0
				plot.current_stage = 2
				plot._rebuild_crop_visual()

func _build_multimesh_forest() -> void:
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
		mm.instance_count = 36
		for i in range(36):
			var ang := rng.randf_range(0, TAU)
			var dist := rng.randf_range(21.5, 42.0)
			var tx := cos(ang) * dist
			var tz := sin(ang) * dist
			if absf(tx - 18.0) < 5.0 or (absf(tz) < 3.8 and tx > 10.0):
				tz += 9.5
			var sc := rng.randf_range(2.6, 4.0)
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(tx, 0, tz)))
		mmi.multimesh = mm
		add_child(mmi)

	if rock_m != null:
		var rmmi := MultiMeshInstance3D.new()
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = rock_m
		rmm.instance_count = 18
		for i in range(18):
			var ang := rng.randf_range(0, TAU)
			var dist := rng.randf_range(19.0, 36.0)
			var sc := rng.randf_range(1.6, 2.8)
			rmm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(cos(ang) * dist, 0, sin(ang) * dist)))
		rmmi.multimesh = rmm
		add_child(rmmi)

func _spawn_starter_troops() -> void:
	spawn_troop("campesino", Vector3(7.5, 0.2, 2.0), true)
	spawn_troop("arquera", Vector3(7.5, 0.2, -1.8), true)

func _spawn_live_villagers() -> void:
	# Living animated family/villager NPCs (Emma, María, Lupita, Dante) walking & idling!
	var specs := [
		["Emma",   "arquero",   Vector3(-7.5, 0.2, -7.2)],
		["María",  "mago",      Vector3(-1.0, 0.2, -8.5)],
		["Dante",  "caballero", Vector3( 5.0, 0.2, -7.8)]
	]
	for sp in specs:
		var packed := AssetRegistry.get_scene(AssetRegistry.UNITS[sp[1]])
		if packed == null: continue
		var npc := Node3D.new()
		npc.position = sp[2]
		add_child(npc)
		var m := packed.instantiate() as Node3D
		npc.add_child(m)
		var ap := _find_ap_rec(m)
		if ap != null:
			var rn := AssetRegistry.resolve_anim(ap, "Idle")
			if rn != "" and ap.has_animation(rn):
				var anim := ap.get_animation(rn)
				anim.loop_mode = Animation.LOOP_LINEAR
				ap.speed_scale = randf_range(0.86, 1.16)
				ap.play(rn)
				ap.seek(randf_range(0.0, maxf(0.1, anim.length)), true)
		var lbl := Label3D.new()
		lbl.text = str(sp[0])
		lbl.position = Vector3(0, 2.35, 0)
		lbl.font_size = 28
		lbl.outline_size = 6
		lbl.modulate = Color(1.0, 0.94, 0.65)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		npc.add_child(lbl)

func _find_ap_rec(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var f := _find_ap_rec(c)
		if f != null: return f
	return null

func spawn_troop(troop_id: String, pos: Vector3, free_unit: bool = false) -> void:
	var tdata: Dictionary = FarmData.TROOPS.get(troop_id, {})
	if tdata.is_empty():
		return
	var cost := int(tdata.get("cost", 80))
	if not free_unit and not GameState.spend_coins(cost):
		return
	var u := UnitTroop.new()
	u.troop_id = troop_id
	u.position = pos
	add_child(u)
	if not free_unit:
		AudioManager.play_sfx("build")
		GameState.push_toast("¡Tropa reclutada: %s!" % str(tdata.get("name", troop_id)), Color(0.55, 0.92, 1.0))

func spawn_wave(boss_idx: int = -1) -> void:
	AudioManager.play_sfx("boss" if boss_idx >= 0 else "hit")
	var count := 3 + mini(5, GameState.wave)
	for i in range(count):
		var e := WaveEnemy.new()
		e.setup_minion("esqueleto" if i % 2 == 0 else "goblin", GameState.wave)
		e.position = Vector3(23.0 + i * 1.8, 0.3, randf_range(-2.6, 2.6))
		add_child(e)
	if boss_idx >= 0:
		var bdata: Dictionary = FarmData.BOSSES[boss_idx % FarmData.BOSSES.size()]
		var boss := WaveEnemy.new()
		boss.setup_boss(bdata, GameState.wave)
		boss.position = Vector3(25.5, 0.4, 0.0)
		add_child(boss)
		iso_cam.focus_dramatic(boss.position)
		GameState.push_toast("¡ALERTA DE JEFE! %s cruza el puente hacia Villa Cosecha." % bdata["name"], Color(1.0, 0.38, 0.28))
	else:
		GameState.push_toast("¡Oleada %d en camino por el puente del Este!" % GameState.wave, Color(1.0, 0.78, 0.35))

func cast_ice_freeze() -> void:
	if not GameState.spend_coins(45):
		return
	AudioManager.play_sfx("water")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is WaveEnemy and e.is_alive():
			e.apply_freeze(5.0)
	GameState.push_toast("❄ ¡Hielo Congelante! Todos los enemigos y el Boss congelados 5s.", Color(0.45, 0.92, 1.0))

func cast_rocket_barrage() -> void:
	if not GameState.spend_coins(60):
		return
	AudioManager.play_sfx("crit")
	iso_cam.trigger_shake(0.30)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is WaveEnemy and e.is_alive():
			e.take_damage(95 + GameState.level * 12, true)
	GameState.push_toast("🚀 ¡Lluvia de Cohetes! Daño masivo perfora-armadura a toda la horda.", Color(1.0, 0.55, 0.22))

func cycle_day_night() -> void:
	day_mode = (day_mode + 1) % 3
	GameState.is_night = (day_mode == 2)
	_apply_day_mode()

func _apply_day_mode() -> void:
	var sun := $SunLight as DirectionalLight3D
	var env := ($WorldEnvironment as WorldEnvironment).environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	match day_mode:
		0:
			sun.light_color = Color(1.0, 0.945, 0.839)
			sun.light_energy = 1.10
			env.ambient_light_color = Color(0.58, 0.68, 0.84)
			env.ambient_light_energy = 0.40
			sky.sky_top_color = Color(0.16, 0.38, 0.72)
			sky.sky_horizon_color = Color(0.54, 0.66, 0.80)
		1:
			sun.light_color = Color(1.0, 0.56, 0.26)
			sun.light_energy = 0.92
			env.ambient_light_color = Color(0.75, 0.52, 0.42)
			env.ambient_light_energy = 0.34
			sky.sky_top_color = Color(0.24, 0.20, 0.42)
			sky.sky_horizon_color = Color(0.92, 0.50, 0.28)
		2:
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
	# 1. Click Enemy / Boss -> Heroic strike using forged Weapon + Talents + Furia!
	if collider is WaveEnemy and collider.is_alive():
		collider.take_damage(GameState.get_click_damage(), false)
		iso_cam.trigger_shake(0.08)
		return
	# 2. Click Farm Plot -> Plant / Water / Fertilize / Harvest + notify Web UI
	if collider is FarmPlot:
		collider.interact_with_tool(GameState.active_tool, GameState.selected_crop)
		Bridge.notify_plot_clicked(collider)
		return
	# 3. Click ANY 3D Placed Building -> Collect if ready OR open its Web UI sheet!
	if collider is PlacedBuilding:
		if collider.is_ready:
			collider.collect_output()
		else:
			Bridge.notify_building_clicked(collider)
		return
	# 4. Plow a new 3D Farm Plot anywhere on owned valley land!
	if GameState.active_tool == "plow":
		var max_bound := 13.5 + float(GameState.land_expansions) * 3.5
		if absf(hit_pos.x) > max_bound or absf(hit_pos.z) > max_bound:
			GameState.push_toast("Terreno bloqueado. Expande tu valle en el menú Construir.", Color(1.0, 0.58, 0.35))
			return
		if GameState.spend_coins(15):
			var gx := int(round(hit_pos.x / 2.75))
			var gz := int(round(hit_pos.z / 2.75))
			var plot := FarmPlot.new()
			plot.grid_coord = Vector2i(gx, gz)
			plot.position = Vector3(gx * 2.75, 0.0, gz * 2.75)
			add_child(plot)
			AudioManager.play_sfx("plant")
			GameState.push_toast("¡Nueva parcela arada!", Color(0.55, 1.0, 0.65))
		return
	# 5. Build ANY of the 100+ Villa Cosecha buildings on the 3D terrain!
	if GameState.active_tool == "build":
		var binfo: Dictionary = FarmData.BUILD.get(GameState.selected_building, {})
		var cost := int(binfo.get("cost", 85))
		if GameState.spend_coins(cost):
			_place_building(GameState.selected_building, Vector3(hit_pos.x, 0.0, hit_pos.z))
			AudioManager.play_sfx("build")
			GameState.push_toast("¡Construido: %s!" % str(binfo.get("name", GameState.selected_building)), Color(0.55, 1.0, 0.65))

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

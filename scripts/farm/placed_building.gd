class_name PlacedBuilding
extends StaticBody3D

# Unified 3D Building Controller for ALL Villa Cosecha structures:
# - 4 Animal Pens (gallinero, establo, corral, chiquero)
# - 10 Fruit & Forest Trees (manzano, naranjo, limonero, mango, aguacate, peral, pinonero, castanero, nogal, abeto)
# - 14 Production Machines (jugueria, panaderia, lecheria, mermeladas, floreria, telar, molinoharina, aceria, refineria, bodega, cerveceria, tostadero, restaurante, procesadora)
# - Defenses Lv 1-6 (muro, canon, trampa, faro, caseta)
# - Utility & Landmarks (aspersor, colmena, regadera_ballena, casa, granero, mercado, tablon, estanque, mina, herreria, cuartel, caballeriza)

@export var building_type: String = "canon"
var level: int = 1
var hp: int = 240
var max_hp: int = 240

# Production / Pen / Tree state
var animals: int = 2
var is_fed: bool = false
var active_recipe_out: String = ""
var prod_timer: float = 0.0
var is_ready: bool = false
var _cd: float = 0.0

var label_3d: Label3D

func _ready() -> void:
	add_to_group("buildings")
	collision_layer = 4
	collision_mask = 0

	if FarmData.PENS.has(building_type):
		animals = int(FarmData.PENS[building_type].get("start", 2))
	if building_type == "muro":
		max_hp = int(FarmData.WALL_HP[clampi(level, 1, 6)])
		hp = max_hp

	_build_3d_model()
	_update_label()

func _build_3d_model() -> void:
	var model_path := _resolve_model_path()
	var packed := AssetRegistry.get_scene(model_path)
	if packed != null:
		var inst := packed.instantiate() as Node3D
		var sc := 2.8
		if FarmData.TREES.has(building_type):
			sc = 3.2
		elif building_type in ["muro", "trampa"]:
			sc = 1.8
		elif building_type in ["aspersor", "colmena", "regadera_ballena"]:
			sc = 2.0
		inst.scale = Vector3.ONE * sc
		add_child(inst)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.5, 3.0, 2.5)
	col.shape = bs
	col.position = Vector3(0, 1.5, 0)
	add_child(col)

	label_3d = Label3D.new()
	label_3d.position = Vector3(0, 3.6, 0)
	label_3d.font_size = 26
	label_3d.outline_size = 6
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label_3d)

	if building_type in ["faro", "regadera_ballena", "herreria"]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 2.8, 0)
		l.light_color = Color(0.38, 0.85, 1.0) if building_type != "herreria" else Color(1.0, 0.52, 0.18)
		l.light_energy = 1.8
		l.omni_range = 9.0
		add_child(l)

func _resolve_model_path() -> String:
	if FarmData.TREES.has(building_type):
		return AssetRegistry.ENV["tree_b" if building_type in ["pinonero", "abeto", "castanero"] else "tree_a"]
	if FarmData.PENS.has(building_type):
		return AssetRegistry.BUILDINGS["granero"]
	if FarmData.MACHINES.has(building_type):
		if building_type in ["molinoharina"]: return AssetRegistry.BUILDINGS["molino"]
		if building_type in ["panaderia", "restaurante", "cerveceria", "bodega"]: return AssetRegistry.BUILDINGS["panaderia"]
		if building_type in ["aceria", "refineria", "procesadora"]: return AssetRegistry.BUILDINGS["herreria"]
		return AssetRegistry.BUILDINGS["mercado"]
	match building_type:
		"casa": return AssetRegistry.BUILDINGS["casa"]
		"granero": return AssetRegistry.BUILDINGS["granero"]
		"mercado", "tablon": return AssetRegistry.BUILDINGS["mercado"]
		"canon": return AssetRegistry.BUILDINGS["torre_calabaza"]
		"faro": return AssetRegistry.BUILDINGS["faro_magico"]
		"muro", "trampa": return AssetRegistry.ENV["fence_stone"]
		"aspersor", "regadera_ballena", "estanque": return AssetRegistry.BUILDINGS["pozo_ballena"]
		"herreria", "mina": return AssetRegistry.BUILDINGS["herreria"]
		"cuartel", "caballeriza", "caseta": return AssetRegistry.BUILDINGS["iglesia"]
		_: return AssetRegistry.BUILDINGS["casa"]

func get_display_name() -> String:
	if FarmData.BUILD.has(building_type):
		return str(FarmData.BUILD[building_type].get("name", building_type.capitalize()))
	return building_type.capitalize()

func upgrade_level() -> bool:
	if level >= 6:
		GameState.push_toast("%s ya está al Nivel Máximo (Nv.6)." % get_display_name(), Color(0.85, 0.85, 0.9))
		return false
	var cost := 120 * level * level
	if not GameState.spend_coins(cost):
		return false
	level += 1
	if building_type == "muro":
		max_hp = int(FarmData.WALL_HP[clampi(level, 1, 6)])
		hp = max_hp
	AudioManager.play_sfx("build")
	GameState.push_toast("%s mejorado a Nivel %d!" % [get_display_name(), level], Color(0.45, 1.0, 0.65))
	_update_label()
	return true

func feed_pen() -> bool:
	if not FarmData.PENS.has(building_type):
		return false
	if is_fed or is_ready:
		return false
	var p: Dictionary = FarmData.PENS[building_type]
	var feed_item: String = str(p["feed"])
	var need := maxi(1, int(ceil(float(animals) * float(p["feedPer"]))))
	if not GameState.remove_item(feed_item, need):
		GameState.push_toast("Necesitas %d x %s para alimentar %s." % [need, FarmData.get_item_name(feed_item), get_display_name()], Color(1.0, 0.55, 0.35))
		return false
	is_fed = true
	prod_timer = clampf(float(p["time"]) * 0.05, 8.0, 24.0)
	AudioManager.play_sfx("plant")
	_update_label()
	return true

func buy_animal() -> bool:
	if not FarmData.PENS.has(building_type):
		return false
	var p: Dictionary = FarmData.PENS[building_type]
	var cap_arr: Array = p["cap"]
	var cap := int(cap_arr[clampi(level - 1, 0, cap_arr.size() - 1)])
	if animals >= cap:
		GameState.push_toast("Corral lleno (%d/%d). Mejora el corral." % [animals, cap], Color(1.0, 0.65, 0.35))
		return false
	var cost := int(round(float(p["aCost"]) * (1.0 + 0.12 * animals)))
	if not GameState.spend_coins(cost):
		return false
	animals += 1
	AudioManager.play_sfx("coin")
	_update_label()
	return true

func start_machine_recipe(recipe: Dictionary) -> bool:
	if active_recipe_out != "" or is_ready:
		GameState.push_toast("La máquina ya está trabajando o tiene producto listo.", Color(1.0, 0.75, 0.35))
		return false
	var inputs: Dictionary = recipe.get("in", {})
	for k in inputs.keys():
		if int(GameState.inv.get(k, 0)) < int(inputs[k]):
			GameState.push_toast("Falta ingrediente: %d x %s" % [int(inputs[k]), FarmData.get_item_name(str(k))], Color(1.0, 0.45, 0.35))
			return false
	for k in inputs.keys():
		GameState.remove_item(str(k), int(inputs[k]))
	active_recipe_out = str(recipe["out"])
	var ind_mult := 1.0 / (1.0 + float(GameState.talents["industrial"]) * 0.15)
	prod_timer = clampf(float(recipe.get("time", 60.0)) * 0.12 * ind_mult, 6.0, 28.0)
	AudioManager.play_sfx("build")
	_update_label()
	return true

func collect_output() -> bool:
	if not is_ready:
		return false
	if FarmData.PENS.has(building_type):
		var p: Dictionary = FarmData.PENS[building_type]
		var qty := maxi(1, int(round(float(animals) * float(p["outPer"]) * (1.0 + 0.15 * (level - 1)))))
		if GameState.add_item(str(p["out"]), qty):
			GameState.add_xp(int(p["xp"]))
			is_ready = false
			is_fed = false
			AudioManager.play_sfx("harvest")
			FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.8, 0), "+%d %s" % [qty, FarmData.get_item_name(str(p["out"]))], Color(1.0, 0.88, 0.3), 36)
			_update_label()
			return true
	elif FarmData.TREES.has(building_type):
		var t: Dictionary = FarmData.TREES[building_type]
		var qty := int(t["qty"]) + (level - 1)
		if GameState.add_item(str(t["out"]), qty):
			GameState.add_xp(int(t["xp"]))
			is_ready = false
			prod_timer = clampf(float(t["time"]) * 0.04, 10.0, 26.0)
			AudioManager.play_sfx("harvest")
			FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 3.0, 0), "+%d %s" % [qty, FarmData.get_item_name(str(t["out"]))], Color(1.0, 0.85, 0.25), 36)
			_update_label()
			return true
	elif building_type == "colmena":
		if GameState.add_item("miel", 2 + level):
			GameState.add_xp(10)
			is_ready = false
			prod_timer = 16.0
			AudioManager.play_sfx("harvest")
			FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.5, 0), "+%d Miel" % (2 + level), Color(1.0, 0.82, 0.2), 34)
			_update_label()
			return true
	elif FarmData.MACHINES.has(building_type) and active_recipe_out != "":
		if GameState.add_item(active_recipe_out, 1):
			GameState.stats["made"] = int(GameState.stats["made"]) + 1
			GameState.add_xp(14)
			FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 3.0, 0), "+1 %s" % FarmData.get_item_name(active_recipe_out), Color(0.55, 1.0, 0.65), 36)
			active_recipe_out = ""
			is_ready = false
			AudioManager.play_sfx("harvest")
			_update_label()
			return true
	return false

func _process(delta: float) -> void:
	# Trees & Colmena auto-grow
	if (FarmData.TREES.has(building_type) or building_type == "colmena") and not is_ready:
		prod_timer -= delta
		if prod_timer <= 0.0:
			is_ready = true
			_update_label()

	# Pens & Machines timer
	if (is_fed or active_recipe_out != "") and not is_ready:
		prod_timer -= delta
		if prod_timer <= 0.0:
			is_ready = true
			_update_label()

	# Auto-water Sprinklers / Whale Fountain
	if building_type in ["aspersor", "regadera_ballena"]:
		_cd -= delta
		if _cd <= 0.0:
			_cd = 4.0
			var rad := 16.0 if building_type == "regadera_ballena" else 7.5
			for p in get_tree().get_nodes_in_group("farm_plots"):
				if p is FarmPlot and p.crop_id != "" and not p.is_watered:
					if p.global_position.distance_to(global_position) <= rad:
						p.water()

	# Defenses: Cañón de Calabaza, Faro Mágico, Trampa de Lodo
	if building_type in ["canon", "faro", "trampa"]:
		_cd -= delta
		if _cd <= 0.0:
			var max_r := 15.0 if building_type != "trampa" else 4.5
			var target: Node3D = null
			var best_d := max_r
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is Node3D and e.has_method("is_alive") and e.is_alive():
					var d := global_position.distance_to(e.global_position)
					if d < best_d:
						best_d = d
						target = e
			if target != null:
				_cd = 1.25 if building_type == "faro" else 1.4
				var dmg := (20 + level * 8) if building_type == "canon" else (14 + level * 5)
				var armor_break := (building_type == "faro")
				_fire_proj(target, dmg, armor_break, Color(0.35, 0.88, 1.0) if armor_break else Color(1.0, 0.55, 0.14))

func _fire_proj(target: Node3D, dmg: int, armor_break: bool, col: Color) -> void:
	AudioManager.play_sfx("hit")
	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	orb.mesh = sph
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	orb.material_override = m
	get_tree().current_scene.add_child(orb)
	orb.global_position = global_position + Vector3(0, 2.8, 0)
	var tw := get_tree().create_tween()
	tw.tween_property(orb, "global_position", target.global_position + Vector3(0, 1.2, 0), 0.25)
	tw.tween_callback(func():
		if is_instance_valid(orb): orb.queue_free()
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.take_damage(dmg, armor_break)
	)

func _update_label() -> void:
	if label_3d == null:
		return
	var extra := ""
	if is_ready:
		extra = "\n★ ¡LISTO! [Clic] ★"
		label_3d.modulate = Color(1.0, 0.88, 0.28)
	elif FarmData.PENS.has(building_type):
		extra = "\n(%d animales)" % animals
		label_3d.modulate = Color(0.92, 0.90, 0.72)
	elif active_recipe_out != "":
		extra = "\nProduciendo..."
		label_3d.modulate = Color(0.55, 0.92, 1.0)
	else:
		label_3d.modulate = Color(0.92, 0.90, 0.76)
	label_3d.text = "%s Nv.%d%s" % [get_display_name(), level, extra]

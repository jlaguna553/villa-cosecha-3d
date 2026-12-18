class_name DefenseBuilding
extends StaticBody3D

@export var building_id: String = "torre_calabaza"
var level: int = 1
var _timer: float = 0.0

func _ready() -> void:
	add_to_group("buildings")
	collision_layer = 4
	collision_mask = 0

	var packed := AssetRegistry.get_scene(AssetRegistry.BUILDINGS.get(building_id, ""))
	if packed != null:
		var inst := packed.instantiate() as Node3D
		inst.scale = Vector3.ONE * (2.6 if building_id != "pozo_ballena" else 2.0)
		add_child(inst)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 3.0, 2.4)
	col.shape = bs
	col.position = Vector3(0, 1.5, 0)
	add_child(col)

	var bdata: Dictionary = FarmData.BUILDINGS.get(building_id, {})
	var lbl := Label3D.new()
	lbl.text = "%s (Nv.%d)" % [str(bdata.get("name", building_id)), level]
	lbl.position = Vector3(0, 3.4, 0)
	lbl.font_size = 28
	lbl.outline_size = 6
	lbl.modulate = Color(0.95, 0.90, 0.65)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)

	if building_id == "faro_magico":
		var light := OmniLight3D.new()
		light.position = Vector3(0, 3.0, 0)
		light.light_color = Color(0.38, 0.85, 1.0)
		light.light_energy = 2.0
		light.omni_range = 10.0
		add_child(light)

func _process(delta: float) -> void:
	var bdata: Dictionary = FarmData.BUILDINGS.get(building_id, {})
	if bdata.is_empty():
		return

	_timer -= delta
	if _timer > 0.0:
		return

	# Auto-watering Whale Fountain!
	if bdata.get("auto_water", false):
		_timer = 4.0
		for p in get_tree().get_nodes_in_group("farm_plots"):
			if p is FarmPlot and p.crop_id != "" and not p.is_watered:
				if p.global_position.distance_to(global_position) <= 16.0:
					p.water()
		return

	# Passive Income Buildings (Molino / Panadería)
	if bdata.has("income"):
		_timer = float(bdata.get("cd", 12.0))
		var inc := int(bdata["income"]) * level
		GameState.add_coins(inc)
		FloatingText.spawn(get_tree().current_scene, global_position + Vector3(0, 2.6, 0), "+%d Monedas" % inc, Color(1.0, 0.88, 0.25), 34)
		AudioManager.play_sfx("coin")
		return

	# Defense Towers (Cañón de Calabaza / Faro Mágico)
	if bdata.has("dmg"):
		var max_r := float(bdata.get("range", 14.0))
		var target: Node3D = null
		var best_d := max_r
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Node3D and e.has_method("is_alive") and e.is_alive():
				var d := global_position.distance_to(e.global_position)
				if d < best_d:
					best_d = d
					target = e
		if target != null:
			_timer = float(bdata.get("cd", 1.3))
			var col := Color(0.35, 0.85, 1.0) if bdata.get("armor_break", false) else Color(1.0, 0.55, 0.14)
			_fire_projectile(target, int(bdata["dmg"]) * level, bdata.get("armor_break", false), col)

func _fire_projectile(target: Node3D, dmg: int, breaks_armor: bool, col: Color) -> void:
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
	tw.tween_property(orb, "global_position", target.global_position + Vector3(0, 1.2, 0), 0.26)
	tw.tween_callback(func():
		if is_instance_valid(orb):
			orb.queue_free()
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.take_damage(dmg, breaks_armor)
	)

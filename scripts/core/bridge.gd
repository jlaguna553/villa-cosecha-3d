extends Node

# Bidirectional Web <-> Godot 4 Bridge (JavaScriptBridge)
# Exposes window.godotSend(action, payloadJson) and emits window.onGodotEvent(type, payload)

var _js_cb: JavaScriptObject = null
var world_ref: Node = null
var _selected_building: PlacedBuilding = null
var _boss_sync_timer: float = 0.0

func _ready() -> void:
	GameState.state_changed.connect(push_state_sync)
	GameState.toast_pushed.connect(func(msg, col): send_to_web("toast", {"msg": msg, "color": col.to_html()}))
	GameState.active_boss_changed.connect(func(_b): push_state_sync())

	if OS.has_feature("web"):
		_js_cb = JavaScriptBridge.create_callback(_on_js_message)
		var win := JavaScriptBridge.get_interface("window")
		if win != null:
			win._godotReceive = _js_cb
			JavaScriptBridge.eval("window.godotReady = true; if(typeof window.onGodotReady==='function'){window.onGodotReady();}", true)

func register_world(w: Node) -> void:
	world_ref = w
	call_deferred("push_state_sync")

func _process(delta: float) -> void:
	if GameState.active_boss != null and is_instance_valid(GameState.active_boss):
		_boss_sync_timer += delta
		if _boss_sync_timer >= 0.25:
			_boss_sync_timer = 0.0
			push_state_sync()

func send_to_web(event_type: String, payload: Dictionary) -> void:
	if not OS.has_feature("web"):
		return
	var json_str := JSON.stringify(payload)
	var js := "if(typeof window.onGodotEvent==='function'){window.onGodotEvent(%s, %s);}" % [JSON.stringify(event_type), json_str]
	JavaScriptBridge.eval(js, true)

func push_state_sync() -> void:
	var boss_data: Dictionary = {}
	if GameState.active_boss != null and is_instance_valid(GameState.active_boss) and GameState.active_boss is WaveEnemy:
		var b := GameState.active_boss as WaveEnemy
		boss_data = {
			"name": b.display_name, "subtitle": b.subtitle, "hp": b.hp, "max_hp": b.max_hp,
			"armor": b.armor, "max_armor": b.max_armor, "phase": b.boss_phase
		}
	send_to_web("state_sync", {
		"coins": GameState.coins,
		"gems": GameState.gems,
		"xp": GameState.xp,
		"xp_need": FarmData.xp_need(GameState.level),
		"level": GameState.level,
		"wave": GameState.wave,
		"season": GameState.get_season_name(),
		"season_id": GameState.get_season_id(),
		"is_night": GameState.is_night,
		"casa_lvl": GameState.casa_lvl,
		"granero_lvl": GameState.granero_lvl,
		"granero_used": GameState.get_inv_total(),
		"granero_cap": GameState.get_granero_cap(),
		"land_expansions": GameState.land_expansions,
		"weapon_idx": GameState.weapon_idx,
		"active_tool": GameState.active_tool,
		"selected_crop": GameState.selected_crop,
		"selected_building": GameState.selected_building,
		"quality": GameState.graphics_quality,
		"muted": AudioManager.muted,
		"inv": GameState.inv,
		"orders": GameState.orders,
		"spells_stock": GameState.spells_stock,
		"talents": GameState.talents,
		"stats": GameState.stats,
		"claimed_achievements": GameState.claimed_achievements,
		"discovered_muts": GameState.discovered_muts,
		"guardian_seals": GameState.guardian_seals,
		"relics": GameState.relics,
		"whale_progress": GameState.whale_progress,
		"whale_rescued": GameState.whale_rescued,
		"fertilizer_stock": GameState.fertilizer_stock,
		"horse_wins": GameState.horse_wins,
		"boss": boss_data
	})

func notify_building_clicked(b: PlacedBuilding) -> void:
	_selected_building = b
	var recipes: Array = []
	if FarmData.MACHINES.has(b.building_type):
		recipes = FarmData.MACHINES[b.building_type].get("recipes", [])
	var pen_info: Dictionary = FarmData.PENS.get(b.building_type, {})
	send_to_web("building_selected", {
		"type": b.building_type,
		"name": b.get_display_name(),
		"level": b.level,
		"is_ready": b.is_ready,
		"animals": b.animals,
		"active_recipe_out": b.active_recipe_out,
		"upgrade_cost": 120 * b.level * b.level,
		"is_pen": FarmData.PENS.has(b.building_type),
		"is_machine": FarmData.MACHINES.has(b.building_type),
		"pen_info": pen_info,
		"recipes": recipes
	})

func notify_plot_clicked(p: FarmPlot) -> void:
	send_to_web("plot_selected", {
		"gx": p.grid_coord.x, "gz": p.grid_coord.y,
		"crop": p.crop_id, "progress": p.growth_progress,
		"watered": p.is_watered, "fertilized": p.is_fertilized
	})

func _on_js_message(args: Array) -> void:
	if args.size() < 1:
		return
	var action: String = str(args[0])
	var payload: Dictionary = {}
	if args.size() >= 2 and str(args[1]) != "":
		var parsed = JSON.parse_string(str(args[1]))
		if parsed is Dictionary:
			payload = parsed
	handle_action(action, payload)

func handle_action(action: String, p: Dictionary) -> void:
	match action:
		"request_sync":
			push_state_sync()
		"select_tool":
			GameState.active_tool = str(p.get("tool", "plant"))
			if p.has("crop"): GameState.selected_crop = str(p["crop"])
			if p.has("building"): GameState.selected_building = str(p["building"])
			AudioManager.play_sfx("ui")
			push_state_sync()
		"build_structure":
			GameState.active_tool = "build"
			GameState.selected_building = str(p.get("type", "canon"))
			AudioManager.play_sfx("ui")
			GameState.push_toast("Toca el terreno 3D para colocar: " + str(FarmData.BUILD.get(GameState.selected_building, {}).get("name", GameState.selected_building)), Color(0.55, 0.92, 1.0))
			push_state_sync()
		"upgrade_casa":
			GameState.upgrade_casa()
		"upgrade_granero":
			GameState.upgrade_granero()
		"expand_land":
			GameState.expand_land()
		"building_action":
			if _selected_building != null and is_instance_valid(_selected_building):
				var op := str(p.get("op", ""))
				match op:
					"collect": _selected_building.collect_output()
					"feed": _selected_building.feed_pen()
					"buy_animal": _selected_building.buy_animal()
					"upgrade": _selected_building.upgrade_level()
					"recipe":
						var idx := int(p.get("index", 0))
						if FarmData.MACHINES.has(_selected_building.building_type):
							var recs: Array = FarmData.MACHINES[_selected_building.building_type].get("recipes", [])
							if idx >= 0 and idx < recs.size():
								_selected_building.start_machine_recipe(recs[idx])
				notify_building_clicked(_selected_building)
		"sell_item":
			GameState.sell_item(str(p.get("id", "")), int(p.get("qty", 1)))
		"sell_all":
			GameState.sell_all_harvest()
		"fulfill_order":
			GameState.fulfill_order(int(p.get("index", 0)))
		"refresh_orders":
			GameState.refresh_orders()
		"fish_catch":
			var score := float(p.get("score", 50.0))
			if score >= 35.0 and score <= 68.0:
				var f_idx := randi() % FarmData.FISH.size()
				if absf(score - 52.0) < 5.0: f_idx = FarmData.FISH.size() - 1
				var fish: Dictionary = FarmData.FISH[f_idx]
				GameState.add_item(str(fish["id"]), 1)
				GameState.add_xp(12)
				if fish.has("gems"): GameState.add_gems(int(fish["gems"]))
				AudioManager.play_sfx("fanfare")
				GameState.push_toast("🎣 ¡Atrapaste: %s!" % str(fish["name"]), Color(0.45, 0.95, 1.0))
			else:
				AudioManager.play_sfx("hit")
				GameState.push_toast("Se escapó el pez. ¡Intenta en la zona central!", Color(1.0, 0.58, 0.35))
		"mine_ore":
			var ores := ["hierro", "cobre", "plata", "titanio"]
			var picked: String = ores[randi() % ores.size()]
			GameState.add_item(picked, 2)
			GameState.add_xp(8)
			AudioManager.play_sfx("build")
			GameState.push_toast("⛏ Extraído: 2x %s" % FarmData.get_item_name(picked), Color(0.65, 0.88, 1.0))
		"forge_weapon":
			var wi := int(p.get("index", 0))
			if wi >= 0 and wi < FarmData.WEAPONS.size():
				var w: Dictionary = FarmData.WEAPONS[wi]
				if GameState.weapon_idx >= wi:
					GameState.weapon_idx = wi
					push_state_sync()
				elif GameState.spend_coins(int(w["cost"])):
					GameState.weapon_idx = wi
					AudioManager.play_sfx("fanfare")
					GameState.push_toast("⚔ ¡Forjaste: %s!" % str(w["name"]), Color(1.0, 0.86, 0.25))
		"craft_spell":
			var sid := str(p.get("id", "tonico"))
			if FarmData.SPELLS.has(sid) and GameState.spend_coins(int(FarmData.SPELLS[sid]["coins"])):
				GameState.spells_stock[sid] = int(GameState.spells_stock.get(sid, 0)) + 1
				AudioManager.play_sfx("water")
				push_state_sync()
		"use_skill":
			var sk := str(p.get("skill", ""))
			if sk in ["tonico", "furia", "humo"]:
				GameState.cast_spell(sk)
			elif sk == "ice" and world_ref != null:
				world_ref.cast_ice_freeze()
			elif sk == "rocket" and world_ref != null:
				world_ref.cast_rocket_barrage()
		"recruit_troop":
			if world_ref != null:
				world_ref.spawn_troop(str(p.get("id", "campesino")), Vector3(randf_range(6.5, 9.5), 0.2, randf_range(-3.0, 3.0)), false)
		"spawn_wave":
			if world_ref != null:
				world_ref.spawn_wave(int(p.get("boss_idx", -1)))
		"feed_whale":
			GameState.feed_stranded_whale()
		"daily_spin":
			var r := randi() % 4
			if r == 0: GameState.add_coins(120); GameState.push_toast("🎡 ¡Ruleta: +120 Monedas!", Color(1.0, 0.88, 0.25))
			elif r == 1: GameState.add_gems(5); GameState.push_toast("🎡 ¡Ruleta: +5 Gemas 💎!", Color(0.45, 0.95, 1.0))
			elif r == 2: GameState.fertilizer_stock += 3; GameState.push_toast("🎡 ¡Ruleta: +3 Fertilizantes!", Color(0.45, 1.0, 0.55))
			else: GameState.add_xp(45); GameState.push_toast("🎡 ¡Ruleta: +45 XP!", Color(0.92, 0.65, 1.0))
			AudioManager.play_sfx("fanfare")
			push_state_sync()
		"claim_guardian":
			var did := int(Time.get_unix_time_from_system() / 86400.0) % 240
			if not GameState.guardian_seals.has(did):
				GameState.guardian_seals.append(did)
				GameState.add_gems(4)
				AudioManager.play_sfx("fanfare")
				GameState.push_toast("🦊 ¡Sello diario obtenido (+4 💎)!", Color(0.55, 0.95, 1.0))
			else:
				GameState.push_toast("Ya reclamaste el sello del Guardián de hoy.", Color(0.85, 0.85, 0.9))
		"race_horse":
			if GameState.spend_coins(30):
				if randf() < 0.55:
					GameState.horse_wins += 1
					GameState.add_coins(90)
					AudioManager.play_sfx("fanfare")
					GameState.push_toast("🐎 ¡Ganaste la carrera! +90 Monedas.", Color(1.0, 0.88, 0.25))
				else:
					AudioManager.play_sfx("hit")
					GameState.push_toast("🐎 2° lugar en el Hipódromo. ¡Intenta de nuevo!", Color(1.0, 0.65, 0.35))
		"buy_talent":
			GameState.buy_talent(str(p.get("branch", "agronomo")))
		"claim_achievement":
			GameState.claim_achievement(str(p.get("id", "")), int(p.get("tier", 0)))
		"cycle_day_night":
			if world_ref != null: world_ref.cycle_day_night()
			push_state_sync()
		"cycle_season":
			GameState.cycle_season()
		"set_quality":
			GameState.set_quality(str(p.get("quality", "high")))
		"toggle_mute":
			AudioManager.muted = not AudioManager.muted
			push_state_sync()

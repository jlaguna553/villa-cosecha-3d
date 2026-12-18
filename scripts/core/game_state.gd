extends Node

signal state_changed
signal toast_pushed(msg: String, color: Color)
signal active_boss_changed(boss: Node)
signal quality_changed(q: String)
signal building_spawned_requested(bdata: Dictionary)
signal plot_spawned_requested(pdata: Dictionary)

const SAVE_PATH := "user://villa_cosecha_v1_3d.json"

var coins: int = 380
var gems: int = 25
var xp: int = 0
var level: int = 1
var wave: int = 1
var season_idx: int = 0 # 0=pri, 1=ver, 2=oto, 3=inv
var is_night: bool = false
var time_scale_crops: float = 0.25 # 4x faster than real-time hours so players experience full progression smoothly

# Progression & Upgrades (100% parity with villa-cosecha/js/state.js)
var casa_lvl: int = 1
var granero_lvl: int = 1
var land_expansions: int = 0
var weapon_idx: int = -1 # index into FarmData.WEAPONS
var talents := {"agronomo": 0, "industrial": 0, "comandante": 0}
var stats := {"harvest": 0, "orders": 0, "goblins": 0, "muts": 0, "made": 0, "land": 0, "level": 1}
var claimed_achievements: Dictionary = {} # "id_tier" -> true
var discovered_muts: Array[String] = []
var guardian_seals: Array[int] = []
var relics: Array[String] = []
var spells_stock := {"tonico": 2, "furia": 2, "humo": 2}
var whale_progress: int = 0 # 0..100 cooperative whale rescue
var whale_rescued: bool = false
var spin_ready: bool = true
var repellent_active: bool = false
var fertilizer_stock: int = 5
var horse_wins: int = 0
var active_buff_furia: float = 0.0
var active_buff_humo: float = 0.0

# Inventory (173+ real items) & Dynamic Orders
var inv: Dictionary = {"trigo": 4, "zanahoria": 2, "harina": 2, "miel": 2}
var orders: Array[Dictionary] = []

# Tool / UI state
var active_tool: String = "plant" # plant, water, fertilize, harvest, plow, build, inspect
var selected_crop: String = "trigo"
var selected_building: String = "canon"
var graphics_quality: String = "high"
var active_boss: Node = null

# Cloud Sync readiness (isolated from production villa-cosecha.com)
var cloud_player_name: String = "Granjero3D"

func _ready() -> void:
	load_local()
	if orders.is_empty():
		refresh_orders()

func _process(delta: float) -> void:
	if active_buff_furia > 0.0:
		active_buff_furia = maxf(0.0, active_buff_furia - delta)
	if active_buff_humo > 0.0:
		active_buff_humo = maxf(0.0, active_buff_humo - delta)

func get_season_id() -> String:
	var ids := ["pri", "ver", "oto", "inv"]
	return ids[season_idx % 4]

func get_season_name() -> String:
	if FarmData.SEASONS.size() > season_idx:
		return str(FarmData.SEASONS[season_idx].get("name", "Primavera"))
	return "Primavera"

func cycle_season() -> void:
	season_idx = (season_idx + 1) % 4
	push_toast("Estación cambiada a: " + get_season_name(), Color(0.55, 0.92, 1.0))
	state_changed.emit()

func get_granero_cap() -> int:
	var idx := clampi(granero_lvl, 1, FarmData.GRANERO_CAP.size() - 1)
	return int(FarmData.GRANERO_CAP[idx])

func get_inv_total() -> int:
	var t := 0
	for v in inv.values():
		t += int(v)
	return t

func get_weapon_dmg_mult() -> float:
	if weapon_idx >= 0 and weapon_idx < FarmData.WEAPONS.size():
		return float(FarmData.WEAPONS[weapon_idx].get("dmg", 1.0))
	return 1.0

func get_click_damage() -> int:
	var base := 22.0 + float(level) * 4.5
	var cmd_mult := 1.0 + float(talents["comandante"]) * 0.15
	var furia_mult := 1.45 if active_buff_furia > 0.0 else 1.0
	return int(round(base * get_weapon_dmg_mult() * cmd_mult * furia_mult))

func add_coins(amount: int) -> void:
	coins += amount
	state_changed.emit()
	save_local()

func spend_coins(amount: int) -> bool:
	if coins < amount:
		push_toast("Monedas insuficientes (necesitas %d)." % amount, Color(1.0, 0.45, 0.35))
		return false
	coins -= amount
	state_changed.emit()
	save_local()
	return true

func add_gems(amount: int) -> void:
	gems += amount
	state_changed.emit()
	save_local()

func spend_gems(amount: int) -> bool:
	if gems < amount:
		push_toast("Gemas insuficientes (necesitas %d 💎)." % amount, Color(1.0, 0.45, 0.35))
		return false
	gems -= amount
	state_changed.emit()
	save_local()
	return true

func add_xp(amount: int) -> void:
	xp += amount
	var need := FarmData.xp_need(level)
	while xp >= need:
		xp -= need
		level += 1
		stats["level"] = level
		coins += 50 + level * 15
		gems += 2
		AudioManager.play_sfx("fanfare")
		push_toast("¡NIVEL %d! +%d Monedas, +2 💎 y nuevos desbloqueos." % [level, 50 + level * 15], Color(1.0, 0.88, 0.25))
		need = FarmData.xp_need(level)
	state_changed.emit()
	save_local()

func add_item(item_id: String, qty: int = 1) -> bool:
	if get_inv_total() + qty > get_granero_cap():
		push_toast("¡Granero lleno (%d/%d)! Vende cosechas o mejora el Granero." % [get_inv_total(), get_granero_cap()], Color(1.0, 0.48, 0.32))
		return false
	inv[item_id] = int(inv.get(item_id, 0)) + qty
	state_changed.emit()
	save_local()
	return true

func remove_item(item_id: String, qty: int = 1) -> bool:
	var cur := int(inv.get(item_id, 0))
	if cur < qty:
		return false
	inv[item_id] = cur - qty
	if inv[item_id] <= 0:
		inv.erase(item_id)
	state_changed.emit()
	save_local()
	return true

func sell_item(item_id: String, qty: int = 1) -> int:
	if not remove_item(item_id, qty):
		return 0
	var unit_p := FarmData.get_item_price(item_id)
	# Out-of-season bonus from original Villa Cosecha!
	if FarmData.CROPS.has(item_id):
		var seas: Array = FarmData.CROPS[item_id].get("sea", [])
		if not seas.is_empty() and not seas.has(get_season_id()):
			unit_p = int(round(unit_p * 1.35))
	var total := unit_p * qty
	add_coins(total)
	AudioManager.play_sfx("coin")
	return total

func sell_all_harvest() -> int:
	var total := 0
	for k in inv.keys().duplicate():
		var q := int(inv[k])
		if q > 0:
			total += sell_item(k, q)
	if total > 0:
		push_toast("Mercado: vendiste tu inventario por +%d Monedas." % total, Color(1.0, 0.86, 0.28))
	else:
		push_toast("Tu Granero está vacío.", Color(0.85, 0.85, 0.9))
	return total

func register_mutation(mut_id: String) -> void:
	if not discovered_muts.has(mut_id):
		discovered_muts.append(mut_id)
		stats["muts"] = discovered_muts.size()
		add_gems(3)
		AudioManager.play_sfx("fanfare")
		push_toast("¡NUEVA MUTACIÓN HÍBRIDA DESCUBIERTA: %s! (+3 💎)" % FarmData.get_item_name(mut_id), Color(0.92, 0.55, 1.0))
		state_changed.emit()
		save_local()

func upgrade_granero() -> void:
	if granero_lvl >= FarmData.GRANERO_CAP.size() - 1:
		push_toast("Granero al nivel máximo.", Color(0.85, 0.85, 0.9))
		return
	var cost := int(FarmData.GRANERO_UP_COST[granero_lvl])
	if spend_coins(cost):
		granero_lvl += 1
		AudioManager.play_sfx("build")
		push_toast("Granero mejorado a Nv.%d (Capacidad: %d)." % [granero_lvl, get_granero_cap()], Color(0.45, 1.0, 0.65))
		state_changed.emit()

func upgrade_casa() -> void:
	if casa_lvl >= FarmData.CASA_COST.size() - 1:
		push_toast("Casa Principal al nivel máximo.", Color(0.85, 0.85, 0.9))
		return
	var req := int(FarmData.CASA_REQ[casa_lvl])
	if level < req:
		push_toast("Mejorar Casa a Nv.%d requiere Nivel %d." % [casa_lvl + 1, req], Color(1.0, 0.65, 0.35))
		return
	var cost := int(FarmData.CASA_COST[casa_lvl])
	if spend_coins(cost):
		casa_lvl += 1
		AudioManager.play_sfx("fanfare")
		push_toast("¡Casa Principal mejorada a Nv.%d! Más límites de edificios desbloqueados." % casa_lvl, Color(1.0, 0.88, 0.28))
		state_changed.emit()

func expand_land() -> void:
	var cost := int(FarmData.EXPAND_COST[mini(land_expansions, FarmData.EXPAND_COST.size() - 1)])
	if spend_coins(cost):
		land_expansions += 1
		stats["land"] = land_expansions
		AudioManager.play_sfx("fanfare")
		push_toast("¡Valle expandido (Nivel %d)! Más terreno disponible para arar y construir." % land_expansions, Color(0.55, 1.0, 0.65))
		state_changed.emit()

func refresh_orders() -> void:
	orders.clear()
	var pool := ["trigo", "zanahoria", "lechuga", "girasol", "maiz", "papa", "huevo", "leche", "manzana", "harina", "pan", "pez"]
	var npcs := ["Doña Rosa", "Don Pancho", "Chef Mateo", "Lupita", "Mercader Eleazar", "Bruja Tita"]
	for i in range(3):
		var item_id: String = pool[randi() % pool.size()]
		var qty := randi_range(2, 5)
		var reward_c := maxi(25, FarmData.get_item_price(item_id) * qty * 2)
		var reward_xp := 12 + qty * 5
		orders.append({
			"npc": npcs[randi() % npcs.size()],
			"item": item_id, "qty": qty, "coins": reward_c, "xp": reward_xp, "gems": 1 if i == 2 else 0
		})
	state_changed.emit()

func fulfill_order(idx: int) -> bool:
	if idx < 0 or idx >= orders.size():
		return false
	var o: Dictionary = orders[idx]
	if not remove_item(str(o["item"]), int(o["qty"])):
		push_toast("Te faltan %d x %s para entregar este pedido." % [int(o["qty"]), FarmData.get_item_name(str(o["item"]))], Color(1.0, 0.55, 0.35))
		return false
	add_coins(int(o["coins"]))
	add_xp(int(o["xp"]))
	if int(o["gems"]) > 0:
		add_gems(int(o["gems"]))
	stats["orders"] = int(stats["orders"]) + 1
	AudioManager.play_sfx("coin")
	push_toast("¡Pedido entregado a %s! +%d Monedas, +%d XP." % [o["npc"], int(o["coins"]), int(o["xp"])], Color(0.45, 1.0, 0.65))
	orders.remove_at(idx)
	if orders.is_empty():
		refresh_orders()
	state_changed.emit()
	return true

func claim_achievement(ach_id: String, tier_idx: int) -> bool:
	var key := "%s_%d" % [ach_id, tier_idx]
	if claimed_achievements.has(key):
		return false
	claimed_achievements[key] = true
	var g := int(FarmData.ACH_GEMS[clampi(tier_idx, 0, FarmData.ACH_GEMS.size() - 1)])
	add_gems(g)
	AudioManager.play_sfx("fanfare")
	push_toast("¡Logro reclamado! +%d 💎" % g, Color(0.55, 0.92, 1.0))
	state_changed.emit()
	return true

func buy_talent(branch: String) -> void:
	if not talents.has(branch):
		return
	var cur := int(talents[branch])
	if cur >= 5:
		push_toast("Rama de talento al máximo (5/5).", Color(0.85, 0.85, 0.9))
		return
	var cost := 120 * (cur + 1)
	if spend_coins(cost):
		talents[branch] = cur + 1
		AudioManager.play_sfx("fanfare")
		push_toast("Talento %s mejorado a Nv.%d!" % [branch.capitalize(), cur + 1], Color(1.0, 0.88, 0.30))
		state_changed.emit()

func cast_spell(spell_id: String) -> bool:
	if int(spells_stock.get(spell_id, 0)) <= 0:
		push_toast("Sin cargas de %s (fabrica en Herrería)." % spell_id, Color(1.0, 0.55, 0.35))
		return false
	spells_stock[spell_id] = int(spells_stock[spell_id]) - 1
	match spell_id:
		"tonico":
			for t in get_tree().get_nodes_in_group("troops"):
				if t is UnitTroop:
					t.hp = t.max_hp
			AudioManager.play_sfx("harvest")
			push_toast("🧪 ¡Tónico de Miel! Todas tus tropas curadas al 100%.", Color(0.35, 1.0, 0.55))
		"furia":
			active_buff_furia = 8.0
			AudioManager.play_sfx("crit")
			push_toast("🔥 ¡Brebaje Picante! +45% daño y velocidad durante 8s.", Color(1.0, 0.52, 0.22))
		"humo":
			active_buff_humo = 7.0
			AudioManager.play_sfx("water")
			push_toast("💨 ¡Bomba de Harina! Escudo -60% daño durante 7s.", Color(0.68, 0.88, 1.0))
	state_changed.emit()
	return true

func feed_stranded_whale() -> void:
	if whale_rescued:
		push_toast("¡Ya rescataste a la Ballena Encallada y ganaste la Regadera 7x7!", Color(0.45, 0.95, 1.0))
		return
	if spend_coins(40):
		whale_progress = mini(100, whale_progress + 25)
		AudioManager.play_sfx("water")
		if whale_progress >= 100:
			whale_rescued = true
			add_gems(20)
			if not relics.has("regadera_ballena"):
				relics.append("regadera_ballena")
			AudioManager.play_sfx("fanfare")
			push_toast("🐳 ¡BALLENA RESCATADA AL 100%! +20 💎 y Reliquia Regadera de la Ballena 7x7.", Color(0.38, 0.95, 1.0))
		else:
			push_toast("🐳 Aportaste comida a la Ballena Encallada (%d%% / 100%%)." % whale_progress, Color(0.55, 0.88, 1.0))
		state_changed.emit()

func set_active_boss(boss: Node) -> void:
	active_boss = boss
	active_boss_changed.emit(boss)

func set_quality(q: String) -> void:
	graphics_quality = q
	quality_changed.emit(q)
	push_toast("Calidad gráfica: " + q.to_upper(), Color(0.55, 0.92, 1.0))

func push_toast(msg: String, col: Color = Color(0.95, 0.95, 0.95)) -> void:
	toast_pushed.emit(msg, col)

func export_save_json() -> String:
	return JSON.stringify({
		"key": "villa_cosecha_v1",
		"player": cloud_player_name,
		"coins": coins, "gems": gems, "xp": xp, "level": level, "wave": wave,
		"season_idx": season_idx, "casa_lvl": casa_lvl, "granero_lvl": granero_lvl,
		"land_expansions": land_expansions, "weapon_idx": weapon_idx,
		"talents": talents, "stats": stats, "claimed_achievements": claimed_achievements,
		"discovered_muts": discovered_muts, "guardian_seals": guardian_seals,
		"relics": relics, "spells_stock": spells_stock, "whale_progress": whale_progress,
		"whale_rescued": whale_rescued, "fertilizer_stock": fertilizer_stock,
		"horse_wins": horse_wins, "inv": inv, "orders": orders
	})

func save_local() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(export_save_json())
		f.close()

func load_local() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		coins = int(d.get("coins", 380))
		gems = int(d.get("gems", 25))
		xp = int(d.get("xp", 0))
		level = int(d.get("level", 1))
		wave = int(d.get("wave", 1))
		season_idx = int(d.get("season_idx", 0))
		casa_lvl = int(d.get("casa_lvl", 1))
		granero_lvl = int(d.get("granero_lvl", 1))
		land_expansions = int(d.get("land_expansions", 0))
		weapon_idx = int(d.get("weapon_idx", -1))
		whale_progress = int(d.get("whale_progress", 0))
		whale_rescued = bool(d.get("whale_rescued", false))
		fertilizer_stock = int(d.get("fertilizer_stock", 5))
		horse_wins = int(d.get("horse_wins", 0))
		if d.get("talents") is Dictionary: talents = d["talents"]
		if d.get("stats") is Dictionary: stats = d["stats"]
		if d.get("claimed_achievements") is Dictionary: claimed_achievements = d["claimed_achievements"]
		if d.get("spells_stock") is Dictionary: spells_stock = d["spells_stock"]
		if d.get("inv") is Dictionary: inv = d["inv"]
		if d.get("orders") is Array:
			orders.clear()
			for o in d["orders"]:
				if o is Dictionary: orders.append(o)
		discovered_muts.clear()
		for m in d.get("discovered_muts", []): discovered_muts.append(str(m))
		guardian_seals.clear()
		for s in d.get("guardian_seals", []): guardian_seals.append(int(s))
		relics.clear()
		for r in d.get("relics", []): relics.append(str(r))

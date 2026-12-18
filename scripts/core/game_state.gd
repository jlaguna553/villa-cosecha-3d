extends Node

signal state_changed
signal toast_pushed(msg: String, color: Color)
signal active_boss_changed(boss: Node)
signal quality_changed(q: String)
signal coins_gained_visual(amount: int)

const SAVE_PATH := "user://villa_cosecha_3d_save.json"

var coins: int = 240
var gems: int = 15
var xp: int = 0
var xp_next: int = 60
var level: int = 1
var wave: int = 1
var season_idx: int = 0
var is_night: bool = false

# Tool selection: "plant", "water", "harvest", "build", "attack"
var active_tool: String = "plant"
var selected_crop: String = "trigo"
var selected_building: String = "torre_calabaza"
var graphics_quality: String = "high"

var inventory: Dictionary = {} # item_name -> qty
var relics: Array[String] = []
var active_boss: Node = null

func _ready() -> void:
	load_local()

func add_coins(amount: int) -> void:
	coins += amount
	coins_gained_visual.emit(amount)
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

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = int(round(xp_next * 1.45))
		coins += 50
		push_toast("¡NIVEL %d ALCANZADO! +50 Monedas y nuevos cultivos desbloqueados." % level, Color(1.0, 0.88, 0.25))
		AudioManager.play_sfx("fanfare")
	state_changed.emit()
	save_local()

func add_harvest(crop_id: String, qty: int) -> void:
	inventory[crop_id] = int(inventory.get(crop_id, 0)) + qty
	state_changed.emit()
	save_local()

func sell_all_harvest() -> int:
	var total := 0
	for cid in inventory.keys():
		var qty := int(inventory[cid])
		if qty > 0 and FarmData.CROPS.has(cid):
			total += qty * int(FarmData.CROPS[cid]["sell"])
	if total > 0:
		inventory.clear()
		add_coins(total)
		AudioManager.play_sfx("coin")
		push_toast("¡Mercado! Vendiste toda tu cosecha por +%d Monedas." % total, Color(1.0, 0.86, 0.28))
	else:
		push_toast("No tienes cosechas en el granero para vender.", Color(0.85, 0.85, 0.90))
	return total

func add_relic(relic_name: String) -> void:
	if not relics.has(relic_name):
		relics.append(relic_name)
	state_changed.emit()
	save_local()

func set_active_boss(boss: Node) -> void:
	active_boss = boss
	active_boss_changed.emit(boss)

func set_quality(q: String) -> void:
	graphics_quality = q
	quality_changed.emit(q)
	push_toast("Calidad gráfica: " + q.to_upper(), Color(0.55, 0.92, 1.0))

func push_toast(msg: String, col: Color = Color(0.95, 0.95, 0.95)) -> void:
	toast_pushed.emit(msg, col)

func save_local() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"coins": coins, "gems": gems, "xp": xp, "xp_next": xp_next,
		"level": level, "wave": wave, "season_idx": season_idx,
		"inventory": inventory, "relics": relics
	}))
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
		coins = int(d.get("coins", 240))
		gems = int(d.get("gems", 15))
		xp = int(d.get("xp", 0))
		xp_next = int(d.get("xp_next", 60))
		level = int(d.get("level", 1))
		wave = int(d.get("wave", 1))
		season_idx = int(d.get("season_idx", 0))
		if d.get("inventory") is Dictionary:
			inventory = d["inventory"]
		relics.clear()
		for r in d.get("relics", []):
			relics.append(str(r))

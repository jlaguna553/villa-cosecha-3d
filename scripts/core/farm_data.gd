extends Node

# Loads 100% authentic Villa Cosecha catalog extracted directly from villa-cosecha/js/data.js
const CATALOG_PATH := "res://assets/data/villa_cosecha_data.json"

var RAW: Dictionary = {}
var CROPS: Dictionary = {}
var MUTS: Dictionary = {}
var ITEMS: Dictionary = {}
var ITEM_LVL: Dictionary = {}
var PENS: Dictionary = {}
var FISH: Array = []
var TREES: Dictionary = {}
var MACHINES: Dictionary = {}
var BUILD: Dictionary = {}
var TROOPS: Dictionary = {}
var SPELLS: Dictionary = {}
var WEAPONS: Array = []
var ACHIEVEMENTS: Array = []
var ACH_GEMS: Array = [1, 3, 8]
var TALENTS: Dictionary = {}
var SEASONS: Array = []
var ORDER_NPCS: Array = []
var SPIN: Array = []
var HELPER_INFO: Dictionary = {}
var GRANERO_CAP: Array = [0, 140, 320, 620, 1100, 1850, 3000]
var GRANERO_UP_COST: Array = [0, 750, 2600, 8500, 24000, 62000]
var CASA_COST: Array = [0, 900, 3000, 9000, 22000, 60000, 130000, 260000, 480000]
var CASA_REQ: Array = [1, 3, 6, 9, 13, 17, 21, 25, 30]
var EXPAND_COST: Array = [250, 600, 1200, 2400, 4500, 8000, 13000, 20000]
var WALL_HP: Array = [0, 160, 320, 520, 800, 1150, 1600]
var UPGRADABLE: Array = []

# 4 Combat Bosses + 1 Cooperative Event from villa-cosecha/js/boss.js
const BOSSES := [
	{
		"id": "rey_esqueleto", "name": "El Rey Esqueleto", "subtitle": "Armadura Ósea • Invoca Esqueletos",
		"hp": 680, "armor": 140, "dmg": 32, "speed": 2.1, "scale": 1.85,
		"aura": Color(0.32, 0.88, 1.0), "reward_coins": 350, "reward_gems": 25, "reward_relic": "espada_esqueleto"
	},
	{
		"id": "rey_goblin", "name": "El Rey Goblin", "subtitle": "Armadura de Chatarra • Mazo Real",
		"hp": 920, "armor": 180, "dmg": 38, "speed": 2.35, "scale": 1.95,
		"aura": Color(1.0, 0.45, 0.14), "reward_coins": 480, "reward_gems": 25, "reward_relic": "mazo_goblin"
	},
	{
		"id": "zombi_gigante", "name": "El Zombi Gigante", "subtitle": "Piel Pétrea • Golpe Sísmico",
		"hp": 1180, "armor": 220, "dmg": 46, "speed": 1.9, "scale": 2.10,
		"aura": Color(0.55, 1.0, 0.28), "reward_coins": 620, "reward_gems": 30, "reward_relic": "gema_pantano"
	},
	{
		"id": "calamar_gigante", "name": "El Calamar Gigante", "subtitle": "Kraken Abisal • Oleadas Marinas",
		"hp": 1450, "armor": 260, "dmg": 52, "speed": 2.0, "scale": 2.25,
		"aura": Color(0.58, 0.28, 1.0), "reward_coins": 800, "reward_gems": 35, "reward_relic": "tridente_kraken"
	}
]

const GUARDIAN_SPECIES := ["Brisca (Zorra)", "Tambo (Oso)", "Nimbo (Búho)", "Nopal (Venado)", "Copo (Liebre)", "Tizón (Carnero)", "Luma (Ajolote)", "Cuarzo (Dragón)", "Pipa (Mapache)", "Mota (Polilla)", "Duna (Jabalí)", "Miel (Abeja)"]
const GUARDIAN_REALMS := ["del Estero", "del Volcán", "del Encinar", "del Eclipse", "de la Sierra", "de la Cañada", "del Manglar", "del Duraznal", "del Cañón", "de las Dunas"]

const CROP_COLORS := {
	"trigo": Color(0.95, 0.80, 0.24), "zanahoria": Color(0.96, 0.48, 0.14), "lechuga": Color(0.36, 0.82, 0.30),
	"girasol": Color(1.0, 0.88, 0.16), "maiz": Color(0.96, 0.84, 0.22), "tulipan": Color(0.95, 0.35, 0.58),
	"papa": Color(0.76, 0.62, 0.38), "cempasuchil": Color(1.0, 0.58, 0.10), "fresa": Color(0.92, 0.18, 0.28),
	"tomate": Color(0.92, 0.22, 0.16), "lavanda": Color(0.68, 0.42, 0.96), "nochebuena": Color(0.88, 0.14, 0.22),
	"sandia": Color(0.24, 0.72, 0.28), "rosa": Color(0.94, 0.18, 0.36), "calabaza": Color(0.98, 0.44, 0.10),
	"cebada": Color(0.86, 0.78, 0.36), "cacao": Color(0.48, 0.28, 0.16), "cafe": Color(0.42, 0.26, 0.18),
	"vainilla": Color(0.98, 0.94, 0.72)
}

func _ready() -> void:
	_load_catalog()

func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		push_error("FarmData: Missing " + CATALOG_PATH)
		return
	var f := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	RAW = parsed
	CROPS = RAW.get("CROPS", {})
	MUTS = RAW.get("MUTS", {})
	ITEMS = RAW.get("ITEMS", {})
	ITEM_LVL = RAW.get("ITEM_LVL", {})
	PENS = RAW.get("PENS", {})
	FISH = RAW.get("FISH", [])
	TREES = RAW.get("TREES", {})
	MACHINES = RAW.get("MACHINES", {})
	BUILD = RAW.get("BUILD", {})
	TROOPS = RAW.get("TROOPS", {})
	SPELLS = RAW.get("SPELLS", {})
	WEAPONS = RAW.get("WEAPONS", [])
	ACHIEVEMENTS = RAW.get("ACHIEVEMENTS", [])
	ACH_GEMS = RAW.get("ACH_GEMS", [1, 3, 8])
	TALENTS = RAW.get("TALENTS", {})
	SEASONS = RAW.get("SEASONS", [])
	ORDER_NPCS = RAW.get("ORDER_NPCS", [])
	SPIN = RAW.get("SPIN", [])
	HELPER_INFO = RAW.get("HELPER_INFO", {})
	GRANERO_CAP = RAW.get("GRANERO_CAP", GRANERO_CAP)
	GRANERO_UP_COST = RAW.get("GRANERO_UP_COST", GRANERO_UP_COST)
	CASA_COST = RAW.get("CASA_COST", CASA_COST)
	CASA_REQ = RAW.get("CASA_REQ", CASA_REQ)
	EXPAND_COST = RAW.get("EXPAND_COST", EXPAND_COST)
	UPGRADABLE = RAW.get("UPGRADABLE", [])

func xp_need(lvl: int) -> int:
	return int(round(15.0 * pow(float(lvl), 1.55) + 10.0))

func get_plant(id: String) -> Dictionary:
	if CROPS.has(id):
		return CROPS[id]
	if MUTS.has(id):
		return MUTS[id]
	return {}

func get_crop_color(id: String) -> Color:
	if CROP_COLORS.has(id):
		return CROP_COLORS[id]
	if MUTS.has(id):
		return Color(0.95, 0.65, 1.0) # Shimmering hybrid color
	return Color(0.65, 0.85, 0.35)

func get_item_name(id: String) -> String:
	if ITEMS.has(id):
		return str(ITEMS[id].get("name", id))
	if CROPS.has(id):
		return str(CROPS[id].get("name", id))
	if MUTS.has(id):
		return str(MUTS[id].get("name", id))
	return id.capitalize()

func get_item_price(id: String) -> int:
	if ITEMS.has(id):
		return int(ITEMS[id].get("price", 10))
	return 10

func get_guardian(id: int) -> Dictionary:
	var idx := clampi(id, 0, 239)
	var fam := idx % 12
	var bio := int(idx / 12) % 10
	var night := idx >= 120
	return {
		"id": idx,
		"name": "%s %s (%s)" % [GUARDIAN_SPECIES[fam], GUARDIAN_REALMS[bio], "Lunar" if night else "Solar"],
		"relic": "Sello de %s %s" % [GUARDIAN_SPECIES[fam].split(" ")[0], GUARDIAN_REALMS[bio]]
	}

func check_mutation_pair(crop_a: String, crop_b: String) -> String:
	for mid in MUTS.keys():
		var pair: Array = MUTS[mid].get("from", [])
		if pair.size() == 2:
			if (pair[0] == crop_a and pair[1] == crop_b) or (pair[0] == crop_b and pair[1] == crop_a):
				return mid
	return ""

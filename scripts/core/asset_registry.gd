extends Node

const ENV := {
	"tree_a":      "res://assets/models/environment/tree_single_A.gltf",
	"tree_b":      "res://assets/models/environment/tree_single_B.gltf",
	"stump":       "res://assets/models/environment/tree_single_A_cut.gltf",
	"rock_a":      "res://assets/models/environment/rock_single_A.gltf",
	"rock_b":      "res://assets/models/environment/rock_single_B.gltf",
	"rock_c":      "res://assets/models/environment/rock_single_C.gltf",
	"waterplant":  "res://assets/models/environment/waterplant_A.gltf",
	"waterlily":   "res://assets/models/environment/waterlily_A.gltf",
	"bridge":      "res://assets/models/environment/building_bridge_A.gltf",
	"fence_wood":  "res://assets/models/environment/fence_wood_straight.gltf",
	"fence_stone": "res://assets/models/environment/fence_stone_straight.gltf",
	"wall":        "res://assets/models/environment/wall_straight.gltf",
	"torch":       "res://assets/models/environment/torch_lit.glb",
	"barrel":      "res://assets/models/environment/barrel_large.glb",
	"crates":      "res://assets/models/environment/crates_stacked.glb",
	"chest_gold":  "res://assets/models/environment/chest_gold.glb"
}

const BUILDINGS := {
	"casa":           "res://assets/models/buildings/building_home_A_blue.gltf",
	"granero":        "res://assets/models/buildings/building_lumbermill_blue.gltf",
	"molino":         "res://assets/models/buildings/building_windmill_blue.gltf",
	"mercado":        "res://assets/models/buildings/building_market_blue.gltf",
	"panaderia":      "res://assets/models/buildings/building_tavern_blue.gltf",
	"torre_calabaza": "res://assets/models/buildings/building_tower_catapult_blue.gltf",
	"faro_magico":    "res://assets/models/buildings/building_tower_A_blue.gltf",
	"muro_defensivo": "res://assets/models/environment/fence_stone_straight.gltf",
	"pozo_ballena":   "res://assets/models/buildings/building_well_blue.gltf",
	"iglesia":        "res://assets/models/buildings/building_church_blue.gltf",
	"herreria":       "res://assets/models/buildings/building_blacksmith_blue.gltf"
}

const CROPS := {
	"sprout":  "res://assets/models/crops/waterplant_A.gltf",
	"growing": "res://assets/models/crops/waterplant_B.gltf",
	"mature":  "res://assets/models/crops/waterplant_C.gltf",
	"tall":    "res://assets/models/crops/trees_A_small.gltf"
}

const UNITS := {
	"caballero": "res://assets/models/units/Knight.glb",
	"arquero":   "res://assets/models/units/Rogue.glb",
	"mago":      "res://assets/models/units/Mage.glb",
	"esqueleto": "res://assets/models/units/Skeleton_Minion.glb",
	"goblin":    "res://assets/models/units/Skeleton_Rogue.glb"
}

const BOSSES := {
	"rey_esqueleto": "res://assets/models/bosses/Skeleton_Warrior.glb",
	"rey_goblin":    "res://assets/models/bosses/Barbarian.glb",
	"zombi_gigante": "res://assets/models/bosses/Skeleton_Mage.glb"
}

const ANIM_MAP := {
	"Idle":   "Idle",
	"Walk":   "Walking_A",
	"Run":    "Running_A",
	"Attack": "1H_Melee_Attack_Slice_Diagonal",
	"Cast":   "Spellcast_Shoot",
	"Shoot":  "2H_Ranged_Shoot",
	"Hit":    "Hit_A",
	"Die":    "Death_A"
}

var _cache: Dictionary = {}

func get_scene(path: String) -> PackedScene:
	if path == "":
		return null
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

func resolve_anim(ap: AnimationPlayer, logical: String) -> String:
	if ap == null:
		return ""
	var mapped: String = ANIM_MAP.get(logical, logical)
	if ap.has_animation(mapped):
		return mapped
	if ap.has_animation(logical):
		return logical
	return "Idle" if ap.has_animation("Idle") else ""

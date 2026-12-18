extends Node

# Authentic Villa Cosecha game rules ported to GDScript (zero legacy 2D assets!)
# Growth times are tuned for lively 3D isometric gameplay while preserving ratios & mechanics.

const CROPS := {
	"trigo":      {"name": "Trigo",       "cost": 4,  "sell": 8,  "time": 10.0, "yield": 2, "xp": 3,  "lvl": 1, "color": Color(0.95, 0.80, 0.24), "desc": "Grano clásico. Rápido y versátil."},
	"zanahoria":  {"name": "Zanahoria",   "cost": 8,  "sell": 15, "time": 15.0, "yield": 2, "xp": 5,  "lvl": 1, "color": Color(0.96, 0.50, 0.14), "desc": "Verdura crujiente de alto valor."},
	"girasol":    {"name": "Girasol",     "cost": 12, "sell": 22, "time": 20.0, "yield": 2, "xp": 7,  "lvl": 1, "color": Color(1.00, 0.88, 0.18), "desc": "+1 cosecha extra a parcelas vecinas."},
	"maiz":       {"name": "Maíz",        "cost": 16, "sell": 30, "time": 24.0, "yield": 2, "xp": 9,  "lvl": 2, "color": Color(0.96, 0.84, 0.22), "desc": "Cosecha dorada del valle."},
	"fresa":      {"name": "Fresa",       "cost": 26, "sell": 48, "time": 30.0, "yield": 2, "xp": 14, "lvl": 2, "color": Color(0.92, 0.20, 0.28), "desc": "Fruta dulce muy cotizada."},
	"lavanda":    {"name": "Lavanda",     "cost": 36, "sell": 68, "time": 36.0, "yield": 2, "xp": 18, "lvl": 3, "color": Color(0.68, 0.42, 0.96), "desc": "Flor aromática de lujo."},
	"calabaza":   {"name": "Calabaza",    "cost": 55, "sell": 115,"time": 42.0, "yield": 2, "xp": 26, "lvl": 3, "color": Color(0.98, 0.44, 0.10), "desc": "Crece x2 durante la noche."}
}

const BUILDINGS := {
	"torre_calabaza": {"name": "Cañón de Calabaza", "cost": 85,  "desc": "Dispara proyectiles explosivos a enemigos y Bosses.", "range": 14.0, "dmg": 26, "cd": 1.35, "hp": 240},
	"faro_magico":    {"name": "Faro Mágico",       "cost": 110, "desc": "Rompe la Armadura Ósea de Bosses y ralentiza oleadas.", "range": 15.0, "dmg": 18, "cd": 1.15, "hp": 220, "armor_break": true},
	"molino":         {"name": "Molino Harinero",   "cost": 130, "desc": "Genera +18 monedas pasivas cada 12s.", "income": 18, "cd": 12.0, "hp": 280},
	"panaderia":      {"name": "Panadería del Valle","cost": 160,"desc": "Genera +28 monedas y +5 XP cada 14s.", "income": 28, "cd": 14.0, "hp": 280},
	"pozo_ballena":   {"name": "Regadera Ballena",  "cost": 140, "desc": "Riega automáticamente todas las parcelas cercanas.", "auto_water": true, "hp": 300}
}

const TROOPS := {
	"caballero": {"name": "Caballero Defensor", "cost": 75,  "hp": 180, "dmg": 22, "range": 2.4, "speed": 4.4, "cd": 1.1, "anim": "Attack"},
	"arquero":   {"name": "Arquero Montaraz",   "cost": 85,  "hp": 120, "dmg": 24, "range": 10.5,"speed": 4.8, "cd": 1.0, "anim": "Shoot"},
	"mago":      {"name": "Mago del Valle",     "cost": 105, "hp": 110, "dmg": 34, "range": 11.5,"speed": 4.2, "cd": 1.3, "anim": "Cast"}
}

const BOSSES := [
	{
		"id": "rey_esqueleto",
		"name": "El Rey Esqueleto",
		"subtitle": "Monarca de Armadura Ósea",
		"hp": 650, "dmg": 32, "speed": 2.1, "scale": 1.85,
		"aura": Color(0.32, 0.88, 1.0),
		"reward_coins": 320, "reward_gems": 25, "reward_relic": "Espada del Rey Esqueleto"
	},
	{
		"id": "rey_goblin",
		"name": "El Rey Goblin",
		"subtitle": "Soberano del Bosque",
		"hp": 880, "dmg": 38, "speed": 2.35, "scale": 1.95,
		"aura": Color(1.0, 0.45, 0.14),
		"reward_coins": 450, "reward_gems": 30, "reward_relic": "Mazo del Rey Goblin"
	},
	{
		"id": "zombi_gigante",
		"name": "El Zombi Gigante",
		"subtitle": "Coloso de Piel Pétrea",
		"hp": 1150, "dmg": 46, "speed": 1.9, "scale": 2.1,
		"aura": Color(0.55, 1.0, 0.28),
		"reward_coins": 620, "reward_gems": 40, "reward_relic": "Gema del Pantano"
	}
]

const SEASONS := ["Primavera", "Verano", "Otoño", "Invierno"]

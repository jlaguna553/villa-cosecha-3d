class_name FarmHud
extends CanvasLayer

var world: Node
var stats_lbl: Label
var season_btn: Button
var quality_btn: Button
var mute_btn: Button
var tool_lbl: Label

var boss_panel: PanelContainer
var boss_lbl: Label
var boss_hp: ProgressBar
var toast_box: VBoxContainer

var modal_overlay: ColorRect
var modal_title: Label
var modal_body: VBoxContainer

var _build_cat: String = "farm" # farm, pens, factories, defense
var _fish_bar_val: float = 0.0
var _fish_dir: float = 1.0
var _fish_bar: ProgressBar = null
var _fishing_active: bool = false

func setup(w: Node) -> void:
	world = w
	_build_ui()
	GameState.state_changed.connect(_refresh)
	GameState.toast_pushed.connect(_push_toast)
	GameState.active_boss_changed.connect(_on_boss_changed)
	_refresh()
	_push_toast("Villa Cosecha 3D Completa: 27 cultivos, 12 mutaciones, 14 fábricas, pesca, mina, 8 tropas y 4 Bosses + Ballena.", Color(1.0, 0.88, 0.35))

func _build_ui() -> void:
	# ---- TOP HUD BAR ----
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 52
	top.add_theme_stylebox_override("panel", _style(Color(0.06, 0.10, 0.14, 0.92), Color(0.90, 0.72, 0.26, 0.82)))
	add_child(top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)

	stats_lbl = Label.new()
	stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_lbl.add_theme_font_size_override("font_size", 13)
	stats_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	hb.add_child(stats_lbl)

	season_btn = Button.new()
	season_btn.text = "🌸 Primavera"
	season_btn.add_theme_font_size_override("font_size", 11)
	season_btn.pressed.connect(func(): GameState.cycle_season())
	hb.add_child(season_btn)

	var time_b := Button.new()
	time_b.text = "☀ Día/Noche"
	time_b.add_theme_font_size_override("font_size", 11)
	time_b.pressed.connect(func(): world.cycle_day_night())
	hb.add_child(time_b)

	quality_btn = Button.new()
	quality_btn.text = "⚙ Alto"
	quality_btn.add_theme_font_size_override("font_size", 11)
	quality_btn.pressed.connect(_cycle_quality)
	hb.add_child(quality_btn)

	mute_btn = Button.new()
	mute_btn.text = "🔊"
	mute_btn.pressed.connect(func():
		AudioManager.muted = not AudioManager.muted
		mute_btn.text = "🔇" if AudioManager.muted else "🔊"
	)
	hb.add_child(mute_btn)

	# ---- SECOND ROW: ALL REAL VILLA COSECHA SYSTEM MENUS ----
	var nav := PanelContainer.new()
	nav.set_anchors_preset(Control.PRESET_TOP_WIDE)
	nav.offset_top = 54
	nav.offset_bottom = 96
	nav.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.13, 0.86), Color(0.38, 0.52, 0.68, 0.65)))
	add_child(nav)

	var nhb := HBoxContainer.new()
	nhb.add_theme_constant_override("separation", 5)
	nav.add_child(nhb)
	for spec in [
		["🌾 Semillas (27+12)", Callable(self, "_open_seeds_modal")],
		["🏗 Construir", Callable(self, "_open_build_modal")],
		["📦 Granero/Mercado", Callable(self, "_open_granero_modal")],
		["📋 Pedidos", Callable(self, "_open_orders_modal")],
		["🎣 Pesca", Callable(self, "_open_fishing_modal")],
		["⚒ Mina/Herrería", Callable(self, "_open_smith_modal")],
		["⚔ Combate/Bosses", Callable(self, "_open_combat_modal")],
		["🏆 Logros/Extras", Callable(self, "_open_extras_modal")]
	]:
		var b := Button.new()
		b.text = spec[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui")
			spec[1].call()
		)
		nhb.add_child(b)

	# ---- EPIC BOSS BAR ----
	boss_panel = PanelContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -270
	boss_panel.offset_right = 270
	boss_panel.offset_top = 102
	boss_panel.visible = false
	boss_panel.add_theme_stylebox_override("panel", _style(Color(0.18, 0.04, 0.14, 0.94), Color(1.0, 0.62, 0.18, 0.95)))
	add_child(boss_panel)
	var bv := VBoxContainer.new()
	boss_panel.add_child(bv)
	boss_lbl = Label.new()
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_font_size_override("font_size", 14)
	boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	bv.add_child(boss_lbl)
	boss_hp = ProgressBar.new()
	boss_hp.custom_minimum_size.y = 20
	bv.add_child(boss_hp)

	# ---- TOASTS ----
	toast_box = VBoxContainer.new()
	toast_box.position = Vector2(14, 106)
	toast_box.size = Vector2(450, 170)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

	# ---- BOTTOM ACTION DOCK (Tools + Spells + Boss Skills) ----
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -64
	bot.offset_bottom = -8
	bot.offset_left = 12
	bot.offset_right = -12
	bot.add_theme_stylebox_override("panel", _style(Color(0.06, 0.10, 0.15, 0.92), Color(0.85, 0.68, 0.26, 0.78)))
	add_child(bot)

	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 6)
	bot.add_child(bhb)

	tool_lbl = Label.new()
	tool_lbl.text = "Herramienta: Sembrar (Trigo)"
	tool_lbl.add_theme_font_size_override("font_size", 12)
	tool_lbl.add_theme_color_override("font_color", Color(0.62, 0.96, 0.72))
	bhb.add_child(tool_lbl)

	for tspec in [
		["🌱 Sembrar", "plant"],
		["💧 Regar", "water"],
		["🌿 Fertilizar", "fertilize"],
		["⛏ Arar ($15)", "plow"]
	]:
		var tb := Button.new()
		tb.text = tspec[0]
		tb.add_theme_font_size_override("font_size", 11)
		var tmode: String = tspec[1]
		tb.pressed.connect(func():
			GameState.active_tool = tmode
			_update_tool_label()
			AudioManager.play_sfx("ui")
		)
		bhb.add_child(tb)

	var sp_ton := Button.new(); sp_ton.text = "🧪 Tónico"; sp_ton.pressed.connect(func(): GameState.cast_spell("tonico")); bhb.add_child(sp_ton)
	var sp_fur := Button.new(); sp_fur.text = "🔥 Furia";  sp_fur.pressed.connect(func(): GameState.cast_spell("furia"));  bhb.add_child(sp_fur)
	var sp_hum := Button.new(); sp_hum.text = "💨 Humo";   sp_hum.pressed.connect(func(): GameState.cast_spell("humo"));   bhb.add_child(sp_hum)
	var sp_ice := Button.new(); sp_ice.text = "❄ Hielo ($45)"; sp_ice.pressed.connect(func(): world.cast_ice_freeze()); bhb.add_child(sp_ice)
	var sp_rck := Button.new(); sp_rck.text = "🚀 Cohete ($60)"; sp_rck.pressed.connect(func(): world.cast_rocket_barrage()); bhb.add_child(sp_rck)

	# ---- MODAL OVERLAY ----
	modal_overlay = ColorRect.new()
	modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.color = Color(0.02, 0.04, 0.08, 0.65)
	modal_overlay.visible = false
	add_child(modal_overlay)

	var mp := PanelContainer.new()
	mp.set_anchors_preset(Control.PRESET_CENTER)
	mp.offset_left = -360
	mp.offset_right = 360
	mp.offset_top = -260
	mp.offset_bottom = 260
	mp.add_theme_stylebox_override("panel", _style(Color(0.07, 0.11, 0.17, 0.97), Color(0.92, 0.74, 0.28, 0.90)))
	modal_overlay.add_child(mp)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	mp.add_child(mv)

	var hdr := HBoxContainer.new()
	mv.add_child(hdr)
	modal_title = Label.new()
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.add_theme_font_size_override("font_size", 17)
	modal_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	hdr.add_child(modal_title)

	var close_b := Button.new()
	close_b.text = "Cerrar [X]"
	close_b.pressed.connect(_close_modal)
	hdr.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(scroll)

	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation", 7)
	scroll.add_child(modal_body)

func _open_modal(title: String) -> void:
	_fishing_active = false
	_fish_bar = null
	modal_title.text = title
	for c in modal_body.get_children():
		c.queue_free()
	modal_overlay.visible = true

func _close_modal() -> void:
	_fishing_active = false
	_fish_bar = null
	modal_overlay.visible = false

func _update_tool_label() -> void:
	match GameState.active_tool:
		"plant": tool_lbl.text = "Sembrar: %s" % FarmData.get_item_name(GameState.selected_crop)
		"water": tool_lbl.text = "Regar (x2 velocidad)"
		"fertilize": tool_lbl.text = "Fertilizar (%d)" % GameState.fertilizer_stock
		"plow": tool_lbl.text = "Arar Parcela ($15)"
		"build": tool_lbl.text = "Construir: %s" % str(FarmData.BUILD.get(GameState.selected_building, {}).get("name", GameState.selected_building))

func _cycle_quality() -> void:
	var order := ["low", "medium", "high"]
	var nxt: String = order[(order.find(GameState.graphics_quality) + 1) % 3]
	GameState.set_quality(nxt)
	quality_btn.text = "⚙ " + nxt.capitalize()

func _refresh() -> void:
	stats_lbl.text = "VILLA COSECHA 3D • 💰 %d • 💎 %d • ⭐ Nv.%d (%d/%d XP) • 📦 %d/%d • 🏠 Casa Nv.%d • ☠ Oleada %d" % [
		GameState.coins, GameState.gems, GameState.level, GameState.xp, FarmData.xp_need(GameState.level),
		GameState.get_inv_total(), GameState.get_granero_cap(), GameState.casa_lvl, GameState.wave
	]
	season_btn.text = "🌸 " + GameState.get_season_name()
	_update_tool_label()

# ---- 3D BUILDING INSPECTOR (Clicked directly in the 3D Valley!) ----
func open_building_inspector(b: PlacedBuilding) -> void:
	AudioManager.play_sfx("ui")
	match b.building_type:
		"granero", "mercado": _open_granero_modal(); return
		"tablon": _open_orders_modal(); return
		"estanque": _open_fishing_modal(); return
		"herreria", "mina": _open_smith_modal(); return
		"cuartel": _open_combat_modal(); return
		"casa":
			_open_modal("Casa Principal (Nv.%d)" % GameState.casa_lvl)
			var info := Label.new()
			info.text = "Mejorar la Casa Principal desbloquea mayores límites de edificios y prestigio en Villa Cosecha."
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			modal_body.add_child(info)
			var uc := Button.new()
			uc.text = "Mejorar Casa a Nv.%d ($%d)" % [GameState.casa_lvl + 1, int(FarmData.CASA_COST[mini(GameState.casa_lvl, FarmData.CASA_COST.size() - 1)])]
			uc.pressed.connect(func(): GameState.upgrade_casa(); _close_modal())
			modal_body.add_child(uc)
			return

	_open_modal("%s  (Nivel %d / 6)" % [b.get_display_name(), b.level])
	if b.is_ready:
		var cb := Button.new()
		cb.text = "★ RECOLECTAR PRODUCCIÓN ★"
		cb.custom_minimum_size.y = 42
		cb.pressed.connect(func(): b.collect_output(); open_building_inspector(b))
		modal_body.add_child(cb)

	# Animal Pen Actions
	if FarmData.PENS.has(b.building_type):
		var p: Dictionary = FarmData.PENS[b.building_type]
		var pl := Label.new()
		pl.text = "Animales: %d • Alimento: %s • Produce: %s" % [b.animals, FarmData.get_item_name(str(p["feed"])), FarmData.get_item_name(str(p["out"]))]
		modal_body.add_child(pl)
		var fb := Button.new(); fb.text = "Alimentar Corral"; fb.pressed.connect(func(): b.feed_pen(); open_building_inspector(b)); modal_body.add_child(fb)
		var ab := Button.new(); ab.text = "Comprar Animal ($%d)" % int(p["aCost"]); ab.pressed.connect(func(): b.buy_animal(); open_building_inspector(b)); modal_body.add_child(ab)

	# 14 Production Machines -> Show ALL real recipes from villa-cosecha/js/data.js!
	if FarmData.MACHINES.has(b.building_type):
		var m: Dictionary = FarmData.MACHINES[b.building_type]
		var rl := Label.new()
		rl.text = "RECETAS DISPONIBLES:"
		rl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
		modal_body.add_child(rl)
		for rec in m.get("recipes", []):
			var r_dict: Dictionary = rec
			var ing_parts: Array[String] = []
			for ik in r_dict.get("in", {}).keys():
				ing_parts.append("%dx %s" % [int(r_dict["in"][ik]), FarmData.get_item_name(str(ik))])
			var rb := Button.new()
			rb.text = "Fabricar %s  [%s]" % [FarmData.get_item_name(str(r_dict["out"])), ", ".join(ing_parts)]
			rb.pressed.connect(func(): b.start_machine_recipe(r_dict); open_building_inspector(b))
			modal_body.add_child(rb)

	# Upgrade Building Lv 1..6
	var upb := Button.new()
	upb.text = "⬆ Mejorar %s a Nv.%d ($%d)" % [b.get_display_name(), b.level + 1, 120 * b.level * b.level]
	upb.pressed.connect(func(): b.upgrade_level(); open_building_inspector(b))
	modal_body.add_child(upb)

# ---- MODAL 1: ALL 27 CROPS + 12 HYBRID MUTATIONS ----
func _open_seeds_modal() -> void:
	_open_modal("Catálogo de Semillas (27 Cultivos + 12 Mutaciones Híbridas)")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	modal_body.add_child(grid)
	for cid in FarmData.CROPS.keys():
		var c: Dictionary = FarmData.CROPS[cid]
		var b := Button.new()
		b.text = "%s\n$%d • Nv.%d" % [str(c.get("name", cid)), int(c.get("cost", 4)), int(c.get("lvl", 1))]
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var k: String = str(cid)
		b.pressed.connect(func():
			GameState.active_tool = "plant"
			GameState.selected_crop = k
			_update_tool_label()
			_close_modal()
		)
		grid.add_child(b)

	var ml := Label.new()
	ml.text = "🧬 MUTACIONES HÍBRIDAS DESCUBIERTAS (%d / 12) — Planta dos cultivos compatibles juntos:" % GameState.discovered_muts.size()
	ml.add_theme_color_override("font_color", Color(0.92, 0.58, 1.0))
	modal_body.add_child(ml)
	for mid in FarmData.MUTS.keys():
		var m: Dictionary = FarmData.MUTS[mid]
		var pair: Array = m.get("from", [])
		var unlocked := GameState.discovered_muts.has(mid)
		var l := Label.new()
		l.text = "%s %s (%s + %s)" % ["✓" if unlocked else "🔒", str(m["name"]), FarmData.get_item_name(str(pair[0])), FarmData.get_item_name(str(pair[1]))]
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65) if unlocked else Color(0.68, 0.72, 0.80))
		modal_body.add_child(l)

# ---- MODAL 2: FULL BUILDING CATALOG + LAND EXPANSION ----
func _open_build_modal() -> void:
	_open_modal("Construir Edificios, Árboles, Corrales, 14 Fábricas y Defensas")
	var tabs := HBoxContainer.new()
	modal_body.add_child(tabs)
	for spec in [["🌳 Árboles/Granja", "farm"], ["🐄 Corrales (4)", "pens"], ["🏭 Fábricas (14)", "factories"], ["🛡 Defensas", "defense"]]:
		var tb := Button.new()
		tb.text = spec[0]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cat: String = spec[1]
		tb.pressed.connect(func(): _build_cat = cat; _open_build_modal())
		tabs.add_child(tb)

	var exp_b := Button.new()
	exp_b.text = "🪧 Expandir Terreno del Valle (Expansión #%d — $%d)" % [GameState.land_expansions + 1, int(FarmData.EXPAND_COST[mini(GameState.land_expansions, FarmData.EXPAND_COST.size() - 1)])]
	exp_b.pressed.connect(func(): GameState.expand_land(); _open_build_modal())
	modal_body.add_child(exp_b)

	var keys: Array[String] = []
	match _build_cat:
		"farm":
			for t in FarmData.TREES.keys(): keys.append(str(t))
			keys.append_array(["aspersor", "colmena", "regadera_ballena"])
		"pens":
			for p in FarmData.PENS.keys(): keys.append(str(p))
		"factories":
			for m in FarmData.MACHINES.keys(): keys.append(str(m))
		"defense":
			keys.append_array(["muro", "canon", "faro", "trampa", "caseta"])

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	modal_body.add_child(grid)
	for bk in keys:
		var info: Dictionary = FarmData.BUILD.get(bk, {"name": bk.capitalize(), "cost": 95})
		var b := Button.new()
		b.text = "%s\n$%d" % [str(info.get("name", bk.capitalize())), int(info.get("cost", 95))]
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var chosen: String = bk
		b.pressed.connect(func():
			GameState.active_tool = "build"
			GameState.selected_building = chosen
			_update_tool_label()
			GameState.push_toast("Haz clic en el terreno 3D para colocar: " + str(info.get("name", chosen)), Color(0.55, 0.92, 1.0))
			_close_modal()
		)
		grid.add_child(b)

# ---- MODAL 3: GRANERO & MERCADO (173+ ITEMS) ----
func _open_granero_modal() -> void:
	_open_modal("Granero y Mercado (%d / %d) • Nv.%d" % [GameState.get_inv_total(), GameState.get_granero_cap(), GameState.granero_lvl])
	var top_hb := HBoxContainer.new()
	modal_body.add_child(top_hb)
	var sell_all := Button.new()
	sell_all.text = "💰 Vender Todo"
	sell_all.pressed.connect(func(): GameState.sell_all_harvest(); _open_granero_modal())
	top_hb.add_child(sell_all)
	var up_g := Button.new()
	up_g.text = "⬆ Mejorar Granero ($%d)" % int(FarmData.GRANERO_UP_COST[mini(GameState.granero_lvl, FarmData.GRANERO_UP_COST.size() - 1)])
	up_g.pressed.connect(func(): GameState.upgrade_granero(); _open_granero_modal())
	top_hb.add_child(up_g)

	if GameState.inv.is_empty():
		var e := Label.new(); e.text = "Tu Granero está vacío. ¡Cosecha tus parcelas o fábricas!"; modal_body.add_child(e)
	else:
		for iid in GameState.inv.keys():
			var qty := int(GameState.inv[iid])
			var row := HBoxContainer.new()
			modal_body.add_child(row)
			var l := Label.new()
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.text = "%s x%d  ($%d c/u)" % [FarmData.get_item_name(str(iid)), qty, FarmData.get_item_price(str(iid))]
			row.add_child(l)
			var sb := Button.new()
			sb.text = "Vender 1"
			var item_k: String = str(iid)
			sb.pressed.connect(func(): GameState.sell_item(item_k, 1); _open_granero_modal())
			row.add_child(sb)

# ---- MODAL 4: TABLÓN DE PEDIDOS ----
func _open_orders_modal() -> void:
	_open_modal("Tablón de Pedidos de Aldeanos (Completados: %d)" % int(GameState.stats["orders"]))
	for i in range(GameState.orders.size()):
		var o: Dictionary = GameState.orders[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color(0.09, 0.13, 0.20, 0.94), Color(0.85, 0.68, 0.26, 0.7)))
		modal_body.add_child(card)
		var hb := HBoxContainer.new()
		card.add_child(hb)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text = "%s pide: %d x %s\nRecompensa: +%d Monedas, +%d XP%s" % [
			o["npc"], int(o["qty"]), FarmData.get_item_name(str(o["item"])), int(o["coins"]), int(o["xp"]),
			(" +1 💎" if int(o["gems"]) > 0 else "")
		]
		hb.add_child(l)
		var b := Button.new()
		b.text = "Entregar"
		var idx := i
		b.pressed.connect(func(): GameState.fulfill_order(idx); _open_orders_modal())
		hb.add_child(b)
	var ref_b := Button.new(); ref_b.text = "🔄 Nuevos Pedidos"; ref_b.pressed.connect(func(): GameState.refresh_orders(); _open_orders_modal()); modal_body.add_child(ref_b)

# ---- MODAL 5: ESTANQUE DE PESCA (7 REAL FISH MINIGAME!) ----
func _open_fishing_modal() -> void:
	_open_modal("Estanque de Pesca de Villa Cosecha (7 Especies)")
	var info := Label.new()
	info.text = "Pulsa '¡PESCAR!' cuando la barra esté en la zona central (40%–65%) para atrapar peces raros o el Pez Dorado (+2 💎)."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(info)

	_fish_bar = ProgressBar.new()
	_fish_bar.max_value = 100.0
	_fish_bar.value = 50.0
	_fish_bar.custom_minimum_size.y = 28
	modal_body.add_child(_fish_bar)
	_fishing_active = true

	var catch_b := Button.new()
	catch_b.text = "🎣 ¡PESCAR AHORA!"
	catch_b.custom_minimum_size.y = 44
	catch_b.pressed.connect(func():
		var v := _fish_bar.value
		if v >= 35.0 and v <= 68.0:
			var f_idx := randi() % FarmData.FISH.size()
			if absf(v - 52.0) < 5.0:
				f_idx = FarmData.FISH.size() - 1 # Pez Dorado!
			var fish: Dictionary = FarmData.FISH[f_idx]
			GameState.add_item(str(fish["id"]), 1)
			GameState.add_xp(12)
			if fish.has("gems"):
				GameState.add_gems(int(fish["gems"]))
			AudioManager.play_sfx("fanfare")
			GameState.push_toast("🎣 ¡Atrapaste: %s!" % str(fish["name"]), Color(0.45, 0.95, 1.0))
		else:
			AudioManager.play_sfx("hit")
			GameState.push_toast("Se escapó el pez. ¡Intenta en la zona central!", Color(1.0, 0.58, 0.35))
	)
	modal_body.add_child(catch_b)

# ---- MODAL 6: MINA, 5 ARMAS DE HERRERÍA Y 3 HECHIZOS ----
func _open_smith_modal() -> void:
	_open_modal("Mina de Minerales, Herrería (5 Armas) y Alquimia (3 Hechizos)")
	var mine_b := Button.new()
	mine_b.text = "⛏ Extraer Minerales (Hierro / Cobre / Plata / Titanio)"
	mine_b.custom_minimum_size.y = 40
	mine_b.pressed.connect(func():
		var ores := ["hierro", "cobre", "plata", "titanio"]
		var picked: String = ores[randi() % ores.size()]
		GameState.add_item(picked, 2)
		GameState.add_xp(8)
		AudioManager.play_sfx("build")
		GameState.push_toast("⛏ Extraído: 2x %s" % FarmData.get_item_name(picked), Color(0.65, 0.88, 1.0))
	)
	modal_body.add_child(mine_b)

	var wl := Label.new(); wl.text = "⚔ ARMAS DE HERRERÍA (Multiplican tu daño de clic en combate):"; wl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35)); modal_body.add_child(wl)
	for i in range(FarmData.WEAPONS.size()):
		var w: Dictionary = FarmData.WEAPONS[i]
		var owned := GameState.weapon_idx >= i
		var wb := Button.new()
		wb.text = "%s — Daño x%.1f  %s" % [str(w["name"]), float(w["dmg"]), ("✓ EQUIPADA" if GameState.weapon_idx == i else ("(Desbloqueada)" if owned else "Forjar $%d" % int(w["cost"])))]
		var idx := i
		wb.pressed.connect(func():
			if owned:
				GameState.weapon_idx = idx
				GameState.state_changed.emit()
			elif GameState.spend_coins(int(w["cost"])):
				GameState.weapon_idx = idx
				AudioManager.play_sfx("fanfare")
				GameState.push_toast("⚔ ¡Forjaste: %s!" % str(w["name"]), Color(1.0, 0.86, 0.25))
			_open_smith_modal()
		)
		modal_body.add_child(wb)

	var sl := Label.new(); sl.text = "🧪 FABRICAR HECHIZOS DE COMBATE:"; sl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0)); modal_body.add_child(sl)
	for sid in FarmData.SPELLS.keys():
		var sp: Dictionary = FarmData.SPELLS[sid]
		var sb := Button.new()
		sb.text = "Fabricar %s (Tienes: %d) — $%d  [%s]" % [str(sp["name"]), int(GameState.spells_stock.get(sid, 0)), int(sp["coins"]), str(sp["desc"])]
		var sk: String = str(sid)
		sb.pressed.connect(func():
			if GameState.spend_coins(int(sp["coins"])):
				GameState.spells_stock[sk] = int(GameState.spells_stock.get(sk, 0)) + 1
				AudioManager.play_sfx("water")
				_open_smith_modal()
		)
		modal_body.add_child(sb)

# ---- MODAL 7: CUARTEL (8 TROPAS), 4 BOSSES Y BALLENA ENCALLADA ----
func _open_combat_modal() -> void:
	_open_modal("Cuartel (8 Tropas), 4 Bosses Semanales y Ballena Encallada")
	var bl := Label.new(); bl.text = "☠ INVOCAR BOSSES REALES DE VILLA COSECHA (Oleada %d):" % GameState.wave; bl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35)); modal_body.add_child(bl)
	var bgrid := GridContainer.new(); bgrid.columns = 2; modal_body.add_child(bgrid)
	for i in range(FarmData.BOSSES.size()):
		var bd: Dictionary = FarmData.BOSSES[i]
		var bb := Button.new()
		bb.text = "☠ %s\n%s" % [str(bd["name"]), str(bd["subtitle"])]
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bi := i
		bb.pressed.connect(func(): world.spawn_wave(bi); _close_modal())
		bgrid.add_child(bb)

	var whale_b := Button.new()
	whale_b.text = "🐳 Evento Cooperativo: La Ballena Encallada (%d%% / 100%%) — Aportar Comida ($40)" % GameState.whale_progress
	whale_b.pressed.connect(func(): GameState.feed_stranded_whale(); _open_combat_modal())
	modal_body.add_child(whale_b)

	var tl := Label.new(); tl.text = "🛡 RECLUTAR LAS 8 TROPAS REALES:"; tl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0)); modal_body.add_child(tl)
	var tgrid := GridContainer.new(); tgrid.columns = 4; modal_body.add_child(tgrid)
	for tid in FarmData.TROOPS.keys():
		var td: Dictionary = FarmData.TROOPS[tid]
		var tb := Button.new()
		tb.text = "%s\n$%d" % [str(td.get("name", tid)), int(td.get("cost", 80))]
		tb.add_theme_font_size_override("font_size", 10)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tk: String = str(tid)
		tb.pressed.connect(func(): world.spawn_troop(tk, Vector3(randf_range(6.5, 9.5), 0.2, randf_range(-3.0, 3.0)), false))
		tgrid.add_child(tb)

# ---- MODAL 8: LOGROS, TALENTOS, 240 GUARDIANES, RULETA, HIPÓDROMO Y GUARDADO ----
func _open_extras_modal() -> void:
	_open_modal("Logros, Talentos, 240 Guardianes, Ruleta, Hipódromo y Guardado")

	# Daily Spin Wheel
	var spin_b := Button.new()
	spin_b.text = "🎡 Ruleta Diaria de Villa Cosecha"
	spin_b.pressed.connect(func():
		var r := randi() % 4
		if r == 0: GameState.add_coins(120); GameState.push_toast("🎡 ¡Ruleta: +120 Monedas!", Color(1.0, 0.88, 0.25))
		elif r == 1: GameState.add_gems(5); GameState.push_toast("🎡 ¡Ruleta: +5 Gemas 💎!", Color(0.45, 0.95, 1.0))
		elif r == 2: GameState.fertilizer_stock += 3; GameState.push_toast("🎡 ¡Ruleta: +3 Fertilizantes!", Color(0.45, 1.0, 0.55))
		else: GameState.add_xp(45); GameState.push_toast("🎡 ¡Ruleta: +45 XP!", Color(0.92, 0.65, 1.0))
		AudioManager.play_sfx("fanfare")
	)
	modal_body.add_child(spin_b)

	# 240 Guardians Daily Seal
	var daily_id := int(Time.get_unix_time_from_system() / 86400.0) % 240
	var g := FarmData.get_guardian(daily_id)
	var gb := Button.new()
	gb.text = "🦊 Libro de 240 Guardianes — Hoy: %s (Sellos: %d/240) [Reclamar Sello]" % [g["name"], GameState.guardian_seals.size()]
	gb.pressed.connect(func():
		if not GameState.guardian_seals.has(daily_id):
			GameState.guardian_seals.append(daily_id)
			GameState.add_gems(4)
			AudioManager.play_sfx("fanfare")
			GameState.push_toast("🦊 ¡Sello obtenido: %s (+4 💎)!" % g["relic"], Color(0.55, 0.95, 1.0))
		else:
			GameState.push_toast("Ya reclamaste el sello del Guardián de hoy.", Color(0.85, 0.85, 0.9))
		_open_extras_modal()
	)
	modal_body.add_child(gb)

	# Horse Racing Mini-Event
	var hb := Button.new()
	hb.text = "🐎 Hipódromo de Villa Cosecha — Carrera ($30 apuesta • Victorias: %d)" % GameState.horse_wins
	hb.pressed.connect(func():
		if GameState.spend_coins(30):
			if randf() < 0.55:
				GameState.horse_wins += 1
				GameState.add_coins(90)
				AudioManager.play_sfx("fanfare")
				GameState.push_toast("🐎 ¡Tu caballo ganó la carrera! +90 Monedas.", Color(1.0, 0.88, 0.25))
			else:
				AudioManager.play_sfx("hit")
				GameState.push_toast("🐎 Tu caballo quedó 2° lugar. ¡Intenta de nuevo!", Color(1.0, 0.65, 0.35))
			_open_extras_modal()
	)
	modal_body.add_child(hb)

	# 3 Talent Branches
	var tl := Label.new(); tl.text = "🌟 ÁRBOL DE TALENTOS:"; tl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35)); modal_body.add_child(tl)
	var thb := HBoxContainer.new(); modal_body.add_child(thb)
	for br in ["agronomo", "industrial", "comandante"]:
		var b := Button.new()
		b.text = "%s Nv.%d ($%d)" % [br.capitalize(), int(GameState.talents[br]), 120 * (int(GameState.talents[br]) + 1)]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bk: String = br
		b.pressed.connect(func(): GameState.buy_talent(bk); _open_extras_modal())
		thb.add_child(b)

	# 7 Achievements with 3 Gem Tiers
	var al := Label.new(); al.text = "🏆 LOGROS Y RECOMPENSAS DE GEMAS:"; al.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0)); modal_body.add_child(al)
	for ach in FarmData.ACHIEVEMENTS:
		var stat_val := int(GameState.stats.get(str(ach["stat"]), 0))
		var tiers: Array = ach["tiers"]
		var row := HBoxContainer.new(); modal_body.add_child(row)
		var l := Label.new(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text = "%s (%d / %d)" % [str(ach["name"]), stat_val, int(tiers[0])]
		row.add_child(l)
		for ti in range(tiers.size()):
			var key := "%s_%d" % [str(ach["id"]), ti]
			var done := GameState.claimed_achievements.has(key)
			var ready := (not done) and stat_val >= int(tiers[ti])
			var cb := Button.new()
			cb.text = "✓" if done else ("+%d💎" % int(FarmData.ACH_GEMS[ti]))
			cb.disabled = not ready
			var aid: String = str(ach["id"])
			var t_idx := ti
			cb.pressed.connect(func(): GameState.claim_achievement(aid, t_idx); _open_extras_modal())
			row.add_child(cb)

	# Save Status
	var save_l := Label.new()
	save_l.text = "💾 Guardado automático activo (formato compatible villa_cosecha_v1 • Reliquias: %d)" % GameState.relics.size()
	save_l.add_theme_font_size_override("font_size", 11)
	save_l.add_theme_color_override("font_color", Color(0.65, 0.92, 0.72))
	modal_body.add_child(save_l)

func _on_boss_changed(boss: Node) -> void:
	if boss == null or not is_instance_valid(boss):
		boss_panel.visible = false
	else:
		var b := boss as WaveEnemy
		boss_panel.visible = true
		boss_hp.max_value = b.max_hp
		boss_hp.value = b.hp
		_update_boss_lbl(b)

func _update_boss_lbl(b: WaveEnemy) -> void:
	var arm := " • 🛡 Armadura: %d" % b.armor if b.armor > 0 else " • ⚡ ARMADURA ROTA (x2)"
	boss_lbl.text = "☠ %s — %s [Fase %d]%s  (%d/%d HP)" % [b.display_name, b.subtitle, b.boss_phase, arm, b.hp, b.max_hp]

func _process(delta: float) -> void:
	if GameState.active_boss != null and is_instance_valid(GameState.active_boss) and GameState.active_boss is WaveEnemy:
		var b := GameState.active_boss as WaveEnemy
		boss_hp.value = b.hp
		_update_boss_lbl(b)
	if _fishing_active and _fish_bar != null:
		_fish_bar_val += _fish_dir * delta * 95.0
		if _fish_bar_val >= 100.0: _fish_bar_val = 100.0; _fish_dir = -1.0
		elif _fish_bar_val <= 0.0: _fish_bar_val = 0.0; _fish_dir = 1.0
		_fish_bar.value = _fish_bar_val

func _push_toast(msg: String, col: Color) -> void:
	var l := Label.new()
	l.text = "• " + msg
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	toast_box.add_child(l)
	var tw := create_tween()
	tw.tween_interval(4.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

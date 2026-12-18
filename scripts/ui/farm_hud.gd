class_name FarmHud
extends CanvasLayer

var world: Node
var stats_lbl: Label
var boss_panel: PanelContainer
var boss_lbl: Label
var boss_hp: ProgressBar
var toast_box: VBoxContainer
var tool_lbl: Label
var quality_btn: Button

func setup(w: Node) -> void:
	world = w
	_build_ui()
	GameState.state_changed.connect(_refresh)
	GameState.toast_pushed.connect(_push_toast)
	GameState.active_boss_changed.connect(_on_boss_changed)
	_refresh()
	_push_toast("¡Bienvenido a Villa Cosecha 3D! Haz clic en las parcelas para sembrar, regar y cosechar.", Color(1.0, 0.88, 0.35))

func _build_ui() -> void:
	# ---- TOP BAR ----
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 56
	top.add_theme_stylebox_override("panel", _style(Color(0.06, 0.10, 0.14, 0.90), Color(0.90, 0.72, 0.26, 0.80)))
	add_child(top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	top.add_child(hb)

	stats_lbl = Label.new()
	stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_lbl.add_theme_font_size_override("font_size", 14)
	stats_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.60))
	hb.add_child(stats_lbl)

	var sell_b := Button.new()
	sell_b.text = "💰 Vender Cosechas"
	sell_b.pressed.connect(func(): GameState.sell_all_harvest())
	hb.add_child(sell_b)

	var wave_b := Button.new()
	wave_b.text = "⚔ Oleada"
	wave_b.pressed.connect(func(): world.spawn_wave(false))
	hb.add_child(wave_b)

	var boss_b := Button.new()
	boss_b.text = "☠ Invocar BOSS"
	boss_b.pressed.connect(func(): world.spawn_wave(true))
	hb.add_child(boss_b)

	var time_b := Button.new()
	time_b.text = "☀ Día/Noche"
	time_b.pressed.connect(func(): world.cycle_day_night())
	hb.add_child(time_b)

	quality_btn = Button.new()
	quality_btn.text = "⚙ Alto"
	quality_btn.pressed.connect(_cycle_quality)
	hb.add_child(quality_btn)

	# ---- EPIC BOSS BAR (TOP-CENTER) ----
	boss_panel = PanelContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -260
	boss_panel.offset_right = 260
	boss_panel.offset_top = 64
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
	toast_box.position = Vector2(14, 68)
	toast_box.size = Vector2(440, 170)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

	# ---- BOTTOM ACTION DOCK (Crops, Buildings, Troops) ----
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -114
	bot.offset_bottom = -8
	bot.offset_left = 12
	bot.offset_right = -12
	bot.add_theme_stylebox_override("panel", _style(Color(0.06, 0.10, 0.15, 0.92), Color(0.85, 0.68, 0.26, 0.78)))
	add_child(bot)

	var bv_dock := VBoxContainer.new()
	bv_dock.add_theme_constant_override("separation", 5)
	bot.add_child(bv_dock)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 5)
	bv_dock.add_child(row1)

	tool_lbl = Label.new()
	tool_lbl.text = "Modo: Sembrar (Trigo)"
	tool_lbl.add_theme_font_size_override("font_size", 12)
	tool_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 0.72))
	row1.add_child(tool_lbl)

	for cid in ["trigo", "zanahoria", "girasol", "maiz", "fresa", "lavanda", "calabaza"]:
		var c: Dictionary = FarmData.CROPS[cid]
		var b := Button.new()
		b.text = "%s (%d$)" % [c["name"], int(c["cost"])]
		b.add_theme_font_size_override("font_size", 11)
		var k: String = cid
		b.pressed.connect(func():
			GameState.active_tool = "plant"
			GameState.selected_crop = k
			tool_lbl.text = "Sembrar: %s" % FarmData.CROPS[k]["name"]
			AudioManager.play_sfx("ui")
		)
		row1.add_child(b)

	var water_b := Button.new()
	water_b.text = "💧 Regar (x2)"
	water_b.pressed.connect(func():
		GameState.active_tool = "water"
		tool_lbl.text = "Modo: Regadera (x2 velocidad)"
		AudioManager.play_sfx("ui")
	)
	row1.add_child(water_b)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	bv_dock.add_child(row2)

	for bid in ["torre_calabaza", "faro_magico", "molino", "panaderia", "pozo_ballena"]:
		var bd: Dictionary = FarmData.BUILDINGS[bid]
		var b := Button.new()
		b.text = "🏗 %s (%d$)" % [bd["name"], int(bd["cost"])]
		b.add_theme_font_size_override("font_size", 11)
		var bk: String = bid
		b.pressed.connect(func():
			GameState.active_tool = "build"
			GameState.selected_building = bk
			tool_lbl.text = "Construir: %s (clic en terreno)" % FarmData.BUILDINGS[bk]["name"]
			AudioManager.play_sfx("ui")
		)
		row2.add_child(b)

	for tid in ["caballero", "arquero", "mago"]:
		var td: Dictionary = FarmData.TROOPS[tid]
		var b := Button.new()
		b.text = "🛡 +%s (%d$)" % [str(td["name"]).split(" ")[0], int(td["cost"])]
		b.add_theme_font_size_override("font_size", 11)
		var tk: String = tid
		b.pressed.connect(func():
			world.spawn_troop(tk, Vector3(randf_range(6.5, 9.5), 0.2, randf_range(-3.0, 3.0)), false)
		)
		row2.add_child(b)

func _cycle_quality() -> void:
	var order := ["low", "medium", "high"]
	var nxt: String = order[(order.find(GameState.graphics_quality) + 1) % 3]
	GameState.set_quality(nxt)
	quality_btn.text = "⚙ " + nxt.capitalize()

func _refresh() -> void:
	var inv_total := 0
	for q in GameState.inventory.values():
		inv_total += int(q)
	stats_lbl.text = "VILLA COSECHA 3D  •  💰 %d  •  💎 %d  •  ⭐ Nv.%d (%d/%d XP)  •  🌾 Granero: %d  •  ☠ Oleada %d" % [
		GameState.coins, GameState.gems, GameState.level, GameState.xp, GameState.xp_next, inv_total, GameState.wave
	]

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

func _process(_delta: float) -> void:
	if GameState.active_boss != null and is_instance_valid(GameState.active_boss) and GameState.active_boss is WaveEnemy:
		var b := GameState.active_boss as WaveEnemy
		boss_hp.value = b.hp
		_update_boss_lbl(b)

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

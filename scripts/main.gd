extends Control
# Builds the landscape HUD and connects it to the game and the 3D world.

const Data = preload("res://scripts/data.gd")
const L = preload("res://scripts/lang.gd")
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Overlay = preload("res://scripts/overlay.gd")
const Sfx = preload("res://scripts/sfx.gd")
const SPLASH_LOGO = preload("res://assets/splash_logo.png")
const SPLASH_COLOR = Color("#10241a")

const GOLD = Color("#f2c14e")
const CREAM = Color("#fff3d6")
const BROWN = Color("#4a2410")
const GREEN = Color(0.04, 0.22, 0.16, 0.94)

var test_mode = false
var game
var world
var overlay
var sfx
var hud
var money_label
var info_label
var goal_label
var day_bar
var sound_button
var cook_bar
var cook_buttons = {}
var top_buttons = {}
var toast_label
var wedding_button
var drawer
var drawer_tabs = {}
var list
var scroll
var tab = "upgrades"
var updaters = []
var modal
var toast_time = 0.0
var ui_time = 0.0
var reset_armed = 0.0


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game = Game.new()
	if test_mode:
		game.no_save = true
	else:
		game.load_game()
	if test_mode:
		game.lang = "en"
	if game.lang == "":
		game.lang = L.chosen
	L.code = game.lang if game.lang != "" else "en"
	sfx = Sfx.new()
	add_child(sfx)
	sfx.enabled = game.sound_on
	world = World.new()
	world.game = game
	add_child(world)
	overlay = Overlay.new()
	overlay.game = game
	overlay.world = world
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	_build_hud()
	game.toast.connect(_show_toast)
	game.sound.connect(sfx.play)
	game.changed.connect(_on_changed, CONNECT_DEFERRED)
	game.expanded.connect(_on_expanded)
	game.day_over.connect(_show_summary, CONNECT_DEFERRED)
	add_child(game)
	_on_changed()
	get_tree().quit_on_go_back = false
	if game.lang == "":
		_show_language()
	else:
		_show_intro()
	if not test_mode:
		_show_splash()


# The studio logo, matching the boot splash, then a fade into the game.
func _show_splash():
	var layer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var back = ColorRect.new()
	back.color = SPLASH_COLOR
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var logo = TextureRect.new()
	logo.texture = SPLASH_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(logo)
	var tween = create_tween()
	tween.tween_interval(1.8)
	tween.tween_property(back, "modulate:a", 0.0, 0.5)
	tween.tween_callback(layer.queue_free)


func _process(delta):
	if game == null:
		return
	game.paused = modal != null or drawer.visible or world.showing()
	sfx.loop("street", true)
	sfx.loop("boil", not game.paused and game.cooking_count() > 0)
	sfx.loop("rain", game.event.get("type", "") == "rain")
	hud.visible = not world.showing() and modal == null
	toast_time -= delta
	toast_label.visible = toast_time > 0.0
	reset_armed -= delta
	ui_time -= delta
	if ui_time <= 0.0:
		ui_time = 0.1
		_refresh()


func _notification(what):
	if game == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		game.save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if drawer.visible:
			_close_drawer()
		else:
			game.save_game()
			get_tree().quit()


# ---------- building blocks ----------

func _style(color, radius = 16, margin = 10, border = 0, edge = GOLD, shade = 0):
	var sb = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.set_border_width_all(border)
	sb.border_color = edge
	if shade > 0:
		sb.shadow_size = shade
		sb.shadow_offset = Vector2(0, shade * 0.6)
		sb.shadow_color = Color(0, 0, 0, 0.35)
	return sb


func _label(content, fs, color = Color.WHITE):
	var l = Label.new()
	l.text = content
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	return l


func _button(content, color, fs = 24):
	var b = Button.new()
	b.text = content
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.0, 0.8))
	b.add_theme_constant_override("outline_size", 5)
	_paint(b, color)
	return b


func _paint(b, color):
	b.add_theme_stylebox_override("normal", _style(color, 20, 8, 3, GOLD, 6))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.06), 20, 8, 3, GOLD, 6))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.25), 20, 8, 3, GOLD.darkened(0.2), 1))
	b.add_theme_stylebox_override("disabled", _style(Color(0.30, 0.27, 0.24, 0.94), 20, 8, 2, Color(0.55, 0.47, 0.32), 3))


func _place(node, preset, left, top, right, bottom):
	node.set_anchors_preset(preset)
	node.offset_left = left
	node.offset_top = top
	node.offset_right = right
	node.offset_bottom = bottom


func _side_margins():
	# Keeps buttons clear of notches and punch-hole cameras.
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe = DisplayServer.get_display_safe_area()
	var win = DisplayServer.window_get_size()
	if win.x <= 0:
		return Vector2.ZERO
	var k = get_viewport_rect().size.x / win.x
	var left = maxf(0.0, safe.position.x * k)
	var right = maxf(0.0, (win.x - safe.end.x) * k)
	return Vector2(minf(left, 90.0), minf(right, 90.0))


func _build_hud():
	var margins = _side_margins()
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hud, Control.PRESET_FULL_RECT, margins.x, 0, -margins.y, 0)
	add_child(hud)

	# money
	var purse = PanelContainer.new()
	purse.add_theme_stylebox_override("panel", _style(GREEN, 22, 10, 3, GOLD, 6))
	_place(purse, Control.PRESET_TOP_LEFT, 12, 10, 330, 94)
	hud.add_child(purse)
	var purse_row = HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 10)
	purse.add_child(purse_row)
	var coin = _label("₹", 34, BROWN)
	coin.add_theme_stylebox_override("normal", _style(GOLD, 30, 0, 4, Color("#fff0b3")))
	coin.custom_minimum_size = Vector2(58, 58)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	purse_row.add_child(coin)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	purse_row.add_child(box)
	money_label = _label("", 36, Color("#ffe066"))
	box.add_child(money_label)
	info_label = _label("", 17, Color("#c3fae8"))
	box.add_child(info_label)

	# day goal
	var goal = PanelContainer.new()
	goal.add_theme_stylebox_override("panel", _style(GREEN, 22, 10, 3, GOLD, 6))
	_place(goal, Control.PRESET_CENTER_TOP, -200, 10, 200, 70)
	hud.add_child(goal)
	var goal_box = VBoxContainer.new()
	goal_box.add_theme_constant_override("separation", 4)
	goal.add_child(goal_box)
	goal_label = _label("", 20)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_box.add_child(goal_label)
	day_bar = ProgressBar.new()
	day_bar.max_value = 1.0
	day_bar.step = 0.001
	day_bar.show_percentage = false
	day_bar.custom_minimum_size = Vector2(0, 10)
	day_bar.add_theme_stylebox_override("background", _style(Color(1, 1, 1, 0.2), 5, 0))
	day_bar.add_theme_stylebox_override("fill", _style(GOLD, 5, 0))
	goal_box.add_child(day_bar)

	# top right buttons
	var top = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 8)
	_place(top, Control.PRESET_TOP_RIGHT, -440, 10, -10, 80)
	hud.add_child(top)
	for t in [["upgrades", "Upgrades"], ["grow", "Grow"]]:
		var b = _button(L.t(t[1]), Color("#b83b14") if t[0] == "upgrades" else Color("#0b7a4b"), 22)
		b.custom_minimum_size = Vector2(120, 70)
		b.pressed.connect(_open_drawer.bind(t[0]))
		top.add_child(b)
		top_buttons[t[0]] = b
	sound_button = _button("", Color("#2b6b55"), 22)
	sound_button.custom_minimum_size = Vector2(82, 70)
	sound_button.pressed.connect(_toggle_sound)
	top.add_child(sound_button)
	cook_bar = HBoxContainer.new()
	cook_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cook_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	cook_bar.add_theme_constant_override("separation", 8)
	_place(cook_bar, Control.PRESET_BOTTOM_WIDE, 10, -106, -10, -8)
	hud.add_child(cook_bar)

	toast_label = _label("", 23)
	toast_label.add_theme_stylebox_override("normal", _style(Color(0.29, 0.14, 0.06, 0.94), 24, 12, 3, GOLD, 6))
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(toast_label, Control.PRESET_CENTER_TOP, -330, 80, 330, 80)
	hud.add_child(toast_label)

	wedding_button = _button("", Color("#a61e4d"), 20)
	_place(wedding_button, Control.PRESET_TOP_LEFT, 12, 100, 300, 176)
	wedding_button.visible = false
	wedding_button.pressed.connect(game.deliver_wedding)
	hud.add_child(wedding_button)

	_build_drawer()


func _build_drawer():
	drawer = PanelContainer.new()
	drawer.add_theme_stylebox_override("panel", _style(Color(0.04, 0.2, 0.15, 0.98), 0, 14, 4, GOLD, 12))
	_place(drawer, Control.PRESET_RIGHT_WIDE, -600, 0, 0, 0)
	drawer.visible = false
	add_child(drawer)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	drawer.add_child(box)
	var heading = _label(L.t("★ കട നവീകരണം ★"), 30, GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	for t in [["upgrades", "Upgrades"], ["grow", "Grow"]]:
		var b = _button(L.t(t[1]), Color("#2b6b55"), 26)
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_open_drawer.bind(t[0]))
		head.add_child(b)
		drawer_tabs[t[0]] = b
	var close = _button("×", Color("#c92a2a"), 30)
	close.custom_minimum_size = Vector2(80, 72)
	close.pressed.connect(_close_drawer)
	head.add_child(close)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)


# ---------- cook bar ----------

func _build_cook_bar():
	for child in cook_bar.get_children():
		cook_bar.remove_child(child)
		child.queue_free()
	cook_buttons = {}
	for key in game.unlocked:
		var b = _button("", Color("#8a3a12"), 21)
		b.custom_minimum_size = Vector2(130, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(game.use_pot.bind(key))
		cook_bar.add_child(b)
		cook_buttons[key] = b
		var stripe = Panel.new()
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.add_theme_stylebox_override("panel", _style(Data.PAYASAM[key]["color"], 5, 0, 1, CREAM))
		_place(stripe, Control.PRESET_TOP_WIDE, 18, 7, -18, 17)
		b.add_child(stripe)
		var progress = ProgressBar.new()
		progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.max_value = 1.0
		progress.step = 0.001
		progress.show_percentage = false
		progress.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.35), 5, 0))
		progress.add_theme_stylebox_override("fill", _style(Color("#69db7c"), 5, 0))
		_place(progress, Control.PRESET_BOTTOM_WIDE, 16, -15, -16, -7)
		b.add_child(progress)
		b.set_meta("progress", progress)
	if game.stage >= 1:
		for key in Data.TOPPINGS:
			var b = _button(L.t(Data.TOPPINGS[key]["ml"]), Color("#5f3dc4"), 25)
			b.custom_minimum_size = Vector2(100, 96)
			b.pressed.connect(game.pick_topping.bind(key))
			cook_bar.add_child(b)
			cook_buttons[key] = b


func _update_cook_bar():
	for key in game.unlocked:
		if not cook_buttons.has(key):
			continue
		var b = cook_buttons[key]
		var pot = game.pots[key]
		var info = Data.PAYASAM[key]
		var action = ""
		b.disabled = false
		var progress = b.get_meta("progress")
		progress.visible = pot["batch"] > 0
		progress.value = 1.0 - pot["left"] / pot["total"]
		if pot["batch"] > 0:
			action = L.t("STIR! %d%%") % int(clampf(1.0 - pot["left"] / pot["total"], 0.0, 1.0) * 100.0)
		elif pot["stock"] >= game.capacity():
			action = L.t("FULL")
			b.disabled = true
		elif game.cooking_count() >= game.burners():
			action = L.t("Stove busy")
			b.disabled = true
		else:
			var glasses = game.cook_glasses(key)
			action = L.t("COOK ₹%d") % (glasses * info["cost"])
			b.disabled = glasses <= 0
		b.text = "%s  %d/%d\n%s" % [L.t(info["ml"]), pot["stock"], game.capacity(), action]
	for key in Data.TOPPINGS:
		if cook_buttons.has(key):
			_paint(cook_buttons[key], Color("#2f9e44") if game.holding == key else Color("#5f3dc4"))


# ---------- drawer ----------

func _open_drawer(t):
	tab = t
	drawer.visible = true
	overlay.release_all()
	scroll.scroll_vertical = 0
	_rebuild_list()


func _close_drawer():
	drawer.visible = false


func _on_changed():
	_build_cook_bar()
	if drawer.visible:
		_rebuild_list()
	_refresh()


func _on_expanded():
	_close_drawer()
	world.show_shop(3.5)


func _add_row(dot):
	var panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _style(CREAM, 18, 10, 3, GOLD, 4))
	list.add_child(panel)
	var h = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	if dot != null:
		var c = Panel.new()
		c.custom_minimum_size = Vector2(40, 40)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.add_theme_stylebox_override("panel", _style(dot, 20, 0))
		h.add_child(c)
	var texts = VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(texts)
	var title = _label("", 24, BROWN)
	title.clip_text = true
	texts.add_child(title)
	var sub = _label("", 18, Color("#1d6b45"))
	sub.clip_text = true
	texts.add_child(sub)
	var btn = _button("", Color("#e8590c"), 23)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.custom_minimum_size = Vector2(190, 80)
	h.add_child(btn)
	return {"title": title, "sub": sub, "btn": btn}


func _rebuild_list():
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	updaters = []
	for t in drawer_tabs:
		_paint(drawer_tabs[t], Color("#e8590c") if t == tab else Color("#2b6b55"))
	if tab == "upgrades":
		for key in Data.UPGRADES:
			var r = _add_row(null)
			r["btn"].pressed.connect(game.buy_upgrade.bind(key))
			updaters.append(_update_upgrade.bind(key, r))
	else:
		if game.stage < Data.STAGES.size() - 1:
			var r = _add_row(null)
			r["btn"].pressed.connect(game.expand_shop)
			updaters.append(_update_stage.bind(r))
		for key in Data.ORDER:
			if not key in game.unlocked:
				var r = _add_row(Data.PAYASAM[key]["color"])
				r["btn"].pressed.connect(game.unlock_variety.bind(key))
				updaters.append(_update_unlock.bind(key, r))
		var stats = _add_row(null)
		stats["btn"].pressed.connect(_reset_pressed)
		updaters.append(_update_stats.bind(stats))
	_refresh()


func _update_upgrade(key, r):
	var up = Data.UPGRADES[key]
	var lv = game.levels[key]
	var costs = up["costs"]
	r["title"].text = "%s  (%d/%d)" % [L.t(up["name"]), lv, costs.size()]
	r["sub"].text = L.t(up["desc"])
	var btn = r["btn"]
	if lv >= costs.size():
		btn.text = L.t("MAX")
		btn.disabled = true
	else:
		btn.text = "₹%d" % costs[lv]
		btn.disabled = game.money < costs[lv]


func _update_stage(r):
	if game.stage >= Data.STAGES.size() - 1:
		return
	var next = Data.STAGES[game.stage + 1]
	r["title"].text = L.t("Expand: %s") % L.t(next["name"])
	r["sub"].text = L.t("+1 stove, better prices, more people")
	r["btn"].text = "₹%d" % next["cost"]
	r["btn"].disabled = game.money < next["cost"]


func _update_unlock(key, r):
	var info = Data.PAYASAM[key]
	r["title"].text = L.t(info["name"])
	var btn = r["btn"]
	if game.stage < info["stage"]:
		r["sub"].text = L.t("Needs: %s") % L.t(Data.STAGES[info["stage"]]["name"])
		btn.text = L.t("LOCKED")
		btn.disabled = true
	else:
		r["sub"].text = L.t("New variety  •  ₹%d a glass") % game.price(key)
		btn.text = "₹%d" % info["unlock"]
		btn.disabled = game.money < info["unlock"]


func _update_stats(r):
	r["title"].text = L.t("Served %d  •  Lost %d") % [game.served, game.lost]
	r["sub"].text = L.t("Total earned ₹%d") % game.earned
	r["btn"].text = L.t("Tap again\nto erase") if reset_armed > 0.0 else L.t("New game")


func _reset_pressed():
	if reset_armed > 0.0:
		game.paused = true
		game.no_save = true
		game.reset_game()
		game = null
		get_tree().reload_current_scene()
	else:
		reset_armed = 3.0


# ---------- refresh and messages ----------

func _refresh():
	if game == null:
		return
	money_label.text = str(game.money)
	info_label.text = "★ %.1f  •  %s" % [game.rating, L.t(Data.STAGES[game.stage]["name"])]
	sound_button.text = L.t("♪ on") if game.sound_on else L.t("♪ off")
	var festival = L.t("  ★ ഓണം") if game.is_onam() else ""
	if game.day_time >= Data.DAY_LENGTH:
		goal_label.text = L.t("Closing time! Serve the last ones.")
	else:
		goal_label.text = L.t("Day %d%s  •  Served %d/%d") % [game.day, festival, game.today["served"], game.day_goal()]
	day_bar.value = clampf(game.day_time / Data.DAY_LENGTH, 0.0, 1.0)
	var wedding = game.event.get("type", "") == "wedding"
	wedding_button.visible = wedding
	if wedding:
		var key = game.event["want"]
		wedding_button.text = L.t("കല്യാണം: %d × %s\nTAP TO SEND ₹%d  (%ds)") % [game.event["qty"], L.t(Data.PAYASAM[key]["ml"]), game.event["reward"], int(game.event["time"])]
	_update_cook_bar()
	for u in updaters:
		u.call()


func _show_toast(content):
	toast_label.text = content
	toast_label.size.y = 0
	toast_time = 3.0


func _toggle_sound():
	game.sound_on = not game.sound_on
	sfx.enabled = game.sound_on
	game.save_game()


# ---------- popups ----------

func _popup(preset, offsets, dim):
	_close_modal()
	_close_drawer()
	overlay.release_all()
	modal = ColorRect.new()
	modal.color = Color(0, 0, 0, dim)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(GREEN, 30, 20, 5, GOLD, 14))
	_place(panel, preset, offsets[0], offsets[1], offsets[2], offsets[3])
	modal.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	return box


func _close_modal():
	if modal != null:
		modal.queue_free()
		modal = null


func _centered(box, content, fs, color = Color.WHITE):
	var l = _label(content, fs, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)


func _show_intro():
	# The camera looks at your shop from the road until you press start.
	world.hold_front = true
	world.blend = 1.0
	var box = _popup(Control.PRESET_CENTER_BOTTOM, [-460, -330, 460, -12], 0.0)
	_centered(box, L.t("★ പായസം Simulator ★"), 46, GOLD)
	var how = L.t("Left thumb: walk  •  Drag: look around  •  Tap a pot: cook or stir  •  Tap a customer: serve")
	_centered(box, how, 20)
	var start = _button(L.t("തുടങ്ങാം! START") if not game.seen_intro else L.t("കട തുറക്കാം! OPEN SHOP"), Color("#e8590c"), 32)
	start.custom_minimum_size = Vector2(0, 80)
	start.pressed.connect(_start_playing)
	box.add_child(start)
	var change = _button(L.t("Language: English"), Color("#2b6b55"), 22)
	change.custom_minimum_size = Vector2(0, 58)
	change.pressed.connect(_show_language)
	var about = _button(L.t("About"), Color("#2b6b55"), 22)
	about.custom_minimum_size = Vector2(180, 58)
	about.pressed.connect(_show_about)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(change)
	row.add_child(about)
	box.add_child(row)


# Which graphics system this phone is really using, for bug reports.
func _device_info():
	var screen = DisplayServer.window_get_size()
	return "Version %s\nGraphics: %s / %s\nGPU: %s (%s)\nScreen: %d x %d  •  3D scale %.2f" % [
		ProjectSettings.get_setting("application/config/version", "3.0"),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		screen.x, screen.y, get_viewport().scaling_3d_scale]


func _show_about():
	var box = _popup(Control.PRESET_CENTER, [-460, -320, 460, 320], 0.6)
	_centered(box, "Payasam Simulator  •  ILHAN GAMES", 28, GOLD)
	var page = ScrollContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(page)
	var text = _label(L.t("This game collects no data. Your progress stays on this phone.") + "\n\n" + _device_info() + "\n\nFont: GNU FreeFont (GPL with font exception)\n\nMade with Godot Engine\n" + Engine.get_license_text(), 18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(text)
	var back = _button(L.t("Back"), Color("#e8590c"), 26)
	back.custom_minimum_size = Vector2(0, 70)
	back.pressed.connect(_show_intro)
	box.add_child(back)


# Asked on the first launch, and again from the start screen.
func _show_language():
	world.hold_front = true
	world.blend = 1.0
	var box = _popup(Control.PRESET_CENTER, [-300, -200, 300, 200], 0.45)
	_centered(box, "Choose your language", 30, GOLD)
	_centered(box, "ഭാഷ തിരഞ്ഞെടുക്കൂ", 30, GOLD)
	for choice in [["en", "English", Color("#1c6fb8")], ["ml", "മലയാളം", Color("#e8590c")]]:
		var b = _button(choice[1], choice[2], 34)
		b.custom_minimum_size = Vector2(0, 88)
		b.pressed.connect(_set_language.bind(choice[0]))
		box.add_child(b)


func _set_language(code):
	game.lang = code
	L.code = code
	L.chosen = code
	game.save_game()
	# build the interface again in the new language
	for old in [hud, drawer]:
		remove_child(old)
		old.queue_free()
	cook_buttons = {}
	top_buttons = {}
	drawer_tabs = {}
	updaters = []
	_build_hud()
	_on_changed()
	_show_intro()


func _start_playing():
	_close_modal()
	world.hold_front = false
	game.seen_intro = true
	game.save_game()


func _show_summary(info):
	var box = _popup(Control.PRESET_CENTER, [-340, -230, 340, 230], 0.55)
	_centered(box, L.t("Day %d closed!") % info["day"], 40, Color("#ffe066"))
	var ratio = float(info["served"]) / info["goal"]
	var stars = 3 if (ratio >= 1.0 and info["lost"] == 0) else (2 if ratio >= 1.0 else (1 if ratio >= 0.5 else 0))
	_centered(box, "★".repeat(stars) + "☆".repeat(3 - stars), 52, Color("#ffd43b"))
	_centered(box, L.t("Served %d of %d  •  Lost %d") % [info["served"], info["goal"], info["lost"]], 26)
	_centered(box, L.t("Today you earned ₹%d") % info["earned"], 26)
	if info["bonus"] > 0:
		_centered(box, L.t("Goal bonus +₹%d") % info["bonus"], 28, Color("#8ce99a"))
	else:
		_centered(box, L.t("Goal missed. Amma says: try harder!"), 22, Color("#ffa8a8"))
	var go = _button(L.t("അടുത്ത ദിവസം! NEXT DAY"), Color("#e8590c"), 30)
	go.custom_minimum_size = Vector2(0, 84)
	go.pressed.connect(_next_day)
	box.add_child(go)


func _next_day():
	_close_modal()
	game.next_day()
	# rebuild so festival decorations appear or disappear
	world.shop_sig = ""

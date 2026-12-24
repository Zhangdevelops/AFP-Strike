extends Control

const TouchControls = preload("res://scripts/touch_controls.gd")
const HUD_ELEMENT_NAMES = ["HEALTH", "AMMO", "WEAPON", "OBJECTIVE", "TIMER", "FEED", "FIRE", "ADS", "RELOAD", "USE", "JUMP", "SWAP", "SPRINT", "SLIDE", "JOYSTICK"]

var main
var touch_controls
var menu_panel: PanelContainer
var pause_panel: PanelContainer
var round_panel: PanelContainer
var game_root: Control
var health_label: Label
var ammo_label: Label
var weapon_label: Label
var objective_label: Label
var timer_label: Label
var round_label: Label
var feed_label: Label
var subtitle_label: Label
var interaction_label: Label
var interaction_bar: ProgressBar
var mode_option: OptionButton
var difficulty_option: OptionButton
var round_result_label: Label
var feed = []
var subtitle_time = 0.0
var damage_flash = 0.0
var hit_marker = 0.0
var hud_scale = 1.0
var hud_theme = 0
var hud_tint = Color("#8fb7e8")
var hud_accent = Color("#ffd47a")
var hud_element_option: OptionButton
var hud_x_slider: HSlider
var hud_y_slider: HSlider
var optic_option: OptionButton
var default_hud_positions: Dictionary = {}
var custom_hud_positions: Dictionary = {}
var updating_optic_options = false
var health_bar: ProgressBar
var health_bar_fill: StyleBoxFlat
var score_label: Label
var next_button: Button
var was_playing = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_controls = TouchControls.new()
	touch_controls.main = main
	add_child(touch_controls)
	build_menu()
	build_pause()
	build_round_panel()
	build_game_hud()
	resized.connect(_on_hud_resized)
	show_menu()

func make_label(text: String, font_size: int, tint: Color) -> Label:
	var item = Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", tint)
	item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	item.add_theme_constant_override("shadow_offset_x", 2)
	item.add_theme_constant_override("shadow_offset_y", 2)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func style_panel(panel: PanelContainer) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.065, 0.96)
	style.border_color = Color(0.35, 0.55, 0.75, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)

func style_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(360, 48)
	button.add_theme_font_size_override("font_size", 18)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.09, 0.14, 0.95)
	normal.border_color = Color(0.35, 0.55, 0.75, 0.9)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	var hover = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.20, 0.30, 1.0)
	hover.border_color = Color(0.55, 0.75, 1.0, 1.0)
	var pressed = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.16, 0.32, 0.45, 1.0)
	pressed.border_color = Color(0.75, 0.88, 1.0, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#eef6ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)

func build_menu() -> void:
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	menu_panel = PanelContainer.new()
	style_panel(menu_panel)
	center.add_child(menu_panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	menu_panel.add_child(box)
	var logo = TextureRect.new()
	if ResourceLoader.exists("res://afp_strike_logo.svg"):
		logo.texture = load("res://afp_strike_logo.svg")
	logo.custom_minimum_size = Vector2(0, 96)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(logo)
	var title = make_label("AFP STRIKE", 48, Color("#eef6ff"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var subtitle = make_label("V2  //  TACTICAL EDITION", 17, Color("#8fb7e8"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	var mode_label = make_label("GAME MODE", 14, Color("#a9b8c9"))
	box.add_child(mode_label)
	mode_option = OptionButton.new()
	mode_option.add_item("SEARCH & DESTROY", 0)
	mode_option.add_item("TEAM DEATHMATCH", 1)
	mode_option.custom_minimum_size = Vector2(360, 44)
	box.add_child(mode_option)
	var difficulty_label = make_label("DIFFICULTY", 14, Color("#a9b8c9"))
	box.add_child(difficulty_label)
	difficulty_option = OptionButton.new()
	difficulty_option.add_item("EASY", 0)
	difficulty_option.add_item("MEDIUM", 1)
	difficulty_option.add_item("HARD", 2)
	difficulty_option.selected = 1
	difficulty_option.custom_minimum_size = Vector2(360, 44)
	box.add_child(difficulty_option)
	var touch_option = CheckButton.new()
	touch_option.text = "TOUCH JOYSTICK"
	touch_option.button_pressed = touch_controls.enabled
	touch_option.toggled.connect(func(pressed): touch_controls.set_enabled(pressed))
	box.add_child(touch_option)
	var harbor = Button.new()
	harbor.text = "DEPLOY  //  HARBOR 07"
	style_button(harbor)
	harbor.pressed.connect(func(): main.start_game(0, selected_mode(), selected_difficulty()))
	box.add_child(harbor)
	var highland = Button.new()
	highland.text = "DEPLOY  //  HIGHLAND RELAY"
	style_button(highland)
	highland.pressed.connect(func(): main.start_game(1, selected_mode(), selected_difficulty()))
	box.add_child(highland)
	var controls = make_label("WASD MOVE  •  MOUSE AIM/FIRE  •  RMB ADS  •  R RELOAD\nE HOLD PLANT/DEFUSE  •  1–6 WEAPONS  •  H OPTIC  •  ESC PAUSE\nSD: FIRST TO 5 ROUNDS  •  TDM: FIRST TO 3", 14, Color("#a9b8c9"))
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(controls)

func build_pause() -> void:
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	pause_panel = PanelContainer.new()
	style_panel(pause_panel)
	center.add_child(pause_panel)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pause_panel.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	scroll.add_child(box)
	var title = make_label("PAUSED", 40, Color("#eef6ff"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume = Button.new()
	resume.text = "RESUME"
	style_button(resume)
	resume.pressed.connect(func(): main.resume_game())
	box.add_child(resume)
	var restart = Button.new()
	restart.text = "RESTART ROUND"
	style_button(restart)
	restart.pressed.connect(func(): main.start_game(main.map_index, main.mode, main.difficulty))
	box.add_child(restart)
	var menu = Button.new()
	menu.text = "MAIN MENU"
	style_button(menu)
	menu.pressed.connect(func(): main.return_to_menu())
	box.add_child(menu)
	var touch_pause = CheckButton.new()
	touch_pause.text = "TOUCH CONTROLS"
	touch_pause.button_pressed = touch_controls.enabled
	touch_pause.toggled.connect(func(pressed): touch_controls.set_enabled(pressed))
	box.add_child(touch_pause)
	if not OS.has_feature("web"):
		var fullscreen = CheckButton.new()
		fullscreen.text = "FULLSCREEN"
		fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fullscreen.toggled.connect(func(pressed): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if pressed else DisplayServer.WINDOW_MODE_WINDOWED))
		box.add_child(fullscreen)
	var hud_scale_label = make_label("HUD SCALE", 16, Color("#a9b8c9"))
	box.add_child(hud_scale_label)
	var hud_scale_slider = HSlider.new()
	hud_scale_slider.min_value = 0.75
	hud_scale_slider.max_value = 1.5
	hud_scale_slider.step = 0.05
	hud_scale_slider.value = hud_scale
	hud_scale_slider.custom_minimum_size = Vector2(360, 24)
	hud_scale_slider.value_changed.connect(_on_hud_scale_changed)
	box.add_child(hud_scale_slider)
	var hud_theme_label = make_label("HUD THEME", 16, Color("#a9b8c9"))
	box.add_child(hud_theme_label)
	var hud_theme_option = OptionButton.new()
	hud_theme_option.add_item("TACTICAL BLUE", 0)
	hud_theme_option.add_item("EMBER ORANGE", 1)
	hud_theme_option.add_item("MONOCHROME", 2)
	hud_theme_option.custom_minimum_size = Vector2(360, 44)
	hud_theme_option.item_selected.connect(_on_hud_theme_selected)
	box.add_child(hud_theme_option)
	var optic_label = make_label("WEAPON OPTIC", 16, Color("#a9b8c9"))
	box.add_child(optic_label)
	optic_option = OptionButton.new()
	optic_option.custom_minimum_size = Vector2(360, 44)
	optic_option.item_selected.connect(_on_optic_selected)
	box.add_child(optic_option)
	var hud_element_label = make_label("HUD ELEMENT", 16, Color("#a9b8c9"))
	box.add_child(hud_element_label)
	hud_element_option = OptionButton.new()
	for element_name in HUD_ELEMENT_NAMES:
		hud_element_option.add_item(element_name)
	hud_element_option.custom_minimum_size = Vector2(360, 44)
	hud_element_option.item_selected.connect(_on_hud_element_selected)
	box.add_child(hud_element_option)
	var hud_x_label = make_label("X POSITION", 16, Color("#a9b8c9"))
	box.add_child(hud_x_label)
	hud_x_slider = HSlider.new()
	hud_x_slider.min_value = 0
	hud_x_slider.max_value = 1280
	hud_x_slider.step = 1
	hud_x_slider.custom_minimum_size = Vector2(360, 24)
	hud_x_slider.value_changed.connect(_on_hud_position_changed)
	box.add_child(hud_x_slider)
	var hud_y_label = make_label("Y POSITION", 16, Color("#a9b8c9"))
	box.add_child(hud_y_label)
	hud_y_slider = HSlider.new()
	hud_y_slider.min_value = 0
	hud_y_slider.max_value = 720
	hud_y_slider.step = 1
	hud_y_slider.custom_minimum_size = Vector2(360, 24)
	hud_y_slider.value_changed.connect(_on_hud_position_changed)
	box.add_child(hud_y_slider)
	var reset_positions = Button.new()
	reset_positions.text = "RESET HUD POSITIONS"
	style_button(reset_positions)
	reset_positions.pressed.connect(reset_hud_positions)
	box.add_child(reset_positions)
	pause_panel.visible = false

func build_round_panel() -> void:
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	round_panel = PanelContainer.new()
	style_panel(round_panel)
	center.add_child(round_panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	round_panel.add_child(box)
	round_result_label = make_label("ROUND COMPLETE", 36, Color("#eef6ff"))
	round_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(round_result_label)
	next_button = Button.new()
	next_button.text = "NEXT ROUND"
	style_button(next_button)
	next_button.pressed.connect(func(): main.next_round())
	box.add_child(next_button)
	var menu = Button.new()
	menu.text = "MAIN MENU"
	style_button(menu)
	menu.pressed.connect(func(): main.return_to_menu())
	box.add_child(menu)
	round_panel.visible = false

func build_game_hud() -> void:
	game_root = Control.new()
	game_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(game_root)
	health_label = make_label("100 HP", 24, Color("#eef6ff"))
	health_label.position = Vector2(24, 20)
	game_root.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(26, 56)
	health_bar.size = Vector2(220, 14)
	health_bar.max_value = 100.0
	health_bar.value = 100.0
	health_bar.show_percentage = false
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_background = StyleBoxFlat.new()
	bar_background.bg_color = Color(0.02, 0.04, 0.07, 0.85)
	bar_background.set_corner_radius_all(4)
	health_bar_fill = StyleBoxFlat.new()
	health_bar_fill.bg_color = Color("#4ade80")
	health_bar_fill.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("background", bar_background)
	health_bar.add_theme_stylebox_override("fill", health_bar_fill)
	game_root.add_child(health_bar)
	round_label = make_label("ROUND 1", 18, Color("#8fb7e8"))
	round_label.position = Vector2(24, 80)
	game_root.add_child(round_label)
	score_label = make_label("ROUNDS  0 — 0", 16, Color("#ffd47a"))
	score_label.position = Vector2(24, 106)
	game_root.add_child(score_label)
	timer_label = make_label("90.0", 30, Color("#f4f8ff"))
	timer_label.position = Vector2(580, 18)
	timer_label.size = Vector2(120, 40)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_root.add_child(timer_label)
	objective_label = make_label("PLANT THE BOMB", 18, Color("#ffd47a"))
	objective_label.position = Vector2(390, 58)
	objective_label.size = Vector2(500, 30)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_root.add_child(objective_label)
	weapon_label = make_label("AK-47  //  HOLO", 20, Color("#dceaff"))
	weapon_label.position = Vector2(24, 650)
	game_root.add_child(weapon_label)
	ammo_label = make_label("30 / 120", 30, Color("#eef6ff"))
	ammo_label.position = Vector2(1040, 642)
	ammo_label.size = Vector2(210, 44)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	game_root.add_child(ammo_label)
	feed_label = make_label("", 16, Color("#dceaff"))
	feed_label.position = Vector2(820, 100)
	feed_label.size = Vector2(430, 180)
	feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	game_root.add_child(feed_label)
	subtitle_label = make_label("", 20, Color("#fff1c9"))
	subtitle_label.position = Vector2(240, 570)
	subtitle_label.size = Vector2(800, 34)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_root.add_child(subtitle_label)
	interaction_label = make_label("", 18, Color("#ffd47a"))
	interaction_label.position = Vector2(440, 500)
	interaction_label.size = Vector2(400, 28)
	interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_root.add_child(interaction_label)
	interaction_bar = ProgressBar.new()
	interaction_bar.position = Vector2(490, 532)
	interaction_bar.size = Vector2(300, 18)
	interaction_bar.show_percentage = false
	interaction_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_root.add_child(interaction_bar)
	for element_name in ["HEALTH", "AMMO", "WEAPON", "OBJECTIVE", "TIMER", "FEED"]:
		default_hud_positions[element_name] = hud_element_controls()[element_name].position
	hud_element_option.selected = 0
	_on_hud_element_selected(0)
	apply_hud_scale()
	apply_hud_theme()
	game_root.visible = false

func selected_mode() -> String:
	return "tdm" if mode_option.selected == 1 else "sd"

func selected_difficulty() -> String:
	return ["easy", "medium", "hard"][difficulty_option.selected]

func _on_hud_scale_changed(value: float) -> void:
	hud_scale = value
	apply_hud_scale()

func _on_hud_theme_selected(index: int) -> void:
	hud_theme = index
	apply_hud_theme()

func apply_hud_scale() -> void:
	if game_root == null:
		return
	game_root.scale = Vector2.ONE
	for control in hud_scaled_controls():
		if control == null:
			continue
		var control_size = control.size
		if control_size.x <= 0.0 or control_size.y <= 0.0:
			control_size = control.get_combined_minimum_size()
		control.pivot_offset = control_size * 0.5
		control.scale = Vector2.ONE * hud_scale

func hud_scaled_controls() -> Array:
	return [
		health_label, health_bar, round_label, score_label, timer_label, objective_label,
		weapon_label, ammo_label, feed_label, subtitle_label, interaction_label, interaction_bar
	]

func apply_hud_theme() -> void:
	match hud_theme:
		0:
			hud_tint = Color("#8fb7e8")
			hud_accent = Color("#ffd47a")
		1:
			hud_tint = Color("#ff9b72")
			hud_accent = Color("#ffd47a")
		2:
			hud_tint = Color("#e5e7eb")
			hud_accent = Color("#f5f5f5")
	for label in [health_label, round_label, timer_label, weapon_label, ammo_label, feed_label]:
		if label:
			label.add_theme_color_override("font_color", hud_tint)
	for label in [objective_label, subtitle_label, interaction_label]:
		if label:
			label.add_theme_color_override("font_color", hud_accent)
	queue_redraw()

func hud_element_controls() -> Dictionary:
	var controls = {
		"HEALTH": health_label,
		"AMMO": ammo_label,
		"WEAPON": weapon_label,
		"OBJECTIVE": objective_label,
		"TIMER": timer_label,
		"FEED": feed_label
	}
	for button in touch_controls.element_buttons():
		controls[str(button.name)] = button
	return controls

func hud_element_size(element_name: String) -> Vector2:
	if element_name == "JOYSTICK":
		return touch_controls.get_element_size(element_name)
	var control = hud_element_controls().get(element_name)
	if control == null:
		return Vector2.ZERO
	var control_size = control.size
	if control_size.x <= 0.0 or control_size.y <= 0.0:
		control_size = control.get_combined_minimum_size()
	return control_size

func hud_element_position(element_name: String) -> Vector2:
	if element_name == "JOYSTICK" or touch_controls.get_element_control(element_name) != null:
		return touch_controls.get_element_position(element_name)
	var control = hud_element_controls().get(element_name)
	return control.position if control != null else Vector2.ZERO

func set_hud_element_position(element_name: String, position: Vector2) -> void:
	if element_name == "JOYSTICK" or touch_controls.get_element_control(element_name) != null:
		touch_controls.set_element_position(element_name, position)
		return
	var control = hud_element_controls().get(element_name)
	if control == null:
		return
	var viewport_size = get_viewport().get_visible_rect().size
	var element_size = hud_element_size(element_name)
	var maximum = Vector2(maxf(0.0, viewport_size.x - element_size.x), maxf(0.0, viewport_size.y - element_size.y))
	var clamped = Vector2(clampf(position.x, 0.0, maximum.x), clampf(position.y, 0.0, maximum.y))
	control.position = clamped
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		custom_hud_positions[element_name] = clamped / viewport_size

func _on_hud_resized() -> void:
	if game_root == null:
		return
	var viewport_size = get_viewport().get_visible_rect().size
	for element_name in custom_hud_positions.keys():
		var control = hud_element_controls().get(element_name)
		if control == null or element_name == "JOYSTICK" or touch_controls.get_element_control(element_name) != null:
			continue
		var normalized = custom_hud_positions[element_name]
		set_hud_element_position(element_name, Vector2(normalized.x * viewport_size.x, normalized.y * viewport_size.y))

func _on_hud_element_selected(index: int) -> void:
	if index < 0 or index >= HUD_ELEMENT_NAMES.size() or hud_x_slider == null or hud_y_slider == null:
		return
	var element_name = HUD_ELEMENT_NAMES[index]
	var element_size = hud_element_size(element_name)
	var position = hud_element_position(element_name)
	var viewport_size = get_viewport().get_visible_rect().size
	hud_x_slider.max_value = maxf(0.0, viewport_size.x - element_size.x)
	hud_y_slider.max_value = maxf(0.0, viewport_size.y - element_size.y)
	hud_x_slider.set_value_no_signal(clampf(position.x, 0.0, hud_x_slider.max_value))
	hud_y_slider.set_value_no_signal(clampf(position.y, 0.0, hud_y_slider.max_value))

func _on_hud_position_changed(_value: float) -> void:
	if hud_element_option == null or hud_x_slider == null or hud_y_slider == null:
		return
	var index = hud_element_option.selected
	if index < 0 or index >= HUD_ELEMENT_NAMES.size():
		return
	set_hud_element_position(HUD_ELEMENT_NAMES[index], Vector2(hud_x_slider.value, hud_y_slider.value))

func reset_hud_positions() -> void:
	custom_hud_positions.clear()
	for element_name in default_hud_positions:
		var control = hud_element_controls().get(element_name)
		if control != null:
			control.position = default_hud_positions[element_name]
	touch_controls.reset_positions()
	_on_hud_element_selected(hud_element_option.selected)

func refresh_optic_options() -> void:
	if optic_option == null:
		return
	updating_optic_options = true
	optic_option.clear()
	if main == null or main.player == null or not is_instance_valid(main.player):
		optic_option.add_item("NO WEAPON")
		optic_option.disabled = true
		updating_optic_options = false
		return
	optic_option.disabled = false
	var player = main.player
	var optics = player.weapons[player.current_weapon].get("optics", ["iron"])
	for optic in optics:
		optic_option.add_item(optic.to_upper())
	optic_option.select(maxi(0, optics.find(player.current_optic)))
	updating_optic_options = false

func _on_optic_selected(index: int) -> void:
	if updating_optic_options or main == null or main.player == null or not is_instance_valid(main.player):
		return
	main.player.set_optic_by_index(index)

func show_menu() -> void:
	menu_panel.visible = true
	pause_panel.visible = false
	round_panel.visible = false
	game_root.visible = false
	touch_controls.set_active(false)

func show_game() -> void:
	menu_panel.visible = false
	pause_panel.visible = false
	round_panel.visible = false
	game_root.visible = true
	touch_controls.set_active(true)

func show_pause() -> void:
	pause_panel.visible = true
	round_panel.visible = false
	touch_controls.set_active(false)
	refresh_optic_options()

func show_round_over(winner: int, scores: Array) -> void:
	var match_score = "ROUNDS  " + str(main.round_wins[0]) + "  —  " + str(main.round_wins[1])
	if main.match_over:
		round_result_label.text = ("AFP STRIKE WINS THE MATCH" if winner == 0 else "VESPER WINS THE MATCH") + "\n" + match_score
		next_button.text = "NEW MATCH"
	else:
		round_result_label.text = ("AFP STRIKE TAKES ROUND " if winner == 0 else "VESPER TAKES ROUND ") + str(main.round_number) + "\n" + match_score
		next_button.text = "NEXT ROUND"
	round_panel.visible = true
	pause_panel.visible = false
	touch_controls.set_active(false)

func add_feed(text: String, kind: String = "info") -> void:
	var tint = "#dceaff"
	if kind == "warning":
		tint = "#ff9b85"
	elif kind == "objective":
		tint = "#ffd47a"
	elif kind == "kill":
		tint = "#ff8b7d"
	feed.push_front({"text": text, "color": tint, "time": 5.0})
	if feed.size() > 5:
		feed.resize(5)
	update_feed()

func update_feed() -> void:
	var lines = PackedStringArray()
	for item in feed:
		lines.append(item.text)
	feed_label.text = "\n".join(lines)

func show_subtitle(speaker: String, text: String) -> void:
	subtitle_label.text = speaker + ":  " + text
	subtitle_time = 3.5

func _process(delta: float) -> void:
	if main == null:
		return
	damage_flash = maxf(0.0, damage_flash - delta * 1.8)
	hit_marker = maxf(0.0, hit_marker - delta)
	subtitle_time = maxf(0.0, subtitle_time - delta)
	if subtitle_time <= 0.0:
		subtitle_label.text = ""
	for item in feed:
		item.time -= delta
	var expired = false
	for item in feed:
		if item.time <= 0.0:
			expired = true
	if expired:
		feed = feed.filter(func(item): return item.time > 0.0)
		update_feed()
	if game_root.visible and main.player != null and is_instance_valid(main.player):
		var player = main.player
		health_label.text = str(int(player.health)) + " HP"
		health_bar.value = player.health
		if player.health > 50.0:
			health_bar_fill.bg_color = Color("#4ade80")
		elif player.health > 25.0:
			health_bar_fill.bg_color = Color("#facc15")
		else:
			health_bar_fill.bg_color = Color("#ef4444")
		round_label.text = "ROUND " + str(main.round_number) + "  //  " + main.mode.to_upper()
		score_label.text = "ROUNDS  " + str(main.round_wins[0]) + "  —  " + str(main.round_wins[1]) + "  //  FIRST TO " + str(main.match_target)
		if main.mode == "sd" and main.bomb != null and is_instance_valid(main.bomb):
			if main.bomb.planted:
				timer_label.text = str(snappedf(main.bomb.timer, 0.1))
			else:
				timer_label.text = str(snappedf(main.round_time, 0.1))
		else:
			timer_label.text = str(main.scores[0]) + " : " + str(main.scores[1])
		objective_label.text = main.objective_text()
		weapon_label.text = player.weapons[player.current_weapon].name + "  //  " + player.current_optic.to_upper()
		ammo_label.text = str(player.ammo[player.current_weapon]) + " / " + str(player.reserve[player.current_weapon])
		if player.reloading:
			interaction_label.text = "RELOADING  //  " + player.weapons[player.current_weapon].name
			interaction_bar.max_value = 1.0
			interaction_bar.value = player.reload_progress()
		elif main.reloading_text != "":
			interaction_label.text = main.reloading_text
			interaction_bar.value = 0
		elif main.interaction_actor != null and is_instance_valid(main.interaction_actor):
			interaction_label.text = main.interaction_kind.to_upper() + "  //  HOLD E" if main.interaction_actor == main.player else main.interaction_kind.to_upper()
			interaction_bar.max_value = main.interaction_duration()
			interaction_bar.value = main.interaction_progress
		else:
			interaction_label.text = ""
			interaction_bar.value = 0
	var playing = main.is_playing()
	if playing or was_playing:
		queue_redraw()
	was_playing = playing

func is_scope_active() -> bool:
	return main.player != null and is_instance_valid(main.player) and main.player.current_optic == "scope" and main.player.ads_blend > 0.65

func draw_scope_overlay(center: Vector2) -> void:
	var player = main.player
	var strength = clampf((player.ads_blend - 0.65) / 0.35, 0.0, 1.0)
	var radius = minf(size.x, size.y) * 0.42
	var outer_radius = size.length()
	var segments = 64
	for i in range(segments):
		var angle_a = TAU * float(i) / segments
		var angle_b = TAU * float(i + 1) / segments
		var inner_a = center + Vector2(cos(angle_a), sin(angle_a)) * radius
		var inner_b = center + Vector2(cos(angle_b), sin(angle_b)) * radius
		var outer_a = center + Vector2(cos(angle_a), sin(angle_a)) * outer_radius
		var outer_b = center + Vector2(cos(angle_b), sin(angle_b)) * outer_radius
		draw_colored_polygon(PackedVector2Array([inner_a, outer_a, outer_b, inner_b]), Color(0, 0, 0, 0.96 * strength))
	var reticle = Color(hud_accent.r, hud_accent.g, hud_accent.b, strength)
	draw_arc(center, radius, 0.0, TAU, 96, reticle, 2.0, true)
	draw_line(center + Vector2(-radius * 0.8, 0), center + Vector2(-12, 0), reticle, 1.0)
	draw_line(center + Vector2(12, 0), center + Vector2(radius * 0.8, 0), reticle, 1.0)
	draw_line(center + Vector2(0, -radius * 0.8), center + Vector2(0, -12), reticle, 1.0)
	draw_line(center + Vector2(0, 12), center + Vector2(0, radius * 0.8), reticle, 1.0)
	for i in range(-2, 3):
		if i != 0:
			draw_circle(center + Vector2(i * radius * 0.18, 0), 1.5, reticle)

func _draw() -> void:
	if main == null or not main.is_playing():
		return
	if damage_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.65, 0.03, 0.02, damage_flash * 0.28))
	var center = size * 0.5
	var scoped = is_scope_active()
	if scoped:
		draw_scope_overlay(center)
	else:
		var gap = 7.0 + (18.0 if main.player != null and is_instance_valid(main.player) and main.player.ads else 0.0)
		var length = 10.0
		var tint = Color(hud_tint.r, hud_tint.g, hud_tint.b, 0.85)
		draw_line(center + Vector2(-gap - length, 0), center + Vector2(-gap, 0), tint, 2.0)
		draw_line(center + Vector2(gap, 0), center + Vector2(gap + length, 0), tint, 2.0)
		draw_line(center + Vector2(0, -gap - length), center + Vector2(0, -gap), tint, 2.0)
		draw_line(center + Vector2(0, gap), center + Vector2(0, gap + length), tint, 2.0)
	if hit_marker > 0.0:
		var hit_color = Color(1.0, 0.35, 0.25, hit_marker * 5.0)
		draw_line(center + Vector2(-8, -8), center + Vector2(-3, -3), hit_color, 2.0)
		draw_line(center + Vector2(8, -8), center + Vector2(3, -3), hit_color, 2.0)
		draw_line(center + Vector2(-8, 8), center + Vector2(-3, 3), hit_color, 2.0)
		draw_line(center + Vector2(8, 8), center + Vector2(3, 3), hit_color, 2.0)

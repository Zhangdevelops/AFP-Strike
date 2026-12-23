extends Control

var main
var player = null
var enabled = true
var active = false
var joystick_radius = 72.0
var joystick_origin = Vector2.ZERO
var joystick_center = Vector2.ZERO
var joystick_vector = Vector2.ZERO
var joystick_touch_id = -1
var look_touch_id = -1
var look_last = Vector2.ZERO
var button_touch_ids: Dictionary = {}
var custom_positions: Dictionary = {}
var fire_button: Button
var ads_button: Button
var reload_button: Button
var use_button: Button
var jump_button: Button
var swap_button: Button
var sprint_button: Button
var slide_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()
	resized.connect(_layout_buttons)
	_layout_buttons()
	visible = false

func _build_buttons() -> void:
	fire_button = _make_button("FIRE")
	ads_button = _make_button("ADS")
	reload_button = _make_button("RELOAD")
	use_button = _make_button("USE")
	jump_button = _make_button("JUMP")
	swap_button = _make_button("SWAP")
	sprint_button = _make_button("SPRINT")
	slide_button = _make_button("SLIDE")
	fire_button.button_down.connect(func(): _set_fire(true))
	fire_button.button_up.connect(func(): _set_fire(false))
	ads_button.button_down.connect(func(): _set_ads(true))
	ads_button.button_up.connect(func(): _set_ads(false))
	reload_button.pressed.connect(_reload)
	use_button.button_down.connect(func(): _set_use(true))
	use_button.button_up.connect(func(): _set_use(false))
	jump_button.pressed.connect(_jump)
	swap_button.pressed.connect(_swap)
	sprint_button.button_down.connect(func(): _set_sprint(true))
	sprint_button.button_up.connect(func(): _set_sprint(false))
	slide_button.pressed.connect(_slide)

func _make_button(element_name: String) -> Button:
	var button = Button.new()
	button.name = element_name
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.custom_minimum_size = Vector2(64, 64)
	button.size = Vector2(64, 64)
	button.add_theme_stylebox_override("normal", _circle_style(Color(0.025, 0.04, 0.065, 0.82), Color(0.35, 0.55, 0.75, 0.85)))
	button.add_theme_stylebox_override("hover", _circle_style(Color(0.08, 0.15, 0.22, 0.94), Color(0.55, 0.75, 1.0, 1.0)))
	button.add_theme_stylebox_override("pressed", _circle_style(Color(0.12, 0.24, 0.34, 0.98), Color(0.75, 0.88, 1.0, 1.0)))
	button.add_theme_stylebox_override("focus", _circle_style(Color(0, 0, 0, 0), Color(0.55, 0.75, 1.0, 0.9)))
	add_child(button)
	var icon = TextureRect.new()
	icon.texture = _make_icon(element_name)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 16
	icon.offset_top = 16
	icon.offset_right = -16
	icon.offset_bottom = -16
	return button

func _circle_style(background: Color, border: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(32)
	return style

func _make_icon(element_name: String) -> ImageTexture:
	var image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var tint = Color("#eef6ff")
	match element_name:
		"FIRE":
			_icon_circle(image, Vector2i(32, 32), 17.0, tint, 2.0)
			_icon_line(image, Vector2i(32, 8), Vector2i(32, 20), tint)
			_icon_line(image, Vector2i(32, 44), Vector2i(32, 56), tint)
			_icon_line(image, Vector2i(8, 32), Vector2i(20, 32), tint)
			_icon_line(image, Vector2i(44, 32), Vector2i(56, 32), tint)
			_icon_circle(image, Vector2i(32, 32), 2.0, tint, 2.0)
		"ADS":
			_icon_circle(image, Vector2i(32, 32), 16.0, tint, 2.0)
			_icon_line(image, Vector2i(12, 32), Vector2i(52, 32), tint)
			_icon_circle(image, Vector2i(32, 32), 5.0, tint, 2.0)
		"RELOAD":
			_icon_circle(image, Vector2i(32, 32), 16.0, tint, 2.0)
			_icon_line(image, Vector2i(43, 12), Vector2i(53, 22), tint)
			_icon_line(image, Vector2i(53, 22), Vector2i(40, 24), tint)
		"USE":
			_icon_line(image, Vector2i(32, 10), Vector2i(52, 32), tint)
			_icon_line(image, Vector2i(52, 32), Vector2i(32, 54), tint)
			_icon_line(image, Vector2i(32, 54), Vector2i(12, 32), tint)
			_icon_line(image, Vector2i(12, 32), Vector2i(32, 10), tint)
			_icon_circle(image, Vector2i(32, 32), 3.0, tint, 2.0)
		"JUMP":
			_icon_line(image, Vector2i(32, 52), Vector2i(32, 14), tint)
			_icon_line(image, Vector2i(32, 14), Vector2i(18, 28), tint)
			_icon_line(image, Vector2i(32, 14), Vector2i(46, 28), tint)
			_icon_line(image, Vector2i(18, 54), Vector2i(46, 54), tint)
		"SWAP":
			_icon_line(image, Vector2i(12, 24), Vector2i(50, 24), tint)
			_icon_line(image, Vector2i(50, 24), Vector2i(40, 14), tint)
			_icon_line(image, Vector2i(50, 24), Vector2i(40, 34), tint)
			_icon_line(image, Vector2i(52, 42), Vector2i(14, 42), tint)
			_icon_line(image, Vector2i(14, 42), Vector2i(24, 32), tint)
			_icon_line(image, Vector2i(14, 42), Vector2i(24, 52), tint)
		"SPRINT":
			_icon_line(image, Vector2i(14, 14), Vector2i(30, 32), tint)
			_icon_line(image, Vector2i(30, 32), Vector2i(14, 50), tint)
			_icon_line(image, Vector2i(32, 14), Vector2i(48, 32), tint)
			_icon_line(image, Vector2i(48, 32), Vector2i(32, 50), tint)
		"SLIDE":
			_icon_line(image, Vector2i(12, 32), Vector2i(50, 32), tint)
			_icon_line(image, Vector2i(50, 32), Vector2i(38, 20), tint)
			_icon_line(image, Vector2i(50, 32), Vector2i(38, 44), tint)
			_icon_line(image, Vector2i(12, 20), Vector2i(28, 20), tint)
			_icon_line(image, Vector2i(12, 44), Vector2i(28, 44), tint)
	return ImageTexture.create_from_image(image)

func _icon_line(image: Image, start: Vector2i, end: Vector2i, color: Color, thickness: int = 2) -> void:
	var steps = maxi(absi(end.x - start.x), absi(end.y - start.y))
	if steps == 0:
		steps = 1
	var radius = int(thickness / 2.0)
	for i in range(steps + 1):
		var point = Vector2(float(start.x), float(start.y)).lerp(Vector2(float(end.x), float(end.y)), float(i) / steps)
		var center = Vector2i(int(round(point.x)), int(round(point.y)))
		for x in range(center.x - radius, center.x + radius + 1):
			for y in range(center.y - radius, center.y + radius + 1):
				if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height():
					image.set_pixel(x, y, color)

func _icon_circle(image: Image, center: Vector2i, radius: float, color: Color, thickness: float) -> void:
	var extent = int(ceil(radius + thickness))
	for y in range(center.y - extent, center.y + extent + 1):
		for x in range(center.x - extent, center.x + extent + 1):
			if x < 0 or x >= image.get_width() or y < 0 or y >= image.get_height():
				continue
			var distance = Vector2(float(x - center.x), float(y - center.y)).length()
			if abs(distance - radius) <= thickness * 0.5:
				image.set_pixel(x, y, color)

func element_buttons() -> Array:
	return [fire_button, ads_button, reload_button, use_button, jump_button, swap_button, sprint_button, slide_button]

func get_element_control(element_name: String) -> Control:
	for button in element_buttons():
		if button != null and str(button.name) == element_name:
			return button
	return null

func get_element_size(element_name: String) -> Vector2:
	if element_name == "JOYSTICK":
		return Vector2.ONE * (joystick_radius + 10.0) * 2.0
	var control = get_element_control(element_name)
	return control.size if control != null else Vector2.ZERO

func get_element_position(element_name: String) -> Vector2:
	if element_name == "JOYSTICK":
		return get_joystick_center() - get_element_size(element_name) * 0.5
	var control = get_element_control(element_name)
	return control.position if control != null else Vector2.ZERO

func set_element_position(element_name: String, position: Vector2) -> void:
	var viewport_size = _viewport_size()
	var element_size = get_element_size(element_name)
	var maximum = Vector2(maxf(0.0, viewport_size.x - element_size.x), maxf(0.0, viewport_size.y - element_size.y))
	var clamped = Vector2(clampf(position.x, 0.0, maximum.x), clampf(position.y, 0.0, maximum.y))
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		custom_positions[element_name] = clamped / viewport_size
	if element_name == "JOYSTICK":
		joystick_center = clamped + element_size * 0.5
		if joystick_touch_id == -1:
			joystick_origin = joystick_center
	else:
		var control = get_element_control(element_name)
		if control != null:
			control.position = clamped
	queue_redraw()

func reset_positions() -> void:
	custom_positions.clear()
	_layout_buttons()

func get_joystick_center() -> Vector2:
	var viewport_size = _viewport_size()
	if custom_positions.has("JOYSTICK"):
		var normalized = custom_positions["JOYSTICK"]
		var center = Vector2(normalized.x * viewport_size.x, normalized.y * viewport_size.y) + get_element_size("JOYSTICK") * 0.5
		var margin = get_element_size("JOYSTICK") * 0.5
		return Vector2(
			clampf(center.x, margin.x, maxf(margin.x, viewport_size.x - margin.x)),
			clampf(center.y, margin.y, maxf(margin.y, viewport_size.y - margin.y))
		)
	return _default_joystick_center()

func _process(_delta: float) -> void:
	if not active or not enabled or main == null:
		return
	if main.player != player:
		player = main.player
	if player != null and is_instance_valid(player) and not player.alive:
		_reset_touch()
	queue_redraw()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_reset_touch()
	visible = active and enabled

func set_active(value: bool) -> void:
	active = value
	visible = active and enabled
	if not active:
		_reset_touch()

func _input(event: InputEvent) -> void:
	if not active or not enabled or main == null or not main.is_playing():
		return
	if main.player != player:
		player = main.player
	if event is InputEventScreenTouch:
		if event.pressed:
			var button = _button_at(event.position)
			if button != null:
				button_touch_ids[event.index] = button
				if button != reload_button and button != jump_button and button != swap_button and button != slide_button:
					button.emit_signal("button_down")
				get_viewport().set_input_as_handled()
			else:
				_touch_start(event.index, event.position)
		else:
			if button_touch_ids.has(event.index):
				var released_button = button_touch_ids[event.index]
				if released_button == reload_button or released_button == jump_button or released_button == swap_button or released_button == slide_button:
					released_button.emit_signal("pressed")
				else:
					released_button.emit_signal("button_up")
				button_touch_ids.erase(event.index)
				get_viewport().set_input_as_handled()
			else:
				_touch_end(event.index)
	elif event is InputEventScreenDrag:
		_touch_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _is_over_button(event.position):
				return
			if event.position.distance_to(get_joystick_center()) < joystick_radius + 24.0 and joystick_touch_id == -1:
				joystick_touch_id = -2
				joystick_origin = get_joystick_center()
				joystick_center = joystick_origin
				joystick_vector = Vector2.ZERO
				get_viewport().set_input_as_handled()
		elif joystick_touch_id == -2:
			_release_joystick()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and joystick_touch_id == -2:
		_update_joystick(event.position)
		get_viewport().set_input_as_handled()

func _touch_start(id: int, position: Vector2) -> void:
	if _is_over_button(position):
		return
	var viewport_size = _viewport_size()
	var on_joystick = position.distance_to(get_joystick_center()) <= joystick_radius + 24.0
	var default_joystick_zone = not custom_positions.has("JOYSTICK") and position.x < viewport_size.x * 0.48
	if (on_joystick or default_joystick_zone) and joystick_touch_id == -1:
		joystick_touch_id = id
		joystick_origin = position
		joystick_center = position
		joystick_vector = Vector2.ZERO
	elif look_touch_id == -1:
		look_touch_id = id
		look_last = position

func _touch_drag(id: int, position: Vector2) -> void:
	if id == joystick_touch_id:
		_update_joystick(position)
	elif id == look_touch_id:
		if player != null and is_instance_valid(player):
			player.apply_look_delta((position - look_last) * 1.25)
		look_last = position

func _touch_end(id: int) -> void:
	if id == joystick_touch_id:
		_release_joystick()
	elif id == look_touch_id:
		look_touch_id = -1

func _update_joystick(position: Vector2) -> void:
	joystick_vector = ((position - joystick_origin) / joystick_radius).limit_length(1.0)
	if player != null and is_instance_valid(player):
		player.touch_move = joystick_vector
	queue_redraw()

func _release_joystick() -> void:
	joystick_touch_id = -1
	joystick_vector = Vector2.ZERO
	joystick_center = get_joystick_center()
	if player != null and is_instance_valid(player):
		player.touch_move = Vector2.ZERO
	queue_redraw()

func _reset_touch() -> void:
	button_touch_ids.clear()
	joystick_touch_id = -1
	look_touch_id = -1
	joystick_vector = Vector2.ZERO
	joystick_center = get_joystick_center()
	if player != null and is_instance_valid(player):
		player.touch_move = Vector2.ZERO
		player.set_touch_fire(false)
		player.set_touch_sprint(false)
		player.touch_interact = false
		player.ads = false
	queue_redraw()

func _set_fire(value: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set_touch_fire(value)

func _set_ads(value: bool) -> void:
	if player != null and is_instance_valid(player):
		player.ads = value

func _set_sprint(value: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set_touch_sprint(value)

func _set_use(value: bool) -> void:
	if player != null and is_instance_valid(player):
		player.touch_interact = value

func _reload() -> void:
	if player != null and is_instance_valid(player):
		player.start_reload()

func _slide() -> void:
	if player != null and is_instance_valid(player):
		player.request_slide()

func _jump() -> void:
	if player != null and is_instance_valid(player):
		player.request_jump()

func _swap() -> void:
	if player != null and is_instance_valid(player):
		player.equip((player.current_weapon + 1) % player.weapons.size())

func _button_at(position: Vector2) -> Button:
	for child in get_children():
		if child is Button:
			var rect = child.get_global_rect()
			if rect.has_point(position) and position.distance_to(rect.get_center()) <= minf(rect.size.x, rect.size.y) * 0.5:
				return child
	return null

func _is_over_button(position: Vector2) -> bool:
	return _button_at(position) != null

func _viewport_size() -> Vector2:
	if size.x > 0.0 and size.y > 0.0:
		return size
	return get_viewport().get_visible_rect().size

func _default_joystick_center() -> Vector2:
	return Vector2(105.0, _viewport_size().y - 105.0)

func _layout_buttons() -> void:
	var viewport_size = _viewport_size()
	var right = viewport_size.x
	var bottom = viewport_size.y
	for button in element_buttons():
		button.size = Vector2(64, 64)
	var defaults = {
		"FIRE": Vector2(right - 82.0, bottom - 82.0),
		"ADS": Vector2(right - 82.0, bottom - 154.0),
		"RELOAD": Vector2(right - 154.0, bottom - 82.0),
		"USE": Vector2(right - 154.0, bottom - 154.0),
		"JUMP": Vector2(right - 226.0, bottom - 82.0),
		"SWAP": Vector2(right - 226.0, bottom - 154.0),
		"SPRINT": Vector2(right - 298.0, bottom - 82.0),
		"SLIDE": Vector2(right - 298.0, bottom - 154.0)
	}
	for button in element_buttons():
		var element_name = str(button.name)
		if custom_positions.has(element_name):
			var normalized = custom_positions[element_name]
			button.position = Vector2(normalized.x * right, normalized.y * bottom)
		else:
			button.position = defaults[element_name]
		var maximum = Vector2(maxf(0.0, right - button.size.x), maxf(0.0, bottom - button.size.y))
		button.position = Vector2(clampf(button.position.x, 0.0, maximum.x), clampf(button.position.y, 0.0, maximum.y))
	if joystick_touch_id == -1:
		joystick_center = get_joystick_center()
	queue_redraw()

func _draw() -> void:
	if not active or not enabled:
		return
	var center = joystick_center if joystick_touch_id != -1 else get_joystick_center()
	draw_circle(center, joystick_radius + 10.0, Color(0.02, 0.04, 0.07, 0.48))
	draw_arc(center, joystick_radius, 0.0, TAU, 64, Color(0.55, 0.75, 1.0, 0.72), 3.0, true)
	var knob_center = center + joystick_vector * joystick_radius * 0.55
	draw_circle(knob_center, 30.0, Color(0.35, 0.60, 0.85, 0.72))
	draw_arc(knob_center, 30.0, 0.0, TAU, 48, Color(0.85, 0.95, 1.0, 0.85), 2.0, true)

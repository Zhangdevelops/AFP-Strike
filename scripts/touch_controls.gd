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

func _make_button(text: String) -> Button:
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 16)
	add_child(button)
	return button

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
			if event.position.distance_to(_default_joystick_center()) < joystick_radius + 24.0 and joystick_touch_id == -1:
				joystick_touch_id = -2
				joystick_origin = _default_joystick_center()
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
	if position.x < _viewport_size().x * 0.48 and joystick_touch_id == -1:
		joystick_touch_id = id
		joystick_origin = position
		joystick_center = position
		joystick_vector = Vector2.ZERO
	elif position.x >= _viewport_size().x * 0.48 and look_touch_id == -1:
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
	joystick_center = _default_joystick_center()
	if player != null and is_instance_valid(player):
		player.touch_move = Vector2.ZERO
	queue_redraw()

func _reset_touch() -> void:
	button_touch_ids.clear()
	joystick_touch_id = -1
	look_touch_id = -1
	joystick_vector = Vector2.ZERO
	joystick_center = _default_joystick_center()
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
		if child is Button and child.get_global_rect().has_point(position):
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
	fire_button.position = Vector2(right - 105.0, bottom - 105.0)
	fire_button.size = Vector2(88.0, 88.0)
	ads_button.position = Vector2(right - 105.0, bottom - 165.0)
	ads_button.size = Vector2(88.0, 48.0)
	reload_button.position = Vector2(right - 200.0, bottom - 105.0)
	reload_button.size = Vector2(88.0, 48.0)
	use_button.position = Vector2(right - 200.0, bottom - 165.0)
	use_button.size = Vector2(88.0, 48.0)
	jump_button.position = Vector2(right - 295.0, bottom - 105.0)
	jump_button.size = Vector2(88.0, 48.0)
	swap_button.position = Vector2(right - 295.0, bottom - 165.0)
	swap_button.size = Vector2(88.0, 48.0)
	sprint_button.position = Vector2(right - 390.0, bottom - 105.0)
	sprint_button.size = Vector2(88.0, 48.0)
	slide_button.position = Vector2(right - 390.0, bottom - 165.0)
	slide_button.size = Vector2(88.0, 48.0)
	if joystick_touch_id == -1:
		joystick_center = _default_joystick_center()
	queue_redraw()

func _draw() -> void:
	if not active or not enabled:
		return
	var center = joystick_center if joystick_touch_id != -1 else _default_joystick_center()
	draw_circle(center, joystick_radius + 10.0, Color(0.02, 0.04, 0.07, 0.48))
	draw_arc(center, joystick_radius, 0.0, TAU, 64, Color(0.55, 0.75, 1.0, 0.72), 3.0, true)
	var knob_center = center + joystick_vector * joystick_radius * 0.55
	draw_circle(knob_center, 30.0, Color(0.35, 0.60, 0.85, 0.72))
	draw_arc(knob_center, 30.0, 0.0, TAU, 48, Color(0.85, 0.95, 1.0, 0.85), 2.0, true)

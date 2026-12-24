extends CharacterBody3D

const Proc = preload("res://scripts/procedural.gd")

var main
var team = 0
var health = 100.0
var alive = true
var time_since_damage = 0.0
var camera: Camera3D
var weapon_holder: Node3D
var weapon_model: Node3D
var weapon_sight_height: float = 0.16
var weapons = []
var ammo = []
var reserve = []
var current_weapon = 0
var fire_cooldown = 0.0
var reload_remaining = 0.0
var reloading = false
var yaw = 0.0
var pitch = 0.0
var recoil = 0.0
var bob_time = 0.0
var ads = false
var trigger_pressed = false
var muzzle_timer = 0.0
var optic_selections: Array = []
var current_optic = "iron"
var footstep_distance = 0.0
var shake_amount = 0.0
var move_speed = 6.2
var sprint_speed = 8.4
var crouch_speed = 3.0
var ground_acceleration = 38.0
var air_acceleration = 12.0
var ground_friction = 28.0
var jump_speed = 7.4
var gravity = 20.0
var coyote_time = 0.12
var coyote_remaining = 0.0
var jump_buffer = 0.0
var crouching = false
var sprinting = false
var sliding = false
var slide_timer = 0.0
var slide_cooldown = 0.0
var slide_direction = Vector3.ZERO
var slide_speed = 0.0
var slide_requested = false
var ads_blend = 0.0
var reload_total = 0.0
var reload_tween: Tween
var reload_magazine: Node3D
var reload_magazine_start = Vector3.ZERO
var touch_move = Vector2.ZERO
var touch_fire = false
var touch_interact = false
var touch_sprint = false
var jump_requested = false

func _ready() -> void:
	weapons = Proc.weapon_data()
	for weapon in weapons:
		ammo.append(weapon.mag)
		reserve.append(weapon.reserve)
		optic_selections.append(weapon.get("default_optic", "iron"))
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	var shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3(0, 1.62, 0)
	camera.fov = 75.0
	camera.near = 0.05
	camera.current = true
	add_child(camera)
	weapon_holder = Node3D.new()
	weapon_holder.name = "WeaponHolder"
	weapon_holder.position = Vector3(0.30, -0.25, -0.58)
	camera.add_child(weapon_holder)
	equip(0)

func _unhandled_input(event: InputEvent) -> void:
	if main == null or not main.is_playing() or not alive:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta(event.relative)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			trigger_pressed = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			ads = event.pressed
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				start_reload()
			KEY_H:
				toggle_sight()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				equip(event.physical_keycode - KEY_1)
			KEY_Q:
				equip((current_weapon + 1) % weapons.size())

func apply_look_delta(relative: Vector2) -> void:
	if not alive:
		return
	var sensitivity = 0.0022 * lerpf(1.0, 1.0 / maxf(1.0, current_zoom()), ads_blend)
	yaw -= relative.x * sensitivity
	pitch = clampf(pitch - relative.y * sensitivity, -1.45, 1.45)
	rotation.y = yaw
	camera.rotation.x = pitch

func set_touch_fire(value: bool) -> void:
	touch_fire = value
	if value:
		trigger_pressed = true

func set_touch_sprint(value: bool) -> void:
	touch_sprint = value

func request_jump() -> void:
	jump_requested = true

func request_slide() -> void:
	slide_requested = true

func start_slide() -> void:
	if not is_on_floor() or sliding or slide_cooldown > 0.0 or reloading:
		return
	sliding = true
	slide_timer = 0.65
	slide_cooldown = 0.9
	var horizontal = Vector3(velocity.x, 0, velocity.z)
	slide_direction = horizontal.normalized() if horizontal.length() > 0.1 else -transform.basis.z
	slide_speed = maxf(horizontal.length(), sprint_speed * 0.9)
	ads = false
	main.play_sound("footstep", -12.0, global_position)

func _physics_process(delta: float) -> void:
	if main == null or not main.is_playing() or not alive:
		return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	muzzle_timer = maxf(0.0, muzzle_timer - delta)
	shake_amount = maxf(0.0, shake_amount - delta * 1.8)
	recoil = move_toward(recoil, 0.0, delta * 0.32)
	time_since_damage += delta
	if time_since_damage > 5.0 and health < 100.0:
		health = minf(100.0, health + 10.0 * delta)
	if reloading:
		reload_remaining -= delta
		if reload_remaining <= 0.0:
			finish_reload()
	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir = (input_dir + touch_move).limit_length(1.0)
	var moving = input_dir.length() > 0.12
	var direction = (transform.basis.x * input_dir.x + transform.basis.z * input_dir.y).normalized()
	crouching = Input.is_action_pressed("crouch") and is_on_floor() and not sliding
	var wants_sprint = (Input.is_action_pressed("sprint") or touch_sprint) and input_dir.y < -0.2 and not ads and not reloading and not crouching
	sprinting = wants_sprint and moving and is_on_floor()
	var slide_requested_now = Input.is_action_just_pressed("slide") or slide_requested
	var horizontal_speed = Vector2(velocity.x, velocity.z).length()
	var can_slide = sprinting or horizontal_speed > move_speed * 1.05
	if slide_requested_now and can_slide and is_on_floor() and not sliding:
		if slide_cooldown <= 0.0 and not reloading:
			start_slide()
	slide_requested = false
	slide_cooldown = maxf(0.0, slide_cooldown - delta)
	if sliding:
		slide_timer -= delta
		if slide_timer <= 0.0 or not is_on_floor():
			sliding = false
		else:
			if direction.length_squared() > 0.01:
				slide_direction = slide_direction.lerp(direction, minf(1.0, delta * 2.5)).normalized()
			slide_speed = move_toward(slide_speed, move_speed, 3.0 * delta)
			velocity.x = move_toward(velocity.x, slide_direction.x * slide_speed, 10.0 * delta)
			velocity.z = move_toward(velocity.z, slide_direction.z * slide_speed, 10.0 * delta)
	else:
		var target_speed = crouch_speed if crouching else (sprint_speed if sprinting else move_speed)
		if ads:
			target_speed *= 0.55
		var acceleration = ground_acceleration if is_on_floor() else air_acceleration
		var blend = 1.0 - exp(-acceleration * delta)
		if not moving and is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
			velocity.z = move_toward(velocity.z, 0.0, ground_friction * delta)
		elif moving:
			velocity.x = lerpf(velocity.x, direction.x * target_speed, blend)
			velocity.z = lerpf(velocity.z, direction.z * target_speed, blend)
	if is_on_floor():
		coyote_remaining = coyote_time
	else:
		coyote_remaining = maxf(0.0, coyote_remaining - delta)
	if Input.is_action_just_pressed("jump") or jump_requested:
		jump_buffer = 0.12
	jump_requested = false
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	if jump_buffer > 0.0 and coyote_remaining > 0.0:
		velocity.y = jump_speed
		jump_buffer = 0.0
		coyote_remaining = 0.0
		sliding = false
	move_and_slide()
	if moving and is_on_floor():
		footstep_distance += velocity.length() * delta
		if footstep_distance > 2.1:
			footstep_distance = 0.0
			main.play_sound("footstep", -15.0, global_position)
	var interacting = main.is_interacting(self)
	if (Input.is_action_pressed("interact") or touch_interact) and not moving:
		main.update_player_interaction(self, delta, true)
	else:
		main.update_player_interaction(self, delta, false)
	var wants_fire = (Input.is_action_pressed("fire") or touch_fire) and not reloading and not interacting
	var weapon = weapons[current_weapon]
	if wants_fire and (weapon.auto or trigger_pressed):
		try_fire(moving)
	trigger_pressed = false
	update_visuals(delta, moving)

func update_visuals(delta: float, moving: bool) -> void:
	ads_blend = move_toward(ads_blend, 1.0 if ads else 0.0, delta * 8.0)
	if weapon_model:
		weapon_model.visible = not (current_optic == "scope" and ads_blend > 0.85)
	var base_fov = 75.0 + (4.0 if sprinting else 0.0)
	var target_fov = lerpf(base_fov, base_fov / current_zoom(), ads_blend)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 12.0))
	var hip_position = Vector3(0.30, -0.25, -0.58)
	var ads_position = Vector3(0.0, -weapon_sight_height, -0.48)
	var target_position = hip_position.lerp(ads_position, ads_blend)
	if sprinting and not ads:
		target_position += Vector3(0, -0.08, 0.05)
	var reload_dip = 0.0
	if reloading:
		reload_dip = sin(reload_progress() * PI)
	target_position += Vector3(0, -0.06 * reload_dip, 0.03 * reload_dip)
	if moving:
		bob_time += delta * (11.0 if sprinting else 7.0)
	var bob_strength = 1.0 - ads_blend
	var bob = Vector3.ZERO
	if moving:
		bob = Vector3(sin(bob_time) * 0.012, abs(sin(bob_time * 2.0)) * 0.009, 0) * bob_strength
	var shake = Vector3(randf_range(-shake_amount, shake_amount), randf_range(-shake_amount, shake_amount), 0) * 0.035
	weapon_holder.position = weapon_holder.position.lerp(target_position + bob + shake, minf(1.0, delta * 14.0))
	weapon_holder.rotation.x = lerpf(weapon_holder.rotation.x, recoil * 2.8 - reload_dip * 0.35, minf(1.0, delta * 18.0))
	weapon_holder.rotation.z = lerpf(weapon_holder.rotation.z, -recoil * 1.4 - reload_dip * 0.5, minf(1.0, delta * 14.0))
	var camera_height = 1.62 - (0.35 if crouching else 0.0) - (0.45 if sliding else 0.0)
	var camera_bob = 0.0
	if moving:
		camera_bob = sin(bob_time * 2.0) * 0.018 * bob_strength
	var target_camera = Vector3(0, camera_height + camera_bob, 0) + shake
	camera.position = camera.position.lerp(target_camera, minf(1.0, delta * 12.0))
	camera.rotation.z = lerpf(camera.rotation.z, -0.12 if sliding else 0.0, minf(1.0, delta * 8.0))
	if muzzle_timer <= 0.0 and weapon_model:
		var flash = weapon_model.get_node_or_null("Muzzle/MuzzleFlash")
		var light = weapon_model.get_node_or_null("Muzzle/MuzzleLight")
		if flash:
			flash.visible = false
		if light:
			light.light_energy = 0.0

func try_fire(moving: bool) -> void:
	if fire_cooldown > 0.0 or reloading:
		return
	var weapon = weapons[current_weapon]
	if ammo[current_weapon] <= 0:
		main.play_sound("empty", -8.0)
		fire_cooldown = 0.25
		start_reload()
		return
	ammo[current_weapon] -= 1
	fire_cooldown = weapon.rate
	recoil = minf(recoil + weapon.recoil, 0.22)
	pitch = clampf(pitch + weapon.recoil * randf_range(0.35, 0.75), -1.45, 1.45)
	camera.rotation.x = pitch
	shake_amount = minf(shake_amount + weapon.recoil * 0.8, 0.5)
	var spread = weapon.spread * lerpf(1.0, 0.18, ads_blend)
	if moving and not crouching:
		spread *= 1.65
	elif crouching:
		spread *= 0.75
	if sprinting:
		spread *= 1.25
	if sliding:
		spread *= 1.8
	for pellet in range(weapon.pellets):
		var direction = -camera.global_transform.basis.z
		direction = (direction + camera.global_transform.basis.x * randf_range(-spread, spread) + camera.global_transform.basis.y * randf_range(-spread, spread)).normalized()
		main.resolve_shot(self, camera.global_position, direction, weapon.damage, weapon.range, current_weapon)
	var flash = weapon_model.get_node_or_null("Muzzle/MuzzleFlash")
	var light = weapon_model.get_node_or_null("Muzzle/MuzzleLight")
	if flash:
		flash.visible = true
	if light:
		light.light_energy = 2.5
	muzzle_timer = 0.055
	main.play_sound("shot", -3.0, global_position)

func start_reload() -> void:
	if reloading or not alive or sliding:
		return
	var weapon = weapons[current_weapon]
	if ammo[current_weapon] >= weapon.mag or reserve[current_weapon] <= 0:
		return
	reloading = true
	reload_total = weapon.reload
	reload_remaining = reload_total
	ads = false
	sprinting = false
	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()
	reload_magazine = null
	if weapon_model != null:
		reload_magazine = weapon_model.get_node_or_null("Magazine") as Node3D
	if reload_magazine != null:
		reload_magazine_start = reload_magazine.position
		reload_tween = create_tween()
		reload_tween.tween_property(reload_magazine, "position", reload_magazine_start + Vector3(0, -0.28, 0.04), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	main.play_sound("reload", -7.0)
	main.notify("RELOADING  //  " + weapon.name, "info")

func finish_reload() -> void:
	var weapon = weapons[current_weapon]
	var needed = mini(weapon.mag - ammo[current_weapon], reserve[current_weapon])
	ammo[current_weapon] += needed
	reserve[current_weapon] -= needed
	reloading = false
	reload_remaining = 0.0
	reload_total = 0.0
	if reload_magazine != null and is_instance_valid(reload_magazine):
		if reload_tween and reload_tween.is_valid():
			reload_tween.kill()
		reload_tween = create_tween()
		reload_tween.tween_property(reload_magazine, "position", reload_magazine_start, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reload_magazine = null

func reload_progress() -> float:
	if not reloading or reload_total <= 0.0:
		return 0.0
	return clampf(1.0 - reload_remaining / reload_total, 0.0, 1.0)

func equip(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	if reloading and main != null:
		main.notify("RELOAD CANCELLED  //  " + weapons[current_weapon].name, "warning")
	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()
	reload_magazine = null
	current_weapon = index
	current_optic = optic_selections[index] if index < optic_selections.size() else weapons[index].get("default_optic", "iron")
	reloading = false
	reload_remaining = 0.0
	reload_total = 0.0
	fire_cooldown = 0.18
	if weapon_model:
		weapon_model.queue_free()
	weapon_model = Proc.build_weapon(index, true, current_optic)
	weapon_holder.add_child(weapon_model)
	set_optic(current_optic, false)
	if main:
		main.notify("EQUIPPED  //  " + weapons[index].name, "info")
		if main.hud:
			main.hud.refresh_optic_options()

func optic_node_name(optic: String) -> String:
	match optic:
		"holo":
			return "HoloSight"
		"scope":
			return "ScopeSight"
		_:
			return "IronSights"

func current_zoom() -> float:
	if current_weapon < 0 or current_weapon >= weapons.size():
		return 1.0
	var weapon = weapons[current_weapon]
	if current_optic == "scope":
		return float(weapon.get("scope_zoom", maxf(2.0, weapon.zoom * 1.5)))
	if current_optic == "holo":
		return maxf(1.05, weapon.zoom)
	return 1.08

func set_optic(optic: String, announce: bool = true) -> void:
	if current_weapon < 0 or current_weapon >= weapons.size():
		return
	var optics = weapons[current_weapon].get("optics", ["iron"])
	if not optics.has(optic):
		return
	current_optic = optic
	optic_selections[current_weapon] = optic
	if weapon_model:
		for optic_name in ["HoloSight", "ScopeSight", "IronSights"]:
			var node = weapon_model.get_node_or_null(optic_name)
			if node:
				node.visible = optic_name == optic_node_name(optic)
		var sight = weapon_model.get_node_or_null(optic_node_name(optic))
		if sight and sight.has_meta("ads_height"):
			weapon_sight_height = float(sight.get_meta("ads_height")) * weapon_model.scale.y
	if announce and main:
		main.notify("OPTIC  //  " + optic.to_upper(), "info")
	if main and main.hud:
		main.hud.refresh_optic_options()

func set_optic_by_index(index: int) -> void:
	if current_weapon < 0 or current_weapon >= weapons.size():
		return
	var optics = weapons[current_weapon].get("optics", ["iron"])
	if index >= 0 and index < optics.size():
		set_optic(optics[index])

func toggle_sight() -> void:
	if current_weapon < 0 or current_weapon >= weapons.size():
		return
	var optics = weapons[current_weapon].get("optics", ["iron"])
	if optics.size() <= 1:
		if main:
			main.notify("OPTIC  //  " + current_optic.to_upper() + "  //  ONLY OPTION", "info")
		return
	var index = optics.find(current_optic)
	set_optic(optics[(index + 1) % optics.size()])

func take_damage(amount: float, attacker = null, headshot: bool = false) -> void:
	if not alive:
		return
	time_since_damage = 0.0
	health = maxf(0.0, health - amount)
	main.on_player_damaged(amount, attacker, headshot)
	if health <= 0.0:
		die(attacker)

func die(attacker = null) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	touch_move = Vector2.ZERO
	touch_fire = false
	touch_interact = false
	touch_sprint = false
	jump_requested = false
	slide_requested = false
	sliding = false
	sprinting = false
	crouching = false
	ads_blend = 0.0
	reloading = false
	reload_total = 0.0
	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()
	reload_magazine = null
	weapon_holder.visible = false
	ads = false
	main.on_player_died(self, attacker)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(camera, "position:y", 0.45, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(camera, "rotation:z", 0.85, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func reset(spawn_position: Vector3) -> void:
	global_position = spawn_position
	health = 100.0
	alive = true
	time_since_damage = 0.0
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	velocity = Vector3.ZERO
	touch_move = Vector2.ZERO
	touch_fire = false
	touch_interact = false
	touch_sprint = false
	jump_requested = false
	slide_requested = false
	sliding = false
	slide_timer = 0.0
	slide_cooldown = 0.0
	sprinting = false
	crouching = false
	ads = false
	ads_blend = 0.0
	trigger_pressed = false
	yaw = 0.0
	pitch = 0.0
	rotation = Vector3.ZERO
	camera.position = Vector3(0, 1.62, 0)
	camera.rotation = Vector3.ZERO
	camera.current = true
	weapon_holder.visible = true
	reloading = false
	reload_remaining = 0.0
	reload_total = 0.0
	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()
	reload_magazine = null
	fire_cooldown = 0.0
	recoil = 0.0
	shake_amount = 0.0
	for i in range(weapons.size()):
		ammo[i] = weapons[i].mag
		reserve[i] = weapons[i].reserve
	equip(0)

func add_shake(amount: float) -> void:
	shake_amount = minf(1.0, shake_amount + amount)

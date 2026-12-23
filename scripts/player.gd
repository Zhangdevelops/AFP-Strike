extends CharacterBody3D

const Proc = preload("res://scripts/procedural.gd")

var main
var team = 0
var health = 100.0
var alive = true
var camera: Camera3D
var weapon_holder: Node3D
var weapon_model: Node3D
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
var holographic = true
var footstep_distance = 0.0
var shake_amount = 0.0
var move_speed = 6.2

func _ready() -> void:
	weapons = Proc.weapon_data()
	for weapon in weapons:
		ammo.append(weapon.mag)
		reserve.append(weapon.reserve)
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
	weapon_holder.position = Vector3(0.34, -0.28, -0.62)
	camera.add_child(weapon_holder)
	equip(0)

func _unhandled_input(event: InputEvent) -> void:
	if main == null or not main.is_playing() or not alive:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity = 0.0022 * (0.65 if ads else 1.0)
		yaw -= event.relative.x * sensitivity
		pitch = clampf(pitch - event.relative.y * sensitivity, -1.45, 1.45)
		rotation.y = yaw
		camera.rotation.x = pitch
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

func _physics_process(delta: float) -> void:
	if main == null or not main.is_playing() or not alive:
		return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	muzzle_timer = maxf(0.0, muzzle_timer - delta)
	shake_amount = maxf(0.0, shake_amount - delta * 1.8)
	recoil = move_toward(recoil, 0.0, delta * 0.32)
	if reloading:
		reload_remaining -= delta
		if reload_remaining <= 0.0:
			finish_reload()
	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var moving = input_dir.length() > 0.12
	var target_speed = move_speed * (1.45 if Input.is_action_pressed("sprint") and not ads else 1.0) * (0.55 if ads else 1.0)
	var direction = (transform.basis.x * input_dir.x + transform.basis.z * input_dir.y).normalized()
	var acceleration = 34.0 if is_on_floor() else 10.0
	velocity.x = move_toward(velocity.x, direction.x * target_speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * target_speed, acceleration * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = 7.2
	move_and_slide()
	if moving and is_on_floor():
		footstep_distance += velocity.length() * delta
		if footstep_distance > 2.1:
			footstep_distance = 0.0
			main.play_sound("footstep", -15.0, global_position)
	var interacting = main.is_interacting(self)
	if Input.is_action_pressed("interact") and not moving:
		main.update_player_interaction(self, delta, true)
	else:
		main.update_player_interaction(self, delta, false)
	var wants_fire = Input.is_action_pressed("fire") and not reloading and not interacting
	var weapon = weapons[current_weapon]
	if wants_fire and (weapon.auto or trigger_pressed):
		try_fire(moving)
	trigger_pressed = false
	update_visuals(delta, moving)

func update_visuals(delta: float, moving: bool) -> void:
	var weapon = weapons[current_weapon]
	var target_fov = 75.0 / (weapon.zoom if ads else 1.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 12.0))
	var target_position = Vector3(0.0, -0.19, -0.48) if ads else Vector3(0.34, -0.28, -0.62)
	if moving:
		bob_time += delta * (10.0 if Input.is_action_pressed("sprint") else 7.0)
	var bob = Vector3(sin(bob_time) * 0.012, abs(sin(bob_time * 2.0)) * 0.009, 0) if moving and not ads else Vector3.ZERO
	var shake = Vector3(randf_range(-shake_amount, shake_amount), randf_range(-shake_amount, shake_amount), 0) * 0.035
	weapon_holder.position = weapon_holder.position.lerp(target_position + bob + shake, minf(1.0, delta * 14.0))
	weapon_holder.rotation.x = lerpf(weapon_holder.rotation.x, recoil * 2.8, minf(1.0, delta * 18.0))
	weapon_holder.rotation.z = lerpf(weapon_holder.rotation.z, -recoil * 1.4, minf(1.0, delta * 14.0))
	camera.position = Vector3(0, 1.62 + (sin(bob_time * 2.0) * 0.018 if moving and not ads else 0), 0) + shake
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
	var spread = weapon.spread * (0.22 if ads else 1.0) * (1.65 if moving else 1.0)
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
	if reloading or not alive:
		return
	var weapon = weapons[current_weapon]
	if ammo[current_weapon] >= weapon.mag or reserve[current_weapon] <= 0:
		return
	reloading = true
	reload_remaining = weapon.reload
	ads = false
	main.play_sound("reload", -7.0)
	main.notify("RELOADING  //  " + weapon.name, "info")

func finish_reload() -> void:
	var weapon = weapons[current_weapon]
	var needed = mini(weapon.mag - ammo[current_weapon], reserve[current_weapon])
	ammo[current_weapon] += needed
	reserve[current_weapon] -= needed
	reloading = false
	reload_remaining = 0.0

func equip(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	current_weapon = index
	reloading = false
	reload_remaining = 0.0
	fire_cooldown = 0.18
	if weapon_model:
		weapon_model.queue_free()
	weapon_model = Proc.build_weapon(index, true)
	weapon_holder.add_child(weapon_model)
	set_sight_visible(holographic)
	if main:
		main.notify("EQUIPPED  //  " + weapons[index].name, "info")

func set_sight_visible(enabled: bool) -> void:
	if weapon_model:
		var sight = weapon_model.get_node_or_null("HoloSight")
		if sight:
			sight.visible = enabled

func toggle_sight() -> void:
	holographic = not holographic
	set_sight_visible(holographic)
	main.notify("OPTIC  //  " + ("HOLOGRAPHIC" if holographic else "IRON"), "info")

func take_damage(amount: float, attacker = null, headshot: bool = false) -> void:
	if not alive:
		return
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
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	velocity = Vector3.ZERO
	yaw = 0.0
	pitch = 0.0
	rotation = Vector3.ZERO
	camera.position = Vector3(0, 1.62, 0)
	camera.rotation = Vector3.ZERO
	camera.current = true
	weapon_holder.visible = true
	reloading = false
	reload_remaining = 0.0
	fire_cooldown = 0.0
	recoil = 0.0
	shake_amount = 0.0
	for i in range(weapons.size()):
		ammo[i] = weapons[i].mag
		reserve[i] = weapons[i].reserve
	equip(0)

func add_shake(amount: float) -> void:
	shake_amount = minf(1.0, shake_amount + amount)

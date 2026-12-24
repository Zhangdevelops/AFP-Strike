extends CharacterBody3D

const Proc = preload("res://scripts/procedural.gd")

var main
var team = 1
var health = 100.0
var alive = true
var weapon_index = 0
var weapon_stats: Dictionary = {}
var time_since_damage = 0.0
var model: Node3D
var gun_mount: Node3D
var weapon_model: Node3D
var target = null
var think_timer = 0.0
var fire_timer = 0.0
var burst = 3
var strafe_direction = 1.0
var strafe_timer = 0.0
var objective = Vector3.ZERO
var muzzle_timer = 0.0
var display_name = "VESPER"
var home_position = Vector3.ZERO
var death_started = false
var navigation_path: Array = []
var navigation_index = 0
var repath_timer = 0.0
var last_navigation_destination = Vector3.ZERO
var target_memory = 0.0
var last_known_target_position = Vector3.ZERO
var avoid_timer = 0.0
var avoid_sign = 1.0
var stuck_timer = 0.0
var last_stuck_position = Vector3.ZERO
var jump_cooldown = 0.0

func _ready() -> void:
	weapon_stats = Proc.weapon_data()[weapon_index]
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
	model = Proc.build_character(team, weapon_index)
	add_child(model)
	gun_mount = model.get_node("GunMount")
	weapon_model = gun_mount.get_child(0)
	home_position = global_position
	last_stuck_position = global_position
	display_name = ("AFP ALLY " if team == 0 else "VESPER ") + str(get_instance_id() % 100)
	var tag = Proc.label(self, "NameTag", display_name, Vector3(0, 2.15, 0), Color("#8fc7ff") if team == 0 else Color("#ff8b7d"), 24)
	tag.pixel_size = 0.006

func _physics_process(delta: float) -> void:
	if main == null or not main.is_playing() or not alive:
		return
	think_timer -= delta
	fire_timer = maxf(0.0, fire_timer - delta)
	strafe_timer -= delta
	muzzle_timer = maxf(0.0, muzzle_timer - delta)
	repath_timer -= delta
	avoid_timer = maxf(0.0, avoid_timer - delta)
	jump_cooldown = maxf(0.0, jump_cooldown - delta)
	target_memory = maxf(0.0, target_memory - delta)
	time_since_damage += delta
	if time_since_damage > 5.0 and health < 100.0:
		health = minf(100.0, health + 10.0 * delta)
	if think_timer <= 0.0:
		think_timer = randf_range(0.18, 0.32)
		acquire_target()
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	var movement = Vector3.ZERO
	var destination = Vector3.ZERO
	var has_destination = false
	var target_visible = false
	var bomb_carrier = main.mode == "sd" and main.bomb != null and is_instance_valid(main.bomb) and main.bomb.carrier == self
	if target != null and is_instance_valid(target) and target.alive:
		var to_target = target.global_position - global_position
		var distance = to_target.length()
		var flat_direction = Vector3(to_target.x, 0, to_target.z).normalized()
		face_direction(flat_direction, delta)
		target_visible = main.has_line_of_sight(global_position + Vector3(0, 1.45, 0), target.global_position + Vector3(0, 1.15, 0))
		if target_visible:
			target_memory = 3.0
			last_known_target_position = target.global_position
			if bomb_carrier or distance > 13.0:
				destination = target.global_position
				has_destination = true
			elif distance < 5.0:
				movement = -flat_direction * 0.7
			if strafe_timer <= 0.0:
				strafe_timer = randf_range(0.45, 1.1)
				strafe_direction *= -1.0
			if not bomb_carrier:
				movement += Vector3(-flat_direction.z, 0, flat_direction.x) * strafe_direction * 0.65
			if fire_timer <= 0.0 and distance <= weapon_stats.range:
				shoot(target)
		elif target_memory > 0.0:
			destination = last_known_target_position
			has_destination = true
		else:
			target = null
	else:
		target = null
	if bomb_carrier:
		destination = main.get_ai_objective(self)
		has_destination = true
	elif not has_destination and (target == null or not target_visible):
		destination = main.get_ai_objective(self)
		has_destination = true
	if has_destination:
		movement += follow_navigation(destination)
	if has_destination and global_position.distance_to(destination) < 1.6:
		main.update_ai_interaction(self, delta)
	movement += separation_from_allies()
	if main.is_interacting(self):
		movement = Vector3.ZERO
	movement = avoid_obstacles(movement)
	if movement.length() > 1.0:
		movement = movement.normalized()
	var speed = 3.7 * main.difficulty_speed()
	velocity.x = move_toward(velocity.x, movement.x * speed, 18.0 * delta)
	velocity.z = move_toward(velocity.z, movement.z * speed, 18.0 * delta)
	if not target_visible and movement.length() > 0.1:
		face_direction(movement, delta)
	move_and_slide()
	detect_stuck(delta, movement)
	animate_model(delta, clampf(Vector2(velocity.x, velocity.z).length() / 3.7, 0.0, 1.0))
	if muzzle_timer <= 0.0 and weapon_model:
		var flash = weapon_model.get_node_or_null("Muzzle/MuzzleFlash")
		var light = weapon_model.get_node_or_null("Muzzle/MuzzleLight")
		if flash:
			flash.visible = false
		if light:
			light.light_energy = 0.0

func follow_navigation(destination: Vector3) -> Vector3:
	if repath_timer <= 0.0 or navigation_path.is_empty() or last_navigation_destination.distance_to(destination) > 2.0:
		navigation_path = main.find_navigation_path(global_position, destination)
		navigation_index = 0
		last_navigation_destination = destination
		repath_timer = randf_range(0.45, 0.8)
	while navigation_index < navigation_path.size():
		var point = navigation_path[navigation_index]
		point.y = global_position.y
		if global_position.distance_to(point) < 0.75:
			navigation_index += 1
		else:
			break
	var direction = destination - global_position
	if navigation_index < navigation_path.size():
		direction = navigation_path[navigation_index] - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return Vector3.ZERO
	return direction.normalized()

func separation_from_allies() -> Vector3:
	var separation = Vector3.ZERO
	for other in main.get_combatants():
		if other == self or not other.alive or other.team != team:
			continue
		var offset = global_position - other.global_position
		offset.y = 0.0
		var distance = offset.length()
		var radius = 2.8 if other == main.player else 1.8
		if distance < 0.01:
			offset = Vector3.RIGHT.rotated(Vector3.UP, float(get_instance_id() % 360) * PI / 180.0)
			distance = 0.01
		if distance < radius:
			separation += offset.normalized() * (radius - distance) * 1.8
	return separation

func avoid_obstacles(direction: Vector3) -> Vector3:
	if direction.length_squared() < 0.01:
		return direction
	var normalized = direction.normalized()
	if avoid_timer > 0.0:
		return normalized.rotated(Vector3.UP, avoid_sign * 1.1) * direction.length()
	var from = global_position + Vector3(0, 0.9, 0)
	var to = from + normalized * 1.15
	if not main.has_navigation_line(from, to):
		avoid_timer = 0.45
		avoid_sign = strafe_direction
		return normalized.rotated(Vector3.UP, avoid_sign * 1.1) * direction.length()
	return direction

func detect_stuck(delta: float, intended_movement: Vector3) -> void:
	stuck_timer += delta
	if stuck_timer < 1.0:
		return
	var travelled = global_position.distance_to(last_stuck_position)
	if intended_movement.length() > 0.2 and travelled < 0.12:
		avoid_timer = 0.7
		avoid_sign *= -1.0
		repath_timer = 0.0
		if is_on_floor() and jump_cooldown <= 0.0:
			velocity.y = 6.2
			jump_cooldown = 1.8
	last_stuck_position = global_position
	stuck_timer = 0.0

func acquire_target() -> void:
	var best = null
	var best_distance = 38.0
	for other in main.get_combatants():
		if other == self or not other.alive or other.team == team:
			continue
		var distance = global_position.distance_to(other.global_position)
		if distance < best_distance and main.has_line_of_sight(global_position + Vector3(0, 1.45, 0), other.global_position + Vector3(0, 1.15, 0)):
			best = other
			best_distance = distance
	if best != null:
		if target == null:
			fire_timer = randf_range(0.25, 0.65) * main.difficulty_reaction()
		target = best
		target_memory = 3.0
		last_known_target_position = best.global_position
		if main.interaction_actor == self:
			main.clear_interaction()
	elif target == null or not is_instance_valid(target) or not target.alive or target_memory <= 0.0:
		target = null

func face_direction(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.001:
		return
	var wanted = atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, wanted, minf(1.0, delta * 9.0))

func shoot(victim) -> void:
	var weapon = weapon_stats
	var origin = global_position + Vector3(0, 1.42, 0)
	var aim = victim.global_position + Vector3(0, 1.15, 0)
	var direction = (aim - origin).normalized()
	var error = main.difficulty_accuracy() + origin.distance_to(aim) * 0.002
	direction = (direction + Vector3(randf_range(-error, error), randf_range(-error, error), randf_range(-error, error))).normalized()
	main.resolve_shot(self, origin, direction, weapon.damage * 0.58 * main.difficulty_damage(), weapon.range, weapon_index)
	if burst <= 0:
		burst = randi_range(3, 6)
	burst -= 1
	var paused = burst <= 0
	fire_timer = weapon.rate * (randf_range(1.8, 3.2) if paused else 1.0) * main.difficulty_fire_rate()
	if paused:
		burst = randi_range(3, 6)
	var flash = weapon_model.get_node_or_null("Muzzle/MuzzleFlash")
	var light = weapon_model.get_node_or_null("Muzzle/MuzzleLight")
	if flash:
		flash.visible = true
	if light:
		light.light_energy = 1.8
	muzzle_timer = 0.055
	main.play_sound("shot", -10.0, global_position)

func animate_model(delta: float, movement_amount: float) -> void:
	if model == null:
		return
	var left_leg = model.get_node_or_null("LeftLeg")
	var right_leg = model.get_node_or_null("RightLeg")
	if movement_amount > 0.1 and is_on_floor():
		var swing = sin(Time.get_ticks_msec() * 0.012) * 0.35 * movement_amount
		if left_leg:
			left_leg.rotation.x = swing
		if right_leg:
			right_leg.rotation.x = -swing
	else:
		if left_leg:
			left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, delta * 8.0)
		if right_leg:
			right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, delta * 8.0)

func take_damage(amount: float, attacker = null, headshot: bool = false) -> void:
	if not alive:
		return
	time_since_damage = 0.0
	health = maxf(0.0, health - amount)
	if attacker == main.player:
		main.on_enemy_damaged(self, amount, headshot)
	if health <= 0.0:
		die(attacker)

func die(attacker = null) -> void:
	if not alive:
		return
	alive = false
	death_started = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	target = null
	navigation_path.clear()
	var tag = get_node_or_null("NameTag")
	if tag:
		tag.visible = false
	main.on_enemy_died(self, attacker)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(model, "rotation:x", -PI * 0.48, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(model, "position:y", 0.22, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func reset(spawn_position: Vector3) -> void:
	global_position = spawn_position
	home_position = spawn_position
	health = 100.0
	alive = true
	death_started = false
	time_since_damage = 0.0
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	velocity = Vector3.ZERO
	target = null
	think_timer = randf_range(0.0, 0.3)
	fire_timer = randf_range(0.2, 0.7)
	navigation_path.clear()
	navigation_index = 0
	repath_timer = 0.0
	last_navigation_destination = Vector3.ZERO
	target_memory = 0.0
	avoid_timer = 0.0
	stuck_timer = 0.0
	last_stuck_position = spawn_position
	jump_cooldown = 0.0
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	model.visible = true
	var tag = get_node_or_null("NameTag")
	if tag:
		tag.visible = true

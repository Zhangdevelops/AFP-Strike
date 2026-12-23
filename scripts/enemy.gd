extends CharacterBody3D

const Proc = preload("res://scripts/procedural.gd")

var main
var team = 1
var health = 100.0
var alive = true
var weapon_index = 0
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

func _ready() -> void:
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
	if think_timer <= 0.0:
		think_timer = randf_range(0.18, 0.32)
		acquire_target()
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	var movement = Vector3.ZERO
	if target != null and is_instance_valid(target) and target.alive:
		var to_target = target.global_position - global_position
		var distance = to_target.length()
		var flat_direction = Vector3(to_target.x, 0, to_target.z).normalized()
		face_direction(flat_direction, delta)
		if distance > 13.0:
			movement = flat_direction
		elif distance < 5.0:
			movement = -flat_direction * 0.7
		if strafe_timer <= 0.0:
			strafe_timer = randf_range(0.45, 1.1)
			strafe_direction *= -1.0
		movement += Vector3(-flat_direction.z, 0, flat_direction.x) * strafe_direction * 0.65
		if main.has_line_of_sight(global_position + Vector3(0, 1.45, 0), target.global_position + Vector3(0, 1.15, 0)):
			if fire_timer <= 0.0:
				shoot(target)
	else:
		target = null
		objective = main.get_ai_objective(self)
		var to_objective = objective - global_position
		to_objective.y = 0
		if to_objective.length() > 1.4:
			movement = to_objective.normalized()
			face_direction(to_objective.normalized(), delta)
		else:
			main.update_ai_interaction(self, delta)
	if main.is_interacting(self):
		movement = Vector3.ZERO
	var speed = 3.7 * main.difficulty_speed()
	velocity.x = move_toward(velocity.x, movement.x * speed, 18.0 * delta)
	velocity.z = move_toward(velocity.z, movement.z * speed, 18.0 * delta)
	move_and_slide()
	animate_model(delta, movement.length())
	if muzzle_timer <= 0.0 and weapon_model:
		var flash = weapon_model.get_node_or_null("Muzzle/MuzzleFlash")
		var light = weapon_model.get_node_or_null("Muzzle/MuzzleLight")
		if flash:
			flash.visible = false
		if light:
			light.light_energy = 0.0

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
		if main.interaction_actor == self:
			main.clear_interaction()
		target = best
	else:
		target = null

func face_direction(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.001:
		return
	var wanted = atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, wanted, minf(1.0, delta * 9.0))

func shoot(victim) -> void:
	var weapon = Proc.weapon_data()[weapon_index]
	var origin = global_position + Vector3(0, 1.42, 0)
	var aim = victim.global_position + Vector3(0, 1.15, 0)
	var direction = (aim - origin).normalized()
	var error = main.difficulty_accuracy() + origin.distance_to(aim) * 0.002
	direction = (direction + Vector3(randf_range(-error, error), randf_range(-error, error), randf_range(-error, error))).normalized()
	main.resolve_shot(self, origin, direction, weapon.damage * 0.58 * main.difficulty_damage(), weapon.range, weapon_index)
	if burst <= 0:
		burst = randi_range(2, 5)
	burst -= 1
	fire_timer = weapon.rate * (1.0 if burst > 0 else randf_range(1.8, 3.2)) * main.difficulty_fire_rate()
	if burst <= 0:
		burst = randi_range(2, 5)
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
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	velocity = Vector3.ZERO
	target = null
	think_timer = randf_range(0.0, 0.3)
	fire_timer = randf_range(0.2, 0.7)
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	model.visible = true
	var tag = get_node_or_null("NameTag")
	if tag:
		tag.visible = true

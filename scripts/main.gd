extends Node3D

const Proc = preload("res://scripts/procedural.gd")
const Blood = preload("res://scripts/blood.gd")
const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const BombScript = preload("res://scripts/bomb.gd")
const HudScript = preload("res://scripts/hud.gd")

enum GameState { MENU, PLAYING, PAUSED, ROUND_OVER }

var state = GameState.MENU
var map_index = 0
var mode = "sd"
var difficulty = "medium"
var map_data = {}
var world_root: Node3D
var actors_root: Node3D
var effects_root: Node3D
var menu_camera: Camera3D
var player = null
var allies = []
var enemies = []
var bomb = null
var hud = null
var hud_layer: CanvasLayer
var round_number = 1
var scores = [0, 0]
var round_wins = [0, 0]
var match_target = 5
var match_over = false
var match_winner = -1
var round_time = 90.0
var attack_team = 0
var interaction_actor = null
var interaction_kind = ""
var interaction_progress = 0.0
var reloading_text = ""
var respawn_queue = []
var player_respawn_timer = 0.0
var sound_cache = {}
var navigation: AStar3D
var navigation_points: Array = []
var navigation_generation = 0

func _ready() -> void:
	randomize()
	setup_input()
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	hud = HudScript.new()
	hud.main = self
	hud_layer.add_child(hud)
	return_to_menu()

func setup_input() -> void:
	add_key_action("move_forward", KEY_W)
	add_key_action("move_back", KEY_S)
	add_key_action("move_left", KEY_A)
	add_key_action("move_right", KEY_D)
	add_key_action("jump", KEY_SPACE)
	add_key_action("sprint", KEY_SHIFT)
	add_key_action("crouch", KEY_CTRL)
	add_key_action("slide", KEY_C)
	add_key_action("interact", KEY_E)
	add_mouse_action("fire", MOUSE_BUTTON_LEFT)
	add_mouse_action("aim", MOUSE_BUTTON_RIGHT)

func add_key_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event = InputEventKey.new()
	event.physical_keycode = key
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func add_mouse_action(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event = InputEventMouseButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if state == GameState.PLAYING:
			pause_game()
		elif state == GameState.PAUSED:
			resume_game()

func _process(delta: float) -> void:
	if state == GameState.PLAYING:
		if mode == "sd" and bomb != null and is_instance_valid(bomb) and not bomb.planted:
			round_time = maxf(0.0, round_time - delta)
			if round_time <= 0.0:
				end_round(1 - attack_team)
		update_respawns(delta)
		reloading_text = "RELOADING  //  " + player.weapons[player.current_weapon].name if player != null and is_instance_valid(player) and player.reloading else ""
		if interaction_actor != null and (not is_instance_valid(interaction_actor) or not interaction_actor.alive):
			clear_interaction()
	elif state == GameState.MENU and menu_camera != null and is_instance_valid(menu_camera):
		menu_camera.rotation.y += delta * 0.025

func return_to_menu() -> void:
	map_index = 0
	state = GameState.MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_interaction()
	build_world(0)
	menu_camera = Camera3D.new()
	menu_camera.position = Vector3(27, 19, 27)
	world_root.add_child(menu_camera)
	menu_camera.look_at(Vector3(0, 0, 0))
	menu_camera.current = true
	if hud:
		hud.show_menu()

func start_game(selected_map: int, selected_mode: String, selected_difficulty: String) -> void:
	map_index = clampi(selected_map, 0, 1)
	mode = selected_mode
	difficulty = selected_difficulty
	round_number = 1
	scores = [0, 0]
	round_wins = [0, 0]
	match_target = 5 if mode == "sd" else 3
	match_over = false
	match_winner = -1
	start_round()

func start_round() -> void:
	state = GameState.PLAYING
	clear_interaction()
	clear_actors()
	build_world(map_index)
	attack_team = 0 if round_number % 2 == 1 else 1
	round_time = 90.0
	player_respawn_timer = 0.0
	respawn_queue.clear()
	spawn_player()
	spawn_ai()
	if mode == "sd":
		spawn_bomb()
	if hud:
		hud.show_game()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	speak("AFP Strike, moving out. Watch your left!", "AFP")
	notify("ROUND " + str(round_number) + "  //  " + ("HARBOR 07" if map_index == 0 else "HIGHLAND RELAY"), "objective")

func build_world(selected_map: int) -> void:
	if world_root != null and is_instance_valid(world_root):
		remove_child(world_root)
		world_root.queue_free()
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)
	map_data = Proc.build_map(world_root, selected_map)
	navigation_generation += 1
	navigation = null
	navigation_points.clear()
	call_deferred("build_navigation", navigation_generation)
	actors_root = Node3D.new()
	actors_root.name = "Actors"
	world_root.add_child(actors_root)
	effects_root = Node3D.new()
	effects_root.name = "Effects"
	world_root.add_child(effects_root)
	build_environment()
	menu_camera = null
	player = null
	allies.clear()
	enemies.clear()
	bomb = null

func build_navigation(generation: int) -> void:
	await get_tree().physics_frame
	if generation != navigation_generation or not is_inside_tree() or map_data.is_empty():
		return
	navigation = AStar3D.new()
	navigation_points.clear()
	var candidates: Array = []
	for point in map_data.get("nav", []):
		candidates.append(point)
	candidates.append(map_data.player_spawn)
	candidates.append(map_data.enemy_spawn)
	for site in map_data.sites:
		candidates.append(site.position)
	var bounds = float(map_data.get("bounds", 36.0))
	var x = -bounds + 2.0
	while x <= bounds - 2.0:
		var z = -bounds + 2.0
		while z <= bounds - 2.0:
			candidates.append(Vector3(x, 0.1, z))
			z += 4.0
		x += 4.0
	for candidate in candidates:
		var point = candidate
		point.y = 0.1
		if not is_navigation_position_clear(point):
			continue
		var duplicate = false
		for existing in navigation_points:
			if existing.distance_to(point) < 0.5:
				duplicate = true
				break
		if duplicate:
			continue
		var id = navigation_points.size()
		navigation_points.append(point)
		navigation.add_point(id, point)
	for i in range(navigation_points.size()):
		for j in range(i + 1, navigation_points.size()):
			var distance = navigation_points[i].distance_to(navigation_points[j])
			if distance > 6.0:
				continue
			var from = navigation_points[i] + Vector3(0, 1.0, 0)
			var to = navigation_points[j] + Vector3(0, 1.0, 0)
			if has_navigation_line(from, to):
				navigation.connect_points(i, j)

func is_navigation_position_clear(point: Vector3) -> bool:
	var shape = CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.7
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3(0, 0.95, 0))
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func has_navigation_line(from: Vector3, to: Vector3) -> bool:
	var query = PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func nearest_navigation_point(position: Vector3) -> int:
	var best = -1
	var best_score = INF
	for i in range(navigation_points.size()):
		var point = navigation_points[i]
		var score = position.distance_to(point)
		var from = position + Vector3(0, 1.0, 0)
		var to = point + Vector3(0, 1.0, 0)
		if not has_navigation_line(from, to):
			score += 4.0
		if score < best_score:
			best_score = score
			best = i
	return best

func find_navigation_path(from: Vector3, to: Vector3) -> Array:
	if navigation == null or navigation_points.is_empty():
		return [to]
	var eye_offset = Vector3(0, 1.0, 0)
	if has_navigation_line(from + eye_offset, to + eye_offset):
		return [to]
	var start_id = nearest_navigation_point(from)
	var end_id = nearest_navigation_point(to)
	if start_id < 0 or end_id < 0:
		return [to]
	var path: Array = []
	for point in navigation.get_point_path(start_id, end_id):
		path.append(point)
	if path.is_empty():
		return [to]
	var last = path[path.size() - 1]
	if has_navigation_line(last + eye_offset, to + eye_offset):
		path.append(to)
	return path

func build_environment() -> void:
	var environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#101f3d") if map_index == 0 else Color("#243e5c")
	sky_material.sky_horizon_color = Color("#d59a72") if map_index == 0 else Color("#a9bbc5")
	sky_material.ground_bottom_color = Color("#11171e")
	sky_material.ground_horizon_color = Color("#806e5c")
	sky_material.sky_curve = 0.15
	sky_material.ground_curve = 0.10
	sky_material.sky_energy_multiplier = 1.15
	sky_material.ground_energy_multiplier = 0.75
	sky_material.sun_angle_max = 20.0
	sky_material.sun_curve = 0.10
	sky_material.sky_cover = Proc.cloud_texture()
	sky_material.sky_cover_modulate = Color(1, 1, 1, 0.35)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.ambient_light_sky_contribution = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.18
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_light_color = Color("#9b8875") if map_index == 0 else Color("#a9b6b4")
	environment.fog_light_energy = 0.8
	environment.fog_sun_scatter = 0.2
	environment.fog_density = 0.008
	environment.fog_aerial_perspective = 0.4
	environment.fog_sky_affect = 0.2
	environment.fog_height = 2.0
	environment.fog_height_density = 0.02
	if OS.has_feature("desktop"):
		environment.ssao_enabled = true
		environment.ssao_radius = 2.0
		environment.ssao_intensity = 2.4
		environment.ssao_power = 1.5
		environment.ssao_detail = 0.5
		environment.glow_enabled = true
		environment.glow_intensity = 0.75
		environment.glow_strength = 1.0
		environment.glow_bloom = 0.08
		environment.glow_hdr_threshold = 0.9
		environment.glow_hdr_scale = 2.0
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_density = 0.02
		environment.volumetric_fog_albedo = Color("#b7a58e")
		environment.volumetric_fog_emission = Color("#28303a")
		environment.volumetric_fog_emission_energy = 0.2
		environment.volumetric_fog_length = 40.0
		environment.volumetric_fog_detail_spread = 1.0
		environment.volumetric_fog_sky_affect = 0.2
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.05
	environment.adjustment_contrast = 1.15
	environment.adjustment_saturation = 1.08
	var world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	world_root.add_child(world_environment)
	var sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_color = Color("#ffd6a0") if map_index == 0 else Color("#e5efff")
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.5
	sun.light_volumetric_fog_energy = 1.2
	sun.directional_shadow_max_distance = 120.0
	world_root.add_child(sun)
	for site in map_data.sites:
		var light = OmniLight3D.new()
		light.position = site.position + Vector3(0, 2.5, 0)
		light.light_color = Color("#ff6652") if site.name == "A" else Color("#ffd36a")
		light.light_energy = 2.0
		light.omni_range = 10.0
		world_root.add_child(light)
	var fill_light = OmniLight3D.new()
	fill_light.name = "SkyFill"
	fill_light.position = Vector3(0, 8, 12)
	fill_light.light_color = Color("#8fb7e8")
	fill_light.light_energy = 0.7
	fill_light.omni_range = 35.0
	world_root.add_child(fill_light)

func spawn_player() -> void:
	player = PlayerScript.new()
	player.main = self
	player.team = 0
	player.position = map_data.player_spawn
	actors_root.add_child(player)
	player.reset(map_data.player_spawn)

func spawn_ai() -> void:
	for i in range(2):
		var ally = EnemyScript.new()
		ally.main = self
		ally.team = 0
		ally.weapon_index = 1 if i == 0 else 2
		var offset = Vector3(-2.5 + i * 5.0, 0, 2.0 + i * 2.0)
		ally.position = map_data.player_spawn + offset
		actors_root.add_child(ally)
		allies.append(ally)
	for i in range(5):
		var enemy = EnemyScript.new()
		enemy.main = self
		enemy.team = 1
		enemy.weapon_index = [0, 1, 2, 4, 0][i]
		var angle = TAU * float(i) / 5.0
		var offset = Vector3(sin(angle) * 4.0, 0, cos(angle) * 4.0)
		enemy.position = map_data.enemy_spawn + offset
		actors_root.add_child(enemy)
		enemies.append(enemy)

func spawn_bomb() -> void:
	bomb = BombScript.new()
	bomb.main = self
	actors_root.add_child(bomb)
	bomb.reset_bomb()
	if attack_team == 0:
		bomb.pick_up(player)
	else:
		bomb.pick_up(enemies[0])

func clear_actors() -> void:
	if actors_root != null and is_instance_valid(actors_root):
		for child in actors_root.get_children():
			actors_root.remove_child(child)
			child.queue_free()
	player = null
	allies.clear()
	enemies.clear()
	bomb = null
	interaction_actor = null

func pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hud:
		hud.show_pause()

func resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud:
		hud.show_game()

func next_round() -> void:
	if match_over:
		start_game(map_index, mode, difficulty)
		return
	round_number += 1
	if mode == "tdm":
		scores = [0, 0]
	start_round()

func is_playing() -> bool:
	return state == GameState.PLAYING

func get_combatants() -> Array:
	var result = []
	if player != null and is_instance_valid(player):
		result.append(player)
	for actor in allies + enemies:
		if actor != null and is_instance_valid(actor):
			result.append(actor)
	return result

func difficulty_speed() -> float:
	return {"easy": 0.78, "medium": 1.0, "hard": 1.22}.get(difficulty, 1.0)

func difficulty_reaction() -> float:
	return {"easy": 1.45, "medium": 1.0, "hard": 0.65}.get(difficulty, 1.0)

func difficulty_accuracy() -> float:
	return {"easy": 0.075, "medium": 0.035, "hard": 0.014}.get(difficulty, 0.035)

func difficulty_damage() -> float:
	return {"easy": 0.65, "medium": 1.0, "hard": 1.35}.get(difficulty, 1.0)

func difficulty_fire_rate() -> float:
	return {"easy": 1.35, "medium": 1.0, "hard": 0.72}.get(difficulty, 1.0)

func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var query = PhysicsRayQueryParameters3D.create(from, to, 1)
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty()

func resolve_shot(shooter, origin: Vector3, direction: Vector3, damage: float, shot_range: float, weapon_index: int) -> void:
	var query = PhysicsRayQueryParameters3D.create(origin, origin + direction * shot_range, 1 | 2 | 4)
	query.exclude = [shooter.get_rid()]
	query.collide_with_areas = false
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	var end = origin + direction * shot_range
	if not result.is_empty():
		end = result.position
		var collider = result.collider
		if collider != null and collider.has_method("take_damage") and collider.alive and collider.team != shooter.team:
			var headshot = result.position.y > collider.global_position.y + 1.45
			var falloff = clampf(1.0 - origin.distance_to(end) / shot_range * 0.35, 0.65, 1.0)
			collider.take_damage(damage * falloff * (1.8 if headshot else 1.0), shooter, headshot)
			Blood.spawn(effects_root, end, direction, result.normal)
			spawn_impact(end, Color("#ff8b5a"))
			if shooter == player:
				hud.hit_marker = 0.18
				play_sound("hit", -10.0)
		else:
			spawn_impact(end, Color("#d7c29a"))
	spawn_tracer(origin + direction * 0.45, end, shooter.team)

func spawn_tracer(start: Vector3, end: Vector3, team: int) -> void:
	var mesh = ImmediateMesh.new()
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color("#8fc7ff") if team == 0 else Color("#ff9b72")
	mat.albedo_color = mat.emission
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	mesh.surface_add_vertex(start)
	mesh.surface_add_vertex(end)
	mesh.surface_end()
	var tracer = MeshInstance3D.new()
	tracer.mesh = mesh
	effects_root.add_child(tracer)
	get_tree().create_timer(0.065).timeout.connect(tracer.queue_free)

func spawn_impact(position: Vector3, tint: Color) -> void:
	var particles = CPUParticles3D.new()
	particles.position = position
	particles.amount = maxi(1, int(8.0 * Proc.particle_scale()))
	particles.lifetime = 0.35
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 4.0
	particles.gravity = Vector3(0, -9, 0)
	particles.color = tint
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.025, 0.025, 0.025)
	particles.mesh = mesh
	effects_root.add_child(particles)
	particles.emitting = true
	get_tree().create_timer(0.5).timeout.connect(particles.queue_free)

func spawn_explosion(position: Vector3) -> void:
	for i in range(3):
		var particles = CPUParticles3D.new()
		particles.position = position + Vector3(0, 0.4, 0)
		particles.amount = maxi(1, int(28.0 * Proc.particle_scale()))
		particles.lifetime = 0.8 + i * 0.2
		particles.one_shot = true
		particles.explosiveness = 1.0
		particles.direction = Vector3.UP
		particles.spread = 180.0
		particles.initial_velocity_min = 3.0 + i
		particles.initial_velocity_max = 9.0 + i * 2.0
		particles.gravity = Vector3(0, -6, 0)
		particles.color = [Color("#ffcf6a"), Color("#ff6538"), Color("#4b4b4b")][i]
		var mesh = SphereMesh.new()
		mesh.radius = 0.08 + i * 0.03
		mesh.height = mesh.radius * 2.0
		particles.mesh = mesh
		effects_root.add_child(particles)
		particles.emitting = true
		get_tree().create_timer(1.5).timeout.connect(particles.queue_free)
	var light = OmniLight3D.new()
	light.position = position + Vector3(0, 1, 0)
	light.light_color = Color("#ff8a3c")
	light.light_energy = 5.0
	light.omni_range = 18.0
	effects_root.add_child(light)
	var tween = create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.5)
	tween.tween_callback(light.queue_free)
	if player != null and is_instance_valid(player):
		player.add_shake(1.0)

func play_sound(kind: String, volume_db: float = 0.0, position = null) -> void:
	if not sound_cache.has(kind):
		sound_cache[kind] = Proc.make_sound(kind)
	if position == null:
		var audio = AudioStreamPlayer.new()
		audio.stream = sound_cache[kind]
		audio.volume_db = volume_db
		add_child(audio)
		audio.finished.connect(audio.queue_free)
		audio.play()
	else:
		var audio = AudioStreamPlayer3D.new()
		audio.stream = sound_cache[kind]
		audio.volume_db = volume_db
		audio.position = position
		audio.max_distance = 65.0
		add_child(audio)
		audio.finished.connect(audio.queue_free)
		audio.play()

func speak(text: String, speaker: String = "AFP") -> void:
	if hud:
		hud.show_subtitle(speaker, text)
	play_sound("radio", -12.0)
	if Engine.has_singleton("TextToSpeech"):
		var tts = Engine.get_singleton("TextToSpeech")
		if tts != null and tts.has_method("speak"):
			tts.call("speak", text)

func notify(text: String, kind: String = "info") -> void:
	if hud:
		hud.add_feed(text, kind)

func on_player_damaged(amount: float, attacker = null, headshot: bool = false) -> void:
	if hud:
		hud.damage_flash = 1.0
	if player != null and is_instance_valid(player):
		player.add_shake(0.22 + amount * 0.003)

func on_enemy_damaged(actor, amount: float, headshot: bool) -> void:
	if hud:
		hud.hit_marker = 0.18

func on_player_died(actor, attacker = null) -> void:
	if bomb != null and is_instance_valid(bomb) and bomb.carrier == actor:
		bomb.drop_bomb(actor.global_position)
	clear_interaction()
	notify("YOU WERE ELIMINATED", "warning")
	speak("Man down! Cover the site!", "AFP")
	if mode == "tdm":
		if attacker != null and is_instance_valid(attacker):
			scores[attacker.team] += 1
		player_respawn_timer = 3.0
		if scores[0] >= 20 or scores[1] >= 20:
			end_round(0 if scores[0] >= 20 else 1)
	else:
		check_round_elimination()

func on_enemy_died(actor, attacker = null) -> void:
	if bomb != null and is_instance_valid(bomb) and bomb.carrier == actor:
		bomb.drop_bomb(actor.global_position)
	if actor.team == 0:
		notify("AFP ALLY DOWN", "warning")
	elif attacker == player:
		notify("YOU  ⟶  " + str(actor.display_name), "kill")
	else:
		notify("VESPER DOWN", "kill")
	if attacker != null and is_instance_valid(attacker) and attacker.team != actor.team and mode == "tdm":
		scores[attacker.team] += 1
	if mode == "tdm":
		respawn_queue.append({"actor": actor, "time": 3.0})
		if scores[0] >= 20 or scores[1] >= 20:
			end_round(0 if scores[0] >= 20 else 1)
	else:
		check_round_elimination()

func check_round_elimination() -> void:
	if mode != "sd" or state != GameState.PLAYING:
		return
	var attackers_alive = false
	var defenders_alive = false
	for actor in get_combatants():
		if not actor.alive:
			continue
		if actor.team == attack_team:
			attackers_alive = true
		else:
			defenders_alive = true
	if not defenders_alive:
		end_round(attack_team)
	elif not attackers_alive and (bomb == null or not bomb.planted):
		end_round(1 - attack_team)

func update_respawns(delta: float) -> void:
	if player_respawn_timer > 0.0:
		player_respawn_timer -= delta
		if player_respawn_timer <= 0.0 and player != null and is_instance_valid(player) and not player.alive:
			player.reset(map_data.player_spawn)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in range(respawn_queue.size() - 1, -1, -1):
		var item = respawn_queue[i]
		item.time -= delta
		if item.time <= 0.0:
			var actor = item.actor
			if actor != null and is_instance_valid(actor) and not actor.alive:
				var spawn = map_data.player_spawn if actor.team == 0 else map_data.enemy_spawn
				actor.reset(spawn + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
			respawn_queue.remove_at(i)

func end_round(winner: int) -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.ROUND_OVER
	if mode == "sd":
		scores[winner] += 1
	round_wins[winner] += 1
	if round_wins[winner] >= match_target:
		match_over = true
		match_winner = winner
	clear_interaction()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hud:
		hud.show_round_over(winner, scores)

func objective_text() -> String:
	if mode == "tdm":
		return "ELIMINATE VESPER  //  FIRST TO 20"
	if bomb == null or not is_instance_valid(bomb):
		return "SECURE THE AREA"
	if bomb.planted:
		return "DEFUSE THE BOMB  //  HOLD E" if player.team != attack_team else "PROTECT THE BOMB"
	if bomb.carrier == player:
		return "PLANT AT SITE A OR B  //  HOLD E"
	if bomb.carrier == null:
		return "RECOVER THE BOMB" if player.team == attack_team else "STOP THE ATTACK"
	return "ESCORT THE BOMB CARRIER" if player.team == attack_team else "DEFEND SITE A / B"

func get_ai_objective(actor) -> Vector3:
	if mode == "tdm":
		var nearest = null
		var nearest_distance = INF
		for other in get_combatants():
			if other == actor or not other.alive or other.team == actor.team:
				continue
			var distance = actor.global_position.distance_to(other.global_position)
			if distance < nearest_distance:
				nearest = other
				nearest_distance = distance
		return nearest.global_position if nearest != null else Vector3.ZERO
	if bomb == null or not is_instance_valid(bomb):
		return map_data.enemy_spawn
	if bomb.planted:
		return bomb.global_position
	if bomb.carrier == actor:
		return nearest_site(actor.global_position).position
	if bomb.carrier != null:
		return nearest_site(actor.global_position).position
	if actor.team == attack_team:
		return bomb.global_position
	return nearest_site(actor.global_position).position

func nearest_site(position: Vector3) -> Dictionary:
	var best = map_data.sites[0]
	var best_distance = INF
	for site in map_data.sites:
		var distance = position.distance_to(site.position)
		if distance < best_distance:
			best = site
			best_distance = distance
	return best

func at_site(actor) -> int:
	for i in range(map_data.sites.size()):
		if actor.global_position.distance_to(map_data.sites[i].position) < 3.4:
			return i
	return -1

func update_player_interaction(actor, delta: float, holding: bool) -> void:
	if mode != "sd" or state != GameState.PLAYING or bomb == null or not is_instance_valid(bomb):
		return
	if bomb.planted:
		if actor.team != attack_team and actor.global_position.distance_to(bomb.global_position) < 2.2:
			update_interaction(actor, delta, "defuse", 5.0, holding)
		elif interaction_actor == actor:
			clear_interaction()
		return
	if bomb.carrier == null and actor.team == attack_team and actor.global_position.distance_to(bomb.global_position) < 1.7:
		if holding:
			bomb.pick_up(actor)
			clear_interaction()
		return
	if bomb.carrier == actor and actor.team == attack_team and at_site(actor) >= 0:
		update_interaction(actor, delta, "plant", 3.0, holding)
	elif interaction_actor == actor:
		clear_interaction()

func update_ai_interaction(actor, delta: float) -> void:
	if mode != "sd" or state != GameState.PLAYING or bomb == null or not is_instance_valid(bomb):
		return
	if bomb.planted and actor.team != attack_team and actor.global_position.distance_to(bomb.global_position) < 2.2:
		update_interaction(actor, delta, "defuse", 5.0, true)
	elif not bomb.planted and bomb.carrier == actor and actor.team == attack_team and at_site(actor) >= 0:
		update_interaction(actor, delta, "plant", 3.0, true)
	elif not bomb.planted and bomb.carrier == null and actor.team == attack_team and actor.global_position.distance_to(bomb.global_position) < 1.7:
		bomb.pick_up(actor)
	elif interaction_actor == actor:
		clear_interaction()

func update_interaction(actor, delta: float, kind: String, duration: float, wants: bool) -> void:
	if not wants:
		if interaction_actor == actor:
			clear_interaction()
		return
	if interaction_actor != null and is_instance_valid(interaction_actor) and interaction_actor != actor:
		return
	if interaction_actor != actor or interaction_kind != kind:
		interaction_actor = actor
		interaction_kind = kind
		interaction_progress = 0.0
		if actor == player:
			if kind == "plant":
				speak("Plant the bomb—cover me!", "AFP")
			elif kind == "defuse":
				speak("Defusing—hold position!", "AFP")
	interaction_progress += delta
	if interaction_progress >= duration:
		var completed_actor = interaction_actor
		var completed_kind = interaction_kind
		clear_interaction()
		if completed_kind == "plant" and bomb.carrier == completed_actor and at_site(completed_actor) >= 0:
			bomb.plant_bomb(completed_actor.global_position, at_site(completed_actor))
		elif completed_kind == "defuse" and bomb.planted:
			bomb.defuse_bomb()

func clear_interaction() -> void:
	interaction_actor = null
	interaction_kind = ""
	interaction_progress = 0.0
	reloading_text = ""

func is_interacting(actor) -> bool:
	return interaction_actor == actor and interaction_progress > 0.0

func interaction_duration() -> float:
	return {"plant": 3.0, "defuse": 5.0}.get(interaction_kind, 1.0)

func on_bomb_planted(planted_bomb, site: int) -> void:
	play_sound("plant", -3.0, planted_bomb.global_position)
	notify("BOMB PLANTED AT SITE " + map_data.sites[site].name, "objective")
	speak("Bomb planted—defend it!", "VESPER" if attack_team == 1 else "AFP")

func on_bomb_defused(defused_bomb) -> void:
	play_sound("defuse", -3.0, defused_bomb.global_position)
	notify("BOMB DEFUSED", "objective")
	end_round(1 - attack_team)

func on_bomb_exploded(exploded_bomb) -> void:
	spawn_explosion(exploded_bomb.global_position)
	play_sound("explosion", 0.0, exploded_bomb.global_position)
	notify("BOMB DETONATED", "warning")
	end_round(attack_team)

extends RigidBody3D

const Proc = preload("res://scripts/procedural.gd")

var main
var carrier = null
var planted = false
var defused = false
var exploded = false
var timer = 40.0
var site_index = -1
var beep_timer = 0.0
var model: Node3D
var led: MeshInstance3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	mass = 2.0
	gravity_scale = 1.0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var physics_material = PhysicsMaterial.new()
	physics_material.friction = 0.85
	physics_material.bounce = 0.18
	physics_material_override = physics_material
	var shape = CollisionShape3D.new()
	var box_shape = BoxShape3D.new()
	box_shape.size = Vector3(0.56, 0.28, 0.42)
	shape.shape = box_shape
	shape.position = Vector3(0, 0.12, 0)
	add_child(shape)
	model = Proc.build_bomb_model()
	add_child(model)
	led = model.get_node_or_null("LED")
	freeze = true
	visible = false

func _physics_process(delta: float) -> void:
	if main == null:
		return
	if carrier != null and is_instance_valid(carrier) and not planted and not defused and not exploded:
		freeze = true
		global_position = carrier.global_position + Vector3(0, 0.38, 0)
		visible = carrier != main.player
	else:
		visible = not defused and not exploded
	if planted and not defused and not exploded and main.is_playing():
		timer = maxf(0.0, timer - delta)
		beep_timer -= delta
		var interval = 0.22 if timer < 10.0 else (0.5 if timer < 20.0 else 1.0)
		if beep_timer <= 0.0:
			beep_timer = interval
			main.play_sound("beep", -5.0, global_position)
		if led:
			led.visible = fmod(Time.get_ticks_msec() * 0.001, interval * 2.0) < interval * 0.5
		if timer <= 0.0:
			exploded = true
			main.on_bomb_exploded(self)

func pick_up(actor) -> void:
	carrier = actor
	planted = false
	defused = false
	exploded = false
	freeze = true
	collision_layer = 0
	visible = actor != main.player
	main.notify("BOMB SECURED  //  MOVE TO SITE A OR B", "objective")
	if actor == main.player:
		main.speak("Bomb secured. Moving to the site!", "AFP")

func drop_bomb(drop_position: Vector3) -> void:
	carrier = null
	planted = false
	defused = false
	exploded = false
	freeze = false
	collision_layer = 4
	global_position = drop_position + Vector3(0, 0.45, 0)
	linear_velocity = Vector3(0, 2.0, 0)
	visible = true
	main.notify("BOMB DROPPED  //  RECOVER IT", "warning")

func plant_bomb(plant_position: Vector3, site: int) -> void:
	carrier = null
	planted = true
	defused = false
	exploded = false
	site_index = site
	timer = 40.0
	beep_timer = 0.0
	freeze = true
	collision_layer = 0
	global_position = plant_position + Vector3(0, 0.08, 0)
	visible = true
	main.on_bomb_planted(self, site)

func defuse_bomb() -> void:
	if defused or exploded:
		return
	defused = true
	planted = false
	freeze = true
	collision_layer = 0
	visible = false
	main.on_bomb_defused(self)

func reset_bomb() -> void:
	carrier = null
	planted = false
	defused = false
	exploded = false
	timer = 40.0
	site_index = -1
	freeze = true
	collision_layer = 0
	visible = false

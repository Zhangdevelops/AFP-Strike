extends RefCounted

const Proc = preload("res://scripts/procedural.gd")

static func spawn(parent: Node3D, position: Vector3, direction: Vector3, normal: Vector3) -> void:
	var safe_direction = direction.normalized()
	if safe_direction.length_squared() < 0.001:
		safe_direction = Vector3.FORWARD
	var safe_normal = normal.normalized()
	if safe_normal.length_squared() < 0.001:
		safe_normal = Vector3.UP
	_burst(parent, position, safe_direction, {
		"amount": 18,
		"lifetime": 0.38,
		"speed_min": 2.0,
		"speed_max": 5.0,
		"radius": 0.012,
		"color": Color(0.55, 0.015, 0.015, 0.85),
		"gravity": -5.0,
		"spread": 28.0
	})
	_burst(parent, position, safe_direction, {
		"amount": 12,
		"lifetime": 0.85,
		"speed_min": 2.5,
		"speed_max": 6.5,
		"radius": 0.022,
		"color": Color(0.42, 0.008, 0.008, 1.0),
		"gravity": -12.0,
		"spread": 42.0
	})
	_stain(parent, position, safe_normal)

static func _burst(parent: Node3D, pos: Vector3, dir: Vector3, config: Dictionary) -> void:
	var particles = CPUParticles3D.new()
	particles.position = pos
	particles.amount = maxi(1, int(float(config["amount"]) * Proc.particle_scale()))
	particles.lifetime = config["lifetime"]
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.local_coords = false
	particles.direction = dir
	particles.spread = config["spread"]
	particles.initial_velocity_min = config["speed_min"]
	particles.initial_velocity_max = config["speed_max"]
	particles.gravity = Vector3(0, config["gravity"], 0)
	particles.color = config["color"]
	var mesh = SphereMesh.new()
	mesh.radius = config["radius"]
	mesh.height = config["radius"] * 2.0
	particles.mesh = mesh
	parent.add_child(particles)
	particles.emitting = true
	var lifetime = float(config["lifetime"])
	parent.get_tree().create_timer(lifetime + 0.4).timeout.connect(particles.queue_free)

static func _stain(parent: Node3D, position: Vector3, normal: Vector3) -> void:
	var stain = MeshInstance3D.new()
	var mesh = SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	stain.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.32, 0.008, 0.008, 0.72)
	stain.material_override = mat
	stain.position = position + normal * 0.012
	stain.quaternion = Quaternion(Vector3.UP, normal)
	stain.scale = Vector3(1.0, 0.12, 1.0)
	parent.add_child(stain)
	var tween = stain.create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(mat, "albedo_color:a", 0.0, 1.5)
	tween.tween_callback(stain.queue_free)

extends RefCounted

static var _pbr_texture_cache: Dictionary = {}
static var _cloud_texture_cache = null
static var _weapon_data_cache: Array = []

static func color(hex: String) -> Color:
	return Color.html(hex)

static func material(tint: Color, roughness: float = 0.8, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	if emission != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = 1.8
	return mat

static func textured_material(base: Color, accent: Color, kind: int, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var cache_key = "%s|%s|%d|%.3f|%.3f" % [base.to_html(), accent.to_html(), kind, roughness, metallic]
	if _pbr_texture_cache.has(cache_key):
		return _pbr_texture_cache[cache_key]
	var size = 128
	var albedo = Image.create(size, size, false, Image.FORMAT_RGB8)
	var normal = Image.create(size, size, false, Image.FORMAT_RGB8)
	var rough = Image.create(size, size, false, Image.FORMAT_RGB8)
	var heights = PackedFloat32Array()
	heights.resize(size * size)
	var seed_value = 7319 + kind * 977 + int(base.r * 1000) + int(accent.g * 1000)
	for y in range(size):
		for x in range(size):
			var nx = float(x) / size
			var ny = float(y) / size
			var broad = _fbm(nx * 4.0, ny * 4.0, seed_value)
			var detail = _noise2(nx * 24.0, ny * 24.0, seed_value + 101)
			var fine = _hash2(x, y, seed_value + 202)
			var height = 0.45 + broad * 0.25 + (detail - 0.5) * 0.08
			var pixel = base.lerp(accent, clampf((broad - 0.45) * 0.8, 0.0, 0.65))
			pixel = _shade(pixel, (detail - 0.5) * 0.16)
			match kind:
				1:
					var row = floori(float(y) / 16.0)
					var bx = fposmod(float(x) + (row % 2) * 16.0, 32.0)
					var by = fposmod(float(y), 16.0)
					if bx < 2.0 or by < 2.0:
						pixel = pixel.darkened(0.28)
						height -= 0.22
					elif row % 3 == 0:
						pixel = _shade(pixel, 0.04)
				2:
					var camo = _fbm(nx * 7.0, ny * 7.0, seed_value + 333)
					if camo > 0.56:
						pixel = accent.darkened(0.08)
					elif camo < 0.42:
						pixel = base.darkened(0.16)
					if (x + y) % 4 == 0:
						height += 0.025
				3:
					if x % 32 < 2 or y % 32 < 2:
						pixel = pixel.darkened(0.20)
						height -= 0.12
					if fine > 0.82:
						pixel = pixel.darkened(0.25)
						height -= 0.08
					if broad < 0.35:
						pixel = pixel.lerp(accent, 0.35)
				4:
					var grain = sin(float(x) * 0.22 + broad * 8.0 + sin(float(y) * 0.08) * 2.0)
					pixel = _shade(pixel, grain * 0.045)
					if fine > 0.86:
						pixel = accent.darkened(0.10)
						height -= 0.08
					if x % 64 < 2:
						pixel = pixel.darkened(0.22)
						height -= 0.15
			height = clampf(height, 0.0, 1.0)
			heights[y * size + x] = height
			albedo.set_pixel(x, y, pixel)
			var rough_value = clampf(roughness + (detail - 0.5) * 0.18 + (fine - 0.5) * 0.08, 0.05, 1.0)
			rough.set_pixel(x, y, Color(rough_value, rough_value, rough_value))
	for y in range(size):
		for x in range(size):
			var left = heights[y * size + maxi(x - 1, 0)]
			var right = heights[y * size + mini(x + 1, size - 1)]
			var up = heights[maxi(y - 1, 0) * size + x]
			var down = heights[mini(y + 1, size - 1) * size + x]
			var normal_vector = Vector3((left - right) * 2.0, (up - down) * 2.0, 1.0).normalized()
			normal.set_pixel(x, y, Color(normal_vector.x * 0.5 + 0.5, normal_vector.y * 0.5 + 0.5, normal_vector.z * 0.5 + 0.5))
	albedo.generate_mipmaps()
	normal.generate_mipmaps()
	rough.generate_mipmaps()
	var mat = material(Color.WHITE, 1.0, metallic)
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.albedo_texture_force_srgb = true
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(normal)
	mat.normal_scale = 0.65 if kind != 2 else 0.35
	mat.roughness_texture = ImageTexture.create_from_image(rough)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_pbr_texture_cache[cache_key] = mat
	return mat

static func world_material(base: Color, accent: Color, kind: int, roughness: float, metallic: float, scale: float) -> StandardMaterial3D:
	var mat = textured_material(base, accent, kind, roughness, metallic).duplicate() as StandardMaterial3D
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	return mat

static func particle_scale() -> float:
	return 0.5 if OS.has_feature("mobile") else 1.0

static func _hash2(x: int, y: int, seed_value: int) -> float:
	var value = sin(float(x) * 127.1 + float(y) * 311.7 + float(seed_value) * 74.7) * 43758.5453
	return value - floor(value)

static func _noise2(x: float, y: float, seed_value: int) -> float:
	var ix = floori(x)
	var iy = floori(y)
	var fx = x - float(ix)
	var fy = y - float(iy)
	var ux = fx * fx * (3.0 - 2.0 * fx)
	var uy = fy * fy * (3.0 - 2.0 * fy)
	var a = _hash2(ix, iy, seed_value)
	var b = _hash2(ix + 1, iy, seed_value)
	var c = _hash2(ix, iy + 1, seed_value)
	var d = _hash2(ix + 1, iy + 1, seed_value)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)

static func _fbm(x: float, y: float, seed_value: int) -> float:
	var total = 0.0
	var amplitude = 0.5
	var frequency = 1.0
	for i in range(3):
		total += _noise2(x * frequency, y * frequency, seed_value + i * 37) * amplitude
		frequency *= 2.0
		amplitude *= 0.5
	return total / 0.875

static func _shade(tint: Color, amount: float) -> Color:
	if amount >= 0.0:
		return tint.lightened(clampf(amount, 0.0, 1.0))
	return tint.darkened(clampf(-amount, 0.0, 1.0))

static func box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, collision: bool = false, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rotation
	parent.add_child(instance)
	if collision:
		var body = StaticBody3D.new()
		body.name = node_name + "Body"
		body.position = pos
		body.rotation = rotation
		body.collision_layer = 1
		body.collision_mask = 1
		parent.add_child(body)
		var shape = CollisionShape3D.new()
		var box_shape = BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
	return instance

static func cylinder(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, rotation: Vector3 = Vector3.ZERO, sides: int = 12) -> MeshInstance3D:
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rotation
	parent.add_child(instance)
	return instance

static func sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, mat: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.scale = scale
	parent.add_child(instance)
	return instance

static func capsule(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 4
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rotation
	instance.scale = scale
	parent.add_child(instance)
	return instance

static func torus(parent: Node3D, node_name: String, inner_radius: float, outer_radius: float, pos: Vector3, mat: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh = TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 24
	mesh.ring_segments = 8
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rotation
	parent.add_child(instance)
	return instance

static func trimmed_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, trim_mat: Material, collision: bool = false, rotation: Vector3 = Vector3.ZERO) -> Node3D:
	var root = Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation = rotation
	parent.add_child(root)
	box(root, "Body", size, Vector3.ZERO, mat, collision)
	var edge = minf(0.08, minf(size.x, minf(size.y, size.z)) * 0.08)
	for x in [-size.x * 0.5, size.x * 0.5]:
		for z in [-size.z * 0.5, size.z * 0.5]:
			box(root, "Corner" + str(x) + str(z), Vector3(edge, size.y + edge * 2.0, edge), Vector3(x, 0, z), trim_mat)
	for y in [-size.y * 0.5, size.y * 0.5]:
		box(root, "Edge" + str(y), Vector3(size.x + edge * 2.0, edge, size.z + edge * 2.0), Vector3(0, y, 0), trim_mat)
	return root

static func add_facade_details(parent: Node3D, center: Vector3, size: Vector3, glass: Material, metal: Material) -> void:
	var front_z = center.z + size.z * 0.5 + 0.04
	var cols = maxi(2, floori(size.x / 3.0))
	var rows = maxi(1, floori(size.y / 1.8))
	for row in range(rows):
		for col in range(cols):
			var x = center.x - size.x * 0.35
			var y = center.y - size.y * 0.20
			if cols > 1:
				x += float(col) * (size.x * 0.70 / float(cols - 1))
			if rows > 1:
				y += float(row) * (size.y * 0.45 / float(rows - 1))
			box(parent, "WindowFrame" + str(row) + str(col), Vector3(1.0, 0.65, 0.06), Vector3(x, y, front_z), metal)
			box(parent, "WindowGlass" + str(row) + str(col), Vector3(0.82, 0.48, 0.07), Vector3(x, y, front_z + 0.04), glass)
	box(parent, "Door", Vector3(1.1, 1.8, 0.08), Vector3(center.x, 0.9, front_z + 0.02), metal)
	box(parent, "DoorHandle", Vector3(0.08, 0.08, 0.08), Vector3(center.x + 0.35, 1.0, front_z + 0.08), glass)
	cylinder(parent, "RoofVent", 0.35, 0.5, center + Vector3(size.x * 0.25, size.y * 0.5 + 0.25, 0), metal, Vector3.ZERO, 12)
	box(parent, "VentCap", Vector3(0.9, 0.12, 0.9), center + Vector3(size.x * 0.25, size.y * 0.5 + 0.58, 0), metal)
	cylinder(parent, "WallPipe", 0.08, size.y, center + Vector3(-size.x * 0.5 - 0.10, 0, 0), metal, Vector3.ZERO, 8)

static func add_container_details(parent: Node3D, center: Vector3, size: Vector3, rotation_y: float, metal: Material, accent: Material) -> void:
	var root = Node3D.new()
	root.position = center
	root.rotation.y = rotation_y
	parent.add_child(root)
	for i in range(7):
		var x = -size.x * 0.40 + float(i) * size.x * 0.80 / 6.0
		box(root, "Rib" + str(i), Vector3(0.06, size.y * 0.85, 0.06), Vector3(x, 0, size.z * 0.5 + 0.05), accent)
	for z in [-size.z * 0.5, size.z * 0.5]:
		box(root, "TopRail" + str(z), Vector3(size.x, 0.08, 0.08), Vector3(0, size.y * 0.5, z), accent)

static func add_ground_details(parent: Node3D, bounds: float) -> void:
	var road = material(color("#303638"), 0.90)
	var line = material(color("#d8c58a"), 0.70, 0.0, color("#5a4a20"))
	box(parent, "Road", Vector3(7.0, 0.02, bounds * 1.7), Vector3(0, 0.005, 0), road)
	for i in range(9):
		box(parent, "LaneLine" + str(i), Vector3(0.12, 0.025, 1.8), Vector3(0, 0.02, -bounds + float(i) * (bounds * 2.0 / 8.0)), line)

static func add_props(parent: Node3D, map_index: int, metal: Material, crate: Material, concrete: Material) -> void:
	for i in range(8):
		var pos = Vector3(-28.0 + float(i) * 7.5, 0.55, -8.0 + sin(float(i)) * 10.0)
		cylinder(parent, "Barrel" + str(i), 0.38, 1.1, pos, metal, Vector3.ZERO, 16)
		cylinder(parent, "BarrelBand" + str(i), 0.40, 0.08, pos + Vector3(0, 0.35, 0), concrete, Vector3.ZERO, 16)
		cylinder(parent, "BarrelTop" + str(i), 0.40, 0.06, pos + Vector3(0, 0.58, 0), metal, Vector3.ZERO, 16)
	for i in range(10):
		var pos = Vector3(-24.0 + float(i) * 5.0, 0.24, 8.0 + cos(float(i) * 1.7) * 5.0 + float(map_index) * 3.0)
		sphere(parent, "Sandbag" + str(i), 0.45, pos, crate, Vector3(1.2, 0.45, 0.65))
	for i in range(6):
		var pos = Vector3(-20.0 + float(i) * 8.0, 0.55, -4.0 + float(map_index) * 8.0)
		trimmed_box(parent, "PropCrate" + str(i), Vector3(1.1, 1.1, 1.1), pos, crate, metal, false, Vector3(0, float(i) * 0.3, 0))

static func cloud_texture() -> ImageTexture:
	if _cloud_texture_cache != null:
		return _cloud_texture_cache
	var image = Image.create(256, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(256):
			var noise = _fbm(float(x) / 256.0 * 5.0, float(y) / 128.0 * 5.0, 9921)
			var alpha = clampf((noise - 0.42) * 2.2, 0.0, 0.65)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	image.generate_mipmaps()
	_cloud_texture_cache = ImageTexture.create_from_image(image)
	return _cloud_texture_cache

static func label(parent: Node3D, node_name: String, text: String, pos: Vector3, tint: Color, font_size: int = 48) -> Label3D:
	var item = Label3D.new()
	item.name = node_name
	item.text = text
	item.position = pos
	item.font_size = font_size
	item.pixel_size = 0.012
	item.modulate = tint
	item.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	item.no_depth_test = false
	parent.add_child(item)
	return item

static func weapon_data() -> Array:
	if not _weapon_data_cache.is_empty():
		return _weapon_data_cache
	_weapon_data_cache = [
		{"name": "AK-47", "kind": "ak", "damage": 34.0, "rate": 0.105, "mag": 30, "reserve": 120, "reload": 2.2, "spread": 0.018, "recoil": 0.025, "range": 90.0, "auto": true, "pellets": 1, "zoom": 1.15, "optics": ["iron", "holo"], "default_optic": "holo"},
		{"name": "M4A1", "kind": "m4", "damage": 26.0, "rate": 0.075, "mag": 30, "reserve": 150, "reload": 1.9, "spread": 0.012, "recoil": 0.016, "range": 100.0, "auto": true, "pellets": 1, "zoom": 1.25, "optics": ["iron", "holo", "scope"], "default_optic": "holo", "scope_zoom": 2.4},
		{"name": "MP5", "kind": "smg", "damage": 20.0, "rate": 0.065, "mag": 30, "reserve": 150, "reload": 1.7, "spread": 0.014, "recoil": 0.012, "range": 65.0, "auto": true, "pellets": 1, "zoom": 1.1, "optics": ["iron", "holo"], "default_optic": "holo"},
		{"name": "M870", "kind": "shotgun", "damage": 18.0, "rate": 0.8, "mag": 6, "reserve": 36, "reload": 2.8, "spread": 0.065, "recoil": 0.06, "range": 35.0, "auto": false, "pellets": 8, "zoom": 1.05, "optics": ["iron"], "default_optic": "iron"},
		{"name": "M14 DMR", "kind": "dmr", "damage": 65.0, "rate": 0.42, "mag": 10, "reserve": 60, "reload": 2.4, "spread": 0.006, "recoil": 0.045, "range": 140.0, "auto": false, "pellets": 1, "zoom": 2.2, "optics": ["iron", "scope"], "default_optic": "scope", "scope_zoom": 3.2},
		{"name": "M9 Sidearm", "kind": "pistol", "damage": 28.0, "rate": 0.22, "mag": 15, "reserve": 75, "reload": 1.5, "spread": 0.02, "recoil": 0.02, "range": 55.0, "auto": false, "pellets": 1, "zoom": 1.1, "optics": ["iron"], "default_optic": "iron"}
	]
	return _weapon_data_cache

static func capsule_between(parent: Node3D, node_name: String, start: Vector3, end: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var delta = end - start
	if delta.length_squared() < 0.0001:
		return capsule(parent, node_name, radius, 0.01, (start + end) * 0.5, mat)
	var limb = capsule(parent, node_name, radius, delta.length(), (start + end) * 0.5, mat)
	limb.quaternion = Quaternion(Vector3.UP, delta.normalized())
	return limb

static func build_first_person_hand(parent: Node3D, prefix: String, hand_position: Vector3, glove: Material, accent: Material, left: bool) -> void:
	var side = -1.0 if left else 1.0
	box(parent, prefix + "Palm", Vector3(0.085, 0.09, 0.13), hand_position, glove, false, Vector3(-0.12, 0, side * 0.08))
	for i in range(4):
		var finger_position = hand_position + Vector3(-side * 0.035, 0.045 - i * 0.03, -0.055)
		box(parent, prefix + "Finger" + str(i), Vector3(0.10, 0.024, 0.035), finger_position, accent, false, Vector3(0, 0, side * 0.12))
	capsule(parent, prefix + "Thumb", 0.018, 0.075, hand_position + Vector3(side * 0.055, 0.015, -0.025), glove, Vector3(0, 0, side * 0.85))
	box(parent, prefix + "KnucklePad", Vector3(0.075, 0.025, 0.045), hand_position + Vector3(side * 0.025, 0.052, -0.035), accent)

static func build_weapon(index: int, first_person: bool = false, optic: String = "", enemy_style: bool = false) -> Node3D:
	var data = weapon_data()[clampi(index, 0, weapon_data().size() - 1)]
	var kind = data.kind
	var root = Node3D.new()
	root.name = "Weapon_" + str(index)
	var metal = material(color("#59636d"), 0.32, 0.78)
	var dark = material(color("#20262c"), 0.48, 0.65)
	var polymer = material(color("#171c20"), 0.82, 0.05)
	var wood = textured_material(color("#70452a"), color("#3b2518"), 4, 0.72)
	var steel = material(color("#aab4bd"), 0.24, 0.88)
	var m4_mat = material(color("#85837d"), 0.48, 0.35)
	var pistol_frame = textured_material(color("#b7a58a"), color("#6f6252"), 4, 0.72)
	var length = 0.72
	var body_height = 0.12
	if kind == "smg":
		length = 0.48
		body_height = 0.10
	elif kind == "shotgun":
		length = 0.82
		body_height = 0.13
	elif kind == "dmr":
		length = 0.92
		body_height = 0.11
	elif kind == "pistol":
		length = 0.28
		body_height = 0.09
	var receiver_mat = metal
	if kind == "ak":
		receiver_mat = dark
	elif kind == "m4":
		receiver_mat = m4_mat
	elif kind == "pistol":
		receiver_mat = pistol_frame
	trimmed_box(root, "Receiver", Vector3(0.12, body_height, length * 0.62), Vector3.ZERO, receiver_mat, dark)
	box(root, "UpperRail", Vector3(0.105, 0.025, length * 0.55), Vector3(0, body_height * 0.5 + 0.018, -0.02), dark)
	for i in range(7):
		box(root, "RailTooth" + str(i), Vector3(0.11, 0.012, 0.018), Vector3(0, body_height * 0.5 + 0.038, -length * 0.25 + i * 0.035), steel)
	var barrel_length = length * 0.48
	var barrel_z = -length * 0.31 - barrel_length * 0.5
	cylinder(root, "Barrel", 0.018 if kind != "shotgun" else 0.026, barrel_length, Vector3(0, 0.018, barrel_z), dark, Vector3(PI * 0.5, 0, 0), 10)
	cylinder(root, "MuzzleBrake", 0.027, 0.055, Vector3(0, 0.018, barrel_z - barrel_length * 0.5), steel, Vector3(PI * 0.5, 0, 0), 10)
	for side in [-1, 1]:
		box(root, "MuzzleVent" + str(side), Vector3(0.014, 0.018, 0.045), Vector3(side * 0.026, 0.018, barrel_z - barrel_length * 0.5), dark)
	cylinder(root, "GasBlock", 0.032, 0.07, Vector3(0, 0.018, barrel_z + barrel_length * 0.30), metal, Vector3(PI * 0.5, 0, 0), 10)
	var handguard_z = -length * 0.34
	var handguard_mat = polymer
	if kind == "ak" or (enemy_style and kind != "m4" and kind != "pistol"):
		handguard_mat = wood
	elif kind == "m4":
		handguard_mat = m4_mat
	trimmed_box(root, "Handguard", Vector3(0.105, 0.095, length * 0.30), Vector3(0, -0.005, handguard_z), handguard_mat, dark)
	for side in [-1, 1]:
		box(root, "HandguardRib" + str(side), Vector3(0.012, 0.07, length * 0.25), Vector3(side * 0.058, -0.005, handguard_z), dark)
	if kind == "ak":
		cylinder(root, "GasTube", 0.016, length * 0.28, Vector3(0, 0.055, handguard_z), dark, Vector3(PI * 0.5, 0, 0), 10)
		box(root, "FrontSightBase", Vector3(0.065, 0.07, 0.055), Vector3(0, 0.055, barrel_z - barrel_length * 0.35), dark)
	var magazine_mat = dark
	var magazine_rotation = -0.08
	if kind == "ak":
		magazine_rotation = -0.22
	elif kind == "m4":
		magazine_rotation = -0.16
	box(root, "Magazine", Vector3(0.085, 0.25 if kind != "shotgun" else 0.08, 0.11), Vector3(0, -0.17, 0.025), magazine_mat, false, Vector3(magazine_rotation, 0, 0))
	if kind == "ak" or kind == "m4":
		for i in range(3):
			box(root, "MagazineRib" + str(i), Vector3(0.09, 0.018, 0.115), Vector3(0, -0.10 - i * 0.055, 0.025), metal, false, Vector3(magazine_rotation, 0, 0))
	var grip_mat = wood if kind == "ak" else polymer
	box(root, "Grip", Vector3(0.075, 0.19, 0.09), Vector3(0, -0.14, 0.19), grip_mat, false, Vector3(-0.25, 0, 0))
	torus(root, "TriggerGuard", 0.040, 0.058, Vector3(0, -0.085, 0.075), dark, Vector3(0, 0, PI * 0.5))
	cylinder(root, "Trigger", 0.009, 0.055, Vector3(0, -0.075, 0.075), steel, Vector3(0.25, 0, 0), 8)
	if kind != "pistol":
		box(root, "Stock", Vector3(0.10, 0.13, 0.28), Vector3(0, -0.005, length * 0.43), handguard_mat)
		box(root, "StockPad", Vector3(0.115, 0.16, 0.035), Vector3(0, -0.005, length * 0.58), dark)
		if kind == "m4":
			cylinder(root, "BufferTube", 0.035, 0.20, Vector3(0, 0, length * 0.25), dark, Vector3(PI * 0.5, 0, 0), 12)
			var carry = Node3D.new()
			carry.name = "CarryHandle"
			root.add_child(carry)
			box(carry, "Base", Vector3(0.09, 0.04, 0.30), Vector3(0, body_height * 0.5 + 0.075, -0.02), dark)
			box(carry, "Top", Vector3(0.10, 0.018, 0.32), Vector3(0, body_height * 0.5 + 0.125, -0.02), m4_mat)
			for i in range(5):
				box(carry, "Tooth" + str(i), Vector3(0.11, 0.012, 0.018), Vector3(0, body_height * 0.5 + 0.145, -0.14 + i * 0.055), dark)
			box(root, "VerticalGrip", Vector3(0.055, 0.20, 0.06), Vector3(0, -0.15, handguard_z), polymer, false, Vector3(-0.12, 0, 0))
	else:
		box(root, "Slide", Vector3(0.10, 0.055, 0.22), Vector3(0, 0.065, -0.03), steel)
	var optics = data.get("optics", ["iron"])
	var default_optic = data.get("default_optic", "iron")
	var selected_optic = optic if optic != "" else default_optic
	if not optics.has(selected_optic):
		selected_optic = default_optic
	if kind == "m4":
		var carry = root.get_node_or_null("CarryHandle")
		if carry:
			carry.visible = selected_optic == "iron"
	var lens_mat = material(color("#4db6ff"), 0.12, 0.25, color("#123b66"))
	lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_mat.albedo_color = Color(0.3, 0.75, 1.0, 0.28)
	if optics.has("holo"):
		var sight = Node3D.new()
		sight.name = "HoloSight"
		sight.position = Vector3(0, body_height * 0.5 + 0.09, -0.04)
		sight.set_meta("ads_height", sight.position.y + 0.07)
		sight.visible = selected_optic == "holo"
		root.add_child(sight)
		box(sight, "SightBase", Vector3(0.11, 0.035, 0.15), Vector3.ZERO, dark)
		for side in [-1, 1]:
			box(sight, "SightPost" + str(side), Vector3(0.018, 0.11, 0.025), Vector3(side * 0.047, 0.07, -0.045), dark)
		box(sight, "SightTop", Vector3(0.11, 0.018, 0.025), Vector3(0, 0.125, -0.045), dark)
		box(sight, "Lens", Vector3(0.082, 0.075, 0.008), Vector3(0, 0.07, -0.047), lens_mat)
		box(sight, "Reticle", Vector3(0.009, 0.009, 0.006), Vector3(0, 0.07, -0.054), material(color("#ff5b45"), 0.2, 0.0, color("#ff2b18")))
		torus(sight, "ReticleRing", 0.012, 0.016, Vector3(0, 0.07, -0.056), material(color("#ff5b45"), 0.2, 0.0, color("#ff2b18")), Vector3(PI * 0.5, 0, 0))
	if optics.has("scope"):
		var scope = Node3D.new()
		scope.name = "ScopeSight"
		scope.position = Vector3(0, body_height * 0.5 + 0.13, -0.04)
		scope.set_meta("ads_height", scope.position.y + 0.10)
		scope.visible = selected_optic == "scope"
		root.add_child(scope)
		box(scope, "ScopeBase", Vector3(0.11, 0.035, 0.16), Vector3(0, -0.08, 0), dark)
		var tube = cylinder(scope, "ScopeTube", 0.045, 0.28, Vector3(0, 0.10, 0), dark, Vector3(PI * 0.5, 0, 0), 16)
		var tube_mesh = tube.mesh as CylinderMesh
		if tube_mesh != null:
			tube_mesh.cap_top = false
			tube_mesh.cap_bottom = false
		cylinder(scope, "ScopeLensFront", 0.052, 0.018, Vector3(0, 0.10, -0.15), lens_mat, Vector3(PI * 0.5, 0, 0), 16)
		cylinder(scope, "ScopeLensBack", 0.045, 0.018, Vector3(0, 0.10, 0.15), lens_mat, Vector3(PI * 0.5, 0, 0), 16)
		box(scope, "ScopeReticle", Vector3(0.006, 0.006, 0.008), Vector3(0, 0.10, -0.16), material(color("#ff5b45"), 0.2, 0.0, color("#ff2b18")))
	var iron_sights = Node3D.new()
	iron_sights.name = "IronSights"
	iron_sights.set_meta("ads_height", body_height * 0.5 + 0.15)
	iron_sights.visible = selected_optic == "iron"
	root.add_child(iron_sights)
	box(iron_sights, "RearSight", Vector3(0.10, 0.06, 0.025), Vector3(0, body_height * 0.5 + 0.13, length * 0.18), dark)
	box(iron_sights, "FrontSight", Vector3(0.025, 0.09, 0.025), Vector3(0, body_height * 0.5 + 0.115, -length * 0.30), dark)
	box(iron_sights, "FrontSightDot", Vector3(0.012, 0.012, 0.008), Vector3(0, body_height * 0.5 + 0.15, -length * 0.30 - 0.016), material(color("#ff5b45"), 0.2, 0.0, color("#ff2b18")))
	var muzzle = Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.018, barrel_z - barrel_length * 0.5 - 0.04)
	root.add_child(muzzle)
	var flash_mat = material(color("#ffd27a"), 0.2, 0.0, color("#ff8a24"))
	var flash = sphere(muzzle, "MuzzleFlash", 0.055, Vector3.ZERO, flash_mat, Vector3(0.65, 0.65, 1.8))
	flash.visible = false
	var light = OmniLight3D.new()
	light.name = "MuzzleLight"
	light.light_color = color("#ffb34d")
	light.light_energy = 0.0
	light.omni_range = 4.0
	muzzle.add_child(light)
	if kind == "pistol":
		for node_name in ["UpperRail", "Handguard", "GasBlock", "MuzzleBrake"]:
			var node = root.get_node_or_null(node_name)
			if node:
				node.visible = false
		for i in range(7):
			var tooth = root.get_node_or_null("RailTooth" + str(i))
			if tooth:
				tooth.visible = false
		for side in [-1, 1]:
			var rib = root.get_node_or_null("HandguardRib" + str(side))
			if rib:
				rib.visible = false
			var vent = root.get_node_or_null("MuzzleVent" + str(side))
			if vent:
				vent.visible = false
		var slide = root.get_node("Slide") as MeshInstance3D
		slide.material_override = dark
		var slide_mesh = slide.mesh as BoxMesh
		if slide_mesh:
			slide_mesh.size = Vector3(0.11, 0.065, 0.30)
		slide.position = Vector3(0, 0.075, -0.07)
		var grip = root.get_node("Grip") as MeshInstance3D
		grip.material_override = pistol_frame
		var grip_mesh = grip.mesh as BoxMesh
		if grip_mesh:
			grip_mesh.size = Vector3(0.085, 0.22, 0.10)
		grip.position = Vector3(0, -0.14, 0.14)
		var magazine = root.get_node("Magazine") as MeshInstance3D
		var magazine_mesh = magazine.mesh as BoxMesh
		if magazine_mesh:
			magazine_mesh.size = Vector3(0.07, 0.06, 0.08)
		magazine.position = Vector3(0, -0.27, 0.17)
		magazine.rotation.x = -0.25
		var barrel = root.get_node("Barrel") as MeshInstance3D
		var barrel_mesh = barrel.mesh as CylinderMesh
		if barrel_mesh:
			barrel_mesh.height = 0.16
		barrel.position = Vector3(0, 0.075, -0.16)
		muzzle.position = Vector3(0, 0.075, -0.25)
		iron_sights.set_meta("ads_height", 0.12)
		var rear = iron_sights.get_node("RearSight") as Node3D
		rear.position = Vector3(0, 0.12, 0.07)
		var front = iron_sights.get_node("FrontSight") as Node3D
		front.position = Vector3(0, 0.12, -0.20)
		var front_dot = iron_sights.get_node("FrontSightDot") as Node3D
		front_dot.position = Vector3(0, 0.15, -0.216)
	if first_person:
		var sleeve = textured_material(color("#46543a"), color("#273321"), 2, 0.9)
		var glove = material(color("#171a1c"), 0.9)
		var accent = material(color("#343b36"), 0.82)
		capsule_between(root, "RightSleeve", Vector3(0.22, -0.34, 0.42), Vector3(0.07, -0.12, 0.16), 0.072, sleeve)
		build_first_person_hand(root, "Right", Vector3(0.055, -0.11, 0.14), glove, accent, false)
		capsule_between(root, "LeftSleeve", Vector3(-0.22, -0.32, handguard_z + 0.38), Vector3(-0.07, -0.10, handguard_z), 0.065, sleeve)
		build_first_person_hand(root, "Left", Vector3(-0.055, -0.09, handguard_z), glove, accent, true)
		root.scale = Vector3(0.60, 0.60, 0.60)
	return root

static func build_enemy_head(parent: Node3D, variant: int, skin: Material, dark: Material, cloth: Material, metal: Material) -> void:
	sphere(parent, "Head", 0.18, Vector3(0, 1.72, 0), skin, Vector3(0.9, 1.05, 0.9))
	if variant == 1:
		cylinder(parent, "Cap", 0.19, 0.08, Vector3(0, 1.90, 0.01), cloth, Vector3.ZERO, 16)
		box(parent, "CapBrim", Vector3(0.34, 0.035, 0.13), Vector3(0, 1.86, -0.12), cloth)
		box(parent, "Beard", Vector3(0.20, 0.12, 0.035), Vector3(0, 1.62, -0.17), dark)
		box(parent, "EyeStrip", Vector3(0.24, 0.045, 0.025), Vector3(0, 1.76, -0.18), skin)
		for side in [-1, 1]:
			box(parent, "Eye" + str(side), Vector3(0.035, 0.018, 0.012), Vector3(side * 0.055, 1.76, -0.197), dark)
		return
	sphere(parent, "HeadCover", 0.19, Vector3(0, 1.76, 0.025), cloth, Vector3(1.0, 0.95, 1.0))
	box(parent, "FaceMask", Vector3(0.25, 0.16, 0.035), Vector3(0, 1.64, -0.17), cloth)
	if variant == 2:
		box(parent, "Sunglasses", Vector3(0.27, 0.065, 0.03), Vector3(0, 1.75, -0.195), dark)
		box(parent, "GoggleBridge", Vector3(0.055, 0.025, 0.025), Vector3(0, 1.75, -0.215), metal)
	else:
		box(parent, "EyeStrip", Vector3(0.25, 0.055, 0.025), Vector3(0, 1.75, -0.19), skin)
		for side in [-1, 1]:
			box(parent, "Eye" + str(side), Vector3(0.035, 0.018, 0.012), Vector3(side * 0.055, 1.75, -0.207), dark)
	box(parent, "HeadWrapBand", Vector3(0.36, 0.035, 0.05), Vector3(0, 1.84, -0.12), cloth)

static func build_ally_head(parent: Node3D, variant: int, skin: Material, dark: Material, metal: Material) -> void:
	sphere(parent, "Head", 0.18, Vector3(0, 1.72, 0), skin, Vector3(0.9, 1.05, 0.9))
	sphere(parent, "Balaclava", 0.185, Vector3(0, 1.75, 0.025), dark, Vector3(1.0, 0.95, 1.0))
	box(parent, "FaceMask", Vector3(0.25, 0.14, 0.035), Vector3(0, 1.63, -0.17), dark)
	box(parent, "EyeStrip", Vector3(0.24, 0.05, 0.025), Vector3(0, 1.75, -0.19), skin)
	for side in [-1, 1]:
		box(parent, "Eye" + str(side), Vector3(0.035, 0.018, 0.012), Vector3(side * 0.055, 1.75, -0.207), dark)
	sphere(parent, "Helmet", 0.205, Vector3(0, 1.85, 0.02), dark, Vector3(1.0, 0.62, 1.0))
	torus(parent, "HelmetRim", 0.18, 0.215, Vector3(0, 1.76, 0.02), dark)
	box(parent, "HelmetRail", Vector3(0.34, 0.045, 0.08), Vector3(0, 1.87, -0.19), metal)
	box(parent, "NVGBracket", Vector3(0.12, 0.06, 0.05), Vector3(0, 1.86, -0.20), dark)
	cylinder(parent, "NVGMount", 0.035, 0.12, Vector3(0, 1.89, -0.22), metal, Vector3(PI * 0.5, 0, 0), 10)
	for side in [-1, 1]:
		box(parent, "HelmetSideRail" + str(side), Vector3(0.035, 0.08, 0.16), Vector3(side * 0.19, 1.84, -0.02), metal)
	if variant == 1:
		cylinder(parent, "MaskFilter", 0.045, 0.07, Vector3(0, 1.62, -0.23), metal, Vector3(PI * 0.5, 0, 0), 10)

static func build_team_gear(parent: Node3D, team: int, variant: int, uniform: Material, vest: Material) -> void:
	for side in [-1, 1]:
		box(parent, "VestStrap" + str(side), Vector3(0.065, 0.30, 0.045), Vector3(side * 0.22, 1.40, -0.20), vest)
	if team == 0:
		var blue = material(color("#123c78"))
		var red = material(color("#a92832"))
		var yellow = material(color("#e5c04a"), 0.5, 0.0, color("#6b4b10"))
		box(parent, "PhilippineBlue", Vector3(0.12, 0.045, 0.012), Vector3(-0.20, 1.35, -0.255), blue)
		box(parent, "PhilippineRed", Vector3(0.12, 0.045, 0.012), Vector3(-0.20, 1.30, -0.255), red)
		box(parent, "PhilippineStar", Vector3(0.025, 0.025, 0.014), Vector3(-0.24, 1.35, -0.265), yellow)
		return
	if variant != 2:
		for side in [-1, 1]:
			box(parent, "CoatTail" + str(side), Vector3(0.27, 0.62, 0.20), Vector3(side * 0.15, 0.66, 0.12), uniform)
	else:
		var brass = material(color("#b58a45"), 0.35, 0.65)
		for i in range(8):
			box(parent, "Ammo" + str(i), Vector3(0.035, 0.055, 0.025), Vector3(-0.24 + i * 0.065, 1.00 + i * 0.035, -0.29), brass, false, Vector3(0, 0, -0.35))

static func build_character(team: int, weapon_index: int) -> Node3D:
	var root = Node3D.new()
	root.name = "Character"
	var variant = weapon_index % 3
	var uniform_base = color("#252b30")
	var uniform_accent = color("#11161a")
	var vest_base = color("#1b2226")
	var vest_accent = color("#0c1114")
	var pants_base = color("#3d4642")
	var pants_accent = color("#151c1a")
	var skin_color = color("#8a5a3c")
	var uniform_kind = 2
	var vest_metal = 0.08
	if team == 1:
		uniform_base = color("#171a1c") if variant == 0 else color("#a39580")
		uniform_accent = color("#080a0b") if variant == 0 else color("#6f6252")
		vest_base = color("#53613b")
		vest_accent = color("#2e3824")
		pants_base = uniform_base
		pants_accent = uniform_accent
		skin_color = color("#8d624c")
		uniform_kind = 3
		vest_metal = 0.04
	var uniform = textured_material(uniform_base, uniform_accent, uniform_kind, 0.92)
	var pants = textured_material(pants_base, pants_accent, 2, 0.94)
	var vest = textured_material(vest_base, vest_accent, 3, 0.88, vest_metal)
	var skin = material(skin_color, 0.9)
	var dark = material(color("#11171a"), 0.85)
	var boot = material(color("#151817"), 0.95)
	var metal = material(color("#59636d"), 0.32, 0.78)
	capsule(root, "LeftLeg", 0.11, 0.72, Vector3(-0.16, 0.43, 0), pants)
	capsule(root, "RightLeg", 0.11, 0.72, Vector3(0.16, 0.43, 0), pants)
	box(root, "LeftBoot", Vector3(0.24, 0.18, 0.36), Vector3(-0.16, 0.10, -0.05), boot)
	box(root, "RightBoot", Vector3(0.24, 0.18, 0.36), Vector3(0.16, 0.10, -0.05), boot)
	box(root, "LeftSole", Vector3(0.25, 0.06, 0.38), Vector3(-0.16, 0.03, -0.05), dark)
	box(root, "RightSole", Vector3(0.25, 0.06, 0.38), Vector3(0.16, 0.03, -0.05), dark)
	sphere(root, "LeftKneePad", 0.12, Vector3(-0.16, 0.43, -0.13), dark, Vector3(1.0, 0.70, 0.45))
	sphere(root, "RightKneePad", 0.12, Vector3(0.16, 0.43, -0.13), dark, Vector3(1.0, 0.70, 0.45))
	capsule(root, "Torso", 0.28, 0.65, Vector3(0, 1.15, 0), uniform, Vector3.ZERO, Vector3(1.0, 1.0, 0.65))
	box(root, "PlateCarrier", Vector3(0.59, 0.43, 0.37), Vector3(0, 1.18, -0.01), vest)
	box(root, "ChestPlate", Vector3(0.42, 0.30, 0.06), Vector3(0, 1.22, -0.22), vest)
	box(root, "BackPlate", Vector3(0.48, 0.40, 0.12), Vector3(0, 1.18, 0.20), vest)
	if team == 0:
		box(root, "Backpack", Vector3(0.42, 0.48, 0.18), Vector3(0, 1.18, 0.30), dark)
	for x in [-0.18, 0, 0.18]:
		var pouch_size = Vector3(0.15, 0.20, 0.10) if team == 1 else Vector3(0.13, 0.16, 0.07)
		box(root, "Pouch" + str(x), pouch_size, Vector3(x, 1.08, -0.25), vest if team == 1 else dark)
	capsule(root, "LeftArm", 0.085, 0.58, Vector3(-0.39, 1.16, -0.08), uniform, Vector3(-0.45, 0, -0.18))
	capsule(root, "RightArm", 0.085, 0.58, Vector3(0.39, 1.16, -0.08), uniform, Vector3(-0.65, 0, 0.18))
	sphere(root, "LeftShoulderPad", 0.14, Vector3(-0.36, 1.35, 0), vest, Vector3(1.0, 0.65, 1.0))
	sphere(root, "RightShoulderPad", 0.14, Vector3(0.36, 1.35, 0), vest, Vector3(1.0, 0.65, 1.0))
	sphere(root, "LeftElbowPad", 0.10, Vector3(-0.39, 1.02, -0.12), dark, Vector3(1.0, 0.70, 0.60))
	sphere(root, "RightElbowPad", 0.10, Vector3(0.39, 1.02, -0.12), dark, Vector3(1.0, 0.70, 0.60))
	sphere(root, "LeftHand", 0.09, Vector3(-0.30, 0.92, -0.30), dark)
	sphere(root, "RightHand", 0.09, Vector3(0.28, 0.98, -0.28), dark)
	box(root, "Belt", Vector3(0.58, 0.10, 0.34), Vector3(0, 0.88, 0), dark)
	for x in [-0.20, 0, 0.20]:
		box(root, "BeltPouch" + str(x), Vector3(0.13, 0.14, 0.07), Vector3(x, 0.88, -0.19), vest)
	cylinder(root, "Neck", 0.085, 0.16, Vector3(0, 1.53, 0), skin, Vector3.ZERO, 12)
	if team == 0:
		build_ally_head(root, variant, skin, dark, metal)
	else:
		build_enemy_head(root, variant, skin, dark, uniform, metal)
	build_team_gear(root, team, variant, uniform, vest)
	var gun_mount = Node3D.new()
	gun_mount.name = "GunMount"
	gun_mount.position = Vector3(0.28, 1.18, -0.38)
	root.add_child(gun_mount)
	var weapon = build_weapon(weapon_index, false, "", team == 1)
	weapon.scale = Vector3(0.72, 0.72, 0.72)
	gun_mount.add_child(weapon)
	return root

static func build_bomb_model() -> Node3D:
	var root = Node3D.new()
	root.name = "BombModel"
	var case_mat = textured_material(color("#41483a"), color("#20251e"), 3, 0.82, 0.15)
	var dark = material(color("#171b1d"), 0.55, 0.35)
	var steel = material(color("#87939b"), 0.3, 0.8)
	box(root, "Case", Vector3(0.52, 0.20, 0.38), Vector3(0, 0.10, 0), case_mat)
	box(root, "Keypad", Vector3(0.23, 0.035, 0.16), Vector3(0, 0.22, -0.03), dark)
	for x in [-0.07, 0, 0.07]:
		for z in [-0.07, 0, 0.07]:
			box(root, "Key" + str(x) + str(z), Vector3(0.035, 0.018, 0.035), Vector3(x, 0.25, z), steel)
	var led = box(root, "LED", Vector3(0.065, 0.045, 0.065), Vector3(0.18, 0.24, 0.10), material(color("#ff3b24"), 0.2, 0.0, color("#ff1808")))
	led.name = "LED"
	cylinder(root, "Antenna", 0.012, 0.28, Vector3(-0.18, 0.34, 0.10), dark, Vector3(0, 0, -0.18), 8)
	for i in range(3):
		cylinder(root, "Wire" + str(i), 0.009, 0.28, Vector3(-0.12 + i * 0.08, 0.24, 0.13), material(color(["#b83a32", "#d5b83e", "#334f85"][i])), Vector3(PI * 0.5, 0, 0.4 * i), 6)
	return root

static func add_site(parent: Node3D, site_name: String, pos: Vector3) -> Dictionary:
	var tint = color("#e64b3c") if site_name == "A" else color("#e6b83c")
	var disc_mat = material(tint, 0.7, 0.0, tint.darkened(0.5))
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.22)
	cylinder(parent, "Site" + site_name, 3.2, 0.035, pos + Vector3(0, 0.025, 0), disc_mat, Vector3.ZERO, 48)
	label(parent, "SiteLabel" + site_name, site_name, pos + Vector3(0, 2.2, 0), tint, 72)
	return {"name": site_name, "position": pos}

static func build_map(parent: Node3D, map_index: int) -> Dictionary:
	var root = Node3D.new()
	root.name = "Map_Harbor" if map_index == 0 else "Map_Highland"
	parent.add_child(root)
	var ground_mat = world_material(color("#555b5c") if map_index == 0 else color("#59634b"), color("#303838"), 3 if map_index == 0 else 2, 0.96, 0.0, 0.28)
	var wall_mat = world_material(color("#77716a") if map_index == 0 else color("#6b6254"), color("#45433f"), 1, 0.92, 0.0, 0.45)
	var metal_mat = world_material(color("#46616a") if map_index == 0 else color("#596047"), color("#26363c"), 4, 0.55, 0.45, 0.65)
	var crate_mat = world_material(color("#76613f"), color("#3e3425"), 3, 0.88, 0.0, 0.85)
	var concrete = world_material(color("#85837b"), color("#55564f"), 1, 0.95, 0.0, 0.50)
	var glass = material(color("#172b38"), 0.18, 0.65, color("#102b45"))
	glass.emission_energy_multiplier = 0.45
	var data = {"root": root, "sites": [], "nav": [], "bounds": 36.0 if map_index == 0 else 40.0}
	var bounds = data.bounds
	box(root, "Ground", Vector3(bounds * 2.0, 0.6, bounds * 2.0), Vector3(0, -0.31, 0), ground_mat, true)
	for side in [-1, 1]:
		box(root, "WallX" + str(side), Vector3(0.8, 3.2, bounds * 2.0), Vector3(side * bounds, 1.6, 0), wall_mat, true)
		box(root, "WallZ" + str(side), Vector3(bounds * 2.0, 3.2, 0.8), Vector3(0, 1.6, side * bounds), wall_mat, true)
	if map_index == 0:
		data.player_spawn = Vector3(0, 0.1, 29)
		data.enemy_spawn = Vector3(0, 0.1, -29)
		data.sites = [add_site(root, "A", Vector3(-19, 0, 13)), add_site(root, "B", Vector3(19, 0, -13))]
		var buildings = [
			[Vector3(15, 3.2, 9), Vector3(-19, 3.2, -15)],
			[Vector3(12, 2.6, 8), Vector3(20, 2.6, 16)],
			[Vector3(10, 2.2, 7), Vector3(-20, 2.2, 19)]
		]
		for i in range(buildings.size()):
			var b = buildings[i]
			trimmed_box(root, "Warehouse" + str(i), b[0], b[1], wall_mat, metal_mat, true)
			trimmed_box(root, "WarehouseRoof" + str(i), b[0] + Vector3(0.5, 0.25, 0.5), b[1] + Vector3(0, b[0].y * 0.5 + 0.12, 0), metal_mat, wall_mat)
			add_facade_details(root, b[1], b[0], glass, metal_mat)
		for i in range(12):
			var x = -27.0 + (i % 4) * 17.0
			var z = -22.0 + floori(float(i) / 4.0) * 20.0
			var pos = Vector3(x + (i % 2) * 2.0, 1.1, z)
			var rotation_y = 0.12 * (i % 3)
			var accent = crate_mat if i % 2 == 0 else metal_mat
			trimmed_box(root, "Container" + str(i), Vector3(5.5, 2.2, 2.5), pos, metal_mat if i % 2 == 0 else crate_mat, metal_mat, true, Vector3(0, rotation_y, 0))
			add_container_details(root, pos, Vector3(5.5, 2.2, 2.5), rotation_y, metal_mat, accent)
		for i in range(18):
			var angle = i * 2.4
			var pos = Vector3(sin(angle) * (10 + i % 5 * 3), 0.65, cos(angle) * (9 + i % 4 * 4))
			trimmed_box(root, "Barrier" + str(i), Vector3(2.8, 1.3, 0.65), pos, concrete, metal_mat, true, Vector3(0, angle, 0))
		for i in range(10):
			var pos = Vector3(-25 + i * 5.5, 0.55, 3 + sin(i) * 4)
			trimmed_box(root, "Crate" + str(i), Vector3(1.1, 1.1, 1.1), pos, crate_mat, metal_mat, true, Vector3(0, i * 0.3, 0))
		data.nav = [Vector3(0, 0, 24), Vector3(-15, 0, 15), Vector3(15, 0, 15), Vector3(-20, 0, -5), Vector3(20, 0, -5), Vector3(0, 0, 0), Vector3(-15, 0, -18), Vector3(15, 0, -18), Vector3(0, 0, -25)]
	else:
		data.player_spawn = Vector3(0, 0.1, 33)
		data.enemy_spawn = Vector3(0, 0.1, -33)
		data.sites = [add_site(root, "A", Vector3(-22, 0, -15)), add_site(root, "B", Vector3(22, 0, 15))]
		trimmed_box(root, "RelayHall", Vector3(18, 4.5, 12), Vector3(0, 2.25, -18), wall_mat, metal_mat, true)
		trimmed_box(root, "RelayRoof", Vector3(19, 0.3, 13), Vector3(0, 4.6, -18), metal_mat, wall_mat)
		add_facade_details(root, Vector3(0, 2.25, -18), Vector3(18, 4.5, 12), glass, metal_mat)
		trimmed_box(root, "OperationsBlock", Vector3(12, 3.0, 9), Vector3(-23, 1.5, 19), concrete, metal_mat, true)
		trimmed_box(root, "OperationsRoof", Vector3(13, 0.25, 10), Vector3(-23, 3.1, 19), metal_mat, concrete)
		add_facade_details(root, Vector3(-23, 1.5, 19), Vector3(12, 3.0, 9), glass, metal_mat)
		for i in range(16):
			var angle = i * 2.1
			var radius = 10.0 + (i % 4) * 5.0
			var pos = Vector3(sin(angle) * radius, 1.0 + (i % 3) * 0.25, cos(angle) * radius)
			sphere(root, "Rock" + str(i), 1.4 + (i % 3) * 0.35, pos, wall_mat, Vector3(1.2, 0.75, 1.0))
		for i in range(8):
			var x = -28 + (i % 4) * 18
			var z = -5 + floori(float(i) / 4.0) * 22
			trimmed_box(root, "TrenchWall" + str(i), Vector3(7, 1.0, 0.7), Vector3(x, 0.5, z), concrete, metal_mat, true, Vector3(0, 0.25 * i, 0))
		for i in range(4):
			var pos = Vector3(-27 + i * 18, 3.0, 0 if i % 2 == 0 else -28)
			cylinder(root, "TowerLeg" + str(i), 0.18, 6.0, pos, metal_mat, Vector3.ZERO, 8)
			trimmed_box(root, "TowerPlatform" + str(i), Vector3(3, 0.25, 3), pos + Vector3(0, 3.0, 0), metal_mat, concrete)
		data.nav = [Vector3(0, 0, 28), Vector3(-18, 0, 18), Vector3(18, 0, 18), Vector3(-22, 0, -12), Vector3(22, 0, -12), Vector3(0, 0, 0), Vector3(-12, 0, -25), Vector3(12, 0, -25), Vector3(0, 0, -30)]
	add_ground_details(root, bounds)
	add_props(root, map_index, metal_mat, crate_mat, concrete)
	return data

static func make_sound(kind: String) -> AudioStreamWAV:
	var rate = 22050
	var duration = 0.18
	match kind:
		"reload": duration = 0.28
		"beep": duration = 0.12
		"explosion": duration = 1.25
		"footstep": duration = 0.12
		"radio": duration = 0.16
		"hit": duration = 0.10
		"empty": duration = 0.08
		"plant": duration = 0.42
		"defuse": duration = 0.55
	var count = int(rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(kind) + 4181
	for i in range(count):
		var t = float(i) / rate
		var sample = 0.0
		match kind:
			"shot":
				sample = rng.randf_range(-1, 1) * exp(-t * 24.0) * 0.72 + sin(TAU * 105 * t) * exp(-t * 18.0) * 0.35
			"reload", "empty":
				sample = sin(TAU * (1700 if fmod(t, 0.12) < 0.06 else 900) * t) * exp(-fmod(t, 0.12) * 35.0) * 0.28
			"beep":
				sample = sin(TAU * 1550 * t) * 0.32
			"explosion":
				sample = rng.randf_range(-1, 1) * exp(-t * 3.8) * 0.85 + sin(TAU * (75 - t * 35) * t) * exp(-t * 4.0) * 0.55
			"footstep":
				sample = rng.randf_range(-1, 1) * exp(-t * 38.0) * 0.25
			"radio":
				sample = (rng.randf_range(-1, 1) * 0.12 + sin(TAU * 1200 * t) * 0.08) * exp(-t * 10.0)
			"hit":
				sample = sin(TAU * 2100 * t) * exp(-t * 42.0) * 0.25
			"plant", "defuse":
				sample = sin(TAU * (620 + t * 1500) * t) * exp(-t * 5.0) * 0.25
		var value = int(clampf(sample, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, value)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream

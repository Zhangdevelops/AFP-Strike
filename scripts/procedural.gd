extends RefCounted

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
	var size = 96
	var image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng = RandomNumberGenerator.new()
	rng.seed = 7319 + kind * 977 + int(base.r * 1000)
	for y in range(size):
		for x in range(size):
			var noise = rng.randf_range(-0.075, 0.075)
			var pixel = base.lightened(noise) if noise >= 0.0 else base.darkened(-noise)
			if kind == 1 and ((x / 16 + y / 16) % 2) == 0:
				pixel = pixel.darkened(0.09)
			if kind == 2 and rng.randf() < 0.22:
				pixel = accent.darkened(rng.randf_range(0.0, 0.25))
			if kind == 3 and (x % 24 == 0 or y % 24 == 0):
				pixel = pixel.darkened(0.18)
			if kind == 4 and rng.randf() < 0.08:
				pixel = accent
			image.set_pixel(x, y, pixel)
	var mat = material(base, roughness, metallic)
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_scale = Vector3(5.0, 5.0, 1.0)
	return mat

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
	return [
		{"name": "AK-47", "kind": "ak", "damage": 34.0, "rate": 0.105, "mag": 30, "reserve": 120, "reload": 2.2, "spread": 0.018, "recoil": 0.025, "range": 90.0, "auto": true, "pellets": 1, "zoom": 1.15},
		{"name": "M4A1", "kind": "m4", "damage": 26.0, "rate": 0.075, "mag": 30, "reserve": 150, "reload": 1.9, "spread": 0.012, "recoil": 0.016, "range": 100.0, "auto": true, "pellets": 1, "zoom": 1.25},
		{"name": "MP5", "kind": "smg", "damage": 20.0, "rate": 0.065, "mag": 30, "reserve": 150, "reload": 1.7, "spread": 0.014, "recoil": 0.012, "range": 65.0, "auto": true, "pellets": 1, "zoom": 1.1},
		{"name": "M870", "kind": "shotgun", "damage": 18.0, "rate": 0.8, "mag": 6, "reserve": 36, "reload": 2.8, "spread": 0.065, "recoil": 0.06, "range": 35.0, "auto": false, "pellets": 8, "zoom": 1.05},
		{"name": "M14 DMR", "kind": "dmr", "damage": 65.0, "rate": 0.42, "mag": 10, "reserve": 60, "reload": 2.4, "spread": 0.006, "recoil": 0.045, "range": 140.0, "auto": false, "pellets": 1, "zoom": 2.2},
		{"name": "M9 Sidearm", "kind": "pistol", "damage": 28.0, "rate": 0.22, "mag": 15, "reserve": 75, "reload": 1.5, "spread": 0.02, "recoil": 0.02, "range": 55.0, "auto": false, "pellets": 1, "zoom": 1.1}
	]

static func build_weapon(index: int, first_person: bool = false) -> Node3D:
	var data = weapon_data()[clampi(index, 0, weapon_data().size() - 1)]
	var kind = data.kind
	var root = Node3D.new()
	root.name = "Weapon_" + str(index)
	var metal = material(color("#59636d"), 0.32, 0.78)
	var dark = material(color("#20262c"), 0.48, 0.65)
	var polymer = material(color("#171c20"), 0.82, 0.05)
	var wood = textured_material(color("#70452a"), color("#3b2518"), 4, 0.72)
	var steel = material(color("#aab4bd"), 0.24, 0.88)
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
	box(root, "Receiver", Vector3(0.12, body_height, length * 0.62), Vector3(0, 0, 0), metal)
	box(root, "UpperRail", Vector3(0.105, 0.025, length * 0.55), Vector3(0, body_height * 0.5 + 0.018, -0.02), dark)
	for i in range(7):
		box(root, "RailTooth" + str(i), Vector3(0.11, 0.012, 0.018), Vector3(0, body_height * 0.5 + 0.038, -length * 0.25 + i * 0.035), steel)
	var barrel_length = length * 0.48
	var barrel_z = -length * 0.31 - barrel_length * 0.5
	cylinder(root, "Barrel", 0.018 if kind != "shotgun" else 0.026, barrel_length, Vector3(0, 0.018, barrel_z), dark, Vector3(PI * 0.5, 0, 0), 10)
	cylinder(root, "MuzzleBrake", 0.027, 0.055, Vector3(0, 0.018, barrel_z - barrel_length * 0.5), steel, Vector3(PI * 0.5, 0, 0), 10)
	var handguard_z = -length * 0.34
	var handguard_mat = wood if kind == "ak" else polymer
	box(root, "Handguard", Vector3(0.105, 0.095, length * 0.30), Vector3(0, -0.005, handguard_z), handguard_mat)
	for side in [-1, 1]:
		box(root, "HandguardRib" + str(side), Vector3(0.012, 0.07, length * 0.25), Vector3(side * 0.058, -0.005, handguard_z), dark)
	var magazine_mat = wood if kind == "ak" else dark
	var magazine_rotation = -0.22 if kind == "ak" else -0.08
	box(root, "Magazine", Vector3(0.085, 0.25 if kind != "shotgun" else 0.08, 0.11), Vector3(0, -0.17, 0.025), magazine_mat, false, Vector3(magazine_rotation, 0, 0))
	box(root, "Grip", Vector3(0.075, 0.19, 0.09), Vector3(0, -0.14, 0.19), polymer, false, Vector3(-0.25, 0, 0))
	if kind != "pistol":
		box(root, "Stock", Vector3(0.10, 0.13, 0.28), Vector3(0, -0.005, length * 0.43), handguard_mat)
		box(root, "StockPad", Vector3(0.115, 0.16, 0.035), Vector3(0, -0.005, length * 0.58), dark)
	else:
		box(root, "Slide", Vector3(0.10, 0.055, 0.22), Vector3(0, 0.065, -0.03), steel)
	var sight = Node3D.new()
	sight.name = "HoloSight"
	sight.position = Vector3(0, body_height * 0.5 + 0.09, -0.04)
	root.add_child(sight)
	box(sight, "SightBase", Vector3(0.11, 0.035, 0.15), Vector3.ZERO, dark)
	for side in [-1, 1]:
		box(sight, "SightPost" + str(side), Vector3(0.018, 0.11, 0.025), Vector3(side * 0.047, 0.07, -0.045), dark)
	box(sight, "SightTop", Vector3(0.11, 0.018, 0.025), Vector3(0, 0.125, -0.045), dark)
	var lens_mat = material(color("#4db6ff"), 0.12, 0.25, color("#123b66"))
	lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_mat.albedo_color = Color(0.3, 0.75, 1.0, 0.28)
	box(sight, "Lens", Vector3(0.082, 0.075, 0.008), Vector3(0, 0.07, -0.047), lens_mat)
	box(sight, "Reticle", Vector3(0.009, 0.009, 0.006), Vector3(0, 0.07, -0.054), material(color("#ff5b45"), 0.2, 0.0, color("#ff2b18")))
	if kind == "dmr":
		cylinder(sight, "Scope", 0.045, 0.28, Vector3(0, 0.10, 0), dark, Vector3(PI * 0.5, 0, 0), 16)
		cylinder(sight, "ScopeLens", 0.052, 0.018, Vector3(0, 0.10, -0.15), lens_mat, Vector3(PI * 0.5, 0, 0), 16)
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
	if first_person:
		var sleeve = textured_material(color("#46543a"), color("#273321"), 2, 0.9)
		var glove = material(color("#171a1c"), 0.9)
		box(root, "RightSleeve", Vector3(0.13, 0.13, 0.42), Vector3(0.17, -0.22, 0.30), sleeve, false, Vector3(-0.35, 0.2, -0.35))
		sphere(root, "RightGlove", 0.075, Vector3(0.04, -0.10, 0.13), glove, Vector3(0.8, 0.75, 1.2))
		box(root, "LeftSleeve", Vector3(0.12, 0.12, 0.38), Vector3(-0.18, -0.18, -0.20), sleeve, false, Vector3(-0.5, -0.2, 0.45))
		sphere(root, "LeftGlove", 0.07, Vector3(-0.04, -0.08, handguard_z), glove, Vector3(0.8, 0.75, 1.2))
		root.scale = Vector3(0.82, 0.82, 0.82)
	return root

static func build_character(team: int, weapon_index: int) -> Node3D:
	var root = Node3D.new()
	root.name = "Character"
	var uniform = textured_material(color("#46543a") if team == 0 else color("#3b3540"), color("#202a1c") if team == 0 else color("#711f28"), 2, 0.92)
	var vest = material(color("#242b25") if team == 0 else color("#211d22"), 0.88)
	var skin = material(color("#a87552") if team == 0 else color("#8d624c"), 0.9)
	var dark = material(color("#151a1c"), 0.82)
	var boot = material(color("#20211e"), 0.95)
	var left_leg = box(root, "LeftLeg", Vector3(0.22, 0.72, 0.25), Vector3(-0.16, 0.43, 0), uniform)
	var right_leg = box(root, "RightLeg", Vector3(0.22, 0.72, 0.25), Vector3(0.16, 0.43, 0), uniform)
	box(root, "LeftBoot", Vector3(0.24, 0.18, 0.36), Vector3(-0.16, 0.10, -0.05), boot)
	box(root, "RightBoot", Vector3(0.24, 0.18, 0.36), Vector3(0.16, 0.10, -0.05), boot)
	box(root, "Torso", Vector3(0.56, 0.65, 0.32), Vector3(0, 1.15, 0), uniform)
	box(root, "PlateCarrier", Vector3(0.59, 0.43, 0.37), Vector3(0, 1.18, -0.01), vest)
	for x in [-0.18, 0, 0.18]:
		box(root, "Pouch" + str(x), Vector3(0.14, 0.17, 0.08), Vector3(x, 1.05, -0.23), dark)
	var left_arm = box(root, "LeftArm", Vector3(0.18, 0.58, 0.20), Vector3(-0.39, 1.16, -0.08), uniform, false, Vector3(-0.45, 0, -0.18))
	var right_arm = box(root, "RightArm", Vector3(0.18, 0.58, 0.20), Vector3(0.39, 1.16, -0.08), uniform, false, Vector3(-0.65, 0, 0.18))
	sphere(root, "LeftHand", 0.09, Vector3(-0.30, 0.92, -0.30), dark)
	sphere(root, "RightHand", 0.09, Vector3(0.28, 0.98, -0.28), dark)
	sphere(root, "Head", 0.22, Vector3(0, 1.72, 0), skin, Vector3(0.9, 1.05, 0.9))
	sphere(root, "Helmet", 0.25, Vector3(0, 1.82, 0.02), uniform, Vector3(1.0, 0.62, 1.0))
	box(root, "HelmetRail", Vector3(0.34, 0.045, 0.08), Vector3(0, 1.84, -0.19), dark)
	box(root, "Visor", Vector3(0.30, 0.075, 0.035), Vector3(0, 1.73, -0.20), material(color("#172b38"), 0.18, 0.65))
	if team == 0:
		box(root, "FlagBlue", Vector3(0.12, 0.055, 0.012), Vector3(-0.20, 1.34, -0.205), material(color("#0038a8")))
		box(root, "FlagRed", Vector3(0.12, 0.055, 0.012), Vector3(-0.20, 1.28, -0.205), material(color("#ce1126")))
		box(root, "FlagStar", Vector3(0.025, 0.025, 0.014), Vector3(-0.24, 1.34, -0.215), material(color("#fcd116"), 0.4, 0.0, color("#fcd116")))
	else:
		box(root, "Mask", Vector3(0.28, 0.16, 0.04), Vector3(0, 1.62, -0.20), dark)
		box(root, "FactionBand", Vector3(0.20, 0.07, 0.025), Vector3(0.39, 1.30, -0.19), material(color("#8f1717"), 0.7, 0.0, color("#3d0808")))
	var gun_mount = Node3D.new()
	gun_mount.name = "GunMount"
	gun_mount.position = Vector3(0.28, 1.18, -0.38)
	root.add_child(gun_mount)
	var weapon = build_weapon(weapon_index, false)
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
	var ground_mat = textured_material(color("#555b5c") if map_index == 0 else color("#59634b"), color("#303838"), 3 if map_index == 0 else 2, 0.96)
	var wall_mat = textured_material(color("#77716a") if map_index == 0 else color("#6b6254"), color("#45433f"), 1, 0.92)
	var metal_mat = textured_material(color("#46616a") if map_index == 0 else color("#596047"), color("#26363c"), 4, 0.55, 0.45)
	var crate_mat = textured_material(color("#76613f"), color("#3e3425"), 3, 0.88)
	var concrete = textured_material(color("#85837b"), color("#55564f"), 1, 0.95)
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
			box(root, "Warehouse" + str(i), b[0], b[1], wall_mat, true)
			box(root, "WarehouseRoof" + str(i), b[0] + Vector3(0.5, 0.25, 0.5), b[1] + Vector3(0, b[0].y * 0.5 + 0.12, 0), metal_mat)
		for i in range(12):
			var x = -27.0 + (i % 4) * 17.0
			var z = -22.0 + floori(float(i) / 4.0) * 20.0
			var pos = Vector3(x + (i % 2) * 2.0, 1.1, z)
			box(root, "Container" + str(i), Vector3(5.5, 2.2, 2.5), pos, metal_mat if i % 2 == 0 else crate_mat, true, Vector3(0, 0.12 * (i % 3), 0))
		for i in range(18):
			var angle = i * 2.4
			var pos = Vector3(sin(angle) * (10 + i % 5 * 3), 0.65, cos(angle) * (9 + i % 4 * 4))
			box(root, "Barrier" + str(i), Vector3(2.8, 1.3, 0.65), pos, concrete, true, Vector3(0, angle, 0))
		for i in range(10):
			var pos = Vector3(-25 + i * 5.5, 0.55, 3 + sin(i) * 4)
			box(root, "Crate" + str(i), Vector3(1.1, 1.1, 1.1), pos, crate_mat, true, Vector3(0, i * 0.3, 0))
		data.nav = [Vector3(0, 0, 24), Vector3(-15, 0, 15), Vector3(15, 0, 15), Vector3(-20, 0, -5), Vector3(20, 0, -5), Vector3(0, 0, 0), Vector3(-15, 0, -18), Vector3(15, 0, -18), Vector3(0, 0, -25)]
	else:
		data.player_spawn = Vector3(0, 0.1, 33)
		data.enemy_spawn = Vector3(0, 0.1, -33)
		data.sites = [add_site(root, "A", Vector3(-22, 0, -15)), add_site(root, "B", Vector3(22, 0, 15))]
		box(root, "RelayHall", Vector3(18, 4.5, 12), Vector3(0, 2.25, -18), wall_mat, true)
		box(root, "RelayRoof", Vector3(19, 0.3, 13), Vector3(0, 4.6, -18), metal_mat)
		box(root, "OperationsBlock", Vector3(12, 3.0, 9), Vector3(-23, 1.5, 19), concrete, true)
		box(root, "OperationsRoof", Vector3(13, 0.25, 10), Vector3(-23, 3.1, 19), metal_mat)
		for i in range(16):
			var angle = i * 2.1
			var radius = 10.0 + (i % 4) * 5.0
			var pos = Vector3(sin(angle) * radius, 1.0 + (i % 3) * 0.25, cos(angle) * radius)
			sphere(root, "Rock" + str(i), 1.4 + (i % 3) * 0.35, pos, wall_mat, Vector3(1.2, 0.75, 1.0))
		for i in range(8):
			var x = -28 + (i % 4) * 18
			var z = -5 + floori(float(i) / 4.0) * 22
			box(root, "TrenchWall" + str(i), Vector3(7, 1.0, 0.7), Vector3(x, 0.5, z), concrete, true, Vector3(0, 0.25 * i, 0))
		for i in range(4):
			var pos = Vector3(-27 + i * 18, 3.0, 0 if i % 2 == 0 else -28)
			cylinder(root, "TowerLeg" + str(i), 0.18, 6.0, pos, metal_mat, Vector3.ZERO, 8)
			box(root, "TowerPlatform" + str(i), Vector3(3, 0.25, 3), pos + Vector3(0, 3.0, 0), metal_mat)
		data.nav = [Vector3(0, 0, 28), Vector3(-18, 0, 18), Vector3(18, 0, 18), Vector3(-22, 0, -12), Vector3(22, 0, -12), Vector3(0, 0, 0), Vector3(-12, 0, -25), Vector3(12, 0, -25), Vector3(0, 0, -30)]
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

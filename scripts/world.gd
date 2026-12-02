class_name World
## The scenery: sky, fog, sun, the floating stage (built from the same data as its collision),
## the rock underneath and the distant islands.


static func build(parent: Node3D) -> void:
	# sky, fog and soft ambient light (the prototype's sky blue)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7fb2e8").linear_to_srgb()   # compensates a double gamma step on the background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfefff")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("#9cc4ee")
	env.fog_density = 0.004
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # plain colours, like the browser version
	env.fog_sky_affect = 0.0                             # fog on the islands, not the sky
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff1d6")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	parent.add_child(sun)
	sun.look_at_from_position(Vector3(20, 40, 15), Vector3.ZERO)

	# platforms: visuals come from the same data as collision, so they can never disagree
	for p in Stage.LAYOUT:
		var x: float = p[0]
		var y: float = p[1]
		var z: float = p[2]
		var w: float = p[3]
		var h: float = p[4]
		var d: float = p[5]
		var soft: bool = p[7]
		_box(parent, Vector3(w, h, d), Vector3(x, y - h / 2, z), mat(p[6]))
		# edge band just below the top so it never covers the walking surface
		var trim := mat("#f2c14e" if soft else "#e9eef7", 0.6)
		trim.emission_enabled = true
		trim.emission = Color("#3a2600") if soft else Color("#111111")
		_box(parent, Vector3(w + 0.12, 0.12, d + 0.12), Vector3(x, y - 0.14, z), trim, false)

	# underside rock so the stage reads as floating
	var rock := _cone(parent, 11.0, 12.0, 7, Vector3(0, -9, 0), mat("#5a4a3f", 1.0))
	rock.scale = Vector3(1.3, 1, 1)
	# distant islands for depth (seeded so the skyline is the same every time)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		var a := float(i) / 14.0 * TAU
		var r := 90.0 + rng.randf() * 60.0
		_cone(parent, 4.0 + rng.randf() * 6.0, 8.0 + rng.randf() * 8.0, 6,
			Vector3(cos(a) * r, -10.0 + rng.randf() * 30.0, sin(a) * r), mat("#6f8a6a", 1.0))


static func mat(color: String, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, m: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _cone(parent: Node3D, radius: float, height: float, sides: int, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius     # wide at the top, point at the bottom: a floating rock
	cm.bottom_radius = 0.0
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi

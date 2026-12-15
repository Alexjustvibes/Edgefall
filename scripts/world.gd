class_name World
## The sky-citadel arena: atmospheric sky & lighting, sculpted floating stage
## (100% collision parity with Stage.LAYOUT), underside masonry vaults & crystal spires,
## distant sky-islands with ancient ruins & waterfalls, abyssal cloud sea, and drifting sky-motes.


static func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "WorldRoot"
	parent.add_child(root)

	var anim := _CitadelAnimator.new()
	anim.name = "CitadelAnimator"
	root.add_child(anim)

	_build_atmosphere(root)
	_build_stage(root, anim)
	_build_sky_islands(root, anim)
	_build_clouds(root)
	_build_sky_motes(root, anim)


static func mat(color: String, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	return m


static func _metal_mat(color: String, rough := 0.38, metal := 0.78) -> StandardMaterial3D:
	var m := mat(color, rough)
	m.metallic = metal
	return m


static func _glow_mat(albedo: String, emit: String, energy := 1.8, rough := 0.3) -> StandardMaterial3D:
	var m := mat(albedo, rough)
	m.emission_enabled = true
	m.emission = Color(emit)
	m.emission_energy_multiplier = energy
	return m


# ---------- sky, lighting & atmosphere ----------

static func _build_atmosphere(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#0c2454")
	sky_mat.sky_horizon_color = Color("#e8b472")
	sky_mat.sky_curve = 0.22
	sky_mat.sky_energy_multiplier = 1.15
	sky_mat.ground_bottom_color = Color("#162944")
	sky_mat.ground_horizon_color = Color("#c89a6e")
	sky_mat.ground_curve = 0.14
	sky_mat.ground_energy_multiplier = 0.95
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.085

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_color = Color("#bdd8f7")
	env.ambient_light_energy = 0.65

	# ACES Filmic tonemapping for rich highlights & crisp fighter silhouettes
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 6.0

	# Subtle HDR bloom so emissive runes, crystals, and spells glow without washing out the scene
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 1.75
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.35)
	env.set_glow_level(2, 0.75)
	env.set_glow_level(3, 0.55)
	env.set_glow_level(4, 0.25)

	# Depth fog starts outside the arena so fighters remain 100% razor-sharp while distant islands gain aerial depth
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 42.0
	env.fog_depth_end = 225.0
	env.fog_depth_curve = 1.12
	env.fog_light_color = Color("#bfd2ea")
	env.fog_light_energy = 1.05
	env.fog_sun_scatter = 0.38
	env.fog_aerial_perspective = 0.52
	env.fog_sky_affect = 0.0

	var we := WorldEnvironment.new()
	we.name = "SkyEnvironment"
	we.environment = env
	parent.add_child(we)

	# Primary warm golden-hour sun with crisp cascaded shadows
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color("#ffe5ba")
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.35
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	parent.add_child(sun)
	sun.look_at_from_position(Vector3(38.0, 26.0, -40.0), Vector3.ZERO)

	# Cool cerulean sky rim / fill light opposite the sun so 3D forms read dramatically from every angle
	var rim := DirectionalLight3D.new()
	rim.name = "SkyRimLight"
	rim.light_color = Color("#7db8ff")
	rim.light_energy = 0.54
	rim.shadow_enabled = false
	parent.add_child(rim)
	rim.look_at_from_position(Vector3(-32.0, 18.0, 34.0), Vector3.ZERO)

	# Subtle underside arcane bounce light illuminating masonry arches & crystal spires below
	var under := DirectionalLight3D.new()
	under.name = "ArcaneBounceLight"
	under.light_color = Color("#42d8ec")
	under.light_energy = 0.24
	under.shadow_enabled = false
	parent.add_child(under)
	under.look_at_from_position(Vector3(0.0, -28.0, 4.0), Vector3(0.0, -2.0, 0.0))


# ---------- stage architecture (100% collision parity with Stage.LAYOUT) ----------

static func _build_stage(parent: Node3D, anim: _CitadelAnimator) -> void:
	var stone_dark := mat("#2c3747", 0.88)
	var stone_mid := mat("#3a475a", 0.84)
	var stone_light := mat("#4c5d73", 0.80)
	var steel_trim := _metal_mat("#263242", 0.36, 0.72)
	var bronze := _metal_mat("#6d573a", 0.42, 0.76)
	var gold := _metal_mat("#d4a44a", 0.28, 0.85)
	var cyan_glow := _glow_mat("#6ceeff", "#3ee6ff", 2.1, 0.22)
	var gold_glow := _glow_mat("#ffdf82", "#ffc846", 1.85, 0.25)

	for p in Stage.LAYOUT:
		var x: float = p[0]
		var y: float = p[1]
		var z: float = p[2]
		var w: float = p[3]
		var h: float = p[4]
		var d: float = p[5]
		var soft: bool = p[7]

		if not soft:
			_build_main_citadel_deck(parent, anim, Vector3(x, y, z), Vector3(w, h, d),
				stone_dark, stone_mid, stone_light, steel_trim, bronze, gold, cyan_glow)
		else:
			_build_floating_platform(parent, anim, Vector3(x, y, z), Vector3(w, h, d),
				stone_mid, bronze, gold, gold_glow, cyan_glow)


static func _build_main_citadel_deck(
	parent: Node3D,
	anim: _CitadelAnimator,
	top_center: Vector3,
	dims: Vector3,
	stone_dark: Material,
	stone_mid: Material,
	stone_light: Material,
	steel_trim: Material,
	bronze: Material,
	gold: Material,
	cyan_glow: Material
) -> void:
	var x := top_center.x
	var y := top_center.y
	var z := top_center.z
	var w := dims.x
	var h := dims.y
	var d := dims.z

	var deck_root := Node3D.new()
	deck_root.name = "MainCitadel"
	deck_root.position = Vector3(x, y, z)
	parent.add_child(deck_root)

	# 1. Top walking slab: exact Stage.LAYOUT top surface Y=0 and exact W x D footprint.
	# Procedural shader renders carved stone tiles, recessed border, and glowing runic compass with zero Z-fighting.
	var cap_h := 0.42
	var deck_mat := _main_deck_material(w, d)
	_box(deck_root, Vector3(w, cap_h, d), Vector3(0.0, -cap_h * 0.5, 0.0), deck_mat, true)

	# 2. Crisp beveled steel & glowing cyan perimeter trim strictly below Y = 0.0
	_box(deck_root, Vector3(w + 0.16, 0.13, d + 0.16), Vector3(0.0, -0.105, 0.0), steel_trim, false)
	_box(deck_root, Vector3(w + 0.22, 0.075, d + 0.22), Vector3(0.0, -0.22, 0.0), cyan_glow, false)
	_box(deck_root, Vector3(w + 0.26, 0.14, d + 0.26), Vector3(0.0, -0.34, 0.0), bronze, false)

	# 3. Recessed citadel masonry wall core spanning down to -h (-3.0)
	var wall_h := maxf(h - cap_h, 0.5)
	_box(deck_root, Vector3(w - 0.34, wall_h, d - 0.34), Vector3(0.0, -cap_h - wall_h * 0.5, 0.0), stone_dark, true)
	# Lower stone cornice ledge along the base of the 3m citadel wall
	_box(deck_root, Vector3(w - 0.04, 0.36, d - 0.04), Vector3(0.0, -h + 0.18, 0.0), stone_mid, true)
	_box(deck_root, Vector3(w + 0.06, 0.10, d + 0.06), Vector3(0.0, -h + 0.38, 0.0), bronze, false)

	# 4. Perimeter pilasters, corbels & recessed arch keystones along all 4 walls
	var wall_mid_y := -cap_h - wall_h * 0.5
	var x_bays := 6
	for i in range(x_bays + 1):
		var px := lerpf(-w * 0.5 + 2.2, w * 0.5 - 2.2, float(i) / float(x_bays))
		for sz: float in [-1.0, 1.0]:
			var pz := sz * (d * 0.5 - 0.08)
			_box(deck_root, Vector3(0.58, wall_h - 0.12, 0.34), Vector3(px, wall_mid_y, pz), stone_light, true)
			_box(deck_root, Vector3(0.68, 0.22, 0.44), Vector3(px, -0.58, pz + sz * 0.05), bronze, false)
		if i < x_bays:
			var bay_x := lerpf(-w * 0.5 + 2.2, w * 0.5 - 2.2, (float(i) + 0.5) / float(x_bays))
			for sz: float in [-1.0, 1.0]:
				var bz := sz * (d * 0.5 - 0.14)
				_box(deck_root, Vector3(2.2, 0.24, 0.22), Vector3(bay_x, -0.78, bz), stone_mid, false)
				_box(deck_root, Vector3(0.22, 0.34, 0.16), Vector3(bay_x, -1.05, bz + sz * 0.04), cyan_glow, false)

	var z_bays := 4
	for i in range(z_bays + 1):
		var pz := lerpf(-d * 0.5 + 2.2, d * 0.5 - 2.2, float(i) / float(z_bays))
		for sx: float in [-1.0, 1.0]:
			var px := sx * (w * 0.5 - 0.08)
			_box(deck_root, Vector3(0.34, wall_h - 0.12, 0.58), Vector3(px, wall_mid_y, pz), stone_light, true)
			_box(deck_root, Vector3(0.44, 0.22, 0.68), Vector3(px + sx * 0.05, -0.58, pz), bronze, false)
		if i < z_bays:
			var bay_z := lerpf(-d * 0.5 + 2.2, d * 0.5 - 2.2, (float(i) + 0.5) / float(z_bays))
			for sx: float in [-1.0, 1.0]:
				var bx := sx * (w * 0.5 - 0.14)
				_box(deck_root, Vector3(0.22, 0.24, 2.2), Vector3(bx, -0.78, bay_z), stone_mid, false)
				_box(deck_root, Vector3(0.16, 0.34, 0.22), Vector3(bx + sx * 0.04, -1.05, bay_z), cyan_glow, false)

	# 5. Four Corner Citadel Plinths/Pylons strictly flush/below Y = -0.05 & aligned to exact collision footprint
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx := sx * (w * 0.5 - 0.52)
			var cz := sz * (d * 0.5 - 0.52)
			# Stepped corner bastion body tucked cleanly beneath the top surface (no misleading visual overhang)
			_box(deck_root, Vector3(1.32, h - 0.06, 1.32), Vector3(cx, -h * 0.5 - 0.03, cz), stone_mid, true)
			_box(deck_root, Vector3(1.42, 0.12, 1.42), Vector3(cx, -0.11, cz), gold, false)
			_box(deck_root, Vector3(1.48, 0.085, 1.48), Vector3(cx, -0.23, cz), cyan_glow, false)
			_box(deck_root, Vector3(1.40, 0.24, 1.40), Vector3(cx, -h + 0.12, cz), bronze, false)
			# Hanging corner turret & arcane crystal finial below the corner
			_box(deck_root, Vector3(1.04, 1.05, 1.04), Vector3(cx, -h - 0.52, cz), stone_dark, true)
			_cone(deck_root, 0.64, 2.2, 6, Vector3(cx, -h - 2.1, cz), stone_mid)
			_crystal(deck_root, 0.24, 1.15, Vector3(cx, -h - 3.35, cz), cyan_glow)

	# 6. Underside stepped masonry vaults & diagonal flying ribs (Y = -3.0 down to -7.2)
	_box(deck_root, Vector3(w * 0.84, 1.05, d * 0.82), Vector3(0.0, -h - 0.52, 0.0), stone_dark, true)
	_box(deck_root, Vector3(w * 0.68, 1.0, d * 0.66), Vector3(0.0, -h - 1.52, 0.0), stone_mid, true)
	_box(deck_root, Vector3(w * 0.44, 0.95, d * 0.42), Vector3(0.0, -h - 2.48, 0.0), stone_dark, true)

	# Vaulted structural ribs radiating from the central underside hub toward edges and corners
	var rib_targets := [
		Vector3(w * 0.44, -h, d * 0.44),
		Vector3(-w * 0.44, -h, d * 0.44),
		Vector3(w * 0.44, -h, -d * 0.44),
		Vector3(-w * 0.44, -h, -d * 0.44),
		Vector3(w * 0.46, -h, 0.0),
		Vector3(-w * 0.46, -h, 0.0),
		Vector3(0.0, -h, d * 0.46),
		Vector3(0.0, -h, -d * 0.46),
	]
	var hub := Vector3(0.0, -h - 3.35, 0.0)
	for tgt in rib_targets:
		_strut(deck_root, hub, tgt, 0.52, stone_light)

	# Glowing Arcane Levitation Rings encircling the underside core
	var outer_ring := _torus(deck_root, 4.75, 5.18, Vector3(0.0, -h - 3.15, 0.0), gold, 32)
	var inner_ring := _torus(deck_root, 3.35, 3.62, Vector3(0.0, -h - 3.35, 0.0), cyan_glow, 28)
	anim.add_spin(outer_ring, 0.14)
	anim.add_spin(inner_ring, -0.26)

	# 7. Craggy multi-tiered floating rock spires & glowing crystal veins underneath
	_build_underside_rock_spires(deck_root, anim, w, d, h, cyan_glow)


static func _build_underside_rock_spires(
	parent: Node3D,
	anim: _CitadelAnimator,
	w: float,
	d: float,
	h: float,
	cyan_glow: Material
) -> void:
	var rock_slate := mat("#3a3d49", 0.96)
	var rock_warm := mat("#57493f", 0.96)
	var rock_deep := mat("#2c303b", 0.98)

	# Massive central craggy floating rock spire
	var main_spire := _cone(parent, 10.2, 18.0, 7, Vector3(0.0, -h - 9.8, 0.0), rock_slate)
	main_spire.scale = Vector3(1.22, 1.0, 0.96)
	main_spire.rotation.y = 0.28

	# Secondary layered rock fangs clinging around the underside for dramatic craggy silhouette
	var fangs := [
		[Vector3(-6.8, -h - 6.6, 4.2), 4.6, 11.5, 6, Vector3(0.12, 0.4, -0.14), rock_warm],
		[Vector3(7.1, -h - 6.9, -3.8), 4.8, 12.2, 6, Vector3(-0.11, 1.1, 0.15), rock_warm],
		[Vector3(5.6, -h - 7.4, 5.2), 4.0, 10.8, 5, Vector3(0.14, 2.0, 0.10), rock_deep],
		[Vector3(-6.0, -h - 7.2, -4.9), 4.2, 11.4, 5, Vector3(-0.13, 2.7, -0.12), rock_deep],
		[Vector3(0.8, -h - 9.6, 6.2), 3.4, 9.8, 6, Vector3(0.18, 0.7, 0.04), rock_slate],
		[Vector3(-1.2, -h - 9.2, -6.0), 3.5, 10.2, 6, Vector3(-0.16, 1.8, -0.05), rock_slate],
		[Vector3(0.0, -h - 14.8, 0.0), 3.2, 11.0, 5, Vector3(0.04, 0.9, -0.05), rock_deep],
	]
	for f in fangs:
		var c := _cone(parent, f[1], f[2], f[3], f[0], f[5])
		c.rotation = f[4]

	# Glowing cyan crystal veins jutting from rock fissures underneath
	var veins := [
		[Vector3(-4.8, -h - 7.4, 4.6), 0.42, 3.6, Vector3(0.55, 0.3, -0.52)],
		[Vector3(5.2, -h - 8.0, -4.2), 0.45, 3.9, Vector3(-0.48, 0.8, 0.56)],
		[Vector3(4.9, -h - 6.6, 4.4), 0.36, 3.1, Vector3(0.46, -0.4, 0.48)],
		[Vector3(-5.1, -h - 6.9, -4.4), 0.38, 3.3, Vector3(-0.50, 0.2, -0.44)],
		[Vector3(0.5, -h - 12.2, 3.4), 0.44, 4.1, Vector3(0.42, 0.0, 0.12)],
		[Vector3(-0.8, -h - 11.8, -3.2), 0.42, 3.8, Vector3(-0.40, 0.1, -0.14)],
		[Vector3(3.1, -h - 13.6, 0.6), 0.36, 3.5, Vector3(0.10, 0.2, 0.44)],
		[Vector3(-2.9, -h - 13.4, -0.7), 0.38, 3.6, Vector3(-0.12, -0.1, -0.46)],
	]
	for v in veins:
		var cr := _crystal(parent, v[1], v[2], v[0], cyan_glow)
		cr.rotation = v[3]

	# Detached levitating satellite rock shards hovering below the arena perimeter
	var shard_rng := RandomNumberGenerator.new()
	shard_rng.seed = 109
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.35
		var rx := (w * 0.5 + 2.4 + shard_rng.randf() * 3.5) * cos(a)
		var rz := (d * 0.5 + 2.0 + shard_rng.randf() * 3.2) * sin(a)
		var ry := -h - 4.2 - shard_rng.randf() * 9.5
		var holder := Node3D.new()
		holder.position = Vector3(rx, ry, rz)
		parent.add_child(holder)
		var rock_m := rock_warm if i % 2 == 0 else rock_slate
		var shard := _cone(holder, 0.9 + shard_rng.randf() * 0.85, 2.2 + shard_rng.randf() * 2.2, 5, Vector3.ZERO, rock_m)
		shard.rotation = Vector3(shard_rng.randf_range(-0.22, 0.22), shard_rng.randf() * TAU, shard_rng.randf_range(-0.22, 0.22))
		if i % 2 == 0:
			_crystal(holder, 0.16, 0.95, Vector3(0.0, -1.2, 0.0), cyan_glow)
		anim.add_bob(holder, ry, 0.32 + shard_rng.randf() * 0.22, 0.65 + shard_rng.randf() * 0.45, shard_rng.randf() * TAU)


static func _build_floating_platform(
	parent: Node3D,
	anim: _CitadelAnimator,
	top_center: Vector3,
	dims: Vector3,
	stone_mid: Material,
	bronze: Material,
	gold: Material,
	gold_glow: Material,
	cyan_glow: Material
) -> void:
	var w := dims.x
	var h := dims.y
	var d := dims.z

	var plat_root := Node3D.new()
	plat_root.name = "FloatingPlatform"
	plat_root.position = top_center
	parent.add_child(plat_root)

	# 1. Exact top walking slab (top at local Y = 0.0, exact W x D footprint)
	var slab_h := minf(0.24, h * 0.5)
	var deck_mat := _platform_deck_material(w, d)
	_box(plat_root, Vector3(w, slab_h, d), Vector3(0.0, -slab_h * 0.5, 0.0), deck_mat, true)

	# 2. Warm glowing golden runic edge band & bronze housing strictly below top surface
	_box(plat_root, Vector3(w + 0.14, 0.14, d + 0.14), Vector3(0.0, -0.19, 0.0), bronze, false)
	_box(plat_root, Vector3(w + 0.20, 0.072, d + 0.20), Vector3(0.0, -0.155, 0.0), gold_glow, false)

	# Four sculpted bronze corner clasps flush below the edge
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(plat_root, Vector3(0.32, 0.20, 0.32),
				Vector3(sx * (w * 0.5 - 0.04), -0.17, sz * (d * 0.5 - 0.04)), gold, false)

	# 3. Sleek tapered underside stone/bronze hull matching height h (0.5m)
	var hull_h := maxf(h - slab_h, 0.2)
	_box(plat_root, Vector3(w - 1.1, hull_h, d - 0.85), Vector3(0.0, -slab_h - hull_h * 0.5, 0.0), stone_mid, true)
	_box(plat_root, Vector3(w - 2.3, 0.14, d - 1.65), Vector3(0.0, -h - 0.06, 0.0), bronze, false)

	# 4. Arcane underside crystal levitation anchor & hovering stabilizer halo
	var anchor_y := -h - 0.62
	var strut_base := Vector3(0.0, anchor_y + 0.12, 0.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_strut(plat_root, strut_base, Vector3(sx * (w * 0.28), -h + 0.02, sz * (d * 0.26)), 0.075, bronze)

	var anchor_holder := Node3D.new()
	anchor_holder.position = Vector3(0.0, anchor_y, 0.0)
	plat_root.add_child(anchor_holder)
	_crystal(anchor_holder, 0.28, 0.92, Vector3.ZERO, cyan_glow)
	var halo := _torus(anchor_holder, 0.96, 1.04, Vector3(0.0, 0.16, 0.0), gold_glow, 22)
	anim.add_spin(halo, 0.55)
	anim.add_bob(anchor_holder, anchor_y, 0.065, 1.85, top_center.x * 0.4 + top_center.y * 0.3)


# ---------- distant floating sky-islands, ancient ruins & waterfalls ----------

static func _build_sky_islands(parent: Node3D, anim: _CitadelAnimator) -> void:
	var vista_root := Node3D.new()
	vista_root.name = "DistantSkyIslands"
	parent.add_child(vista_root)

	var rock_a := mat("#4a515d", 0.96)
	var rock_b := mat("#5b5047", 0.96)
	var rock_c := mat("#3f4956", 0.96)
	var turf_a := mat("#4d7c57", 0.92)
	var turf_b := mat("#5e8d61", 0.92)
	var ruin_stone := mat("#7a828f", 0.86)
	var ruin_trim := _metal_mat("#b79355", 0.42, 0.7)
	var cyan_glow := _glow_mat("#6ceeff", "#3ee6ff", 2.0, 0.25)
	var waterfall_mat := _waterfall_material()

	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# Two dramatic hero islands framing the forward spawn sightline (-Z), kept off dead-center for clean silhouettes
	var hero_specs := [
		# [angle_rad, radius, y, top_radius, rock_height, ruin_type, has_waterfall]
		[-PI * 0.5 - 0.52, 108.0, 9.0, 11.5, 24.0, "arch", true],
		[-PI * 0.5 + 0.48, 102.0, 14.0, 10.5, 22.0, "monolith", true],
		[-PI * 0.5 - 1.15, 122.0, 19.0, 12.0, 26.0, "columns", true],
		[-PI * 0.5 + 1.18, 118.0, 6.0, 9.5, 20.0, "arch", false],
		[PI * 0.5 - 0.45, 112.0, 12.0, 11.0, 23.0, "monolith", true],
		[PI * 0.5 + 0.55, 126.0, 18.0, 10.5, 24.0, "columns", true],
	]

	for hspec in hero_specs:
		var ang: float = hspec[0]
		var dist: float = hspec[1]
		var pos := Vector3(cos(ang) * dist, hspec[2], sin(ang) * dist)
		_build_one_island(vista_root, anim, pos, hspec[3], hspec[4], hspec[5], hspec[6],
			rock_a, rock_b, turf_a, ruin_stone, ruin_trim, cyan_glow, waterfall_mat, rng)

	# Supporting 360-degree ring of varied floating sky-islands (safely 82m..160m outside the 60m blast zone)
	var ring_count := 14
	for i in ring_count:
		var base_ang := float(i) / float(ring_count) * TAU + 0.18
		# Keep dead-center forward (-PI/2) clear near horizon so distant backdrop stays crisp behind opponent
		var delta_fwd := absf(wrapf(base_ang - (-PI * 0.5), -PI, PI))
		var dist := (138.0 + rng.randf() * 24.0) if delta_fwd < 0.24 else (82.0 + rng.randf() * 76.0)
		var iy := (-14.0 + rng.randf() * 34.0) if delta_fwd >= 0.24 else (-10.0 + rng.randf() * 14.0)
		var rad := 4.8 + rng.randf() * 5.8
		var rh := 10.0 + rng.randf() * 13.0
		var rtype := "none"
		if i % 3 == 0:
			rtype = "columns"
		elif i % 4 == 1:
			rtype = "monolith"
		elif i % 5 == 2:
			rtype = "arch"
		var rock_m := rock_b if i % 3 == 0 else (rock_c if i % 2 == 0 else rock_a)
		var turf_m := turf_b if i % 2 == 0 else turf_a
		var pos := Vector3(cos(base_ang) * dist, iy, sin(base_ang) * dist)
		_build_one_island(vista_root, anim, pos, rad, rh, rtype, i == 3,
			rock_m, rock_c, turf_m, ruin_stone, ruin_trim, cyan_glow, waterfall_mat, rng)


static func _build_one_island(
	parent: Node3D,
	anim: _CitadelAnimator,
	pos: Vector3,
	radius: float,
	rock_height: float,
	ruin_type: String,
	has_waterfall: bool,
	rock_primary: Material,
	rock_secondary: Material,
	turf_mat: Material,
	ruin_stone: Material,
	ruin_trim: Material,
	cyan_glow: Material,
	waterfall_mat: Material,
	rng: RandomNumberGenerator
) -> void:
	var isl := Node3D.new()
	isl.position = pos
	# Orient island ruins roughly toward the central citadel arena
	isl.rotation.y = atan2(-pos.x, -pos.z) + rng.randf_range(-0.35, 0.35)
	parent.add_child(isl)

	# Main layered rock cone + 1-2 offset rock fangs
	var main_cone := _cone(isl, radius, rock_height, 7, Vector3(0.0, -rock_height * 0.5, 0.0), rock_primary, false)
	main_cone.scale = Vector3(1.0 + rng.randf() * 0.25, 1.0, 0.85 + rng.randf() * 0.28)
	main_cone.rotation.y = rng.randf() * TAU

	var sub_count := 2 if radius > 8.5 else 1
	for s in sub_count:
		var sa := rng.randf() * TAU
		var sr := radius * rng.randf_range(0.35, 0.58)
		var sh := rock_height * rng.randf_range(0.55, 0.82)
		var fang := _cone(isl, radius * rng.randf_range(0.42, 0.62), sh, 6,
			Vector3(cos(sa) * sr, -sh * 0.5 - 0.3, sin(sa) * sr), rock_secondary, false)
		fang.rotation = Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14))

	# Sculpted grassy/mossy cap & stone cliff rim
	var cap_h := 1.15 + radius * 0.08
	var cap := _cyl(isl, radius * 1.05, radius * 0.96, cap_h, 7, Vector3(0.0, cap_h * 0.38, 0.0), turf_mat, false)
	cap.scale = main_cone.scale
	cap.rotation.y = main_cone.rotation.y

	# Secondary sunlit moss terrace on larger islands
	if radius > 7.5:
		var mound := _cyl(isl, radius * 0.56, radius * 0.68, cap_h * 0.8, 7,
			Vector3(radius * 0.18, cap_h * 1.1, -radius * 0.12), turf_mat, false)
		mound.rotation.y = rng.randf() * TAU

	var top_y := cap_h * 0.88

	# Ancient citadel ruins
	if ruin_type == "arch":
		var span := radius * 0.56
		var arch_h := 5.2 + radius * 0.25
		_box(isl, Vector3(1.3, arch_h, 1.3), Vector3(-span * 0.5, top_y + arch_h * 0.5, 0.0), ruin_stone, false)
		_box(isl, Vector3(1.3, arch_h, 1.3), Vector3(span * 0.5, top_y + arch_h * 0.5, 0.0), ruin_stone, false)
		_box(isl, Vector3(span + 2.4, 1.25, 1.65), Vector3(0.0, top_y + arch_h + 0.5, 0.0), ruin_stone, false)
		_box(isl, Vector3(span + 2.6, 0.26, 1.8), Vector3(0.0, top_y + arch_h - 0.1, 0.0), ruin_trim, false)
		_box(isl, Vector3(span * 0.55, 0.22, 0.35), Vector3(0.0, top_y + arch_h - 0.35, 0.0), cyan_glow, false)
	elif ruin_type == "monolith":
		var mh := 8.5 + radius * 0.35
		_box(isl, Vector3(2.2, 1.1, 2.2), Vector3(0.0, top_y + 0.55, 0.0), ruin_stone, false)
		_box(isl, Vector3(1.45, mh, 1.45), Vector3(0.0, top_y + mh * 0.5 + 0.9, 0.0), ruin_stone, false)
		_cone(isl, 1.02, 2.2, 4, Vector3(0.0, top_y + mh + 2.0, 0.0), ruin_trim, false).rotation.x = PI
		_box(isl, Vector3(1.62, 0.32, 1.62), Vector3(0.0, top_y + mh * 0.65, 0.0), cyan_glow, false)
		var m_ring := _torus(isl, 1.95, 2.18, Vector3(0.0, top_y + mh * 0.72, 0.0), cyan_glow, 20)
		m_ring.rotation = Vector3(0.28, 0.0, 0.18)
		anim.add_spin(m_ring, 0.35)
	elif ruin_type == "columns":
		var count := 4
		for c in count:
			var ca := float(c) / float(count) * TAU + 0.5
			var cr := radius * 0.44
			var ch := 3.2 + rng.randf() * 4.4
			_cyl(isl, 0.52, 0.62, ch, 7, Vector3(cos(ca) * cr, top_y + ch * 0.5, sin(ca) * cr), ruin_stone, false)
			if c % 2 == 0:
				_box(isl, Vector3(1.35, 0.35, 1.35), Vector3(cos(ca) * cr, top_y + ch + 0.16, sin(ca) * cr), ruin_trim, false)

	# Cascading cyan energy / waterfall plunging from the front lip toward the abyss
	if has_waterfall:
		var wf_h := 38.0 + rng.randf() * 16.0
		var wf_w := 2.0 + radius * 0.16
		var lip_z := radius * 0.92
		# Glowing spring basin at the edge
		_cyl(isl, wf_w * 0.72, wf_w * 0.55, 0.35, 8, Vector3(0.0, top_y + 0.05, lip_z * 0.85), cyan_glow, false)
		var wf := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(wf_w, wf_h)
		pm.orientation = PlaneMesh.FACE_Z
		wf.mesh = pm
		wf.material_override = waterfall_mat
		wf.position = Vector3(0.0, top_y - wf_h * 0.5, lip_z + 0.25)
		wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		isl.add_child(wf)

	# Small floating satellite boulder drifting beside larger islands
	if radius > 8.0:
		var sat := Node3D.new()
		var sat_y := rng.randf_range(-2.0, 4.5)
		sat.position = Vector3(radius * 1.45, sat_y, rng.randf_range(-3.0, 3.0))
		isl.add_child(sat)
		_cone(sat, 1.8, 3.8, 5, Vector3.ZERO, rock_secondary, false)
		anim.add_bob(sat, sat_y, 0.55, 0.55 + rng.randf() * 0.3, rng.randf() * TAU)


# ---------- high-altitude stylized cloud bank & wispy horizon clouds ----------

static func _build_clouds(parent: Node3D) -> void:
	var cloud_root := Node3D.new()
	cloud_root.name = "SkyClouds"
	parent.add_child(cloud_root)

	# 1. Abyssal cloud sea deck far below the blast zone (Y = -42m)
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(460.0, 460.0)
	sea.mesh = sea_mesh
	sea.material_override = _cloud_sea_material()
	sea.position = Vector3(0.0, -42.0, 0.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_root.add_child(sea)

	# 2. Stylized 3D cloud bank clusters ringing the lower abyss (Y = -36m to -44m)
	var cloud_low := _cloud_puff_material("#f0dec8", "#b9c7db", 0.58)
	var cloud_high := _cloud_puff_material("#fff1dc", "#d6e0f0", 0.48)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202

	for i in 16:
		var a := float(i) / 16.0 * TAU + rng.randf_range(-0.12, 0.12)
		var r := 46.0 + rng.randf() * 88.0
		var cy := -36.0 - rng.randf() * 8.0
		_cloud_cluster(cloud_root, Vector3(cos(a) * r, cy, sin(a) * r), 11.0 + rng.randf() * 9.0, cloud_low, rng)

	# 3. Wispy sunlit horizon clouds floating at high altitude around the distant skyline
	for i in 14:
		var a := float(i) / 14.0 * TAU + rng.randf_range(-0.15, 0.15)
		var r := 125.0 + rng.randf() * 68.0
		var cy := 12.0 + rng.randf() * 34.0
		_cloud_cluster(cloud_root, Vector3(cos(a) * r, cy, sin(a) * r), 14.0 + rng.randf() * 12.0, cloud_high, rng, true)


static func _cloud_cluster(
	parent: Node3D,
	center: Vector3,
	base_size: float,
	m: Material,
	rng: RandomNumberGenerator,
	wispy := false
) -> void:
	var cluster := Node3D.new()
	cluster.position = center
	cluster.rotation.y = rng.randf() * TAU
	parent.add_child(cluster)

	var puffs := 3 if wispy else 4
	for p in puffs:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ox := (float(p) - float(puffs - 1) * 0.5) * base_size * (0.72 if wispy else 0.55)
		var oz := rng.randf_range(-base_size * 0.22, base_size * 0.22)
		var oy := rng.randf_range(-base_size * 0.08, base_size * 0.14)
		mi.position = Vector3(ox, oy, oz)
		var sx := base_size * rng.randf_range(0.65, 1.05) * (1.35 if wispy else 1.0)
		var sy := base_size * (rng.randf_range(0.14, 0.24) if wispy else rng.randf_range(0.24, 0.38))
		var sz := base_size * rng.randf_range(0.45, 0.78)
		mi.scale = Vector3(sx, sy, sz)
		cluster.add_child(mi)


# ---------- ambient floating golden & cyan sky-motes ----------

static func _build_sky_motes(parent: Node3D, anim: _CitadelAnimator) -> void:
	var count := 104
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count

	# Crisp lightweight faceted diamond mote (1 draw call for all 104 motes)
	var mesh := SphereMesh.new()
	mesh.radius = 0.085
	mesh.height = 0.22
	mesh.radial_segments = 4
	mesh.rings = 2
	mm.mesh = mesh

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SkyMotes"
	mmi.multimesh = mm
	mmi.material_override = _mote_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var mote_data: Array = []
	for i in count:
		var ang := rng.randf() * TAU
		# Keep motes orbiting the outer edge & airspace around the citadel so the center crosshair stays pristine
		var rad := 13.5 + rng.randf() * 21.0
		var y0 := -9.0 + rng.randf() * 24.0
		var rise := 0.35 + rng.randf() * 0.65
		var swirl := (0.04 + rng.randf() * 0.07) * (1.0 if i % 2 == 0 else -1.0)
		var sz := 0.55 + rng.randf() * 1.15
		var phase := rng.randf() * TAU
		var col := Color("#ffd970") if rng.randf() < 0.56 else Color("#52f0ff")
		mm.set_instance_color(i, col)
		mote_data.append([ang, rad, y0, rise, swirl, sz, phase])

	anim.set_motes(mm, mote_data)


# ---------- procedural shaders ----------

static func _main_deck_material(w: float, d: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

uniform vec2 half_size = vec2(14.0, 11.0);

varying vec3 v_pos;
varying vec3 v_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ring_mask(float r, float center, float half_w) {
	return 1.0 - smoothstep(half_w * 0.55, half_w, abs(r - center));
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	// Linear-space dark-slate citadel stone (~sRGB #3d4b5e) for strong fighter contrast
	vec3 stone_base = vec3(0.048, 0.072, 0.112);
	float rough = 0.84;
	float metal = 0.04;
	vec3 emit = vec3(0.0);

	if (v_nrm.y > 0.5) {
		vec2 p = v_pos.xz;
		float grain = vnoise(p * 1.45) * 0.65 + vnoise(p * 5.2) * 0.35;

		// Carved 2m x 2m ashlar stone flagstones
		vec2 tile_id = floor(p / 2.0);
		vec2 tile_f = abs(fract(p / 2.0) - 0.5);
		float seam = 1.0 - smoothstep(0.472, 0.494, max(tile_f.x, tile_f.y));
		float bevel = 1.0 - smoothstep(0.43, 0.476, max(tile_f.x, tile_f.y));
		float tile_var = (hash21(tile_id) - 0.5) * 0.018;

		vec3 col = stone_base + vec3(tile_var * 0.85, tile_var * 0.95, tile_var * 1.15);
		col += (grain - 0.5) * 0.014;
		col *= mix(0.55, 1.0, seam);
		col *= mix(0.88, 1.0, bevel);
		rough = clamp(0.76 + (1.0 - grain) * 0.14 + (1.0 - seam) * 0.12, 0.5, 0.96);

		// Outer arena coping border & recessed frame
		float edge_d = min(half_size.x - abs(p.x), half_size.y - abs(p.y));
		float coping = 1.0 - smoothstep(0.68, 0.76, edge_d);
		col = mix(col, vec3(0.026, 0.040, 0.066) + (grain - 0.5) * 0.008, coping * 0.85);

		// Recessed inner architectural groove at 1.25m from ledge
		float groove = ring_mask(edge_d, 1.25, 0.065);
		col = mix(col, col * 0.48, groove);

		// Brushed gold perimeter border at 0.78m from ledge
		float gold_border = ring_mask(edge_d, 0.78, 0.055);
		// Luminous cyan edge-awareness line at 0.18m from ledge
		float cyan_edge = ring_mask(edge_d, 0.18, 0.042);

		// Outer combat circle (r = 8.8m) & subtle cardinal sightlines
		float r = length(p);
		float outer_circle = ring_mask(r, 8.8, 0.06) * step(1.3, edge_d);
		float axis_x = (1.0 - smoothstep(0.035, 0.065, abs(p.x))) * step(4.35, r) * step(0.84, edge_d);
		float axis_z = (1.0 - smoothstep(0.035, 0.065, abs(p.y))) * step(4.35, r) * step(0.84, edge_d);
		float sightlines = clamp(outer_circle + axis_x + axis_z, 0.0, 1.0);

		// Corner geometric inlays
		vec2 cd = half_size - abs(p);
		float corner_box = step(cd.x, 2.15) * step(cd.y, 2.15);
		float corner_line = corner_box * ring_mask(max(cd.x, cd.y), 2.08, 0.05) * step(0.82, edge_d);

		// Center Runic Compass Medallion (r <= 4.35m)
		float med_disc = 1.0 - smoothstep(4.24, 4.32, r);
		col = mix(col, vec3(0.022, 0.034, 0.058) + (grain - 0.5) * 0.007, med_disc * 0.88);

		float med_gold_outer = ring_mask(r, 4.18, 0.085);
		float med_cyan_ring = ring_mask(r, 3.74, 0.052);
		float med_gold_inner = ring_mask(r, 2.66, 0.065);

		// 24 radial runic ticks between r = 2.95 and r = 3.44
		float ang = atan(p.y, p.x);
		float rune_sector = fract((ang + 3.14159265) / 6.2831853 * 24.0);
		float rune_tick = smoothstep(0.18, 0.28, rune_sector) * (1.0 - smoothstep(0.68, 0.78, rune_sector));
		float rune_band = smoothstep(2.92, 2.98, r) * (1.0 - smoothstep(3.40, 3.46, r));
		float rune_glyphs = rune_tick * rune_band;

		// 8-point celestial compass star inside r < 2.60
		float card_ang = abs(fract((ang / 1.5707963) + 0.5) - 0.5) * 1.5707963;
		float diag_ang = abs(fract(((ang + 0.7853981) / 1.5707963) + 0.5) - 0.5) * 1.5707963;
		float card_w = mix(0.24, 0.01, clamp(r / 2.55, 0.0, 1.0));
		float diag_w = mix(0.18, 0.01, clamp(r / 2.05, 0.0, 1.0));
		float card_star = (1.0 - smoothstep(card_w * 0.65, card_w, card_ang * max(r, 0.25))) * (1.0 - smoothstep(2.45, 2.56, r));
		float diag_star = (1.0 - smoothstep(diag_w * 0.65, diag_w, diag_ang * max(r, 0.25))) * (1.0 - smoothstep(1.92, 2.04, r));
		float core_seal = 1.0 - smoothstep(0.42, 0.50, r);
		float core_ring = ring_mask(r, 0.64, 0.045);

		float pulse = 0.88 + 0.12 * sin(TIME * 1.75);
		float gold_mask = clamp(gold_border + sightlines * 0.65 + corner_line + med_gold_outer + med_gold_inner + card_star, 0.0, 1.0);
		float cyan_mask = clamp(cyan_edge + med_cyan_ring + rune_glyphs * 0.82 + diag_star * 0.85 + core_seal + core_ring, 0.0, 1.0);

		// Linear-space brushed gold & luminous arcane cyan
		vec3 gold_col = vec3(0.72, 0.44, 0.09);
		vec3 cyan_col = vec3(0.07, 0.78, 1.0);

		col = mix(col, gold_col, gold_mask);
		col = mix(col, cyan_col, cyan_mask);
		metal = mix(metal, 0.76, gold_mask);
		rough = mix(rough, 0.30, clamp(gold_mask + cyan_mask, 0.0, 1.0));

		emit += gold_col * (med_gold_outer * 0.55 + card_star * 0.85 + gold_border * 0.28) * pulse;
		emit += cyan_col * (cyan_edge * 1.25 + med_cyan_ring * 1.45 + rune_glyphs * 1.25 + diag_star * 1.35 + (core_seal + core_ring) * 1.75) * pulse;

		ALBEDO = col;
	} else {
		// Chiseled side coping masonry (linear dark slate)
		float side_u = abs(v_nrm.x) > 0.5 ? v_pos.z : v_pos.x;
		float block_seam = 1.0 - smoothstep(0.46, 0.49, abs(fract(side_u / 2.0) - 0.5));
		float g = vnoise(vec2(side_u * 2.0, v_pos.y * 4.0));
		ALBEDO = (vec3(0.032, 0.048, 0.078) + (g - 0.5) * 0.012) * mix(0.62, 1.0, block_seam);
	}

	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("half_size", Vector2(w * 0.5, d * 0.5))
	return m


static func _platform_deck_material(w: float, d: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

uniform vec2 half_size = vec2(3.0, 2.0);

varying vec3 v_pos;
varying vec3 v_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(211.7, 389.3));
	p += dot(p, p + 31.1);
	return fract(p.x * p.y);
}

float ring_mask(float r, float center, float half_w) {
	return 1.0 - smoothstep(half_w * 0.55, half_w, abs(r - center));
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	// Linear-space honed sky-slate (~sRGB #55667c) so floating platforms read distinct from main deck
	vec3 base = vec3(0.095, 0.135, 0.195);
	float rough = 0.78;
	float metal = 0.08;
	vec3 emit = vec3(0.0);

	if (v_nrm.y > 0.5) {
		vec2 p = v_pos.xz;
		vec2 tf = abs(fract(p) - 0.5);
		float seam = 1.0 - smoothstep(0.465, 0.492, max(tf.x, tf.y));
		float tv = (hash21(floor(p)) - 0.5) * 0.018;
		vec3 col = (base + vec3(tv)) * mix(0.65, 1.0, seam);

		float edge_d = min(half_size.x - abs(p.x), half_size.y - abs(p.y));
		float border = ring_mask(edge_d, 0.22, 0.055);
		float r = length(p);
		float sigil_ring = ring_mask(r, 0.78, 0.048);
		float diamond = ring_mask(abs(p.x) + abs(p.y), 0.56, 0.045);
		float core = 1.0 - smoothstep(0.14, 0.20, r);

		float pulse = 0.88 + 0.12 * sin(TIME * 2.0);
		vec3 gold_col = vec3(0.86, 0.56, 0.11);
		vec3 cyan_col = vec3(0.09, 0.82, 1.0);

		float gmask = clamp(border + sigil_ring, 0.0, 1.0);
		float cmask = clamp(diamond + core, 0.0, 1.0);
		col = mix(col, gold_col, gmask);
		col = mix(col, cyan_col, cmask);
		metal = mix(metal, 0.72, gmask);
		rough = mix(rough, 0.30, clamp(gmask + cmask, 0.0, 1.0));
		emit = gold_col * (border * 0.75 + sigil_ring * 1.05) * pulse + cyan_col * cmask * 1.45 * pulse;
		ALBEDO = col;
	} else {
		ALBEDO = vec3(0.055, 0.082, 0.122);
	}

	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("half_size", Vector2(w * 0.5, d * 0.5))
	return m


static func _waterfall_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float s1 = vnoise(vec2(uv.x * 7.0, uv.y * 14.0 - TIME * 2.2));
	float s2 = vnoise(vec2(uv.x * 13.0 + 3.1, uv.y * 24.0 - TIME * 3.4));
	float foam = smoothstep(0.32, 0.88, s1 * 0.6 + s2 * 0.4);
	float edge_x = smoothstep(0.0, 0.24, uv.x) * smoothstep(1.0, 0.76, uv.x);
	float edge_y = smoothstep(0.0, 0.08, uv.y) * smoothstep(1.0, 0.68, uv.y);

	vec3 col = mix(vec3(0.04, 0.58, 0.95), vec3(0.72, 0.96, 1.0), foam);
	ALBEDO = col;
	EMISSION = col * (1.05 + foam * 0.95);
	ROUGHNESS = 0.25;
	ALPHA = edge_x * edge_y * (0.48 + foam * 0.36);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func _cloud_sea_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	vec2 drift = vec2(TIME * 0.008, -TIME * 0.005);
	float n = fbm(centered * 7.5 + drift);
	float billow = smoothstep(0.28, 0.78, n);

	vec3 trough = vec3(0.11, 0.20, 0.40);
	vec3 crest = vec3(0.86, 0.71, 0.52);
	vec3 col = mix(trough, crest, billow);

	float inner_open = smoothstep(0.03, 0.14, dist);
	float outer_fade = 1.0 - smoothstep(0.52, 0.96, dist);
	ALBEDO = col;
	ALPHA = outer_fade * mix(0.24, 0.72, inner_open) * (0.38 + billow * 0.55);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func _cloud_puff_material(top_hex: String, bottom_hex: String, opacity: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_never;

uniform vec4 top_col : source_color = vec4(0.96, 0.91, 0.84, 1.0);
uniform vec4 bot_col : source_color = vec4(0.72, 0.79, 0.88, 1.0);
uniform float alpha_val = 0.55;

varying vec3 v_nrm;

void vertex() {
	v_nrm = NORMAL;
}

void fragment() {
	float t = clamp(v_nrm.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(bot_col.rgb, top_col.rgb, smoothstep(0.15, 0.85, t));
	ALPHA = alpha_val;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("top_col", Color(top_hex))
	m.set_shader_parameter("bot_col", Color(bottom_hex))
	m.set_shader_parameter("alpha_val", opacity)
	return m


static func _mote_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
	ALBEDO = COLOR.rgb * 1.95;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


# ---------- procedural mesh helpers ----------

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


static func _cyl(parent: Node3D, top_r: float, bot_r: float, height: float, sides: int, at: Vector3, m: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _cone(parent: Node3D, radius: float, height: float, sides: int, at: Vector3, m: Material, shadows := true) -> MeshInstance3D:
	return _cyl(parent, radius, 0.0, height, sides, at, m, shadows)


static func _torus(parent: Node3D, inner_r: float, outer_r: float, at: Vector3, m: Material, rings := 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = rings
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _crystal(parent: Node3D, radius: float, height: float, at: Vector3, m: Material) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	var upper_h := height * 0.38
	var lower_h := height * 0.62
	_cyl(n, 0.0, radius, upper_h, 5, Vector3(0.0, upper_h * 0.5, 0.0), m, false)
	_cyl(n, radius, 0.0, lower_h, 5, Vector3(0.0, -lower_h * 0.5, 0.0), m, false)
	return n


static func _strut(parent: Node3D, a: Vector3, b: Vector3, thickness: float, m: Material) -> MeshInstance3D:
	var diff := b - a
	var length := diff.length()
	var mi := _box(parent, Vector3(thickness, thickness, length), (a + b) * 0.5, m, false)
	if length > 0.001:
		var dir := diff / length
		var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		mi.basis = Basis.looking_at(dir, up)
	return mi


# ---------- lightweight ambient animation controller ----------

class _CitadelAnimator extends Node3D:
	var _t := 0.0
	var _spins: Array = []
	var _bobs: Array = []
	var _mote_mm: MultiMesh
	var _motes: Array = []

	func add_spin(node: Node3D, speed: float) -> void:
		_spins.append([node, speed])

	func add_bob(node: Node3D, base_y: float, amp: float, freq: float, phase: float) -> void:
		_bobs.append([node, base_y, amp, freq, phase])

	func set_motes(mm: MultiMesh, data: Array) -> void:
		_mote_mm = mm
		_motes = data
		_update_motes()

	func _process(delta: float) -> void:
		_t += delta
		for s in _spins:
			var n: Node3D = s[0]
			if is_instance_valid(n):
				n.rotate_y(s[1] * delta)
		for b in _bobs:
			var n: Node3D = b[0]
			if is_instance_valid(n):
				n.position.y = b[1] + sin(_t * b[3] + b[4]) * b[2]
		if _mote_mm != null:
			_update_motes()

	func _update_motes() -> void:
		var count := _motes.size()
		for i in count:
			var d: Array = _motes[i]
			var ang: float = d[0] + _t * d[4]
			var rad: float = d[1] + sin(_t * 0.5 + d[6]) * 0.75
			var y: float = fposmod((d[2] + _t * d[3]) + 10.0, 27.0) - 10.0
			var pulse: float = d[5] * (0.78 + 0.22 * sin(_t * 2.2 + d[6]))
			var basis := Basis.from_euler(Vector3(0.0, ang * 2.0 + _t * 0.9, 0.0)).scaled(Vector3(pulse, pulse, pulse))
			_mote_mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(ang) * rad, y, sin(ang) * rad)))

class_name Rigs
## First-person rigs (what you see of yourself). Each returns:
##   {root, pivot (the attack hand), base_z, glow (material that lights up on swings),
##    wand_pivot, wand_base_z, wand_glow, dagger, tome}   (wizard-only keys are null for the hammer)


static func build(fighter: String, cam: Node3D) -> Dictionary:
	if fighter == "bender":
		return build_bender(cam)
	if fighter == "spiderguy":
		return build_spiderguy(cam)
	if fighter == "captain":
		return build_captain(cam)
	if fighter == "cube":
		return build_cube(cam)
	return build_wizard(cam) if fighter == "wizard" else build_hammer(cam)


## CUBE GUY: chunky square mustard sleeves and stone-grey block fists, all plain boxes. The right fist holds the
## CHIPPER, a stubby one-sided stone wedge on a short handle, whose edge glows on swings and builds.
static func build_cube(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var sleeve := _mat(Fighters.CUBE_MUSTARD, 0.9)
	var fist := _mat(Fighters.CUBE_STONE, 0.95)
	var cuff := _mat(Fighters.CUBE_MUSTARD, 0.9)
	cuff.albedo_color = Color(Fighters.CUBE_MUSTARD).darkened(0.3)

	var pivot := Node3D.new()                                   # left: the punching fist
	pivot.position = Vector3(-0.24, -0.27, -0.3)
	root.add_child(pivot)
	_mesh(pivot, _box(0.12, 0.12, 0.26), sleeve, Vector3(0.01, -0.02, 0.08))      # square sleeve
	_mesh(pivot, _box(0.125, 0.03, 0.03), cuff, Vector3(0.01, 0.035, -0.04))       # cuff line
	_mesh(pivot, _box(0.11, 0.11, 0.12), fist, Vector3(0, 0, -0.1))               # block fist
	var glow := _glow_mat(Fighters.CUBE_STONE, 0.9, 0.0)           # the knuckle face lights up on swings
	_mesh(pivot, _box(0.112, 0.06, 0.006), glow, Vector3(0, 0.0, -0.163))

	var tool := Node3D.new()                                    # right: the CHIPPER
	tool.position = Vector3(0.23, -0.28, -0.3)
	root.add_child(tool)
	_mesh(tool, _box(0.12, 0.12, 0.26), sleeve, Vector3(-0.01, -0.02, 0.08))
	_mesh(tool, _box(0.125, 0.03, 0.03), cuff, Vector3(-0.01, 0.035, -0.04))
	_mesh(tool, _box(0.11, 0.11, 0.12), fist, Vector3(0, 0, -0.1))
	_mesh(tool, _box(0.035, 0.22, 0.035), _mat("#8a6a4a", 0.9), Vector3(0, 0.1, -0.1))   # short handle
	_mesh(tool, _box(0.05, 0.08, 0.16), _mat("#6b7480", 0.7, 0.2), Vector3(0, 0.22, -0.16))   # the stone wedge
	var edge := _glow_mat("#ffd27a", 0.3, 0.0)                    # its cutting edge: glows on specials
	_mesh(tool, _box(0.052, 0.02, 0.02), edge, Vector3(0, 0.22, -0.245))
	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": glow,
		"wand_pivot": tool, "wand_base_z": -0.3, "wand_glow": edge, "dagger": null, "tome": null}


## SPIDER-GUY: charcoal sleeves, teal gloves with dark knuckle plates. The right wrist carries a compact silk
## spinner (a small drum with a teal nozzle that glows on specials). Simple original shapes only.
static func build_spiderguy(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var suit := _mat(Fighters.SPG_SUIT, 0.75)
	var glove := _mat(Fighters.SPG_TEAL, 0.5)
	var plate := _mat("#1a1d22", 0.4, 0.3)

	var pivot := Node3D.new()                                   # left hand: throws silk, guards for the kicks
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_mesh(pivot, _cyl(0.042, 0.055, 0.24), suit, Vector3(0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))   # slim sleeve
	_mesh(pivot, _box(0.085, 0.04, 0.1), glove, Vector3(0, 0, -0.08))
	_mesh(pivot, _box(0.088, 0.012, 0.04), plate, Vector3(0, 0.024, -0.1))                           # knuckle plate
	for i in 4:
		_mesh(pivot, _box(0.017, 0.02, 0.06), glove, Vector3(-0.03 + i * 0.02, 0.0, -0.16))
	_mesh(pivot, _box(0.02, 0.02, 0.055), glove, Vector3(0.05, 0.0, -0.09), Vector3(0, -0.6, 0))
	var glow := _glow_mat(Fighters.SPG_TEAL, 0.4, 0.0)          # a thin teal seam that lights on swings
	_mesh(pivot, _box(0.006, 0.006, 0.2), glow, Vector3(0.04, 0.03, 0.06))

	var spinner := Node3D.new()                                 # right hand: the silk spinner
	spinner.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(spinner)
	_mesh(spinner, _cyl(0.042, 0.055, 0.24), suit, Vector3(-0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))
	_mesh(spinner, _box(0.085, 0.04, 0.1), glove, Vector3(0, 0, -0.08))
	for i in 4:                                                 # fingers curled back, out of the nozzle's way
		_mesh(spinner, _box(0.017, 0.022, 0.045), glove, Vector3(-0.03 + i * 0.02, -0.015, -0.13), Vector3(-0.7, 0, 0))
	_mesh(spinner, _cyl(0.03, 0.03, 0.07, 10), plate, Vector3(0, 0.045, -0.02), Vector3(0, 0, PI / 2))   # the drum
	var nozzle := _glow_mat(Fighters.SPG_TEAL, 0.2, 0.0)
	_mesh(spinner, _cyl(0.008, 0.014, 0.05, 8), nozzle, Vector3(0, 0.045, -0.07), Vector3(PI / 2, 0, 0))
	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": glow,
		"wand_pivot": spinner, "wand_base_z": -0.3, "wand_glow": nozzle, "dagger": null, "tome": null}


## MASTER CAPTAIN GUY: slate grey armored gauntlets with white trim. The left hand holds a compact carbine
## (boxy receiver, short barrel, a stock), whose muzzle glows orange on swings; the right holds the ARC PISTOL,
## whose emitter glows. Simple original shapes only.
static func build_captain(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var armor := _mat(Fighters.CAP_ARMOR, 0.55, 0.35)
	var trim := _mat(Fighters.CAP_TRIM, 0.5)
	var gun := _mat("#2b2f35", 0.6, 0.4)

	var pivot := Node3D.new()                                   # left hand: the carbine
	pivot.position = Vector3(-0.2, -0.27, -0.32)
	root.add_child(pivot)
	_mesh(pivot, _cyl(0.058, 0.07, 0.24), armor, Vector3(0.02, -0.03, 0.09), Vector3(PI / 2, 0, 0))   # armored forearm
	_mesh(pivot, _box(0.13, 0.012, 0.16), trim, Vector3(0.02, 0.035, 0.09))                         # white stripe
	_mesh(pivot, _box(0.1, 0.05, 0.11), armor, Vector3(0, 0, -0.07))                                # gauntlet
	_mesh(pivot, _box(0.07, 0.09, 0.34), gun, Vector3(0.05, 0.06, -0.16))                           # receiver
	_mesh(pivot, _box(0.05, 0.06, 0.14), gun, Vector3(0.05, 0.04, 0.08))                            # stock
	_mesh(pivot, _cyl(0.014, 0.014, 0.16, 8), gun, Vector3(0.05, 0.08, -0.4), Vector3(PI / 2, 0, 0)) # barrel
	_mesh(pivot, _box(0.072, 0.012, 0.2), trim, Vector3(0.05, 0.11, -0.16))                         # top rail
	var glow := _glow_mat(Fighters.CAP_VISOR, 0.3, 0.0)         # the muzzle: orange on swings
	_mesh(pivot, _cyl(0.018, 0.018, 0.02, 8), glow, Vector3(0.05, 0.08, -0.49), Vector3(PI / 2, 0, 0))

	var pistol := Node3D.new()                                  # right hand: the ARC PISTOL
	pistol.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(pistol)
	_mesh(pistol, _cyl(0.058, 0.07, 0.24), armor, Vector3(-0.02, -0.03, 0.09), Vector3(PI / 2, 0, 0))
	_mesh(pistol, _box(0.13, 0.012, 0.16), trim, Vector3(-0.02, 0.035, 0.09))
	_mesh(pistol, _box(0.1, 0.05, 0.11), armor, Vector3(0, 0, -0.07))
	_mesh(pistol, _box(0.05, 0.07, 0.18), gun, Vector3(0, 0.05, -0.14))                           # pistol body
	_mesh(pistol, _box(0.054, 0.02, 0.06), trim, Vector3(0, 0.09, -0.08))
	var emitter := _glow_mat("#7fd4ff", 0.2, 0.0)                # the emitter: glows on specials
	_mesh(pistol, _cyl(0.02, 0.026, 0.04, 8), emitter, Vector3(0, 0.055, -0.25), Vector3(PI / 2, 0, 0))
	return {"root": root, "pivot": pivot, "base_z": -0.32, "glow": glow,
		"wand_pivot": pistol, "wand_base_z": -0.3, "wand_glow": emitter, "dagger": null, "tome": null}


## The Bender: wrapped forearms in a slate-teal robe. The left hand is open (darts, swats, lobs);
## the right is the focus hand, with four element orbs (stone, rime, cinder, gust) hovering over the palm.
## The orb of the element being used lights up.
static func build_bender(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var robe := _mat("#2c5f66", 0.9)
	var wrap := _mat("#d9cfb8", 0.95)
	var skin := _mat("#c8916b", 0.8)

	var pivot := Node3D.new()                                   # left hand
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_mesh(pivot, _cyl(0.05, 0.065, 0.24), robe, Vector3(0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))
	_mesh(pivot, _cyl(0.045, 0.05, 0.08), wrap, Vector3(0.01, -0.01, -0.03), Vector3(PI / 2, 0, 0))   # wrist wrap
	_mesh(pivot, _box(0.09, 0.04, 0.11), skin, Vector3(0, 0, -0.1))
	for i in 4:                                                 # fingers open, palm forward
		_mesh(pivot, _box(0.018, 0.022, 0.07), skin, Vector3(-0.03 + i * 0.02, 0.0, -0.19))
	_mesh(pivot, _box(0.022, 0.022, 0.06), skin, Vector3(0.055, 0.0, -0.11), Vector3(0, -0.6, 0))
	var glow := _glow_mat("#cfe7e9", 0.4, 0.0)                  # a band of light across the palm on swings
	_mesh(pivot, _box(0.092, 0.006, 0.03), glow, Vector3(0, 0.022, -0.1))

	var focus := Node3D.new()                                   # right hand: the focus
	focus.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(focus)
	_mesh(focus, _cyl(0.05, 0.065, 0.24), robe, Vector3(-0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))
	_mesh(focus, _cyl(0.045, 0.05, 0.08), wrap, Vector3(-0.01, -0.01, -0.03), Vector3(PI / 2, 0, 0))
	_mesh(focus, _box(0.09, 0.04, 0.11), skin, Vector3(0, 0, -0.1))
	var core := _glow_mat("#fff6e0", 0.2, 0.0)                  # a small light the orbs circle
	_mesh(focus, _sphere(0.014), core, Vector3(0, 0.08, -0.12))
	var orbs := {}
	var k := 0
	for e: String in ["stone", "rime", "cinder", "gust"]:
		var om := _glow_mat(Fighters.ELEM_COLOR[e], 0.3, 0.0)
		om.emission = Color(Fighters.ELEM_COLOR[e]) * 0.25
		var a := k * TAU / 4.0 + 0.4
		_mesh(focus, _sphere(0.017), om, Vector3(cos(a) * 0.05, 0.08 + sin(a * 2.0) * 0.008, -0.12 + sin(a) * 0.05))
		orbs[e] = om
		k += 1
	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": glow,
		"wand_pivot": focus, "wand_base_z": -0.3, "wand_glow": core, "dagger": null, "tome": null, "orbs": orbs}


static func _mat(c: String, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	return m


static func _glow_mat(c: String, rough := 0.35, metal := 0.6, energy := 2.2) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_energy_multiplier = energy
	return m


static func _emissive_mat(c: String, emit: String, energy := 1.6, rough := 0.25, metal := 0.1) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	m.emission_enabled = true
	m.emission = Color(emit)
	m.emission_energy_multiplier = energy
	return m


static func _mesh(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	return c


static func _sphere(r: float, sides := 10, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = sides
	s.rings = rings
	return s


static func _torus(inner_r: float, outer_r: float, rings := 14, segs := 8) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = segs
	return t


## Heroic battle-forged Rune Warhammer: leather-wrapped oak haft, bronze pommel, iron collars,
## beveled steel head with chamfered striking faces, gold bands, and glowing molten-ember rune cores.
static func build_hammer(cam: Node3D) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.16, -0.45, -0.25)
	cam.add_child(pivot)

	var oak := _mat("#563820", 0.74, 0.0)
	var leather := _mat("#351d14", 0.88, 0.0)
	var leather_alt := _mat("#4a291c", 0.84, 0.0)
	var iron := _mat("#2f3642", 0.36, 0.88)
	var steel := _mat("#bcc8d8", 0.22, 0.92)
	var steel_bevel := _mat("#738194", 0.30, 0.88)
	var bronze := _mat("#b37c3b", 0.32, 0.88)
	var gold := _mat("#e2b344", 0.24, 0.92)
	var glow := _glow_mat("#ef7e28", 0.20, 0.35, 2.5)
	var ember_pip := _emissive_mat("#ff9c38", "#d95010", 1.15, 0.2, 0.2)

	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)

	# --- bronze pommel cap & lower bolster ---
	_mesh(pivot, _cyl(0.047, 0.030, 0.068, 8), bronze, Vector3(0, 0, 0.03), rot_z)
	_mesh(pivot, _sphere(0.031, 8, 5), bronze, Vector3(0, 0, 0.068))
	_mesh(pivot, _cyl(0.049, 0.049, 0.022, 8), gold, Vector3(0, 0, -0.008), rot_z)
	_mesh(pivot, _cyl(0.046, 0.048, 0.036, 10), iron, Vector3(0, 0, -0.034), rot_z)

	# --- tapered oak haft ---
	_mesh(pivot, _cyl(0.033, 0.040, 1.12, 10), oak, Vector3(0, 0, -0.57), rot_z)

	# --- leather-wrapped grip strips ---
	for i in 7:
		var gz := -0.08 - i * 0.052
		var mat_l := leather if i % 2 == 0 else leather_alt
		var rad := 0.044 if i % 2 == 0 else 0.0415
		_mesh(pivot, _cyl(rad, rad, 0.045, 10), mat_l, Vector3(0, 0, gz), Vector3(-PI / 2.0, 0.0, 0.14 if i % 2 == 0 else -0.14))

	# --- iron grip collars with gold accents ---
	_mesh(pivot, _cyl(0.049, 0.049, 0.044, 8), iron, Vector3(0, 0, -0.445), rot_z)
	_mesh(pivot, _cyl(0.052, 0.052, 0.013, 8), gold, Vector3(0, 0, -0.445), rot_z)
	_mesh(pivot, _cyl(0.043, 0.043, 0.036, 8), iron, Vector3(0, 0, -0.68), rot_z)
	_mesh(pivot, _cyl(0.045, 0.045, 0.010, 8), gold, Vector3(0, 0, -0.68), rot_z)

	# --- flared upper socket collar meeting the warhammer head ---
	_mesh(pivot, _cyl(0.058, 0.042, 0.13, 8), iron, Vector3(0, 0, -0.885), rot_z)
	_mesh(pivot, _cyl(0.062, 0.058, 0.022, 8), gold, Vector3(0, 0, -0.94), rot_z)

	# --- beveled steel warhammer head ---
	var head := Node3D.new()
	head.position = Vector3(0, 0, -1.045)
	pivot.add_child(head)

	# Recessed dark forged-iron housing & chamfered steel profile
	_mesh(head, _box(0.28, 0.19, 0.21), iron, Vector3.ZERO)
	_mesh(head, _box(0.35, 0.148, 0.218), steel_bevel, Vector3.ZERO)
	_mesh(head, _box(0.35, 0.218, 0.148), steel_bevel, Vector3.ZERO)
	_mesh(head, _box(0.335, 0.186, 0.186), steel, Vector3.ZERO)

	# Chamfered steel striking faces (left & right ends)
	for sx: float in [-1.0, 1.0]:
		_mesh(head, _box(0.034, 0.228, 0.228), steel, Vector3(sx * 0.192, 0, 0))
		_mesh(head, _box(0.024, 0.172, 0.172), steel_bevel, Vector3(sx * 0.214, 0, 0))
		_mesh(head, _box(0.014, 0.135, 0.135), steel, Vector3(sx * 0.224, 0, 0))
		# Corner iron bolts on each striking rim
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_mesh(head, _box(0.018, 0.024, 0.024), iron, Vector3(sx * 0.205, sy * 0.088, sz * 0.088))
		# Glowing molten-ember rune core diamond on each striking face
		_mesh(head, _box(0.012, 0.082, 0.082), glow, Vector3(sx * 0.230, 0, 0), Vector3(PI / 4.0, 0, 0))
		_mesh(head, _box(0.014, 0.036, 0.036), ember_pip, Vector3(sx * 0.232, 0, 0), Vector3(PI / 4.0, 0, 0))

	# Gold ornamental bands & spine trim
	for sx: float in [-1.0, 1.0]:
		_mesh(head, _box(0.026, 0.226, 0.226), gold, Vector3(sx * 0.118, 0, 0))
	_mesh(head, _box(0.24, 0.226, 0.034), gold, Vector3.ZERO)
	_mesh(head, _box(0.24, 0.034, 0.226), gold, Vector3.ZERO)

	# Glowing molten-ember rune cores on front, back, top, and bottom faces (bound to `glow`)
	_mesh(head, _box(0.19, 0.024, 0.226), glow, Vector3.ZERO)
	_mesh(head, _box(0.19, 0.226, 0.024), glow, Vector3.ZERO)
	for sz: float in [-1.0, 1.0]:
		_mesh(head, _box(0.095, 0.095, 0.016), iron, Vector3(0, 0, sz * 0.106), Vector3(0, 0, PI / 4.0))
		_mesh(head, _box(0.072, 0.072, 0.020), glow, Vector3(0, 0, sz * 0.109), Vector3(0, 0, PI / 4.0))
		_mesh(head, _box(0.034, 0.034, 0.022), ember_pip, Vector3(0, 0, sz * 0.111), Vector3(0, 0, PI / 4.0))
	for sy: float in [-1.0, 1.0]:
		_mesh(head, _box(0.095, 0.016, 0.095), iron, Vector3(0, sy * 0.106, 0), Vector3(0, PI / 4.0, 0))
		_mesh(head, _box(0.072, 0.020, 0.072), glow, Vector3(0, sy * 0.109, 0), Vector3(0, PI / 4.0, 0))
		_mesh(head, _box(0.034, 0.022, 0.034), ember_pip, Vector3(0, sy * 0.111, 0), Vector3(0, PI / 4.0, 0))

	# Top finial crown spike emerging past the head
	_mesh(head, _cyl(0.044, 0.062, 0.036, 8), gold, Vector3(0, 0, -0.122), rot_z)
	_mesh(head, _cyl(0.004, 0.042, 0.095, 4), steel, Vector3(0, 0, -0.175), Vector3(-PI / 2.0, 0.0, PI / 4.0))

	return {"root": pivot, "pivot": pivot, "base_z": -0.25, "glow": glow,
		"wand_pivot": null, "wand_base_z": 0.0, "wand_glow": null, "dagger": null, "tome": null}


## Shared sculpted Wizard hand + cuffed royal-indigo arcane sleeve with gold embroidery band.
## `side`: -1.0 for left hand, +1.0 for right hand.
static func _build_wizard_hand(parent: Node3D, side: float, robe: Material, robe_dark: Material, gold: Material, skin: Material, skin_shade: Material) -> void:
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	# Tapered arcane forearm sleeve + flared bell cuff + shadowed cuff interior
	_mesh(parent, _cyl(0.052, 0.074, 0.27, 12), robe, Vector3(-side * 0.02, -0.022, 0.115), rot_z)
	_mesh(parent, _cyl(0.072, 0.054, 0.078, 12), robe, Vector3(-side * 0.008, -0.014, -0.012), rot_z)
	_mesh(parent, _cyl(0.058, 0.044, 0.068, 10), robe_dark, Vector3(-side * 0.008, -0.014, -0.018), rot_z)
	# Gold embroidery trim bands & cuff diamond accents
	_mesh(parent, _cyl(0.0745, 0.071, 0.016, 12), gold, Vector3(-side * 0.008, -0.014, -0.038), rot_z)
	_mesh(parent, _cyl(0.062, 0.060, 0.010, 12), gold, Vector3(-side * 0.012, -0.017, 0.016), rot_z)
	for k in 4:
		var ang := k * PI * 0.5 + PI * 0.25
		_mesh(parent, _box(0.013, 0.013, 0.013), gold,
			Vector3(-side * 0.008 + cos(ang) * 0.068, -0.014 + sin(ang) * 0.068, -0.016),
			Vector3(0, 0, ang))
	# Sculpted wrist, palm & knuckle ridge
	_mesh(parent, _cyl(0.032, 0.038, 0.065, 10), skin_shade, Vector3(0, -0.006, -0.045), rot_z)
	_mesh(parent, _box(0.084, 0.044, 0.092), skin, Vector3(0, -0.002, -0.084))
	_mesh(parent, _cyl(0.021, 0.021, 0.084, 8), skin_shade, Vector3(0, 0.006, -0.122), Vector3(0, 0, PI / 2.0))
	# 4 articulated curled fingers (varied natural lengths)
	var lengths := [0.046, 0.050, 0.046, 0.038]
	for i in 4:
		var fx := (-0.030 + i * 0.020) * (-side)
		var fl: float = lengths[i]
		_mesh(parent, _box(0.017, 0.022, fl * 0.65), skin, Vector3(fx, 0.022, -0.130), Vector3(0.55, 0, 0))
		_mesh(parent, _box(0.015, 0.019, fl * 0.55), skin_shade, Vector3(fx, 0.026, -0.148), Vector3(1.25, 0, 0))
	# Opposable sculpted thumb curling inward around the grip
	_mesh(parent, _box(0.022, 0.024, 0.048), skin, Vector3(-side * 0.046, 0.008, -0.098), Vector3(0.15, side * 0.45, 0))
	_mesh(parent, _box(0.019, 0.020, 0.036), skin_shade, Vector3(-side * 0.040, 0.022, -0.126), Vector3(0.45, side * 0.85, 0))


## The Wizard-Ranger: cuffed royal-indigo sleeves & sculpted hands holding an ornate crescent Rune Dagger
## or embossed Spell Tome in the left hand, and a gnarled crystal-tipped Wand with miniature light in the right.
static func build_wizard(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)

	var robe := _mat("#2f2268", 0.86, 0.04)
	var robe_dark := _mat("#19123d", 0.92, 0.0)
	var gold := _mat("#e2b446", 0.26, 0.90)
	var brass := _mat("#c69334", 0.32, 0.86)
	var skin := _mat("#e2b48f", 0.72, 0.0)
	var skin_shade := _mat("#ce9c76", 0.78, 0.0)
	var grip_leather := _mat("#281912", 0.86, 0.0)
	var steel := _glow_mat("#d4e2f2", 0.20, 0.92, 2.0)
	var steel_spine := _mat("#67778d", 0.32, 0.88)
	var rune_cyan := _emissive_mat("#7be4ff", "#2eb2ff", 1.8, 0.18, 0.1)

	# --- left hand: royal-indigo sleeve, sculpted hand, curved crescent Rune Dagger & embossed Spell Tome ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.25, -0.3)
	root.add_child(pivot)
	_build_wizard_hand(pivot, -1.0, robe, robe_dark, gold, skin, skin_shade)

	# Ornate Curved Crescent Rune Dagger
	var dagger := Node3D.new()
	dagger.position = Vector3(0, 0.015, -0.12)
	pivot.add_child(dagger)
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	# Wrapped grip, brass rings & jeweled pommel
	_mesh(dagger, _cyl(0.015, 0.017, 0.115, 10), grip_leather, Vector3(0, 0, 0.025), rot_z)
	for r in 3:
		_mesh(dagger, _cyl(0.0185, 0.0185, 0.009, 10), brass, Vector3(0, 0, -0.01 + r * 0.032), rot_z)
	_mesh(dagger, _cyl(0.022, 0.011, 0.032, 8), brass, Vector3(0, 0, 0.092), rot_z)
	_mesh(dagger, _sphere(0.010, 8, 5), rune_cyan, Vector3(0, 0, 0.110))
	# Winged brass crossguard
	_mesh(dagger, _box(0.036, 0.026, 0.024), brass, Vector3(0, 0, -0.042))
	_mesh(dagger, _box(0.056, 0.015, 0.016), gold, Vector3(-0.038, 0.008, -0.052), Vector3(0, 0.42, -0.24))
	_mesh(dagger, _box(0.056, 0.015, 0.016), gold, Vector3(0.038, 0.008, -0.052), Vector3(0, -0.42, 0.24))
	_mesh(dagger, _box(0.014, 0.014, 0.028), rune_cyan, Vector3(0, 0.002, -0.043), Vector3(0, 0, PI / 4.0))
	# Tapered multi-segment curved steel blade with spine bevel & glowing arcane fuller
	var seg_len := 0.054
	var p := Vector3(0, 0.002, -0.054)
	var bend := 0.04
	for i in 6:
		var t := float(i) / 5.0
		var w := lerpf(0.040, 0.011, t)
		var thick := lerpf(0.009, 0.0035, t)
		var dir := Vector3(0, sin(bend), -cos(bend))
		var up_n := Vector3(0, cos(bend), sin(bend))
		var mid := p + dir * (seg_len * 0.5)
		_mesh(dagger, _box(thick, w, seg_len + 0.004), steel, mid, Vector3(bend, 0, 0))
		_mesh(dagger, _box(thick * 1.25, w * 0.26, seg_len + 0.004), steel_spine, mid - up_n * (w * 0.36), Vector3(bend, 0, 0))
		if i < 4:
			_mesh(dagger, _box(thick * 1.38, w * 0.22, seg_len * 0.88), rune_cyan, mid + up_n * (w * 0.04), Vector3(bend, 0, 0))
		p += dir * seg_len
		bend += 0.135
	var tip_dir := Vector3(0, sin(bend), -cos(bend))
	_mesh(dagger, _cyl(0.001, 0.0065, 0.034, 6), steel, p + tip_dir * 0.015, Vector3(bend - PI / 2.0, 0, 0))

	# Embossed Leather Spell Tome
	var tome := Node3D.new()
	tome.position = Vector3(0, 0.025, -0.16)
	tome.scale = Vector3(0.78, 0.78, 0.78)
	tome.visible = false
	pivot.add_child(tome)
	var tome_leather := _mat("#6e1b28", 0.80, 0.05)
	var tome_spine := _mat("#48101a", 0.86, 0.04)
	var pages := _mat("#f3e6c6", 0.95, 0.0)
	var page_line := _mat("#cbb992", 0.95, 0.0)
	# Thick front & back burgundy covers + curved ribbed spine
	_mesh(tome, _box(0.23, 0.014, 0.29), tome_leather, Vector3(0, 0.026, 0))
	_mesh(tome, _box(0.23, 0.014, 0.29), tome_leather, Vector3(0, -0.026, 0))
	_mesh(tome, _cyl(0.033, 0.033, 0.292, 10), tome_spine, Vector3(-0.112, 0, 0), rot_z)
	for rib in 4:
		_mesh(tome, _cyl(0.036, 0.036, 0.016, 10), gold, Vector3(-0.112, 0, -0.105 + rib * 0.07), rot_z)
	# Parchment page block & page-edge striation
	_mesh(tome, _box(0.206, 0.042, 0.268), pages, Vector3(0.009, 0, 0))
	_mesh(tome, _box(0.210, 0.005, 0.264), page_line, Vector3(0.009, 0.008, 0))
	_mesh(tome, _box(0.210, 0.005, 0.264), page_line, Vector3(0.009, -0.008, 0))
	# Embossed gold border & 4 corner clasps on front & back covers
	_mesh(tome, _box(0.185, 0.005, 0.012), gold, Vector3(0.005, 0.034, -0.118))
	_mesh(tome, _box(0.185, 0.005, 0.012), gold, Vector3(0.005, 0.034, 0.118))
	_mesh(tome, _box(0.012, 0.005, 0.245), gold, Vector3(-0.082, 0.034, 0))
	_mesh(tome, _box(0.012, 0.005, 0.245), gold, Vector3(0.092, 0.034, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_mesh(tome, _box(0.044, 0.072, 0.044), gold, Vector3(sx * 0.096, 0, sz * 0.126))
	# Twin fore-edge brass clasps
	for sz: float in [-0.065, 0.065]:
		_mesh(tome, _box(0.022, 0.066, 0.026), brass, Vector3(0.116, 0, sz))
	# Floating glowing arcane sigil emblem above the front cover
	_mesh(tome, _box(0.078, 0.005, 0.078), gold, Vector3(0.006, 0.050, 0))
	_mesh(tome, _box(0.078, 0.005, 0.078), gold, Vector3(0.006, 0.050, 0), Vector3(0, PI / 4.0, 0))
	_mesh(tome, _box(0.056, 0.008, 0.056), rune_cyan, Vector3(0.006, 0.055, 0), Vector3(0, PI / 4.0, 0))
	_mesh(tome, _sphere(0.018, 6, 4), rune_cyan, Vector3(0.006, 0.064, 0))

	# --- right hand: matching cuffed sleeve, sculpted hand, gnarled oak Wand & faceted crystal orb ---
	var wand_pivot := Node3D.new()
	wand_pivot.position = Vector3(0.23, -0.26, -0.3)
	root.add_child(wand_pivot)
	_build_wizard_hand(wand_pivot, 1.0, robe, robe_dark, gold, skin, skin_shade)

	var oak_wand := _mat("#4d311e", 0.68, 0.0)
	var oak_dark := _mat("#321e11", 0.78, 0.0)
	var wand_glow := _glow_mat("#a4e6ff", 0.12, 0.12, 2.8)
	var crystal_core := _emissive_mat("#dbf7ff", "#48beff", 1.5, 0.10, 0.0)

	var wand_node := Node3D.new()
	wand_node.position = Vector3(0.0, 0.012, -0.115)
	wand_node.rotation = Vector3(0.13, 0.0, 0.0)
	wand_pivot.add_child(wand_node)

	# Brass butt-cap pommel
	_mesh(wand_node, _cyl(0.018, 0.012, 0.032, 8), gold, Vector3(0, 0, 0.062), rot_z)
	_mesh(wand_node, _sphere(0.012, 8, 5), brass, Vector3(0, 0, 0.080))
	# Tapered gnarled oak shaft (3 subtly organic angled segments + knot ridges)
	_mesh(wand_node, _cyl(0.0145, 0.0175, 0.155, 8), oak_wand, Vector3(0.0, 0.0, -0.025), Vector3(-PI / 2.0, 0.0, 0.0))
	_mesh(wand_node, _cyl(0.0115, 0.0145, 0.145, 8), oak_wand, Vector3(0.003, 0.003, -0.17), Vector3(-PI / 2.0 + 0.03, 0.0, -0.04))
	_mesh(wand_node, _cyl(0.0085, 0.0115, 0.115, 8), oak_dark, Vector3(0.001, 0.001, -0.295), Vector3(-PI / 2.0 - 0.03, 0.0, 0.03))
	# Ornate gold collar rings along the wand
	_mesh(wand_node, _cyl(0.0185, 0.0185, 0.018, 10), gold, Vector3(0, 0, -0.058), rot_z)
	_mesh(wand_node, _cyl(0.0155, 0.0155, 0.014, 10), gold, Vector3(0.002, 0.002, -0.165), rot_z)
	_mesh(wand_node, _cyl(0.017, 0.011, 0.030, 8), gold, Vector3(0, 0, -0.348), rot_z)
	# 4 curved gold cradle prongs embracing the arcane crystal orb
	for k in 4:
		var ang := k * PI * 0.5 + PI * 0.25
		var px := cos(ang) * 0.019
		var py := sin(ang) * 0.019
		_mesh(wand_node, _box(0.005, 0.005, 0.048), gold,
			Vector3(px, py, -0.376),
			Vector3(sin(ang) * 0.34, -cos(ang) * 0.34, ang))
	# Cradled faceted arcane crystal orb (bound to `wand_glow`) + luminous inner heart + gold halo
	_mesh(wand_node, _sphere(0.028, 6, 3), wand_glow, Vector3(0, 0, -0.386), Vector3(0, 0, PI / 6.0), Vector3(0.95, 0.95, 1.18))
	_mesh(wand_node, _sphere(0.014, 6, 2), crystal_core, Vector3(0, 0, -0.386), Vector3.ZERO, Vector3(0.9, 0.9, 1.15))
	_mesh(wand_node, _torus(0.033, 0.037, 12, 6), gold, Vector3(0, 0, -0.386), Vector3(0.6, 0.4, 0.2))

	# Subtle miniature OmniLight3D on the wand tip
	var tip_light := OmniLight3D.new()
	tip_light.position = Vector3(0, 0, -0.395)
	tip_light.light_color = Color("#7ed6ff")
	tip_light.light_energy = 0.65
	tip_light.omni_range = 1.15
	tip_light.omni_attenuation = 1.8
	tip_light.shadow_enabled = false
	wand_node.add_child(tip_light)

	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": steel,
		"wand_pivot": wand_pivot, "wand_base_z": -0.3, "wand_glow": wand_glow, "dagger": dagger, "tome": tome}

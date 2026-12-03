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


static func _glow_mat(c: String, rough := 0.35, metal := 0.6) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	m.emission_enabled = true
	m.emission = Color.BLACK
	return m


static func _mesh(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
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


## The original warhammer, exactly as before.
static func build_hammer(cam: Node3D) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.15, -0.45, -0.25)
	cam.add_child(pivot)
	_mesh(pivot, _cyl(0.035, 0.04, 1.1), _mat("#8a6a4a"), Vector3(0, 0, -0.55), Vector3(PI / 2, 0, 0))
	var glow := _glow_mat("#b8c2d0")
	_mesh(pivot, _box(0.34, 0.2, 0.2), glow, Vector3(0, 0, -1.05))
	return {"root": pivot, "pivot": pivot, "base_z": -0.25, "glow": glow,
		"wand_pivot": null, "wand_base_z": 0.0, "wand_glow": null, "dagger": null, "tome": null}


## The Wizard-Ranger: a robed left hand holding a curved dagger (or a tome), and a wand in the right.
static func build_wizard(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var robe := _mat("#3d2f73", 0.9)
	var skin := _mat("#e2b48f", 0.8)

	# --- left hand: sleeve, hand, and its two tools ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_mesh(pivot, _cyl(0.05, 0.065, 0.24), robe, Vector3(0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))   # sleeve
	_mesh(pivot, _box(0.09, 0.05, 0.11), skin, Vector3(0, 0, -0.08))                                # palm
	for i in 4:                                                                                      # fingers curled round the grip
		_mesh(pivot, _box(0.018, 0.03, 0.05), skin, Vector3(-0.03 + i * 0.02, 0.025, -0.13), Vector3(0.6, 0, 0))
	_mesh(pivot, _box(0.022, 0.025, 0.06), skin, Vector3(0.05, 0.01, -0.1), Vector3(0, -0.5, 0))   # thumb

	# curved dagger: a dark grip, a brass guard, and a blade built from segments that bend upward
	var dagger := Node3D.new()
	dagger.position = Vector3(0, 0.01, -0.12)
	pivot.add_child(dagger)
	_mesh(dagger, _cyl(0.016, 0.018, 0.1, 8), _mat("#2b1d14", 0.8), Vector3(0, 0, 0.02), Vector3(PI / 2, 0, 0))
	_mesh(dagger, _box(0.09, 0.018, 0.02), _mat("#c9a03a", 0.4, 0.8), Vector3(0, 0, -0.04))
	var steel := _glow_mat("#d7dde6", 0.25, 0.85)
	var seg_len := 0.07
	var p := Vector3(0, 0, -0.05)
	var bend := 0.0
	for i in 4:
		var w := 0.034 - i * 0.006
		var seg := _mesh(dagger, _box(0.008, w, seg_len), steel, Vector3.ZERO, Vector3(bend, 0, 0))
		var dir := Vector3(0, sin(bend), -cos(bend))
		seg.position = p + dir * seg_len * 0.5
		p += dir * seg_len
		bend += 0.16                    # each segment tilts up a little more: a curved blade
	_mesh(dagger, _sphere(0.006), steel, p)   # tip

	# spell tome: leather covers, gold band, pages
	var tome := Node3D.new()
	tome.position = Vector3(0, 0.02, -0.15)
	tome.scale = Vector3(0.75, 0.75, 0.75)
	tome.visible = false
	pivot.add_child(tome)
	_mesh(tome, _box(0.22, 0.06, 0.28), _mat("#6b2a1f", 0.85), Vector3.ZERO)
	_mesh(tome, _box(0.2, 0.045, 0.265), _mat("#efe3c2", 0.95), Vector3(0.012, 0, 0))
	_mesh(tome, _box(0.225, 0.065, 0.03), _mat("#c9a03a", 0.4, 0.8), Vector3(0, 0, -0.06))
	var sigil := _glow_mat("#8fd0ff", 0.4, 0.0)
	_mesh(tome, _box(0.06, 0.066, 0.06), sigil, Vector3(0, 0, 0.06))

	# --- right hand: the wand ---
	var wand_pivot := Node3D.new()
	wand_pivot.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(wand_pivot)
	_mesh(wand_pivot, _cyl(0.05, 0.065, 0.24), robe, Vector3(-0.02, -0.02, 0.08), Vector3(PI / 2, 0, 0))
	_mesh(wand_pivot, _box(0.09, 0.05, 0.11), skin, Vector3(0, 0, -0.08))
	_mesh(wand_pivot, _cyl(0.008, 0.016, 0.42, 8), _mat("#4a3322", 0.6), Vector3(0, 0.03, -0.28), Vector3(PI / 2 - 0.12, 0, 0))
	var wand_glow := _glow_mat("#a8dcff", 0.2, 0.0)
	_mesh(wand_pivot, _sphere(0.022), wand_glow, Vector3(0, 0.055, -0.49))
	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": steel,
		"wand_pivot": wand_pivot, "wand_base_z": -0.3, "wand_glow": wand_glow, "dagger": dagger, "tome": tome}


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 10
	s.rings = 6
	return s

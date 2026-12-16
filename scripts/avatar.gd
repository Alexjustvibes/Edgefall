extends Node3D
## What the OTHER player sees of you in split screen (and the kit bot's body): a full articulated body for every
## fighter (Hammer, Wizard-Ranger, The Bender, Spider-Guy, Master Captain Guy, Cube Guy),
## your weapon swinging through the same poses as your attacks, procedural locomotion, hit flash, and damage %.
## Lives on its own render layer so your own camera never draws it (you see your hands instead).

const HudScript := preload("res://scripts/hud.gd")

var player: Node                  # the player this avatar shows
var layer_bits := 1
var _fighter := ""
var _pivot: Node3D                # right-hand weapon pivot (hammer / wizard wand)
var _glow: StandardMaterial3D
var _left_glow: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _flash_mats: Array[StandardMaterial3D] = []
var _label: Label3D
var _flash := 0.0
var _flash_max := 0.18
var _flash_color := Color.WHITE

# articulated rig parts
var _body_root: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _left_pivot: Node3D           # RESTLESS GAMBLER: left-hand 3-card fist attack pivot
var _hat: Node3D
var _wiz_dagger: Node3D
var _wiz_tome: Node3D
var _orbs: Node3D                 # THE BENDER: four element orbs circling his head
var _curl: MeshInstance3D         # CUBE GUY's CUBE DROP: curled into one block (null for everyone else)
var _buff_aura: Node3D            # RESTLESS GAMBLER: live slot-machine buff halo ring
var _buff_aura_mat: StandardMaterial3D

# procedural animation state
var _anim_t := 0.0
var _stride := 0.0
var _squash := 0.0
var _was_grounded := true
var _last_dmg := 0.0
var _label_pop := 0.0


func follow(p: Node, bits: int) -> void:
	player = p
	layer_bits = bits
	_rebuild()


func _mat(c: String, rough := 0.7, metal := 0.0, flashable := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	if flashable:
		m.emission_enabled = true
		m.emission = Color.BLACK
		_flash_mats.append(m)
	return m


func _emissive(c: String, emit: String, energy := 2.0, rough := 0.25, metal := 0.1) -> StandardMaterial3D:
	var m := _mat(c, rough, metal, false)
	m.emission_enabled = true
	m.emission = Color(emit)
	m.emission_energy_multiplier = energy
	return m


func _mesh(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	mi.layers = layer_bits
	parent.add_child(mi)
	return mi


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	return c


func _sphere(r: float, sides := 10, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = sides
	s.rings = rings
	return s


func _torus(inner_r: float, outer_r: float, rings := 14, segs := 8) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = segs
	return t


func _apply_layers_recursive(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = layer_bits
	for c in n.get_children():
		_apply_layers_recursive(c)


func _rebuild() -> void:
	for c in get_children():
		c.free()
	_flash_mats.clear()
	_left_pivot = null
	_hat = null
	_wiz_dagger = null
	_wiz_tome = null
	_left_glow = null
	_orbs = null
	_curl = null
	_buff_aura = null
	_buff_aura_mat = null
	_fighter = player.fighter
	var wizard := _fighter == "wizard"

	_body_root = Node3D.new()
	add_child(_body_root)

	match _fighter:
		"wizard": _build_wizard()
		"bender": _build_bender()
		"spiderguy": _build_spiderguy()
		"captain": _build_captain()
		"cube": _build_cube()
		"gambler": _build_gambler()
		_: _build_hammer()

	_label = Label3D.new()                           # bold floating damage % badge
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 96
	_label.pixel_size = 0.0062
	_label.outline_size = 18
	_label.outline_modulate = Color(0.03, 0.04, 0.08, 0.85)
	var label_y := 3.22 if wizard else (2.95 if _fighter == "bender" else (2.82 if _fighter == "gambler" else 2.68))
	_label.position = Vector3(0, label_y, 0)
	_label.layers = layer_bits
	add_child(_label)
	_apply_layers_recursive(self)


func _build_hammer() -> void:
	var armor := _mat("#c83d39", 0.48, 0.35, true)
	var armor_dark := _mat("#2a313e", 0.42, 0.78, true)
	var steel := _mat("#adb9ca", 0.25, 0.90, true)
	var steel_bevel := _mat("#6e7c90", 0.32, 0.86, true)
	var gold := _mat("#e2b344", 0.24, 0.92, true)
	var leather := _mat("#3c2318", 0.86, 0.0, true)
	var oak := _mat("#5a3b22", 0.76, 0.0, false)
	var bronze := _mat("#b37c3b", 0.34, 0.86, false)
	var visor_void := _mat("#0d0f16", 0.45, 0.2, false)
	var visor_glow := _emissive("#ffba38", "#ff9618", 2.4, 0.15, 0.0)
	var forge_core := _emissive("#ff9830", "#ff6810", 2.1, 0.2, 0.1)
	_body_mat = armor

	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0, 0.84, 0)
	_body_root.add_child(_pelvis)

	# Armored waist, heavy leather/iron belt & gold forge buckle
	_mesh(_pelvis, _box(0.46, 0.20, 0.34), armor_dark, Vector3(0, 0.02, 0))
	_mesh(_pelvis, _box(0.54, 0.12, 0.39), leather, Vector3(0, 0.06, 0))
	_mesh(_pelvis, _box(0.16, 0.14, 0.06), gold, Vector3(0, 0.06, -0.20))
	_mesh(_pelvis, _box(0.08, 0.08, 0.07), forge_core, Vector3(0, 0.06, -0.21), Vector3(0, 0, PI / 4.0))

	# 4 angled armored tassets hanging around the hips
	_mesh(_pelvis, _box(0.22, 0.28, 0.05), armor, Vector3(-0.14, -0.14, -0.20), Vector3(-0.18, 0.14, 0.06))
	_mesh(_pelvis, _box(0.22, 0.28, 0.05), armor, Vector3(0.14, -0.14, -0.20), Vector3(-0.18, -0.14, -0.06))
	_mesh(_pelvis, _box(0.05, 0.28, 0.26), armor, Vector3(-0.28, -0.14, 0.0), Vector3(0, 0, -0.20))
	_mesh(_pelvis, _box(0.05, 0.28, 0.26), armor, Vector3(0.28, -0.14, 0.0), Vector3(0, 0, 0.20))
	_mesh(_pelvis, _box(0.22, 0.04, 0.06), gold, Vector3(-0.14, -0.26, -0.22), Vector3(-0.18, 0.14, 0.06))
	_mesh(_pelvis, _box(0.22, 0.04, 0.06), gold, Vector3(0.14, -0.26, -0.22), Vector3(-0.18, -0.14, -0.06))

	# Articulated armored legs (thigh, knee cop, greave, sabaton boot)
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.17, -0.04, 0)
	_pelvis.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.17, -0.04, 0)
	_pelvis.add_child(_leg_r)
	for leg: Node3D in [_leg_l, _leg_r]:
		_mesh(leg, _cyl(0.125, 0.11, 0.36, 8), armor_dark, Vector3(0, -0.18, 0))
		_mesh(leg, _box(0.16, 0.14, 0.16), steel, Vector3(0, -0.38, -0.03))
		_mesh(leg, _box(0.17, 0.04, 0.17), gold, Vector3(0, -0.38, -0.035))
		_mesh(leg, _cyl(0.115, 0.132, 0.34, 8), armor, Vector3(0, -0.56, 0))
		_mesh(leg, _box(0.17, 0.14, 0.29), armor_dark, Vector3(0, -0.73, -0.05))
		_mesh(leg, _box(0.16, 0.10, 0.12), steel, Vector3(0, -0.74, -0.16))

	# Armored torso / chestplate with glowing forge core & angled shoulder pauldrons
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.10, 0)
	_pelvis.add_child(_torso)
	_mesh(_torso, _box(0.62, 0.62, 0.40), armor, Vector3(0, 0.34, 0))
	_mesh(_torso, _box(0.56, 0.34, 0.45), armor, Vector3(0, 0.44, -0.02), Vector3(-0.12, 0, 0))
	_mesh(_torso, _box(0.58, 0.05, 0.46), gold, Vector3(0, 0.28, -0.02))
	_mesh(_torso, _box(0.42, 0.46, 0.14), armor_dark, Vector3(0, 0.38, 0.23))
	_mesh(_torso, _box(0.30, 0.06, 0.16), gold, Vector3(0, 0.48, 0.23))
	_mesh(_torso, _box(0.30, 0.06, 0.16), gold, Vector3(0, 0.32, 0.23))
	_mesh(_torso, _cyl(0.22, 0.28, 0.14, 8), armor_dark, Vector3(0, 0.68, 0))
	_mesh(_torso, _cyl(0.24, 0.25, 0.04, 8), gold, Vector3(0, 0.69, 0))

	# Glowing forge core emblem on the chestplate
	_mesh(_torso, _cyl(0.14, 0.16, 0.06, 6), armor_dark, Vector3(0, 0.44, -0.24), Vector3(-PI / 2.0, 0, 0))
	_mesh(_torso, _cyl(0.11, 0.12, 0.07, 6), gold, Vector3(0, 0.44, -0.245), Vector3(-PI / 2.0, 0, 0))
	_mesh(_torso, _box(0.11, 0.11, 0.06), forge_core, Vector3(0, 0.44, -0.26), Vector3(0, 0, PI / 4.0))

	# Angled shoulder pauldrons
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _box(0.30, 0.24, 0.40), armor, Vector3(sx * 0.44, 0.56, 0), Vector3(0, 0, -sx * 0.32))
		_mesh(_torso, _box(0.26, 0.08, 0.42), steel, Vector3(sx * 0.47, 0.65, 0), Vector3(0, 0, -sx * 0.32))
		_mesh(_torso, _box(0.32, 0.05, 0.42), gold, Vector3(sx * 0.42, 0.46, 0), Vector3(0, 0, -sx * 0.32))

	# Heroic crested helmet with glowing amber visor slit
	_head = Node3D.new()
	_head.position = Vector3(0, 0.76, 0)
	_torso.add_child(_head)
	_mesh(_head, _sphere(0.27, 10, 6), steel, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(0.96, 1.04, 1.06))
	_mesh(_head, _box(0.46, 0.10, 0.22), armor, Vector3(0, 0.34, -0.16), Vector3(0.14, 0, 0))
	_mesh(_head, _box(0.11, 0.22, 0.26), armor, Vector3(-0.20, 0.15, -0.09))
	_mesh(_head, _box(0.11, 0.22, 0.26), armor, Vector3(0.20, 0.15, -0.09))
	_mesh(_head, _box(0.28, 0.11, 0.18), armor_dark, Vector3(0, 0.07, -0.17))
	_mesh(_head, _box(0.38, 0.12, 0.12), visor_void, Vector3(0, 0.23, -0.22))
	_mesh(_head, _box(0.34, 0.052, 0.05), visor_glow, Vector3(0, 0.23, -0.268))
	# Swept helmet crest plume
	_mesh(_head, _box(0.08, 0.09, 0.44), gold, Vector3(0, 0.48, 0.02))
	_mesh(_head, _box(0.055, 0.20, 0.50), armor, Vector3(0, 0.58, 0.06), Vector3(-0.18, 0, 0))
	_mesh(_head, _box(0.065, 0.04, 0.50), gold, Vector3(0, 0.66, 0.08), Vector3(-0.18, 0, 0))

	# Left arm with armored forearm bracer & gauntlet
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.46, 0.52, 0)
	_torso.add_child(_arm_l)
	_mesh(_arm_l, _cyl(0.095, 0.088, 0.30, 8), armor_dark, Vector3(0, -0.15, 0))
	_mesh(_arm_l, _cyl(0.118, 0.098, 0.30, 8), armor, Vector3(0, -0.40, -0.06), Vector3(0.24, 0, 0))
	_mesh(_arm_l, _box(0.10, 0.26, 0.14), steel, Vector3(-0.08, -0.40, -0.06), Vector3(0.24, 0, 0))
	_mesh(_arm_l, _cyl(0.124, 0.124, 0.04, 8), gold, Vector3(0, -0.50, -0.08), Vector3(0.24, 0, 0))
	_mesh(_arm_l, _box(0.15, 0.15, 0.17), steel, Vector3(0, -0.58, -0.11))

	# Right arm & multi-part battle Rune Warhammer
	_pivot = Node3D.new()
	_pivot.position = Vector3(0.48, 0.52, -0.08)
	_torso.add_child(_pivot)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_mesh(_pivot, _cyl(0.095, 0.105, 0.34, 8), armor_dark, Vector3(0, 0, -0.10), rot_fwd)
	_mesh(_pivot, _box(0.15, 0.15, 0.16), steel, Vector3(0, 0, -0.24))

	_glow = _mat("#ef7e28", 0.22, 0.35, false)
	_glow.emission_enabled = true
	_glow.emission = Color.BLACK
	_glow.emission_energy_multiplier = 2.4

	# Haft, leather grip, bronze pommel & iron collars
	_mesh(_pivot, _cyl(0.046, 0.032, 0.07, 8), bronze, Vector3(0, 0, 0.05), rot_fwd)
	_mesh(_pivot, _cyl(0.038, 0.044, 1.12, 8), oak, Vector3(0, 0, -0.54), rot_fwd)
	_mesh(_pivot, _cyl(0.048, 0.048, 0.32, 8), leather, Vector3(0, 0, -0.22), rot_fwd)
	_mesh(_pivot, _cyl(0.056, 0.056, 0.05, 8), armor_dark, Vector3(0, 0, -0.40), rot_fwd)
	_mesh(_pivot, _cyl(0.062, 0.048, 0.12, 8), armor_dark, Vector3(0, 0, -0.88), rot_fwd)
	_mesh(_pivot, _cyl(0.066, 0.062, 0.025, 8), gold, Vector3(0, 0, -0.94), rot_fwd)
	# Beveled warhammer head, gold ornamental bands, finial spike & glowing rune cores
	_mesh(_pivot, _box(0.42, 0.18, 0.25), steel_bevel, Vector3(0, 0, -1.06))
	_mesh(_pivot, _box(0.42, 0.25, 0.18), steel_bevel, Vector3(0, 0, -1.06))
	_mesh(_pivot, _box(0.39, 0.22, 0.22), steel, Vector3(0, 0, -1.06))
	for sx: float in [-1.0, 1.0]:
		_mesh(_pivot, _box(0.04, 0.26, 0.26), steel, Vector3(sx * 0.22, 0, -1.06))
		_mesh(_pivot, _box(0.028, 0.26, 0.26), gold, Vector3(sx * 0.13, 0, -1.06))
		_mesh(_pivot, _box(0.016, 0.10, 0.10), _glow, Vector3(sx * 0.242, 0, -1.06), Vector3(PI / 4.0, 0, 0))
	_mesh(_pivot, _box(0.24, 0.26, 0.036), _glow, Vector3(0, 0, -1.06))
	_mesh(_pivot, _box(0.24, 0.036, 0.26), _glow, Vector3(0, 0, -1.06))
	_mesh(_pivot, _cyl(0.005, 0.046, 0.10, 4), steel, Vector3(0, 0, -1.21), Vector3(-PI / 2.0, 0, PI / 4.0))


func _build_wizard() -> void:
	var robe := _mat("#3c2a82", 0.85, 0.04, true)
	var robe_dark := _mat("#211650", 0.90, 0.02, true)
	var sash := _mat("#6e2250", 0.82, 0.05, true)
	var gold := _mat("#e4b648", 0.25, 0.90, true)
	var leather := _mat("#2d1b14", 0.86, 0.0, true)
	var oak := _mat("#4d311e", 0.68, 0.0, false)
	var face_void := _mat("#0c0918", 0.95, 0.0, false)
	var eye_glow := _emissive("#7cf6ff", "#48e2ff", 2.6, 0.1, 0.0)
	var rune_cyan := _emissive("#7be4ff", "#2eb2ff", 1.8, 0.18, 0.1)
	var steel := _mat("#d6e2f2", 0.22, 0.90, false)
	var tome_red := _mat("#6e1b28", 0.80, 0.05, false)
	var pages := _mat("#f3e6c6", 0.95, 0.0, false)
	_body_mat = robe

	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0, 0.84, 0)
	_body_root.add_child(_pelvis)

	# Layered flowing indigo/violet wizard robe skirt with gold hem & vertical stole
	_mesh(_pelvis, _cyl(0.28, 0.44, 0.80, 12), robe_dark, Vector3(0, -0.38, 0))
	_mesh(_pelvis, _cyl(0.31, 0.48, 0.72, 12), robe, Vector3(0, -0.34, 0.01))
	_mesh(_pelvis, _cyl(0.47, 0.495, 0.055, 12), gold, Vector3(0, -0.69, 0.01))
	_mesh(_pelvis, _box(0.18, 0.68, 0.06), sash, Vector3(0, -0.34, -0.34), Vector3(-0.18, 0, 0))
	_mesh(_pelvis, _box(0.20, 0.05, 0.07), gold, Vector3(0, -0.65, -0.40), Vector3(-0.18, 0, 0))

	# Articulated boots peeking beneath the robe hem for running stride
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.14, -0.06, 0)
	_pelvis.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.14, -0.06, 0)
	_pelvis.add_child(_leg_r)
	for leg: Node3D in [_leg_l, _leg_r]:
		_mesh(leg, _cyl(0.08, 0.075, 0.46, 8), robe_dark, Vector3(0, -0.42, 0))
		_mesh(leg, _box(0.14, 0.13, 0.28), leather, Vector3(0, -0.71, -0.06))
		_mesh(leg, _box(0.145, 0.04, 0.12), gold, Vector3(0, -0.66, -0.14))

	# Fitted arcane tunic, sash belt & draped arcane mantle
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.10, 0)
	_pelvis.add_child(_torso)
	_mesh(_torso, _cyl(0.27, 0.31, 0.64, 10), robe, Vector3(0, 0.34, 0))
	_mesh(_torso, _cyl(0.325, 0.325, 0.11, 10), sash, Vector3(0, 0.08, 0))
	_mesh(_torso, _box(0.14, 0.12, 0.06), gold, Vector3(0, 0.08, -0.32))
	_mesh(_torso, _box(0.07, 0.07, 0.07), rune_cyan, Vector3(0, 0.08, -0.33), Vector3(0, 0, PI / 4.0))
	_mesh(_torso, _box(0.15, 0.52, 0.05), gold, Vector3(0, 0.36, -0.28))
	_mesh(_torso, _box(0.10, 0.50, 0.06), sash, Vector3(0, 0.36, -0.285))

	# Layered arcane shoulder mantle & collar clasp
	_mesh(_torso, _cyl(0.24, 0.52, 0.32, 12), robe_dark, Vector3(0, 0.56, 0.02))
	_mesh(_torso, _cyl(0.26, 0.48, 0.18, 12), robe, Vector3(0, 0.63, 0.02))
	_mesh(_torso, _cyl(0.47, 0.49, 0.036, 12), gold, Vector3(0, 0.55, 0.02))
	_mesh(_torso, _box(0.12, 0.12, 0.06), gold, Vector3(0, 0.60, -0.29), Vector3(0, 0, PI / 4.0))
	_mesh(_torso, _sphere(0.042, 8, 5), rune_cyan, Vector3(0, 0.60, -0.32))

	# Articulated hood/head with glowing cyan eyes in shadow & iconic tilted pointed wizard hat
	_head = Node3D.new()
	_head.position = Vector3(0, 0.72, 0)
	_torso.add_child(_head)
	_mesh(_head, _cyl(0.28, 0.34, 0.24, 10), robe_dark, Vector3(0, 0.14, 0.02))
	_mesh(_head, _sphere(0.29, 10, 6), robe, Vector3(0, 0.26, 0.02))
	_mesh(_head, _sphere(0.23, 10, 6), face_void, Vector3(0, 0.25, -0.09))
	# Glowing cyan eyes in shadow
	_mesh(_head, _box(0.075, 0.036, 0.04), eye_glow, Vector3(-0.095, 0.26, -0.295), Vector3(0, 0, 0.16))
	_mesh(_head, _box(0.075, 0.036, 0.04), eye_glow, Vector3(0.095, 0.26, -0.295), Vector3(0, 0, -0.16))

	# Iconic tilted pointed wizard hat with wide curved brim & gold buckle band
	_hat = Node3D.new()
	_hat.position = Vector3(0, 0.44, 0.02)
	_hat.rotation = Vector3(0.08, 0, -0.10)
	_head.add_child(_hat)
	_mesh(_hat, _cyl(0.56, 0.60, 0.045, 14), robe, Vector3(0, 0, 0))
	_mesh(_hat, _torus(0.56, 0.60, 16, 6), gold, Vector3(0, 0.005, 0))
	_mesh(_hat, _cyl(0.27, 0.30, 0.085, 12), gold, Vector3(0, 0.06, 0))
	_mesh(_hat, _box(0.14, 0.11, 0.05), gold, Vector3(0, 0.065, -0.29))
	_mesh(_hat, _box(0.07, 0.06, 0.06), robe_dark, Vector3(0, 0.065, -0.30))
	_mesh(_hat, _cyl(0.16, 0.27, 0.36, 12), robe, Vector3(0, 0.26, 0))
	_mesh(_hat, _cyl(0.065, 0.16, 0.32, 10), robe, Vector3(0.04, 0.56, 0.06), Vector3(0.24, 0, -0.20))
	_mesh(_hat, _cyl(0.0, 0.065, 0.24, 8), robe, Vector3(0.11, 0.78, 0.17), Vector3(0.54, 0, -0.36))
	_mesh(_hat, _sphere(0.036, 8, 5), gold, Vector3(0.16, 0.87, 0.25))

	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	var skin := _mat("#e2b48f", 0.75, 0.0, false)

	# Left arm: cuffed indigo sleeve, curved Rune Dagger & embossed Spell Tome
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.44, 0.50, -0.05)
	_torso.add_child(_arm_l)
	_mesh(_arm_l, _cyl(0.11, 0.085, 0.34, 10), robe, Vector3(0, 0, -0.14), rot_fwd)
	_mesh(_arm_l, _cyl(0.116, 0.112, 0.032, 10), gold, Vector3(0, 0, -0.29), rot_fwd)
	_mesh(_arm_l, _sphere(0.065, 8, 5), skin, Vector3(0, 0, -0.34))

	_left_glow = _mat("#d6e4f4", 0.22, 0.90, false)
	_left_glow.emission_enabled = true
	_left_glow.emission = Color.BLACK
	_left_glow.emission_energy_multiplier = 2.0

	_wiz_dagger = Node3D.new()
	_wiz_dagger.position = Vector3(0, 0.02, -0.38)
	_arm_l.add_child(_wiz_dagger)
	_mesh(_wiz_dagger, _cyl(0.022, 0.024, 0.14, 8), leather, Vector3(0, 0, 0.02), rot_fwd)
	_mesh(_wiz_dagger, _box(0.15, 0.026, 0.026), gold, Vector3(0, 0, -0.06))
	var dp := Vector3(0, 0, -0.08)
	var bend := 0.06
	for i in 4:
		var seg_l := 0.105
		var d_dir := Vector3(0, sin(bend), -cos(bend))
		var mid := dp + d_dir * (seg_l * 0.5)
		_mesh(_wiz_dagger, _box(0.015, 0.058 - i * 0.011, seg_l), _left_glow, mid, Vector3(bend, 0, 0))
		if i < 3:
			_mesh(_wiz_dagger, _box(0.020, 0.018, seg_l * 0.85), rune_cyan, mid, Vector3(bend, 0, 0))
		dp += d_dir * seg_l
		bend += 0.18
	_mesh(_wiz_dagger, _sphere(0.010, 6, 4), steel, dp)

	_wiz_tome = Node3D.new()
	_wiz_tome.position = Vector3(0, 0.04, -0.44)
	_wiz_tome.visible = false
	_arm_l.add_child(_wiz_tome)
	_mesh(_wiz_tome, _box(0.28, 0.08, 0.34), tome_red, Vector3.ZERO)
	_mesh(_wiz_tome, _box(0.25, 0.058, 0.31), pages, Vector3(0.015, 0, 0))
	_mesh(_wiz_tome, _box(0.29, 0.088, 0.045), gold, Vector3(0, 0, -0.08))
	_mesh(_wiz_tome, _box(0.09, 0.02, 0.09), rune_cyan, Vector3(0, 0.055, 0.04), Vector3(0, PI / 4.0, 0))

	# Right arm: cuffed indigo sleeve & crystal-tipped Wand
	_pivot = Node3D.new()
	_pivot.position = Vector3(0.45, 0.50, -0.05)
	_torso.add_child(_pivot)
	_mesh(_pivot, _cyl(0.11, 0.085, 0.34, 10), robe, Vector3(0, 0, -0.14), rot_fwd)
	_mesh(_pivot, _cyl(0.116, 0.112, 0.032, 10), gold, Vector3(0, 0, -0.29), rot_fwd)
	_mesh(_pivot, _sphere(0.065, 8, 5), skin, Vector3(0, 0, -0.34))

	_glow = _mat("#a4e6ff", 0.14, 0.10, false)
	_glow.emission_enabled = true
	_glow.emission = Color.BLACK
	_glow.emission_energy_multiplier = 2.8

	_mesh(_pivot, _cyl(0.014, 0.028, 0.62, 8), oak, Vector3(0, 0.03, -0.58), Vector3(-PI / 2.0 + 0.12, 0, 0))
	_mesh(_pivot, _cyl(0.026, 0.026, 0.025, 8), gold, Vector3(0, 0.015, -0.45), Vector3(-PI / 2.0 + 0.12, 0, 0))
	_mesh(_pivot, _cyl(0.026, 0.018, 0.04, 8), gold, Vector3(0, 0.062, -0.84), Vector3(-PI / 2.0 + 0.12, 0, 0))
	_mesh(_pivot, _sphere(0.062, 6, 3), _glow, Vector3(0, 0.074, -0.92), Vector3.ZERO, Vector3(0.95, 0.95, 1.18))
	_mesh(_pivot, _sphere(0.032, 6, 2), rune_cyan, Vector3(0, 0.074, -0.92))


## The shared joint tree every newer fighter hangs its meshes on (same layout the Hammer and Wizard use,
## so the locomotion, squash and swing code in _process animates all six the same way).
func _skeleton(hip_x: float, arm_x: float, arm_y := 0.5) -> void:
	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0, 0.84, 0)
	_body_root.add_child(_pelvis)
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-hip_x, -0.05, 0)
	_pelvis.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(hip_x, -0.05, 0)
	_pelvis.add_child(_leg_r)
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.10, 0)
	_pelvis.add_child(_torso)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.74, 0)
	_torso.add_child(_head)
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-arm_x, arm_y, 0)
	_torso.add_child(_arm_l)
	_pivot = Node3D.new()
	_pivot.position = Vector3(arm_x, arm_y, -0.06)
	_torso.add_child(_pivot)


func _weapon_glow(c: String, energy := 2.4) -> StandardMaterial3D:
	var g := _mat(c, 0.3, 0.1, false)
	g.emission_enabled = true
	g.emission = Color.BLACK
	g.emission_energy_multiplier = energy
	return g


## THE BENDER: a slate-teal monk's robe with a pale sash and wrapped forearms, a headband, and the four
## element orbs (stone, rime, cinder, gust) circling above his head. His right palm holds a glowing focus orb.
func _build_bender() -> void:
	var robe := _mat("#2c5f66", 0.85, 0.04, true)
	var robe_dark := _mat("#1a3c42", 0.9, 0.02, true)
	var sash := _mat("#d9cfb8", 0.92, 0.0, true)
	var wrap := _mat("#b9ad93", 0.95, 0.0, true)
	var skin := _mat("#c99a74", 0.75, 0.0, true)
	var sandal := _mat("#5a3b22", 0.85, 0.0, false)
	var eye := _mat("#1b1b22", 0.6, 0.0, false)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_body_mat = robe
	_skeleton(0.14, 0.40)

	# Robe skirt with a darker front panel and a pale hem
	_mesh(_pelvis, _cyl(0.27, 0.40, 0.74, 12), robe, Vector3(0, -0.33, 0))
	_mesh(_pelvis, _cyl(0.405, 0.42, 0.05, 12), sash, Vector3(0, -0.68, 0))
	_mesh(_pelvis, _box(0.20, 0.60, 0.05), robe_dark, Vector3(0, -0.36, -0.33), Vector3(-0.16, 0, 0))

	# Wrapped shins and sandals under the hem
	for leg: Node3D in [_leg_l, _leg_r]:
		_mesh(leg, _cyl(0.075, 0.07, 0.46, 8), robe_dark, Vector3(0, -0.42, 0))
		_mesh(leg, _cyl(0.08, 0.08, 0.18, 8), wrap, Vector3(0, -0.58, 0))
		_mesh(leg, _box(0.13, 0.06, 0.26), sandal, Vector3(0, -0.76, -0.05))

	# Tunic, wide sash belt with a hanging tail, a wrap across the chest, and a shoulder mantle
	_mesh(_torso, _cyl(0.26, 0.30, 0.62, 10), robe, Vector3(0, 0.33, 0))
	_mesh(_torso, _cyl(0.31, 0.31, 0.13, 10), sash, Vector3(0, 0.08, 0))
	_mesh(_torso, _box(0.10, 0.24, 0.05), sash, Vector3(0.13, -0.06, -0.31), Vector3(0, 0, 0.25))
	_mesh(_torso, _box(0.09, 0.72, 0.05), wrap, Vector3(0, 0.38, -0.27), Vector3(0, 0, 0.55))
	_mesh(_torso, _cyl(0.22, 0.42, 0.22, 12), robe_dark, Vector3(0, 0.60, 0))

	# Head: shaved, a pale headband, a small topknot
	_mesh(_head, _sphere(0.24, 10, 6), skin, Vector3(0, 0.24, 0))
	_mesh(_head, _torus(0.225, 0.265, 14, 6), sash, Vector3(0, 0.30, 0))
	_mesh(_head, _sphere(0.08, 8, 5), robe_dark, Vector3(0, 0.50, 0.06))
	for sx: float in [-1.0, 1.0]:
		_mesh(_head, _box(0.06, 0.03, 0.02), eye, Vector3(sx * 0.08, 0.24, -0.228))

	# The four element orbs, circling above his head (spun in _process)
	_orbs = Node3D.new()
	_orbs.position = Vector3(0, 0.66, 0)
	_head.add_child(_orbs)
	var k := 0
	for e: String in ["stone", "rime", "cinder", "gust"]:
		var c: String = Fighters.ELEM_COLOR[e]
		var a := k * TAU / 4.0
		_mesh(_orbs, _sphere(0.075, 8, 5), _emissive(c, c, 1.4, 0.35, 0.0), Vector3(cos(a) * 0.42, 0, sin(a) * 0.42))
		k += 1

	# Left arm: sleeve, wrapped forearm, open hand
	_mesh(_arm_l, _cyl(0.09, 0.08, 0.30, 8), robe, Vector3(0, -0.15, 0))
	_mesh(_arm_l, _cyl(0.08, 0.072, 0.26, 8), wrap, Vector3(0, -0.40, -0.04), Vector3(0.2, 0, 0))
	_mesh(_arm_l, _sphere(0.065, 8, 5), skin, Vector3(0, -0.56, -0.08))

	# Right arm: sleeve, wrapped forearm, open palm with the focus orb that lights up on casts
	_mesh(_pivot, _cyl(0.09, 0.08, 0.30, 8), robe, Vector3(0, 0, -0.12), rot_fwd)
	_mesh(_pivot, _cyl(0.08, 0.072, 0.14, 8), wrap, Vector3(0, 0, -0.30), rot_fwd)
	_mesh(_pivot, _sphere(0.068, 8, 5), skin, Vector3(0, 0, -0.39))
	_glow = _weapon_glow("#ffcf9a", 2.6)
	_mesh(_pivot, _sphere(0.10, 10, 6), _glow, Vector3(0, 0.06, -0.52))


## SPIDER-GUY: a slim charcoal suit with teal stripes, a web pattern on the back, and wide teal goggles.
## The right wrist carries the silk spinner; its nozzle glows on swings.
func _build_spiderguy() -> void:
	var suit := _mat(Fighters.SPG_SUIT, 0.6, 0.1, true)
	var suit_dark := _mat("#16191e", 0.65, 0.1, true)
	var teal := _mat(Fighters.SPG_TEAL, 0.4, 0.2, true)
	var lens := _emissive(Fighters.SPG_TEAL, Fighters.SPG_TEAL, 1.8, 0.15, 0.2)
	var web := _mat("#3d434d", 0.5, 0.2, false)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_body_mat = suit
	_skeleton(0.12, 0.34)

	# Hips and a teal utility belt
	_mesh(_pelvis, _box(0.34, 0.18, 0.24), suit, Vector3(0, 0.0, 0))
	_mesh(_pelvis, _box(0.36, 0.05, 0.26), teal, Vector3(0, 0.06, 0))
	_mesh(_pelvis, _box(0.08, 0.06, 0.04), lens, Vector3(0, 0.06, -0.14))

	# Slim legs: thigh, teal knee, shin, a teal stripe down the outside, soft boots
	for leg: Node3D in [_leg_l, _leg_r]:
		var side := signf(leg.position.x)
		_mesh(leg, _cyl(0.085, 0.075, 0.38, 8), suit, Vector3(0, -0.20, 0))
		_mesh(leg, _box(0.10, 0.08, 0.10), teal, Vector3(0, -0.40, -0.04))
		_mesh(leg, _cyl(0.072, 0.065, 0.34, 8), suit, Vector3(0, -0.57, 0))
		_mesh(leg, _box(0.02, 0.66, 0.04), teal, Vector3(side * 0.08, -0.40, 0))
		_mesh(leg, _box(0.11, 0.07, 0.24), suit_dark, Vector3(0, -0.76, -0.04))

	# Tapered chest, darker waist, a teal V across the chest and a diamond emblem
	_mesh(_torso, _box(0.44, 0.50, 0.26), suit, Vector3(0, 0.34, 0))
	_mesh(_torso, _box(0.34, 0.20, 0.22), suit_dark, Vector3(0, 0.06, 0))
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _box(0.05, 0.40, 0.03), teal, Vector3(sx * 0.10, 0.38, -0.135), Vector3(0, 0, sx * 0.42))
		_mesh(_torso, _box(0.08, 0.06, 0.30), teal, Vector3(sx * 0.26, 0.56, 0))     # shoulder stripes
	_mesh(_torso, _box(0.07, 0.07, 0.03), lens, Vector3(0, 0.30, -0.14), Vector3(0, 0, PI / 4.0))
	# Web lines across the back: a hub and spokes
	for i in 6:
		_mesh(_torso, _box(0.012, 0.44, 0.012), web, Vector3(0, 0.36, 0.135), Vector3(0, 0, i * PI / 6.0))
	_mesh(_torso, _torus(0.09, 0.105, 12, 4), web, Vector3(0, 0.36, 0.136), Vector3(PI / 2.0, 0, 0))
	_mesh(_torso, _torus(0.17, 0.185, 12, 4), web, Vector3(0, 0.36, 0.137), Vector3(PI / 2.0, 0, 0))

	# Hooded head, a teal strap and two wide glowing goggle lenses
	_mesh(_head, _sphere(0.22, 10, 6), suit, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(1.0, 1.08, 1.0))
	_mesh(_head, _torus(0.21, 0.235, 14, 5), teal, Vector3(0, 0.27, 0))
	for sx: float in [-1.0, 1.0]:
		_mesh(_head, _box(0.15, 0.11, 0.05), suit_dark, Vector3(sx * 0.09, 0.27, -0.19))
		_mesh(_head, _box(0.12, 0.08, 0.04), lens, Vector3(sx * 0.09, 0.27, -0.215), Vector3(0, 0, -sx * 0.18))

	# Left arm: slim sleeve, teal cuff, gloved hand
	_mesh(_arm_l, _cyl(0.065, 0.06, 0.30, 8), suit, Vector3(0, -0.15, 0))
	_mesh(_arm_l, _cyl(0.06, 0.055, 0.26, 8), suit, Vector3(0, -0.41, -0.03), Vector3(0.18, 0, 0))
	_mesh(_arm_l, _cyl(0.068, 0.068, 0.04, 8), teal, Vector3(0, -0.52, -0.05), Vector3(0.18, 0, 0))
	_mesh(_arm_l, _box(0.09, 0.09, 0.10), suit_dark, Vector3(0, -0.60, -0.07))

	# Right arm: sleeve forward, the silk spinner on the wrist, a gloved fist
	_mesh(_pivot, _cyl(0.065, 0.06, 0.30, 8), suit, Vector3(0, 0, -0.12), rot_fwd)
	_mesh(_pivot, _cyl(0.05, 0.055, 0.12, 8), teal, Vector3(0, 0.05, -0.25), rot_fwd)
	_glow = _weapon_glow(Fighters.SPG_TEAL, 2.6)
	_mesh(_pivot, _cyl(0.022, 0.032, 0.06, 8), _glow, Vector3(0, 0.05, -0.33), rot_fwd)
	_mesh(_pivot, _box(0.10, 0.10, 0.11), suit_dark, Vector3(0, 0, -0.36))


## MASTER CAPTAIN GUY: bulky slate power armor with white trim, big shoulder pads, a backpack with
## thruster vents, and a helmet with a wide orange visor. His right hand holds the burst carbine.
func _build_captain() -> void:
	var armor := _mat(Fighters.CAP_ARMOR, 0.5, 0.4, true)
	var armor_dark := _mat("#3b424b", 0.55, 0.5, true)
	var trim := _mat(Fighters.CAP_TRIM, 0.45, 0.2, true)
	var visor := _emissive(Fighters.CAP_VISOR, Fighters.CAP_VISOR, 2.2, 0.15, 0.2)
	var gun := _mat("#2b2f35", 0.6, 0.4, false)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_body_mat = armor
	_skeleton(0.19, 0.50, 0.52)

	# Armored hips, white trim belt, front plate
	_mesh(_pelvis, _box(0.52, 0.22, 0.36), armor_dark, Vector3(0, 0.0, 0))
	_mesh(_pelvis, _box(0.56, 0.06, 0.38), trim, Vector3(0, 0.06, 0))
	_mesh(_pelvis, _box(0.22, 0.18, 0.08), armor, Vector3(0, -0.08, -0.19))

	# Heavy legs: thigh, knee pad with a trim stripe, armored shin, big boot
	for leg: Node3D in [_leg_l, _leg_r]:
		_mesh(leg, _cyl(0.13, 0.12, 0.36, 8), armor_dark, Vector3(0, -0.18, 0))
		_mesh(leg, _box(0.18, 0.16, 0.18), armor, Vector3(0, -0.38, -0.03))
		_mesh(leg, _box(0.185, 0.03, 0.185), trim, Vector3(0, -0.34, -0.03))
		_mesh(leg, _cyl(0.13, 0.14, 0.32, 8), armor, Vector3(0, -0.56, 0))
		_mesh(leg, _box(0.20, 0.14, 0.32), armor_dark, Vector3(0, -0.73, -0.04))

	# Broad chest, chest plate with a trim stripe and status lights, a backpack with two thruster vents
	_mesh(_torso, _box(0.70, 0.62, 0.44), armor, Vector3(0, 0.34, 0))
	_mesh(_torso, _box(0.62, 0.40, 0.12), armor, Vector3(0, 0.42, -0.25))
	_mesh(_torso, _box(0.64, 0.06, 0.13), trim, Vector3(0, 0.24, -0.26))
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _box(0.06, 0.03, 0.02), visor, Vector3(sx * 0.18, 0.52, -0.315))
	_mesh(_torso, _box(0.50, 0.50, 0.22), armor_dark, Vector3(0, 0.40, 0.32))
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _cyl(0.07, 0.09, 0.12, 8), gun, Vector3(sx * 0.14, 0.10, 0.34))
		_mesh(_torso, _cyl(0.05, 0.05, 0.02, 8), visor, Vector3(sx * 0.14, 0.035, 0.34))
	_mesh(_torso, _cyl(0.20, 0.24, 0.12, 8), armor_dark, Vector3(0, 0.68, 0))

	# Big shoulder pads with trim edges
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _box(0.30, 0.20, 0.46), armor, Vector3(sx * 0.50, 0.64, 0), Vector3(0, 0, -sx * 0.18))
		_mesh(_torso, _box(0.31, 0.04, 0.47), trim, Vector3(sx * 0.50, 0.56, 0), Vector3(0, 0, -sx * 0.18))

	# Helmet: rounded shell, a ridge on top, a dark visor frame and the wide glowing orange visor
	_mesh(_head, _sphere(0.27, 10, 6), armor, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.06))
	_mesh(_head, _box(0.06, 0.08, 0.40), trim, Vector3(0, 0.50, 0.02))
	_mesh(_head, _box(0.50, 0.20, 0.08), armor_dark, Vector3(0, 0.25, -0.22))
	_mesh(_head, _box(0.44, 0.13, 0.06), visor, Vector3(0, 0.26, -0.26))
	_mesh(_head, _box(0.26, 0.10, 0.10), armor_dark, Vector3(0, 0.08, -0.18))

	# Left arm: armored upper arm and forearm, heavy glove
	_mesh(_arm_l, _cyl(0.11, 0.10, 0.30, 8), armor_dark, Vector3(0, -0.15, 0))
	_mesh(_arm_l, _cyl(0.125, 0.11, 0.30, 8), armor, Vector3(0, -0.42, -0.05), Vector3(0.2, 0, 0))
	_mesh(_arm_l, _cyl(0.128, 0.128, 0.035, 8), trim, Vector3(0, -0.32, -0.03), Vector3(0.2, 0, 0))
	_mesh(_arm_l, _box(0.15, 0.15, 0.16), armor_dark, Vector3(0, -0.60, -0.09))

	# Right arm and the burst carbine: stock, receiver, magazine, sight, barrel, glowing muzzle
	_mesh(_pivot, _cyl(0.11, 0.10, 0.30, 8), armor, Vector3(0, 0, -0.12), rot_fwd)
	_mesh(_pivot, _box(0.15, 0.15, 0.16), armor_dark, Vector3(0, 0, -0.28))
	_mesh(_pivot, _box(0.08, 0.12, 0.20), gun, Vector3(0, 0.02, 0.02))
	_mesh(_pivot, _box(0.12, 0.16, 0.60), gun, Vector3(0, 0.06, -0.40))
	_mesh(_pivot, _box(0.08, 0.20, 0.10), gun, Vector3(0, -0.10, -0.34))
	_mesh(_pivot, _box(0.05, 0.06, 0.16), trim, Vector3(0, 0.17, -0.36))
	_mesh(_pivot, _cyl(0.03, 0.03, 0.26, 8), gun, Vector3(0, 0.09, -0.82), rot_fwd)
	_glow = _weapon_glow(Fighters.CAP_VISOR, 2.6)
	_mesh(_pivot, _cyl(0.038, 0.038, 0.04, 8), _glow, Vector3(0, 0.09, -0.96), rot_fwd)


## CUBE GUY: all boxes. Moss-green legs, a mustard shirt, clay boots and belt, and a square stone head with a
## pixel face. His right fist holds the CHIPPER, a stone wedge whose edge glows. CUBE DROP curls him into one block.
func _build_cube() -> void:
	var shirt := _mat(Fighters.CUBE_MUSTARD, 0.95, 0.0, true)
	var pants := _mat(Fighters.CUBE_MOSS, 0.95, 0.0, true)
	var stone := _mat(Fighters.CUBE_STONE, 0.95, 0.0, true)
	var clay := _mat(Fighters.CUBE_CLAY, 0.95, 0.0, true)
	var eye := _mat(Fighters.CUBE_EYE, 0.9, 0.0, false)
	var mouth := _mat(Fighters.CUBE_STONE, 0.95, 0.0, false)
	mouth.albedo_color = Color(Fighters.CUBE_STONE).darkened(0.4)
	var handle := _mat("#8a6a4a", 0.9, 0.0, false)
	var wedge := _mat("#6b7480", 0.7, 0.2, false)
	_body_mat = shirt
	_skeleton(0.17, 0.47, 0.52)

	_mesh(_pelvis, _box(0.66, 0.20, 0.36), pants, Vector3(0, 0.0, 0))
	for leg: Node3D in [_leg_l, _leg_r]:
		_mesh(leg, _box(0.30, 0.66, 0.32), pants, Vector3(0, -0.38, 0))
		_mesh(leg, _box(0.32, 0.12, 0.36), clay, Vector3(0, -0.74, -0.02))

	_mesh(_torso, _box(0.72, 0.80, 0.42), shirt, Vector3(0, 0.36, 0))
	_mesh(_torso, _box(0.74, 0.08, 0.44), clay, Vector3(0, 0.0, 0))
	_mesh(_torso, _box(0.10, 0.10, 0.02), clay, Vector3(0.18, 0.52, -0.215))   # a square pocket

	# Square stone head with the pixel face (−z): two square eyes and a short mouth, a chip on top
	_mesh(_head, _box(0.56, 0.56, 0.56), stone, Vector3(0, 0.24, 0))
	for sx: float in [-1.0, 1.0]:
		_mesh(_head, _box(0.11, 0.11, 0.02), eye, Vector3(sx * 0.13, 0.29, -0.285))
	_mesh(_head, _box(0.22, 0.055, 0.02), mouth, Vector3(0, 0.11, -0.285))
	_mesh(_head, _box(0.16, 0.06, 0.16), mouth, Vector3(0.14, 0.54, 0.1), Vector3(0, 0.4, 0))

	# Left arm: a square sleeve and a block fist
	_mesh(_arm_l, _box(0.22, 0.62, 0.24), shirt, Vector3(0, -0.30, 0))
	_mesh(_arm_l, _box(0.20, 0.18, 0.22), stone, Vector3(0, -0.66, -0.02))

	# Right arm forward with the CHIPPER: handle, stone wedge, glowing edge
	_mesh(_pivot, _box(0.22, 0.22, 0.48), shirt, Vector3(0, 0, -0.18))
	_mesh(_pivot, _box(0.20, 0.20, 0.18), stone, Vector3(0, 0, -0.48))
	_mesh(_pivot, _box(0.07, 0.07, 0.60), handle, Vector3(0, 0, -0.78))
	_mesh(_pivot, _box(0.12, 0.30, 0.20), wedge, Vector3(0, 0.08, -1.08))
	_glow = _weapon_glow("#ffd27a", 2.4)
	_mesh(_pivot, _box(0.125, 0.05, 0.21), _glow, Vector3(0, 0.25, -1.08))

	# CUBE DROP: the curled-up block, shown instead of the body while he slams
	_curl = MeshInstance3D.new()
	_curl.mesh = _box(1.1, 1.1, 1.1)
	_curl.material_override = shirt
	_curl.position = Vector3(0, 0.9, 0)
	_curl.visible = false
	add_child(_curl)


## RESTLESS GAMBLER: noir tailored tuxedo with crimson satin shawl lapels, gilded crimson waistcoat,
## flared tuxedo coat tails, tilted noir fedora with glowing gold ribbon & tucked Ace card, glowing golden
## eyes in shadow, left fist with 3 fanned playing cards, right hand pinching a ruby 6-sided casino die,
## and a live spinning Slot Machine Buff Aura ring.
func _build_gambler() -> void:
	var tux := _mat("#181922", 0.72, 0.08, true)
	var tux_dark := _mat("#101118", 0.84, 0.04, true)
	var crimson := _mat("#e63950", 0.36, 0.14, true)
	var crimson_deep := _mat("#9e182e", 0.46, 0.12, true)
	var shirt := _mat("#f5f0e1", 0.78, 0.0, true)
	var gold := _mat("#f2c14e", 0.22, 0.92, true)
	var gold_band := _emissive("#f2c14e", "#e5a620", 1.15, 0.22, 0.65)
	var shoe := _mat("#121218", 0.20, 0.36, true)
	var skin := _mat("#dfb28e", 0.72, 0.0, true)
	var skin_shade := _mat("#c69570", 0.78, 0.0, true)
	var face_void := _mat("#0d0c14", 0.94, 0.0, false)
	var eye_gold := _emissive("#ffe278", "#f2b830", 2.6, 0.12, 0.0)
	var card_ivory := _mat("#f7f2e4", 0.46, 0.04, false)
	var card_ink := _mat("#14141c", 0.54, 0.06, false)
	var card_red := _mat("#e63950", 0.36, 0.08, false)
	var ruby_die := _mat("#c91d36", 0.14, 0.20, false)
	var pip_ivory := _emissive("#fff8e8", "#ffe4b5", 0.55, 0.30, 0.05)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_body_mat = tux
	_skeleton(0.14, 0.42, 0.50)
	_arm_l.position = Vector3(-0.42, 0.50, -0.06)
	_left_pivot = _arm_l

	# Tailored waist, crimson satin cummerbund, gold buckle & flared tuxedo coat tails
	_mesh(_pelvis, _box(0.40, 0.18, 0.28), tux, Vector3(0.0, 0.01, 0.0))
	_mesh(_pelvis, _box(0.42, 0.08, 0.30), crimson, Vector3(0.0, 0.07, 0.0))
	_mesh(_pelvis, _box(0.11, 0.08, 0.05), gold, Vector3(0.0, 0.07, -0.155))
	for sx: float in [-1.0, 1.0]:
		# Flared noir tuxedo coat tails behind (+Z) with crimson satin inner lining & gold hem
		_mesh(_pelvis, _box(0.19, 0.58, 0.042), tux,
			Vector3(sx * 0.12, -0.25, 0.19), Vector3(0.24, sx * 0.10, sx * 0.08))
		_mesh(_pelvis, _box(0.16, 0.52, 0.022), crimson_deep,
			Vector3(sx * 0.12, -0.24, 0.168), Vector3(0.24, sx * 0.10, sx * 0.08))
		_mesh(_pelvis, _box(0.195, 0.032, 0.046), gold,
			Vector3(sx * 0.14, -0.52, 0.255), Vector3(0.24, sx * 0.10, sx * 0.08))

	# Articulated tailored black trousers with crimson satin side-stripes & polished dress shoes
	for leg: Node3D in [_leg_l, _leg_r]:
		var side := signf(leg.position.x)
		_mesh(leg, _cyl(0.105, 0.088, 0.40, 8), tux, Vector3(0.0, -0.20, 0.0))
		_mesh(leg, _cyl(0.088, 0.078, 0.34, 8), tux, Vector3(0.0, -0.55, 0.0))
		_mesh(leg, _box(0.018, 0.66, 0.026), crimson, Vector3(side * 0.092, -0.37, 0.0))
		_mesh(leg, _box(0.14, 0.10, 0.28), shoe, Vector3(0.0, -0.74, -0.05))
		_mesh(leg, _box(0.145, 0.026, 0.10), gold, Vector3(0.0, -0.70, -0.13))

	# Tailored noir tuxedo jacket, crimson satin shawl lapels, gilded waistcoat, white shirt collar & crimson necktie
	_mesh(_torso, _box(0.54, 0.60, 0.32), tux, Vector3(0.0, 0.34, 0.0))
	_mesh(_torso, _box(0.44, 0.16, 0.28), tux_dark, Vector3(0.0, 0.06, 0.0))
	# Gilded crimson waistcoat V-front + 4 gold buttons + pocket-watch chain
	_mesh(_torso, _box(0.25, 0.44, 0.05), crimson_deep, Vector3(0.0, 0.29, -0.155))
	_mesh(_torso, _box(0.21, 0.38, 0.055), crimson, Vector3(0.0, 0.28, -0.158))
	for i in 4:
		_mesh(_torso, _sphere(0.018, 6, 4), gold, Vector3(0.0, 0.15 + float(i) * 0.08, -0.192))
	_mesh(_torso, _box(0.14, 0.018, 0.022), gold, Vector3(0.08, 0.17, -0.186), Vector3(0.0, 0.0, 0.35))
	# Crisp white dress shirt plastron, upturned collar & crimson satin necktie with gold clip
	_mesh(_torso, _box(0.16, 0.25, 0.058), shirt, Vector3(0.0, 0.51, -0.152))
	_mesh(_torso, _cyl(0.135, 0.15, 0.10, 8), shirt, Vector3(0.0, 0.66, 0.0))
	_mesh(_torso, _box(0.065, 0.065, 0.055), crimson, Vector3(0.0, 0.59, -0.176))
	_mesh(_torso, _box(0.048, 0.26, 0.032), crimson, Vector3(0.0, 0.44, -0.184))
	_mesh(_torso, _box(0.056, 0.016, 0.038), gold, Vector3(0.0, 0.46, -0.188))
	# Sweeping crimson satin shawl lapels with fine gold outer piping & crisp breast pocket square
	for sx: float in [-1.0, 1.0]:
		_mesh(_torso, _box(0.09, 0.44, 0.05), crimson,
			Vector3(sx * 0.135, 0.43, -0.162), Vector3(0.0, 0.0, sx * 0.24))
		_mesh(_torso, _box(0.018, 0.44, 0.054), gold,
			Vector3(sx * 0.182, 0.42, -0.162), Vector3(0.0, 0.0, sx * 0.24))
		# Tailored structured tuxedo shoulders with crimson/gold shoulder accent
		_mesh(_torso, _box(0.16, 0.12, 0.34), tux, Vector3(sx * 0.32, 0.58, 0.0), Vector3(0.0, 0.0, -sx * 0.14))
		_mesh(_torso, _box(0.165, 0.024, 0.345), gold, Vector3(sx * 0.32, 0.635, 0.0), Vector3(0.0, 0.0, -sx * 0.14))
	_mesh(_torso, _box(0.068, 0.042, 0.024), shirt, Vector3(0.17, 0.45, -0.172), Vector3(0.0, 0.0, -0.18))
	_mesh(_torso, _box(0.070, 0.014, 0.026), crimson, Vector3(0.17, 0.435, -0.174), Vector3(0.0, 0.0, -0.18))

	# Shadowed noir head beneath fedora brim with glowing golden gambler eyes
	_mesh(_head, _cyl(0.095, 0.11, 0.12, 8), skin_shade, Vector3(0.0, 0.05, 0.0))
	_mesh(_head, _sphere(0.23, 10, 6), face_void, Vector3(0.0, 0.24, 0.0))
	_mesh(_head, _box(0.18, 0.075, 0.12), skin, Vector3(0.0, 0.11, -0.155))
	for sx: float in [-1.0, 1.0]:
		_mesh(_head, _box(0.074, 0.030, 0.036), eye_gold,
			Vector3(sx * 0.088, 0.24, -0.222), Vector3(0.0, 0.0, -sx * 0.14))

	# Iconic tilted wide-brimmed noir Gambler Fedora with glowing gold ribbon & tucked ivory Ace card
	_hat = Node3D.new()
	_hat.position = Vector3(0.0, 0.37, 0.0)
	_hat.rotation = Vector3(0.12, 0.0, -0.14)
	_head.add_child(_hat)
	_mesh(_hat, _cyl(0.45, 0.47, 0.034, 14), tux, Vector3(0.0, 0.0, 0.0))
	_mesh(_hat, _torus(0.445, 0.472, 16, 6), crimson, Vector3(0.0, 0.004, 0.0))
	_mesh(_hat, _cyl(0.252, 0.262, 0.068, 12), gold_band, Vector3(0.0, 0.052, 0.0))
	_mesh(_hat, _cyl(0.205, 0.250, 0.25, 12), tux, Vector3(0.0, 0.175, 0.0))
	_mesh(_hat, _box(0.08, 0.055, 0.34), tux_dark, Vector3(0.0, 0.29, 0.0))
	# Tucked ivory Ace playing card sticking jauntily out of the hatband
	var hat_card := Node3D.new()
	hat_card.position = Vector3(-0.245, 0.135, -0.09)
	hat_card.rotation = Vector3(0.10, 0.35, 0.34)
	_hat.add_child(hat_card)
	_mesh(hat_card, _box(0.105, 0.155, 0.014), card_ivory, Vector3.ZERO)
	_mesh(hat_card, _box(0.112, 0.162, 0.008), gold, Vector3.ZERO)
	_mesh(hat_card, _box(0.036, 0.036, 0.018), card_red, Vector3.ZERO, Vector3(0.0, 0.0, PI / 4.0))

	# Left arm (`_left_pivot`): tuxedo sleeve, ivory French cuff, gold cufflink & fist with 3 fanned playing cards
	_mesh(_left_pivot, _cyl(0.076, 0.092, 0.34, 10), tux, Vector3(0.0, 0.0, -0.14), rot_fwd)
	_mesh(_left_pivot, _box(0.018, 0.016, 0.30), crimson, Vector3(-0.072, 0.028, -0.14))
	_mesh(_left_pivot, _cyl(0.078, 0.078, 0.052, 10), shirt, Vector3(0.0, 0.0, -0.31), rot_fwd)
	_mesh(_left_pivot, _box(0.022, 0.026, 0.026), gold, Vector3(-0.082, 0.0, -0.32))
	_mesh(_left_pivot, _box(0.13, 0.12, 0.13), skin, Vector3(0.0, 0.0, -0.39))
	_left_glow = _weapon_glow("#f2c14e", 2.5)
	# 3 fanned ivory playing cards emerging cleanly between his fingers
	var fan_xs: Array[float] = [0.034, 0.0, -0.034]
	var fan_zs: Array[float] = [-0.36, 0.0, 0.36]
	for i in 3:
		var cnode := Node3D.new()
		cnode.position = Vector3(fan_xs[i], 0.03, -0.455)
		cnode.rotation = Vector3(-0.22, 0.0, fan_zs[i])
		_left_pivot.add_child(cnode)
		_mesh(cnode, _box(0.115, 0.175, 0.013), card_ivory, Vector3(0.0, 0.075, -0.03))
		_mesh(cnode, _box(0.125, 0.185, 0.008), _left_glow, Vector3(0.0, 0.075, -0.03))
		var smat: Material = card_ink if i == 1 else card_red
		_mesh(cnode, _box(0.038, 0.038, 0.018), smat, Vector3(0.0, 0.078, -0.03), Vector3(0.0, 0.0, PI / 4.0))

	# Right arm (`_pivot`): tuxedo sleeve, ivory French cuff, gold cufflink & V-pinch holding a ruby 6-sided casino die
	_mesh(_pivot, _cyl(0.076, 0.092, 0.34, 10), tux, Vector3(0.0, 0.0, -0.14), rot_fwd)
	_mesh(_pivot, _box(0.018, 0.016, 0.30), crimson, Vector3(0.072, 0.028, -0.14))
	_mesh(_pivot, _cyl(0.078, 0.078, 0.052, 10), shirt, Vector3(0.0, 0.0, -0.31), rot_fwd)
	_mesh(_pivot, _box(0.022, 0.026, 0.026), gold, Vector3(0.082, 0.0, -0.32))
	_mesh(_pivot, _box(0.115, 0.085, 0.11), skin, Vector3(0.0, -0.005, -0.38))
	# Two extended V-pinch fingers framing the casino die
	_mesh(_pivot, _box(0.028, 0.028, 0.115), skin, Vector3(-0.044, 0.015, -0.47), Vector3(0.14, 0.14, 0.0))
	_mesh(_pivot, _box(0.028, 0.028, 0.115), skin, Vector3(0.044, 0.015, -0.47), Vector3(0.14, -0.14, 0.0))
	_glow = _weapon_glow("#ff4d66", 2.6)
	# Glowing ruby-red 6-sided casino die with gold trim & ivory pips on all 6 faces
	var die := Node3D.new()
	die.position = Vector3(0.0, 0.032, -0.52)
	die.rotation = Vector3(0.44, 0.58, 0.28)
	_pivot.add_child(die)
	var dsz := 0.132
	var dh := dsz * 0.5
	_mesh(die, _box(dsz, dsz, dsz), ruby_die, Vector3.ZERO)
	var de_len := dsz * 0.80
	var de_t := dsz * 0.09
	var de_off := dh * 0.94
	for a: float in [-1.0, 1.0]:
		for b_sign: float in [-1.0, 1.0]:
			_mesh(die, _box(de_len, de_t, de_t), _glow, Vector3(0.0, a * de_off, b_sign * de_off))
			_mesh(die, _box(de_t, de_len, de_t), _glow, Vector3(a * de_off, 0.0, b_sign * de_off))
			_mesh(die, _box(de_t, de_t, de_len), _glow, Vector3(a * de_off, b_sign * de_off, 0.0))
			for c_sign: float in [-1.0, 1.0]:
				_mesh(die, _box(dsz * 0.17, dsz * 0.17, dsz * 0.17), gold,
					Vector3(a * de_off, b_sign * de_off, c_sign * de_off))
	var dstep := dsz * 0.26
	var dpr := dsz * 0.095
	var dph := 0.012
	var dfd := dh + 0.004
	var drx := Vector3(0.0, 0.0, PI / 2.0)
	var drz := Vector3(PI / 2.0, 0.0, 0.0)
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]:
		_mesh(die, _cyl(dpr, dpr, dph, 6), pip_ivory, Vector3(p.x * dstep, dfd, p.y * dstep))
	_mesh(die, _cyl(dpr * 1.25, dpr * 1.25, dph, 6), pip_ivory, Vector3(0.0, -dfd, 0.0))
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(0, 0), Vector2(1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(dpr, dpr, dph, 6), pip_ivory, Vector3(p.x * dstep, p.y * dstep, dfd), drz)
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(dpr, dpr, dph, 6), pip_ivory, Vector3(p.x * dstep, p.y * dstep, -dfd), drz)
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(dpr, dpr, dph, 6), pip_ivory, Vector3(dfd, p.x * dstep, p.y * dstep), drx)
	for p: Vector2 in [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)]:
		_mesh(die, _cyl(dpr, dpr, dph, 6), pip_ivory, Vector3(-dfd, p.x * dstep, p.y * dstep), drx)

	# Live Slot Machine Buff Aura: glowing torus halo around feet/torso (lit & spun when gamble_buff_t > 0)
	_buff_aura = Node3D.new()
	_buff_aura.position = Vector3(0.0, 0.12, 0.0)
	_buff_aura.visible = false
	_body_root.add_child(_buff_aura)
	_buff_aura_mat = _emissive("#f2c14e", "#f2c14e", 2.0, 0.18, 0.35)
	_mesh(_buff_aura, _torus(0.55, 0.60, 20, 8), _buff_aura_mat, Vector3.ZERO)
	_mesh(_buff_aura, _torus(0.46, 0.49, 18, 6), _buff_aura_mat, Vector3(0.0, 0.90, 0.0), Vector3(0.26, 0.0, -0.20))
	for k in 4:
		var ang := float(k) * TAU / 4.0
		_mesh(_buff_aura, _box(0.075, 0.075, 0.075), _buff_aura_mat,
			Vector3(cos(ang) * 0.57, 0.08, sin(ang) * 0.57), Vector3(PI / 4.0, ang, PI / 4.0))


func flash(special: bool) -> void:
	_flash_max = 0.35 if special else 0.18
	_flash = _flash_max
	_flash_color = Color("#ff7418") if special else Color.WHITE
	_squash = -0.24 if special else -0.14
	_label_pop = 0.38 if special else 0.24
	var energy := 2.2 if special else 1.7
	for m in _flash_mats:
		m.emission = _flash_color
		m.emission_energy_multiplier = energy


func _process(dt: float) -> void:
	if player == null:
		return
	if player.fighter != _fighter:
		_rebuild()
	var b: Body = player.b
	_anim_t += dt

	# Jump takeoff / landing squash-and-stretch triggers
	if _was_grounded and not b.grounded and b.vel.y > 2.0:
		_squash = 0.18
	elif not _was_grounded and b.grounded:
		_squash = -0.20
	_was_grounded = b.grounded
	_squash *= exp(-12.0 * dt)

	# Smooth damage badge pop on damage increase
	if b.damage > _last_dmg + 0.1:
		_label_pop = maxf(_label_pop, 0.28)
	_last_dmg = b.damage
	_label_pop *= exp(-11.0 * dt)

	position = player._prev_pos.lerp(b.pos, Engine.get_physics_interpolation_fraction())

	# Hitstun recoil wobble & overall facing
	var stunned := b.hitstun > 0.0
	var wobble := sin(_anim_t * 28.0) * 0.26 if stunned else 0.0
	var stun_pitch := 0.22 if stunned else 0.0
	rotation = Vector3(stun_pitch, player.yaw, wobble)

	if _curl:                                        # CUBE GUY: one big block while he slams; dips while burrowing
		_curl.visible = b.slam
		_body_root.visible = not b.slam
		if b.burrow_t > 0.0 and not b.burrow_air:
			position.y -= Kit.BURROW_SINK
	if _orbs:                                        # THE BENDER: the element orbs keep circling
		_orbs.rotation.y += dt * 1.6
		_orbs.position.y = 0.66 + sin(_anim_t * 2.0) * 0.03
	if _buff_aura and _buff_aura_mat:                # RESTLESS GAMBLER: live slot-machine buff aura halo
		_buff_aura.visible = b.gamble_buff_t > 0.0
		if b.gamble_buff_t > 0.0:
			var btype := b.gamble_buff
			var ac := Color("#f2c14e")
			if btype == "speed":
				ac = Color("#58f0e8")
			elif btype == "strength":
				ac = Color("#ff3b4f")
			elif btype == "jump":
				ac = Color("#3ee68a")
			elif btype == "jackpot":
				ac = Color("#ffe066")
			var pulse := 1.75 + sin(_anim_t * 10.0) * 0.50
			_buff_aura_mat.albedo_color = ac
			_buff_aura_mat.emission = ac
			_buff_aura_mat.emission_energy_multiplier = pulse * (1.35 if btype == "jackpot" else 1.0)
			_buff_aura.rotation.y += dt * (4.2 if btype == "jackpot" else 2.6)
			_buff_aura.position.y = 0.12 + sin(_anim_t * 5.0) * 0.03

	# Hit-flash smooth fade across all flashable materials
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt)
		var k := clampf(_flash / maxf(0.01, _flash_max), 0.0, 1.0)
		var c := _flash_color * (k * k) if _flash > 0.0 else Color.BLACK
		for m in _flash_mats:
			m.emission = c

	# Squash-and-stretch body root around feet
	var sy := clampf(1.0 + _squash, 0.72, 1.28)
	var sxz := 1.0 / sqrt(sy)
	_body_root.scale = Vector3(sxz, sy, sxz)

	# Locomotion: idle breathing, running stride, airborne tuck
	var hspeed := Vector2(b.vel.x, b.vel.z).length()
	var run_amt := clampf(hspeed / 9.5, 0.0, 1.15) if b.grounded else 0.0
	if b.grounded and hspeed > 0.4:
		_stride += dt * (4.2 + hspeed * 1.05)

	var breath := sin(_anim_t * 2.8) * 0.025
	var stride_s := sin(_stride)
	var stride_c := cos(_stride)

	if b.grounded:
		var bob := absf(stride_s) * 0.065 * run_amt
		_pelvis.position.y = 0.84 + breath + bob
		_leg_l.rotation.x = stride_s * 0.78 * run_amt
		_leg_r.rotation.x = -stride_s * 0.78 * run_amt
		_torso.rotation.x = -0.18 * run_amt + breath * 0.8
		_torso.rotation.y = -stride_s * 0.14 * run_amt
		_torso.rotation.z = stride_c * 0.04 * run_amt
	else:
		# Airborne tuck (ascending knee-lift vs descending brace)
		var air_t := clampf(b.vel.y / 14.0, -1.0, 1.0)
		_pelvis.position.y = 0.84 + air_t * 0.06
		_leg_l.rotation.x = lerpf(0.35, -0.55, (air_t + 1.0) * 0.5)
		_leg_r.rotation.x = lerpf(-0.20, 0.40, (air_t + 1.0) * 0.5)
		_torso.rotation.x = -0.10 + air_t * 0.12
		_torso.rotation.y = 0.0
		_torso.rotation.z = 0.0

	_head.rotation.x = -_torso.rotation.x * 0.5 + sin(_anim_t * 2.2) * 0.03
	var gambler := _fighter == "gambler"
	if _hat:
		var float_flutter := sin(_anim_t * 9.0) * 0.08 if b.floating else 0.0
		var base_hat_z := -0.14 if gambler else -0.10
		_hat.rotation.z = base_hat_z + float_flutter - _torso.rotation.z * 0.8

	# Floating damage % badge
	_label.text = "%d%%" % roundi(b.damage)
	_label.modulate = HudScript.heat_color(b.damage)
	_label.scale = Vector3.ONE * (1.0 + _label_pop)
	if _fighter == "captain":                        # the BARRIER's points next to his % while it has charge
		_label.text = "%d%%%s" % [roundi(b.damage), ("  ◈%d" % roundi(b.barrier)) if b.barrier > 0.0 else ""]

	# Weapon swing poses: hammer uses right hand; wizard uses left hand for normals & right hand wand for specials;
	# gambler uses dual hands: normal right hook & specials swing right die hand, left/up/neutral/down normals swing left 3-card fist.
	var sw: Dictionary = player.swing
	var wizard := _fighter == "wizard"
	var use_left: bool = false
	if wizard:
		use_left = sw.phase != "idle" and not Combat.is_special(sw.kind) and sw.kind != "throw"
	elif gambler:
		use_left = sw.phase != "idle" and not Combat.is_special(sw.kind) and sw.dir != "right"
	var rest := Fighters.GAM_DIE_REST if gambler else {"x": -0.5, "y": 0.0, "z": 0.0, "push": 0.0}
	var right_pose := rest
	var left_pose := Fighters.GAM_REST if gambler else {"x": -0.25, "y": 0.12, "z": 0.0, "push": 0.0}

	if sw.phase != "idle":
		var A: Dictionary = Combat.timing(player.fighter, sw.kind, sw.dir) if sw.kind != "throw" else {"windup": 0.1, "active": 0.1, "recover": 0.2}
		var pose_table: Dictionary = Combat.POSES
		if gambler:
			pose_table = Fighters.GAM_POSES if use_left else Fighters.GAM_DIE_POSES
		elif use_left:
			pose_table = Fighters.WIZ_POSES
		elif wizard:
			pose_table = Fighters.WAND_POSES
		var w: Dictionary = pose_table[sw.dir][0]
		var e: Dictionary = pose_table[sw.dir][1]
		var base_r := left_pose if use_left else rest
		var cur := base_r
		if sw.phase == "windup":
			cur = Combat.lerp_pose(base_r, w, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.windup))))
		elif sw.phase == "active":
			cur = Combat.lerp_pose(w, e, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.active))))
		elif sw.phase == "recover":
			cur = Combat.lerp_pose(e, base_r, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.recover))))
		if use_left:
			left_pose = cur
		else:
			right_pose = cur
		# Subtle torso follow-through on swings
		_torso.rotation.y += clampf(cur.y * 0.22, -0.35, 0.35)

	# Apply right hand weapon pose
	_pivot.rotation = Vector3(right_pose.x, right_pose.y, right_pose.z)
	_pivot.position.z = -0.08 - right_pose.push

	# Apply left arm pose (counter-swing while running when not actively swinging)
	if wizard:
		var tool_name := "dagger"
		if sw.phase != "idle":
			tool_name = str(Combat.move("wizard", sw.kind, sw.dir).get("tool", "dagger"))
		if _wiz_dagger and _wiz_tome:
			_wiz_dagger.visible = tool_name == "dagger"
			_wiz_tome.visible = tool_name == "tome"
		if use_left:
			_arm_l.rotation = Vector3(left_pose.x, left_pose.y, left_pose.z)
			_arm_l.position.z = -0.05 - left_pose.push
		else:
			_arm_l.rotation = Vector3(-0.22 - stride_s * 0.45 * run_amt, 0.14, 0.0)
			_arm_l.position.z = -0.05
	elif gambler and _left_pivot:
		if use_left:
			_left_pivot.rotation = Vector3(left_pose.x, left_pose.y, left_pose.z)
			_left_pivot.position.z = -0.06 - left_pose.push
		else:
			_left_pivot.rotation = Vector3(-0.22 - stride_s * 0.45 * run_amt + breath * 1.2, 0.14, 0.0)
			_left_pivot.position.z = -0.06
	else:
		_arm_l.rotation = Vector3(-stride_s * 0.65 * run_amt + breath * 1.4, 0.0, 0.08 + run_amt * 0.08)
		_arm_l.position.z = 0.0

	# Weapon emission glow
	var is_glowing: bool = sw.phase == "windup" or sw.phase == "active"
	var hot := Color("#5ab8ff") if wizard and (Combat.is_special(sw.kind) or sw.kind == "throw") else Color("#ff5a00")
	if _fighter == "spiderguy":
		hot = Color(Fighters.SPG_TEAL)
	elif _fighter == "captain":
		hot = Color("#7fd4ff") if Combat.is_special(sw.kind) else Color(Fighters.CAP_VISOR)
	elif _fighter == "cube":
		hot = Color("#ffd27a")
	elif gambler:
		hot = Color("#ff4d66") if Combat.is_special(sw.kind) else Color("#f2c14e")
	if (wizard or gambler) and use_left:
		_glow.emission = Color.BLACK
		if _left_glow:
			var left_hot := Color("#f2c14e") if gambler else Color("#5ab8ff")
			_left_glow.emission = left_hot if is_glowing else Color.BLACK
	else:
		_glow.emission = hot if is_glowing else Color.BLACK
		if _left_glow:
			_left_glow.emission = Color.BLACK

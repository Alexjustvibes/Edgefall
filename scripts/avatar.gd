extends Node3D
## What the OTHER player sees of you in split screen: a full articulated body (Hammer Champion or Wizard-Ranger),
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
var _hat: Node3D
var _wiz_dagger: Node3D
var _wiz_tome: Node3D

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
	_hat = null
	_wiz_dagger = null
	_wiz_tome = null
	_left_glow = null
	_fighter = player.fighter
	var wizard := _fighter == "wizard"

	_body_root = Node3D.new()
	add_child(_body_root)

	if wizard:
		_build_wizard()
	else:
		_build_hammer()

	_label = Label3D.new()                           # bold floating damage % badge
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 96
	_label.pixel_size = 0.0062
	_label.outline_size = 18
	_label.outline_modulate = Color(0.03, 0.04, 0.08, 0.85)
	_label.position = Vector3(0, 3.22 if wizard else 2.68, 0)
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
	if _hat:
		var float_flutter := sin(_anim_t * 9.0) * 0.08 if b.floating else 0.0
		_hat.rotation.z = -0.10 + float_flutter - _torso.rotation.z * 0.8

	# Floating damage % badge
	_label.text = "%d%%" % roundi(b.damage)
	_label.modulate = HudScript.heat_color(b.damage)
	_label.scale = Vector3.ONE * (1.0 + _label_pop)

	# Weapon swing poses: hammer uses right hand; wizard uses left hand for normals & right hand wand for specials
	var sw: Dictionary = player.swing
	var wizard := _fighter == "wizard"
	var use_left: bool = wizard and sw.phase != "idle" and not Combat.is_special(sw.kind) and sw.kind != "throw"
	var rest := {"x": -0.5, "y": 0.0, "z": 0.0, "push": 0.0}
	var right_pose := rest
	var left_pose := {"x": -0.25, "y": 0.12, "z": 0.0, "push": 0.0}

	if sw.phase != "idle":
		var A: Dictionary = Combat.timing(player.fighter, sw.kind, sw.dir) if sw.kind != "throw" else {"windup": 0.1, "active": 0.1, "recover": 0.2}
		var pose_table: Dictionary = Fighters.WIZ_POSES if use_left else (Fighters.WAND_POSES if wizard else Combat.POSES)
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
	else:
		_arm_l.rotation = Vector3(-stride_s * 0.65 * run_amt + breath * 1.4, 0.0, 0.08 + run_amt * 0.08)
		_arm_l.position.z = 0.0

	# Weapon emission glow
	var is_glowing: bool = sw.phase == "windup" or sw.phase == "active"
	var hot := Color("#5ab8ff") if wizard and (Combat.is_special(sw.kind) or sw.kind == "throw") else Color("#ff5a00")
	if wizard and use_left:
		_glow.emission = Color.BLACK
		if _left_glow:
			_left_glow.emission = Color("#5ab8ff") if is_glowing else Color.BLACK
	else:
		_glow.emission = hot if is_glowing else Color.BLACK
		if _left_glow:
			_left_glow.emission = Color.BLACK

extends Node3D
## What the OTHER player sees of you in split screen: a full body (hammer fighter or robed Wizard),
## your weapon swinging through the same poses as your attacks, a hit flash, and your damage %.
## Lives on its own render layer so your own camera never draws it (you see your hands instead).

var player: Node                  # the player this avatar shows
var layer_bits := 1
var _fighter := ""
var _pivot: Node3D
var _glow: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _label: Label3D
var _flash := 0.0
var _parts: Node3D                # what hides while CUBE GUY is curled up (everyone else: the avatar itself)
var _curl: MeshInstance3D         # CUBE GUY's CUBE DROP: curled into one block (null for everyone else)


func follow(p: Node, bits: int) -> void:
	player = p
	layer_bits = bits
	_rebuild()


func _mat(c: String, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	return m


func _mesh(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.layers = layer_bits
	parent.add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


func _boxm(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _rebuild() -> void:
	for c in get_children():
		c.free()
	_fighter = player.fighter
	var wizard := _fighter == "wizard"
	var bender := _fighter == "bender"
	var spider := _fighter == "spiderguy"
	var captain := _fighter == "captain"
	var cube := _fighter == "cube"
	_body_mat = _mat("#5a3f9e" if wizard else ("#2c5f66" if bender else (Fighters.SPG_SUIT if spider else "#d9534f")), 0.8)
	if captain:
		_body_mat = _mat(Fighters.CAP_ARMOR, 0.55, 0.35)
	if cube:
		_body_mat = _mat(Fighters.CUBE_MUSTARD, 0.95)
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.BLACK
	_curl = null
	_parts = self
	if cube:                                         # all boxes: moss-green legs, mustard torso and arms, a square stone-grey head
		_parts = Node3D.new()
		add_child(_parts)
		var legs := _mat(Fighters.CUBE_MOSS, 0.95)
		for sx in [-1.0, 1.0]:
			_mesh(_parts, _boxm(Vector3(0.3, 0.85, 0.32)), legs, Vector3(sx * 0.17, 0.425, 0))
			_mesh(_parts, _boxm(Vector3(0.22, 0.78, 0.24)), _body_mat, Vector3(sx * 0.47, 1.26, 0))
		_mesh(_parts, _boxm(Vector3(0.72, 0.8, 0.42)), _body_mat, Vector3(0, 1.25, 0))
		_mesh(_parts, _boxm(Vector3(0.56, 0.56, 0.56)), _mat(Fighters.CUBE_STONE, 0.95), Vector3(0, 1.93, 0))
		var eye := _mat(Fighters.CUBE_EYE, 0.9)          # the pixel-grid face (−z): two square eyes, a short mouth
		for sx in [-1.0, 1.0]:
			_mesh(_parts, _boxm(Vector3(0.11, 0.11, 0.02)), eye, Vector3(sx * 0.13, 1.98, -0.285))
		var mouth := _mat(Fighters.CUBE_STONE, 0.95)
		mouth.albedo_color = Color(Fighters.CUBE_STONE).darkened(0.4)
		_mesh(_parts, _boxm(Vector3(0.22, 0.055, 0.02)), mouth, Vector3(0, 1.8, -0.285))
		_curl = MeshInstance3D.new()                    # CUBE DROP: curled up into one big block
		_curl.mesh = _boxm(Vector3(1.1, 1.1, 1.1))
		_curl.material_override = _body_mat
		_curl.position = Vector3(0, 0.9, 0)
		_curl.layers = layer_bits
		_curl.visible = false
		add_child(_curl)
	elif captain:                                    # bulky slate armor: chest plate, white trim, shoulder pads
		_mesh(self, _cyl(0.42, 0.4, 1.8), _body_mat, Vector3(0, 0.9, 0))
		var trim := _mat(Fighters.CAP_TRIM, 0.5)
		var chest := BoxMesh.new()
		chest.size = Vector3(0.62, 0.5, 0.2)
		_mesh(self, chest, _body_mat, Vector3(0, 1.4, -0.36))
		var stripe := BoxMesh.new()
		stripe.size = Vector3(0.64, 0.06, 0.22)
		_mesh(self, stripe, trim, Vector3(0, 1.2, -0.36))
		for sx in [-1.0, 1.0]:
			var pad := BoxMesh.new()
			pad.size = Vector3(0.26, 0.16, 0.42)
			_mesh(self, pad, _body_mat, Vector3(sx * 0.46, 1.68, 0))
			var edge := BoxMesh.new()
			edge.size = Vector3(0.27, 0.04, 0.43)
			_mesh(self, edge, trim, Vector3(sx * 0.46, 1.6, 0))
	elif spider:                                       # a slim charcoal suit, a teal belt and shoulder stripes
		_mesh(self, _cyl(0.3, 0.32, 1.8), _body_mat, Vector3(0, 0.9, 0))
		var teal := _mat(Fighters.SPG_TEAL, 0.5)
		_mesh(self, _cyl(0.315, 0.315, 0.1), teal, Vector3(0, 0.95, 0))
		for sx in [-1.0, 1.0]:
			var stripe := BoxMesh.new()
			stripe.size = Vector3(0.08, 0.5, 0.62)
			_mesh(self, stripe, teal, Vector3(sx * 0.26, 1.5, 0))
	elif bender:                                       # a slate-teal robe, a pale sash, four element orbs circling the head
		_mesh(self, _cyl(0.34, 0.45, 1.8), _body_mat, Vector3(0, 0.9, 0))
		_mesh(self, _cyl(0.36, 0.37, 0.14), _mat("#d9cfb8", 0.95), Vector3(0, 1.05, 0))
		var k := 0
		for e: String in ["stone", "rime", "cinder", "gust"]:
			var orb := SphereMesh.new()
			orb.radius = 0.09
			orb.height = 0.18
			var om := _mat(Fighters.ELEM_COLOR[e], 0.4)
			om.emission_enabled = true
			om.emission = Color(Fighters.ELEM_COLOR[e]) * 0.6
			var a := k * TAU / 4.0
			_mesh(self, orb, om, Vector3(cos(a) * 0.5, 2.35, sin(a) * 0.5))
			k += 1
	elif wizard:                                     # a robe: wider at the hem
		_mesh(self, _cyl(0.33, 0.48, 1.8), _body_mat, Vector3(0, 0.9, 0))
	else:
		_mesh(self, _cyl(0.4, 0.4, 1.8), _body_mat, Vector3(0, 0.9, 0))
	var head := SphereMesh.new()
	head.radius = 0.3
	head.height = 0.6
	var head_c := Fighters.SPG_SUIT if spider else (Fighters.CAP_ARMOR if captain else "#e8d6c8")
	if not cube:                                     # (his head is the square one above)
		_mesh(self, head, _mat(head_c, 0.8), Vector3(0, 2.05, 0))   # spider: a hood; captain: a helmet
	if captain:                                      # a wide orange visor across the helmet
		var vis := BoxMesh.new()
		vis.size = Vector3(0.44, 0.14, 0.1)
		var vmat := _mat(Fighters.CAP_VISOR, 0.15, 0.3)
		vmat.emission_enabled = true
		vmat.emission = Color(Fighters.CAP_VISOR) * 0.6
		_mesh(self, vis, vmat, Vector3(0, 2.08, -0.26))
	if spider:                                       # wide teal goggles
		for sx in [-1.0, 1.0]:
			var lens := BoxMesh.new()
			lens.size = Vector3(0.16, 0.1, 0.06)
			var lm := _mat(Fighters.SPG_TEAL, 0.2)
			lm.emission_enabled = true
			lm.emission = Color(Fighters.SPG_TEAL) * 0.5
			_mesh(self, lens, lm, Vector3(sx * 0.11, 2.1, -0.27))
	if wizard:                                       # a pointed hat
		_mesh(self, _cyl(0.0, 0.36, 0.7), _mat("#3d2f73", 0.9), Vector3(0, 2.55, 0))
	if not captain and not cube:                     # his visor (or face) already shows which way he faces
		var visor := BoxMesh.new()                   # shows which way they face (−z)
		visor.size = Vector3(0.42, 0.1, 0.12)
		var vm := _mat("#111111", 0.5)
		_mesh(self, visor, vm, Vector3(0, 2.08, -0.25))
	_pivot = Node3D.new()
	_pivot.position = Vector3(0.5, 1.3, -0.1)
	_parts.add_child(_pivot)
	_glow = _mat("#a8dcff" if wizard else "#9aa3b0", 0.4, 0.0 if wizard else 0.5)
	_glow.emission_enabled = true
	_glow.emission = Color.BLACK
	if cube:                                         # the CHIPPER: a short handle and a stone wedge, its edge glowing
		_glow = _mat("#ffd27a", 0.4, 0.0)
		_glow.emission_enabled = true
		_glow.emission = Color.BLACK
		_mesh(_pivot, _boxm(Vector3(0.07, 0.07, 0.6)), _mat("#8a6a4a", 0.9), Vector3(0, 0, -0.3))
		_mesh(_pivot, _boxm(Vector3(0.12, 0.3, 0.2)), _mat("#6b7480", 0.7, 0.2), Vector3(0, 0.08, -0.62))
		_mesh(_pivot, _boxm(Vector3(0.125, 0.05, 0.05)), _glow, Vector3(0, 0.25, -0.62))
	elif captain:                                    # the carbine, its muzzle glowing orange
		_glow = _mat(Fighters.CAP_VISOR, 0.4, 0.0)
		_glow.emission_enabled = true
		_glow.emission = Color.BLACK
		var recv := BoxMesh.new()
		recv.size = Vector3(0.12, 0.16, 0.6)
		_mesh(_pivot, recv, _mat("#2b2f35", 0.6, 0.4), Vector3(0, 0, -0.35))
		_mesh(_pivot, _cyl(0.03, 0.03, 0.25), _mat("#2b2f35", 0.6, 0.4), Vector3(0, 0.03, -0.75), Vector3(PI / 2, 0, 0))
		_mesh(_pivot, _cyl(0.035, 0.035, 0.04), _glow, Vector3(0, 0.03, -0.89), Vector3(PI / 2, 0, 0))
	elif spider:                                     # a gloved fist with the silk spinner's nozzle
		_glow = _mat(Fighters.SPG_TEAL, 0.4, 0.0)
		_glow.emission_enabled = true
		_glow.emission = Color.BLACK
		var fist := BoxMesh.new()
		fist.size = Vector3(0.14, 0.14, 0.16)
		_mesh(_pivot, fist, _mat(Fighters.SPG_TEAL, 0.5), Vector3(0, 0, -0.35))
		_mesh(_pivot, _cyl(0.03, 0.05, 0.12), _glow, Vector3(0, 0.08, -0.4), Vector3(PI / 2, 0, 0))
	elif bender:                                     # an open hand with a glowing orb over it
		var focus := SphereMesh.new()
		focus.radius = 0.11
		focus.height = 0.22
		_mesh(_pivot, focus, _glow, Vector3(0, 0, -0.45))
	elif wizard:                                     # a wand with a glowing tip
		_mesh(_pivot, _cyl(0.015, 0.025, 0.7), _mat("#4a3322", 0.6), Vector3(0, 0, -0.35), Vector3(PI / 2, 0, 0))
		var tip := SphereMesh.new()
		tip.radius = 0.06
		tip.height = 0.12
		_mesh(_pivot, tip, _glow, Vector3(0, 0, -0.72))
	else:                                            # the warhammer
		_mesh(_pivot, _cyl(0.04, 0.045, 1.1), _mat("#6b4f36", 0.8), Vector3(0, 0, -0.55), Vector3(PI / 2, 0, 0))
		var hb := BoxMesh.new()
		hb.size = Vector3(0.36, 0.22, 0.22)
		_mesh(_pivot, hb, _glow, Vector3(0, 0, -1.05))
	_label = Label3D.new()                           # floating damage %
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 84
	_label.pixel_size = 0.006
	_label.outline_size = 14
	_label.outline_modulate = Color(0, 0, 0, 0.65)
	_label.position = Vector3(0, 2.9 if wizard else 2.4, 0)
	_label.layers = layer_bits
	add_child(_label)


func flash(special: bool) -> void:
	_flash = 0.35 if special else 0.18
	_body_mat.emission = Color("#ff6a00") if special else Color.WHITE


func _process(dt: float) -> void:
	if player == null:
		return
	if player.fighter != _fighter:
		_rebuild()
	var b: Body = player.b
	position = player._prev_pos.lerp(b.pos, Engine.get_physics_interpolation_fraction())
	var wobble := sin(Time.get_ticks_msec() / 40.0) * 0.25 if b.hitstun > 0.0 else 0.0   # wobble while stunned
	rotation = Vector3(0, player.yaw, wobble)
	if _flash > 0.0:
		_flash -= dt
		if _flash <= 0.0:
			_body_mat.emission = Color.BLACK
	_label.text = "%d%%" % roundi(b.damage)
	_label.modulate = preload("res://scripts/hud.gd").heat_color(b.damage)
	# the weapon swings through the same poses as the attack being made
	var sw: Dictionary = player.swing
	var rest := {"x": -0.5, "y": 0.0, "z": 0.0, "push": 0.0}
	var p := rest
	if sw.phase != "idle":
		var A := Combat.timing(player.fighter, sw.kind, sw.dir) if sw.kind != "throw" else {"windup": 0.1, "active": 0.1, "recover": 0.2}
		var w: Dictionary = Combat.POSES[sw.dir][0]
		var e: Dictionary = Combat.POSES[sw.dir][1]
		if sw.phase == "windup": p = Combat.lerp_pose(rest, w, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.windup))))
		elif sw.phase == "active": p = Combat.lerp_pose(w, e, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.active))))
		elif sw.phase == "recover": p = Combat.lerp_pose(e, rest, Combat.ease_out(minf(1.0, sw.t / maxf(0.01, A.recover))))
	_pivot.rotation = Vector3(p.x, p.y, p.z)
	_pivot.position.z = -0.1 - p.push
	var glow: bool = sw.phase == "windup" or sw.phase == "active"
	var hot := Color("#5ab8ff") if _fighter == "wizard" and Combat.is_special(sw.kind) else Color("#ff5a00")
	if _fighter == "spiderguy":
		hot = Color(Fighters.SPG_TEAL)
	elif _fighter == "captain":
		hot = Color("#7fd4ff") if Combat.is_special(sw.kind) else Color(Fighters.CAP_VISOR)
	elif _fighter == "cube":
		hot = Color("#ffd27a")
	if _curl:                                        # CUBE GUY: one big block while he slams; dips while burrowing
		_curl.visible = b.slam
		_parts.visible = not b.slam
		if b.burrow_t > 0.0 and not b.burrow_air:
			position.y -= Kit.BURROW_SINK
	if _fighter == "captain":                        # the BARRIER's points next to his % while it has charge
		_label.text = "%d%%%s" % [roundi(b.damage), ("  ◈%d" % roundi(b.barrier)) if b.barrier > 0.0 else ""]
	_glow.emission = hot if glow else Color.BLACK

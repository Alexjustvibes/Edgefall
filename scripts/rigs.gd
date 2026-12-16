class_name Rigs
## First-person rigs (what you see of yourself). Each returns:
##   {root, pivot (the attack hand), base_z, glow (material that lights up on swings),
##    wand_pivot, wand_base_z, wand_glow, dagger, tome}   (wizard-only keys are null for the hammer)


static func build(fighter: String, cam: Node3D) -> Dictionary:
	if fighter == "gambler":
		return build_gambler(cam)
	if fighter == "bender":
		return build_bender(cam)
	if fighter == "spiderguy":
		return build_spiderguy(cam)
	if fighter == "captain":
		return build_captain(cam)
	if fighter == "cube":
		return build_cube(cam)
	return build_wizard(cam) if fighter == "wizard" else build_hammer(cam)


## Shared Restless Gambler tailored noir tuxedo sleeve with satin crimson stripe,
## crisp ivory French shirt cuff, and square gold-and-crimson cufflink.
## `side`: -1.0 for left arm, +1.0 for right arm.
static func _build_gambler_sleeve(parent: Node3D, side: float, tux: Material, tux_dark: Material,
		crimson: Material, cuff_white: Material, cuff_shade: Material, gold: Material) -> void:
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	var sx_off := -side * 0.016
	# Tapered noir tuxedo jacket forearm sleeve
	_mesh(parent, _cyl(0.048, 0.068, 0.245, 12), tux, Vector3(sx_off, -0.020, 0.112), rot_z)
	# Shadowed jacket cuff interior
	_mesh(parent, _cyl(0.044, 0.041, 0.042, 10), tux_dark, Vector3(sx_off * 0.55, -0.015, -0.002), rot_z)
	# Tailored satin crimson tuxedo stripe & fine gold piping along the upper outer sleeve
	_mesh(parent, _box(0.011, 0.008, 0.220), crimson, Vector3(sx_off + side * 0.036, 0.014, 0.106), Vector3(0.0, 0.0, -side * 0.42))
	_mesh(parent, _box(0.004, 0.009, 0.220), gold, Vector3(sx_off + side * 0.030, 0.020, 0.106), Vector3(0.0, 0.0, -side * 0.42))
	# Three small gold tuxedo sleeve buttons lined near the jacket hem
	for i in 3:
		var bz := 0.016 + float(i) * 0.020
		_mesh(parent, _cyl(0.0055, 0.0055, 0.006, 8), gold,
			Vector3(sx_off * 0.72 + side * 0.050, -0.012, bz), Vector3(0.0, 0.0, PI / 2.0))
	# Crisp ivory French shirt cuff emerging neatly from the tuxedo sleeve
	_mesh(parent, _cyl(0.042, 0.044, 0.050, 12), cuff_white, Vector3(sx_off * 0.35, -0.012, -0.024), rot_z)
	_mesh(parent, _cyl(0.0445, 0.0445, 0.008, 12), cuff_shade, Vector3(sx_off * 0.35, -0.012, -0.010), rot_z)
	# Folded French cuff tab on the outer flank
	_mesh(parent, _box(0.010, 0.034, 0.044), cuff_white, Vector3(sx_off * 0.35 + side * 0.043, -0.010, -0.024))
	# Square gold cufflink with crimson enamel center on the outer French cuff
	_mesh(parent, _box(0.012, 0.017, 0.017), gold, Vector3(sx_off * 0.35 + side * 0.049, -0.010, -0.028))
	_mesh(parent, _box(0.014, 0.009, 0.009), crimson, Vector3(sx_off * 0.35 + side * 0.050, -0.010, -0.028))


## Crisp ivory playing card with gold border foil, glowing razor aura edges, and crimson/ink suit pips.
static func _build_playing_card(parent: Node3D, at: Vector3, rot: Vector3, is_red: bool,
		card_ivory: Material, card_back: Material, gold: Material, suit_mat: Material,
		card_glow: Material) -> void:
	var card := Node3D.new()
	card.position = at
	card.rotation = rot
	parent.add_child(card)
	# Pivot sits near the bottom third wedged between his knuckles; upper 2/3 fans out cleanly
	var c_off := Vector3(0.0, 0.042, -0.014)
	var cw := 0.056
	var ch := 0.088
	var ct := 0.0034
	# Ivory card stock body
	_mesh(card, _box(cw, ch, ct), card_ivory, c_off)
	# Subtle ornate dark-plum back panel inset on the forward (-Z) face
	_mesh(card, _box(cw - 0.012, ch - 0.014, 0.0012), card_back, c_off + Vector3(0.0, 0.0, -ct * 0.52))
	_mesh(card, _box(0.014, 0.014, 0.0014), gold, c_off + Vector3(0.0, 0.0, -ct * 0.56), Vector3(0.0, 0.0, PI / 4.0))
	# Gold border foil frame around the camera-facing (+Z) face & outer rim
	for sy: float in [-1.0, 1.0]:
		_mesh(card, _box(cw - 0.004, 0.0028, ct + 0.0008), gold, c_off + Vector3(0.0, sy * (ch * 0.5 - 0.0045), 0.0))
	for sx: float in [-1.0, 1.0]:
		_mesh(card, _box(0.0028, ch - 0.004, ct + 0.0008), gold, c_off + Vector3(sx * (cw * 0.5 - 0.0045), 0.0, 0.0))
	# Glowing gold/crimson edge aura strips along the top & outer razor edges (bound to `glow`)
	_mesh(card, _box(cw + 0.003, 0.0026, ct + 0.0012), card_glow, c_off + Vector3(0.0, ch * 0.5 + 0.0005, 0.0))
	for sx: float in [-1.0, 1.0]:
		_mesh(card, _box(0.0024, ch + 0.002, ct + 0.0012), card_glow, c_off + Vector3(sx * (cw * 0.5 + 0.0004), 0.0, 0.0))
	# Center suit pip & twin corner pips on the camera-facing (+Z) face
	var face_z := ct * 0.5 + 0.0006
	if is_red:
		# Crimson Diamond center emblem + top-left & bottom-right corner diamonds
		_mesh(card, _box(0.017, 0.017, 0.0014), suit_mat, c_off + Vector3(0.0, 0.002, face_z), Vector3(0.0, 0.0, PI / 4.0))
		_mesh(card, _box(0.008, 0.008, 0.0018), gold, c_off + Vector3(0.0, 0.002, face_z + 0.0003), Vector3(0.0, 0.0, PI / 4.0))
		for s: float in [-1.0, 1.0]:
			_mesh(card, _box(0.0065, 0.0065, 0.0014), suit_mat,
				c_off + Vector3(-s * (cw * 0.31), s * (ch * 0.34), face_z), Vector3(0.0, 0.0, PI / 4.0))
	else:
		# Noir Ace of Spades emblem (upper diamond tip + twin lobes + stem) + corner pips
		_mesh(card, _box(0.014, 0.014, 0.0014), suit_mat, c_off + Vector3(0.0, 0.005, face_z), Vector3(0.0, 0.0, PI / 4.0))
		for sx: float in [-1.0, 1.0]:
			_mesh(card, _box(0.0085, 0.0085, 0.0014), suit_mat, c_off + Vector3(sx * 0.0046, -0.001, face_z), Vector3(0.0, 0.0, PI / 4.0))
		_mesh(card, _box(0.005, 0.009, 0.0014), suit_mat, c_off + Vector3(0.0, -0.009, face_z))
		_mesh(card, _box(0.011, 0.0028, 0.0014), suit_mat, c_off + Vector3(0.0, -0.013, face_z))
		for s: float in [-1.0, 1.0]:
			_mesh(card, _box(0.0062, 0.0062, 0.0014), suit_mat,
				c_off + Vector3(-s * (cw * 0.31), s * (ch * 0.34), face_z), Vector3(0.0, 0.0, PI / 4.0))


## Detailed 6-sided ruby casino die with beveled edges, gold corner trim, glowing core/chamfer veins,
## and crisp recessed ivory pips on all 6 faces (opposite faces sum to 7).
static func _build_casino_die(parent: Node3D, at: Vector3, rot: Vector3, sz: float,
		ruby_die: Material, ruby_dark: Material, gold: Material, pip_ivory: Material,
		die_glow: Material) -> void:
	var die := Node3D.new()
	die.position = at
	die.rotation = rot
	parent.add_child(die)
	var h := sz * 0.5
	# Glossy ruby beveled cube body (3 intersecting slabs + deep ruby inner bevel core)
	_mesh(die, _box(sz * 0.94, sz * 0.94, sz * 0.94), ruby_dark, Vector3.ZERO)
	_mesh(die, _box(sz, sz * 0.84, sz * 0.84), ruby_die, Vector3.ZERO)
	_mesh(die, _box(sz * 0.84, sz, sz * 0.84), ruby_die, Vector3.ZERO)
	_mesh(die, _box(sz * 0.84, sz * 0.84, sz), ruby_die, Vector3.ZERO)
	# Gold corner bevel caps & glowing chamfered edge veins (bound to `wand_glow`)
	var edge_len := sz * 0.72
	var edge_t := sz * 0.055
	var c_off := h * 0.88
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			_mesh(die, _box(edge_len, edge_t, edge_t), die_glow, Vector3(0.0, a * c_off, b * c_off))
			_mesh(die, _box(edge_t, edge_len, edge_t), die_glow, Vector3(a * c_off, 0.0, b * c_off))
			_mesh(die, _box(edge_t, edge_t, edge_len), die_glow, Vector3(a * c_off, b * c_off, 0.0))
			for c: float in [-1.0, 1.0]:
				_mesh(die, _box(sz * 0.14, sz * 0.14, sz * 0.14), gold, Vector3(a * c_off, b * c_off, c * c_off))
	# Crisp ivory pips on all 6 faces (+Y=6, -Y=1, +Z=5, -Z=2, +X=4, -X=3)
	var step := sz * 0.255
	var pip_r := sz * 0.088
	var pip_h := sz * 0.036
	var face_d := h + pip_h * 0.28
	var rot_x := Vector3(0.0, 0.0, PI / 2.0)
	var rot_z := Vector3(PI / 2.0, 0.0, 0.0)
	# +Y face: 6 pips
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]:
		_mesh(die, _cyl(pip_r, pip_r, pip_h, 8), pip_ivory, Vector3(p.x * step, face_d, p.y * step))
	# -Y face: 1 pip (Ace pip slightly bolder)
	_mesh(die, _cyl(pip_r * 1.25, pip_r * 1.25, pip_h, 8), pip_ivory, Vector3(0.0, -face_d, 0.0))
	# +Z face: 5 pips
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(0, 0), Vector2(1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(pip_r, pip_r, pip_h, 8), pip_ivory, Vector3(p.x * step, p.y * step, face_d), rot_z)
	# -Z face: 2 pips
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(pip_r, pip_r, pip_h, 8), pip_ivory, Vector3(p.x * step, p.y * step, -face_d), rot_z)
	# +X face: 4 pips
	for p: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_mesh(die, _cyl(pip_r, pip_r, pip_h, 8), pip_ivory, Vector3(face_d, p.x * step, p.y * step), rot_x)
	# -X face: 3 pips
	for p: Vector2 in [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)]:
		_mesh(die, _cyl(pip_r, pip_r, pip_h, 8), pip_ivory, Vector3(-face_d, p.x * step, p.y * step), rot_x)


## RESTLESS GAMBLER: tailored noir tuxedo sleeves with satin crimson stripe, crisp ivory French cuffs & gold cufflinks;
## Left hand: tight brawler's fist with 3 ivory playing cards fanned cleanly between his fingers;
## Right hand: sleek V-pinch index & middle fingers holding a detailed glossy ruby 6-sided casino die.
static func build_gambler(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)

	var tux := _mat("#181922", 0.72, 0.06)
	var tux_dark := _mat("#101118", 0.84, 0.04)
	var crimson := _mat("#e63950", 0.36, 0.14)
	var cuff_white := _mat("#f5f0e1", 0.78, 0.0)
	var cuff_shade := _mat("#dcd4be", 0.86, 0.0)
	var gold := _mat("#f2c14e", 0.22, 0.92)
	var skin := _mat("#dfb28e", 0.70, 0.0)
	var skin_shade := _mat("#c69570", 0.78, 0.0)
	var card_ivory := _mat("#f7f2e4", 0.46, 0.04)
	var card_back := _mat("#221628", 0.50, 0.08)
	var card_ink := _mat("#14141c", 0.55, 0.06)
	var card_red := _mat("#e63950", 0.36, 0.08)
	var ruby_die := _mat("#c91d36", 0.14, 0.18)
	var ruby_dark := _mat("#8c0f22", 0.20, 0.22)
	var pip_ivory := _emissive_mat("#fff8e8", "#ffe4b5", 0.48, 0.30, 0.05)
	var card_glow := _glow_mat("#f2c14e", 0.18, 0.55, 2.5)
	var die_glow := _glow_mat("#ff4d66", 0.14, 0.35, 2.7)
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)

	# --- LEFT HAND (`pivot`): tight brawler's fist with 3 fanned playing cards between his fingers ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_build_gambler_sleeve(pivot, -1.0, tux, tux_dark, crimson, cuff_white, cuff_shade, gold)

	var fist := Node3D.new()
	fist.rotation = Vector3(0.08, -0.10, -0.28)
	pivot.add_child(fist)
	# Sculpted wrist, palm & thenar muscle pad
	_mesh(fist, _cyl(0.031, 0.036, 0.048, 10), skin_shade, Vector3(0.0, -0.008, -0.048), rot_z)
	_mesh(fist, _box(0.086, 0.044, 0.086), skin, Vector3(0.0, -0.004, -0.088))
	_mesh(fist, _sphere(0.024, 8, 6), skin, Vector3(0.032, -0.008, -0.084), Vector3.ZERO, Vector3(0.95, 0.78, 1.22))
	# Knuckle ridge & 4 sculpted knuckles (index on inner +X, pinky on outer -X)
	_mesh(fist, _cyl(0.019, 0.019, 0.086, 10), skin_shade, Vector3(0.0, 0.004, -0.128), Vector3(0.0, 0.0, PI / 2.0))
	var fist_lens: Array[float] = [0.048, 0.052, 0.048, 0.040]
	for i in 4:
		var fx := 0.0315 - float(i) * 0.021
		var fl := fist_lens[i]
		_mesh(fist, _sphere(0.0135, 8, 5), skin, Vector3(fx, 0.008, -0.130))
		# Curled proximal phalanx
		_mesh(fist, _box(0.0175, 0.021, fl * 0.58), skin, Vector3(fx, -0.008, -0.140), Vector3(-0.92, 0.0, 0.0))
		# Curled middle phalanx tucked tight into a brawler's fist
		_mesh(fist, _box(0.016, 0.019, fl * 0.48), skin_shade, Vector3(fx, -0.027, -0.131), Vector3(-2.12, 0.0, 0.0))
		# Distal tip pressed firmly against palm
		_mesh(fist, _box(0.0145, 0.016, fl * 0.34), skin_shade, Vector3(fx, -0.026, -0.112))
	# Tucked thumb locking across the front of the curled index & middle fingers
	_mesh(fist, _box(0.021, 0.022, 0.046), skin, Vector3(0.046, -0.010, -0.100), Vector3(-0.24, -0.45, 0.0))
	_mesh(fist, _box(0.018, 0.020, 0.038), skin_shade, Vector3(0.026, -0.025, -0.134), Vector3(-0.28, -1.20, 0.0))

	# 3 Playing Cards tucked cleanly between his fingers (index/middle, middle/ring, ring/pinky) & fanned out!
	_build_playing_card(fist, Vector3(0.021, 0.010, -0.134), Vector3(0.26, -0.26, -0.34), true,
		card_ivory, card_back, gold, card_red, card_glow)
	_build_playing_card(fist, Vector3(0.0, 0.014, -0.135), Vector3(0.20, -0.10, -0.02), false,
		card_ivory, card_back, gold, card_ink, card_glow)
	_build_playing_card(fist, Vector3(-0.021, 0.010, -0.134), Vector3(0.26, 0.08, 0.30), true,
		card_ivory, card_back, gold, card_red, card_glow)

	# --- RIGHT HAND (`wand_pivot`): sleek V-pinch fingers holding a detailed 6-sided casino die ---
	var die_hand := Node3D.new()
	die_hand.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(die_hand)
	_build_gambler_sleeve(die_hand, 1.0, tux, tux_dark, crimson, cuff_white, cuff_shade, gold)

	var hand_r := Node3D.new()
	hand_r.rotation = Vector3(0.10, 0.14, 0.24)
	die_hand.add_child(hand_r)
	# Sculpted wrist, palm, thenar pad & knuckle ridge
	_mesh(hand_r, _cyl(0.031, 0.036, 0.048, 10), skin_shade, Vector3(0.0, -0.008, -0.048), rot_z)
	_mesh(hand_r, _box(0.082, 0.038, 0.086), skin, Vector3(0.0, -0.004, -0.088))
	_mesh(hand_r, _sphere(0.023, 8, 6), skin, Vector3(-0.032, -0.006, -0.084), Vector3.ZERO, Vector3(0.95, 0.76, 1.22))
	_mesh(hand_r, _cyl(0.017, 0.017, 0.082, 8), skin_shade, Vector3(0.0, 0.002, -0.129), Vector3(0.0, 0.0, PI / 2.0))
	# Index finger (inner -X) extended in sleek V-pinch cradling left flank of the die
	_mesh(hand_r, _box(0.016, 0.017, 0.034), skin, Vector3(-0.030, 0.006, -0.146), Vector3(0.16, 0.16, 0.0))
	_mesh(hand_r, _box(0.0145, 0.0155, 0.030), skin, Vector3(-0.035, 0.015, -0.172), Vector3(0.24, 0.06, 0.0))
	_mesh(hand_r, _box(0.013, 0.014, 0.024), skin_shade, Vector3(-0.036, 0.022, -0.194), Vector3(0.20, -0.16, 0.0))
	# Middle finger extended in sleek V-pinch cradling right flank of the die
	_mesh(hand_r, _box(0.016, 0.017, 0.036), skin, Vector3(-0.002, 0.006, -0.147), Vector3(0.16, -0.22, 0.0))
	_mesh(hand_r, _box(0.0145, 0.0155, 0.032), skin, Vector3(0.009, 0.015, -0.174), Vector3(0.24, -0.14, 0.0))
	_mesh(hand_r, _box(0.013, 0.014, 0.025), skin_shade, Vector3(0.016, 0.022, -0.196), Vector3(0.20, 0.12, 0.0))
	# Ring & Pinky fingers curled cleanly down out of the way of the V-pinch
	var curl_xs: Array[float] = [0.018, 0.036]
	var curl_ls: Array[float] = [0.044, 0.036]
	for i in 2:
		var rx := curl_xs[i]
		var rl := curl_ls[i]
		_mesh(hand_r, _box(0.0155, 0.018, rl * 0.56), skin, Vector3(rx, -0.010, -0.138), Vector3(-0.95, 0.0, 0.0))
		_mesh(hand_r, _box(0.014, 0.016, rl * 0.46), skin_shade, Vector3(rx, -0.028, -0.128), Vector3(-2.10, 0.0, 0.0))
	# Braced thumb posed gracefully along the inner palm underside
	_mesh(hand_r, _box(0.020, 0.021, 0.044), skin, Vector3(-0.046, -0.008, -0.100), Vector3(0.04, 0.50, 0.0))
	_mesh(hand_r, _box(0.017, 0.018, 0.034), skin_shade, Vector3(-0.048, -0.004, -0.130), Vector3(0.18, 0.25, 0.0))

	# Detailed 6-sided glossy ruby casino die pinched right between the index & middle fingers
	_build_casino_die(hand_r, Vector3(-0.010, 0.024, -0.186), Vector3(0.42, 0.56, 0.28), 0.048,
		ruby_die, ruby_dark, gold, pip_ivory, die_glow)
	# Subtle warm gold OmniLight3D illuminating the ruby die & pinched fingers (energy <= 0.24, shadow off)
	_light(hand_r, Vector3(-0.010, 0.034, -0.192), "#f2c14e", 0.22, 1.0)

	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": card_glow,
		"wand_pivot": die_hand, "wand_base_z": -0.3, "wand_glow": die_glow, "dagger": null, "tome": null}


## Shared stylized voxel-craft beveled mustard sleeve, dark stitched cuff with bronze rivets,
## and chiseled basalt stone block fist with corner chamfers & geometric knuckle rune channels.
## `side`: -1.0 for left fist, +1.0 for right fist.
static func _build_cube_arm(parent: Node3D, side: float, sleeve: Material, sleeve_bevel: Material,
		cuff_dark: Material, stitch: Material, bronze: Material, basalt: Material,
		basalt_dark: Material, rune_mat: Material, pip_mat: Material) -> void:
	var sx_off := -side * 0.010
	# Beveled chunky mustard voxel sleeve (3 intersecting slabs for crisp corner chamfers)
	_mesh(parent, _box(0.114, 0.114, 0.252), sleeve_bevel, Vector3(sx_off, -0.020, 0.082))
	_mesh(parent, _box(0.128, 0.092, 0.246), sleeve, Vector3(sx_off, -0.020, 0.082))
	_mesh(parent, _box(0.092, 0.128, 0.246), sleeve, Vector3(sx_off, -0.020, 0.082))
	# Recessed upper-sleeve vertical stitched seam panel
	_mesh(parent, _box(0.012, 0.008, 0.210), stitch, Vector3(sx_off, 0.045, 0.092))
	# Stepped dark stitched cuff band
	_mesh(parent, _box(0.122, 0.122, 0.036), cuff_dark, Vector3(sx_off, -0.018, -0.036))
	_mesh(parent, _box(0.136, 0.098, 0.032), cuff_dark, Vector3(sx_off, -0.018, -0.036))
	_mesh(parent, _box(0.098, 0.136, 0.032), cuff_dark, Vector3(sx_off, -0.018, -0.036))
	# Stitched cuff seam dashes along top & outer cuff faces
	for i in 4:
		var dx := -0.036 + float(i) * 0.024
		_mesh(parent, _box(0.012, 0.006, 0.006), stitch, Vector3(sx_off + dx, 0.051, -0.024))
		_mesh(parent, _box(0.012, 0.006, 0.006), stitch, Vector3(sx_off + dx, 0.051, -0.048))
	# 4 bronze cuff rivets at the chamfered corners
	for rx: float in [-1.0, 1.0]:
		for ry: float in [-1.0, 1.0]:
			_mesh(parent, _box(0.016, 0.016, 0.016), bronze,
				Vector3(sx_off + rx * 0.058, -0.018 + ry * 0.058, -0.036), Vector3(0, 0, PI / 4.0))
	# Recessed dark basalt wrist joint block
	_mesh(parent, _box(0.086, 0.086, 0.038), basalt_dark, Vector3(0.0, -0.008, -0.056))
	# Chiseled basalt stone block fist with beveled corner chamfers
	var fc := Vector3(0.0, -0.002, -0.106)
	_mesh(parent, _box(0.106, 0.106, 0.114), basalt_dark, fc)
	_mesh(parent, _box(0.118, 0.084, 0.092), basalt, fc)
	_mesh(parent, _box(0.084, 0.118, 0.092), basalt, fc)
	_mesh(parent, _box(0.084, 0.084, 0.122), basalt, fc)
	# Chiseled knuckle divider grooves on front/top of fist
	for k in 3:
		var kx := -0.022 + float(k) * 0.022
		_mesh(parent, _box(0.005, 0.056, 0.008), basalt_dark, Vector3(kx, 0.002, -0.165))
		_mesh(parent, _box(0.005, 0.008, 0.038), basalt_dark, Vector3(kx, 0.057, -0.136))
	# Blocky chamfered stone thumb tucked on the inner side
	_mesh(parent, _box(0.030, 0.042, 0.056), basalt_dark, Vector3(-side * 0.056, -0.006, -0.100))
	_mesh(parent, _box(0.034, 0.032, 0.046), basalt, Vector3(-side * 0.057, -0.006, -0.100))
	# Glowing golden geometric knuckle rune channels (front face + dorsal rune circuit)
	_mesh(parent, _box(0.076, 0.010, 0.008), rune_mat, Vector3(0.0, 0.020, -0.166))
	_mesh(parent, _box(0.076, 0.010, 0.008), rune_mat, Vector3(0.0, -0.020, -0.166))
	for rx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.010, 0.050, 0.008), rune_mat, Vector3(rx * 0.034, 0.0, -0.166))
	_mesh(parent, _box(0.024, 0.024, 0.010), rune_mat, Vector3(0.0, 0.0, -0.167), Vector3(0, 0, PI / 4.0))
	# Dorsal back-of-fist geometric rune frame
	_mesh(parent, _box(0.064, 0.008, 0.010), rune_mat, Vector3(0.0, 0.057, -0.088))
	_mesh(parent, _box(0.064, 0.008, 0.010), rune_mat, Vector3(0.0, 0.057, -0.128))
	for rx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.010, 0.008, 0.046), rune_mat, Vector3(rx * 0.028, 0.057, -0.108))
	if pip_mat != null:
		_mesh(parent, _box(0.016, 0.010, 0.016), pip_mat, Vector3(0.0, 0.058, -0.108), Vector3(0, PI / 4.0, 0))


## CUBE GUY: stylized voxel-craft beveled mustard sleeves with stitched cuffs & bronze rivets,
## chiseled basalt stone block fists with glowing golden geometric knuckle rune channels,
## and a multi-part Forged Mason's Chipper with obsidian inlays and molten gold cutting edge.
static func build_cube(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var sleeve := _mat(Fighters.CUBE_MUSTARD, 0.86, 0.0)
	var sleeve_bevel := _mat(Fighters.CUBE_MUSTARD, 0.90, 0.0)
	sleeve_bevel.albedo_color = Color(Fighters.CUBE_MUSTARD).darkened(0.16)
	var cuff_dark := _mat(Fighters.CUBE_MUSTARD, 0.92, 0.0)
	cuff_dark.albedo_color = Color(Fighters.CUBE_MUSTARD).darkened(0.42)
	var stitch := _mat("#36230d", 0.95, 0.0)
	var bronze := _mat("#b47c38", 0.30, 0.86)
	var gold := _mat("#e6b647", 0.24, 0.90)
	var basalt := _mat(Fighters.CUBE_STONE, 0.82, 0.08)
	var basalt_dark := _mat("#5a6470", 0.88, 0.10)
	var obsidian := _mat("#1b1f29", 0.26, 0.36)
	var timber := _mat("#734b2a", 0.78, 0.0)
	var wrap_leather := _mat("#3c2416", 0.88, 0.0)
	var glow := _glow_mat("#ffd16c", 0.22, 0.42, 2.5)
	var edge := _glow_mat("#ffd27a", 0.16, 0.35, 2.8)
	var molten_pip := _emissive_mat("#ffbe50", "#e67312", 1.15, 0.22, 0.2)

	# --- left hand: punching chiseled basalt block fist with golden rune channels ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.27, -0.3)
	root.add_child(pivot)
	_build_cube_arm(pivot, -1.0, sleeve, sleeve_bevel, cuff_dark, stitch, bronze, basalt, basalt_dark, glow, molten_pip)

	# --- right hand: Forged Mason's Chipper ---
	var tool := Node3D.new()
	tool.position = Vector3(0.23, -0.28, -0.3)
	root.add_child(tool)
	_build_cube_arm(tool, 1.0, sleeve, sleeve_bevel, cuff_dark, stitch, bronze, basalt, basalt_dark, bronze, null)

	var chipper := Node3D.new()
	chipper.position = Vector3(0.0, 0.075, -0.105)
	tool.add_child(chipper)
	# Wrapped chamfered timber handle & bronze pommel cap
	_mesh(chipper, _box(0.036, 0.285, 0.036), timber, Vector3(0.0, 0.002, 0.0))
	_mesh(chipper, _box(0.044, 0.022, 0.044), bronze, Vector3(0.0, -0.146, 0.0))
	_mesh(chipper, _box(0.032, 0.012, 0.032), gold, Vector3(0.0, -0.160, 0.0))
	for i in 5:
		var wy := -0.110 + float(i) * 0.036
		var tilt := 0.12 if i % 2 == 0 else -0.12
		_mesh(chipper, _box(0.042, 0.018, 0.042), wrap_leather, Vector3(0.0, wy, 0.0), Vector3(tilt, 0.0, tilt))
	# Stepped bronze socket collar & 4 protruding collar bolts
	_mesh(chipper, _box(0.056, 0.046, 0.056), bronze, Vector3(0.0, 0.102, 0.0))
	_mesh(chipper, _box(0.060, 0.012, 0.060), gold, Vector3(0.0, 0.082, 0.0))
	for by: float in [-1.0, 1.0]:
		_mesh(chipper, _box(0.068, 0.012, 0.014), bronze, Vector3(0.0, 0.102 + by * 0.012, 0.0))
		_mesh(chipper, _box(0.014, 0.012, 0.068), bronze, Vector3(0.0, 0.102 + by * 0.012, 0.0))
	# Layered chiseled basalt-and-obsidian wedge head
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.155, -0.020)
	chipper.add_child(head)
	# Heavy rear counterweight poll
	_mesh(head, _box(0.064, 0.074, 0.052), basalt_dark, Vector3(0.0, 0.0, 0.042))
	_mesh(head, _box(0.070, 0.056, 0.036), basalt, Vector3(0.0, 0.0, 0.044))
	_mesh(head, _box(0.048, 0.048, 0.014), bronze, Vector3(0.0, 0.0, 0.069))
	# Main stepped chiseled basalt wedge housing
	_mesh(head, _box(0.060, 0.084, 0.100), basalt_dark, Vector3(0.0, 0.0, -0.025))
	_mesh(head, _box(0.066, 0.062, 0.088), basalt, Vector3(0.0, 0.0, -0.025))
	# Glossy inlaid obsidian flank armor & stepped forward taper
	_mesh(head, _box(0.070, 0.038, 0.076), obsidian, Vector3(0.0, 0.0, -0.030))
	_mesh(head, _box(0.054, 0.060, 0.052), obsidian, Vector3(0.0, 0.0, -0.088))
	_mesh(head, _box(0.050, 0.038, 0.038), basalt_dark, Vector3(0.0, 0.0, -0.118))
	# Bronze dorsal & ventral spine clamp brackets
	for sy: float in [-1.0, 1.0]:
		_mesh(head, _box(0.044, 0.014, 0.098), bronze, Vector3(0.0, sy * 0.042, -0.012))
	# Molten gold cutting edge & geometric flank rune veins (bound to `wand_glow`)
	_mesh(head, _box(0.054, 0.024, 0.028), edge, Vector3(0.0, 0.0, -0.138))
	_mesh(head, _box(0.056, 0.012, 0.022), edge, Vector3(0.0, 0.0, -0.154))
	_mesh(head, _box(0.058, 0.006, 0.014), molten_pip, Vector3(0.0, 0.0, -0.160))
	for sx: float in [-1.0, 1.0]:
		_mesh(head, _box(0.006, 0.012, 0.090), edge, Vector3(sx * 0.035, 0.0, -0.065))
		_mesh(head, _box(0.008, 0.024, 0.024), edge, Vector3(sx * 0.036, 0.0, -0.030), Vector3(PI / 4.0, 0.0, 0.0))
	# Subtle warm molten OmniLight3D on the chipper cutting edge
	_light(head, Vector3(0.0, 0.0, -0.165), "#ffbe5c", 0.28, 1.05)

	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": glow,
		"wand_pivot": tool, "wand_base_z": -0.3, "wand_glow": edge, "dagger": null, "tome": null}


## Shared Spider-Guy sleek charcoal stealth-tech ribbed sleeve, glowing electric-teal bio-circuitry seams,
## sculpted teal glove, segmented dark carbon knuckle armor plates & articulated fingers.
## `side`: -1.0 for left hand, +1.0 for right hand.
static func _build_spider_arm(parent: Node3D, side: float, curled: bool, suit: Material,
		suit_rib: Material, carbon: Material, metal: Material, glove: Material,
		glove_dark: Material, seam_mat: Material) -> void:
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	var sx_off := -side * 0.018
	# Tapered charcoal stealth-tech forearm sleeve
	_mesh(parent, _cyl(0.041, 0.056, 0.255, 12), suit, Vector3(sx_off, -0.020, 0.095), rot_z)
	# 6 precision ribbed stealth armor rings along the sleeve
	for i in 6:
		var t := float(i) / 5.0
		var r := lerpf(0.0435, 0.0565, t)
		var z := lerpf(0.002, 0.185, t)
		_mesh(parent, _cyl(r, r + 0.001, 0.014, 12), suit_rib, Vector3(sx_off * lerpf(0.6, 1.1, t), -0.020, z), rot_z)
	# Dorsal carbon forearm spine & glowing electric-teal bio-circuitry seams
	_mesh(parent, _box(0.026, 0.011, 0.185), carbon, Vector3(sx_off * 0.85, 0.026, 0.092))
	for sx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.005, 0.005, 0.195), seam_mat, Vector3(sx_off * 0.85 + sx * 0.017, 0.028, 0.088))
	_mesh(parent, _box(0.018, 0.006, 0.018), seam_mat, Vector3(sx_off * 0.65, 0.032, 0.008), Vector3(0, PI / 4.0, 0))
	# Molded carbon wrist cuff collar with glowing telemetry ring
	_mesh(parent, _cyl(0.044, 0.045, 0.030, 12), carbon, Vector3(sx_off * 0.35, -0.012, -0.024), rot_z)
	_mesh(parent, _cyl(0.0455, 0.0455, 0.006, 12), seam_mat, Vector3(sx_off * 0.35, -0.012, -0.036), rot_z)
	# Sculpted teal glove palm & grip-padded underside
	_mesh(parent, _box(0.082, 0.034, 0.096), glove, Vector3(0.0, -0.002, -0.082))
	_mesh(parent, _box(0.076, 0.012, 0.082), glove_dark, Vector3(0.0, -0.016, -0.082))
	_mesh(parent, _sphere(0.022, 8, 6), glove, Vector3(-side * 0.032, -0.004, -0.080), Vector3.ZERO, Vector3(0.9, 0.7, 1.3))
	# Dorsal carbon hand carapace with inlaid bio-circuit chevron
	_mesh(parent, _box(0.072, 0.011, 0.056), carbon, Vector3(0.0, 0.018, -0.082))
	_mesh(parent, _box(0.006, 0.005, 0.044), seam_mat, Vector3(0.0, 0.024, -0.084))
	for sx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.024, 0.005, 0.006), seam_mat,
			Vector3(sx * 0.014, 0.024, -0.094), Vector3(0.0, sx * 0.55, 0.0))
	# 4 segmented dark carbon knuckle armor plates with metallic hinge pins
	for i in 4:
		var kx := (-0.029 + float(i) * 0.0193) * (-side)
		_mesh(parent, _box(0.016, 0.014, 0.024), carbon, Vector3(kx, 0.018, -0.124), Vector3(0.22, 0.0, 0.0))
		_mesh(parent, _box(0.012, 0.005, 0.006), metal, Vector3(kx, 0.023, -0.114))
	# Articulated fingers (athletic poised open/flexed on left, tucked clear of nozzle on right)
	var lengths: Array[float] = [0.056, 0.064, 0.058, 0.046]
	for i in 4:
		var fx := (-0.029 + float(i) * 0.0193) * (-side)
		var fl := lengths[i]
		if curled:
			_mesh(parent, _box(0.016, 0.018, fl * 0.52), glove, Vector3(fx, -0.012, -0.134), Vector3(-0.68, 0.0, 0.0))
			_mesh(parent, _box(0.014, 0.010, fl * 0.28), carbon, Vector3(fx, -0.006, -0.138), Vector3(-0.68, 0.0, 0.0))
			_mesh(parent, _box(0.014, 0.016, fl * 0.44), glove_dark, Vector3(fx, -0.032, -0.144), Vector3(-1.38, 0.0, 0.0))
		else:
			var splay := (float(i) - 1.5) * 0.06 * side
			_mesh(parent, _box(0.016, 0.018, fl * 0.50), glove, Vector3(fx, 0.002, -0.140), Vector3(-0.10, splay, 0.0))
			_mesh(parent, _box(0.014, 0.008, fl * 0.24), carbon, Vector3(fx, 0.011, -0.146), Vector3(-0.10, splay, 0.0))
			_mesh(parent, _box(0.014, 0.016, fl * 0.42), glove, Vector3(fx - sin(splay) * 0.020, -0.004, -0.168), Vector3(-0.32, splay, 0.0))
			_mesh(parent, _box(0.012, 0.014, fl * 0.30), glove_dark, Vector3(fx - sin(splay) * 0.034, -0.014, -0.188), Vector3(-0.55, splay, 0.0))
	# Articulated thumb with carbon knuckle guard
	if curled:
		_mesh(parent, _box(0.019, 0.020, 0.040), glove, Vector3(-side * 0.045, -0.014, -0.098), Vector3(-0.35, side * 0.55, 0.0))
		_mesh(parent, _box(0.016, 0.018, 0.032), glove_dark, Vector3(-side * 0.038, -0.028, -0.122), Vector3(-0.75, side * 0.85, 0.0))
	else:
		_mesh(parent, _box(0.020, 0.020, 0.044), glove, Vector3(-side * 0.048, 0.0, -0.094), Vector3(0.05, side * 0.55, 0.0))
		_mesh(parent, _box(0.016, 0.010, 0.020), carbon, Vector3(-side * 0.052, 0.009, -0.096), Vector3(0.05, side * 0.55, 0.0))
		_mesh(parent, _box(0.017, 0.017, 0.036), glove_dark, Vector3(-side * 0.064, -0.004, -0.122), Vector3(-0.15, side * 0.35, 0.0))


## SPIDER-GUY: sleek charcoal stealth-tech ribbed sleeves with glowing electric-teal bio-circuitry seams,
## sculpted teal gloves with segmented carbon knuckle armor, and a precision mechanical Silk-Spinner
## (twin-spool carbon drum, brushed metallic tension brackets, glowing pressurized teal spinneret nozzle).
static func build_spiderguy(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var suit := _mat(Fighters.SPG_SUIT, 0.72, 0.14)
	var suit_rib := _mat("#1b1f26", 0.52, 0.34)
	var carbon := _mat("#161920", 0.34, 0.58)
	var metal := _mat("#7c8b99", 0.26, 0.88)
	var chrome := _mat("#bccbd8", 0.18, 0.94)
	var glove := _mat(Fighters.SPG_TEAL, 0.44, 0.12)
	var glove_dark := _mat("#148a7c", 0.60, 0.08)
	var silk_spool := _mat("#dffcf6", 0.52, 0.05)
	var circuit := _emissive_mat("#52f6e2", "#17c8b5", 1.15, 0.22, 0.15)
	var glow := _glow_mat(Fighters.SPG_TEAL, 0.22, 0.25, 2.6)
	var nozzle := _glow_mat(Fighters.SPG_TEAL, 0.16, 0.30, 2.8)

	# --- left hand: stealth-tech sleeve, bio-circuitry seams & poised silk-throwing glove ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_build_spider_arm(pivot, -1.0, false, suit, suit_rib, carbon, metal, glove, glove_dark, glow)

	# --- right hand: curled glove + precision mechanical Silk-Spinner ---
	var spinner := Node3D.new()
	spinner.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(spinner)
	_build_spider_arm(spinner, 1.0, true, suit, suit_rib, carbon, metal, glove, glove_dark, circuit)

	var mech := Node3D.new()
	mech.position = Vector3(0.0, 0.032, -0.020)
	spinner.add_child(mech)
	var rot_x := Vector3(0.0, 0.0, PI / 2.0)
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	# Carbon wrist-mount saddle & clamping straps
	_mesh(mech, _box(0.076, 0.015, 0.106), carbon, Vector3(0.0, 0.0, 0.0))
	for sz: float in [-0.032, 0.032]:
		_mesh(mech, _box(0.084, 0.012, 0.014), metal, Vector3(0.0, -0.004, sz))
	# Ribbed twin-spool carbon drum with wound luminous silk cores & chrome axles
	for sx: float in [-1.0, 1.0]:
		var cx := sx * 0.025
		_mesh(mech, _cyl(0.017, 0.017, 0.022, 12), silk_spool, Vector3(cx, 0.022, 0.006), rot_x)
		for foff: float in [-0.012, 0.012]:
			_mesh(mech, _cyl(0.025, 0.025, 0.006, 12), carbon, Vector3(cx + foff, 0.022, 0.006), rot_x)
		_mesh(mech, _cyl(0.021, 0.021, 0.004, 12), suit_rib, Vector3(cx, 0.022, 0.006), rot_x)
		_mesh(mech, _cyl(0.008, 0.008, 0.034, 8), chrome, Vector3(cx, 0.022, 0.006), rot_x)
	# Central manifold housing & pressurized teal gauge window
	_mesh(mech, _box(0.024, 0.032, 0.062), carbon, Vector3(0.0, 0.020, -0.010))
	_mesh(mech, _box(0.014, 0.008, 0.040), nozzle, Vector3(0.0, 0.037, -0.010))
	# Brushed metallic tension brackets, cross-brace & guide pulleys
	for sx: float in [-1.0, 1.0]:
		_mesh(mech, _box(0.007, 0.012, 0.076), metal, Vector3(sx * 0.038, 0.022, -0.022))
		_mesh(mech, _box(0.006, 0.010, 0.042), metal, Vector3(sx * 0.024, 0.020, -0.056), Vector3(0.0, -sx * 0.42, 0.0))
		_mesh(mech, _cyl(0.0065, 0.0065, 0.009, 8), chrome, Vector3(sx * 0.034, 0.022, -0.052), rot_x)
	_mesh(mech, _box(0.078, 0.008, 0.010), metal, Vector3(0.0, 0.034, -0.042))
	# Pressurized teal spinneret nozzle assembly (bound to `wand_glow`)
	_mesh(mech, _cyl(0.017, 0.020, 0.024, 10), metal, Vector3(0.0, 0.020, -0.052), rot_z)
	_mesh(mech, _cyl(0.014, 0.016, 0.026, 10), carbon, Vector3(0.0, 0.020, -0.072), rot_z)
	_mesh(mech, _cyl(0.010, 0.013, 0.036, 10), nozzle, Vector3(0.0, 0.020, -0.090), rot_z)
	_mesh(mech, _cyl(0.007, 0.010, 0.022, 10), nozzle, Vector3(0.0, 0.020, -0.114), rot_z)
	_mesh(mech, _torus(0.011, 0.014, 12, 6), chrome, Vector3(0.0, 0.020, -0.088), rot_z)
	for sx: float in [-1.0, 1.0]:
		_mesh(mech, _box(0.005, 0.006, 0.034), metal, Vector3(sx * 0.016, 0.020, -0.084))
	# Subtle electric-teal OmniLight3D at the spinneret tip
	_light(mech, Vector3(0.0, 0.024, -0.122), "#34f0da", 0.24, 1.05)

	return {"root": root, "pivot": pivot, "base_z": -0.3, "glow": glow,
		"wand_pivot": spinner, "wand_base_z": -0.3, "wand_glow": nozzle, "dagger": null, "tome": null}


## Shared Master Captain Guy heavy futuristic slate-ceramic & white-trimmed armored gauntlet
## with beveled vambrace plates, forearm status vents & glowing amber visor-accent pips.
## `side`: -1.0 for left arm, +1.0 for right arm.
static func _build_captain_gauntlet(parent: Node3D, side: float, armor: Material, armor_dark: Material,
		trim: Material, gun_mid: Material, amber_pip: Material) -> void:
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	var sx_off := -side * 0.018
	# Armored dark under-sleeve & mechanical wrist ring
	_mesh(parent, _cyl(0.052, 0.064, 0.250, 12), armor_dark, Vector3(sx_off, -0.030, 0.095), rot_z)
	_mesh(parent, _cyl(0.056, 0.056, 0.024, 10), gun_mid, Vector3(sx_off * 0.4, -0.016, -0.028), rot_z)
	# Heavy beveled slate-ceramic forearm vambrace plates
	_mesh(parent, _box(0.094, 0.030, 0.196), armor, Vector3(sx_off, 0.020, 0.092))
	for sx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.032, 0.056, 0.188), armor,
			Vector3(sx_off + sx * 0.054, -0.008, 0.092), Vector3(0.0, 0.0, -sx * 0.36))
	# Crisp white-ceramic dorsal trim stripe & front cuff collar trim
	_mesh(parent, _box(0.032, 0.009, 0.172), trim, Vector3(sx_off, 0.038, 0.094))
	_mesh(parent, _box(0.106, 0.014, 0.026), trim, Vector3(sx_off * 0.7, 0.030, -0.002))
	# Forearm status vents & amber visor-accent pips on outer flank
	for i in 3:
		var vz := 0.028 + float(i) * 0.034
		_mesh(parent, _box(0.012, 0.014, 0.018), armor_dark, Vector3(sx_off + side * 0.066, 0.006, vz), Vector3(0.35, 0.0, 0.0))
	_mesh(parent, _box(0.014, 0.008, 0.036), armor_dark, Vector3(sx_off + side * 0.044, 0.036, 0.036))
	for i in 2:
		_mesh(parent, _box(0.008, 0.006, 0.010), amber_pip, Vector3(sx_off + side * 0.044, 0.040, 0.027 + float(i) * 0.018))
	# Heavy beveled ceramic gauntlet hand & articulated armored fingers
	_mesh(parent, _box(0.094, 0.044, 0.102), armor_dark, Vector3(0.0, -0.002, -0.072))
	_mesh(parent, _box(0.088, 0.018, 0.074), armor, Vector3(0.0, 0.022, -0.074))
	_mesh(parent, _box(0.048, 0.007, 0.042), trim, Vector3(0.0, 0.032, -0.070))
	_mesh(parent, _box(0.014, 0.007, 0.008), amber_pip, Vector3(0.0, 0.033, -0.098))
	_mesh(parent, _box(0.094, 0.018, 0.026), gun_mid, Vector3(0.0, 0.014, -0.118))
	for i in 4:
		var fx := (-0.030 + float(i) * 0.020) * (-side)
		_mesh(parent, _box(0.017, 0.022, 0.038), armor, Vector3(fx, 0.016, -0.130), Vector3(0.55, 0.0, 0.0))
		_mesh(parent, _box(0.015, 0.018, 0.030), armor_dark, Vector3(fx, 0.018, -0.146), Vector3(1.25, 0.0, 0.0))
	_mesh(parent, _box(0.024, 0.024, 0.046), armor, Vector3(-side * 0.048, 0.012, -0.088), Vector3(0.18, side * 0.48, 0.0))


## MASTER CAPTAIN GUY: heavy futuristic slate-ceramic & white-trimmed armored gauntlets with forearm
## status vents & amber visor pips; Tactical Burst Carbine (left) with holographic optic & slotted muzzle
## brake, and sleek split-rail Arc Pistol (right) with glowing cyan capacitor cells & emitter.
static func build_captain(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var armor := _mat(Fighters.CAP_ARMOR, 0.38, 0.42)
	var armor_dark := _mat("#2b3139", 0.48, 0.54)
	var trim := _mat(Fighters.CAP_TRIM, 0.34, 0.14)
	var gun_dark := _mat("#22262d", 0.40, 0.74)
	var gun_mid := _mat("#444d58", 0.30, 0.84)
	var steel := _mat("#8f9ba9", 0.22, 0.92)
	var amber_pip := _emissive_mat(Fighters.CAP_VISOR, "#ff6a00", 1.5, 0.18, 0.1)
	var cyan_cell := _emissive_mat("#9ce5ff", "#2ebfff", 1.45, 0.16, 0.1)
	var glow := _glow_mat(Fighters.CAP_VISOR, 0.20, 0.25, 2.8)
	var emitter := _glow_mat("#7fd4ff", 0.16, 0.22, 2.8)
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)

	# --- left hand: armored gauntlet + Tactical Burst Carbine ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.2, -0.27, -0.32)
	root.add_child(pivot)
	_build_captain_gauntlet(pivot, -1.0, armor, armor_dark, trim, gun_mid, amber_pip)

	var carbine := Node3D.new()
	carbine.position = Vector3(0.048, 0.062, -0.155)
	pivot.add_child(carbine)
	# Beveled dual-tone receiver (dark chassis + slate-ceramic upper shroud + white flank panels)
	_mesh(carbine, _box(0.056, 0.048, 0.285), gun_dark, Vector3(0.0, -0.012, 0.0))
	_mesh(carbine, _box(0.066, 0.044, 0.276), armor, Vector3(0.0, 0.018, -0.004))
	_mesh(carbine, _box(0.052, 0.016, 0.272), gun_mid, Vector3(0.0, 0.042, -0.004))
	for sx: float in [-1.0, 1.0]:
		_mesh(carbine, _box(0.008, 0.022, 0.165), trim, Vector3(sx * 0.034, 0.020, 0.010))
	# Ejection port & charging handle
	_mesh(carbine, _box(0.006, 0.014, 0.048), gun_dark, Vector3(0.035, 0.022, -0.042))
	_mesh(carbine, _box(0.020, 0.009, 0.010), steel, Vector3(-0.040, 0.026, -0.065))
	# Grip & trigger guard
	_mesh(carbine, _box(0.034, 0.088, 0.044), armor_dark, Vector3(0.0, -0.058, 0.072), Vector3(0.24, 0.0, 0.0))
	_mesh(carbine, _box(0.022, 0.007, 0.058), gun_dark, Vector3(0.0, -0.056, 0.030))
	# Stock, buffer tube & contoured cheek rest
	_mesh(carbine, _cyl(0.017, 0.017, 0.135, 10), gun_mid, Vector3(0.0, 0.008, 0.185), rot_z)
	_mesh(carbine, _box(0.044, 0.076, 0.125), gun_dark, Vector3(0.0, -0.010, 0.215))
	_mesh(carbine, _box(0.048, 0.022, 0.095), armor, Vector3(0.0, 0.030, 0.205))
	_mesh(carbine, _box(0.050, 0.007, 0.082), trim, Vector3(0.0, 0.042, 0.205))
	# Angled tactical magazine & magwell
	_mesh(carbine, _box(0.046, 0.032, 0.058), gun_dark, Vector3(0.0, -0.042, -0.056))
	_mesh(carbine, _box(0.034, 0.104, 0.046), gun_mid, Vector3(0.0, -0.092, -0.072), Vector3(-0.24, 0.0, 0.0))
	_mesh(carbine, _box(0.038, 0.014, 0.050), armor_dark, Vector3(0.0, -0.140, -0.084), Vector3(-0.24, 0.0, 0.0))
	# Vented barrel shroud & inner rifled barrel
	_mesh(carbine, _cyl(0.012, 0.012, 0.235, 10), steel, Vector3(0.0, 0.016, -0.225), rot_z)
	_mesh(carbine, _box(0.050, 0.050, 0.168), gun_dark, Vector3(0.0, 0.014, -0.202))
	_mesh(carbine, _box(0.038, 0.012, 0.160), armor, Vector3(0.0, 0.040, -0.202))
	_mesh(carbine, _box(0.038, 0.012, 0.154), armor, Vector3(0.0, -0.014, -0.202))
	for i in 4:
		var vz := -0.145 - float(i) * 0.036
		for sx: float in [-1.0, 1.0]:
			_mesh(carbine, _box(0.006, 0.016, 0.020), gun_mid, Vector3(sx * 0.026, 0.014, vz))
	# Top Picatinny rail with machined cross-lug notches
	_mesh(carbine, _box(0.026, 0.008, 0.340), gun_mid, Vector3(0.0, 0.051, -0.095))
	for i in 10:
		_mesh(carbine, _box(0.030, 0.005, 0.012), gun_dark, Vector3(0.0, 0.055, 0.060 - float(i) * 0.034))
	# Holographic amber optic sight frame & glowing reticle
	var optic := Node3D.new()
	optic.position = Vector3(0.0, 0.062, 0.005)
	carbine.add_child(optic)
	_mesh(optic, _box(0.044, 0.012, 0.068), gun_dark, Vector3(0.0, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_mesh(optic, _box(0.007, 0.036, 0.048), gun_dark, Vector3(sx * 0.020, 0.022, 0.0))
		_mesh(optic, _box(0.005, 0.014, 0.034), trim, Vector3(sx * 0.024, 0.022, 0.0))
	_mesh(optic, _box(0.044, 0.007, 0.042), gun_dark, Vector3(0.0, 0.041, 0.0))
	_mesh(optic, _box(0.005, 0.005, 0.003), amber_pip, Vector3(0.0, 0.022, -0.004))
	for sx: float in [-1.0, 1.0]:
		_mesh(optic, _box(0.007, 0.002, 0.002), amber_pip, Vector3(sx * 0.010, 0.022, -0.004))
	# Slotted muzzle brake with glowing amber muzzle (bound to `glow`)
	_mesh(carbine, _box(0.032, 0.032, 0.056), gun_dark, Vector3(0.0, 0.016, -0.322))
	for sz: float in [-0.308, -0.326]:
		_mesh(carbine, _box(0.035, 0.014, 0.009), glow, Vector3(0.0, 0.016, sz))
	_mesh(carbine, _cyl(0.016, 0.016, 0.018, 10), glow, Vector3(0.0, 0.016, -0.354), rot_z)

	# --- right hand: armored gauntlet + sleek Arc Pistol ---
	var pistol := Node3D.new()
	pistol.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(pistol)
	_build_captain_gauntlet(pistol, 1.0, armor, armor_dark, trim, gun_mid, amber_pip)

	var arc_gun := Node3D.new()
	arc_gun.position = Vector3(0.0, 0.052, -0.135)
	pistol.add_child(arc_gun)
	# Ergonomic grip & trigger guard
	_mesh(arc_gun, _box(0.034, 0.088, 0.046), armor_dark, Vector3(0.0, -0.046, 0.054), Vector3(0.24, 0.0, 0.0))
	_mesh(arc_gun, _box(0.036, 0.068, 0.012), trim, Vector3(0.0, -0.044, 0.075), Vector3(0.24, 0.0, 0.0))
	_mesh(arc_gun, _box(0.020, 0.007, 0.048), gun_dark, Vector3(0.0, -0.046, 0.016))
	# Sleek chamfered slide receiver & rear amber iron-sight pips
	_mesh(arc_gun, _box(0.050, 0.056, 0.132), armor, Vector3(0.0, 0.006, 0.018))
	_mesh(arc_gun, _box(0.046, 0.018, 0.106), trim, Vector3(0.0, 0.038, 0.024))
	for sx: float in [-1.0, 1.0]:
		_mesh(arc_gun, _box(0.006, 0.006, 0.006), amber_pip, Vector3(sx * 0.012, 0.049, 0.072))
	# Split dark-steel plasma rails (upper & lower rails framing an open plasma channel)
	for sy: float in [-1.0, 1.0]:
		_mesh(arc_gun, _box(0.038, 0.016, 0.118), gun_dark, Vector3(0.0, 0.006 + sy * 0.022, -0.078))
		_mesh(arc_gun, _box(0.022, 0.006, 0.112), steel, Vector3(0.0, 0.006 + sy * 0.013, -0.078))
	_mesh(arc_gun, _box(0.048, 0.050, 0.018), gun_mid, Vector3(0.0, 0.006, -0.046))
	# Glowing cyan capacitor cells in dark-steel side cages & dorsal charge pips
	for sx: float in [-1.0, 1.0]:
		_mesh(arc_gun, _cyl(0.010, 0.010, 0.074, 8), cyan_cell, Vector3(sx * 0.028, 0.006, -0.018), rot_z)
		for cz: float in [-0.044, 0.008]:
			_mesh(arc_gun, _box(0.012, 0.026, 0.012), gun_dark, Vector3(sx * 0.028, 0.006, cz))
	for i in 3:
		_mesh(arc_gun, _box(0.018, 0.005, 0.010), cyan_cell, Vector3(0.0, 0.048, 0.010 - float(i) * 0.018))
	# Central plasma acceleration core & charging barrel emitter (bound to `wand_glow`)
	_mesh(arc_gun, _cyl(0.007, 0.007, 0.115, 8), emitter, Vector3(0.0, 0.006, -0.078), rot_z)
	_mesh(arc_gun, _cyl(0.018, 0.024, 0.040, 10), emitter, Vector3(0.0, 0.006, -0.132), rot_z)
	_mesh(arc_gun, _torus(0.020, 0.024, 12, 6), steel, Vector3(0.0, 0.006, -0.126), rot_z)
	# Subtle cyan OmniLight3D on the arc emitter
	_light(arc_gun, Vector3(0.0, 0.008, -0.150), "#76d6ff", 0.28, 1.10)

	return {"root": root, "pivot": pivot, "base_z": -0.32, "glow": glow,
		"wand_pivot": pistol, "wand_base_z": -0.3, "wand_glow": emitter, "dagger": null, "tome": null}


## Shared Bender layered slate-teal martial arts robe with gold-trimmed flared cuff,
## crisscross linen forearm wraps with bronze clasp, and sculpted open/cupped martial hand.
## `side`: -1.0 for left hand, +1.0 for right focus hand.
static func _build_bender_arm(parent: Node3D, side: float, open_pose: bool, robe: Material,
		robe_dark: Material, gold: Material, bronze: Material, wrap: Material,
		wrap_shade: Material, skin: Material, skin_shade: Material,
		palm_glow: Material, chi_pip: Material) -> void:
	var rot_z := Vector3(-PI / 2.0, 0.0, 0.0)
	var sx_off := -side * 0.020
	# Layered slate-teal martial arts robe sleeve & gold-trimmed flared bell cuff
	_mesh(parent, _cyl(0.056, 0.078, 0.215, 12), robe, Vector3(sx_off, -0.022, 0.132), rot_z)
	_mesh(parent, _cyl(0.072, 0.058, 0.068, 12), robe, Vector3(sx_off * 0.75, -0.017, 0.036), rot_z)
	_mesh(parent, _cyl(0.058, 0.046, 0.056, 10), robe_dark, Vector3(sx_off * 0.75, -0.017, 0.028), rot_z)
	_mesh(parent, _cyl(0.0745, 0.0715, 0.013, 12), gold, Vector3(sx_off * 0.72, -0.017, 0.008), rot_z)
	_mesh(parent, _cyl(0.065, 0.063, 0.008, 12), gold, Vector3(sx_off * 0.80, -0.019, 0.056), rot_z)
	for k in 4:
		var ang := float(k) * PI * 0.5 + PI * 0.25
		_mesh(parent, _box(0.011, 0.011, 0.011), gold,
			Vector3(sx_off * 0.72 + cos(ang) * 0.068, -0.017 + sin(ang) * 0.068, 0.028),
			Vector3(0.0, 0.0, ang))
	# Layered crisscross linen forearm wraps with bronze clasp
	for i in 5:
		var wz := 0.018 - float(i) * 0.017
		var rad := 0.045 - float(i) * 0.0012
		var mat_w := wrap if i % 2 == 0 else wrap_shade
		var tilt := 0.18 if i % 2 == 0 else -0.18
		_mesh(parent, _cyl(rad, rad + 0.001, 0.022, 10), mat_w,
			Vector3(sx_off * lerpf(0.55, 0.10, float(i) / 4.0), -0.012, wz),
			Vector3(-PI / 2.0 + tilt * 0.35, 0.0, tilt))
	# Diagonal crisscross wrap ribbons across top of wrist
	for sx: float in [-1.0, 1.0]:
		_mesh(parent, _box(0.016, 0.007, 0.072), wrap,
			Vector3(sx_off * 0.25, 0.028, -0.018), Vector3(0.0, sx * 0.52, 0.0))
	# Hammered bronze wrist clasp & twin studs on outer forearm
	_mesh(parent, _box(0.012, 0.022, 0.036), bronze, Vector3(sx_off * 0.30 + side * 0.042, -0.004, -0.016))
	for sz: float in [-0.010, 0.010]:
		_mesh(parent, _box(0.015, 0.008, 0.008), gold, Vector3(sx_off * 0.30 + side * 0.043, -0.004, -0.016 + sz))
	# Sculpted wrist, palm, thenar pad & knuckle ridge
	_mesh(parent, _cyl(0.033, 0.038, 0.044, 10), skin_shade, Vector3(0.0, -0.006, -0.056), rot_z)
	_mesh(parent, _box(0.086, 0.034, 0.098), skin, Vector3(0.0, -0.002, -0.096))
	_mesh(parent, _sphere(0.024, 8, 6), skin, Vector3(-side * 0.032, 0.002, -0.088), Vector3.ZERO, Vector3(0.95, 0.72, 1.25))
	_mesh(parent, _cyl(0.016, 0.016, 0.084, 8), skin_shade, Vector3(0.0, 0.002, -0.142), Vector3(0.0, 0.0, PI / 2.0))
	# Articulated open/cupped fingers
	var lengths: Array[float] = [0.064, 0.072, 0.066, 0.052]
	for i in 4:
		var fx := (-0.030 + float(i) * 0.020) * (-side)
		var fl := lengths[i]
		var splay := (float(i) - 1.5) * 0.075 * side
		if open_pose:
			# Poised open martial fingers (3 joints)
			_mesh(parent, _box(0.016, 0.018, fl * 0.48), skin, Vector3(fx, 0.002, -0.156), Vector3(0.06, splay, 0.0))
			_mesh(parent, _box(0.014, 0.016, fl * 0.38), skin, Vector3(fx - sin(splay) * 0.022, 0.005, -0.184), Vector3(0.16, splay, 0.0))
			_mesh(parent, _box(0.012, 0.014, fl * 0.28), skin_shade, Vector3(fx - sin(splay) * 0.038, 0.010, -0.204), Vector3(0.28, splay, 0.0))
		else:
			# Gracefully cupped focus fingers framing the orbiting elemental foci
			_mesh(parent, _box(0.016, 0.018, fl * 0.48), skin, Vector3(fx, 0.006, -0.154), Vector3(0.32, splay, 0.0))
			_mesh(parent, _box(0.014, 0.016, fl * 0.38), skin_shade, Vector3(fx - sin(splay) * 0.018, 0.022, -0.178), Vector3(0.72, splay, 0.0))
	# Articulated opposable thumb
	if open_pose:
		_mesh(parent, _box(0.020, 0.020, 0.044), skin, Vector3(-side * 0.050, 0.002, -0.104), Vector3(0.08, side * 0.62, 0.0))
		_mesh(parent, _box(0.017, 0.017, 0.034), skin_shade, Vector3(-side * 0.070, 0.006, -0.128), Vector3(0.18, side * 0.40, 0.0))
	else:
		_mesh(parent, _box(0.020, 0.020, 0.044), skin, Vector3(-side * 0.048, 0.008, -0.102), Vector3(0.26, side * 0.52, 0.0))
		_mesh(parent, _box(0.017, 0.017, 0.032), skin_shade, Vector3(-side * 0.058, 0.022, -0.128), Vector3(0.58, side * 0.35, 0.0))
	# Glowing elemental runic palm sigil on upper palm/dorsal surface
	_mesh(parent, _box(0.042, 0.005, 0.042), bronze, Vector3(0.0, 0.016, -0.098), Vector3(0.0, PI / 4.0, 0.0))
	_mesh(parent, _box(0.032, 0.006, 0.032), palm_glow, Vector3(0.0, 0.017, -0.098), Vector3(0.0, PI / 4.0, 0.0))
	_mesh(parent, _box(0.068, 0.005, 0.009), palm_glow, Vector3(0.0, 0.017, -0.098))
	_mesh(parent, _box(0.009, 0.005, 0.056), palm_glow, Vector3(0.0, 0.017, -0.098))
	_mesh(parent, _box(0.014, 0.007, 0.014), chi_pip, Vector3(0.0, 0.018, -0.098), Vector3(0.0, PI / 4.0, 0.0))


## The Bender: layered slate-teal martial robes with gold-trimmed flared cuffs, crisscross linen
## forearm wraps with bronze clasps, sculpted palms with glowing elemental runic sigils, and
## a right focus hand cradling a multi-faceted crystal core orbited by 4 sculpted elemental foci.
static func build_bender(cam: Node3D) -> Dictionary:
	var root := Node3D.new()
	cam.add_child(root)
	var robe := _mat("#2a5e67", 0.88, 0.04)
	var robe_dark := _mat("#16373e", 0.94, 0.0)
	var gold := _mat("#e0b34c", 0.26, 0.88)
	var bronze := _mat("#a87338", 0.34, 0.84)
	var wrap := _mat("#dcd1b8", 0.94, 0.0)
	var wrap_shade := _mat("#bfb294", 0.96, 0.0)
	var skin := _mat("#cb936c", 0.72, 0.0)
	var skin_shade := _mat("#b37b56", 0.78, 0.0)
	var glow := _glow_mat("#d4f6ee", 0.22, 0.20, 2.5)
	var chi_pip := _emissive_mat("#c2f7ea", "#4fd8c6", 0.95, 0.20, 0.1)
	var core := _glow_mat("#fff6e0", 0.14, 0.15, 2.8)
	var core_heart := _emissive_mat("#fffaf0", "#ffe0a6", 1.35, 0.12, 0.0)

	# --- left hand: martial open palm with glowing elemental runic sigil ---
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.24, -0.26, -0.3)
	root.add_child(pivot)
	_build_bender_arm(pivot, -1.0, true, robe, robe_dark, gold, bronze, wrap, wrap_shade, skin, skin_shade, glow, chi_pip)

	# --- right hand: focus hand cradling crystal core + 4 sculpted elemental foci ---
	var focus := Node3D.new()
	focus.position = Vector3(0.23, -0.27, -0.3)
	root.add_child(focus)
	_build_bender_arm(focus, 1.0, false, robe, robe_dark, gold, bronze, wrap, wrap_shade, skin, skin_shade, core, chi_pip)

	var center := Vector3(0.0, 0.095, -0.115)
	# Hovering multi-faceted crystal core (bound to `wand_glow`) + inner heart + fine gold halo
	_mesh(focus, _cyl(0.001, 0.017, 0.026, 6), core, center + Vector3(0.0, 0.013, 0.0))
	_mesh(focus, _cyl(0.017, 0.001, 0.026, 6), core, center + Vector3(0.0, -0.013, 0.0))
	_mesh(focus, _sphere(0.009, 6, 3), core_heart, center)
	_mesh(focus, _torus(0.023, 0.026, 14, 6), gold, center, Vector3(0.55, 0.35, 0.20))
	# Subtle OmniLight3D illuminating the focus hand and sculpted elemental foci
	_light(focus, center, "#dff5ee", 0.20, 1.10)

	# 4 distinct sculpted elemental foci bound to `orbs` (stone, rime, cinder, gust)
	var orbs := {}
	var k := 0
	for e: String in ["stone", "rime", "cinder", "gust"]:
		var rough := 0.18 if e == "rime" else (0.22 if e == "cinder" else (0.24 if e == "gust" else 0.55))
		var om := _glow_mat(Fighters.ELEM_COLOR[e], rough, 0.12 if e != "stone" else 0.05)
		om.emission = Color(Fighters.ELEM_COLOR[e]) * 0.25
		var a := float(k) * TAU / 4.0 + 0.45
		var elem_node := Node3D.new()
		elem_node.position = center + Vector3(cos(a) * 0.058, sin(a * 2.0) * 0.009, sin(a) * 0.058)
		focus.add_child(elem_node)
		if e == "stone":
			# Faceted rock octahedron with angled chiseled mineral facet
			_mesh(elem_node, _cyl(0.002, 0.018, 0.019, 4), om, Vector3(0.0, 0.0095, 0.0), Vector3(0.0, PI / 4.0, 0.0))
			_mesh(elem_node, _cyl(0.018, 0.002, 0.019, 4), om, Vector3(0.0, -0.0095, 0.0), Vector3(0.0, PI / 4.0, 0.0))
			_mesh(elem_node, _box(0.018, 0.018, 0.018), om, Vector3.ZERO, Vector3(0.55, 0.75, 0.40))
		elif e == "rime":
			# Jagged ice crystal prism with tapered hex tips & side crystal splinters
			_mesh(elem_node, _cyl(0.009, 0.010, 0.024, 6), om, Vector3.ZERO, Vector3(0.18, 0.0, -0.15))
			_mesh(elem_node, _cyl(0.001, 0.009, 0.015, 6), om, Vector3(0.003, 0.019, 0.003), Vector3(0.18, 0.0, -0.15))
			_mesh(elem_node, _cyl(0.010, 0.001, 0.014, 6), om, Vector3(-0.003, -0.018, -0.003), Vector3(0.18, 0.0, -0.15))
			_mesh(elem_node, _cyl(0.001, 0.006, 0.020, 5), om, Vector3(0.011, 0.004, -0.004), Vector3(-0.25, 0.0, -0.68))
			_mesh(elem_node, _cyl(0.001, 0.005, 0.017, 5), om, Vector3(-0.010, 0.002, 0.006), Vector3(0.35, 0.0, 0.62))
		elif e == "cinder":
			# Blazing faceted ember shard with flaring flame fins
			_mesh(elem_node, _cyl(0.001, 0.013, 0.032, 5), om, Vector3(0.0, 0.006, 0.0), Vector3(-0.12, 0.20, 0.14))
			_mesh(elem_node, _cyl(0.013, 0.002, 0.014, 5), om, Vector3(0.0, -0.015, 0.0), Vector3(-0.12, 0.20, 0.14))
			_mesh(elem_node, _box(0.008, 0.022, 0.008), om, Vector3(0.009, 0.004, -0.005), Vector3(0.30, 0.45, -0.45))
			_mesh(elem_node, _box(0.007, 0.019, 0.007), om, Vector3(-0.009, 0.002, 0.006), Vector3(-0.28, -0.40, 0.50))
		else:
			# Sleek glowing wind torus ring with nested inner eddy swirl
			_mesh(elem_node, _torus(0.013, 0.019, 16, 8), om, Vector3.ZERO, Vector3(0.65, 0.35, -0.25))
			_mesh(elem_node, _torus(0.007, 0.010, 12, 6), om, Vector3.ZERO, Vector3(-0.55, 0.85, 0.45))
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


static func _light(parent: Node3D, at: Vector3, c: String, energy := 0.6, rng := 1.1, atten := 1.8) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(c)
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = atten
	l.shadow_enabled = false
	parent.add_child(l)
	return l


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

extends Node
## One player's heads-up display: crosshair, drag compass, move name, float meter, hurt flash,
## your damage % and stocks, the opponent's, and the big banner (3, 2, 1, FIGHT!, KO!…).
## Single player: one HUD on the main screen. Split screen: one inside each half.

const WHITE := Color(1, 1, 1)
const EMBER := Color("#ff9a3c")    # specials glow orange
const SKY := Color("#9fdcff")      # air moves read sky-blue
const GOLD := Color("#ffcf4a")
const BARRIER_BLUE := Color("#8fd8ff")

var compass: Control
var arrows := {}
var atk_name: Label
var float_label: Label
var hunch_label: Label
var barrier_label: Label        # MASTER CAPTAIN GUY's BARRIER bar (only shown when you play him)
var hurt: ColorRect
var stocks_label: Label
var opp_label: Label
var tag_label: Label
var banner: Label
var _banner_t := 0.0
var _scale := 1.0


static func label(size: int, color := WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Build into `layer` (a CanvasLayer). `tag` = "" for single player, "P1"/"P2" in split screen.
## `small` shrinks the big text for a half-height split-screen view.
func build(layer: CanvasLayer, tag := "", small := false) -> void:
	_scale = 0.7 if small else 1.0
	var cross := label(22, Color(1, 1, 1, 0.8))   # crosshair
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(cross)

	# the drag compass: just a faint arrow toward the picked direction (the camera keeps moving)
	compass = Control.new()
	compass.set_anchors_preset(Control.PRESET_CENTER)
	compass.size = Vector2(110, 110)
	compass.position = -compass.size / 2
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.modulate.a = 0.0
	layer.add_child(compass)
	var arrow_at := {"up": Vector2(55, 7), "down": Vector2(55, 103), "left": Vector2(7, 55), "right": Vector2(103, 55)}
	var glyph := {"up": "▲", "down": "▼", "left": "◀", "right": "▶"}
	for dir: String in arrow_at:
		var a := label(18)
		a.text = glyph[dir]
		a.size = Vector2(24, 24)
		a.position = arrow_at[dir] - a.size / 2
		a.pivot_offset = a.size / 2
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		a.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		compass.add_child(a)
		arrows[dir] = a

	atk_name = label(14)
	atk_name.set_anchors_preset(Control.PRESET_CENTER)
	atk_name.size = Vector2(700, 24)
	atk_name.position = Vector2(-350, 62 if small else 70)
	atk_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atk_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	atk_name.add_theme_constant_override("shadow_outline_size", 4)
	atk_name.modulate.a = 0.0
	layer.add_child(atk_name)

	float_label = label(13, Color("#c9b8ff"))   # Wizard float meter
	float_label.set_anchors_preset(Control.PRESET_CENTER)
	float_label.size = Vector2(300, 20)
	float_label.position = Vector2(-150, 84 if small else 96)
	float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	float_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	float_label.add_theme_constant_override("shadow_outline_size", 4)
	float_label.modulate.a = 0.0
	layer.add_child(float_label)

	hunch_label = label(20, Color("#5ff0dc"), 4)   # SPIDER-GUY's HUNCH tell
	hunch_label.set_anchors_preset(Control.PRESET_CENTER)
	hunch_label.size = Vector2(200, 26)
	hunch_label.position = Vector2(-100, -44)
	hunch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hunch_label.text = "!   HUNCH   !"
	hunch_label.modulate.a = 0.0
	layer.add_child(hunch_label)

	hurt = ColorRect.new()     # red flash when you get hit
	hurt.color = Color(0.85, 0.05, 0.05)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt.modulate.a = 0.0
	layer.add_child(hurt)

	stocks_label = label(roundi(34 * _scale), WHITE, 8)   # your damage % and stocks, bottom-left
	stocks_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stocks_label.position = Vector2(24, -70 * _scale)
	layer.add_child(stocks_label)

	barrier_label = label(roundi(20 * _scale), BARRIER_BLUE, 6)   # BARRIER ▮▮▮▮▮▮▯▯▯▯ 18, just above your %
	barrier_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	barrier_label.position = Vector2(24, -104 * _scale)
	barrier_label.visible = false
	layer.add_child(barrier_label)

	opp_label = label(20, WHITE, 6)        # the opponent's, top-right
	opp_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	opp_label.size = Vector2(320, 30)
	opp_label.position = Vector2(-344, 14)
	opp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(opp_label)

	tag_label = label(roundi(26 * _scale), GOLD, 6)        # "P1" / "P2" in split screen
	tag_label.position = Vector2(18, 10)
	tag_label.text = tag
	tag_label.visible = tag != ""
	layer.add_child(tag_label)

	banner = label(roundi(72 * _scale), GOLD)   # countdown, FIGHT!, KO!, RING OUT…
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.anchor_top = 0.28
	banner.anchor_bottom = 0.28
	banner.offset_bottom = 100 * _scale
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_shadow_color", Color("#a2410f"))
	banner.add_theme_constant_override("shadow_offset_y", 4)
	banner.add_theme_constant_override("shadow_offset_x", 0)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	banner.add_theme_constant_override("outline_size", 6)
	banner.modulate.a = 0.0
	layer.add_child(banner)


func flash(text: String) -> void:
	banner.text = text
	banner.modulate.a = 1.0
	_banner_t = 1.2


func hurt_flash(special: bool) -> void:
	hurt.modulate.a = 0.55 if special else 0.35
	hurt.create_tween().tween_property(hurt, "modulate:a", 0.0, 0.4)


## Damage colour heats up white → yellow → orange → red as it climbs.
static func heat_color(dmg: float) -> Color:
	var t := minf(1.0, dmg / 150.0)
	return Color(1.0, (255.0 - 170.0 * t) / 255.0, (255.0 - 235.0 * minf(1.0, t * 1.6)) / 255.0)


func update_stocks(me: Body, opp_name: String, opp: Body) -> void:
	stocks_label.text = "%d%%   %s" % [roundi(me.damage), "● ".repeat(me.stocks).strip_edges()]
	stocks_label.add_theme_color_override("font_color", heat_color(me.damage))
	opp_label.text = "%s %d%%   %s" % [opp_name, roundi(opp.damage), "● ".repeat(opp.stocks).strip_edges()]
	if opp.armored:                                # a CAPTAIN opponent: how much BARRIER he has left
		opp_label.text += "   ◈ %d" % roundi(opp.barrier)
	barrier_label.visible = me.armored
	if me.armored:                                 # your BARRIER: 10 cells, the points, and when it's coming back
		var n := ceili(me.barrier / Kit.BARRIER_MAX * 10.0)
		barrier_label.text = "BARRIER  " + "▮".repeat(n) + "▯".repeat(10 - n) + "  %d" % roundi(me.barrier)
		if me.barrier <= 0.0:
			barrier_label.text += "  BROKEN"
		elif me.barrier_wait <= 0.0 and me.barrier < Kit.BARRIER_MAX:
			barrier_label.text += "  recharging"
		barrier_label.add_theme_color_override("font_color", BARRIER_BLUE if me.barrier > 0.0 else Color("#ff8a6a"))


## Per frame: compass, move name, float meter, banner fade.
func update(dt: float, player: Node, projectiles: Node, hide_banner := false) -> void:
	if _banner_t > 0.0:
		_banner_t -= dt
		if _banner_t <= 0.0:
			banner.create_tween().tween_property(banner, "modulate:a", 0.0, 0.15)
	if hide_banner:
		banner.modulate.a = 0.0
	var aim: Dictionary = player.aim
	var on: bool = aim.active
	compass.modulate.a = move_toward(compass.modulate.a, 1.0 if on else 0.0, dt / 0.12)
	var tint := EMBER if aim.kind == "special" else WHITE
	for dir: String in arrows:
		var a: Label = arrows[dir]
		var sel: bool = on and aim.dir == dir
		a.add_theme_color_override("font_color", tint)
		a.modulate.a = move_toward(a.modulate.a, 0.75 if sel else 0.0, dt / 0.08)
		a.scale = Vector2.ONE * (1.15 if sel else 1.0)
	# the move's name: live while aiming (changes if you jump or land), held briefly after you swing
	var kind: String = player.aim_kind() if on else player.swing.kind
	var dir_now: String = aim.dir if on else player.swing.dir
	if on or player.name_hold > 0.0:
		var mv := Combat.move(player.fighter, kind, dir_now)
		atk_name.text = Combat.move_name(kind, dir_now, player.fighter) + ("   (coming in %s)" % mv.todo if mv.has("todo") else "")
		atk_name.add_theme_color_override("font_color", SKY if Combat.is_air(kind) else WHITE)
	var holding: bool = not on and projectiles.holding(player.b)
	if holding:                                   # you've got them: say how to throw
		atk_name.text = "HOLDING!   special + drag to throw" if player.device != "pad" else "HOLDING!   LT + flick to throw"
		atk_name.add_theme_color_override("font_color", Color("#d9c2ff"))
	atk_name.modulate.a = move_toward(atk_name.modulate.a,
		0.9 if holding else (0.6 if (on or player.name_hold > 0.0) else 0.0), dt / 0.15)
	# FLOAT ▮▮▮▮▮▮▮▯▯▯: while the Wizard is in the air and has started using his float
	var pb: Body = player.b
	var show: bool = player.fighter == "wizard" and not pb.grounded \
		and (pb.floating or pb.float_left < Tune.FLOAT_TIME)
	if show:
		var n := ceili(pb.float_left / Tune.FLOAT_TIME * 10.0)
		float_label.text = "FLOAT  " + "▮".repeat(n) + "▯".repeat(10 - n)
	var strong: bool = pb.floating
	# The Bender: RIME ▮▮▯ while a dart chain is going, and which recoveries are left in the air.
	# Anyone: ROOTED (a Bender's root) with how to break it.
	var parts: Array = []
	if pb.root_t > 0.0:
		parts.append("ROOTED · jump to break")
		strong = true
	if pb.web_t > 0.0:
		parts.append("WEBBED · slowed")
		strong = true
	if player.fighter == "spiderguy":
		if pb.cling_t > 0.0:
			parts.append("CLINGING · jump to leap off")
			strong = true
		if not pb.grounded:
			parts.append("ZIP %s  SWING %s  CLING %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●",
				"●".repeat(Kit.CLING_MAX - pb.clings) + "○".repeat(pb.clings)])
		if pb.hunch_cd > 0.0:
			parts.append("HUNCH %.0fs" % ceilf(pb.hunch_cd))
	# HUNCH tell: a small teal "! !" just above the crosshair while a hit is about to land (never covers the view)
	var cue: bool = player.fighter == "spiderguy" and pb.hunch_t > 0.0
	hunch_label.modulate.a = move_toward(hunch_label.modulate.a, 1.0 if cue else 0.0, dt / (0.04 if cue else 0.2))
	if player.fighter == "captain":
		if on and aim.kind == "special" and aim.dir == "neutral":   # ARC PISTOL: the charge builds while you hold
			var c := clampf(aim.get("held", 0.0) / Kit.CHARGE_FULL, 0.0, 1.0)
			var k := roundi(c * 6.0)
			parts.append("CHARGE " + "▮".repeat(k) + "▯".repeat(6 - k) + ("  FULL" if c >= 1.0 else ""))
			strong = strong or c >= 1.0
		if not pb.grounded:
			parts.append("HOP %s  DODGE %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●"])
	if player.fighter == "cube":                  # CUBE GUY: blocks out (and the placement cooldown), burrowing, air tools
		var nb: int = projectiles.block_count(pb)
		if nb > 0 or pb.cube_cd > 0.0:
			parts.append("BLOCKS " + "■".repeat(nb) + "□".repeat(maxi(0, Kit.CUBE_MAX - nb)) \
				+ ("  %.1fs" % pb.cube_cd if pb.cube_cd > 0.0 else ""))
		if pb.burrow_t > 0.0 and not pb.burrow_air:
			parts.append("BURROWING")
			strong = true
		if not pb.grounded:
			parts.append("LEAP %s  DASH %s  STONE %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●",
				"○" if pb.slab_air else "●"])
	if player.fighter == "bender":
		if pb.ramp > 0:
			parts.append("RIME " + "▮".repeat(pb.ramp) + "▯".repeat(Kit.RAMP_MAX - pb.ramp))
		if not pb.grounded:
			parts.append("HOP %s  DASH %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●"])
	if not parts.is_empty():
		show = true
		float_label.text = "   ".join(parts)
	float_label.modulate.a = move_toward(float_label.modulate.a, (0.9 if strong else 0.5) if show else 0.0, dt / 0.15)

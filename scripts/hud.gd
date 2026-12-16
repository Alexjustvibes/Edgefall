extends Node
## One player's heads-up display: dynamic reticle, glowing drag compass, stylized move pill,
## Wizard float energy bar, glassmorphic fighter & rival status cards with stock/recovery pips,
## off-screen opponent tracker, live combo counter, edge-vignette danger/hurt flash, and banner.
## Single player: one HUD on the main screen. Split screen: one inside each half (`small = true`).

const WHITE := Color(1, 1, 1)
const BARRIER_BLUE := Color("#8fd8ff")     # MASTER CAPTAIN GUY's BARRIER
const KIT_TEAL := Color("#5ff0dc")         # SPIDER-GUY's HUNCH tell
const ICE := Color("#eef4ff")
const EMBER := Color("#ff9a3c")          # specials glow fiery orange
const SKY := Color("#9fdcff")            # air moves read sky-blue
const GOLD := Color("#ffcf4a")           # KO / combo / accents
const VIOLET := Color("#c9a6ff")         # Wizard float & grab accents
const CRIMSON := Color("#ff3b4a")        # danger / high % / ring-out
const MINT := Color("#7bf2b8")           # ready recovery resource
const SLATE := Color(0.55, 0.62, 0.74, 0.55)
const GLASS_BG := Color(0.04, 0.06, 0.12, 0.78)
const GLASS_BORDER := Color(0.45, 0.58, 0.82, 0.38)

const FIGHTER_ACCENTS := {
	"hammer": Color("#ffcf4a"),      # Forge Gold
	"wizard": Color("#c9a6ff"),      # Arcane Violet
	"bender": Color("#4ee0c8"),      # Elemental Jade
	"spiderguy": Color("#3cf2e0"),   # Silk Neon-Teal
	"captain": Color("#6ec8ff"),     # Tactical Sky
	"cube": Color("#f2b63d"),        # Mason Mustard-Gold
	"gambler": Color("#f53b57"),     # Casino Velvet Crimson
}

const STATUS_SPECS := {
	"held": ["HELD!", Color("#c9a6ff"), Color(0.24, 0.12, 0.38, 0.94)],
	"rooted": ["ROOTED", Color("#f2b655"), Color(0.32, 0.20, 0.08, 0.94)],
	"webbed": ["WEBBED", Color("#3cf2e0"), Color(0.06, 0.26, 0.26, 0.94)],
	"scorched": ["SCORCHED", Color("#ff853b"), Color(0.38, 0.14, 0.06, 0.94)],
	"iced": ["ICED", Color("#8be8ff"), Color(0.08, 0.24, 0.36, 0.94)],
	"brace": ["BRACE", Color("#6ae8ba"), Color(0.08, 0.28, 0.22, 0.94)],
	"invuln": ["INVULN", Color("#7ce6ff"), Color(0.08, 0.26, 0.38, 0.94)],
	"danger": ["DANGER", Color("#ff4c5b"), Color(0.38, 0.07, 0.11, 0.94)],
	"gamble_speed": ["SPEED", Color("#4cf2ff"), Color(0.05, 0.24, 0.34, 0.94)],
	"gamble_strength": ["POWER", Color("#ff4b5c"), Color(0.36, 0.08, 0.14, 0.94)],
	"gamble_jump": ["+JUMP", Color("#56f2a8"), Color(0.06, 0.28, 0.18, 0.94)],
	"gamble_jackpot": ["777!", Color("#ffd84d"), Color(0.36, 0.25, 0.05, 0.96)],
}

# ---- Public API variables (strictly preserved for main.gd & tests) ----
var compass: Control
var arrows := {}
var atk_name: Label
var float_label: Label
var hunch_label: Label
var kit_label: Label            # status line for the newer fighters' kits (ROOTED, BLOCKS, CHARGE, air tools…)
var barrier_label: Label        # MASTER CAPTAIN GUY's BARRIER bar (only shown when you play him)
var hurt: ColorRect
var stocks_label: Label
var opp_label: Label
var tag_label: Label
var banner: Label

# ---- Internal state & enhanced widgets ----
var _banner_t := 0.0
var _scale := 1.0
var _small := false
var _clock := 0.0

var _vignette: VignetteDraw
var _reticle: ReticleDraw
var _compass_ring: CompassRing
var _banner_strip: ColorRect

var _atk_center: CenterContainer
var _atk_pill: PanelContainer
var _atk_tag_bg: PanelContainer
var _atk_tag: Label
var _last_atk_cat := ""
var _atk_pill_styles := {}
var _atk_tag_styles := {}

var _float_center: CenterContainer
var _float_wrap: PanelContainer
var _float_fill: Panel
var _float_fill_style: StyleBoxFlat
var _float_bar_w := 124.0

var _charge_center: CenterContainer
var _charge_wrap: PanelContainer
var _charge_wrap_style: StyleBoxFlat
var _charge_label: Label
var _charge_val: Label
var _charge_bar: ChargeBarDraw

var _kit_center: CenterContainer
var _kit_pill: PanelContainer
var _kit_pill_style: StyleBoxFlat

var _hunch_center: CenterContainer
var _hunch_pill: PanelContainer
var _hunch_pill_style: StyleBoxFlat

var _barrier_card: PanelContainer
var _barrier_card_style: StyleBoxFlat
var _barrier_state_label: Label
var _barrier_bar: BarrierBarDraw

var _player_card: PanelContainer
var _player_card_style: StyleBoxFlat
var _player_accent_style: StyleBoxFlat
var _fighter_badge: Label
var _status_badge: Label
var _status_row: HBoxContainer
var _status_chips: Array[PanelContainer] = []
var _status_chip_labels: Array[Label] = []
var _status_chip_styles := {}
var _last_status_key := ""
var _my_pips: Array = []
var _rec_pips := {}
var _rec_labels := {}
var _rec_styles := {}
var _last_rec_mask := -1
var _last_fighter := ""
var _last_my_dmg := -1.0
var _last_my_stocks := -1

var _opp_card: PanelContainer
var _opp_card_style: StyleBoxFlat
var _opp_name_label: Label
var _opp_pips: Array = []
var _last_opp_dmg := -1.0
var _last_opp_stocks := -1

var _tag_panel: PanelContainer

var _tracker: TrackerDraw
var _tracker_dist: Label
var _tracker_alpha := 0.0
var _tracker_manual_t := 0.0
var _last_dt := 1.0 / 60.0

var _combo_panel: PanelContainer
var _combo_style: StyleBoxFlat
var _combo_title: Label
var _combo_callout: Label
var _combo_detail: Label
var _combo_t := 0.0
var _combo_total_dmg := 0.0

var _pip_active_style: StyleBoxFlat
var _pip_opp_style: StyleBoxFlat
var _pip_empty_style: StyleBoxFlat

var _banner_tween: Tween
var _hurt_tween: Tween
var _my_dmg_tween: Tween
var _opp_dmg_tween: Tween
var _combo_tween: Tween


# ==============================================================================
# Custom vector-drawn HUD layers (crisp, antialiased, zero external textures)
# ==============================================================================

class ReticleDraw extends Control:
	var color := Color(1, 1, 1, 0.88)
	var gap := 6.0
	var tick_len := 7.0
	var thickness := 2.0
	var ring_alpha := 0.0
	var ring_radius := 14.0
	var diamond := false

	func _draw() -> void:
		var c := size * 0.5
		var shadow := Color(0.0, 0.0, 0.0, color.a * 0.65)
		if ring_alpha > 0.01:
			draw_arc(c, ring_radius, 0.0, TAU, 36, Color(color.r, color.g, color.b, ring_alpha * 0.55), 1.5, true)
		var dirs := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		for d: Vector2 in dirs:
			var p0 := c + d * gap
			var p1 := c + d * (gap + tick_len)
			draw_line(p0, p1, shadow, thickness + 2.0, true)
			draw_line(p0, p1, color, thickness, true)
		if diamond:
			var r := gap * 0.72
			var pts := PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r, 0),
				c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)
			])
			draw_polyline(pts, Color(color.r, color.g, color.b, color.a * 0.42), 1.2, true)
		draw_circle(c, 2.3, shadow)
		draw_circle(c, 1.5, color)


class CompassRing extends Control:
	var tint := Color(1, 1, 1)
	var active_dir := "neutral"
	var drag_vec := Vector2.ZERO
	var ring_radius := 44.0

	func _draw() -> void:
		var c := size * 0.5
		var r := ring_radius
		# Subtle dark translucent glass disc
		draw_circle(c, r, Color(0.03, 0.05, 0.10, 0.42))
		# Outer crisp hairline ring
		draw_arc(c, r, 0.0, TAU, 48, Color(tint.r, tint.g, tint.b, 0.28), 1.6, true)
		# Inner deadzone guide ring
		draw_arc(c, r * 0.28, 0.0, TAU, 28, Color(1, 1, 1, 0.16), 1.0, true)
		# Subtle 45-degree quadrant dividers
		for k in 4:
			var ang := PI * 0.25 + k * PI * 0.5
			var v := Vector2(cos(ang), sin(ang))
			draw_line(c + v * (r * 0.34), c + v * (r * 0.94), Color(1, 1, 1, 0.12), 1.0, true)
		# Active directional highlight arc or neutral core glow
		var arc_center := 0.0
		var has_arc := true
		match active_dir:
			"up": arc_center = -PI * 0.5
			"down": arc_center = PI * 0.5
			"left": arc_center = PI
			"right": arc_center = 0.0
			_: has_arc = false
		if has_arc:
			var span := PI * 0.36
			draw_arc(c, r, arc_center - span, arc_center + span, 24, Color(tint.r, tint.g, tint.b, 0.95), 3.6, true)
			draw_arc(c, r - 4.0, arc_center - span * 0.82, arc_center + span * 0.82, 20, Color(tint.r, tint.g, tint.b, 0.32), 5.0, true)
		else:
			draw_arc(c, r * 0.28, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.85), 2.4, true)
		# Tactile drag-vector dot
		if drag_vec.length() > 1.5:
			var clamped := drag_vec.limit_length(r * 0.72)
			draw_line(c, c + clamped, Color(tint.r, tint.g, tint.b, 0.45), 1.5, true)
			draw_circle(c + clamped, 3.6, Color(0, 0, 0, 0.5))
			draw_circle(c + clamped, 2.5, tint)


class VignetteDraw extends Control:
	var hurt_strength := 0.0
	var hurt_color := Color(0.95, 0.12, 0.16)
	var danger_strength := 0.0

	func _draw() -> void:
		var total := clampf(maxf(hurt_strength, danger_strength), 0.0, 1.0)
		if total <= 0.005:
			return
		var w := size.x
		var h := size.y
		if w <= 1.0 or h <= 1.0:
			return
		var col := hurt_color if hurt_strength >= danger_strength else Color(0.92, 0.09, 0.15)
		var bands := 6
		var max_edge := minf(w, h) * (0.14 + 0.08 * total)
		for i in bands:
			var frac := float(i + 1) / float(bands)
			var thick := max_edge * frac
			var a := total * 0.11 * pow(1.0 - float(i) / float(bands), 1.6)
			var c := Color(col.r, col.g, col.b, a)
			draw_rect(Rect2(0, 0, w, thick), c)
			draw_rect(Rect2(0, h - thick, w, thick), c)
			draw_rect(Rect2(0, thick, thick, maxf(0.0, h - thick * 2.0)), c)
			draw_rect(Rect2(w - thick, thick, thick, maxf(0.0, h - thick * 2.0)), c)
		# Crisp razor inner danger border when hit hard or critical %
		if total > 0.25:
			var border_a := (total - 0.25) * 0.55
			draw_rect(Rect2(1.5, 1.5, w - 3.0, h - 3.0), Color(col.r, col.g, col.b, border_a), false, 3.0)


class TrackerDraw extends Control:
	var angle := 0.0
	var accent := Color("#ffcf4a")
	var pulse := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var r := 15.0 + pulse * 2.5
		# Dark backing disc
		draw_circle(c, 16.0, Color(0.04, 0.06, 0.12, 0.84))
		draw_arc(c, 16.0, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.75), 1.8, true)
		# Outer pulsing aura ring
		draw_arc(c, r + 4.5, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.28 * (1.0 - pulse * 0.5)), 1.5, true)
		# Directional chevron pointing outward along `angle`
		var fwd := Vector2(cos(angle), sin(angle))
		var right := Vector2(-fwd.y, fwd.x)
		var tip := c + fwd * (24.0 + pulse * 3.0)
		var left_pt := c + fwd * 13.0 - right * 9.5
		var right_pt := c + fwd * 13.0 + right * 9.5
		var notch := c + fwd * 16.5
		var poly := PackedVector2Array([tip, right_pt, notch, left_pt])
		# Shadow + filled chevron
		var shadow_poly := PackedVector2Array([
			tip + Vector2(0, 1.5), right_pt + Vector2(0, 1.5),
			notch + Vector2(0, 1.5), left_pt + Vector2(0, 1.5)
		])
		draw_colored_polygon(shadow_poly, Color(0, 0, 0, 0.6))
		draw_colored_polygon(poly, accent)


class BarrierBarDraw extends Control:
	var frac := 1.0
	var wait_frac := 0.0
	var broken := false
	var recharging := false
	var pulse := 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.03, 0.06, 0.12, 0.94))
		var inner_w := w - 2.0
		var inner_h := h - 2.0
		if broken:
			var cd_w := clampf(wait_frac, 0.0, 1.0) * inner_w
			var warn_col := Color("#ff5a4a").lerp(Color("#ffb057"), 0.45 + 0.55 * pulse)
			if cd_w > 0.5:
				draw_rect(Rect2(1.0, 1.0, cd_w, inner_h), Color(warn_col.r, warn_col.g, warn_col.b, 0.52))
				draw_line(Vector2(1.0 + cd_w, 1.0), Vector2(1.0 + cd_w, h - 1.0), Color(1.0, 0.88, 0.72, 0.9), 1.5)
		else:
			var fill_w := clampf(frac, 0.0, 1.0) * inner_w
			if fill_w > 0.5:
				var base_col := Color("#3de2ff").lerp(Color("#8fefff"), 0.35 + 0.25 * pulse)
				if recharging:
					base_col = base_col.lerp(Color("#ffd26a"), 0.24 + 0.28 * pulse)
				draw_rect(Rect2(1.0, 1.0, fill_w, inner_h), base_col)
				draw_rect(Rect2(1.0, 1.0, fill_w, maxf(1.5, inner_h * 0.38)), Color(0.88, 0.98, 1.0, 0.45))
				if frac < 0.995:
					draw_line(Vector2(1.0 + fill_w, 1.0), Vector2(1.0 + fill_w, h - 1.0), Color(0.92, 1.0, 1.0, 0.95), 2.0)
		var cell_w := inner_w / 10.0
		for i in range(1, 10):
			var x := 1.0 + cell_w * float(i)
			draw_line(Vector2(x, 1.0), Vector2(x, h - 1.0), Color(0.02, 0.04, 0.09, 0.72), 1.2)
		var border_col := Color(1.0, 0.48, 0.34, 0.75 + 0.25 * pulse) if broken \
			else (Color(0.55, 0.92, 1.0, 0.78 + 0.22 * pulse) if recharging else Color(0.45, 0.86, 1.0, 0.65))
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), border_col, false, 1.2)


class ChargeBarDraw extends Control:
	var frac := 0.0
	var pulse := 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		var full := frac >= 0.995
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.03, 0.07, 0.14, 0.94))
		var inner_w := w - 2.0
		var inner_h := h - 2.0
		var fill_w := clampf(frac, 0.0, 1.0) * inner_w
		if fill_w > 0.5:
			var col := Color("#5bc2ff").lerp(Color("#4cf2ff"), clampf(frac, 0.0, 1.0))
			if full:
				col = col.lerp(Color("#e8ffff"), 0.35 + 0.45 * pulse)
			draw_rect(Rect2(1.0, 1.0, fill_w, inner_h), col)
			draw_rect(Rect2(1.0, 1.0, fill_w, maxf(1.5, inner_h * 0.40)), Color(1.0, 1.0, 1.0, 0.45))
		var cell_w := inner_w / 6.0
		for i in range(1, 6):
			var x := 1.0 + cell_w * float(i)
			draw_line(Vector2(x, 1.0), Vector2(x, h - 1.0), Color(0.02, 0.05, 0.10, 0.72), 1.2)
		var border_col := Color(0.75, 0.98, 1.0, 0.85 + 0.15 * pulse) if full else Color(0.43, 0.78, 1.0, 0.65)
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), border_col, false, 1.2)


# ==============================================================================
# Static Styling Helpers (usable by main.gd for Title / Select / Pause / Results)
# ==============================================================================

static func label(size: int, color := WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.72))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Reusable glassmorphic StyleBoxFlat builder for HUD plates and menu overlays.
static func make_panel_style(
	bg := GLASS_BG,
	border := GLASS_BORDER,
	radius := 12,
	border_w := 2,
	shadow := 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 3)
	return sb


## Apply a cohesive glassmorphic StyleBoxFlat directly onto any Panel or PanelContainer.
static func style_panel(
	panel: Control,
	bg := GLASS_BG,
	border := GLASS_BORDER,
	radius := 12,
	border_w := 2,
	shadow := 12
) -> StyleBoxFlat:
	var sb := make_panel_style(bg, border, radius, border_w, shadow)
	panel.add_theme_stylebox_override("panel", sb)
	return sb


## Create a crisp pill-shaped badge (great for fighter names, mode tags, key hints).
static func make_badge_label(
	text: String,
	accent := GOLD,
	size := 13,
	bg := Color(0.06, 0.09, 0.17, 0.90)
) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := make_panel_style(bg, Color(accent.r, accent.g, accent.b, 0.65), 8, 1, 4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", sb)
	var lbl := label(size, accent, 3)
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(lbl)
	return pill


## Elevate a Title / Fighter Select / Pause / Results container with an arena hero card.
static func style_title_card(card: Control, accent := GOLD) -> StyleBoxFlat:
	var sb := make_panel_style(
		Color(0.04, 0.06, 0.13, 0.88),
		Color(accent.r, accent.g, accent.b, 0.55),
		16, 2, 22
	)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	return sb


## Build a pre-styled [key_label, value_label] pair for 2-column Results tables.
static func style_stat_row(
	key_text: String,
	val_text: String,
	val_color := WHITE,
	size := 16
) -> Array:
	var k := label(size, Color(0.76, 0.82, 0.94, 0.88), 2)
	k.text = key_text
	var v := label(size, val_color, 4)
	v.text = val_text
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return [k, v]


## Damage colour heats up white → gold → fiery orange → crimson as it climbs.
static func heat_color(dmg: float) -> Color:
	var t := clampf(dmg / 150.0, 0.0, 1.0)
	return Color(1.0, (255.0 - 170.0 * t) / 255.0, (255.0 - 235.0 * minf(1.0, t * 1.6)) / 255.0)


## Cohesive hero signature accent colour for each of the 7 fighters (usable by HUD & menus).
static func fighter_accent(fighter: String) -> Color:
	if FIGHTER_ACCENTS.has(fighter):
		return FIGHTER_ACCENTS[fighter]
	return GOLD


# ==============================================================================
# Build HUD Tree
# ==============================================================================

## Build into `layer` (a CanvasLayer). `tag` = "" for single player, "P1"/"P2" in split screen.
## `small` shrinks layout and typography cleanly for a half-height split-screen view.
func build(layer: CanvasLayer, tag := "", small := false) -> void:
	_small = small
	_scale = 0.7 if small else 1.0
	_init_shared_styles()

	# 1. Full-screen hurt flash + edge-vignette danger overlay (under HUD plates)
	hurt = ColorRect.new()
	hurt.color = Color(0.85, 0.05, 0.08)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt.modulate.a = 0.0
	layer.add_child(hurt)

	_vignette = VignetteDraw.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_vignette)

	# 2. Dynamic four-tick crosshair
	_reticle = ReticleDraw.new()
	_reticle.set_anchors_preset(Control.PRESET_CENTER)
	var ret_half := 23.0 if small else 28.0
	_reticle.offset_left = -ret_half
	_reticle.offset_top = -ret_half
	_reticle.offset_right = ret_half
	_reticle.offset_bottom = ret_half
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.gap = 5.0 if small else 6.0
	_reticle.tick_len = 6.0 if small else 7.5
	layer.add_child(_reticle)

	# 3. Radial drag compass + glowing ring + directional chevrons
	var comp_sz := 98.0 if small else 124.0
	var comp_half := comp_sz * 0.5
	compass = Control.new()
	compass.set_anchors_preset(Control.PRESET_CENTER)
	compass.offset_left = -comp_half
	compass.offset_top = -comp_half
	compass.offset_right = comp_half
	compass.offset_bottom = comp_half
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.modulate.a = 0.0
	layer.add_child(compass)

	_compass_ring = CompassRing.new()
	_compass_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_compass_ring.ring_radius = 33.0 if small else 42.0
	_compass_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.add_child(_compass_ring)

	var mid := comp_half
	var edge := 9.0 if small else 11.0
	var arrow_at := {
		"up": Vector2(mid, edge),
		"down": Vector2(mid, comp_sz - edge),
		"left": Vector2(edge, mid),
		"right": Vector2(comp_sz - edge, mid),
	}
	var glyph := {"up": "▲", "down": "▼", "left": "◀", "right": "▶"}
	for dir: String in arrow_at:
		var a := label(15 if small else 18, WHITE, 4)
		a.text = glyph[dir]
		a.size = Vector2(24, 24)
		a.position = arrow_at[dir] - a.size * 0.5
		a.pivot_offset = a.size * 0.5
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		compass.add_child(a)
		arrows[dir] = a

	# 4. Stylized Move-Name Pill (auto-centered below compass)
	_atk_center = CenterContainer.new()
	_atk_center.anchor_left = 0.0
	_atk_center.anchor_right = 1.0
	_atk_center.anchor_top = 0.5
	_atk_center.anchor_bottom = 0.5
	_atk_center.offset_top = 50.0 if small else 66.0
	_atk_center.offset_bottom = (78.0 if small else 98.0)
	_atk_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_atk_center)

	_atk_pill = PanelContainer.new()
	_atk_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atk_pill.add_theme_stylebox_override("panel", _atk_pill_styles["normal"])
	_atk_pill.modulate.a = 0.0
	_atk_center.add_child(_atk_pill)

	var atk_row := HBoxContainer.new()
	atk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	atk_row.add_theme_constant_override("separation", 8 if not small else 6)
	atk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atk_pill.add_child(atk_row)

	_atk_tag_bg = PanelContainer.new()
	_atk_tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atk_tag_bg.add_theme_stylebox_override("panel", _atk_tag_styles["normal"])
	atk_row.add_child(_atk_tag_bg)

	_atk_tag = label(10 if small else 11, ICE, 2)
	_atk_tag.text = "NORMAL"
	_atk_tag_bg.add_child(_atk_tag)

	atk_name = label(13 if small else 15, WHITE, 3)
	atk_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atk_name.modulate.a = 0.0
	atk_row.add_child(atk_name)

	# 5. Sleek Wizard Float Energy Bar + float_label
	_float_center = CenterContainer.new()
	_float_center.anchor_left = 0.0
	_float_center.anchor_right = 1.0
	_float_center.anchor_top = 0.5
	_float_center.anchor_bottom = 0.5
	_float_center.offset_top = 78.0 if small else 102.0
	_float_center.offset_bottom = 102.0 if small else 128.0
	_float_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_float_center)

	_float_wrap = PanelContainer.new()
	_float_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var float_sb := make_panel_style(Color(0.05, 0.05, 0.14, 0.80), Color(0.75, 0.62, 1.0, 0.55), 10, 1, 6)
	float_sb.content_margin_left = 10
	float_sb.content_margin_right = 10
	float_sb.content_margin_top = 4
	float_sb.content_margin_bottom = 4
	_float_wrap.add_theme_stylebox_override("panel", float_sb)
	_float_wrap.modulate.a = 0.0
	_float_center.add_child(_float_wrap)

	var float_row := HBoxContainer.new()
	float_row.alignment = BoxContainer.ALIGNMENT_CENTER
	float_row.add_theme_constant_override("separation", 8)
	float_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_wrap.add_child(float_row)

	float_label = label(11 if small else 12, Color("#d9c8ff"), 3)
	float_label.text = "FLOAT"
	float_label.modulate.a = 0.0
	float_row.add_child(float_label)

	_float_bar_w = 96.0 if small else 126.0
	var bar_h := 7.0 if small else 9.0
	var bar_track := Panel.new()
	bar_track.custom_minimum_size = Vector2(_float_bar_w, bar_h)
	bar_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_sb := make_panel_style(Color(0.08, 0.07, 0.18, 0.95), Color(0.55, 0.45, 0.85, 0.45), 4, 1, 0)
	bar_track.add_theme_stylebox_override("panel", track_sb)
	float_row.add_child(bar_track)

	_float_fill = Panel.new()
	_float_fill.position = Vector2(1, 1)
	_float_fill.size = Vector2(_float_bar_w - 2.0, bar_h - 2.0)
	_float_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_fill_style = make_panel_style(Color("#c49bff"), Color("#efe6ff"), 3, 0, 0)
	_float_fill.add_theme_stylebox_override("panel", _float_fill_style)
	bar_track.add_child(_float_fill)

	# 5b. Sleek Master Captain Guy Arc Pistol Charge Bar (same slot as Wizard float bar)
	_charge_center = CenterContainer.new()
	_charge_center.anchor_left = 0.0
	_charge_center.anchor_right = 1.0
	_charge_center.anchor_top = 0.5
	_charge_center.anchor_bottom = 0.5
	_charge_center.offset_top = 78.0 if small else 102.0
	_charge_center.offset_bottom = 102.0 if small else 128.0
	_charge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_charge_center)

	_charge_wrap = PanelContainer.new()
	_charge_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_wrap_style = make_panel_style(Color(0.03, 0.07, 0.14, 0.86), Color(0.43, 0.78, 1.0, 0.72), 10, 1, 8)
	_charge_wrap_style.shadow_color = Color(0.24, 0.80, 1.0, 0.36)
	_charge_wrap_style.content_margin_left = 10
	_charge_wrap_style.content_margin_right = 10
	_charge_wrap_style.content_margin_top = 4
	_charge_wrap_style.content_margin_bottom = 4
	_charge_wrap.add_theme_stylebox_override("panel", _charge_wrap_style)
	_charge_wrap.modulate.a = 0.0
	_charge_center.add_child(_charge_wrap)

	var charge_row := HBoxContainer.new()
	charge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	charge_row.add_theme_constant_override("separation", 8)
	charge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_wrap.add_child(charge_row)

	_charge_label = label(10 if small else 11, Color("#8ee6ff"), 3)
	_charge_label.text = "ARC CHARGE"
	charge_row.add_child(_charge_label)

	_charge_bar = ChargeBarDraw.new()
	_charge_bar.custom_minimum_size = Vector2(92.0 if small else 124.0, 8.0 if small else 10.0)
	_charge_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_charge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	charge_row.add_child(_charge_bar)

	_charge_val = label(10 if small else 11, Color("#d4f7ff"), 3)
	_charge_val.text = "0%"
	_charge_val.custom_minimum_size = Vector2(36.0 if small else 42.0, 0.0)
	_charge_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	charge_row.add_child(_charge_val)

	# 5c. Glassmorphic Kit Status Pill (auto-fading dark plate around kit_label for sky legibility)
	_kit_center = CenterContainer.new()
	_kit_center.anchor_left = 0.0
	_kit_center.anchor_right = 1.0
	_kit_center.anchor_top = 0.5
	_kit_center.anchor_bottom = 0.5
	_kit_center.offset_top = 106.0 if small else 134.0
	_kit_center.offset_bottom = 132.0 if small else 164.0
	_kit_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_kit_center)

	_kit_pill = PanelContainer.new()
	_kit_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_pill_style = make_panel_style(Color(0.04, 0.06, 0.12, 0.84), GLASS_BORDER, 10, 1, 8)
	_kit_pill_style.content_margin_left = 10 if small else 14
	_kit_pill_style.content_margin_right = 10 if small else 14
	_kit_pill_style.content_margin_top = 3 if small else 4
	_kit_pill_style.content_margin_bottom = 3 if small else 4
	_kit_pill.add_theme_stylebox_override("panel", _kit_pill_style)
	_kit_pill.modulate.a = 0.0
	_kit_center.add_child(_kit_pill)

	kit_label = label(11 if small else 13, ICE, 3)
	kit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit_label.modulate.a = 0.0
	_kit_pill.add_child(kit_label)

	# 5d. SPIDER-GUY's pulsing sixth-sense HUNCH warning badge above the reticle (clears aim & compass)
	_hunch_center = CenterContainer.new()
	_hunch_center.anchor_left = 0.0
	_hunch_center.anchor_right = 1.0
	_hunch_center.anchor_top = 0.5
	_hunch_center.anchor_bottom = 0.5
	_hunch_center.offset_top = -78.0 if small else -100.0
	_hunch_center.offset_bottom = -50.0 if small else -64.0
	_hunch_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hunch_center)

	_hunch_pill = PanelContainer.new()
	_hunch_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hunch_pill_style = make_panel_style(Color(0.02, 0.13, 0.16, 0.90), Color("#3cf2e0"), 10, 2, 12)
	_hunch_pill_style.shadow_color = Color(0.24, 0.95, 0.88, 0.55)
	_hunch_pill_style.content_margin_left = 12 if small else 16
	_hunch_pill_style.content_margin_right = 12 if small else 16
	_hunch_pill_style.content_margin_top = 3 if small else 4
	_hunch_pill_style.content_margin_bottom = 3 if small else 4
	_hunch_pill.add_theme_stylebox_override("panel", _hunch_pill_style)
	_hunch_pill.modulate.a = 0.0
	_hunch_center.add_child(_hunch_pill)

	hunch_label = label(15 if small else 19, Color("#7dfff0"), 4)
	hunch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hunch_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hunch_label.text = "⚡ HUNCH!"
	hunch_label.modulate.a = 0.0
	_hunch_pill.add_child(hunch_label)

	# 6. Bottom-Left Player Status Card (glass panel, fighter badge, status chips, damage %, stock & recovery pips)
	_build_player_card(layer, small)

	# 6b. MASTER CAPTAIN GUY's glowing BARRIER Tactical Plate (sits cleanly above the Player Card)
	_build_barrier_card(layer, small)

	# 7. Top-Right Opponent Status Card (matching glass plate, rival name, damage %, stock pips)
	_build_opponent_card(layer, small)

	# 8. Split-screen P1/P2 Tag Pill (top-left, hidden in single player)
	_tag_panel = PanelContainer.new()
	_tag_panel.position = Vector2(14, 10)
	_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_sb := make_panel_style(Color(0.05, 0.07, 0.14, 0.82), Color(GOLD.r, GOLD.g, GOLD.b, 0.65), 8, 2, 6)
	tag_sb.content_margin_left = 10
	tag_sb.content_margin_right = 10
	tag_sb.content_margin_top = 2
	tag_sb.content_margin_bottom = 2
	_tag_panel.add_theme_stylebox_override("panel", tag_sb)
	_tag_panel.visible = tag != ""
	layer.add_child(_tag_panel)

	tag_label = label(roundi(24 * _scale), GOLD, 5)
	tag_label.text = tag
	tag_label.visible = tag != ""
	_tag_panel.add_child(tag_label)

	# 9. Off-Screen Opponent Tracker (clamped edge chevron + meter badge)
	_tracker = TrackerDraw.new()
	_tracker.size = Vector2(56, 56)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.visible = false
	_tracker.modulate.a = 0.0
	layer.add_child(_tracker)

	_tracker_dist = label(11 if small else 12, WHITE, 4)
	_tracker_dist.size = Vector2(56, 20)
	_tracker_dist.position = Vector2(0, 18)
	_tracker_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tracker_dist.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tracker.add_child(_tracker_dist)

	# 10. Right-Center Live Combo Counter & Callout Widget
	_build_combo_widget(layer, small)

	# 11. Dramatic Center Banner (3, 2, 1, FIGHT!, KO!, RING OUT…) + cinema strip
	_banner_strip = ColorRect.new()
	_banner_strip.color = Color(0.02, 0.03, 0.08, 0.48)
	_banner_strip.anchor_left = 0.0
	_banner_strip.anchor_right = 1.0
	_banner_strip.anchor_top = 0.18 if small else 0.24
	_banner_strip.anchor_bottom = 0.18 if small else 0.24
	_banner_strip.offset_top = 6.0 * _scale
	_banner_strip.offset_bottom = 96.0 * _scale
	_banner_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_strip.modulate.a = 0.0
	layer.add_child(_banner_strip)

	banner = label(roundi(72 * _scale), GOLD, 8)
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.anchor_top = 0.18 if small else 0.24
	banner.anchor_bottom = 0.18 if small else 0.24
	banner.offset_bottom = 104.0 * _scale
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_shadow_color", Color("#a2410f"))
	banner.add_theme_constant_override("shadow_offset_y", 5)
	banner.add_theme_constant_override("shadow_offset_x", 0)
	banner.modulate.a = 0.0
	layer.add_child(banner)


func _init_shared_styles() -> void:
	# Stock pip styles (reused with zero per-frame allocations)
	_pip_active_style = make_panel_style(GOLD, Color(1, 0.96, 0.78, 0.95), 99, 2, 6)
	_pip_active_style.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
	_pip_opp_style = make_panel_style(Color("#ff6b6b"), Color(1, 0.85, 0.85, 0.9), 99, 2, 5)
	_pip_opp_style.shadow_color = Color(1.0, 0.35, 0.38, 0.45)
	_pip_empty_style = make_panel_style(Color(0.08, 0.10, 0.18, 0.65), Color(0.35, 0.42, 0.56, 0.35), 99, 1, 0)

	# Recovery pip styles
	_rec_styles = {
		"jump_on": _make_chip_style(Color(0.10, 0.32, 0.26, 0.90), MINT),
		"up_on": _make_chip_style(Color(0.36, 0.20, 0.08, 0.90), EMBER),
		"side_on": _make_chip_style(Color(0.09, 0.24, 0.36, 0.90), SKY),
		"off": _make_chip_style(Color(0.07, 0.09, 0.14, 0.58), Color(0.32, 0.38, 0.48, 0.32)),
	}

	# Move pill & category chip styles
	var cats := {
		"normal": ICE,
		"air": SKY,
		"special": EMBER,
		"special_air": Color("#ffb566"),
		"grab": VIOLET,
	}
	for cat: String in cats:
		var c: Color = cats[cat]
		var psb := make_panel_style(Color(0.04, 0.06, 0.12, 0.84), Color(c.r, c.g, c.b, 0.62), 12, 1, 8)
		psb.content_margin_left = 10 if _small else 12
		psb.content_margin_right = 12 if _small else 14
		psb.content_margin_top = 3 if _small else 5
		psb.content_margin_bottom = 3 if _small else 5
		_atk_pill_styles[cat] = psb
		_atk_tag_styles[cat] = _make_chip_style(Color(c.r * 0.26, c.g * 0.26, c.b * 0.28, 0.92), c)

	# Live status effect chip styles (SCORCHED, ICED, WEBBED, ROOTED, BRACE, HELD!, INVULN, DANGER)
	_status_chip_styles = {}
	for skey: String in STATUS_SPECS:
		var spec: Array = STATUS_SPECS[skey]
		var fg: Color = spec[1]
		var bg: Color = spec[2]
		var sb := make_panel_style(bg, Color(fg.r, fg.g, fg.b, 0.85), 5, 1, 0)
		sb.content_margin_left = 4 if _small else 6
		sb.content_margin_right = 4 if _small else 6
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		_status_chip_styles[skey] = sb


func _make_chip_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := make_panel_style(bg, Color(border.r, border.g, border.b, 0.78), 5, 1, 0)
	sb.content_margin_left = 6 if _small else 7
	sb.content_margin_right = 6 if _small else 7
	sb.content_margin_top = 1 if _small else 2
	sb.content_margin_bottom = 1 if _small else 2
	return sb


func _build_player_card(layer: CanvasLayer, small: bool) -> void:
	_player_card = PanelContainer.new()
	_player_card.anchor_left = 0.0
	_player_card.anchor_right = 0.0
	_player_card.anchor_top = 1.0
	_player_card.anchor_bottom = 1.0
	var pad_x := 16.0 if small else 24.0
	var pad_y := 12.0 if small else 22.0
	var card_h := 88.0 if small else 118.0
	var card_w := 236.0 if small else 296.0
	_player_card.offset_left = pad_x
	_player_card.offset_right = pad_x + card_w
	_player_card.offset_top = -(pad_y + card_h)
	_player_card.offset_bottom = -pad_y
	_player_card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_player_card_style = make_panel_style(GLASS_BG, GLASS_BORDER, 10 if small else 14, 2, 14)
	_player_card_style.content_margin_left = 8 if small else 10
	_player_card_style.content_margin_right = 12 if small else 16
	_player_card_style.content_margin_top = 7 if small else 10
	_player_card_style.content_margin_bottom = 7 if small else 10
	_player_card.add_theme_stylebox_override("panel", _player_card_style)
	layer.add_child(_player_card)

	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 9 if small else 11)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_card.add_child(outer)

	# Glowing left identity capsule
	var accent_bar := Panel.new()
	accent_bar.custom_minimum_size = Vector2(4 if small else 5, 0)
	accent_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_accent_style = make_panel_style(GOLD, Color(1, 1, 1, 0.25), 3, 0, 4)
	_player_accent_style.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45)
	accent_bar.add_theme_stylebox_override("panel", _player_accent_style)
	outer.add_child(accent_bar)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3 if small else 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(col)

	# Row 1: Fighter Name Badge + live color-coded Status Effect Chips strip
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4 if small else 6)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)

	_fighter_badge = label(10 if small else 12, GOLD.lerp(WHITE, 0.22), 3)
	_fighter_badge.text = "HAMMER"
	_fighter_badge.clip_text = true
	_fighter_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_fighter_badge)

	# Hidden compat label synced with top-priority status text; chips below render visually
	_status_badge = label(10 if small else 11, GOLD, 3)
	_status_badge.text = ""
	_status_badge.visible = false
	_status_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_status_badge)

	_status_row = HBoxContainer.new()
	_status_row.alignment = BoxContainer.ALIGNMENT_END
	_status_row.add_theme_constant_override("separation", 3 if small else 4)
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_status_row)

	_status_chips.clear()
	_status_chip_labels.clear()
	for _s in 2:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.visible = false
		_status_row.add_child(chip)
		var slbl := label(8 if small else 9, WHITE, 2)
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(slbl)
		_status_chips.append(chip)
		_status_chip_labels.append(slbl)

	# Row 2: Oversized punchy Damage % + Glowing Stock Pips
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 10 if small else 14)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hero)

	stocks_label = label(30 if small else 44, WHITE, 7)
	stocks_label.text = "0%"
	stocks_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stocks_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	stocks_label.add_theme_constant_override("shadow_offset_y", 3)
	hero.add_child(stocks_label)

	var pip_box := HBoxContainer.new()
	pip_box.alignment = BoxContainer.ALIGNMENT_END
	pip_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_box.add_theme_constant_override("separation", 6 if small else 8)
	pip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(pip_box)

	var pip_d := 12.0 if small else 16.0
	for _i in 3:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(pip_d, pip_d)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _pip_active_style)
		pip_box.add_child(p)
		_my_pips.append(p)

	# Row 3: Compact Recovery Resource Pips (JUMP, UP-B, SIDE-B)
	var rec_row := HBoxContainer.new()
	rec_row.add_theme_constant_override("separation", 5 if small else 7)
	rec_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rec_row)

	var specs := [["jump", "JUMP", MINT], ["up", "UP-B", EMBER], ["side", "SIDE-B", SKY]]
	for sp: Array in specs:
		var key: String = sp[0]
		var txt: String = sp[1]
		var col_on: Color = sp[2]
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _rec_styles[key + "_on"])
		rec_row.add_child(chip)
		var lbl := label(9 if small else 10, col_on, 2)
		lbl.text = txt
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(lbl)
		_rec_pips[key] = chip
		_rec_labels[key] = lbl


func _build_barrier_card(layer: CanvasLayer, small: bool) -> void:
	_barrier_card = PanelContainer.new()
	_barrier_card.anchor_left = 0.0
	_barrier_card.anchor_right = 0.0
	_barrier_card.anchor_top = 1.0
	_barrier_card.anchor_bottom = 1.0
	var pad_x := 16.0 if small else 24.0
	var card_w := 236.0 if small else 296.0
	var b_bottom := -106.0 if small else -148.0
	var b_h := 36.0 if small else 46.0
	_barrier_card.offset_left = pad_x
	_barrier_card.offset_right = pad_x + card_w
	_barrier_card.offset_top = b_bottom - b_h
	_barrier_card.offset_bottom = b_bottom
	_barrier_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_card.visible = false

	_barrier_card_style = make_panel_style(
		Color(0.03, 0.07, 0.14, 0.86),
		Color(0.36, 0.86, 1.0, 0.72),
		9 if small else 11, 2, 10
	)
	_barrier_card_style.shadow_color = Color(0.24, 0.82, 1.0, 0.36)
	_barrier_card_style.content_margin_left = 10 if small else 12
	_barrier_card_style.content_margin_right = 10 if small else 12
	_barrier_card_style.content_margin_top = 4 if small else 6
	_barrier_card_style.content_margin_bottom = 5 if small else 7
	_barrier_card.add_theme_stylebox_override("panel", _barrier_card_style)
	layer.add_child(_barrier_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3 if small else 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_card.add_child(v)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_row)

	barrier_label = label(10 if small else 12, BARRIER_BLUE, 3)
	barrier_label.text = "◈ BARRIER  30 / 30"
	barrier_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barrier_label.visible = false
	top_row.add_child(barrier_label)

	_barrier_state_label = label(9 if small else 10, Color("#4ce6ff"), 2)
	_barrier_state_label.text = "FULL"
	_barrier_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_row.add_child(_barrier_state_label)

	_barrier_bar = BarrierBarDraw.new()
	_barrier_bar.custom_minimum_size = Vector2(0.0, 8.0 if small else 11.0)
	_barrier_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barrier_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_barrier_bar)


func _build_opponent_card(layer: CanvasLayer, small: bool) -> void:
	_opp_card = PanelContainer.new()
	_opp_card.anchor_left = 1.0
	_opp_card.anchor_right = 1.0
	_opp_card.anchor_top = 0.0
	_opp_card.anchor_bottom = 0.0
	var pad_x := 16.0 if small else 24.0
	var pad_y := 10.0 if small else 16.0
	var card_w := 190.0 if small else 240.0
	var card_h := 58.0 if small else 76.0
	_opp_card.offset_left = -(pad_x + card_w)
	_opp_card.offset_right = -pad_x
	_opp_card.offset_top = pad_y
	_opp_card.offset_bottom = pad_y + card_h
	_opp_card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_opp_card_style = make_panel_style(GLASS_BG, Color(1.0, 0.42, 0.45, 0.42), 10 if small else 13, 2, 12)
	_opp_card_style.content_margin_left = 12 if small else 15
	_opp_card_style.content_margin_right = 8 if small else 10
	_opp_card_style.content_margin_top = 6 if small else 8
	_opp_card_style.content_margin_bottom = 6 if small else 8
	_opp_card.add_theme_stylebox_override("panel", _opp_card_style)
	layer.add_child(_opp_card)

	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 9 if small else 11)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opp_card.add_child(outer)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2 if small else 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(col)

	_opp_name_label = label(10 if small else 12, Color(1.0, 0.72, 0.72, 0.92), 3)
	_opp_name_label.text = "BOT"
	_opp_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_opp_name_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if small else 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)

	var pip_box := HBoxContainer.new()
	pip_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_box.add_theme_constant_override("separation", 5 if small else 7)
	pip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pip_box)

	var pip_d := 10.0 if small else 13.0
	for _i in 3:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(pip_d, pip_d)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _pip_opp_style)
		pip_box.add_child(p)
		_opp_pips.append(p)

	opp_label = label(22 if small else 30, WHITE, 6)
	opp_label.text = "0%"
	opp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	opp_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	opp_label.add_theme_constant_override("shadow_offset_y", 2)
	row.add_child(opp_label)

	var accent := Panel.new()
	accent.custom_minimum_size = Vector2(4 if small else 5, 0)
	accent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var opp_acc_sb := make_panel_style(Color("#ff5b62"), Color(1, 0.85, 0.85, 0.25), 3, 0, 4)
	opp_acc_sb.shadow_color = Color(1.0, 0.3, 0.35, 0.45)
	accent.add_theme_stylebox_override("panel", opp_acc_sb)
	outer.add_child(accent)


func _build_combo_widget(layer: CanvasLayer, small: bool) -> void:
	_combo_panel = PanelContainer.new()
	_combo_panel.anchor_left = 1.0
	_combo_panel.anchor_right = 1.0
	_combo_panel.anchor_top = 0.44 if not small else 0.43
	_combo_panel.anchor_bottom = 0.44 if not small else 0.43
	var w := 188.0 if small else 238.0
	var pad := 16.0 if small else 28.0
	_combo_panel.offset_left = -(pad + w)
	_combo_panel.offset_right = -pad
	_combo_panel.offset_top = 0.0
	_combo_panel.offset_bottom = 68.0 if small else 86.0
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.modulate.a = 0.0

	_combo_style = make_panel_style(Color(0.06, 0.04, 0.12, 0.84), Color(GOLD.r, GOLD.g, GOLD.b, 0.78), 10, 2, 12)
	_combo_style.content_margin_left = 12 if small else 16
	_combo_style.content_margin_right = 12 if small else 16
	_combo_style.content_margin_top = 6 if small else 9
	_combo_style.content_margin_bottom = 6 if small else 9
	_combo_panel.add_theme_stylebox_override("panel", _combo_style)
	layer.add_child(_combo_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.add_child(col)

	_combo_title = label(20 if small else 27, GOLD, 6)
	_combo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_title.add_theme_color_override("font_shadow_color", Color("#9a3808"))
	_combo_title.add_theme_constant_override("shadow_offset_y", 3)
	col.add_child(_combo_title)

	_combo_callout = label(12 if small else 14, EMBER, 4)
	_combo_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_combo_callout)

	_combo_detail = label(10 if small else 12, ICE, 3)
	_combo_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_combo_detail)


# ==============================================================================
# Public Combat Feedback Methods
# ==============================================================================

func flash(text: String) -> void:
	banner.text = text
	var upper := text.to_upper()
	var is_danger := upper.contains("RING OUT") or upper.contains("DEFEAT")
	var is_hero := upper.contains("FIGHT") or upper.contains("KO") or upper.contains("WIN") or upper.contains("VICTORY")
	var main_col := CRIMSON if is_danger else (GOLD if is_hero else Color("#fff4c4"))
	var shad_col := Color("#5c0d14") if is_danger else Color("#a2410f")
	banner.add_theme_color_override("font_color", main_col)
	banner.add_theme_color_override("font_shadow_color", shad_col)

	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	banner.modulate.a = 1.0
	_banner_strip.modulate.a = 1.0
	_banner_t = 1.25

	banner.pivot_offset = banner.size * 0.5
	var start_scale := 1.48 if is_hero else 1.32
	banner.scale = Vector2.ONE * start_scale
	if banner.is_inside_tree():
		_banner_tween = banner.create_tween()
		_banner_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.24)


func hurt_flash(special: bool) -> void:
	if _hurt_tween and _hurt_tween.is_valid():
		_hurt_tween.kill()
	hurt.color = Color(0.92, 0.16, 0.06) if special else Color(0.85, 0.06, 0.10)
	hurt.modulate.a = 0.30 if special else 0.18
	_vignette.hurt_color = Color(1.0, 0.32, 0.10) if special else Color(0.95, 0.10, 0.16)
	_vignette.hurt_strength = 0.95 if special else 0.65
	_vignette.queue_redraw()
	if hurt.is_inside_tree():
		_hurt_tween = hurt.create_tween().set_parallel(true)
		_hurt_tween.tween_property(hurt, "modulate:a", 0.0, 0.36)
		_hurt_tween.tween_method(_set_hurt_vignette, _vignette.hurt_strength, 0.0, 0.45)


func _set_hurt_vignette(v: float) -> void:
	_vignette.hurt_strength = v
	_vignette.queue_redraw()


## Pop a live animated combo counter / heavy launch callout on the right-center of the screen.
func register_hit(combo_count: int, move_name: String, dmg: float, kb: float) -> void:
	var count := maxi(1, combo_count)
	if count <= 1 or _combo_t <= 0.0:
		_combo_total_dmg = dmg
	else:
		_combo_total_dmg += dmg
	_combo_t = 2.1

	var upper_mv := move_name.to_upper()
	var is_spike := upper_mv.contains("METEOR") or upper_mv.contains("SPIKE") \
		or upper_mv.contains("COMET") or upper_mv.contains("MANA SHOT") or upper_mv.contains("SLAM")
	var is_launch := kb >= 22.0
	var is_heavy := kb >= 16.0

	var accent := GOLD
	if count >= 2:
		_combo_title.text = "%d HIT COMBO!" % count
		accent = CRIMSON if count >= 5 else (EMBER if count >= 3 else GOLD)
	elif is_spike and is_heavy:
		_combo_title.text = "SPIKE!"
		accent = SKY
	elif is_launch:
		_combo_title.text = "LAUNCH!"
		accent = EMBER
	elif is_heavy:
		_combo_title.text = "SMASH!"
		accent = GOLD
	else:
		_combo_title.text = "%s" % upper_mv
		accent = ICE

	_combo_title.add_theme_color_override("font_color", accent)
	_combo_style.border_color = Color(accent.r, accent.g, accent.b, 0.85)

	var callout_text := ""
	if count >= 2 and is_spike and is_heavy:
		callout_text = "SPIKE! · %.0f m/s" % kb
	elif count >= 2 and is_launch:
		callout_text = "LAUNCH! · %.0f m/s" % kb
	elif is_launch:
		callout_text = "POWER LAUNCH · %.0f m/s" % kb
	elif is_spike:
		callout_text = "METEOR HIT"
	_combo_callout.text = callout_text
	_combo_callout.visible = callout_text != ""

	var dmg_txt := "+%d%%" % roundi(dmg)
	if count >= 2:
		dmg_txt = "%d%% TOTAL  (%s)" % [roundi(_combo_total_dmg), dmg_txt]
	_combo_detail.text = "%s  ·  %s" % [upper_mv, dmg_txt] if count >= 2 or is_launch or is_heavy or is_spike else dmg_txt

	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_panel.modulate.a = 1.0
	_combo_panel.pivot_offset = _combo_panel.size * 0.5
	_combo_panel.scale = Vector2.ONE * (1.36 if (count >= 2 or is_launch) else 1.20)
	if _combo_panel.is_inside_tree():
		_combo_tween = _combo_panel.create_tween()
		_combo_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_combo_tween.tween_property(_combo_panel, "scale", Vector2.ONE, 0.22)


## Edge-of-screen directional indicator pointing toward the opponent when off-screen or behind.
func update_tracker(cam: Camera3D, opp_pos: Vector3, opp_dmg: float, active := true) -> void:
	_tracker_manual_t = 0.2
	_update_tracker_impl(cam, opp_pos, opp_dmg, active)


func _update_tracker_impl(cam: Camera3D, opp_pos: Vector3, opp_dmg: float, active: bool) -> void:
	if not active or cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		_tracker.visible = false
		_tracker_alpha = 0.0
		return
	var vp := cam.get_viewport()
	if vp == null:
		_tracker.visible = false
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 2.0 or vp_size.y <= 2.0:
		_tracker.visible = false
		return

	var target := opp_pos + Vector3(0.0, 1.0, 0.0)
	var local := cam.global_transform.affine_inverse() * target
	var behind := local.z >= -0.05
	var screen_pos := Vector2.ZERO if behind else cam.unproject_position(target)
	var pad := 22.0
	var on_screen := (not behind) \
		and screen_pos.x >= pad and screen_pos.x <= vp_size.x - pad \
		and screen_pos.y >= pad and screen_pos.y <= vp_size.y - pad

	var step := clampf(_last_dt / 0.10, 0.05, 0.35)
	if on_screen:
		_tracker_alpha = maxf(0.0, _tracker_alpha - step)
		_tracker.modulate.a = _tracker_alpha
		_tracker.visible = _tracker_alpha > 0.01
		return

	var center := vp_size * 0.5
	var dir2d := Vector2(local.x, -local.y) if behind else (screen_pos - center)
	if dir2d.length_squared() < 0.0001:
		dir2d = Vector2(0.0, 1.0)
	dir2d = dir2d.normalized()

	var margin_x := 46.0 if _small else 62.0
	var margin_y := 38.0 if _small else 54.0
	var half := Vector2(maxf(12.0, center.x - margin_x), maxf(12.0, center.y - margin_y))
	var tx := half.x / maxf(absf(dir2d.x), 0.0001)
	var ty := half.y / maxf(absf(dir2d.y), 0.0001)
	var edge_pos := center + dir2d * minf(tx, ty)

	_tracker.visible = true
	_tracker_alpha = minf(1.0, _tracker_alpha + step)
	_tracker.modulate.a = _tracker_alpha
	_tracker.position = edge_pos - _tracker.size * 0.5
	_tracker.angle = dir2d.angle()
	_tracker.accent = heat_color(opp_dmg)
	_tracker.pulse = 0.5 + 0.5 * sin(_clock * 7.5)
	_tracker.queue_redraw()

	var dist := cam.global_position.distance_to(target)
	_tracker_dist.text = "%dm" % roundi(dist)
	_tracker_dist.add_theme_color_override("font_color", _tracker.accent)


# ==============================================================================
# Per-Frame & Stock Updates
# ==============================================================================

func update_stocks(me: Body, opp_name: String, opp: Body) -> void:
	_barrier_card.visible = me.armored
	barrier_label.visible = me.armored
	if me.armored:
		var frac := clampf(me.barrier / Kit.BARRIER_MAX, 0.0, 1.0)
		var is_broken := me.barrier <= 0.0
		var is_recharging := (not is_broken) and me.barrier_wait <= 0.0 and me.barrier < Kit.BARRIER_MAX
		var pulse := 0.5 + 0.5 * sin(_clock * (8.5 if is_broken else 6.0))
		barrier_label.text = "◈ BARRIER  %d / %d" % [roundi(me.barrier), roundi(Kit.BARRIER_MAX)]
		if is_broken:
			_barrier_state_label.text = "BROKEN · %.1fs" % maxf(0.0, me.barrier_wait)
			var warn := Color("#ff6f59").lerp(Color("#ffc064"), pulse)
			barrier_label.add_theme_color_override("font_color", warn)
			_barrier_state_label.add_theme_color_override("font_color", warn)
			_barrier_card_style.border_color = Color(warn.r, warn.g, warn.b, 0.72 + 0.25 * pulse)
			_barrier_card_style.shadow_color = Color(1.0, 0.38, 0.24, 0.28 + 0.30 * pulse)
		elif is_recharging:
			_barrier_state_label.text = "RECHARGING"
			var rcol := Color("#5ae8ff").lerp(Color("#ffd678"), 0.28 + 0.32 * pulse)
			barrier_label.add_theme_color_override("font_color", Color("#98f0ff"))
			_barrier_state_label.add_theme_color_override("font_color", rcol)
			_barrier_card_style.border_color = Color(rcol.r, rcol.g, rcol.b, 0.78)
			_barrier_card_style.shadow_color = Color(0.32, 0.88, 1.0, 0.32 + 0.24 * pulse)
		else:
			_barrier_state_label.text = "FULL" if frac >= 0.995 else "ACTIVE"
			barrier_label.add_theme_color_override("font_color", Color("#9beaff"))
			_barrier_state_label.add_theme_color_override("font_color", Color("#4ce6ff") if frac >= 0.995 else Color("#6ec8ff"))
			_barrier_card_style.border_color = Color(0.36, 0.86, 1.0, 0.72)
			_barrier_card_style.shadow_color = Color(0.24, 0.82, 1.0, 0.36)
		_barrier_bar.frac = frac
		_barrier_bar.wait_frac = clampf(1.0 - me.barrier_wait / Kit.BARRIER_DELAY, 0.0, 1.0)
		_barrier_bar.broken = is_broken
		_barrier_bar.recharging = is_recharging
		_barrier_bar.pulse = pulse
		_barrier_bar.queue_redraw()

	var my_d := roundi(me.damage)
	var opp_d := roundi(opp.damage)
	var my_col := heat_color(me.damage)
	var opp_col := heat_color(opp.damage)

	# Player damage % + scale bounce on taking damage
	stocks_label.text = "%d%%" % my_d
	stocks_label.add_theme_color_override("font_color", my_col)
	if _last_my_dmg >= 0.0 and me.damage > _last_my_dmg + 0.01:
		_pop_damage(stocks_label, true)
	_last_my_dmg = me.damage

	# Signature fighter border/capsule tint, switching cleanly to crimson at >=100% danger
	if me.damage >= 100.0:
		var danger_t := clampf((me.damage - 100.0) / 80.0, 0.0, 1.0)
		_player_card_style.border_color = GLASS_BORDER.lerp(Color(1.0, 0.25, 0.30, 0.92), 0.48 + 0.52 * danger_t)
		_set_player_accent(CRIMSON)
	else:
		var acc := fighter_accent(_last_fighter)
		_player_card_style.border_color = GLASS_BORDER.lerp(Color(acc.r, acc.g, acc.b, 0.72), 0.45)
		_set_player_accent(acc)

	# Player stock pips
	if me.stocks != _last_my_stocks:
		_last_my_stocks = me.stocks
		for i in _my_pips.size():
			var pip: Panel = _my_pips[i]
			pip.add_theme_stylebox_override("panel", _pip_active_style if i < me.stocks else _pip_empty_style)

	# Opponent card: name, damage % with pop on hit, glowing stock pips (a CAPTAIN: his BARRIER too)
	_opp_name_label.text = opp_name
	opp_label.text = "%d%%" % opp_d
	if opp.armored:
		opp_label.text += "  ◈%d" % roundi(opp.barrier)
	opp_label.add_theme_color_override("font_color", opp_col)
	if _last_opp_dmg >= 0.0 and opp.damage > _last_opp_dmg + 0.01:
		_pop_damage(opp_label, false)
	_last_opp_dmg = opp.damage

	if opp.stocks != _last_opp_stocks:
		_last_opp_stocks = opp.stocks
		for i in _opp_pips.size():
			var pip: Panel = _opp_pips[i]
			pip.add_theme_stylebox_override("panel", _pip_opp_style if i < opp.stocks else _pip_empty_style)


func _pop_damage(lbl: Label, is_player: bool) -> void:
	if not lbl.is_inside_tree():
		return
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2.ONE * (1.30 if is_player else 1.24)
	if is_player:
		if _my_dmg_tween and _my_dmg_tween.is_valid():
			_my_dmg_tween.kill()
		_my_dmg_tween = lbl.create_tween()
		_my_dmg_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_my_dmg_tween.tween_property(lbl, "scale", Vector2.ONE, 0.22)
	else:
		if _opp_dmg_tween and _opp_dmg_tween.is_valid():
			_opp_dmg_tween.kill()
		_opp_dmg_tween = lbl.create_tween()
		_opp_dmg_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_opp_dmg_tween.tween_property(lbl, "scale", Vector2.ONE, 0.20)


## Per frame: reticle, drag compass, move-name pill, Wizard float bar, recovery pips,
## danger vignette pulse, combo fade, off-screen tracker fallback, and banner fade.
func update(dt: float, player: Node, projectiles: Node, hide_banner := false) -> void:
	_clock += dt
	_last_dt = dt

	# 1. Banner fade & overlay suppression
	if _banner_t > 0.0:
		_banner_t -= dt
		if _banner_t <= 0.0:
			if _banner_tween and _banner_tween.is_valid():
				_banner_tween.kill()
			if banner.is_inside_tree():
				_banner_tween = banner.create_tween().set_parallel(true)
				_banner_tween.tween_property(banner, "modulate:a", 0.0, 0.18)
				_banner_tween.tween_property(_banner_strip, "modulate:a", 0.0, 0.18)
			else:
				banner.modulate.a = 0.0
				_banner_strip.modulate.a = 0.0
	if hide_banner:
		banner.modulate.a = 0.0
		_banner_strip.modulate.a = 0.0

	# 2. Combo widget smooth decay
	if _combo_t > 0.0:
		_combo_t = maxf(0.0, _combo_t - dt)
		if _combo_t < 0.35:
			_combo_panel.modulate.a = _combo_t / 0.35
		else:
			_combo_panel.modulate.a = 1.0
	if hide_banner:
		_combo_panel.modulate.a = 0.0

	# 3. Fighter badge + signature theme + live Status Effect Chips + recovery resource pips
	var pb: Body = player.b
	if player.fighter != _last_fighter:
		_last_fighter = player.fighter
		var info: Dictionary = Fighters.INFO.get(player.fighter, {})
		_fighter_badge.text = String(info.get("short" if _small else "name", player.fighter.to_upper()))
		_apply_fighter_theme(player.fighter, pb.damage >= 100.0)

	_update_status_chips(pb)

	var max_air_jumps: int = Kit.gambler_max_air_jumps(pb) if player.fighter == "gambler" else Tune.MAX_AIR_JUMPS
	var jump_ready: bool = pb.grounded or pb.air_jumps < max_air_jumps
	var up_ready: bool = pb.grounded or not pb.used_up
	var side_ready: bool = pb.grounded or not pb.used_side
	var jump_bonus := max_air_jumps > Tune.MAX_AIR_JUMPS
	var rec_mask := (1 if jump_ready else 0) | (2 if up_ready else 0) | (4 if side_ready else 0) | (8 if jump_bonus else 0)
	if rec_mask != _last_rec_mask:
		_last_rec_mask = rec_mask
		var jump_lbl: Label = _rec_labels["jump"]
		jump_lbl.text = "JUMP+" if jump_bonus else "JUMP"
		_set_rec_pip("jump", jump_ready, MINT)
		_set_rec_pip("up", up_ready, EMBER)
		_set_rec_pip("side", side_ready, SKY)

	# 4. Danger edge-vignette pulse when player damage >= 100%
	var prev_danger := _vignette.danger_strength
	if pb.damage >= 100.0 and not hide_banner:
		var sev := clampf((pb.damage - 100.0) / 80.0, 0.0, 1.0)
		var pulse := 0.55 + 0.45 * sin(_clock * (4.2 + sev * 3.5))
		_vignette.danger_strength = (0.28 + 0.44 * sev) * pulse
		_vignette.queue_redraw()
	elif prev_danger > 0.0:
		_vignette.danger_strength = 0.0
		_vignette.queue_redraw()

	# 5. Aiming state, dynamic crosshair & radial drag compass
	var aim: Dictionary = player.aim
	var on: bool = aim.active
	var kind: String = player.aim_kind() if on else player.swing.kind
	var dir_now: String = aim.dir if on else player.swing.dir
	var holding: bool = not on and projectiles.holding(pb)
	var is_spec: bool = Combat.is_special(kind)
	var is_air: bool = Combat.is_air(kind)
	var swinging: bool = player.swing.phase == "active" or player.swing.phase == "windup"

	# Dynamic reticle
	var charging_arc: bool = player.fighter == "captain" and on and aim.kind == "special" and aim.dir == "neutral"
	var hunch_cue: bool = (not hide_banner) and player.fighter == "spiderguy" and pb.hunch_t > 0.0
	var ret_col := VIOLET if holding else (Color("#4cf2ff") if charging_arc else (Color("#3cf2e0") if hunch_cue else (EMBER if (on and is_spec) else (SKY if (on and is_air) else Color(1, 1, 1, 0.88)))))
	var base_gap := 5.0 if _small else 6.0
	var target_gap := base_gap + (5.5 if swinging else (3.5 if (on and is_spec) else (2.0 if on else 0.0)))
	var target_ring := 0.82 if (on or holding or hunch_cue) else (0.45 if swinging else 0.0)
	var ret_changed := absf(_reticle.gap - target_gap) > 0.05 \
		or absf(_reticle.ring_alpha - target_ring) > 0.01 \
		or _reticle.color != ret_col or _reticle.diamond != (on and is_air)
	_reticle.color = ret_col
	_reticle.gap = move_toward(_reticle.gap, target_gap, dt * 65.0)
	_reticle.ring_alpha = move_toward(_reticle.ring_alpha, target_ring, dt * 7.0)
	_reticle.ring_radius = _reticle.gap + _reticle.tick_len + 3.0
	_reticle.diamond = on and is_air
	if ret_changed:
		_reticle.queue_redraw()

	# Radial drag compass
	compass.modulate.a = move_toward(compass.modulate.a, 1.0 if on else 0.0, dt / 0.10)
	var comp_tint := EMBER if (aim.kind == "special") else (SKY if (on and is_air) else WHITE)
	if compass.modulate.a > 0.01:
		_compass_ring.tint = comp_tint
		_compass_ring.active_dir = aim.dir if on else "neutral"
		_compass_ring.drag_vec = Vector2(float(aim.get("x", 0.0)), float(aim.get("y", 0.0))) if on else Vector2.ZERO
		_compass_ring.queue_redraw()
	for dir: String in arrows:
		var a: Label = arrows[dir]
		var sel: bool = on and aim.dir == dir
		a.add_theme_color_override("font_color", comp_tint if sel else Color(0.85, 0.90, 1.0))
		a.modulate.a = move_toward(a.modulate.a, 1.0 if sel else (0.24 if on else 0.0), dt / 0.07)
		var tgt_scale := 1.32 if sel else 0.95
		a.scale = a.scale.lerp(Vector2.ONE * tgt_scale, minf(1.0, dt * 22.0))

	# 6. Stylized Move-Name Pill with color-coded category chip
	var show_atk: bool = holding or on or player.name_hold > 0.0
	if on or player.name_hold > 0.0:
		var mv := Combat.move(player.fighter, kind, dir_now)
		atk_name.text = Combat.move_name(kind, dir_now, player.fighter) \
			+ ("   (coming in %s)" % mv.todo if mv.has("todo") else "")
		var cat := "special_air" if (is_spec and is_air) else ("special" if is_spec else ("air" if is_air else "normal"))
		var tag_txt := "AIR SPEC" if cat == "special_air" else ("SPECIAL" if cat == "special" else ("AIR" if cat == "air" else "NORMAL"))
		var name_col := EMBER if is_spec else (SKY if is_air else WHITE)
		atk_name.add_theme_color_override("font_color", name_col)
		_set_atk_category(cat, tag_txt, name_col)
	if holding:
		atk_name.text = "HOLDING!  special + drag to throw" if player.device != "pad" else "HOLDING!  LT + flick to throw"
		atk_name.add_theme_color_override("font_color", Color("#e6d4ff"))
		_set_atk_category("grab", "GRAB", VIOLET)
	var target_atk_a := 0.96 if holding else (0.92 if show_atk else 0.0)
	if hide_banner:
		target_atk_a = 0.0
	_atk_pill.modulate.a = move_toward(_atk_pill.modulate.a, target_atk_a, dt / 0.12)
	atk_name.modulate.a = 1.0 if _atk_pill.modulate.a > 0.01 else 0.0

	# 7. Wizard Float Energy Bar + Captain Arc Pistol Charge Bar
	var show_float: bool = (not hide_banner) and player.fighter == "wizard" and not pb.grounded \
		and (pb.floating or pb.float_left < Tune.FLOAT_TIME)
	var show_charge: bool = (not hide_banner) and charging_arc
	if show_charge:
		var charge_frac := clampf(float(aim.get("held", 0.0)) / Kit.CHARGE_FULL, 0.0, 1.0)
		var cpulse := 0.5 + 0.5 * sin(_clock * 14.0)
		var is_full := charge_frac >= 0.995
		_charge_bar.frac = charge_frac
		_charge_bar.pulse = cpulse
		_charge_bar.queue_redraw()
		_charge_val.text = "FULL!" if is_full else ("%d%%" % roundi(charge_frac * 100.0))
		var ccol := Color("#4cf2ff").lerp(Color("#e8ffff"), cpulse * 0.65) if is_full else Color("#8ee6ff")
		_charge_label.add_theme_color_override("font_color", ccol)
		_charge_val.add_theme_color_override("font_color", Color("#ffffff") if is_full else Color("#d4f7ff"))
		_charge_wrap_style.border_color = Color(ccol.r, ccol.g, ccol.b, 0.88 if is_full else 0.68)
		_charge_wrap_style.shadow_color = Color(0.28, 0.90, 1.0, (0.38 + 0.34 * cpulse) if is_full else 0.28)
	_charge_wrap.modulate.a = move_toward(_charge_wrap.modulate.a, 0.98 if show_charge else 0.0, dt / (0.06 if show_charge else 0.12))

	# 7b. Glassmorphic Kit Status Pill + SPIDER-GUY's pulsing HUNCH sixth-sense badge
	var strong := false
	var custom_kit_style := false
	var kit_fg := ICE
	var kit_border := GLASS_BORDER
	var kit_bg := Color(0.04, 0.06, 0.12, 0.84)
	var parts: PackedStringArray = PackedStringArray()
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
				"●".repeat(maxi(0, Kit.CLING_MAX - pb.clings)) + "○".repeat(maxi(0, pb.clings))])
		if pb.hunch_cd > 0.0:
			parts.append("HUNCH %.0fs" % ceilf(pb.hunch_cd))
	if player.fighter == "captain":
		if not pb.grounded:
			parts.append("HOP %s  DODGE %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●"])
	if player.fighter == "cube":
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
			parts.append("RIME " + "▮".repeat(pb.ramp) + "▯".repeat(maxi(0, Kit.RAMP_MAX - pb.ramp)))
		if not pb.grounded:
			parts.append("HOP %s  DASH %s" % ["○" if pb.used_up else "●", "○" if pb.used_side else "●"])
	if player.fighter == "gambler":
		var warn_cc := pb.root_t > 0.0 or pb.web_t > 0.0
		if pb.gamble_buff_t > 0.0:
			match pb.gamble_buff:
				"speed":
					parts.append("⚡ SPEED %.1fs" % pb.gamble_buff_t)
					if not warn_cc:
						custom_kit_style = true
						kit_fg = Color("#7df6ff")
						kit_border = Color(0.30, 0.94, 1.0, 0.84)
						kit_bg = Color(0.03, 0.09, 0.14, 0.88)
				"strength":
					parts.append("★ STRENGTH %.1fs" % pb.gamble_buff_t)
					if not warn_cc:
						custom_kit_style = true
						kit_fg = Color("#ff6b7c")
						kit_border = Color(0.98, 0.28, 0.38, 0.86)
						kit_bg = Color(0.14, 0.04, 0.06, 0.88)
				"jump":
					parts.append("⬆ +1 JUMP %.1fs" % pb.gamble_buff_t)
					if not warn_cc:
						custom_kit_style = true
						kit_fg = Color("#78f7ba")
						kit_border = Color(0.34, 0.95, 0.66, 0.84)
						kit_bg = Color(0.03, 0.11, 0.08, 0.88)
				"jackpot":
					parts.append("777 JACKPOT %.1fs" % pb.gamble_buff_t)
					strong = true
					if not warn_cc:
						var jpulse := 0.5 + 0.5 * sin(_clock * 14.0)
						custom_kit_style = true
						kit_fg = Color("#ffe066").lerp(WHITE, jpulse * 0.28)
						kit_border = Color(1.0, 0.84, 0.28, 0.84 + 0.14 * jpulse)
						kit_bg = Color(0.14, 0.10, 0.03, 0.90)
				_:
					parts.append("SLOTS %.1fs" % pb.gamble_buff_t)
		elif pb.slot_cd > 0.0:
			parts.append("SLOTS %.0fs" % ceilf(pb.slot_cd))

		var ch: int = clampi(pb.rr_chambers, 0, 6)
		if pb.rr_flash_t > 0.0 and pb.rr_last == "bang":
			parts.append("BANG! LIVE!")
			strong = true
			var bpulse := 0.5 + 0.5 * sin(_clock * 24.0)
			custom_kit_style = true
			kit_fg = Color("#ffd95a").lerp(Color("#ff5268"), 0.25 + 0.45 * bpulse)
			kit_border = Color("#ff3b57").lerp(GOLD, 0.45 + 0.45 * bpulse)
			kit_bg = Color(0.18, 0.04, 0.06, 0.92)
		elif pb.rr_flash_t > 0.0 and pb.rr_last == "click":
			parts.append("CLICK! (%d/6)" % ch)
			if not warn_cc:
				custom_kit_style = true
				kit_fg = Color("#f2e8cc")
				kit_border = Color("#e0c47a").lerp(Color("#d8e2f0"), 0.35)
				kit_bg = Color(0.08, 0.08, 0.12, 0.88)
		else:
			parts.append("REVOLVER " + "●".repeat(ch) + "○".repeat(6 - ch))
			if ch == 1 and not custom_kit_style and not warn_cc:
				var tpulse := 0.5 + 0.5 * sin(_clock * 9.0)
				custom_kit_style = true
				kit_fg = Color("#ffd0d8").lerp(Color("#ffe29a"), 0.35 * tpulse)
				kit_border = Color("#f53b57").lerp(GOLD, 0.25 + 0.30 * tpulse)
				kit_bg = Color(0.11, 0.04, 0.07, 0.86)

		if not pb.grounded:
			parts.append("SPLASH %s" % ("○" if pb.used_up else "●"))

	# Tuck Kit Pill neatly beneath Move Pill when neither Float nor Arc Charge bar is visible
	var has_mid_bar: bool = _float_wrap.modulate.a > 0.02 or _charge_wrap.modulate.a > 0.02
	var kit_top := (106.0 if _small else 134.0) if has_mid_bar else (80.0 if _small else 104.0)
	_kit_center.offset_top = kit_top
	_kit_center.offset_bottom = kit_top + (26.0 if _small else 30.0)

	var show_kit := not parts.is_empty() and not hide_banner
	if show_kit:
		kit_label.text = "   ·   ".join(parts)
		var f_acc := fighter_accent(player.fighter)
		if custom_kit_style:
			kit_label.add_theme_color_override("font_color", kit_fg)
			_kit_pill_style.border_color = kit_border
			_kit_pill_style.bg_color = kit_bg
		elif strong:
			kit_label.add_theme_color_override("font_color", Color("#ffd67a"))
			_kit_pill_style.border_color = Color(1.0, 0.80, 0.38, 0.82)
			_kit_pill_style.bg_color = Color(0.10, 0.07, 0.04, 0.86)
		else:
			kit_label.add_theme_color_override("font_color", ICE)
			_kit_pill_style.border_color = Color(f_acc.r, f_acc.g, f_acc.b, 0.56)
			_kit_pill_style.bg_color = Color(0.04, 0.06, 0.12, 0.84)
	_kit_pill.modulate.a = move_toward(_kit_pill.modulate.a, (0.96 if strong else 0.86) if show_kit else 0.0, dt / 0.14)
	kit_label.modulate.a = 1.0 if _kit_pill.modulate.a > 0.01 else 0.0

	# SPIDER-GUY pulsing sixth-sense HUNCH warning badge above reticle
	_hunch_pill.modulate.a = move_toward(_hunch_pill.modulate.a, 1.0 if hunch_cue else 0.0, dt / (0.04 if hunch_cue else 0.18))
	hunch_label.modulate.a = 1.0 if _hunch_pill.modulate.a > 0.01 else 0.0
	if _hunch_pill.modulate.a > 0.01:
		var hpulse := 0.5 + 0.5 * sin(_clock * 20.0)
		_hunch_pill.pivot_offset = _hunch_pill.size * 0.5
		_hunch_pill.scale = Vector2.ONE * (1.0 + 0.07 * hpulse)
		var hcol := Color("#3cf2e0").lerp(Color("#e0fffa"), hpulse * 0.7)
		_hunch_pill_style.border_color = hcol
		_hunch_pill_style.shadow_color = Color(0.24, 0.95, 0.88, 0.35 + 0.45 * hpulse)
		hunch_label.add_theme_color_override("font_color", hcol)

	if show_float:
		var pct := clampf(pb.float_left / Tune.FLOAT_TIME, 0.0, 1.0)
		float_label.text = "FLOAT  %d%%" % roundi(pct * 100.0)
		_float_fill.size.x = maxf(0.0, (_float_bar_w - 2.0) * pct)
		var fill_col := Color("#ff8a9c") if pct < 0.25 else (Color("#e2ccff") if pb.floating else Color("#a788ff"))
		_float_fill_style.bg_color = fill_col
	var tgt_float_a := (0.96 if pb.floating else 0.72) if show_float else 0.0
	_float_wrap.modulate.a = move_toward(_float_wrap.modulate.a, tgt_float_a, dt / 0.14)
	float_label.modulate.a = 1.0 if _float_wrap.modulate.a > 0.01 else 0.0

	# 8. Off-screen Opponent Tracker automatic fallback when main.gd doesn't call update_tracker()
	if _tracker_manual_t > 0.0:
		_tracker_manual_t = maxf(0.0, _tracker_manual_t - dt)
	else:
		var opp_body: Body = player.get("opponent") as Body
		var active_cam: Camera3D = player.get("view_cam") as Camera3D
		if active_cam == null:
			active_cam = player.get("cam") as Camera3D
		if opp_body != null and active_cam != null:
			_update_tracker_impl(active_cam, opp_body.pos, opp_body.damage, (not hide_banner) and opp_body.stocks > 0)
		else:
			_tracker.visible = false


func _apply_fighter_theme(fighter: String, in_danger: bool) -> void:
	var acc := fighter_accent(fighter)
	_fighter_badge.add_theme_color_override("font_color", acc.lerp(WHITE, 0.22))
	_pip_active_style.bg_color = acc
	_pip_active_style.border_color = acc.lerp(WHITE, 0.65)
	_pip_active_style.shadow_color = Color(acc.r, acc.g, acc.b, 0.55)
	if in_danger:
		_set_player_accent(CRIMSON)
	else:
		_set_player_accent(acc)
		_player_card_style.border_color = GLASS_BORDER.lerp(Color(acc.r, acc.g, acc.b, 0.72), 0.45)


func _update_status_chips(pb: Body) -> void:
	var active: Array[String] = []
	if pb.held_t > 0.0:
		active.append("held")
	if pb.root_t > 0.0:
		active.append("rooted")
	if pb.web_t > 0.0:
		active.append("webbed")
	if pb.scorch_t > 0.0:
		active.append("scorched")
	if pb.iced_t > 0.0:
		active.append("iced")
	if pb.brace_t > 0.0:
		active.append("brace")
	if pb.gamble_buff_t > 0.0:
		match pb.gamble_buff:
			"speed":
				active.append("gamble_speed")
			"strength":
				active.append("gamble_strength")
			"jump":
				active.append("gamble_jump")
			"jackpot":
				active.append("gamble_jackpot")
	if pb.invuln > 0.0:
		active.append("invuln")
	if pb.damage >= 100.0:
		active.append("danger")

	var shown_count := mini(active.size(), _status_chips.size())
	var key := ""
	for i in shown_count:
		key += active[i] + ","
	if key != _last_status_key:
		_last_status_key = key
		if shown_count > 0:
			var top_spec: Array = STATUS_SPECS[active[0]]
			var top_col: Color = top_spec[1]
			_status_badge.text = String(top_spec[0])
			_status_badge.add_theme_color_override("font_color", top_col)
		else:
			_status_badge.text = ""
		for i in _status_chips.size():
			var chip: PanelContainer = _status_chips[i]
			if i < shown_count:
				var skey: String = active[i]
				var spec: Array = STATUS_SPECS[skey]
				var fg: Color = spec[1]
				var slbl: Label = _status_chip_labels[i]
				chip.visible = true
				chip.modulate.a = 1.0
				chip.add_theme_stylebox_override("panel", _status_chip_styles[skey])
				slbl.text = String(spec[0])
				slbl.add_theme_color_override("font_color", fg)
			else:
				chip.visible = false

	# Subtle urgency / jackpot shimmer pulse on DANGER, HELD!, or 777! status chips
	for i in shown_count:
		var skey: String = active[i]
		if skey == "danger" or skey == "held" or skey == "gamble_jackpot":
			_status_chips[i].modulate.a = 0.78 + 0.22 * sin(_clock * (12.0 if skey == "gamble_jackpot" else 10.0))


func _set_rec_pip(key: String, ready: bool, on_color: Color) -> void:
	var chip: PanelContainer = _rec_pips[key]
	var lbl: Label = _rec_labels[key]
	chip.add_theme_stylebox_override("panel", _rec_styles[key + "_on"] if ready else _rec_styles["off"])
	lbl.add_theme_color_override("font_color", on_color if ready else SLATE)


func _set_player_accent(c: Color) -> void:
	_player_accent_style.bg_color = c
	_player_accent_style.shadow_color = Color(c.r, c.g, c.b, 0.45)


func _set_atk_category(cat: String, tag_text: String, accent: Color) -> void:
	if _last_atk_cat == cat:
		return
	_last_atk_cat = cat
	_atk_pill.add_theme_stylebox_override("panel", _atk_pill_styles[cat])
	_atk_tag_bg.add_theme_stylebox_override("panel", _atk_tag_styles[cat])
	_atk_tag.text = tag_text
	_atk_tag.add_theme_color_override("font_color", accent)

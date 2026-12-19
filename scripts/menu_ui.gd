class_name MenuUi
extends CanvasLayer
## Interactive Title, 7-Fighter Character Select, Mode Switcher (VS BOT | 2P SPLIT-SCREEN | LAN),
## LAN Host/Join/Auto-Discovery Lobby, Pause Menu, and Post-Match Results Overlay for EDGEFALL.
## Mouse-clickable and keyboard/controller-friendly; driven cleanly by main.gd via refresh(ctx).

const HudScript := preload("res://scripts/hud.gd")

const GOLD := Color("#ffcf4a")
const INK := Color("#e8eefc")
const SKY := Color("#9fdcff")
const TEAL := Color("#4ee0c8")
const MINT := Color("#7bf2b8")
const EMBER := Color("#ff9a3c")
const CRIMSON := Color("#ff5c6a")
const SLATE_TEXT := Color(0.76, 0.83, 0.95, 0.84)
const MUTED_TEXT := Color(0.62, 0.70, 0.84, 0.72)

const FIGHTER_ROLES := {
	"hammer": "ALL-ROUNDER",
	"wizard": "SPELLCASTER",
	"bender": "ELEMENTAL",
	"spiderguy": "ACROBAT",
	"captain": "SOLDIER",
	"cube": "BUILDER",
	"gambler": "HIGH ROLLER",
}

# ---- Signals ----
signal mode_selected(m: String)
signal fighter_selected(fighter: String, slot: int)
signal bot_fighter_cycled(step: int)
signal theme_cycled(step: int)
signal play_pressed
signal resume_pressed
signal back_to_menu_pressed
signal mute_toggled
signal lan_host_pressed(port: int)
signal lan_join_pressed(ip: String, port: int)
signal lan_cancel_pressed
signal lan_ready_toggled
signal lan_start_pressed

# ---- Public Backwards-Compatible UI Nodes ----
var overlay: ColorRect
var title_label: Label
var results_box: VBoxContainer
var results_grid: GridContainer
var prompt_label: Label
var mode_label: Label
var fighter_label: Label
var fighter_blurb: Label
var keys_label: Label
var debug_label: Label
var ip_edit: LineEdit
var port_edit: LineEdit

# ---- Internal Layout Nodes ----
var _built := false
var _overlay_card: PanelContainer
var _subtitle_label: Label
var _results_card: PanelContainer

var _mode_section: VBoxContainer
var _mode_buttons: Dictionary = {}        # mode_key -> Button

var _fighter_card: PanelContainer
var _fighter_grid: GridContainer
var _fighter_cards: Dictionary = {}       # fighter_key -> Dictionary of nodes
var _p2_row: HBoxContainer
var _p2_name_label: Label

var _options_row: HBoxContainer
var _bot_pill: PanelContainer
var _bot_val_label: Label
var _arena_pill: PanelContainer
var _arena_val_label: Label

var _lan_panel: VBoxContainer
var _lan_setup_row: HBoxContainer
var _lan_setup_status_lbl: Label
var _lan_local_ip_label: Label
var _lan_games_list: VBoxContainer
var _lan_empty_label: Label

var _lan_lobby_box: VBoxContainer
var _lan_status_pill: PanelContainer
var _lan_status_style: StyleBoxFlat
var _lan_status_label: Label
var _lan_host_bar: ColorRect
var _lan_host_fighter_lbl: Label
var _lan_client_bar: ColorRect
var _lan_client_fighter_lbl: Label
var _lan_client_ready_pill: PanelContainer
var _lan_client_ready_style: StyleBoxFlat
var _lan_client_ready_lbl: Label
var _lan_host_actions: HBoxContainer
var _lan_start_btn: Button
var _lan_client_actions: HBoxContainer
var _lan_ready_btn: Button

var _play_row: HBoxContainer
var _play_btn: Button
var _pause_row: HBoxContainer
var _mute_btn: Button
var _keys_card: PanelContainer

# ---- Cached Pre-Built Styles (zero per-frame allocations) ----
var _style_btn_gold: Dictionary = {}
var _style_btn_cyan: Dictionary = {}
var _style_btn_mint: Dictionary = {}
var _style_btn_danger: Dictionary = {}
var _style_btn_ghost: Dictionary = {}
var _style_mode_inactive: Dictionary = {}
var _style_mode_dim: Dictionary = {}
var _style_mode_active: Dictionary = {}   # mode_key -> {normal, hover, pressed}
var _style_fighter_idle: Dictionary = {}  # fighter_key -> {normal, hover, pressed}
var _style_fighter_sel: Dictionary = {}   # fighter_key -> {normal, hover, pressed}
var _badge_styles: Dictionary = {}        # tag_kind -> StyleBoxFlat

# ---- Dirty-State Tracking ----
var _cur_mode := "bot"
var _cur_p2_fighter := "hammer"
var _last_card_accent := Color.TRANSPARENT
var _last_card_width := -1.0
var _last_mode_sig := ""
var _last_roster_sig := ""
var _last_header_sig := ""
var _last_lan_ips_sig := ""
var _last_lan_games_sig := ""
var _last_lan_lobby_sig := ""
var _last_ready_state := -1
var _last_muted_state := -1


func _init() -> void:
	layer = 10


func _ready() -> void:
	build()


# ==============================================================================
# Public API
# ==============================================================================

func build() -> void:
	if _built:
		return
	_built = true
	layer = 10
	_init_styles()

	# 1. Top-Left Telemetry (visible during gameplay when overlay is hidden)
	debug_label = HudScript.label(13, Color(0.86, 0.91, 1.0, 0.72), 3)
	debug_label.position = Vector2(16, 12)
	add_child(debug_label)

	# 2. Full-Screen Dark-Glass Backdrop
	overlay = ColorRect.new()
	overlay.color = Color(0.02, 0.04, 0.09, 0.70)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(_on_backdrop_input)
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(center)

	# 3. Center Hero Card
	_overlay_card = PanelContainer.new()
	_overlay_card.custom_minimum_size = Vector2(920, 0)
	_overlay_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_card_accent(GOLD)
	center.add_child(_overlay_card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	_overlay_card.add_child(col)

	_build_header(col)
	_build_results_section(col)
	_build_mode_section(col)
	_build_fighter_section(col)
	_build_options_row(col)
	_build_lan_section(col)
	_build_action_rows(col)
	_build_controls_footer(col)


func fill_results(rows: Array) -> void:
	if results_grid == null:
		return
	for c: Node in results_grid.get_children():
		results_grid.remove_child(c)
		c.queue_free()
	for entry: Variant in rows:
		if not (entry is Array):
			continue
		var r: Array = entry as Array
		if r.size() < 2:
			continue
		var k_txt: String = str(r[0])
		var v_txt: String = str(r[1])
		var v_col: Color = r[2] as Color if (r.size() >= 3 and r[2] is Color) else INK
		var pair: Array = HudScript.style_stat_row(k_txt, v_txt, v_col, 14)
		var k_lbl: Label = pair[0] as Label
		var v_lbl: Label = pair[1] as Label
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		results_grid.add_child(k_lbl)
		results_grid.add_child(v_lbl)


func is_text_focused() -> bool:
	return (ip_edit != null and ip_edit.has_focus()) or (port_edit != null and port_edit.has_focus())


func get_port() -> int:
	if port_edit == null:
		return 7777
	var txt: String = port_edit.text.strip_edges()
	if txt.is_valid_int():
		var p: int = txt.to_int()
		if p >= 1 and p <= 65535:
			return p
	return 7777


func get_ip() -> String:
	if ip_edit == null:
		return "127.0.0.1"
	var txt: String = ip_edit.text.strip_edges()
	return "127.0.0.1" if txt.is_empty() else txt


func refresh(ctx: Dictionary) -> void:
	if not _built:
		build()
	var vis: bool = bool(ctx.get("visible", false))
	overlay.visible = vis
	if not vis:
		if is_text_focused():
			if ip_edit != null:
				ip_edit.release_focus()
			if port_edit != null:
				port_edit.release_focus()
		return

	var st: String = str(ctx.get("state", "menu"))
	var m: String = str(ctx.get("mode", "bot"))
	var p1_f: String = _valid_fighter(str(ctx.get("p1_fighter", "hammer")))
	var p2_f: String = _valid_fighter(str(ctx.get("p2_fighter", "hammer")))
	var bot_pick: String = str(ctx.get("bot_pick", "hammer"))
	var theme_name: String = str(ctx.get("theme_name", World.THEME_NAMES["golden"]))
	var pad_ok: bool = bool(ctx.get("pad_ok", false))
	var won: bool = bool(ctx.get("won", false))
	var winner: int = int(ctx.get("winner", 1))
	var muted: bool = bool(ctx.get("muted", false))

	var lan_role: String = str(ctx.get("lan_role", "none"))
	var lan_connected: bool = bool(ctx.get("lan_connected", false))
	var lan_status: String = str(ctx.get("lan_status", ""))
	var lan_local_ips: Array = ctx.get("lan_local_ips", []) as Array if (ctx.get("lan_local_ips") is Array) else []
	var lan_games: Array = ctx.get("lan_games", []) as Array if (ctx.get("lan_games") is Array) else []
	var lan_host_f: String = _valid_fighter(str(ctx.get("lan_host_fighter", p1_f)))
	var lan_client_f: String = _valid_fighter(str(ctx.get("lan_client_fighter", p2_f)))
	var lan_client_ready: bool = bool(ctx.get("lan_client_ready", false))

	_cur_mode = m
	_cur_p2_fighter = p2_f

	var is_over: bool = st == "over"
	var is_menu: bool = st == "menu"
	var is_pause: bool = not is_menu and not is_over
	var picking: bool = is_menu or is_over
	var in_lan: bool = m == "lan"
	var in_lan_lobby: bool = in_lan and lan_role != "none"

	# Card width: sleek compact modal when paused, full hero card on title/results
	var target_w: float = 640.0 if is_pause else 920.0
	if not is_equal_approx(_last_card_width, target_w):
		_last_card_width = target_w
		_overlay_card.custom_minimum_size = Vector2(target_w, 0.0)

	# Section visibility
	_results_card.visible = is_over
	results_box.visible = is_over
	_mode_section.visible = picking and not in_lan_lobby
	mode_label.visible = picking and not in_lan_lobby
	_fighter_card.visible = picking
	fighter_label.visible = picking
	fighter_blurb.visible = picking
	_p2_row.visible = picking and m == "versus"

	var show_bot_opt: bool = picking and m == "bot"
	var show_arena_opt: bool = picking and (m != "lan" or lan_role == "none" or lan_role == "host")
	_options_row.visible = show_bot_opt or show_arena_opt
	_bot_pill.visible = show_bot_opt
	_arena_pill.visible = show_arena_opt

	_lan_panel.visible = picking and in_lan
	_play_row.visible = picking and not in_lan
	_pause_row.visible = is_pause
	prompt_label.visible = not (picking and in_lan)
	_keys_card.visible = is_pause or (is_menu and not in_lan)
	keys_label.visible = _keys_card.visible

	# Active hero fighter (determines accent & blurb)
	var active_f: String = p1_f
	if in_lan and lan_role == "client":
		active_f = lan_client_f
	elif in_lan and lan_role == "host":
		active_f = lan_host_f

	# Update Header & Card Accent
	_refresh_header(st, m, active_f, lan_role, won, winner)

	# Update Mode Buttons
	if _mode_section.visible:
		_refresh_modes(m, pad_ok)

	# Update 7-Fighter Roster & Blurb
	if picking:
		_refresh_roster(m, p1_f, p2_f, bot_pick, lan_role, lan_connected, lan_host_f, lan_client_f, active_f)

	# Update Match Options
	if _options_row.visible:
		if show_bot_opt:
			var rival_name: String = "RANDOM" if bot_pick == "random" else _fighter_name(bot_pick)
			_bot_val_label.text = rival_name
			var bot_col: Color = SKY if bot_pick == "random" else HudScript.fighter_accent(bot_pick)
			_bot_val_label.add_theme_color_override("font_color", bot_col)
		if show_arena_opt:
			_arena_val_label.text = theme_name.to_upper()

	# Update LAN Panel
	if _lan_panel.visible:
		_refresh_lan(lan_role, lan_connected, lan_status, lan_local_ips, lan_games, lan_host_f, lan_client_f, lan_client_ready)

	# Update Primary CTA / Pause buttons
	if _play_row.visible:
		_play_btn.text = "REMATCH" if is_over else "FIGHT!"
		prompt_label.text = "Click REMATCH, press Enter, or press A" if is_over else "Click FIGHT!, press Enter, or press A"
	elif is_pause:
		prompt_label.text = "Press Esc, Enter, or A to resume"
		_refresh_mute_button(muted)


# ==============================================================================
# Builders
# ==============================================================================

func _build_header(parent: VBoxContainer) -> void:
	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 2)
	parent.add_child(header)

	title_label = HudScript.label(52, INK, 7)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.08, 0.18, 0.85))
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	title_label.text = "EDGEFALL"
	header.add_child(title_label)

	_subtitle_label = HudScript.label(12, SKY, 2)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.text = "FIRST-PERSON SKY-CITADEL PLATFORM FIGHTER"
	header.add_child(_subtitle_label)


func _build_results_section(parent: VBoxContainer) -> void:
	_results_card = PanelContainer.new()
	_results_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var res_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.03, 0.05, 0.11, 0.86),
		Color(GOLD.r, GOLD.g, GOLD.b, 0.42),
		12, 1, 8
	)
	res_sb.content_margin_left = 24
	res_sb.content_margin_right = 24
	res_sb.content_margin_top = 10
	res_sb.content_margin_bottom = 10
	_results_card.add_theme_stylebox_override("panel", res_sb)
	parent.add_child(_results_card)

	results_box = VBoxContainer.new()
	results_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_results_card.add_child(results_box)

	var grid_center := CenterContainer.new()
	results_box.add_child(grid_center)

	results_grid = GridContainer.new()
	results_grid.columns = 2
	results_grid.custom_minimum_size = Vector2(460, 0)
	results_grid.add_theme_constant_override("h_separation", 42)
	results_grid.add_theme_constant_override("v_separation", 4)
	grid_center.add_child(results_grid)


func _build_mode_section(parent: VBoxContainer) -> void:
	_mode_section = VBoxContainer.new()
	_mode_section.alignment = BoxContainer.ALIGNMENT_CENTER
	_mode_section.add_theme_constant_override("separation", 5)
	parent.add_child(_mode_section)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	_mode_section.add_child(bar)

	var specs: Array = [
		["bot", "VS BOT"],
		["versus", "2P SPLIT-SCREEN"],
		["lan", "LAN MULTIPLAYER"],
	]
	for item: Variant in specs:
		var sp: Array = item as Array
		var key: String = str(sp[0])
		var caption: String = str(sp[1])
		var btn := _make_button(caption, 14, Vector2(210, 36), _style_mode_inactive)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: mode_selected.emit(key))
		bar.add_child(btn)
		_mode_buttons[key] = btn

	mode_label = HudScript.label(12, MUTED_TEXT, 2)
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_section.add_child(mode_label)


func _build_fighter_section(parent: VBoxContainer) -> void:
	_fighter_card = PanelContainer.new()
	var fig_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.05, 0.08, 0.15, 0.88),
		Color(0.48, 0.62, 0.86, 0.36),
		12, 1, 10
	)
	fig_sb.content_margin_left = 14
	fig_sb.content_margin_right = 14
	fig_sb.content_margin_top = 10
	fig_sb.content_margin_bottom = 10
	_fighter_card.add_theme_stylebox_override("panel", fig_sb)
	parent.add_child(_fighter_card)

	var fig_col := VBoxContainer.new()
	fig_col.alignment = BoxContainer.ALIGNMENT_CENTER
	fig_col.add_theme_constant_override("separation", 7)
	_fighter_card.add_child(fig_col)

	_fighter_grid = GridContainer.new()
	_fighter_grid.columns = 7
	_fighter_grid.add_theme_constant_override("h_separation", 7)
	_fighter_grid.add_theme_constant_override("v_separation", 7)
	fig_col.add_child(_fighter_grid)

	for f: String in Fighters.ORDER:
		var accent: Color = HudScript.fighter_accent(f)
		var info: Dictionary = Fighters.INFO.get(f, {}) as Dictionary
		var short_name: String = str(info.get("short", f.to_upper()))
		var role_name: String = str(FIGHTER_ROLES.get(f, "FIGHTER"))

		var card_btn := Button.new()
		card_btn.text = ""
		card_btn.focus_mode = Control.FOCUS_NONE
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_btn.custom_minimum_size = Vector2(114, 70)
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_apply_button_styles(card_btn, _style_fighter_idle[f] as Dictionary)
		card_btn.pressed.connect(func() -> void: fighter_selected.emit(f, 1))
		card_btn.gui_input.connect(func(ev: InputEvent) -> void:
			if _cur_mode == "versus" and ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
					fighter_selected.emit(f, 2)
		)
		_fighter_grid.add_child(card_btn)

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 6)
		margin.add_theme_constant_override("margin_right", 6)
		margin.add_theme_constant_override("margin_top", 5)
		margin.add_theme_constant_override("margin_bottom", 5)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(margin)

		var inner := VBoxContainer.new()
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 2)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(inner)

		var top_bar := ColorRect.new()
		top_bar.custom_minimum_size = Vector2(0, 4)
		top_bar.color = accent
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(top_bar)

		var badge_row := HBoxContainer.new()
		badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
		badge_row.custom_minimum_size = Vector2(0, 16)
		badge_row.add_theme_constant_override("separation", 4)
		badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(badge_row)

		var b1_pill := PanelContainer.new()
		b1_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b1_pill.visible = false
		var b1_lbl := HudScript.label(9, Color(0.05, 0.06, 0.10), 0)
		b1_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b1_pill.add_child(b1_lbl)
		badge_row.add_child(b1_pill)

		var b2_pill := PanelContainer.new()
		b2_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b2_pill.visible = false
		var b2_lbl := HudScript.label(9, Color(0.05, 0.06, 0.10), 0)
		b2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b2_pill.add_child(b2_lbl)
		badge_row.add_child(b2_pill)

		var name_lbl := HudScript.label(13, INK, 3)
		name_lbl.text = short_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		inner.add_child(name_lbl)

		var role_lbl := HudScript.label(9, MUTED_TEXT, 1)
		role_lbl.text = role_name
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.clip_text = true
		inner.add_child(role_lbl)

		_fighter_cards[f] = {
			"btn": card_btn,
			"name": name_lbl,
			"role": role_lbl,
			"b1_pill": b1_pill,
			"b1_lbl": b1_lbl,
			"b2_pill": b2_pill,
			"b2_lbl": b2_lbl,
		}

	# Selected fighter full name & blurb
	fighter_label = HudScript.label(21, GOLD, 4)
	fighter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fig_col.add_child(fighter_label)

	fighter_blurb = HudScript.label(13, SLATE_TEXT, 2)
	fighter_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fighter_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fig_col.add_child(fighter_blurb)

	# Split-screen P2 quick-picker row (mouse-friendly + right-click support)
	_p2_row = HBoxContainer.new()
	_p2_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_p2_row.add_theme_constant_override("separation", 8)
	_p2_row.visible = false
	fig_col.add_child(_p2_row)

	var p2_tag := HudScript.label(12, SKY, 2)
	p2_tag.text = "P2 FIGHTER (or Right-Click card):"
	_p2_row.add_child(p2_tag)

	var p2_prev := _make_button("◀", 13, Vector2(30, 26), _style_btn_ghost)
	p2_prev.pressed.connect(func() -> void: _cycle_p2(-1))
	_p2_row.add_child(p2_prev)

	_p2_name_label = HudScript.label(14, SKY, 3)
	_p2_name_label.custom_minimum_size = Vector2(180, 0)
	_p2_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p2_row.add_child(_p2_name_label)

	var p2_next := _make_button("▶", 13, Vector2(30, 26), _style_btn_ghost)
	p2_next.pressed.connect(func() -> void: _cycle_p2(1))
	_p2_row.add_child(p2_next)


func _build_options_row(parent: VBoxContainer) -> void:
	_options_row = HBoxContainer.new()
	_options_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_options_row.add_theme_constant_override("separation", 14)
	parent.add_child(_options_row)

	# Rival Bot selector pill
	_bot_pill = _make_option_pill("RIVAL BOT", func() -> void: bot_fighter_cycled.emit(-1), func() -> void: bot_fighter_cycled.emit(1))
	_bot_val_label = _bot_pill.get_meta("val_label") as Label
	_options_row.add_child(_bot_pill)

	# Arena theme selector pill
	_arena_pill = _make_option_pill("ARENA", func() -> void: theme_cycled.emit(-1), func() -> void: theme_cycled.emit(1))
	_arena_val_label = _arena_pill.get_meta("val_label") as Label
	_arena_val_label.add_theme_color_override("font_color", SKY)
	_options_row.add_child(_arena_pill)


func _make_option_pill(prefix: String, on_prev: Callable, on_next: Callable) -> PanelContainer:
	var pill := PanelContainer.new()
	var sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.05, 0.08, 0.16, 0.84),
		Color(0.45, 0.62, 0.88, 0.34),
		10, 1, 4
	)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	pill.add_child(row)

	var prev_btn := _make_button("◀", 12, Vector2(28, 24), _style_btn_ghost)
	prev_btn.pressed.connect(on_prev)
	row.add_child(prev_btn)

	var k_lbl := HudScript.label(11, MUTED_TEXT, 2)
	k_lbl.text = prefix + ":"
	row.add_child(k_lbl)

	var v_lbl := HudScript.label(13, GOLD, 3)
	v_lbl.custom_minimum_size = Vector2(146, 0)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(v_lbl)

	var next_btn := _make_button("▶", 12, Vector2(28, 24), _style_btn_ghost)
	next_btn.pressed.connect(on_next)
	row.add_child(next_btn)

	pill.set_meta("val_label", v_lbl)
	return pill


func _build_lan_section(parent: VBoxContainer) -> void:
	_lan_panel = VBoxContainer.new()
	_lan_panel.add_theme_constant_override("separation", 8)
	_lan_panel.visible = false
	parent.add_child(_lan_panel)

	# --- State A: Host / Join Setup (lan_role == "none") ---
	_lan_setup_row = HBoxContainer.new()
	_lan_setup_row.add_theme_constant_override("separation", 12)
	_lan_panel.add_child(_lan_setup_row)

	# Left Sub-Card: HOST A LAN GAME
	var host_card := _make_glass_subcard(TEAL)
	host_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lan_setup_row.add_child(host_card)

	var host_col := VBoxContainer.new()
	host_col.add_theme_constant_override("separation", 8)
	host_card.add_child(host_col)

	var host_hdr := HudScript.label(13, TEAL, 3)
	host_hdr.text = "HOST A LAN GAME"
	host_col.add_child(host_hdr)

	_lan_local_ip_label = HudScript.label(12, SLATE_TEXT, 2)
	_lan_local_ip_label.text = "Your LAN IP: 127.0.0.1"
	_lan_local_ip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_col.add_child(_lan_local_ip_label)

	var port_row := HBoxContainer.new()
	port_row.add_theme_constant_override("separation", 8)
	host_col.add_child(port_row)

	var port_lbl := HudScript.label(12, MUTED_TEXT, 2)
	port_lbl.text = "PORT"
	port_row.add_child(port_lbl)

	port_edit = _make_line_edit("7777", "7777", 92)
	port_edit.max_length = 5
	port_edit.text_submitted.connect(func(_t: String) -> void: port_edit.release_focus())
	port_row.add_child(port_edit)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host_col.add_child(spacer)

	var host_btn := _make_button("HOST LAN GAME", 15, Vector2(0, 38), _style_btn_cyan)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(func() -> void: lan_host_pressed.emit(get_port()))
	host_col.add_child(host_btn)

	# Right Sub-Card: JOIN A LAN GAME
	var join_card := _make_glass_subcard(SKY)
	join_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_card.size_flags_stretch_ratio = 1.25
	_lan_setup_row.add_child(join_card)

	var join_col := VBoxContainer.new()
	join_col.add_theme_constant_override("separation", 6)
	join_card.add_child(join_col)

	var join_hdr := HudScript.label(13, SKY, 3)
	join_hdr.text = "JOIN A LAN GAME"
	join_col.add_child(join_hdr)

	var scroll_wrap := PanelContainer.new()
	var sc_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.02, 0.04, 0.09, 0.78),
		Color(0.40, 0.56, 0.80, 0.25),
		8, 1, 0
	)
	sc_sb.content_margin_left = 6
	sc_sb.content_margin_right = 6
	sc_sb.content_margin_top = 4
	sc_sb.content_margin_bottom = 4
	scroll_wrap.add_theme_stylebox_override("panel", sc_sb)
	join_col.add_child(scroll_wrap)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 74)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_wrap.add_child(scroll)

	_lan_games_list = VBoxContainer.new()
	_lan_games_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lan_games_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_lan_games_list)

	_lan_empty_label = HudScript.label(12, MUTED_TEXT, 1)
	_lan_empty_label.text = "Scanning LAN for Edgefall hosts..."
	_lan_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lan_empty_label.custom_minimum_size = Vector2(0, 62)
	_lan_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lan_games_list.add_child(_lan_empty_label)

	var direct_row := HBoxContainer.new()
	direct_row.add_theme_constant_override("separation", 6)
	join_col.add_child(direct_row)

	var ip_lbl := HudScript.label(12, MUTED_TEXT, 2)
	ip_lbl.text = "IP"
	direct_row.add_child(ip_lbl)

	ip_edit = _make_line_edit("127.0.0.1", "192.168.1.x", 140)
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_edit.text_submitted.connect(func(_t: String) -> void:
		ip_edit.release_focus()
		lan_join_pressed.emit(get_ip(), get_port())
	)
	direct_row.add_child(ip_edit)

	var connect_btn := _make_button("CONNECT", 13, Vector2(104, 32), _style_btn_cyan)
	connect_btn.pressed.connect(func() -> void: lan_join_pressed.emit(get_ip(), get_port()))
	direct_row.add_child(connect_btn)

	_lan_setup_status_lbl = HudScript.label(12, EMBER, 2)
	_lan_setup_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lan_setup_status_lbl.visible = false
	_lan_panel.add_child(_lan_setup_status_lbl)

	# --- State B: Active LAN Lobby (lan_role != "none") ---
	_lan_lobby_box = VBoxContainer.new()
	_lan_lobby_box.add_theme_constant_override("separation", 8)
	_lan_lobby_box.visible = false
	_lan_panel.add_child(_lan_lobby_box)

	# Status Pill
	_lan_status_pill = PanelContainer.new()
	_lan_status_style = HudScript.make_panel_style(
		Color(0.04, 0.10, 0.16, 0.88),
		Color(TEAL.r, TEAL.g, TEAL.b, 0.65),
		10, 1, 6
	)
	_lan_status_style.content_margin_left = 14
	_lan_status_style.content_margin_right = 14
	_lan_status_style.content_margin_top = 6
	_lan_status_style.content_margin_bottom = 6
	_lan_status_pill.add_theme_stylebox_override("panel", _lan_status_style)
	_lan_lobby_box.add_child(_lan_status_pill)

	_lan_status_label = HudScript.label(13, INK, 2)
	_lan_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lan_status_pill.add_child(_lan_status_label)

	# Side-by-side Matchup Plate
	var matchup_row := HBoxContainer.new()
	matchup_row.alignment = BoxContainer.ALIGNMENT_CENTER
	matchup_row.add_theme_constant_override("separation", 12)
	_lan_lobby_box.add_child(matchup_row)

	var host_plate := _make_glass_subcard(GOLD)
	host_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	matchup_row.add_child(host_plate)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	host_plate.add_child(hp_row)
	_lan_host_bar = ColorRect.new()
	_lan_host_bar.custom_minimum_size = Vector2(5, 34)
	_lan_host_bar.color = GOLD
	hp_row.add_child(_lan_host_bar)
	var hp_col := VBoxContainer.new()
	hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col.add_theme_constant_override("separation", 1)
	hp_row.add_child(hp_col)
	var hp_tag := HudScript.label(10, GOLD, 2)
	hp_tag.text = "HOST (P1)"
	hp_col.add_child(hp_tag)
	_lan_host_fighter_lbl = HudScript.label(16, INK, 3)
	_lan_host_fighter_lbl.text = "HAMMER"
	hp_col.add_child(_lan_host_fighter_lbl)

	var vs_lbl := HudScript.label(18, GOLD, 4)
	vs_lbl.text = "VS"
	matchup_row.add_child(vs_lbl)

	var client_plate := _make_glass_subcard(SKY)
	client_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	matchup_row.add_child(client_plate)
	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 10)
	client_plate.add_child(cp_row)
	_lan_client_bar = ColorRect.new()
	_lan_client_bar.custom_minimum_size = Vector2(5, 34)
	_lan_client_bar.color = SKY
	cp_row.add_child(_lan_client_bar)
	var cp_col := VBoxContainer.new()
	cp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_col.add_theme_constant_override("separation", 1)
	cp_row.add_child(cp_col)
	var cp_tag := HudScript.label(10, SKY, 2)
	cp_tag.text = "CLIENT (P2)"
	cp_col.add_child(cp_tag)
	_lan_client_fighter_lbl = HudScript.label(16, INK, 3)
	_lan_client_fighter_lbl.text = "Waiting for rival..."
	cp_col.add_child(_lan_client_fighter_lbl)

	_lan_client_ready_pill = PanelContainer.new()
	_lan_client_ready_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lan_client_ready_style = HudScript.make_panel_style(
		Color(0.24, 0.16, 0.04, 0.90),
		Color(EMBER.r, EMBER.g, EMBER.b, 0.75),
		7, 1, 0
	)
	_lan_client_ready_style.content_margin_left = 8
	_lan_client_ready_style.content_margin_right = 8
	_lan_client_ready_style.content_margin_top = 3
	_lan_client_ready_style.content_margin_bottom = 3
	_lan_client_ready_pill.add_theme_stylebox_override("panel", _lan_client_ready_style)
	cp_row.add_child(_lan_client_ready_pill)

	_lan_client_ready_lbl = HudScript.label(11, EMBER, 2)
	_lan_client_ready_lbl.text = "NOT READY"
	_lan_client_ready_pill.add_child(_lan_client_ready_lbl)

	# Host Action Buttons
	_lan_host_actions = HBoxContainer.new()
	_lan_host_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_lan_host_actions.add_theme_constant_override("separation", 12)
	_lan_lobby_box.add_child(_lan_host_actions)

	_lan_start_btn = _make_button("START LAN MATCH", 16, Vector2(250, 40), _style_btn_gold)
	_lan_start_btn.pressed.connect(func() -> void: lan_start_pressed.emit())
	_lan_host_actions.add_child(_lan_start_btn)

	var stop_host_btn := _make_button("STOP HOSTING", 14, Vector2(164, 40), _style_btn_danger)
	stop_host_btn.pressed.connect(func() -> void: lan_cancel_pressed.emit())
	_lan_host_actions.add_child(stop_host_btn)

	# Client Action Buttons
	_lan_client_actions = HBoxContainer.new()
	_lan_client_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_lan_client_actions.add_theme_constant_override("separation", 12)
	_lan_lobby_box.add_child(_lan_client_actions)

	_lan_ready_btn = _make_button("READY UP", 16, Vector2(220, 40), _style_btn_cyan)
	_lan_ready_btn.pressed.connect(func() -> void: lan_ready_toggled.emit())
	_lan_client_actions.add_child(_lan_ready_btn)

	var disc_btn := _make_button("DISCONNECT", 14, Vector2(160, 40), _style_btn_danger)
	disc_btn.pressed.connect(func() -> void: lan_cancel_pressed.emit())
	_lan_client_actions.add_child(disc_btn)


func _build_action_rows(parent: VBoxContainer) -> void:
	# Title / Results Primary CTA (VS BOT / 2P)
	_play_row = HBoxContainer.new()
	_play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_play_row.add_theme_constant_override("separation", 12)
	parent.add_child(_play_row)

	_play_btn = _make_button("FIGHT!", 20, Vector2(260, 44), _style_btn_gold)
	_play_btn.pressed.connect(func() -> void: play_pressed.emit())
	_play_row.add_child(_play_btn)

	# Pause Menu Actions
	_pause_row = HBoxContainer.new()
	_pause_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_row.add_theme_constant_override("separation", 12)
	_pause_row.visible = false
	parent.add_child(_pause_row)

	var resume_btn := _make_button("RESUME", 17, Vector2(180, 42), _style_btn_gold)
	resume_btn.pressed.connect(func() -> void: resume_pressed.emit())
	_pause_row.add_child(resume_btn)

	_mute_btn = _make_button("AUDIO: ON", 14, Vector2(160, 42), _style_btn_ghost)
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	_pause_row.add_child(_mute_btn)

	var menu_btn := _make_button("MAIN MENU", 14, Vector2(160, 42), _style_btn_danger)
	menu_btn.pressed.connect(func() -> void: back_to_menu_pressed.emit())
	_pause_row.add_child(menu_btn)

	prompt_label = HudScript.label(13, Color(GOLD.r, GOLD.g, GOLD.b, 0.90), 3)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(prompt_label)


func _build_controls_footer(parent: VBoxContainer) -> void:
	_keys_card = PanelContainer.new()
	_keys_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.03, 0.05, 0.10, 0.72),
		Color(0.45, 0.58, 0.82, 0.25),
		10, 1, 0
	)
	keys_sb.content_margin_left = 14
	keys_sb.content_margin_right = 14
	keys_sb.content_margin_top = 7
	keys_sb.content_margin_bottom = 7
	_keys_card.add_theme_stylebox_override("panel", keys_sb)
	parent.add_child(_keys_card)

	keys_label = HudScript.label(12, Color(0.84, 0.89, 0.98, 0.80), 2)
	keys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_label.text = "WASD Move · Shift Sprint · Space Jump (×2 air / hold float) · Hold LMB Normal / RMB Special + Drag ↑↓←→ · Esc Pause · M Mute\n" \
		+ "Controller: L-Stick Move · R-Stick Look · A Jump · LB Sprint · RT/LT + R-Stick Flick · Ring-out your rival 3 times to win"
	_keys_card.add_child(keys_label)


# ==============================================================================
# Refresh Helpers (Dirty-Checked)
# ==============================================================================

func _refresh_header(st: String, m: String, active_f: String, lan_role: String, won: bool, winner: int) -> void:
	var sig: String = "%s|%s|%s|%s|%s|%d" % [st, m, active_f, lan_role, str(won), winner]
	if sig == _last_header_sig:
		return
	_last_header_sig = sig

	var card_accent: Color = GOLD
	if st == "menu":
		title_label.text = "EDGEFALL"
		title_label.add_theme_color_override("font_color", INK)
		title_label.add_theme_color_override("font_shadow_color", Color("#2a548f"))
		card_accent = HudScript.fighter_accent(active_f)
		_subtitle_label.visible = true
		if m == "lan":
			if lan_role == "host":
				_subtitle_label.text = "LAN HOST LOBBY · SELECT YOUR FIGHTER & ARENA"
			elif lan_role == "client":
				_subtitle_label.text = "LAN CLIENT LOBBY · SELECT YOUR FIGHTER & READY UP"
			else:
				_subtitle_label.text = "LAN MULTIPLAYER · HOST OR JOIN ON YOUR LOCAL NETWORK"
		elif m == "versus":
			_subtitle_label.text = "2P LOCAL SPLIT-SCREEN · KEYBOARD + CONTROLLER"
		else:
			_subtitle_label.text = "FIRST-PERSON SKY-CITADEL PLATFORM FIGHTER"
	elif st == "over":
		_subtitle_label.visible = false
		if m == "versus":
			title_label.text = "PLAYER %d WINS" % winner
			title_label.add_theme_color_override("font_color", GOLD)
			title_label.add_theme_color_override("font_shadow_color", Color("#a2410f"))
			card_accent = GOLD
		elif m == "lan":
			title_label.text = "LAN VICTORY" if won else "LAN DEFEAT"
			title_label.add_theme_color_override("font_color", GOLD if won else Color("#ff6b6b"))
			title_label.add_theme_color_override("font_shadow_color", Color("#a2410f") if won else Color("#6b1010"))
			card_accent = GOLD if won else CRIMSON
		else:
			title_label.text = "VICTORY" if won else "DEFEATED"
			title_label.add_theme_color_override("font_color", GOLD if won else Color("#ff6b6b"))
			title_label.add_theme_color_override("font_shadow_color", Color("#a2410f") if won else Color("#6b1010"))
			card_accent = GOLD if won else CRIMSON
	else:
		title_label.text = "PAUSED"
		title_label.add_theme_color_override("font_color", INK)
		title_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.1, 0.22, 0.8))
		card_accent = SKY
		_subtitle_label.visible = true
		_subtitle_label.text = "MATCH PAUSED"

	_apply_card_accent(card_accent)


func _refresh_modes(m: String, pad_ok: bool) -> void:
	var sig: String = "%s|%s" % [m, str(pad_ok)]
	if sig == _last_mode_sig:
		return
	_last_mode_sig = sig

	for key: String in ["bot", "versus", "lan"]:
		var btn: Button = _mode_buttons[key] as Button
		if key == m:
			_apply_button_styles(btn, _style_mode_active[key] as Dictionary)
			btn.add_theme_color_override("font_color", Color(0.04, 0.06, 0.11))
			btn.add_theme_color_override("font_hover_color", Color(0.04, 0.06, 0.11))
			btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.06, 0.11))
		elif key == "versus" and not pad_ok:
			_apply_button_styles(btn, _style_mode_dim)
			btn.add_theme_color_override("font_color", Color(0.62, 0.68, 0.78, 0.72))
			btn.add_theme_color_override("font_hover_color", Color(0.84, 0.90, 1.0, 0.90))
			btn.add_theme_color_override("font_pressed_color", INK)
		else:
			_apply_button_styles(btn, _style_mode_inactive)
			btn.add_theme_color_override("font_color", SLATE_TEXT)
			btn.add_theme_color_override("font_hover_color", INK)
			btn.add_theme_color_override("font_pressed_color", INK)

	var versus_btn: Button = _mode_buttons["versus"] as Button
	versus_btn.text = "2P SPLIT-SCREEN" if pad_ok else "2P SPLIT-SCREEN (NO PAD)"
	versus_btn.tooltip_text = "P1 Keyboard + Mouse vs P2 Controller" if pad_ok else "Connect a controller for Player 2"

	if m == "versus":
		mode_label.text = "2P SPLIT-SCREEN · P1 Keyboard + Mouse (top) vs P2 Controller (bottom)"
	elif m == "lan":
		mode_label.text = "LAN MULTIPLAYER · Host on your network or join an auto-discovered rival"
	else:
		mode_label.text = "VS BOT · Solo duel against AI" + ("" if pad_ok else "  ·  Connect a controller to unlock 2P Split-Screen")


func _refresh_roster(
	m: String,
	p1_f: String,
	p2_f: String,
	bot_pick: String,
	lan_role: String,
	lan_connected: bool,
	lan_host_f: String,
	lan_client_f: String,
	active_f: String
) -> void:
	var sig: String = "%s|%s|%s|%s|%s|%s|%s|%s" % [m, p1_f, p2_f, bot_pick, lan_role, str(lan_connected), lan_host_f, lan_client_f]
	if sig == _last_roster_sig:
		return
	_last_roster_sig = sig

	for f: String in Fighters.ORDER:
		var rec: Dictionary = _fighter_cards[f] as Dictionary
		var btn: Button = rec["btn"] as Button
		var name_lbl: Label = rec["name"] as Label
		var b1_pill: PanelContainer = rec["b1_pill"] as PanelContainer
		var b1_lbl: Label = rec["b1_lbl"] as Label
		var b2_pill: PanelContainer = rec["b2_pill"] as PanelContainer
		var b2_lbl: Label = rec["b2_lbl"] as Label

		var tag1: String = ""
		var kind1: String = "p1"
		var tag2: String = ""
		var kind2: String = "p2"
		var is_primary_sel: bool = false

		if m == "versus":
			if f == p1_f:
				tag1 = "P1"
				kind1 = "p1"
				is_primary_sel = true
			if f == p2_f:
				if tag1.is_empty():
					tag1 = "P2"
					kind1 = "p2"
				else:
					tag2 = "P2"
					kind2 = "p2"
		elif m == "lan":
			var my_f: String = lan_client_f if lan_role == "client" else (lan_host_f if lan_role == "host" else p1_f)
			var rival_f: String = ""
			if lan_connected:
				rival_f = lan_host_f if lan_role == "client" else (lan_client_f if lan_role == "host" else "")
			if f == my_f:
				tag1 = "YOU"
				kind1 = "p1"
				is_primary_sel = true
			if not rival_f.is_empty() and f == rival_f:
				if tag1.is_empty():
					tag1 = "RIVAL"
					kind1 = "rival"
				else:
					tag2 = "RIVAL"
					kind2 = "rival"
		else:
			if f == p1_f:
				tag1 = "YOU"
				kind1 = "p1"
				is_primary_sel = true
			if bot_pick != "random" and f == bot_pick:
				if tag1.is_empty():
					tag1 = "BOT"
					kind1 = "rival"
				else:
					tag2 = "BOT"
					kind2 = "rival"

		if is_primary_sel:
			_apply_button_styles(btn, _style_fighter_sel[f] as Dictionary)
			name_lbl.add_theme_color_override("font_color", HudScript.fighter_accent(f))
		else:
			_apply_button_styles(btn, _style_fighter_idle[f] as Dictionary)
			name_lbl.add_theme_color_override("font_color", INK)

		_set_card_badge(b1_pill, b1_lbl, tag1, kind1)
		_set_card_badge(b2_pill, b2_lbl, tag2, kind2)

	# Selected fighter title & blurb
	var accent: Color = HudScript.fighter_accent(active_f)
	if m == "versus":
		fighter_label.text = "P1: %s    vs    P2: %s" % [_fighter_name(p1_f), _fighter_name(p2_f)]
		fighter_label.add_theme_color_override("font_color", GOLD)
		fighter_blurb.text = _fighter_blurb(p1_f)
		_p2_name_label.text = _fighter_name(p2_f)
		_p2_name_label.add_theme_color_override("font_color", HudScript.fighter_accent(p2_f))
	else:
		fighter_label.text = _fighter_name(active_f)
		fighter_label.add_theme_color_override("font_color", accent)
		fighter_blurb.text = _fighter_blurb(active_f)


func _set_card_badge(pill: PanelContainer, lbl: Label, text: String, kind: String) -> void:
	if text.is_empty():
		pill.visible = false
		return
	pill.visible = true
	lbl.text = text
	pill.add_theme_stylebox_override("panel", _badge_styles[kind] as StyleBoxFlat)


func _refresh_lan(
	lan_role: String,
	lan_connected: bool,
	lan_status: String,
	lan_local_ips: Array,
	lan_games: Array,
	lan_host_f: String,
	lan_client_f: String,
	lan_client_ready: bool
) -> void:
	var in_lobby: bool = lan_role != "none"
	_lan_setup_row.visible = not in_lobby
	_lan_lobby_box.visible = in_lobby

	if not in_lobby:
		_lan_setup_status_lbl.visible = not lan_status.is_empty()
		if _lan_setup_status_lbl.visible:
			_lan_setup_status_lbl.text = lan_status
		# Local IPs
		var ip_strs: PackedStringArray = PackedStringArray()
		for item: Variant in lan_local_ips:
			var s: String = str(item).strip_edges()
			if not s.is_empty():
				ip_strs.append(s)
		var ip_sig: String = ", ".join(ip_strs)
		if ip_sig != _last_lan_ips_sig:
			_last_lan_ips_sig = ip_sig
			_lan_local_ip_label.text = "Your LAN IP: " + ("127.0.0.1" if ip_sig.is_empty() else ip_sig)

		# Auto-discovered LAN games (only rebuild when list changes!)
		var games_sig: String = _compute_lan_games_sig(lan_games)
		if games_sig != _last_lan_games_sig:
			_last_lan_games_sig = games_sig
			_rebuild_lan_games_list(lan_games)
		return

	# Active LAN Lobby (State B)
	_lan_setup_status_lbl.visible = false
	var lobby_sig: String = "%s|%s|%s|%s|%s|%s" % [lan_role, str(lan_connected), lan_status, lan_host_f, lan_client_f, str(lan_client_ready)]
	if lobby_sig != _last_lan_lobby_sig:
		_last_lan_lobby_sig = lobby_sig

		var fallback_status: String = "CONNECTED — Pick your fighters!" if lan_connected \
			else ("Hosting on port %d — waiting for rival..." % get_port() if lan_role == "host" else "Connecting to host...")
		_lan_status_label.text = lan_status if not lan_status.is_empty() else fallback_status

		var st_accent: Color = MINT if lan_connected else (TEAL if lan_role == "host" else GOLD)
		_lan_status_style.border_color = Color(st_accent.r, st_accent.g, st_accent.b, 0.72)
		_lan_status_style.bg_color = Color(st_accent.r * 0.14, st_accent.g * 0.18, st_accent.b * 0.22, 0.90)
		_lan_status_label.add_theme_color_override("font_color", MINT if lan_connected else INK)

		# Matchup plates
		_lan_host_bar.color = HudScript.fighter_accent(lan_host_f)
		_lan_host_fighter_lbl.text = _fighter_name(lan_host_f)
		_lan_host_fighter_lbl.add_theme_color_override("font_color", HudScript.fighter_accent(lan_host_f))

		if lan_connected or lan_role == "client":
			_lan_client_bar.color = HudScript.fighter_accent(lan_client_f)
			_lan_client_fighter_lbl.text = _fighter_name(lan_client_f)
			_lan_client_fighter_lbl.add_theme_color_override("font_color", HudScript.fighter_accent(lan_client_f))
			_lan_client_ready_pill.visible = true
			if lan_client_ready:
				_lan_client_ready_lbl.text = "READY"
				_lan_client_ready_lbl.add_theme_color_override("font_color", MINT)
				_lan_client_ready_style.bg_color = Color(0.05, 0.24, 0.16, 0.92)
				_lan_client_ready_style.border_color = Color(MINT.r, MINT.g, MINT.b, 0.80)
			else:
				_lan_client_ready_lbl.text = "NOT READY"
				_lan_client_ready_lbl.add_theme_color_override("font_color", EMBER)
				_lan_client_ready_style.bg_color = Color(0.24, 0.14, 0.04, 0.90)
				_lan_client_ready_style.border_color = Color(EMBER.r, EMBER.g, EMBER.b, 0.72)
		else:
			_lan_client_bar.color = MUTED_TEXT
			_lan_client_fighter_lbl.text = "Waiting for rival..."
			_lan_client_fighter_lbl.add_theme_color_override("font_color", MUTED_TEXT)
			_lan_client_ready_pill.visible = false

		_lan_host_actions.visible = lan_role == "host"
		_lan_client_actions.visible = lan_role == "client"
		_lan_start_btn.disabled = not lan_connected
		_lan_start_btn.text = "START LAN MATCH" if lan_connected else "WAITING FOR RIVAL..."

	if lan_role == "client":
		var r_state: int = 1 if lan_client_ready else 0
		if r_state != _last_ready_state:
			_last_ready_state = r_state
			if lan_client_ready:
				_lan_ready_btn.text = "READY ✓ (UNREADY)"
				_apply_button_styles(_lan_ready_btn, _style_btn_mint)
				_lan_ready_btn.add_theme_color_override("font_color", Color(0.03, 0.08, 0.06))
				_lan_ready_btn.add_theme_color_override("font_hover_color", Color(0.03, 0.08, 0.06))
			else:
				_lan_ready_btn.text = "READY UP"
				_apply_button_styles(_lan_ready_btn, _style_btn_cyan)
				_lan_ready_btn.add_theme_color_override("font_color", Color(0.03, 0.07, 0.11))
				_lan_ready_btn.add_theme_color_override("font_hover_color", Color(0.03, 0.07, 0.11))


func _compute_lan_games_sig(games: Array) -> String:
	if games.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for item: Variant in games:
		if not (item is Dictionary):
			continue
		var g: Dictionary = item as Dictionary
		var ip: String = str(g.get("ip", g.get("host", "")))
		var port: int = int(g.get("port", 7777))
		var hname: String = str(g.get("host_name", g.get("name", "")))
		var f: String = str(g.get("fighter", g.get("host_fighter", "hammer")))
		var th: String = str(g.get("theme_name", g.get("theme", "golden")))
		parts.append("%s:%d:%s:%s:%s" % [ip, port, hname, f, th])
	return ";".join(parts)


func _rebuild_lan_games_list(games: Array) -> void:
	for c: Node in _lan_games_list.get_children():
		if c == _lan_empty_label:
			continue
		_lan_games_list.remove_child(c)
		c.queue_free()

	var count: int = 0
	for item: Variant in games:
		if not (item is Dictionary):
			continue
		var g: Dictionary = item as Dictionary
		var ip: String = str(g.get("ip", g.get("host", "127.0.0.1"))).strip_edges()
		if ip.is_empty():
			continue
		var port: int = int(g.get("port", 7777))
		var hname: String = str(g.get("host_name", g.get("name", ""))).strip_edges()
		var f: String = _valid_fighter(str(g.get("fighter", g.get("host_fighter", "hammer"))))
		var raw_theme: String = str(g.get("theme_name", g.get("theme", "golden")))
		var theme_disp: String = str(World.THEME_NAMES[raw_theme]) if World.THEME_NAMES.has(raw_theme) else raw_theme.to_upper()

		var row_panel := PanelContainer.new()
		var r_sb: StyleBoxFlat = HudScript.make_panel_style(
			Color(0.06, 0.10, 0.19, 0.90),
			Color(SKY.r, SKY.g, SKY.b, 0.32),
			7, 1, 0
		)
		r_sb.content_margin_left = 8
		r_sb.content_margin_right = 6
		r_sb.content_margin_top = 4
		r_sb.content_margin_bottom = 4
		row_panel.add_theme_stylebox_override("panel", r_sb)
		_lan_games_list.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(4, 22)
		dot.color = HudScript.fighter_accent(f)
		row.add_child(dot)

		var host_tag: String = ("%s (%s)" % [hname, ip]) if not hname.is_empty() else ("%s:%d" % [ip, port])
		var info_lbl := HudScript.label(12, INK, 2)
		info_lbl.text = "%s · %s · %s" % [host_tag, _fighter_short(f), theme_disp]
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.clip_text = true
		row.add_child(info_lbl)

		var join_btn := _make_button("JOIN", 11, Vector2(58, 24), _style_btn_cyan)
		join_btn.pressed.connect(func() -> void:
			if ip_edit != null:
				ip_edit.text = ip
			if port_edit != null:
				port_edit.text = str(port)
			lan_join_pressed.emit(ip, port)
		)
		row.add_child(join_btn)
		count += 1

	_lan_empty_label.visible = count == 0


func _refresh_mute_button(muted: bool) -> void:
	var m_state: int = 1 if muted else 0
	if m_state == _last_muted_state:
		return
	_last_muted_state = m_state
	_mute_btn.text = "AUDIO: MUTED" if muted else "AUDIO: ON"
	_mute_btn.add_theme_color_override("font_color", EMBER if muted else INK)


# ==============================================================================
# Style Factories & Helpers
# ==============================================================================

func _init_styles() -> void:
	_style_btn_gold = _make_btn_style_set(
		Color("#f3be3c"), Color("#ffe074"), Color("#d69e24"),
		Color("#fff0b5"), Color(0.18, 0.20, 0.26, 0.72), 10, 2
	)
	_style_btn_cyan = _make_btn_style_set(
		Color("#3ed9c8"), Color("#6ff2e4"), Color("#29b5a6"),
		Color("#b4fff6"), Color(0.14, 0.20, 0.26, 0.72), 9, 2
	)
	_style_btn_mint = _make_btn_style_set(
		Color("#5be3a6"), Color("#87f5c3"), Color("#3cc287"),
		Color("#c9ffe6"), Color(0.14, 0.22, 0.18, 0.72), 9, 2
	)
	_style_btn_danger = _make_btn_style_set(
		Color(0.28, 0.08, 0.12, 0.90), Color(0.42, 0.12, 0.18, 0.95), Color(0.22, 0.06, 0.09, 0.95),
		Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.72), Color(0.16, 0.12, 0.15, 0.60), 9, 1
	)
	_style_btn_ghost = _make_btn_style_set(
		Color(0.08, 0.12, 0.22, 0.88), Color(0.14, 0.21, 0.36, 0.95), Color(0.06, 0.09, 0.18, 0.95),
		Color(0.55, 0.72, 0.96, 0.50), Color(0.08, 0.10, 0.16, 0.55), 8, 1
	)

	_style_mode_inactive = _make_btn_style_set(
		Color(0.06, 0.09, 0.18, 0.84), Color(0.11, 0.16, 0.29, 0.94), Color(0.05, 0.08, 0.15, 0.94),
		Color(0.46, 0.62, 0.88, 0.36), Color(0.06, 0.08, 0.14, 0.50), 9, 1
	)
	_style_mode_dim = _make_btn_style_set(
		Color(0.05, 0.07, 0.13, 0.62), Color(0.09, 0.12, 0.21, 0.78), Color(0.05, 0.07, 0.13, 0.80),
		Color(0.40, 0.48, 0.64, 0.24), Color(0.05, 0.07, 0.12, 0.45), 9, 1
	)
	_style_mode_active = {
		"bot": _make_btn_style_set(
			Color("#f2bf40"), Color("#ffdb70"), Color("#d6a026"),
			Color("#fff2ba"), Color(0.2, 0.2, 0.2, 0.6), 9, 2
		),
		"versus": _make_btn_style_set(
			Color("#6bc8ff"), Color("#99dbff"), Color("#4aaee8"),
			Color("#d8f3ff"), Color(0.2, 0.2, 0.2, 0.6), 9, 2
		),
		"lan": _make_btn_style_set(
			Color("#42dfc8"), Color("#75f2df"), Color("#2bc2ac"),
			Color("#c4fff6"), Color(0.2, 0.2, 0.2, 0.6), 9, 2
		),
	}

	for f: String in Fighters.ORDER:
		var a: Color = HudScript.fighter_accent(f)
		_style_fighter_idle[f] = _make_btn_style_set(
			Color(0.05, 0.08, 0.16, 0.86),
			Color(0.09, 0.14, 0.25, 0.95),
			Color(0.04, 0.07, 0.14, 0.95),
			Color(a.r, a.g, a.b, 0.32),
			Color(0.05, 0.07, 0.12, 0.50),
			9, 1
		)
		_style_fighter_sel[f] = _make_btn_style_set(
			Color(a.r * 0.18 + 0.05, a.g * 0.18 + 0.07, a.b * 0.18 + 0.12, 0.96),
			Color(a.r * 0.24 + 0.06, a.g * 0.24 + 0.08, a.b * 0.24 + 0.14, 0.98),
			Color(a.r * 0.15 + 0.04, a.g * 0.15 + 0.06, a.b * 0.15 + 0.10, 0.98),
			Color(a.r, a.g, a.b, 0.96),
			Color(0.06, 0.08, 0.14, 0.60),
			9, 2
		)

	_badge_styles = {
		"p1": _make_chip_style(GOLD),
		"p2": _make_chip_style(SKY),
		"rival": _make_chip_style(EMBER),
	}


func _make_btn_style_set(
	bg_n: Color,
	bg_h: Color,
	bg_p: Color,
	border: Color,
	bg_d: Color,
	radius: int,
	border_w: int
) -> Dictionary:
	var n: StyleBoxFlat = HudScript.make_panel_style(bg_n, border, radius, border_w, 4)
	var h: StyleBoxFlat = HudScript.make_panel_style(bg_h, border.lightened(0.18), radius, border_w, 6)
	var p: StyleBoxFlat = HudScript.make_panel_style(bg_p, border, radius, border_w, 2)
	var d: StyleBoxFlat = HudScript.make_panel_style(bg_d, Color(border.r, border.g, border.b, 0.25), radius, border_w, 0)
	for sb: StyleBoxFlat in [n, h, p, d]:
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	return {"normal": n, "hover": h, "pressed": p, "disabled": d}


func _make_chip_style(bg: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = HudScript.make_panel_style(bg, bg.lightened(0.25), 5, 1, 0)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


func _make_glass_subcard(accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.04, 0.07, 0.14, 0.86),
		Color(accent.r, accent.g, accent.b, 0.42),
		11, 1, 8
	)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_button(text: String, font_size: int, min_sz: Vector2, styles: Dictionary) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = min_sz
	btn.add_theme_font_size_override("font_size", font_size)
	_apply_button_styles(btn, styles)
	if styles == _style_btn_gold or styles == _style_btn_cyan or styles == _style_btn_mint:
		var dark := Color(0.04, 0.06, 0.11)
		btn.add_theme_color_override("font_color", dark)
		btn.add_theme_color_override("font_hover_color", dark)
		btn.add_theme_color_override("font_pressed_color", dark)
		btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.70, 0.80, 0.65))
	elif styles == _style_btn_danger:
		btn.add_theme_color_override("font_color", Color("#ff9ca6"))
		btn.add_theme_color_override("font_hover_color", Color("#ffd4d8"))
		btn.add_theme_color_override("font_pressed_color", INK)
	else:
		btn.add_theme_color_override("font_color", INK)
		btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		btn.add_theme_color_override("font_pressed_color", GOLD)
	return btn


func _apply_button_styles(btn: Button, styles: Dictionary) -> void:
	btn.add_theme_stylebox_override("normal", styles["normal"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("hover", styles["hover"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("pressed", styles["pressed"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("disabled", styles["disabled"] as StyleBoxFlat)


func _make_line_edit(default_text: String, placeholder: String, min_w: float) -> LineEdit:
	var le := LineEdit.new()
	le.text = default_text
	le.placeholder_text = placeholder
	le.custom_minimum_size = Vector2(min_w, 32)
	le.add_theme_font_size_override("font_size", 13)
	le.add_theme_color_override("font_color", INK)
	le.add_theme_color_override("font_placeholder_color", MUTED_TEXT)
	var n_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.03, 0.05, 0.11, 0.94),
		Color(0.45, 0.65, 0.92, 0.45),
		7, 1, 0
	)
	var f_sb: StyleBoxFlat = HudScript.make_panel_style(
		Color(0.04, 0.08, 0.16, 0.98),
		Color(TEAL.r, TEAL.g, TEAL.b, 0.90),
		7, 2, 4
	)
	for sb: StyleBoxFlat in [n_sb, f_sb]:
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	le.add_theme_stylebox_override("normal", n_sb)
	le.add_theme_stylebox_override("focus", f_sb)
	return le


func _apply_card_accent(accent: Color) -> void:
	if accent == _last_card_accent:
		return
	_last_card_accent = accent
	var sb: StyleBoxFlat = HudScript.style_title_card(_overlay_card, accent)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18


func _cycle_p2(step: int) -> void:
	var i: int = Fighters.ORDER.find(_cur_p2_fighter)
	if i < 0:
		i = 0
	var next_idx: int = (i + step + Fighters.ORDER.size()) % Fighters.ORDER.size()
	var next_f: String = str(Fighters.ORDER[next_idx])
	fighter_selected.emit(next_f, 2)


func _on_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		if ip_edit != null and ip_edit.has_focus():
			ip_edit.release_focus()
		if port_edit != null and port_edit.has_focus():
			port_edit.release_focus()


func _valid_fighter(f: String) -> String:
	return f if Fighters.INFO.has(f) else "hammer"


func _fighter_name(f: String) -> String:
	var info: Dictionary = Fighters.INFO.get(_valid_fighter(f), {}) as Dictionary
	return str(info.get("name", f.to_upper()))


func _fighter_short(f: String) -> String:
	var info: Dictionary = Fighters.INFO.get(_valid_fighter(f), {}) as Dictionary
	return str(info.get("short", f.to_upper()))


func _fighter_blurb(f: String) -> String:
	var info: Dictionary = Fighters.INFO.get(_valid_fighter(f), {}) as Dictionary
	return str(info.get("blurb", ""))

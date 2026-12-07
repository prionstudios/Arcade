extends Node2D

const MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const TANK_MENU_SCENE := "res://Hauptordner/Einzelne Games/TankBattle/tank_menue.tscn"
const GAME_KEY := "tank_battle_flachland"
const DIFFICULTY_PRESET := "normal" # "leicht", "normal", "schwer"
const LOCAL_2P_DEFAULT := false

const COL_SKY_ZENITH := Color(0.02, 0.05, 0.14, 1.0)
const COL_SKY_MID := Color(0.09, 0.21, 0.38, 1.0)
const COL_SKY_HORIZON := Color(0.28, 0.46, 0.62, 1.0)
const COL_SUN_CORE := Color(1.0, 0.94, 0.72, 0.95)
const COL_SUN_RAY := Color(1.0, 0.82, 0.42, 0.14)
const COL_MOUNTAIN_FAR := Color(0.09, 0.16, 0.27, 0.88)
const COL_MOUNTAIN_NEAR := Color(0.12, 0.21, 0.31, 0.95)
const COL_GRASS_TOP := Color(0.22, 0.64, 0.30, 1.0)
const COL_TOPSOIL := Color(0.24, 0.15, 0.09, 1.0)
const COL_ROCK_MID := Color(0.15, 0.14, 0.16, 1.0)
const COL_ROCK_DEEP := Color(0.06, 0.07, 0.10, 1.0)
const COL_PLAYER := Color(0.18, 0.92, 0.56, 1.0)
const COL_ENEMY := Color(1.0, 0.26, 0.44, 1.0)
const COL_BOSS := Color(0.96, 0.24, 0.86, 1.0)
const COL_HEAL := Color(0.24, 0.98, 0.70, 1.0)
const COL_FROST := Color(0.34, 0.88, 1.0, 1.0)
const COL_BURN := Color(1.0, 0.44, 0.12, 1.0)
const COL_ACID := Color(0.56, 0.96, 0.18, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.24, 1.0)
const COL_BORDER := Color(0.24, 0.90, 1.0, 0.82)
const COL_TEXT := Color(0.96, 0.98, 1.0, 1.0)
const COL_MUTED := Color(0.68, 0.76, 0.90, 1.0)

const GRAVITY := 450.0
const TERRAIN_STEP := 8.0
const AMMO_COUNT := 100
const MAX_BOTS := 4
const MAX_MOVE_DIST_PER_TURN := 125.0
const MIN_SHOT_POWER := 220.0
const MAX_SHOT_POWER := 1180.0
const FROST_SLOW_SPEED_MULT := 0.55
const FROST_SLOW_FUEL_MULT := 1.65

var screen: Vector2 = Vector2(1280.0, 720.0)
var heights: PackedFloat32Array = PackedFloat32Array()
var bg_far_peaks: PackedFloat32Array = PackedFloat32Array()
var bg_near_peaks: PackedFloat32Array = PackedFloat32Array()
var stars: Array[Dictionary] = []
var sun_screen_pos: Vector2 = Vector2(1020.0, 125.0)

var local_two_player: bool = false
var p2_turn: bool = false
var _mode_poll_timer: float = 0.0

var player_pos: Vector2 = Vector2(220.0, 420.0)
var player_vx: float = 0.0
var player_tilt: float = 0.0
var player_susp_bounce: float = 0.0
var player_fuel: float = MAX_MOVE_DIST_PER_TURN
var player_max_fuel: float = MAX_MOVE_DIST_PER_TURN
var player_destroyed: bool = false
var revive_shield_timer: float = 0.0
var player_skip_turns: int = 0
var player_frost_slow_turns: int = 0
var anim_clock: float = 0.0

var player_hp: int = 100
var player_max_hp: int = 100
var player_speed: float = 175.0
var player_damage: int = 24

var p2_pos: Vector2 = Vector2(1040.0, 420.0)
var p2_vx: float = 0.0
var p2_tilt: float = 0.0
var p2_susp_bounce: float = 0.0
var p2_fuel: float = MAX_MOVE_DIST_PER_TURN
var p2_max_fuel: float = MAX_MOVE_DIST_PER_TURN
var p2_destroyed: bool = true
var p2_skip_turns: int = 0
var p2_frost_slow_turns: int = 0
var p2_hp: int = 100
var p2_max_hp: int = 100
var p2_speed: float = 175.0
var p2_damage: int = 24
var p2_aim_angle_deg: float = 42.0
var p2_shot_power: float = 640.0

var base_enemy_hp: int = 100
var base_enemy_speed: float = 140.0
var base_enemy_damage: int = 20

var enemies: Array[Dictionary] = []
var active_enemy_idx: int = 0

var wave_number: int = 1
var weather_mode: String = "clear"
var combo_streak: int = 0
var _shot_hit_any: bool = false
var _shot_direct_hit: bool = false
var wheel_phase: float = 0.0
var track_marks: Array[Dictionary] = []

var aim_angle_deg: float = 42.0
var shot_power: float = 640.0
var wind: float = 0.0
var _gust_timer: float = 5.5

var ammo_catalog: Array[Dictionary] = []
var ammo_inventory: Dictionary = {}
var selected_ammo_id: int = -1
var ammo_list_open: bool = false
var ammo_page: int = 0
var ammo_filter: String = "all"
var _ammo_list_rect: Rect2 = Rect2()
var _ammo_close_rect: Rect2 = Rect2()
var _ammo_prev_rect: Rect2 = Rect2()
var _ammo_next_rect: Rect2 = Rect2()
var _ammo_filter_rects: Array[Dictionary] = []
var _ammo_list_entries: Array[Dictionary] = []

var _ui_layer: CanvasLayer
var _ui_control: Control
var _ammo_button: Button
var _ammo_modal_layer: CanvasLayer
var _ammo_modal_control: Control

var projectiles: Array[Dictionary] = []
var supply_drops: Array[Dictionary] = []
var buried_crystals: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var dot_zones: Array[Dictionary] = []
var floating_popups: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var clouds: Array[Dictionary] = []

var tank_wrecks: Array[Dictionary] = []
var victory_anim_active: bool = false
var victory_anim_timer: float = 0.0
var _victory_rocket_timer: float = 0.0
var _pending_next_wave: int = -1

var player_turn: bool = true
var round_over: bool = false
var status_text: String = ""
var _status_key: String = ""
var _status_args: Array = []
var score: int = 0
var _drop_timer: float = 4.5
var _ai_act_timer: float = 0.0
var _ai_has_fired: bool = false

var _aim_touch_index: int = -1
var _aim_last_pos: Vector2 = Vector2.ZERO
var _left_touch_indices: Dictionary = {}
var _right_touch_indices: Dictionary = {}
var _left_btn_rect: Rect2 = Rect2()
var _right_btn_rect: Rect2 = Rect2()
var _ammo_btn_rect: Rect2 = Rect2()
var _fire_button_rect: Rect2 = Rect2()

var _sfx_player: AudioStreamPlayer
var _impact_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _wav_paths_by_name: Dictionary = {}
var _sound_menu_node: Node = null


func _ready() -> void:
	randomize()
	if OS.get_name() in ["Android", "iOS"]:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	_connect_overlay_language()
	_build_ammo_catalog()
	_index_project_wav_files("res://")
	_setup_audio()
	_setup_ui_layers()
	_load_tank_config()
	_update_screen_size()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_start_new_run()
	refresh_translations()


# ===================== MODUS: SAUBERE TRENNUNG BOT VS. FREUND =====================
func _auswerte_tbconfig_modus() -> Variant:
	var raw_modus := str(TBConfig.modus).strip_edges().to_lower()
	if raw_modus == "freund":
		return true
	if raw_modus == "bot":
		return false
	if has_node("/root/TBConfig"):
		var cfg := get_node("/root/TBConfig")
		if "modus" in cfg:
			var m := str(cfg.get("modus")).strip_edges().to_lower()
			if m == "freund":
				return true
			if m == "bot":
				return false
		if "freund_modus" in cfg:
			return bool(cfg.get("freund_modus"))
	return null


func setze_modus(gegen_freund: bool) -> void:
	var changed := (local_two_player != gegen_freund)
	local_two_player = gegen_freund
	_clear_player_drive_inputs()
	_ai_has_fired = false
	_ai_act_timer = 0.0

	if local_two_player:
		enemies.clear()
		active_enemy_idx = 0
		p2_destroyed = false
		p2_hp = p2_max_hp
		p2_fuel = p2_max_fuel
		p2_pos.x = clampf(p2_pos.x, screen.x * 0.65, screen.x - 56.0)
	else:
		p2_destroyed = true
		p2_turn = false
		if enemies.is_empty() and not round_over:
			_spawn_bots_for_wave(wave_number)

	if changed and not round_over and not victory_anim_active and projectiles.is_empty():
		player_turn = true
		p2_turn = false
		_ai_has_fired = false
		var w_txt := _weather_label()
		if local_two_player:
			_set_status("TB_STATUS_2P_P1", "Lokaler 2P-Modus [%s] – Spieler 1 ist dran", [w_txt])
		else:
			_update_ammo_status()

	_snap_entities_to_ground()
	refresh_translations()
	print("[TB-FLACHLAND] Modus -> gegen_freund=", local_two_player, " | Bots=", enemies.size())


func _detect_local_two_player() -> bool:
	var cfg_val: Variant = _auswerte_tbconfig_modus()
	if cfg_val != null:
		return bool(cfg_val)

	var p := get_parent()
	while p != null:
		if p != self and "freund_modus" in p:
			return bool(p.get("freund_modus"))
		p = p.get_parent()

	return false


func _spawn_bots_for_wave(w: int) -> void:
	enemies.clear()
	active_enemy_idx = 0
	var count := _bot_count_for_wave(w)
	var has_boss := (w >= 80)

	for i in count:
		var is_boss := has_boss and (i == count - 1)
		var bot_role := _roll_bot_role(i, is_boss)
		var frac := 0.82 if count == 1 else lerpf(0.58, 0.88, float(i) / float(maxi(1, count - 1)))
		var bx := screen.x * frac
		var hp_scale := 1.0 + float(w - 1) * 0.08
		var dmg_scale := 1.0 + float(w - 1) * 0.06
		var role_hp_mult := 1.25 if bot_role == "medic" else (0.85 if bot_role == "flanker" else 1.0)
		var role_dmg_mult := 1.22 if bot_role == "mortar" else (0.90 if bot_role == "medic" else 1.0)
		var max_b_hp := int(round(float(base_enemy_hp) * hp_scale * role_hp_mult * (2.6 if is_boss else 1.0)))
		var b_dmg := int(round(float(base_enemy_damage) * dmg_scale * role_dmg_mult * (1.5 if is_boss else 1.0)))
		var init_fuel := _roll_bot_turn_fuel(is_boss, bot_role)
		var start_tx := clampf(bx + randf_range(-45.0, 45.0), screen.x * 0.52, screen.x - 56.0)

		enemies.append({
			"pos": Vector2(bx, _sample_drive_ground_y(bx)),
			"vx": 0.0,
			"tilt": _sample_ground_slope(bx),
			"bounce": 0.0,
			"fuel": init_fuel,
			"max_fuel": init_fuel,
			"hp": max_b_hp,
			"max_hp": max_b_hp,
			"damage": b_dmg,
			"aim_deg": 52.0 if bot_role == "mortar" else 40.0,
			"is_boss": is_boss,
			"role": bot_role,
			"skip_turns": 0,
			"frost_slow_turns": 0,
			"target_x": start_tx,
			"move_timer": 0.25
		})


func _is_p2_active() -> bool:
	return local_two_player and p2_turn


func _get_active_aim_angle() -> float:
	return p2_aim_angle_deg if _is_p2_active() else aim_angle_deg


func _set_active_aim_angle(val: float) -> void:
	var clamped := clampf(val, 10.0, 80.0)
	if _is_p2_active():
		p2_aim_angle_deg = clamped
	else:
		aim_angle_deg = clamped


func _get_active_shot_power() -> float:
	return p2_shot_power if _is_p2_active() else shot_power


func _set_active_shot_power(val: float) -> void:
	var clamped := clampf(val, MIN_SHOT_POWER, MAX_SHOT_POWER)
	if _is_p2_active():
		p2_shot_power = clamped
	else:
		shot_power = clamped


func _active_player_label() -> String:
	if local_two_player:
		return _t("TB_PLAYER_2", "Spieler 2") if p2_turn else _t("TB_PLAYER_1", "Spieler 1")
	return _t("TB_MY_TANK", "Mein Panzer")


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	player_destroyed = false
	player_skip_turns = 0
	player_frost_slow_turns = 0
	round_over = false
	victory_anim_active = false
	_pending_next_wave = -1
	revive_shield_timer = 4.5
	player_hp = maxi(player_hp, int(round(float(player_max_hp) * 0.6)))
	player_fuel = player_max_fuel
	player_turn = true
	p2_turn = false
	_ai_has_fired = false
	_clear_player_drive_inputs()
	_snap_entities_to_ground()
	_spawn_popup(player_pos + Vector2(0.0, -34.0), _t("TB_POPUP_REVIVE", "WIEDERBELEBT"), COL_HEAL)
	_spawn_explosion_particles(player_pos + Vector2(0.0, -14.0), COL_HEAL, 18)
	_set_status("TB_REVIVED", "Wiederbelebt! Schild aktiv · Dein Zug")
	_refresh_ui_visibility()
	queue_redraw()


func _t(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _safe_format(tpl: String, args: Array, fallback_tpl: String) -> String:
	if args.is_empty():
		return tpl
	var expected_specifiers := 0
	var idx := 0
	while idx < tpl.length():
		var pct := tpl.find("%", idx)
		if pct == -1:
			break
		if pct + 1 < tpl.length():
			var nxt := tpl[pct + 1]
			if nxt != "%":
				expected_specifiers += 1
		idx = pct + 2
	if expected_specifiers == args.size():
		return tpl % args
	if expected_specifiers == 0:
		return tpl
	return fallback_tpl % args


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _connect_overlay_language() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(_locale_code: String) -> void:
	refresh_translations()


func _set_status(key: String, fallback: String, args: Array = []) -> void:
	_status_key = key
	_status_args = args.duplicate()
	var tpl := _t(key, fallback)
	status_text = _safe_format(tpl, args, fallback)


func _spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	floating_popups.append({
		"pos": pos,
		"text": text,
		"color": col,
		"life": 1.05,
		"max_life": 1.05
	})


func _weather_label() -> String:
	match weather_mode:
		"storm":
			return _t("TB_WEATHER_STORM", "STURM")
		"fog":
			return _t("TB_WEATHER_FOG", "NEBEL")
		_:
			return _t("TB_WEATHER_CLEAR", "KLAR")


func _bot_role_tag(role: String) -> String:
	match role:
		"flanker":
			return _t("TB_BOT_ROLE_FLANKER", "FLANKER")
		"medic":
			return _t("TB_BOT_ROLE_MEDIC", "SANITER")
		"mortar":
			return _t("TB_BOT_ROLE_MORTAR", "MÖRSER")
		_:
			return _t("TB_BOT_ROLE_ASSAULT", "BOT")


func _effect_label_for(effect: String) -> String:
	match effect:
		"freeze":
			return _t("TB_EFF_FREEZE", "Frost (1 Zug / 2x: Eis-Tempo)")
		"burn":
			return _t("TB_EFF_BURN", "Brennt (1–3 DMG · 1 Runde)")
		"acid":
			return _t("TB_EFF_ACID", "Säure (4–7 DMG · 1 Runde)")
		"knockback":
			return _t("TB_EFF_KNOCKBACK", "Schockwelle (Rückstoß)")
		"shield_breaker":
			return _t("TB_EFF_SHIELD_BREAKER", "Schildbrecher")
		_:
			return _t("TB_EFF_NONE", "Standard")


func _role_label_for(role: String) -> String:
	match role:
		"heavy_short":
			return _t("TB_ROLE_HEAVY_SHORT", "Kurze Weite · Hoher Bogen")
		"long_range":
			return _t("TB_ROLE_LONG_RANGE", "Weite Schuss-Range")
		"barricade":
			return _t("TB_ROLE_BARRICADE", "Schutz-Kapsel (Boden bleibt flach)")
		_:
			return _t("TB_ROLE_NORMAL", "Normal · DMG nach Sternen")


func refresh_translations() -> void:
	if _ammo_button != null:
		_ammo_button.text = _t("TB_BTN_AMMO", "MUNITION")
	for item in ammo_catalog:
		item["role_label"] = _role_label_for(String(item.get("role", "normal")))
		item["effect_label"] = _effect_label_for(String(item.get("effect", "none")))
	if not _status_key.is_empty():
		var tpl := _t(_status_key, status_text)
		status_text = _safe_format(tpl, _status_args, status_text)
	_refresh_ui_visibility()
	queue_redraw()


func _style_ammo_button(col: Color, active: bool) -> void:
	if _ammo_button == null:
		return
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.10, 0.16, 0.28, 0.96) if active else Color(0.07, 0.10, 0.17, 0.72)
	normal_sb.border_color = col if active else COL_MUTED.darkened(0.25)
	normal_sb.set_border_width_all(2)
	normal_sb.set_corner_radius_all(8)

	var hover_sb := normal_sb.duplicate()
	hover_sb.bg_color = Color(0.16, 0.25, 0.42, 0.98) if active else normal_sb.bg_color

	var pressed_sb := normal_sb.duplicate()
	pressed_sb.bg_color = Color(0.22, 0.34, 0.54, 1.0) if active else normal_sb.bg_color

	_ammo_button.add_theme_stylebox_override("normal", normal_sb)
	_ammo_button.add_theme_stylebox_override("hover", hover_sb)
	_ammo_button.add_theme_stylebox_override("pressed", pressed_sb)
	_ammo_button.add_theme_stylebox_override("focus", normal_sb)
	_ammo_button.add_theme_stylebox_override("disabled", normal_sb)
	_ammo_button.add_theme_color_override("font_color", col if active else COL_MUTED)
	_ammo_button.add_theme_color_override("font_hover_color", col.lightened(0.15))
	_ammo_button.add_theme_color_override("font_pressed_color", COL_TEXT)
	_ammo_button.add_theme_color_override("font_disabled_color", COL_MUTED)
	_ammo_button.add_theme_font_size_override("font_size", 18)


func _setup_ui_layers() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	_ui_control = Control.new()
	_ui_control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_ui_control.size = screen
	_ui_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_control.draw.connect(_on_hud_draw)
	_ui_layer.add_child(_ui_control)

	_ammo_button = Button.new()
	_ammo_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_ammo_button.text = _t("TB_BTN_AMMO", "MUNITION")
	_ammo_button.focus_mode = Control.FOCUS_NONE
	_ammo_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_ammo_button.pressed.connect(_on_ammo_button_pressed)
	_ui_layer.add_child(_ammo_button)

	_ammo_modal_layer = CanvasLayer.new()
	_ammo_modal_layer.layer = 60
	_ammo_modal_layer.visible = false
	add_child(_ammo_modal_layer)

	_ammo_modal_control = Control.new()
	_ammo_modal_control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_ammo_modal_control.size = screen
	_ammo_modal_control.mouse_filter = Control.MOUSE_FILTER_STOP
	_ammo_modal_control.gui_input.connect(_on_ammo_modal_gui_input)
	_ammo_modal_control.draw.connect(_on_ammo_modal_draw)
	_ammo_modal_layer.add_child(_ammo_modal_control)


func _refresh_ui_visibility() -> void:
	var landscape_ok := _is_landscape_allowed()
	var can_act := _can_player_act() and landscape_ok
	var show_modal := ammo_list_open and can_act
	if not show_modal and ammo_list_open:
		ammo_list_open = false

	if _ammo_button != null:
		_ammo_button.text = _t("TB_BTN_AMMO", "MUNITION")
		_ammo_button.visible = landscape_ok
		_ammo_button.disabled = not can_act
		_ammo_button.position = _ammo_btn_rect.position
		_ammo_button.size = _ammo_btn_rect.size
		var ammo_col: Color = COL_ACCENT
		if selected_ammo_id >= 0 and selected_ammo_id < ammo_catalog.size():
			ammo_col = ammo_catalog[selected_ammo_id]["color"]
		_style_ammo_button(ammo_col, can_act)

	if _ammo_modal_layer != null:
		_ammo_modal_layer.visible = show_modal
		if show_modal and _ammo_modal_control != null:
			_ammo_modal_control.position = Vector2.ZERO
			_ammo_modal_control.size = screen
			_ammo_modal_control.queue_redraw()
	if _ui_control != null:
		_ui_control.position = Vector2.ZERO
		_ui_control.size = screen
		_ui_control.queue_redraw()


func _index_project_wav_files(root_path: String) -> void:
	_wav_paths_by_name.clear()
	var stack: Array[String] = [root_path]
	while not stack.is_empty():
		var dir_path: String = stack.pop_back()
		var da := DirAccess.open(dir_path)
		if da == null:
			continue
		da.list_dir_begin()
		var entry := da.get_next()
		while entry != "":
			if entry == "." or entry == "..":
				entry = da.get_next()
				continue
			var full_path := dir_path.path_join(entry)
			if da.current_is_dir():
				if not entry.begins_with("."):
					stack.append(full_path)
			else:
				if entry.to_lower().ends_with(".wav"):
					_wav_paths_by_name[entry.to_lower()] = full_path
			entry = da.get_next()
		da.list_dir_end()


func _load_wav_by_candidates(candidates: PackedStringArray) -> AudioStream:
	for cand in candidates:
		var lower := cand.to_lower()
		if _wav_paths_by_name.has(lower):
			var p: String = String(_wav_paths_by_name[lower])
			if ResourceLoader.exists(p):
				var res := ResourceLoader.load(p)
				if res is AudioStream:
					return res as AudioStream
	return null


func _detect_ammo_effect(name_txt: String, idx: int) -> String:
	var n := name_txt.to_lower()
	if "wall" in n or "sandsack" in n or "erdwall" in n or "barrikade" in n:
		return "barricade"
	if "säure" in n or "saeure" in n or "tox" in n or "ätz" in n or "aetz" in n:
		return "acid"
	if "eis" in n or "kryo" in n or "frost" in n or "schnee" in n or "gletscher" in n:
		return "freeze"
	if "napalm" in n or "feuer" in n or "vulkan" in n or "flammen" in n or "brenner" in n or "plasma" in n:
		return "burn"
	if "schock" in n or "wucht" in n or "donner" in n or "vortex" in n or "schall" in n or "magnet" in n:
		return "knockback"
	if "stahl" in n or "panzer" in n or "schild" in n or "titan" in n or "aegis" in n or "bohr" in n:
		return "shield_breaker"
	match idx % 8:
		0:
			return "freeze"
		2:
			return "burn"
		3:
			return "acid"
		5:
			return "knockback"
		7:
			return "shield_breaker"
		_:
			return "none"


func _build_ammo_catalog() -> void:
	ammo_catalog.clear()
	var prefixes_1 := ["Eiszapfen-Rakete", "Splitter-Rakete", "Brenner-Granate", "Säure-Kapsel", "Schockball-Rakete", "Gummigranate", "Schildbrecher-Kopf", "Funken-Rakete", "Frost-Pfeil", "Flachrakete", "Stahlbolzen", "Rauchkugel", "Splitternadel", "Säure-Salve", "Knicklicht", "Pfeil-Rakete", "Sandsturm", "Eiszapfen", "Kornhagel", "Blitzfunke", "Doppelrakete", "Prallstein", "Glasgranate", "Klingenrad", "Mini-Mörser", "Nebelbombe", "Federball", "Kieselregen", "Stahlkugel", "Rostgeschoss", "Feuerfunke", "Splitterkapsel", "Wellenball", "Klangkugel", "Steinschlag", "Zackenschuss", "Staubwolke", "Kurzschluss"]
	var prefixes_2 := ["Kryo-Rakete", "Plasma-Rakete", "Napalm-Kopf", "Säure-Granate", "Schock-Rakete", "Bohr-Rakete", "Magnet-Torpedo", "Blitz-Rakete", "Frost-Salve", "Säure-Rakete", "Vortex-Rakete", "Schall-Kopf", "Klingen-Rakete", "Splitter-II", "Sturm-Rakete", "Granat-II", "Impuls-Kopf", "Funk-II", "Zwillings-II", "Kometen-Kopf", "Wucht-Rakete", "Flammen-II", "Schock-II", "Bogen-Rakete", "Kugelblitz", "Prismen-Kopf", "Donner-II", "Säge-Rakete", "Splitterschwall", "Raketen-II", "Stahl-II", "Vulkan-Kopf", "Frost-II", "Säure-II", "Tornado-Kopf", "Pulsar-Rakete"]
	var prefixes_3 := ["Gletscher-Nova", "Mega-Nuke", "Inferno-Speer", "Säure-Sturm", "Schwarzes Loch", "Titan-Brecher", "Omega-Laser", "Kettenblitz", "Giga-Krater", "Supernova", "Himmelsspeer", "Apokalypse", "Chrono-Bruch", "Sternenfall", "Hyper-Plasma", "Weltenspalter", "Quasar-Kopf", "Aegis-Bruch", "Leviathan", "Kataklysmus", "Solar-Sturm", "Rift-Bombe", "Koloss-Rakete", "Astral-Schlag", "Endzeit-Salve", "Götterblitz", "Nexus-Kern", "Kosmischer Strahl", "Omega-Cluster", "Singularity", "Terra-Bruch", "Zenith-Schlag", "Eternity", "Ascension"]
	var suffixes := ["Mk.I", "X", "Pro", "Core", "Nova", "Burst", "Pulse", "Heavy", "Arc", "Impact"]
	var roles := ["heavy_short", "long_range", "normal"]

	for i in AMMO_COUNT:
		var tier_stars: int = 1
		var name_txt: String = ""
		var count_per_pickup: int = 6
		var role: String = roles[i % 3]
		var dmg_mult: float = 1.0
		var power_mult: float = 1.0
		var angle_bias_deg: float = 0.0
		var blast_radius: float = 42.0
		var sub_count: int = 1
		var color_tag: Color = COL_ACCENT

		if i < 45:
			tier_stars = 1
			count_per_pickup = randi_range(5, 8)
			blast_radius = randf_range(34.0, 46.0)
			sub_count = 2 if (i % 5 == 0) else 1
			name_txt = "%s %s" % [prefixes_1[i % prefixes_1.size()], suffixes[i % suffixes.size()]]
		elif i < 80:
			tier_stars = 2
			count_per_pickup = randi_range(2, 4)
			blast_radius = randf_range(50.0, 66.0)
			sub_count = 3 if (i % 4 == 0) else 2
			name_txt = "%s %s" % [prefixes_2[(i - 45) % prefixes_2.size()], suffixes[i % suffixes.size()]]
		else:
			tier_stars = 3
			count_per_pickup = randi_range(1, 2)
			blast_radius = randf_range(72.0, 102.0)
			sub_count = 5 if (i % 3 == 0) else 3
			name_txt = "%s %s" % [prefixes_3[(i - 80) % prefixes_3.size()], suffixes[i % suffixes.size()]]

		if i % 19 == 11:
			role = "barricade"
			name_txt = "Erdwall-Kapsel %s" % suffixes[i % suffixes.size()]
			tier_stars = 1 if i < 45 else (2 if i < 80 else 3)
			count_per_pickup = 3 if tier_stars == 1 else (2 if tier_stars == 2 else 1)
			blast_radius = 36.0 + float(tier_stars) * 6.0
			sub_count = 1

		var effect_name := _detect_ammo_effect(name_txt, i)

		match role:
			"heavy_short":
				dmg_mult = float(tier_stars) * 1.25
				power_mult = 0.72
				angle_bias_deg = 12.0
				color_tag = Color(1.0, 0.44, 0.56, 1.0)
			"long_range":
				dmg_mult = float(tier_stars) * 0.90
				power_mult = 1.32
				angle_bias_deg = -4.0
				color_tag = Color(0.28, 0.86, 1.0, 1.0)
			"barricade":
				dmg_mult = 0.35 * float(tier_stars)
				power_mult = 0.92
				angle_bias_deg = 4.0
				color_tag = Color(0.68, 0.54, 0.34, 1.0)
			_:
				dmg_mult = float(tier_stars) * 1.08
				power_mult = 1.06
				angle_bias_deg = 0.0
				color_tag = Color(0.45, 0.94, 0.66, 1.0)

		if role != "barricade":
			match effect_name:
				"freeze":
					color_tag = COL_FROST
				"burn":
					power_mult = maxf(power_mult, 1.28)
					dmg_mult = float(tier_stars) * 0.72
					color_tag = COL_BURN
				"acid":
					power_mult = minf(power_mult, 0.62)
					angle_bias_deg = 10.0
					dmg_mult = float(tier_stars) * 0.85
					color_tag = COL_ACID
				"knockback":
					color_tag = Color(0.84, 0.52, 1.0, 1.0)
				"shield_breaker":
					color_tag = Color(1.0, 0.68, 0.24, 1.0)

		ammo_catalog.append({
			"id": i,
			"name": name_txt,
			"stars": tier_stars,
			"role": role,
			"role_label": _role_label_for(role),
			"effect": effect_name,
			"effect_label": _effect_label_for(effect_name),
			"pickup_count": count_per_pickup,
			"dmg_mult": dmg_mult,
			"power_mult": power_mult,
			"angle_bias_deg": angle_bias_deg,
			"radius": blast_radius,
			"sub_count": sub_count,
			"color": color_tag
		})


func _find_sound_menu() -> Node:
	if _sound_menu_node != null and is_instance_valid(_sound_menu_node):
		return _sound_menu_node
	var candidates := [
		"/root/SoundMenu",
		"/root/SoundMenue",
		"/root/AudioMenu",
		"/root/SoundManager",
		"/root/AudioManager",
		"/root/GameOverlay"
	]
	for path_str in candidates:
		var n := get_node_or_null(path_str)
		if n != null:
			_sound_menu_node = n
			return n
	return null


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_impact_player = AudioStreamPlayer.new()
	add_child(_impact_player)
	_find_sound_menu()

	var sound_map := {
		"shoot": PackedStringArray(["Attack.wav", "Phase Missile.wav", "Turret Reload.wav"]),
		"special": PackedStringArray(["Phase Missile.wav", "Molotov.wav", "Charge.wav"]),
		"explode": PackedStringArray(["Rolling Thunder.wav", "Molotov.wav", "Damage.wav"]),
		"impact": PackedStringArray(["Damage.wav", "Fall.wav", "Rolling Thunder.wav"]),
		"click": PackedStringArray(["Click.wav", "UI Click.wav", "Select.wav", "Button.wav"]),
		"pickup": PackedStringArray(["Power Up.wav", "Combo.wav", "Heal.wav"]),
		"switch": PackedStringArray(["Turret Reload.wav", "Slide.wav", "Charge.wav"]),
		"wave": PackedStringArray(["Start.wav", "Power Up.wav"]),
		"win": PackedStringArray(["Firework.wav", "Power Up.wav", "Start.wav"]),
		"wreck": PackedStringArray(["Rolling Thunder.wav", "Damage.wav", "Fall.wav"]),
		"heal": PackedStringArray(["Heal.wav", "Power Up.wav", "Combo.wav"])
	}

	for k in sound_map.keys():
		var loaded := _load_wav_by_candidates(sound_map[k])
		_sfx_cache[k] = loaded if loaded != null else _make_tone(String(k))


func _make_tone(kind: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.12
	var f0 := 320.0
	var f1 := 140.0
	var amp := 0.25
	match kind:
		"click":
			dur = 0.035; f0 = 960.0; f1 = 420.0; amp = 0.20
		"impact":
			dur = 0.14; f0 = 185.0; f1 = 52.0; amp = 0.34
		"shoot":
			dur = 0.16; f0 = 280.0; f1 = 95.0; amp = 0.28
		"special":
			dur = 0.24; f0 = 520.0; f1 = 980.0; amp = 0.30
		"explode":
			dur = 0.28; f0 = 135.0; f1 = 36.0; amp = 0.32
		"pickup":
			dur = 0.15; f0 = 520.0; f1 = 1040.0; amp = 0.24
		"heal":
			dur = 0.22; f0 = 480.0; f1 = 960.0; amp = 0.26
		"switch":
			dur = 0.07; f0 = 680.0; f1 = 820.0; amp = 0.18
		"wave":
			dur = 0.25; f0 = 440.0; f1 = 660.0; amp = 0.24
		"win":
			dur = 0.38; f0 = 523.25; f1 = 1046.5; amp = 0.30
		"wreck":
			dur = 0.34; f0 = 190.0; f1 = 44.0; amp = 0.35

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0
	for i in samples:
		var prog := float(i) / float(samples)
		var freq := lerpf(f0, f1, prog)
		phase += TAU * freq / float(mix_rate)
		var raw := sin(phase)
		if kind == "click":
			raw = sin(phase) * 0.75 + sin(phase * 2.5) * 0.25
		elif kind == "impact":
			raw = sin(phase) * 0.45 + sin(phase * 4.3) * 0.55
		elif kind == "explode" or kind == "wreck":
			raw = (raw * 0.35) + (sin(phase * 3.7) * 0.65)
		elif kind == "shoot" or kind == "special":
			raw = (raw * 0.6) + (sin(phase * 2.13) * 0.4)
		var env := (1.0 - prog) * minf(1.0, prog * 36.0)
		pcm.encode_s16(i * 2, clampi(int(raw * amp * env * 32767.0), -32768, 32767))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _get_sfx_volume_db() -> float:
	var sm := _find_sound_menu()
	if sm != null:
		if "sfx_volume" in sm:
			return linear_to_db(maxf(0.001, float(sm.get("sfx_volume"))))
		elif "master_volume" in sm:
			return linear_to_db(maxf(0.001, float(sm.get("master_volume"))))
	return 0.0


func _play_sfx(kind: String) -> void:
	if not is_inside_tree():
		return
	var sm := _find_sound_menu()
	if sm != null and "muted" in sm and bool(sm.get("muted")):
		return

	if kind == "click":
		var click_stream: AudioStream = _sfx_cache.get("click", null)
		if click_stream != null and _sfx_player != null:
			_sfx_player.volume_db = _get_sfx_volume_db()
			_sfx_player.stream = click_stream
			_sfx_player.play()
		return

	if kind == "impact":
		var imp_stream: AudioStream = _sfx_cache.get("impact", null)
		if imp_stream != null and _impact_player != null:
			_impact_player.volume_db = _get_sfx_volume_db()
			_impact_player.stream = imp_stream
			_impact_player.play()
		return

	if sm != null:
		for method_name in ["play_sfx", "play_sound", "play_effect", "spiele_sound", "spuele_sound"]:
			if sm.has_method(method_name):
				sm.call(method_name, kind)
				return

	if _sfx_player == null:
		return
	var st: AudioStream = _sfx_cache.get(kind, null)
	if st != null:
		_sfx_player.volume_db = _get_sfx_volume_db()
		_sfx_player.stream = st
		_sfx_player.play()


func _load_tank_config() -> void:
	var e: Dictionary = TBConfig.eigener()
	if not e.is_empty():
		player_max_hp = maxi(20, int(e.get("leben", 5)) * 20)
		player_hp = player_max_hp
		player_speed = clampf(float(e.get("tempo", 180.0)), 130.0, 235.0)
		player_damage = maxi(10, int(e.get("schaden", 1)) * 22)

	var g: Dictionary = TBConfig.gegner()
	if not g.is_empty():
		base_enemy_hp = maxi(40, int(g.get("leben", 5)) * 20)
		base_enemy_speed = clampf(float(g.get("tempo", 170.0)) * 0.85, 95.0, 195.0)
		base_enemy_damage = maxi(8, int(g.get("schaden", 1)) * 20)

	p2_max_hp = player_max_hp
	p2_hp = p2_max_hp
	p2_speed = player_speed
	p2_damage = player_damage


func _get_current_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x > 1.0 and r.y > 1.0:
			return r
	return get_viewport_rect().size


func _is_landscape_allowed() -> bool:
	var sz := _get_current_size()
	if sz.x <= 0.0 or sz.y <= 0.0:
		return false
	return sz.x > sz.y


func _update_screen_size() -> void:
	var old_screen := screen
	screen = _get_current_size()
	sun_screen_pos = Vector2(screen.x * randf_range(0.72, 0.85) if sun_screen_pos.x <= 1.0 else (sun_screen_pos.x / maxf(1.0, old_screen.x)) * screen.x, screen.y * 0.16)
	if old_screen.x > 1.0 and old_screen.y > 1.0 and not heights.is_empty():
		player_pos.x = clampf((player_pos.x / old_screen.x) * screen.x, 56.0, screen.x * 0.44)
		p2_pos.x = clampf((p2_pos.x / old_screen.x) * screen.x, screen.x * 0.56, screen.x - 56.0)
		for b in enemies:
			var bpos: Vector2 = b["pos"]
			b["pos"] = Vector2(clampf((bpos.x / old_screen.x) * screen.x, screen.x * 0.52, screen.x - 56.0), bpos.y)
		for obs in obstacles:
			var ox_val: float = float(obs.get("x", 0.0))
			obs["x"] = clampf((ox_val / old_screen.x) * screen.x, 90.0, screen.x - 90.0)
	_update_hud_rects()
	if heights.is_empty():
		_generate_world_for_match()
	if clouds.is_empty():
		_generate_clouds()
	_snap_entities_to_ground()


func _update_hud_rects() -> void:
	var pad := 16.0
	var btn_h := 56.0
	var y_bottom := screen.y - btn_h - 14.0
	_left_btn_rect = Rect2(pad, y_bottom, 76.0, btn_h)
	_right_btn_rect = Rect2(pad + 86.0, y_bottom, 76.0, btn_h)
	_fire_button_rect = Rect2(screen.x - 166.0, y_bottom, 150.0, btn_h)
	_ammo_btn_rect = Rect2(screen.x - 366.0, y_bottom, 186.0, btn_h)

	var list_w := minf(720.0, screen.x - 56.0)
	var list_h := minf(446.0, screen.y - 96.0)
	var lx := (screen.x - list_w) * 0.5
	var ly := (screen.y - list_h) * 0.5
	_ammo_list_rect = Rect2(lx, ly, list_w, list_h)
	_ammo_close_rect = Rect2(lx + list_w - 44.0, ly + 10.0, 32.0, 28.0)
	_ammo_prev_rect = Rect2(lx + 16.0, ly + list_h - 42.0, 56.0, 30.0)
	_ammo_next_rect = Rect2(lx + list_w - 72.0, ly + list_h - 42.0, 56.0, 30.0)

	_ammo_filter_rects.clear()
	var filter_defs := [
		{"key": "all", "label": _t("TB_FLT_ALL", "ALLE")},
		{"key": "1", "label": "1★"},
		{"key": "2", "label": "2★"},
		{"key": "3", "label": "3★"},
		{"key": "freeze", "label": _t("TB_FLT_FROST", "FROST")},
		{"key": "burn", "label": _t("TB_FLT_BURN", "BRENNT")},
		{"key": "acid", "label": _t("TB_FLT_ACID", "SÄURE")},
		{"key": "knockback", "label": _t("TB_FLT_KNOCK", "RÜCKSTOSS")}
	]
	var f_gap := 5.0
	var f_w := (list_w - 32.0 - f_gap * float(filter_defs.size() - 1)) / float(filter_defs.size())
	var f_y := ly + 42.0
	for f_idx in filter_defs.size():
		var fd: Dictionary = filter_defs[f_idx]
		var fx := lx + 16.0 + float(f_idx) * (f_w + f_gap)
		_ammo_filter_rects.append({
			"key": String(fd["key"]),
			"label": String(fd["label"]),
			"rect": Rect2(fx, f_y, f_w, 24.0)
		})


func _on_viewport_resized() -> void:
	_update_screen_size()
	_refresh_ui_visibility()
	queue_redraw()


func _clear_player_drive_inputs() -> void:
	_left_touch_indices.clear()
	_right_touch_indices.clear()
	player_vx = 0.0
	p2_vx = 0.0


func _can_player_act() -> bool:
	if round_over or victory_anim_active or not projectiles.is_empty() or not player_turn:
		return false
	if _is_p2_active():
		return not p2_destroyed
	return not player_destroyed


func _heal_player(amount: int, reason_txt: String) -> void:
	if amount <= 0:
		return
	if _is_p2_active():
		if p2_destroyed:
			return
		var before2 := p2_hp
		p2_hp = mini(p2_max_hp, p2_hp + amount)
		var healed2 := p2_hp - before2
		if healed2 > 0:
			_play_sfx("heal")
			_spawn_popup(p2_pos + Vector2(0.0, -34.0), "+%d HP" % healed2, COL_HEAL)
			_spawn_explosion_particles(p2_pos + Vector2(0.0, -16.0), COL_HEAL, 14)
			_set_status("TB_HEAL_GAINED", "%s (+%d HP)", [reason_txt, healed2])
	else:
		if player_destroyed:
			return
		var before := player_hp
		player_hp = mini(player_max_hp, player_hp + amount)
		var healed := player_hp - before
		if healed > 0:
			_play_sfx("heal")
			_spawn_popup(player_pos + Vector2(0.0, -34.0), "+%d HP" % healed, COL_HEAL)
			_spawn_explosion_particles(player_pos + Vector2(0.0, -16.0), COL_HEAL, 14)
			_set_status("TB_HEAL_GAINED", "%s (+%d HP)", [reason_txt, healed])


func _apply_frost_to_bot(bot: Dictionary) -> void:
	var bpos: Vector2 = bot["pos"]
	var already_skipping := int(bot.get("skip_turns", 0)) > 0
	var already_slow := int(bot.get("frost_slow_turns", 0)) > 0
	if not already_skipping and not already_slow:
		bot["skip_turns"] = maxi(1, int(bot.get("skip_turns", 0)) + 1)
		bot["fuel"] = 0.0
		_spawn_popup(bpos + Vector2(0.0, -52.0), _t("TB_POPUP_FROZEN", "EINGEFROREN"), COL_FROST)
	else:
		bot["frost_slow_turns"] = maxi(int(bot.get("frost_slow_turns", 0)) + 2, 2)
		var slowed_fuel: float = float(bot.get("fuel", 0.0)) / FROST_SLOW_FUEL_MULT
		bot["fuel"] = maxf(0.0, slowed_fuel)
		_spawn_popup(bpos + Vector2(0.0, -52.0), _t("TB_POPUP_FROST_SLOW", "EIS-TEMPO (LANGSAM)"), COL_FROST)


func _apply_frost_to_player() -> void:
	var already_skipping := player_skip_turns > 0
	var already_slow := player_frost_slow_turns > 0
	if not already_skipping and not already_slow:
		player_skip_turns = maxi(1, player_skip_turns + 1)
		player_fuel = 0.0
		_spawn_popup(player_pos + Vector2(0.0, -52.0), _t("TB_POPUP_FROZEN", "EINGEFROREN"), COL_FROST)
	else:
		player_frost_slow_turns = maxi(player_frost_slow_turns + 2, 2)
		player_fuel = maxf(0.0, player_fuel / FROST_SLOW_FUEL_MULT)
		_spawn_popup(player_pos + Vector2(0.0, -52.0), _t("TB_POPUP_FROST_SLOW", "EIS-TEMPO (LANGSAM)"), COL_FROST)


func _apply_frost_to_p2() -> void:
	var already_skipping := p2_skip_turns > 0
	var already_slow := p2_frost_slow_turns > 0
	if not already_skipping and not already_slow:
		p2_skip_turns = maxi(1, p2_skip_turns + 1)
		p2_fuel = 0.0
		_spawn_popup(p2_pos + Vector2(0.0, -52.0), _t("TB_POPUP_FROZEN", "EINGEFROREN"), COL_FROST)
	else:
		p2_frost_slow_turns = maxi(p2_frost_slow_turns + 2, 2)
		p2_fuel = maxf(0.0, p2_fuel / FROST_SLOW_FUEL_MULT)
		_spawn_popup(p2_pos + Vector2(0.0, -52.0), _t("TB_POPUP_FROST_SLOW", "EIS-TEMPO (LANGSAM)"), COL_FROST)


func _start_new_run() -> void:
	randomize()
	_load_tank_config()
	_clear_player_drive_inputs()
	_aim_touch_index = -1
	_mode_poll_timer = 0.0

	local_two_player = _detect_local_two_player()
	p2_turn = false

	player_hp = player_max_hp
	player_destroyed = false
	player_skip_turns = 0
	player_frost_slow_turns = 0
	player_susp_bounce = 0.0
	player_fuel = player_max_fuel

	p2_hp = p2_max_hp
	p2_destroyed = false if local_two_player else true
	p2_skip_turns = 0
	p2_frost_slow_turns = 0
	p2_susp_bounce = 0.0
	p2_fuel = p2_max_fuel
	p2_aim_angle_deg = 42.0
	p2_shot_power = clampf(screen.x * 0.56, 460.0, 920.0)

	revive_shield_timer = 0.0 if local_two_player else 2.0
	wave_number = 1
	weather_mode = "clear"
	combo_streak = 0
	_shot_hit_any = false
	_shot_direct_hit = false
	_gust_timer = 5.5
	track_marks.clear()
	projectiles.clear()
	supply_drops.clear()
	buried_crystals.clear()
	obstacles.clear()
	dot_zones.clear()
	floating_popups.clear()
	particles.clear()
	tank_wrecks.clear()
	victory_anim_active = false
	victory_anim_timer = 0.0
	_victory_rocket_timer = 0.0
	_pending_next_wave = -1
	ammo_inventory.clear()
	selected_ammo_id = -1
	ammo_list_open = false
	ammo_page = 0
	ammo_filter = "all"
	round_over = false
	score = 0
	_drop_timer = 3.5
	aim_angle_deg = 42.0
	shot_power = clampf(screen.x * 0.56, 460.0, 920.0)
	_generate_world_for_match()
	_generate_clouds()
	_setup_wave(1, true)
	setze_modus(local_two_player)
	_grant_random_ammo(1)
	_refresh_ui_visibility()
	queue_redraw()


func _restart_after_game_over() -> void:
	_start_new_run()


func _bot_count_for_wave(w: int) -> int:
	if local_two_player:
		return 0
	if w >= 80:
		return MAX_BOTS
	elif w >= 40:
		return 3
	elif w >= 20:
		return 2
	return 1


func _roll_bot_role(idx: int, is_boss: bool) -> String:
	if is_boss:
		return "boss"
	var roles := ["flanker", "medic", "mortar", "assault"]
	return roles[(idx + wave_number) % roles.size()]


func _roll_bot_turn_fuel(is_boss: bool, bot_role: String = "assault") -> float:
	var mult := randf_range(0.55, 1.25)
	if bot_role == "flanker":
		mult *= 1.35
	elif bot_role == "mortar":
		mult *= 0.70
	if is_boss:
		mult *= 0.85
	return maxf(35.0, MAX_MOVE_DIST_PER_TURN * mult)


func _generate_terrain_obstacles() -> void:
	obstacles.clear()
	var spots: Array[float] = [0.34, 0.50, 0.66]
	for idx in spots.size():
		var ox: float = screen.x * spots[idx] + randf_range(-28.0, 28.0)
		ox = clampf(ox, 110.0, screen.x - 110.0)
		var is_bunker: bool = (idx == 1)
		obstacles.append({
			"x": ox,
			"y": _sample_ground_y(ox),
			"w": 28.0 if is_bunker else 24.0,
			"h": 24.0 if is_bunker else 19.0,
			"hp": 55 if is_bunker else 40,
			"max_hp": 55 if is_bunker else 40,
			"is_bunker": is_bunker
		})


func _setup_wave(w: int, full_reset_player: bool) -> void:
	wave_number = w
	local_two_player = _detect_local_two_player()
	var weathers := ["clear", "storm", "fog"]
	weather_mode = weathers[(w - 1) % weathers.size()]
	var wind_range := 155.0 if weather_mode == "storm" else 110.0
	wind = randf_range(-wind_range, wind_range)
	_gust_timer = randf_range(3.5, 6.5) if weather_mode == "storm" else randf_range(5.0, 8.0)
	dot_zones.clear()

	if full_reset_player:
		player_frost_slow_turns = 0
		p2_frost_slow_turns = 0

	if player_skip_turns > 0:
		player_skip_turns -= 1
		player_fuel = 0.0
	else:
		player_fuel = player_max_fuel

	if p2_skip_turns > 0:
		p2_skip_turns -= 1
		p2_fuel = 0.0
	else:
		p2_fuel = p2_max_fuel

	player_turn = true
	p2_turn = false
	ammo_list_open = false
	ammo_page = 0
	_aim_touch_index = -1
	_clear_player_drive_inputs()
	_ai_has_fired = false

	if full_reset_player:
		player_pos.x = screen.x * 0.16
		p2_pos.x = screen.x * 0.84
	else:
		player_pos.x = clampf(player_pos.x, 56.0, screen.x * 0.35)
		p2_pos.x = clampf(p2_pos.x, screen.x * 0.65, screen.x - 56.0)
		var wave_heal := maxi(12, int(round(float(player_max_hp) * 0.22)))
		_heal_player(wave_heal, _t("TB_WAVE_REPAIR", "Wellen-Reparatur"))

	if local_two_player:
		enemies.clear()
		active_enemy_idx = 0
		p2_destroyed = false
		p2_hp = maxi(1, p2_hp) if not full_reset_player else p2_max_hp
	else:
		p2_destroyed = true
		_spawn_bots_for_wave(w)

	if full_reset_player or obstacles.is_empty():
		_generate_terrain_obstacles()

	_snap_entities_to_ground()
	if supply_drops.is_empty() or full_reset_player:
		supply_drops.clear()
		buried_crystals.clear()
		_spawn_initial_pickups()

	var w_txt := _weather_label()
	if local_two_player:
		_set_status("TB_STATUS_2P_P1", "Lokaler 2P-Modus [%s] – Spieler 1 ist dran", [w_txt])
	else:
		var count := enemies.size()
		var has_boss := (w >= 80)
		if has_boss:
			_set_status("TB_STATUS_WAVE_BOSS_WEATHER", "WELLE %d [%s] (BOSS!) – Dein Zug", [w, w_txt])
		else:
			var bot_word := _t("TB_BOT_SINGULAR", "Bot") if count == 1 else _t("TB_BOT_PLURAL", "Bots")
			_set_status("TB_STATUS_WAVE_BOTS_WEATHER", "WELLE %d [%s] (%d %s) – Dein Zug", [w, w_txt, count, bot_word])

	_refresh_ui_visibility()


func _spawn_tank_wreck_parts(origin: Vector2, body_col: Color, is_boss: bool, facing_left: bool) -> void:
	_play_sfx("wreck")
	var sc := 1.32 if is_boss else 1.0
	var dir_sign := -1.0 if facing_left else 1.0

	tank_wrecks.append({
		"part_type": "hull",
		"pos": origin + Vector2(0.0, -14.0 * sc),
		"vel": Vector2(randf_range(-65.0, 65.0), randf_range(-190.0, -110.0)),
		"rot": 0.0,
		"vrot": randf_range(-4.5, 4.5),
		"color": body_col,
		"scale": sc,
		"settled": false,
		"alpha": 1.0,
		"fade_delay": 0.65
	})
	tank_wrecks.append({
		"part_type": "turret",
		"pos": origin + Vector2(0.0, -24.0 * sc),
		"vel": Vector2(dir_sign * randf_range(50.0, 145.0), randf_range(-270.0, -170.0)),
		"rot": 0.0,
		"vrot": randf_range(-9.0, 9.0),
		"color": body_col.lightened(0.18),
		"scale": sc,
		"settled": false,
		"alpha": 1.0,
		"fade_delay": 0.65
	})
	tank_wrecks.append({
		"part_type": "barrel",
		"pos": origin + Vector2(dir_sign * 14.0 * sc, -23.0 * sc),
		"vel": Vector2(dir_sign * randf_range(90.0, 185.0), randf_range(-240.0, -140.0)),
		"rot": -0.4 * dir_sign,
		"vrot": randf_range(-11.0, 11.0),
		"color": COL_ACCENT,
		"scale": sc,
		"settled": false,
		"alpha": 1.0,
		"fade_delay": 0.65
	})
	for k in 4:
		var ox := lerpf(-18.0, 18.0, float(k) / 3.0) * sc
		tank_wrecks.append({
			"part_type": "wheel" if k % 2 == 0 else "track",
			"pos": origin + Vector2(ox, -6.0 * sc),
			"vel": Vector2(randf_range(-130.0, 130.0), randf_range(-210.0, -95.0)),
			"rot": 0.0,
			"vrot": randf_range(-12.0, 12.0),
			"color": Color(0.28, 0.32, 0.40, 1.0),
			"scale": sc,
			"settled": false,
			"alpha": 1.0,
			"fade_delay": 0.65
		})


func _trigger_wave_victory_celebration(next_wave: int) -> void:
	if local_two_player:
		return
	victory_anim_active = true
	victory_anim_timer = 1.8
	_victory_rocket_timer = 0.05
	_pending_next_wave = next_wave
	round_over = false
	score += wave_number * 150
	_set_status("TB_WAVE_WON_NEXT", "DU HAST GEWONNEN! Welle %d startet...", [next_wave])
	_play_sfx("win")
	_submit_score_if_possible()


func _generate_clouds() -> void:
	clouds.clear()
	for i in 7:
		clouds.append({
			"x": randf_range(0.0, screen.x),
			"y": randf_range(38.0, screen.y * 0.27),
			"w": randf_range(105.0, 200.0),
			"h": randf_range(20.0, 34.0),
			"speed": randf_range(7.0, 20.0)
		})


func _smooth_terrain_heights() -> void:
	if heights.size() < 3:
		return
	var tmp := heights.duplicate()
	for pass_idx in 5:
		for i in range(1, tmp.size() - 1):
			tmp[i] = (tmp[i - 1] + tmp[i] * 2.0 + tmp[i + 1]) * 0.25
	var max_step_delta := 1.8
	for i in range(1, tmp.size()):
		tmp[i] = clampf(tmp[i], tmp[i - 1] - max_step_delta, tmp[i - 1] + max_step_delta)
		tmp[i] = clampf(tmp[i], screen.y * 0.56, screen.y - 102.0)
	heights = tmp


func _generate_world_for_match() -> void:
	sun_screen_pos = Vector2(screen.x * randf_range(0.68, 0.86), screen.y * randf_range(0.13, 0.21))

	stars.clear()
	for s_i in 36:
		stars.append({
			"x": randf_range(16.0, screen.x - 16.0),
			"y": randf_range(14.0, screen.y * 0.36),
			"r": randf_range(1.0, 2.2),
			"phase": randf_range(0.0, TAU)
		})

	var count := maxi(2, int(ceil(screen.x / TERRAIN_STEP)) + 1)
	heights.resize(count)
	var base_y := screen.y * 0.68
	var p1 := randf_range(0.0, TAU)
	var p2 := randf_range(0.0, TAU)
	var f1 := randf_range(0.0045, 0.0085)
	var a1 := screen.y * randf_range(0.022, 0.042)
	var a2 := screen.y * randf_range(0.008, 0.016)

	for i in count:
		var x := float(i) * TERRAIN_STEP
		var h := base_y
		h += sin(x * f1 + p1) * a1
		h += cos(x * (f1 * 2.1) + p2) * a2
		heights[i] = clampf(h, screen.y * 0.56, screen.y - 102.0)

	_smooth_terrain_heights()

	bg_far_peaks.resize(9)
	bg_near_peaks.resize(7)
	for j in bg_far_peaks.size():
		bg_far_peaks[j] = screen.y * randf_range(0.32, 0.56)
	for k in bg_near_peaks.size():
		bg_near_peaks[k] = screen.y * randf_range(0.44, 0.64)


func _sample_ground_y(x: float) -> float:
	if heights.is_empty():
		return screen.y * 0.68
	var idx_f := clampf(x / TERRAIN_STEP, 0.0, float(heights.size() - 1))
	var i0 := int(floor(idx_f))
	var i1 := mini(i0 + 1, heights.size() - 1)
	var t := idx_f - float(i0)
	return lerpf(heights[i0], heights[i1], t)


func _sample_drive_ground_y(x: float) -> float:
	if heights.is_empty():
		return screen.y * 0.68
	var y_c := _sample_ground_y(x)
	var y_l := _sample_ground_y(x - 12.0)
	var y_r := _sample_ground_y(x + 12.0)
	return (y_c * 0.5 + y_l * 0.25 + y_r * 0.25)


func _sample_ground_slope(x: float) -> float:
	var dx := 16.0
	var y_l := _sample_ground_y(x - dx)
	var y_r := _sample_ground_y(x + dx)
	return clampf(atan2(y_r - y_l, dx * 2.0), -0.32, 0.32)


func _snap_entities_to_ground() -> void:
	if not player_destroyed:
		var p1_max_x := screen.x * 0.92 if local_two_player else screen.x * 0.46
		player_pos.x = clampf(player_pos.x, 54.0, p1_max_x)
		var target_py := _sample_drive_ground_y(player_pos.x)
		player_pos.y = lerpf(player_pos.y, target_py, 0.72)
		player_tilt = lerpf(player_tilt, _sample_ground_slope(player_pos.x), 0.30)

	if local_two_player and not p2_destroyed:
		p2_pos.x = clampf(p2_pos.x, screen.x * 0.08, screen.x - 54.0)
		var target_p2y := _sample_drive_ground_y(p2_pos.x)
		p2_pos.y = lerpf(p2_pos.y, target_p2y, 0.72)
		p2_tilt = lerpf(p2_tilt, _sample_ground_slope(p2_pos.x), 0.30)

	if not local_two_player:
		for b in enemies:
			var bpos: Vector2 = b["pos"]
			bpos.x = clampf(bpos.x, screen.x * 0.50, screen.x - 54.0)
			bpos.y = _sample_drive_ground_y(bpos.x)
			b["pos"] = bpos
			b["tilt"] = lerpf(float(b["tilt"]), _sample_ground_slope(bpos.x), 0.28)

	for obs in obstacles:
		var ox_val: float = float(obs.get("x", 0.0))
		obs["y"] = _sample_ground_y(ox_val)

	for dz in dot_zones:
		var dx_val: float = float(dz.get("x", 0.0))
		dz["y"] = _sample_ground_y(dx_val)

	for d in supply_drops:
		if d["landed"]:
			var dpos: Vector2 = d["pos"]
			d["pos"] = Vector2(dpos.x, _sample_ground_y(dpos.x))


func _add_track_mark(x: float) -> void:
	var gy := _sample_ground_y(x)
	track_marks.append({"x": x, "y": gy, "alpha": 0.65})
	if track_marks.size() > 150:
		track_marks.remove_at(0)


func _roll_random_ammo_id() -> int:
	var r := randf()
	if r < 0.60:
		return randi_range(0, 44)
	elif r < 0.88:
		return randi_range(45, 79)
	else:
		return randi_range(80, AMMO_COUNT - 1)


func _grant_random_ammo(extra_count: int = 0) -> Dictionary:
	var id := _roll_random_ammo_id()
	var item := ammo_catalog[id]
	var add_amount: int = int(item["pickup_count"]) + extra_count
	ammo_inventory[id] = int(ammo_inventory.get(id, 0)) + add_amount
	selected_ammo_id = id
	return {"item": item, "added": add_amount}


func _spawn_initial_pickups() -> void:
	for i in 3:
		var bx := screen.x * lerpf(0.24, 0.76, float(i) / 2.0) + randf_range(-35.0, 35.0)
		bx = clampf(bx, 85.0, screen.x - 85.0)
		var is_heal := (i == 1)
		supply_drops.append({
			"kind": "heal_crate" if is_heal else "crate",
			"heal_amount": 25 if is_heal else 0,
			"fuel_boost": 0.0,
			"shield_grant": 0.0,
			"pos": Vector2(bx, _sample_ground_y(bx)),
			"vel": Vector2.ZERO,
			"ammo_id": _roll_random_ammo_id(),
			"landed": true,
			"sway_phase": randf_range(0.0, TAU)
		})

	for c in 6:
		var cx := screen.x * randf_range(0.14, 0.86)
		var gy := _sample_ground_y(cx)
		var cy := minf(screen.y - 16.0, gy + randf_range(16.0, 42.0))
		buried_crystals.append({
			"pos": Vector2(cx, cy),
			"ammo_id": _roll_random_ammo_id(),
			"heal_amount": 20 if (c % 3 == 0) else 0,
			"exposed": false,
			"collected": false
		})

	_spawn_parachute_drop()


func _spawn_parachute_drop() -> void:
	var dx := screen.x * randf_range(0.20, 0.80)
	var roll := randf()
	var kind := "parachute"
	var heal_amt := 0
	var fuel_b := 0.0
	var shield_g := 0.0

	if roll < 0.26:
		kind = "heal_parachute"
		heal_amt = 28
	elif roll < 0.44:
		kind = "fuel_parachute"
		fuel_b = 65.0
	elif roll < 0.60:
		kind = "shield_parachute"
		shield_g = 4.0

	supply_drops.append({
		"kind": kind,
		"heal_amount": heal_amt,
		"fuel_boost": fuel_b,
		"shield_grant": shield_g,
		"pos": Vector2(dx, 44.0),
		"vel": Vector2(wind * 0.10, 72.0),
		"ammo_id": _roll_random_ammo_id(),
		"landed": false,
		"sway_phase": randf_range(0.0, TAU)
	})


func _on_ammo_button_pressed() -> void:
	if not _can_player_act() or not _is_landscape_allowed():
		return
	_play_sfx("click")
	if ammo_list_open:
		_close_ammo_list()
	else:
		ammo_list_open = true
		ammo_page = 0
		_aim_touch_index = -1
		_clear_player_drive_inputs()
		_refresh_ui_visibility()


func _close_ammo_list() -> void:
	ammo_list_open = false
	ammo_page = 0
	_aim_touch_index = -1
	_refresh_ui_visibility()


func _select_ammo_by_id(id: int) -> void:
	if not _can_player_act():
		_close_ammo_list()
		return
	if id >= 0:
		var left: int = int(ammo_inventory.get(id, 0))
		if left <= 0:
			id = -1
	selected_ammo_id = id
	ammo_list_open = false
	ammo_page = 0
	_aim_touch_index = -1
	_clear_player_drive_inputs()
	_play_sfx("click")
	_update_ammo_status()
	_refresh_ui_visibility()


func _update_ammo_status() -> void:
	var who := _active_player_label()
	if selected_ammo_id == -1:
		var starter_name := _t("TB_STARTER_GRENADE", "Startgranate")
		if local_two_player:
			_set_status("TB_STATUS_2P_AMMO_STARTER", "%s dran – %s (∞)", [who, starter_name])
		else:
			_set_status("TB_STATUS_SELECTED_STARTER", "Welle %d – Gewählt: %s (∞)", [wave_number, starter_name])
	else:
		var item := ammo_catalog[selected_ammo_id]
		var stars_str := "★".repeat(int(item["stars"]))
		var left: int = int(ammo_inventory.get(selected_ammo_id, 0))
		var eff_txt := _effect_label_for(String(item.get("effect", "none")))
		if local_two_player:
			_set_status("TB_STATUS_2P_AMMO", "%s dran – %s [%s] (%d) · %s", [who, item["name"], stars_str, left, eff_txt])
		else:
			_set_status("TB_STATUS_SELECTED_AMMO", "Welle %d – %s [%s] (%d) · %s", [wave_number, item["name"], stars_str, left, eff_txt])


func _spawn_ground_zone(cx: float, radius: float, kind: String, dmg: int, tint_col: Color) -> void:
	dot_zones.append({
		"x": cx,
		"y": _sample_ground_y(cx),
		"radius": maxf(34.0, radius),
		"dmg": dmg,
		"turns": 1,
		"fading": false,
		"fade_alpha": 1.0,
		"kind": kind,
		"color": tint_col
	})


func _apply_ground_visual_effect(cx: float, radius: float, effect_name: String, role_name: String, proj_col: Color, tier_stars: int) -> void:
	for idx in range(obstacles.size() - 1, -1, -1):
		var obs: Dictionary = obstacles[idx]
		var ox: float = float(obs.get("x", 0.0))
		var oy: float = float(obs.get("y", 0.0))
		var oh: float = float(obs.get("h", 18.0))
		if Vector2(cx, _sample_ground_y(cx)).distance_to(Vector2(ox, oy - oh * 0.5)) <= radius + 14.0:
			var ohp: int = int(obs.get("hp", 40)) - maxi(14, int(round(radius * 0.45)))
			obs["hp"] = ohp
			if ohp <= 0:
				_spawn_explosion_particles(Vector2(ox, oy - 10.0), COL_MUTED, 14)
				_spawn_popup(Vector2(ox, oy - 24.0), _t("TB_POPUP_BROKEN", "ZERTRÜMMERT"), COL_MUTED)
				obstacles.remove_at(idx)

	for cry in buried_crystals:
		if not cry["collected"]:
			var cpos: Vector2 = cry["pos"]
			var gy := _sample_ground_y(cpos.x)
			if absf(cpos.x - cx) <= radius * 1.15:
				cry["exposed"] = true
				cry["pos"] = Vector2(cpos.x, gy - 8.0)

	if effect_name == "burn":
		var burn_dmg := clampi(1 + maxi(0, tier_stars - 1), 1, 3)
		_spawn_ground_zone(cx, radius * 0.80, "burn", burn_dmg, COL_BURN)
	elif effect_name == "acid":
		var acid_dmg := clampi(3 + tier_stars + (1 if tier_stars >= 3 else 0), 4, 7)
		_spawn_ground_zone(cx, radius * 0.80, "acid", acid_dmg, COL_ACID)
	elif effect_name == "freeze":
		_spawn_ground_zone(cx, radius * 0.78, "freeze", 0, COL_FROST)
	elif effect_name == "knockback":
		_spawn_ground_zone(cx, radius * 0.82, "shock", 0, Color(0.84, 0.52, 1.0, 1.0))
	elif effect_name == "shield_breaker":
		_spawn_ground_zone(cx, radius * 0.76, "spark", 0, Color(1.0, 0.68, 0.24, 1.0))
	elif role_name == "barricade":
		_spawn_ground_zone(cx, radius * 0.75, "spark", 0, COL_ACCENT)
		_spawn_popup(Vector2(cx, _sample_ground_y(cx) - 28.0), _t("TB_POPUP_WALL_SAFE", "SCHUTZPULS"), COL_ACCENT)
	else:
		_spawn_ground_zone(cx, radius * 0.72, "ember", 0, proj_col)


func _spawn_explosion_particles(pos: Vector2, col: Color, amount: int = 18) -> void:
	for i in amount:
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(50.0, 240.0)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.35, 0.8),
			"max_life": 0.8,
			"color": col,
			"radius": randf_range(3.0, 7.0)
		})


func _fire_player_shot() -> void:
	if not _can_player_act():
		return
	var shooter_is_p2 := _is_p2_active()
	ammo_list_open = false
	_aim_touch_index = -1
	_clear_player_drive_inputs()
	_refresh_ui_visibility()
	_shot_hit_any = false
	_shot_direct_hit = false

	var ammo_id := selected_ammo_id
	var dmg_mult := 1.0
	var power_mult := 1.0
	var angle_bias := 0.0
	var blast_rad := 42.0
	var sub_count := 1
	var tier_stars := 0
	var effect_name := "none"
	var role_name := "normal"
	var proj_col := COL_ACCENT

	if ammo_id >= 0 and ammo_id < ammo_catalog.size():
		var left: int = int(ammo_inventory.get(ammo_id, 0))
		if left <= 0:
			ammo_id = -1
			selected_ammo_id = -1
		else:
			var item := ammo_catalog[ammo_id]
			tier_stars = int(item["stars"])
			dmg_mult = float(item["dmg_mult"])
			power_mult = float(item["power_mult"])
			angle_bias = float(item["angle_bias_deg"])
			blast_rad = float(item["radius"])
			sub_count = int(item["sub_count"])
			effect_name = String(item.get("effect", "none"))
			role_name = String(item.get("role", "normal"))
			proj_col = item["color"]
			left -= 1
			if left <= 0:
				ammo_inventory.erase(ammo_id)
				selected_ammo_id = -1
			else:
				ammo_inventory[ammo_id] = left
			_play_sfx("special")

	if ammo_id == -1:
		_play_sfx("shoot")

	var base_deg := p2_aim_angle_deg if shooter_is_p2 else aim_angle_deg
	var base_pow_raw := p2_shot_power if shooter_is_p2 else shot_power
	var origin_pos := p2_pos if shooter_is_p2 else player_pos

	if shooter_is_p2:
		p2_susp_bounce = -5.0
	else:
		player_susp_bounce = -5.0

	var eff_deg := clampf(base_deg + angle_bias, 10.0, 80.0)
	var eff_power := clampf(base_pow_raw * power_mult, MIN_SHOT_POWER, MAX_SHOT_POWER)
	var rad := deg_to_rad(eff_deg)
	var dir := Vector2(-cos(rad), -sin(rad)).normalized() if shooter_is_p2 else Vector2(cos(rad), -sin(rad)).normalized()
	var start_pos := origin_pos + Vector2(0.0, -21.0) + dir * 28.0

	for s in sub_count:
		var spread := 0.0
		if sub_count > 1:
			spread = deg_to_rad(lerpf(-5.5, 5.5, float(s) / float(maxi(1, sub_count - 1))))
		var p_dir := dir.rotated(spread)
		var sub_offset := float(s) - (float(sub_count - 1) * 0.5)
		var p_pow := eff_power * (1.0 + sub_offset * 0.04)
		projectiles.append({
			"pos": start_pos,
			"vel": p_dir * p_pow,
			"from_player": not shooter_is_p2,
			"from_p2": shooter_is_p2,
			"dmg_mult": dmg_mult,
			"radius": blast_rad,
			"stars": tier_stars,
			"effect": effect_name,
			"role": role_name,
			"color": proj_col
		})

	_set_status("TB_ROCKET_IN_FLIGHT", "Rakete im Flug...")
	queue_redraw()


func _normalize_difficulty(raw_diff: String) -> String:
	var d := raw_diff.strip_edges().to_lower()
	if d in ["leicht", "easy", "low"]:
		return "leicht"
	if d in ["schwer", "hard", "high"]:
		return "schwer"
	return "normal"


func _get_wave_escalation() -> float:
	var w := maxf(0.0, float(wave_number - 1))
	return clampf(1.0 - exp(-w / 45.0), 0.0, 1.0)


func _get_difficulty_tuning(is_boss: bool) -> Dictionary:
	var mode := _normalize_difficulty(DIFFICULTY_PRESET)
	var wave_esc := _get_wave_escalation()
	var boss_boost := 0.22 if is_boss else 0.0

	var base_aim_offset := 65.0
	var base_deg_spread := 5.2
	var base_pow_spread := 42.0
	var base_switch_chance := 0.48
	var base_star_bias := 0.20
	var base_dmg_scale := 1.0

	match mode:
		"leicht":
			base_aim_offset = 105.0
			base_deg_spread = 7.8
			base_pow_spread = 62.0
			base_switch_chance = 0.25
			base_star_bias = 0.05
			base_dmg_scale = 0.85
		"schwer":
			base_aim_offset = 38.0
			base_deg_spread = 3.0
			base_pow_spread = 24.0
			base_switch_chance = 0.72
			base_star_bias = 0.42
			base_dmg_scale = 1.15
		_:
			base_aim_offset = 65.0
			base_deg_spread = 5.2
			base_pow_spread = 42.0
			base_switch_chance = 0.48
			base_star_bias = 0.20
			base_dmg_scale = 1.0

	var skill_factor := clampf(wave_esc * (0.45 if mode == "leicht" else 0.68) + boss_boost, 0.0, 0.86)

	return {
		"mode": mode,
		"wave_esc": wave_esc,
		"aim_offset_px": maxf(14.0, base_aim_offset * (1.0 - skill_factor * 0.72)),
		"deg_spread": maxf(1.1, base_deg_spread * (1.0 - skill_factor * 0.70)),
		"pow_spread": maxf(9.0, base_pow_spread * (1.0 - skill_factor * 0.70)),
		"switch_chance": clampf(base_switch_chance + wave_esc * 0.30 + boss_boost, 0.15, 0.95),
		"star_bias": clampf(base_star_bias + wave_esc * 0.45 + boss_boost, 0.0, 0.90),
		"dmg_scale": base_dmg_scale * (1.0 + wave_esc * 0.25)
	}


func _choose_bot_ammo_profile(bot: Dictionary, abs_dx: float) -> Dictionary:
	var is_boss: bool = bool(bot.get("is_boss", false))
	var bot_role: String = String(bot.get("role", "assault"))
	var tune := _get_difficulty_tuning(is_boss)
	var switch_chance: float = float(tune["switch_chance"])
	var star_bias: float = float(tune["star_bias"])
	var dmg_scale: float = float(tune["dmg_scale"])

	var long_threshold := screen.x * 0.45
	var short_threshold := screen.x * 0.24
	var chosen_role := "normal"

	if bot_role == "mortar":
		chosen_role = "heavy_short"
	elif bot_role == "flanker":
		chosen_role = "normal"
	elif randf() < switch_chance:
		if abs_dx > long_threshold:
			chosen_role = "long_range" if randf() < 0.75 else "normal"
		elif abs_dx < short_threshold:
			chosen_role = "heavy_short" if randf() < 0.72 else "normal"
		else:
			var roll := randf()
			if roll < 0.34:
				chosen_role = "heavy_short"
			elif roll < 0.68:
				chosen_role = "long_range"
			else:
				chosen_role = "normal"

	var tier_stars := 1
	var s_roll := randf() + star_bias * 0.55
	if s_roll > 1.05:
		tier_stars = 3
	elif s_roll > 0.62:
		tier_stars = 2

	var power_mult := 1.0
	var angle_bias := 0.0
	var dmg_mult := 1.0
	var blast_rad := 42.0
	var col := COL_BOSS if is_boss else COL_ENEMY

	match chosen_role:
		"heavy_short":
			power_mult = 0.78
			angle_bias = 14.0 if bot_role == "mortar" else 10.0
			dmg_mult = (1.15 + float(tier_stars - 1) * 0.14) * dmg_scale
			blast_rad = 48.0 + float(tier_stars - 1) * 7.0
			col = COL_BOSS if is_boss else Color(1.0, 0.44, 0.56, 1.0)
		"long_range":
			power_mult = 1.25
			angle_bias = -3.0
			dmg_mult = (0.90 + float(tier_stars - 1) * 0.10) * dmg_scale
			blast_rad = 42.0 + float(tier_stars - 1) * 5.0
			col = COL_BOSS if is_boss else Color(0.28, 0.86, 1.0, 1.0)
		_:
			power_mult = 1.02
			angle_bias = 0.0
			dmg_mult = (0.98 + float(tier_stars - 1) * 0.12) * dmg_scale
			blast_rad = 44.0 + float(tier_stars - 1) * 6.0
			col = COL_BOSS if is_boss else COL_ENEMY

	if is_boss:
		dmg_mult *= 1.15
		blast_rad = maxf(blast_rad, 54.0)

	return {
		"role": chosen_role,
		"stars": tier_stars,
		"power_mult": power_mult,
		"angle_bias": angle_bias,
		"dmg_mult": dmg_mult,
		"radius": blast_rad,
		"color": col
	}


func _fire_single_bot_shot(bot_idx: int) -> void:
	if local_two_player:
		return
	if bot_idx < 0 or bot_idx >= enemies.size():
		return
	var bot: Dictionary = enemies[bot_idx]
	var bpos: Vector2 = bot["pos"]
	var is_boss: bool = bool(bot["is_boss"])
	var tune := _get_difficulty_tuning(is_boss)

	var muzzle_y := bpos.y - (24.0 if is_boss else 21.0)
	var aim_offset_px: float = float(tune["aim_offset_px"])
	if weather_mode == "fog":
		aim_offset_px *= 1.35
	var target_x := clampf(player_pos.x + randf_range(-aim_offset_px, aim_offset_px), 40.0, screen.x - 40.0)
	var target_y := _sample_ground_y(target_x) - 8.0
	var abs_dx := maxf(40.0, absf(target_x - bpos.x))

	var ammo_cfg := _choose_bot_ammo_profile(bot, abs_dx)
	var power_mult := float(ammo_cfg["power_mult"])
	var angle_bias := float(ammo_cfg["angle_bias"])

	var base_deg := clampf(40.0 + (abs_dx / maxf(screen.x, 1.0)) * 16.0 + angle_bias, 22.0, 68.0)
	var deg := base_deg
	var rad := deg_to_rad(deg)
	var cos_a := maxf(0.28, cos(rad))
	var dir_e := Vector2(-cos_a, -sin(rad)).normalized()
	var start_pos := Vector2(bpos.x, muzzle_y) + dir_e * 28.0

	var dx_goal := absf(target_x - start_pos.x)
	var dy_goal := target_y - start_pos.y
	var flight_t := clampf((dx_goal / 340.0) / maxf(0.55, power_mult), 0.35, 2.50)

	for _iter in 4:
		var vx_req := (target_x - start_pos.x - 0.5 * wind * flight_t * flight_t) / maxf(0.12, flight_t)
		var vy_req := (dy_goal - 0.5 * GRAVITY * flight_t * flight_t) / maxf(0.12, flight_t)
		var spd_est := sqrt(vx_req * vx_req + vy_req * vy_req)
		if spd_est > 10.0:
			var ang_est := clampf(rad_to_deg(atan2(-vy_req, absf(vx_req))) + angle_bias * 0.35, 18.0, 70.0)
			deg = lerpf(deg, ang_est, 0.65)
			rad = deg_to_rad(deg)
			cos_a = maxf(0.28, cos(rad))
			dir_e = Vector2(-cos_a, -sin(rad)).normalized()
			start_pos = Vector2(bpos.x, muzzle_y) + dir_e * 28.0
			dx_goal = absf(target_x - start_pos.x)
			dy_goal = target_y - start_pos.y
			flight_t = clampf(dx_goal / maxf(140.0, spd_est * cos_a), 0.30, 2.50)

	var vx_final := (target_x - start_pos.x - 0.5 * wind * flight_t * flight_t) / maxf(0.12, flight_t)
	var vy_final := (dy_goal - 0.5 * GRAVITY * flight_t * flight_t) / maxf(0.12, flight_t)
	var pow_v := clampf(sqrt(vx_final * vx_final + vy_final * vy_final), MIN_SHOT_POWER, MAX_SHOT_POWER * 0.94)

	var deg_spread: float = float(tune["deg_spread"])
	var pow_spread: float = float(tune["pow_spread"])
	deg = clampf(deg + randf_range(-deg_spread, deg_spread), 16.0, 74.0)
	pow_v = clampf(pow_v + randf_range(-pow_spread, pow_spread), MIN_SHOT_POWER, MAX_SHOT_POWER * 0.94)

	rad = deg_to_rad(deg)
	dir_e = Vector2(-cos(rad), -sin(rad)).normalized()
	start_pos = Vector2(bpos.x, muzzle_y) + dir_e * 28.0

	bot["aim_deg"] = deg
	bot["bounce"] = -5.5 if is_boss else -4.0
	_play_sfx("shoot")

	projectiles.append({
		"pos": start_pos,
		"vel": dir_e * pow_v,
		"from_player": false,
		"from_p2": false,
		"dmg_mult": float(ammo_cfg["dmg_mult"]),
		"radius": float(ammo_cfg["radius"]),
		"stars": int(ammo_cfg["stars"]),
		"effect": "none",
		"role": "normal",
		"color": ammo_cfg["color"]
	})

	if is_boss:
		_set_status("TB_BOSS_FIRING", "Boss-Bot (%s) zielt & feuert!", [String(ammo_cfg["role"]).to_upper()])
	else:
		var r_tag := _bot_role_tag(String(bot.get("role", "assault")))
		_set_status("TB_BOT_FIRING_ROLE", "%s %d feuert...", [r_tag, bot_idx + 1])


func _process_medic_bots_healing() -> void:
	if local_two_player:
		return
	for m_bot in enemies:
		if String(m_bot.get("role", "")) != "medic" or int(m_bot.get("skip_turns", 0)) > 0:
			continue
		var m_pos: Vector2 = m_bot["pos"]
		for t_bot in enemies:
			var cur_hp := int(t_bot["hp"])
			var max_hp := int(t_bot["max_hp"])
			if cur_hp > 0 and cur_hp < max_hp:
				var heal_amt := maxi(8, int(round(float(max_hp) * 0.14)))
				t_bot["hp"] = mini(max_hp, cur_hp + heal_amt)
				var t_pos: Vector2 = t_bot["pos"]
				_spawn_popup(t_pos + Vector2(0.0, -34.0), "+%d" % heal_amt, COL_HEAL)
				_spawn_explosion_particles(t_pos + Vector2(0.0, -12.0), COL_HEAL, 8)
				if m_pos.distance_to(t_pos) > 10.0:
					_spawn_popup(m_pos + Vector2(0.0, -46.0), _t("TB_POPUP_MEDIC", "REPARATUR"), COL_HEAL)


func _process_dot_zones_for_turn(for_bots: bool) -> void:
	for dz_idx in range(dot_zones.size() - 1, -1, -1):
		var dz: Dictionary = dot_zones[dz_idx]
		if bool(dz.get("fading", false)):
			continue
		var dx: float = float(dz.get("x", 0.0))
		var dy: float = float(dz.get("y", 0.0))
		var drad: float = float(dz.get("radius", 38.0))
		var d_dmg: int = int(dz.get("dmg", 0))
		var d_kind: String = String(dz.get("kind", "burn"))
		var d_col: Color = dz.get("color", COL_ACID if d_kind == "acid" else (COL_FROST if d_kind == "freeze" else COL_BURN))

		if d_dmg > 0:
			if not local_two_player and for_bots:
				for i in range(enemies.size() - 1, -1, -1):
					var b: Dictionary = enemies[i]
					var bpos: Vector2 = b["pos"]
					if Vector2(dx, dy).distance_to(bpos + Vector2(0.0, -8.0)) <= drad + 16.0:
						var new_hp := maxi(0, int(b["hp"]) - d_dmg)
						b["hp"] = new_hp
						score += d_dmg * 8
						_spawn_popup(bpos + Vector2(0.0, -34.0), "-%d" % d_dmg, d_col)
						_spawn_explosion_particles(bpos + Vector2(0.0, -10.0), d_col, 9)
						if new_hp <= 0:
							var is_boss := bool(b["is_boss"])
							score += 400 if is_boss else 150
							_spawn_tank_wreck_parts(bpos, COL_BOSS if is_boss else COL_ENEMY, is_boss, true)
							enemies.remove_at(i)
							if i < active_enemy_idx:
								active_enemy_idx = maxi(0, active_enemy_idx - 1)
			else:
				if not player_destroyed and revive_shield_timer <= 0.0:
					if Vector2(dx, dy).distance_to(player_pos + Vector2(0.0, -8.0)) <= drad + 16.0:
						player_hp = maxi(0, player_hp - d_dmg)
						_spawn_popup(player_pos + Vector2(0.0, -34.0), "-%d" % d_dmg, d_col)
						_spawn_explosion_particles(player_pos + Vector2(0.0, -10.0), d_col, 9)
						if player_hp <= 0:
							player_destroyed = true
							_clear_player_drive_inputs()
							_spawn_tank_wreck_parts(player_pos, COL_PLAYER, false, false)

				if local_two_player and not p2_destroyed:
					if Vector2(dx, dy).distance_to(p2_pos + Vector2(0.0, -8.0)) <= drad + 16.0:
						p2_hp = maxi(0, p2_hp - d_dmg)
						_spawn_popup(p2_pos + Vector2(0.0, -34.0), "-%d" % d_dmg, d_col)
						_spawn_explosion_particles(p2_pos + Vector2(0.0, -10.0), d_col, 9)
						if p2_hp <= 0:
							p2_destroyed = true
							_clear_player_drive_inputs()
							_spawn_tank_wreck_parts(p2_pos, COL_ENEMY, false, true)

		var rem: int = int(dz.get("turns", 1)) - 1
		if rem <= 0:
			dz["turns"] = 0
			dz["fading"] = true
		else:
			dz["turns"] = rem


func _detonate_projectile(proj: Dictionary, hit_ground: bool = false) -> void:
	var pos: Vector2 = proj["pos"]
	var rad: float = float(proj["radius"])
	var dmg_mult: float = float(proj["dmg_mult"])
	var tier_stars: int = int(proj.get("stars", 1))
	var from_p: bool = bool(proj["from_player"])
	var from_p2: bool = bool(proj.get("from_p2", false))
	var effect_name: String = String(proj.get("effect", "none"))
	var role_name: String = String(proj.get("role", "normal"))
	var col: Color = proj["color"]

	if hit_ground:
		_play_sfx("impact")
	_play_sfx("explode")
	_apply_ground_visual_effect(pos.x, rad, effect_name, role_name, col, tier_stars)
	_spawn_explosion_particles(pos, col, 20)
	_spawn_explosion_particles(pos, COL_ACCENT, 8)

	if not local_two_player:
		for i in range(enemies.size() - 1, -1, -1):
			var b: Dictionary = enemies[i]
			var bpos: Vector2 = b["pos"]
			var is_boss := bool(b["is_boss"])
			var bot_center := bpos + Vector2(0.0, -12.0)
			var hit_r := rad + (22.0 if is_boss else 12.0)
			if pos.distance_to(bot_center) <= hit_r:
				var eff_mult := dmg_mult
				if effect_name == "shield_breaker" and is_boss:
					eff_mult *= 1.25
				var dmg := maxi(4, int(round(float(player_damage if from_p else int(b["damage"])) * eff_mult)))
				var new_hp := maxi(0, int(b["hp"]) - dmg)
				b["hp"] = new_hp
				b["bounce"] = 5.5
				if from_p:
					_shot_hit_any = true
					if pos.distance_to(bot_center) <= (28.0 if is_boss else 20.0):
						_shot_direct_hit = true
					score += dmg * 10
				_spawn_popup(bpos + Vector2(0.0, -36.0), "-%d" % dmg, col if effect_name != "none" else COL_ENEMY)

				if new_hp > 0:
					if effect_name == "freeze":
						_apply_frost_to_bot(b)
					elif effect_name == "knockback":
						var push_dir := 1.0 if bpos.x >= pos.x else -1.0
						var push_dist := 34.0 if not is_boss else 18.0
						bpos.x = clampf(bpos.x + push_dir * push_dist, screen.x * 0.50, screen.x - 54.0)
						bpos.y = _sample_ground_y(bpos.x)
						b["pos"] = bpos
						b["fuel"] = maxf(0.0, float(b["fuel"]) - 28.0)
						_spawn_popup(bpos + Vector2(0.0, -52.0), _t("TB_POPUP_PUSH", "RÜCKSTOSS"), col)
					elif effect_name == "shield_breaker":
						_spawn_popup(bpos + Vector2(0.0, -52.0), _t("TB_POPUP_BREACH", "DURCHBRUCH"), col)

				if new_hp <= 0:
					score += 400 if is_boss else 150
					_spawn_explosion_particles(bpos + Vector2(0.0, -14.0), COL_BOSS if is_boss else COL_ENEMY, 28)
					_spawn_tank_wreck_parts(bpos, COL_BOSS if is_boss else COL_ENEMY, is_boss, true)
					enemies.remove_at(i)
					if i < active_enemy_idx:
						active_enemy_idx = maxi(0, active_enemy_idx - 1)

	if not player_destroyed and pos.distance_to(player_pos + Vector2(0.0, -10.0)) <= rad + 12.0:
		var attacker_is_enemy_side := (not from_p) or (local_two_player and from_p2)
		if attacker_is_enemy_side and revive_shield_timer > 0.0:
			if effect_name == "shield_breaker":
				revive_shield_timer = maxf(0.0, revive_shield_timer - 2.0)
				_spawn_popup(player_pos + Vector2(0.0, -36.0), _t("TB_POPUP_SHIELD_CRACK", "SCHILD GESCHWÄCHT"), col)
			else:
				_spawn_popup(player_pos + Vector2(0.0, -36.0), _t("TB_POPUP_BLOCKED", "GEBLOCKT"), COL_BORDER)
		else:
			var bot_dmg := base_enemy_damage
			if not local_two_player and active_enemy_idx >= 0 and active_enemy_idx < enemies.size():
				bot_dmg = int(enemies[active_enemy_idx]["damage"])
			var base_hit_dmg: float = float(p2_damage if from_p2 else bot_dmg) if attacker_is_enemy_side else maxf(6.0, float(player_damage) * 0.45)
			var hit_mult: float = dmg_mult if attacker_is_enemy_side else 0.65
			var dmg_p := maxi(4, int(round(base_hit_dmg * hit_mult)))
			player_hp = maxi(0, player_hp - dmg_p)
			player_susp_bounce = 5.5
			if from_p2:
				_shot_hit_any = true
				if pos.distance_to(player_pos + Vector2(0.0, -10.0)) <= 20.0:
					_shot_direct_hit = true
			_spawn_popup(player_pos + Vector2(0.0, -36.0), "-%d" % dmg_p, COL_ENEMY if attacker_is_enemy_side else COL_ACCENT)
			if player_hp > 0 and effect_name == "freeze":
				_apply_frost_to_player()
			if player_hp <= 0:
				player_destroyed = true
				_clear_player_drive_inputs()
				_spawn_explosion_particles(player_pos + Vector2(0.0, -14.0), COL_PLAYER, 32)
				_spawn_tank_wreck_parts(player_pos, COL_PLAYER, false, false)

	if local_two_player and not p2_destroyed and pos.distance_to(p2_pos + Vector2(0.0, -10.0)) <= rad + 12.0:
		var attacker_is_p1 := from_p and not from_p2
		var base_hit_2: float = float(player_damage) if attacker_is_p1 else maxf(6.0, float(p2_damage) * 0.45)
		var hit_mult_2: float = dmg_mult if attacker_is_p1 else 0.65
		var dmg_2 := maxi(4, int(round(base_hit_2 * hit_mult_2)))
		p2_hp = maxi(0, p2_hp - dmg_2)
		p2_susp_bounce = 5.5
		if attacker_is_p1:
			_shot_hit_any = true
			if pos.distance_to(p2_pos + Vector2(0.0, -10.0)) <= 20.0:
				_shot_direct_hit = true
			score += dmg_2 * 10
		_spawn_popup(p2_pos + Vector2(0.0, -36.0), "-%d" % dmg_2, COL_PLAYER if attacker_is_p1 else COL_ACCENT)
		if p2_hp > 0 and effect_name == "freeze":
			_apply_frost_to_p2()
		elif p2_hp > 0 and effect_name == "knockback":
			var push_d2 := 1.0 if p2_pos.x >= pos.x else -1.0
			p2_pos.x = clampf(p2_pos.x + push_d2 * 30.0, screen.x * 0.08, screen.x - 54.0)
			p2_pos.y = _sample_ground_y(p2_pos.x)
			p2_fuel = maxf(0.0, p2_fuel - 25.0)
		if p2_hp <= 0:
			p2_destroyed = true
			_clear_player_drive_inputs()
			_spawn_explosion_particles(p2_pos + Vector2(0.0, -14.0), COL_ENEMY, 32)
			_spawn_tank_wreck_parts(p2_pos, COL_ENEMY, false, true)

	if projectiles.is_empty():
		if from_p or from_p2:
			if _shot_hit_any:
				combo_streak += 1
				var bonus := combo_streak * (75 if _shot_direct_hit else 35)
				score += bonus
				if _shot_direct_hit:
					_spawn_popup(pos + Vector2(0.0, -48.0), _t("TB_POPUP_DIRECT", "DIREKT +%d") % bonus, COL_ACCENT)
				if combo_streak >= 2:
					var fuel_bonus := minf(35.0, float(combo_streak) * 10.0)
					if from_p2:
						p2_fuel = minf(p2_max_fuel * 1.35, p2_fuel + fuel_bonus)
						_spawn_popup(p2_pos + Vector2(0.0, -48.0), _t("TB_POPUP_COMBO", "%dx KOMBO +%.0f SPRIT") % [combo_streak, fuel_bonus], COL_HEAL)
					else:
						player_fuel = minf(player_max_fuel * 1.35, player_fuel + fuel_bonus)
						_spawn_popup(player_pos + Vector2(0.0, -48.0), _t("TB_POPUP_COMBO", "%dx KOMBO +%.0f SPRIT") % [combo_streak, fuel_bonus], COL_HEAL)
			else:
				combo_streak = 0
		_finish_turn_step(from_p and not from_p2)


func _advance_to_next_active_bot_or_player_turn() -> void:
	if local_two_player:
		enemies.clear()
		active_enemy_idx = 0
		player_turn = true
		p2_turn = false
		_update_ammo_status()
		return

	while active_enemy_idx < enemies.size():
		var bot: Dictionary = enemies[active_enemy_idx]
		var skip_rem := int(bot.get("skip_turns", 0))
		if skip_rem > 0:
			bot["skip_turns"] = skip_rem - 1
			bot["fuel"] = 0.0
			var bpos: Vector2 = bot["pos"]
			_spawn_popup(bpos + Vector2(0.0, -42.0), _t("TB_POPUP_SKIPPED", "ZUG ÜBERSPRUNGEN"), COL_FROST)
			active_enemy_idx += 1
		else:
			_prepare_bot_turn(active_enemy_idx)
			return

	_process_medic_bots_healing()
	_process_dot_zones_for_turn(false)
	if player_destroyed or player_hp <= 0:
		player_destroyed = true
		round_over = true
		_set_status("TB_DESTROYED_RESTART", "ZERSTÖRT bei Welle %d! Tippen für Neustart", [wave_number])
		_submit_score_if_possible()
		_refresh_ui_visibility()
		return

	player_turn = true
	if player_frost_slow_turns > 0:
		player_frost_slow_turns -= 1
	if player_skip_turns > 0:
		player_skip_turns -= 1
		player_fuel = 0.0
		_spawn_popup(player_pos + Vector2(0.0, -38.0), _t("TB_POPUP_SKIPPED", "ZUG ÜBERSPRUNGEN"), COL_FROST)
	else:
		player_fuel = player_max_fuel
	var wind_step := 58.0 if weather_mode == "storm" else 38.0
	var wind_cap := 160.0 if weather_mode == "storm" else 125.0
	wind = clampf(wind + randf_range(-wind_step, wind_step), -wind_cap, wind_cap)
	_update_ammo_status()


func _finish_turn_step(last_was_player: bool) -> void:
	if local_two_player:
		enemies.clear()
		active_enemy_idx = 0
		_process_dot_zones_for_turn(false)
		if player_destroyed or player_hp <= 0:
			player_destroyed = true
			ammo_list_open = false
			round_over = true
			_set_status("TB_2P_P2_WINS", "Spieler 2 gewinnt! Tippen für Neustart")
			_submit_score_if_possible()
			_refresh_ui_visibility()
			return
		if p2_destroyed or p2_hp <= 0:
			p2_destroyed = true
			ammo_list_open = false
			round_over = true
			_set_status("TB_2P_P1_WINS", "Spieler 1 gewinnt! Tippen für Neustart")
			_submit_score_if_possible()
			_refresh_ui_visibility()
			return

		p2_turn = not p2_turn
		player_turn = true
		ammo_list_open = false
		_clear_player_drive_inputs()

		if p2_turn:
			if p2_frost_slow_turns > 0:
				p2_frost_slow_turns -= 1
			if p2_skip_turns > 0:
				p2_skip_turns -= 1
				p2_fuel = 0.0
				_spawn_popup(p2_pos + Vector2(0.0, -38.0), _t("TB_POPUP_SKIPPED", "ZUG ÜBERSPRUNGEN"), COL_FROST)
				p2_turn = false
				player_fuel = player_max_fuel
			else:
				p2_fuel = p2_max_fuel
		else:
			if player_frost_slow_turns > 0:
				player_frost_slow_turns -= 1
			if player_skip_turns > 0:
				player_skip_turns -= 1
				player_fuel = 0.0
				_spawn_popup(player_pos + Vector2(0.0, -38.0), _t("TB_POPUP_SKIPPED", "ZUG ÜBERSPRUNGEN"), COL_FROST)
				p2_turn = true
				p2_fuel = p2_max_fuel
			else:
				player_fuel = player_max_fuel

		var wind_step := 58.0 if weather_mode == "storm" else 38.0
		var wind_cap := 160.0 if weather_mode == "storm" else 125.0
		wind = clampf(wind + randf_range(-wind_step, wind_step), -wind_cap, wind_cap)
		_update_ammo_status()
		_refresh_ui_visibility()
		return

	if player_destroyed or player_hp <= 0:
		player_destroyed = true
		ammo_list_open = false
		round_over = true
		_set_status("TB_DESTROYED_RESTART", "ZERSTÖRT bei Welle %d! Tippen für Neustart", [wave_number])
		_submit_score_if_possible()
		_refresh_ui_visibility()
		return

	if enemies.is_empty():
		ammo_list_open = false
		_grant_random_ammo(1)
		_trigger_wave_victory_celebration(wave_number + 1)
		_refresh_ui_visibility()
		return

	if last_was_player:
		_process_dot_zones_for_turn(true)
		if enemies.is_empty():
			ammo_list_open = false
			_grant_random_ammo(1)
			_trigger_wave_victory_celebration(wave_number + 1)
			_refresh_ui_visibility()
			return
		player_turn = false
		ammo_list_open = false
		active_enemy_idx = 0
		_advance_to_next_active_bot_or_player_turn()
	else:
		active_enemy_idx += 1
		_advance_to_next_active_bot_or_player_turn()

	_refresh_ui_visibility()


func _prepare_bot_turn(idx: int) -> void:
	if local_two_player:
		return
	if idx < 0 or idx >= enemies.size():
		return
	var bot: Dictionary = enemies[idx]
	var is_boss := bool(bot["is_boss"])
	var bot_role := String(bot.get("role", "assault"))
	var bpos: Vector2 = bot["pos"]
	if int(bot.get("frost_slow_turns", 0)) > 0:
		bot["frost_slow_turns"] = int(bot.get("frost_slow_turns", 0)) - 1

	var turn_fuel := _roll_bot_turn_fuel(is_boss, bot_role)
	bot["max_fuel"] = turn_fuel
	bot["fuel"] = turn_fuel
	var max_step := minf(turn_fuel, 85.0 if bot_role == "flanker" else 65.0)
	var candidate_x := clampf(bpos.x + randf_range(-max_step, max_step), screen.x * 0.52, screen.x - 56.0)
	if absf(candidate_x - bpos.x) < 10.0:
		candidate_x = clampf(bpos.x + (32.0 if bpos.x < screen.x * 0.72 else -32.0), screen.x * 0.52, screen.x - 56.0)
	bot["target_x"] = candidate_x

	bot["move_timer"] = 0.25
	_ai_act_timer = 0.25
	_ai_has_fired = false
	if is_boss:
		_set_status("TB_BOSS_TURN", "Boss-Bot am Zug...")
	else:
		_set_status("TB_BOT_TURN_ROLE", "%s %d am Zug...", [_bot_role_tag(bot_role), idx + 1])


func _check_pickups() -> void:
	var active_pos := p2_pos if _is_p2_active() else player_pos
	var active_dead := p2_destroyed if _is_p2_active() else player_destroyed
	if active_dead:
		return
	var tank_center := active_pos + Vector2(0.0, -12.0)

	for i in range(supply_drops.size() - 1, -1, -1):
		var d: Dictionary = supply_drops[i]
		var dpos: Vector2 = d["pos"]
		if tank_center.distance_to(dpos) <= 38.0:
			var aid: int = int(d["ammo_id"])
			var item := ammo_catalog[aid]
			var amt: int = int(item["pickup_count"])
			ammo_inventory[aid] = int(ammo_inventory.get(aid, 0)) + amt
			selected_ammo_id = aid
			score += int(item["stars"]) * 25
			var heal_amt := int(d.get("heal_amount", 0))
			var fuel_b := float(d.get("fuel_boost", 0.0))
			var shield_g := float(d.get("shield_grant", 0.0))

			if heal_amt > 0:
				_heal_player(heal_amt, _t("TB_REPAIR_CRATE", "Reparatur-Kiste"))
			elif fuel_b > 0.0:
				if _is_p2_active():
					p2_fuel = minf(p2_max_fuel * 1.4, p2_fuel + fuel_b)
				else:
					player_fuel = minf(player_max_fuel * 1.4, player_fuel + fuel_b)
				_play_sfx("pickup")
				_spawn_popup(active_pos + Vector2(0.0, -34.0), _t("TB_POPUP_FUEL", "+SPRIT"), COL_BORDER)
				_set_status("TB_FUEL_GAINED", "Sprit-Kiste! (+%.0f Sprit)", [fuel_b])
			elif shield_g > 0.0:
				revive_shield_timer = maxf(revive_shield_timer, shield_g)
				_play_sfx("pickup")
				_spawn_popup(active_pos + Vector2(0.0, -34.0), _t("TB_POPUP_SHIELD", "+SCHILD"), COL_BORDER)
				_set_status("TB_SHIELD_GAINED", "Schild-Kiste! (%.1fs Schild)", [shield_g])
			else:
				_play_sfx("pickup")
				_spawn_popup(active_pos + Vector2(0.0, -34.0), "+%d %s" % [amt, _effect_label_for(String(item.get("effect", "none")))], item["color"])
				_spawn_explosion_particles(dpos, item["color"], 12)
				var role_txt := _role_label_for(String(item["role"]))
				_set_status("TB_PICKUP_CRATE", "Eingesammelt: %s (%d★, +%d) · %s", [item["name"], int(item["stars"]), amt, role_txt])
			supply_drops.remove_at(i)

	for cry in buried_crystals:
		if not cry["collected"] and cry["exposed"]:
			var cpos: Vector2 = cry["pos"]
			if tank_center.distance_to(cpos) <= 38.0:
				cry["collected"] = true
				var aid_c: int = int(cry["ammo_id"])
				var item_c := ammo_catalog[aid_c]
				var amt_c: int = int(item_c["pickup_count"])
				ammo_inventory[aid_c] = int(ammo_inventory.get(aid_c, 0)) + amt_c
				selected_ammo_id = aid_c
				score += int(item_c["stars"]) * 35
				var heal_c := int(cry.get("heal_amount", 0))
				if heal_c > 0:
					_heal_player(heal_c, _t("TB_HEAL_CRYSTAL", "Heil-Kristall"))
				else:
					_play_sfx("pickup")
					_spawn_popup(active_pos + Vector2(0.0, -34.0), "+%d" % amt_c, item_c["color"])
					_spawn_explosion_particles(cpos, item_c["color"], 14)
					var role_txt_c := _role_label_for(String(item_c["role"]))
					_set_status("TB_PICKUP_CRYSTAL", "Kristall gesammelt: %s (%d★, +%d) · %s", [item_c["name"], int(item_c["stars"]), amt_c, role_txt_c])


func _submit_score_if_possible() -> void:
	if score <= 0:
		return
	var go := _get_overlay()
	if go != null and go.has_method("record_score"):
		go.call("record_score", score, -1, GAME_KEY)


func _matches_ammo_filter(id: int) -> bool:
	if id == -1:
		return ammo_filter in ["all", "1"]
	var item := ammo_catalog[id]
	match ammo_filter:
		"1":
			return int(item["stars"]) == 1
		"2":
			return int(item["stars"]) == 2
		"3":
			return int(item["stars"]) == 3
		"freeze":
			return String(item.get("effect", "none")) == "freeze"
		"burn":
			return String(item.get("effect", "none")) == "burn"
		"acid":
			return String(item.get("effect", "none")) == "acid"
		"knockback":
			return String(item.get("effect", "none")) == "knockback"
		_:
			return true


func _get_filtered_ammo_ids() -> Array[int]:
	var out: Array[int] = []
	if _matches_ammo_filter(-1):
		out.append(-1)
	var owned_ids: Array[int] = []
	for id_raw in ammo_inventory.keys():
		var id := int(id_raw)
		if int(ammo_inventory[id]) > 0 and _matches_ammo_filter(id):
			owned_ids.append(id)
	owned_ids.sort()
	for oid in owned_ids:
		out.append(oid)
	return out


func _get_ammo_page_count() -> int:
	var ids := _get_filtered_ammo_ids()
	var per_page := 4
	return maxi(1, int(ceil(float(ids.size()) / float(per_page))))


func _handle_hud_press(pos: Vector2) -> bool:
	_aim_touch_index = -1

	if round_over:
		_restart_after_game_over()
		get_viewport().set_input_as_handled()
		return true

	if _fire_button_rect.has_point(pos) and _can_player_act():
		_fire_player_shot()
		get_viewport().set_input_as_handled()
		return true

	return false


func _handle_ammo_modal_press(pos: Vector2) -> void:
	if not _can_player_act():
		_close_ammo_list()
		return
	if _ammo_close_rect.grow(6.0).has_point(pos):
		_play_sfx("click")
		_close_ammo_list()
		return
	for f_entry in _ammo_filter_rects:
		var fr: Rect2 = f_entry["rect"]
		if fr.grow(4.0).has_point(pos):
			ammo_filter = String(f_entry["key"])
			ammo_page = 0
			_play_sfx("click")
			if _ammo_modal_control != null:
				_ammo_modal_control.queue_redraw()
			return
	if _ammo_prev_rect.grow(8.0).has_point(pos):
		var pc := _get_ammo_page_count()
		if pc > 1:
			ammo_page = (ammo_page - 1 + pc) % pc
			_play_sfx("click")
			if _ammo_modal_control != null:
				_ammo_modal_control.queue_redraw()
		return
	if _ammo_next_rect.grow(8.0).has_point(pos):
		var pc := _get_ammo_page_count()
		if pc > 1:
			ammo_page = (ammo_page + 1) % pc
			_play_sfx("click")
			if _ammo_modal_control != null:
				_ammo_modal_control.queue_redraw()
		return
	for entry in _ammo_list_entries:
		var r: Rect2 = entry["rect"]
		if r.has_point(pos):
			_select_ammo_by_id(int(entry["ammo_id"]))
			return
	if not _ammo_list_rect.has_point(pos):
		_play_sfx("click")
		_close_ammo_list()


func _on_ammo_modal_gui_input(event: InputEvent) -> void:
	if not ammo_list_open:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			_handle_ammo_modal_press(te.position)
		if _ammo_modal_control != null:
			_ammo_modal_control.accept_event()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		if me.pressed:
			var pc := _get_ammo_page_count()
			if me.button_index == MOUSE_BUTTON_WHEEL_UP and pc > 1:
				ammo_page = (ammo_page - 1 + pc) % pc
				_play_sfx("click")
				if _ammo_modal_control != null:
					_ammo_modal_control.queue_redraw()
			elif me.button_index == MOUSE_BUTTON_WHEEL_DOWN and pc > 1:
				ammo_page = (ammo_page + 1) % pc
				_play_sfx("click")
				if _ammo_modal_control != null:
					_ammo_modal_control.queue_redraw()
			elif me.button_index == MOUSE_BUTTON_LEFT:
				_handle_ammo_modal_press(me.position)
		if _ammo_modal_control != null:
			_ammo_modal_control.accept_event()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if ammo_list_open:
		if event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo:
				var pc := _get_ammo_page_count()
				if ke.is_action_pressed("ui_left") or ke.keycode == KEY_LEFT:
					if pc > 1:
						ammo_page = (ammo_page - 1 + pc) % pc
						_play_sfx("click")
						if _ammo_modal_control != null:
							_ammo_modal_control.queue_redraw()
					get_viewport().set_input_as_handled()
				elif ke.is_action_pressed("ui_right") or ke.keycode == KEY_RIGHT:
					if pc > 1:
						ammo_page = (ammo_page + 1) % pc
						_play_sfx("click")
						if _ammo_modal_control != null:
							_ammo_modal_control.queue_redraw()
					get_viewport().set_input_as_handled()
				elif ke.is_action_pressed("ui_cancel") or ke.keycode == KEY_ESCAPE:
					_play_sfx("click")
					_close_ammo_list()
					get_viewport().set_input_as_handled()
		return

	if not _is_landscape_allowed():
		_clear_player_drive_inputs()
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if _ammo_btn_rect.has_point(te.position):
				return
			if _handle_hud_press(te.position):
				return
			if _can_player_act():
				if _left_btn_rect.has_point(te.position):
					_left_touch_indices[te.index] = true
					return
				if _right_btn_rect.has_point(te.position):
					_right_touch_indices[te.index] = true
					return
				if _aim_touch_index == -1:
					_aim_touch_index = te.index
					_aim_last_pos = te.position
		else:
			_left_touch_indices.erase(te.index)
			_right_touch_indices.erase(te.index)
			if te.index == _aim_touch_index:
				_aim_touch_index = -1
		return

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _aim_touch_index and _can_player_act():
			var dv := de.position - _aim_last_pos
			_aim_last_pos = de.position
			var pwr_sign := -1.0 if _is_p2_active() else 1.0
			_set_active_aim_angle(_get_active_aim_angle() - dv.y * 0.25)
			_set_active_shot_power(_get_active_shot_power() + dv.x * 1.75 * pwr_sign)
		return

	if event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		if me.button_index == MOUSE_BUTTON_LEFT:
			if me.pressed:
				if _ammo_btn_rect.has_point(me.position):
					return
				if _handle_hud_press(me.position):
					return
				if _can_player_act():
					if _left_btn_rect.has_point(me.position):
						_left_touch_indices[-99] = true
						return
					if _right_btn_rect.has_point(me.position):
						_right_touch_indices[-99] = true
						return
				_aim_last_pos = me.position
			else:
				_left_touch_indices.erase(-99)
				_right_touch_indices.erase(-99)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_left_touch_indices.erase(-99)
			_right_touch_indices.erase(-99)
		if _aim_touch_index == -1 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _can_player_act():
			var dm := mm.relative
			var pwr_sign := -1.0 if _is_p2_active() else 1.0
			_set_active_aim_angle(_get_active_aim_angle() - dm.y * 0.25)
			_set_active_shot_power(_get_active_shot_power() + dm.x * 1.75 * pwr_sign)


func _process(delta: float) -> void:
	anim_clock += delta
	revive_shield_timer = maxf(0.0, revive_shield_timer - delta)
	_update_screen_size()

	_mode_poll_timer -= delta
	if _mode_poll_timer <= 0.0:
		_mode_poll_timer = 0.25
		var detected_2p := _detect_local_two_player()
		if detected_2p != local_two_player:
			setze_modus(detected_2p)
		elif local_two_player and not enemies.is_empty():
			enemies.clear()
			active_enemy_idx = 0
		elif not local_two_player and enemies.is_empty() and not round_over and not victory_anim_active:
			_spawn_bots_for_wave(wave_number)

	if not _is_landscape_allowed():
		_clear_player_drive_inputs()
		_refresh_ui_visibility()
		queue_redraw()
		return

	if not _can_player_act() and ammo_list_open:
		ammo_list_open = false

	if not round_over:
		_gust_timer -= delta
		if _gust_timer <= 0.0:
			var gust_min := 3.2 if weather_mode == "storm" else 5.0
			var gust_max := 6.0 if weather_mode == "storm" else 8.5
			var gust_delta := 36.0 if weather_mode == "storm" else 22.0
			var wind_cap := 165.0 if weather_mode == "storm" else 135.0
			_gust_timer = randf_range(gust_min, gust_max)
			wind = clampf(wind + randf_range(-gust_delta, gust_delta), -wind_cap, wind_cap)

	for cl in clouds:
		var wind_factor := 0.14 if weather_mode == "storm" else 0.08
		var cx: float = float(cl.get("x", 0.0)) + (float(cl.get("speed", 10.0)) + wind * wind_factor) * delta
		var cw: float = float(cl.get("w", 120.0))
		if cx > screen.x + cw:
			cx = -cw
		elif cx < -cw - 40.0:
			cx = screen.x + cw
		cl["x"] = cx

	if weather_mode == "storm" and randf() < 0.45:
		particles.append({
			"pos": Vector2(randf_range(0.0, screen.x), 0.0),
			"vel": Vector2(wind * 1.4, randf_range(340.0, 480.0)),
			"life": 0.45,
			"max_life": 0.45,
			"color": Color(0.62, 0.80, 1.0, 0.65),
			"radius": 2.0
		})

	for dz_idx in range(dot_zones.size() - 1, -1, -1):
		var dz: Dictionary = dot_zones[dz_idx]
		var dx_b: float = float(dz.get("x", 0.0))
		var dy_b: float = float(dz.get("y", 0.0))
		var drad_b: float = float(dz.get("radius", 38.0))
		var d_kind: String = String(dz.get("kind", "burn"))
		var d_col: Color = dz.get("color", COL_BURN)
		var is_fading: bool = bool(dz.get("fading", false))
		var fa: float = float(dz.get("fade_alpha", 1.0))

		if is_fading:
			fa -= delta * 1.55
			if fa <= 0.01:
				dot_zones.remove_at(dz_idx)
				continue
			dz["fade_alpha"] = fa
		elif randf() < (0.55 if d_kind in ["burn", "acid"] else 0.25):
			var p_col := COL_FROST if d_kind == "freeze" else (COL_ACID if d_kind == "acid" else (COL_BURN if randf() < 0.72 else COL_ACCENT))
			var p_vel := Vector2(wind * 0.10 + randf_range(-10.0, 10.0), randf_range(-24.0, -8.0)) if d_kind == "freeze" else Vector2(wind * 0.15 + randf_range(-18.0, 18.0), randf_range(-72.0, -28.0))
			particles.append({
				"pos": Vector2(dx_b + randf_range(-drad_b * 0.72, drad_b * 0.72), dy_b - 2.0),
				"vel": p_vel,
				"life": randf_range(0.25, 0.48),
				"max_life": 0.48,
				"color": p_col if d_kind != "ember" else d_col,
				"radius": randf_range(2.5, 5.0)
			})

	for fp_idx in range(floating_popups.size() - 1, -1, -1):
		var fp: Dictionary = floating_popups[fp_idx]
		var fl: float = float(fp.get("life", 0.0)) - delta
		if fl <= 0.0:
			floating_popups.remove_at(fp_idx)
		else:
			fp["life"] = fl
			var fpos_cur: Vector2 = fp["pos"]
			fp["pos"] = fpos_cur + Vector2(0.0, -28.0 * delta)

	if victory_anim_active and not local_two_player:
		victory_anim_timer = maxf(0.0, victory_anim_timer - delta)
		_victory_rocket_timer -= delta
		if _victory_rocket_timer <= 0.0:
			_victory_rocket_timer = 0.24
			var burst_pos := Vector2(screen.x * randf_range(0.2, 0.8), screen.y * randf_range(0.18, 0.45))
			var burst_cols := [COL_ACCENT, COL_PLAYER, Color(0.28, 0.82, 1.0, 1.0), Color(1.0, 0.48, 0.85, 1.0)]
			_spawn_explosion_particles(burst_pos, burst_cols[randi() % burst_cols.size()], 16)
		if victory_anim_timer <= 0.0 and _pending_next_wave > 0:
			var nw := _pending_next_wave
			_pending_next_wave = -1
			victory_anim_active = false
			_setup_wave(nw, false)

	for w_idx in range(tank_wrecks.size() - 1, -1, -1):
		var wr: Dictionary = tank_wrecks[w_idx]
		var wsc: float = float(wr.get("scale", 1.0))
		if not bool(wr.get("settled", false)):
			var wpos: Vector2 = wr["pos"]
			var wvel: Vector2 = wr["vel"]
			wvel.x *= (1.0 - delta * 0.6)
			wvel.y += GRAVITY * delta
			wpos += wvel * delta
			var wrot: float = float(wr.get("rot", 0.0)) + float(wr.get("vrot", 0.0)) * delta
			var gy := _sample_ground_y(wpos.x) - 3.0 * wsc
			if wpos.y >= gy:
				wpos.y = gy
				if absf(wvel.y) > 55.0:
					wvel.y = -wvel.y * 0.28
					wvel.x *= 0.65
					wr["vrot"] = float(wr.get("vrot", 0.0)) * 0.55
				else:
					wvel = Vector2.ZERO
					wr["vrot"] = 0.0
					wr["rot"] = _sample_ground_slope(wpos.x)
					wr["settled"] = true
			wr["pos"] = wpos
			wr["vel"] = wvel
			wr["rot"] = wrot
		else:
			var delay: float = float(wr.get("fade_delay", 0.5)) - delta
			wr["fade_delay"] = delay
			if delay <= 0.0:
				var a: float = float(wr.get("alpha", 1.0)) - delta * 0.45
				if a <= 0.01:
					tank_wrecks.remove_at(w_idx)
					continue
				wr["alpha"] = a

	player_susp_bounce = lerpf(player_susp_bounce, 0.0, minf(1.0, delta * 14.0))
	p2_susp_bounce = lerpf(p2_susp_bounce, 0.0, minf(1.0, delta * 14.0))
	for b in enemies:
		b["bounce"] = lerpf(float(b.get("bounce", 0.0)), 0.0, minf(1.0, delta * 14.0))
		b["vx"] = 0.0

	for tm in range(track_marks.size() - 1, -1, -1):
		var a: float = float(track_marks[tm].get("alpha", 0.0)) - delta * 0.04
		if a <= 0.02:
			track_marks.remove_at(tm)
		else:
			track_marks[tm]["alpha"] = a

	if not round_over:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			_drop_timer = randf_range(7.5, 11.5)
			if supply_drops.size() < 7:
				_spawn_parachute_drop()

	player_vx = 0.0
	p2_vx = 0.0
	if _can_player_act() and not ammo_list_open:
		var move_axis := Input.get_axis("ui_left", "ui_right")
		if not _left_touch_indices.is_empty():
			move_axis -= 1.0
		if not _right_touch_indices.is_empty():
			move_axis += 1.0
		move_axis = clampf(move_axis, -1.0, 1.0)

		if _is_p2_active():
			if absf(move_axis) > 0.01 and p2_fuel > 0.05 and p2_skip_turns <= 0 and not p2_destroyed:
				var is_slow2 := p2_frost_slow_turns > 0
				var spd_mult2 := FROST_SLOW_SPEED_MULT if is_slow2 else 1.0
				var fuel_mult2 := FROST_SLOW_FUEL_MULT if is_slow2 else 1.0
				var max_dx2 := absf(move_axis) * p2_speed * spd_mult2 * delta
				var max_aff_dx2 := p2_fuel / fuel_mult2
				var step_dist2 := minf(max_aff_dx2, max_dx2)
				var old_x2 := p2_pos.x
				var new_x2 := clampf(old_x2 + signf(move_axis) * step_dist2, screen.x * 0.08, screen.x - 54.0)
				var actual_dx2 := absf(new_x2 - old_x2)
				p2_pos.x = new_x2
				p2_vx = signf(move_axis) * (actual_dx2 / maxf(delta, 0.001))
				p2_fuel = maxf(0.0, p2_fuel - actual_dx2 * fuel_mult2)
				_snap_entities_to_ground()
				_add_track_mark(p2_pos.x)
		else:
			if absf(move_axis) > 0.01 and player_fuel > 0.05 and player_skip_turns <= 0 and not player_destroyed:
				var is_frost_slow := player_frost_slow_turns > 0
				var spd_mult := FROST_SLOW_SPEED_MULT if is_frost_slow else 1.0
				var fuel_mult := FROST_SLOW_FUEL_MULT if is_frost_slow else 1.0
				var max_dx := absf(move_axis) * player_speed * spd_mult * delta
				var max_affordable_dx := player_fuel / fuel_mult
				var step_dist := minf(max_affordable_dx, max_dx)
				var old_x := player_pos.x
				var max_x := screen.x * 0.92 if local_two_player else screen.x * 0.46
				var new_x := clampf(old_x + signf(move_axis) * step_dist, 54.0, max_x)
				var actual_dx := absf(new_x - old_x)
				player_pos.x = new_x
				player_vx = signf(move_axis) * (actual_dx / maxf(delta, 0.001))
				player_fuel = maxf(0.0, player_fuel - actual_dx * fuel_mult)
				_snap_entities_to_ground()
				_add_track_mark(player_pos.x)

		if Input.is_action_pressed("ui_up"):
			_set_active_aim_angle(_get_active_aim_angle() + 45.0 * delta)
		if Input.is_action_pressed("ui_down"):
			_set_active_aim_angle(_get_active_aim_angle() - 45.0 * delta)
		if Input.is_action_just_pressed("ui_accept"):
			_fire_player_shot()

	if not local_two_player and not round_over and not victory_anim_active and not player_turn and projectiles.is_empty() and active_enemy_idx >= 0 and active_enemy_idx < enemies.size():
		var bot: Dictionary = enemies[active_enemy_idx]
		var bpos: Vector2 = bot["pos"]
		var b_fuel: float = float(bot.get("fuel", 0.0))
		var tx: float = float(bot.get("target_x", bpos.x))
		var diff_x := tx - bpos.x
		var bot_slow := int(bot.get("frost_slow_turns", 0)) > 0
		var move_spd := base_enemy_speed * (1.35 if String(bot.get("role", "")) == "flanker" else 1.0) * (FROST_SLOW_SPEED_MULT if bot_slow else 1.0)
		var bot_fuel_mult := FROST_SLOW_FUEL_MULT if bot_slow else 1.0
		if absf(diff_x) > 3.5 and b_fuel > 0.1 and int(bot.get("skip_turns", 0)) <= 0:
			var max_affordable := b_fuel / bot_fuel_mult
			var move_step := minf(max_affordable, minf(absf(diff_x), move_spd * delta))
			bpos.x = clampf(bpos.x + signf(diff_x) * move_step, screen.x * 0.50, screen.x - 54.0)
			bot["vx"] = signf(diff_x) * move_spd
			bot["fuel"] = maxf(0.0, b_fuel - move_step * bot_fuel_mult)
			bot["pos"] = bpos
			_snap_entities_to_ground()
			_add_track_mark(bpos.x)
		elif not _ai_has_fired:
			_ai_act_timer -= delta
			if _ai_act_timer <= 0.0:
				_ai_has_fired = true
				_fire_single_bot_shot(active_enemy_idx)

	wheel_phase += (absf(player_vx) + absf(p2_vx) + 22.0) * delta * 0.08

	for d in supply_drops:
		if not d["landed"]:
			var p: Vector2 = d["pos"]
			var v: Vector2 = d["vel"]
			var sp: float = float(d.get("sway_phase", 0.0)) + delta * 3.2
			d["sway_phase"] = sp
			p.x = clampf(p.x + (v.x + sin(sp) * 18.0 + wind * 0.12) * delta, 40.0, screen.x - 40.0)
			p.y += v.y * delta
			var gy := _sample_ground_y(p.x)
			if p.y >= gy:
				p.y = gy
				d["landed"] = true
				_spawn_explosion_particles(p, COL_MUTED, 6)
			d["pos"] = p

	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var p_vel: Vector2 = pr["vel"]
		var p_pos: Vector2 = pr["pos"]
		p_vel.x += wind * delta
		p_vel.y += GRAVITY * delta
		p_pos += p_vel * delta
		pr["vel"] = p_vel
		pr["pos"] = p_pos

		var trail_col: Color = Color(0.82, 0.88, 0.96, 1.0) if int(pr["stars"]) == 0 else pr["color"]
		var dir_norm := p_vel.normalized() if p_vel.length_squared() > 1.0 else Vector2.RIGHT
		particles.append({
			"pos": p_pos - dir_norm * 14.0,
			"vel": Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)),
			"life": randf_range(0.22, 0.42),
			"max_life": 0.42,
			"color": trail_col,
			"radius": randf_range(2.8, 5.2)
		})
		if randf() < 0.55:
			particles.append({
				"pos": p_pos - dir_norm * 18.0,
				"vel": -dir_norm * randf_range(20.0, 55.0),
				"life": randf_range(0.14, 0.26),
				"max_life": 0.26,
				"color": COL_ACCENT,
				"radius": randf_range(2.0, 3.8)
			})

		var gy_p := _sample_ground_y(p_pos.x)
		var hit_obstacle := false
		for obs in obstacles:
			var ox: float = float(obs.get("x", 0.0))
			var oy: float = float(obs.get("y", 0.0))
			var ow: float = float(obs.get("w", 24.0)) * 0.5
			var oh: float = float(obs.get("h", 18.0))
			if absf(p_pos.x - ox) <= ow + 5.0 and p_pos.y >= oy - oh and p_pos.y <= oy + 4.0:
				hit_obstacle = true
				break

		var hit_any_bot := false
		if not local_two_player:
			for b in enemies:
				var hr := 32.0 if bool(b["is_boss"]) else 24.0
				var bpos_h: Vector2 = b["pos"]
				if p_pos.distance_to(bpos_h + Vector2(0.0, -12.0)) <= hr:
					hit_any_bot = true
					break
		var hit_p := (not player_destroyed) and p_pos.distance_to(player_pos + Vector2(0.0, -10.0)) <= 24.0
		var hit_p2 := local_two_player and (not p2_destroyed) and p_pos.distance_to(p2_pos + Vector2(0.0, -10.0)) <= 24.0
		var out_b := p_pos.x < -40.0 or p_pos.x > screen.x + 40.0 or p_pos.y > screen.y + 40.0
		var hit_ground := (p_pos.y >= gy_p) or out_b

		if hit_obstacle or hit_any_bot or hit_p or hit_p2 or hit_ground:
			if out_b:
				var clamped_x := clampf(p_pos.x, 24.0, screen.x - 24.0)
				pr["pos"] = Vector2(clamped_x, _sample_ground_y(clamped_x))
			elif p_pos.y >= gy_p:
				pr["pos"] = Vector2(p_pos.x, gy_p)
			projectiles.remove_at(i)
			_detonate_projectile(pr, hit_ground)

	for k in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[k]
		var plife: float = float(pt.get("life", 0.0)) - delta
		if plife <= 0.0:
			particles.remove_at(k)
			continue
		pt["life"] = plife
		var pvel: Vector2 = pt["vel"]
		pvel.y += GRAVITY * 0.35 * delta
		pt["vel"] = pvel
		var ppos_cur: Vector2 = pt["pos"]
		pt["pos"] = ppos_cur + pvel * delta

	_check_pickups()
	_refresh_ui_visibility()
	queue_redraw()


func _draw_sun_in_sky(canvas: CanvasItem) -> void:
	var ray_count := 14
	var time_rot := float(Time.get_ticks_msec()) * 0.00018
	for r_i in ray_count:
		var ang := time_rot + (TAU * float(r_i) / float(ray_count))
		var p_inner := sun_screen_pos + Vector2(cos(ang), sin(ang)) * 18.0
		var p_outer := sun_screen_pos + Vector2(cos(ang), sin(ang)) * 74.0
		canvas.draw_line(p_inner, p_outer, COL_SUN_RAY, 3.0)
	canvas.draw_circle(sun_screen_pos, 46.0, Color(1.0, 0.84, 0.48, 0.11))
	canvas.draw_circle(sun_screen_pos, 32.0, Color(1.0, 0.88, 0.56, 0.22))
	canvas.draw_circle(sun_screen_pos, 16.0, COL_SUN_CORE)


func _draw_hp_bar(canvas: CanvasItem, rect: Rect2, current_hp: int, max_hp: int, title_txt: String) -> void:
	var ratio := clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	canvas.draw_rect(rect, Color(0.03, 0.05, 0.10, 0.94), true)
	var col := Color(0.20, 0.94, 0.56, 1.0)
	if ratio <= 0.35:
		col = Color(1.0, 0.26, 0.44, 1.0)
	elif ratio <= 0.65:
		col = Color(1.0, 0.80, 0.24, 1.0)
	if ratio > 0.0:
		var fill_r := Rect2(rect.position + Vector2(2.0, 2.0), Vector2(maxf(0.0, (rect.size.x - 4.0) * ratio), maxf(0.0, rect.size.y - 4.0)))
		canvas.draw_rect(fill_r, col, true)
		canvas.draw_rect(Rect2(fill_r.position, Vector2(fill_r.size.x, 3.0)), col.lightened(0.32), true)
	canvas.draw_rect(rect, COL_BORDER, false, 1.6)
	canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0.0, rect.size.y * 0.72), "%s: %d/%d" % [title_txt, current_hp, max_hp], HORIZONTAL_ALIGNMENT_CENTER, int(rect.size.x), 14, COL_TEXT)


func _draw_stamina_bar_beside_tank(tank_pos: Vector2, fuel_val: float, max_fuel_val: float, is_boss: bool, is_skipped: bool = false, is_frost_slow: bool = false) -> void:
	var ratio := clampf(fuel_val / maxf(1.0, max_fuel_val), 0.0, 1.0)
	var bar_w := 8.0
	var bar_h := 34.0 if is_boss else 26.0
	var bx := tank_pos.x - (44.0 if is_boss else 36.0)
	var by := tank_pos.y - bar_h - 4.0
	draw_rect(Rect2(bx, by, bar_w, bar_h), Color(0.04, 0.06, 0.10, 0.92), true)
	var fill_h := maxf(0.0, (bar_h - 2.0) * ratio)
	var fill_col := COL_FROST if (is_skipped or is_frost_slow) else (Color(0.24, 0.88, 0.98, 0.95) if ratio > 0.30 else Color(1.0, 0.52, 0.22, 0.95))
	draw_rect(Rect2(bx + 1.0, by + bar_h - 1.0 - fill_h, bar_w - 2.0, fill_h), fill_col, true)
	draw_rect(Rect2(bx, by, bar_w, bar_h), COL_FROST if (is_skipped or is_frost_slow) else COL_BORDER, false, 1.0)


func _draw_tank_shield(pos: Vector2, bounce: float, is_boss: bool) -> void:
	var sc := 1.32 if is_boss else 1.0
	var center := pos + Vector2(0.0, -14.0 * sc + bounce)
	var rad := (38.0 + sin(anim_clock * 12.0) * 2.2) * sc
	var pulse := 0.48 + 0.28 * sin(anim_clock * 14.0)
	draw_circle(center, rad, Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, pulse * 0.14))
	draw_arc(center, rad, 0.0, TAU, 32, Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, pulse), 2.2)
	draw_arc(center, rad + 3.5 * sc, anim_clock * 2.2, anim_clock * 2.2 + PI * 0.85, 18, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, pulse * 0.85), 1.6)


func _draw_frost_overlay(pos: Vector2, bounce: float, is_boss: bool, slow_only: bool = false) -> void:
	var sc := 1.32 if is_boss else 1.0
	var center := pos + Vector2(0.0, -14.0 * sc + bounce)
	var rad := (30.0 if slow_only else 32.0) * sc
	var fill_a := 0.10 if slow_only else 0.18
	var ring_a := 0.62 if slow_only else 0.88
	draw_circle(center, rad, Color(COL_FROST.r, COL_FROST.g, COL_FROST.b, fill_a))
	draw_arc(center, rad, 0.0, TAU, 24, Color(COL_FROST.r, COL_FROST.g, COL_FROST.b, ring_a), 1.6 if slow_only else 2.2)
	var spikes := 4 if slow_only else 6
	for sp_i in spikes:
		var ang := (TAU * float(sp_i) / float(spikes)) + anim_clock * 0.5
		var p_tip := center + Vector2(cos(ang), sin(ang)) * (rad + (3.5 if slow_only else 5.0) * sc)
		var p_l := center + Vector2(cos(ang - 0.20), sin(ang - 0.20)) * (rad - 2.5 * sc)
		var p_r := center + Vector2(cos(ang + 0.20), sin(ang + 0.20)) * (rad - 2.5 * sc)
		draw_colored_polygon(PackedVector2Array([p_l, p_tip, p_r]), Color(COL_FROST.r, COL_FROST.g, COL_FROST.b, 0.52 if slow_only else 0.72))


func _draw_tank(pos: Vector2, body_col: Color, facing_left: bool, turret_deg: float, tilt: float, bounce: float, is_boss: bool = false, has_shield: bool = false, is_frozen: bool = false, is_frost_slow: bool = false) -> void:
	var sc := 1.32 if is_boss else 1.0
	var eff_body := body_col.lerp(COL_FROST, 0.28) if (is_frost_slow and not is_frozen) else body_col
	draw_set_transform(pos + Vector2(0.0, bounce), tilt, Vector2(sc, sc))

	draw_rect(Rect2(-27.0, -11.5, 54.0, 11.5), Color(0.09, 0.11, 0.15, 1.0), true)
	draw_rect(Rect2(-27.0, -11.5, 54.0, 11.5), COL_BORDER.darkened(0.25), false, 1.3)
	for wx in [-18.0, -6.0, 6.0, 18.0]:
		draw_circle(Vector2(wx, -5.7), 4.0, Color(0.30, 0.34, 0.42, 1.0))
		draw_circle(Vector2(wx, -5.7), 1.6, eff_body.lightened(0.25))
		var spoke := Vector2(cos(wheel_phase + wx), sin(wheel_phase + wx)) * 2.7
		draw_line(Vector2(wx, -5.7) - spoke, Vector2(wx, -5.7) + spoke, Color(0.82, 0.88, 0.96, 0.9), 1.1)

	draw_rect(Rect2(-22.0, -20.5, 44.0, 10.0), eff_body, true)
	draw_rect(Rect2(-22.0, -20.5, 44.0, 3.0), eff_body.lightened(0.28), true)
	draw_rect(Rect2(-22.0, -20.5, 44.0, 10.0), eff_body.darkened(0.38), false, 1.3)
	var head_x := -23.0 if facing_left else 21.0
	draw_rect(Rect2(head_x, -17.5, 3.0, 4.0), COL_ACCENT, true)

	draw_rect(Rect2(-12.5, -27.5, 25.0, 8.0), eff_body.lightened(0.16), true)
	draw_rect(Rect2(-12.5, -27.5, 25.0, 8.0), eff_body.darkened(0.32), false, 1.2)
	draw_rect(Rect2(-4.0, -30.0, 8.0, 2.5), eff_body.lightened(0.30), true)

	var rad := deg_to_rad(turret_deg)
	var dir := Vector2(-cos(rad), -sin(rad)) if facing_left else Vector2(cos(rad), -sin(rad))
	var dir_n := dir.normalized()
	var start_pt := Vector2(0.0, -23.5)
	var end_pt := start_pt + dir_n * 30.0
	draw_line(start_pt, end_pt, Color(0.14, 0.17, 0.23, 1.0), 6.2)
	draw_line(start_pt, end_pt, COL_ACCENT, 3.2)
	draw_circle(end_pt, 2.8, COL_TEXT)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if has_shield:
		_draw_tank_shield(pos, bounce, is_boss)
	if is_frozen:
		_draw_frost_overlay(pos, bounce, is_boss, false)
	elif is_frost_slow:
		_draw_frost_overlay(pos, bounce, is_boss, true)


func _draw_wreck_parts() -> void:
	for wr in tank_wrecks:
		var a := clampf(float(wr.get("alpha", 1.0)), 0.0, 1.0)
		if a <= 0.01:
			continue
		var ptype: String = String(wr.get("part_type", "hull"))
		var pos: Vector2 = wr["pos"]
		var rot: float = float(wr.get("rot", 0.0))
		var sc: float = float(wr.get("scale", 1.0))
		var col: Color = wr["color"]
		col.a *= a
		var outline_col := Color(0.06, 0.07, 0.09, a)
		var text_col := Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, a)

		draw_set_transform(pos, rot, Vector2(sc, sc))
		match ptype:
			"hull":
				draw_rect(Rect2(-21.0, -5.0, 42.0, 10.0), col, true)
				draw_rect(Rect2(-21.0, -5.0, 42.0, 10.0), outline_col, false, 1.5)
			"turret":
				draw_rect(Rect2(-12.0, -4.0, 24.0, 8.0), col, true)
				draw_rect(Rect2(-12.0, -4.0, 24.0, 8.0), outline_col, false, 1.2)
			"barrel":
				draw_rect(Rect2(-14.0, -2.5, 28.0, 5.0), col, true)
			"wheel":
				draw_circle(Vector2.ZERO, 4.2, col)
				draw_circle(Vector2.ZERO, 1.6, text_col)
			"track":
				draw_rect(Rect2(-10.0, -3.0, 20.0, 6.0), col, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_rocket(pr: Dictionary) -> void:
	var pos: Vector2 = pr["pos"]
	var vel: Vector2 = pr["vel"]
	var col: Color = pr["color"]
	var tier_stars: int = int(pr.get("stars", 0))
	var ang := vel.angle() if vel.length_squared() > 1.0 else 0.0
	var scale_f := 1.05 + float(tier_stars) * 0.18
	var flame_w := 14.0 + sin(anim_clock * 36.0) * 4.0

	if vel.length_squared() > 1.0:
		var dir_n := vel.normalized()
		draw_line(pos, pos - dir_n * 24.0, Color(col.r, col.g, col.b, 0.35), 4.0 * scale_f)
		draw_line(pos, pos - dir_n * 13.0, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.75), 2.2 * scale_f)

	draw_set_transform(pos, ang, Vector2(scale_f, scale_f))
	draw_circle(Vector2(-12.0, 0.0), 8.5, Color(col.r, col.g, col.b, 0.24))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12.0, -4.5),
		Vector2(-12.0 - flame_w, 0.0),
		Vector2(-12.0, 4.5)
	]), COL_ACCENT)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12.0, -2.5),
		Vector2(-12.0 - flame_w * 0.65, 0.0),
		Vector2(-12.0, 2.5)
	]), Color(1.0, 0.36, 0.14, 0.95))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13.0, -3.0),
		Vector2(-18.0, -8.5),
		Vector2(-6.0, -3.0)
	]), col.darkened(0.22))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13.0, 3.0),
		Vector2(-18.0, 8.5),
		Vector2(-6.0, 3.0)
	]), col.darkened(0.22))
	draw_rect(Rect2(-12.0, -4.0, 18.0, 8.0), COL_TEXT, true)
	draw_rect(Rect2(-12.0, -4.0, 18.0, 8.0), col.darkened(0.35), false, 1.2)
	draw_colored_polygon(PackedVector2Array([
		Vector2(6.0, -5.0),
		Vector2(16.5, 0.0),
		Vector2(6.0, 5.0)
	]), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_ammo_modal_draw() -> void:
	var c := _ammo_modal_control
	var font := ThemeDB.fallback_font

	c.draw_rect(Rect2(Vector2.ZERO, screen), Color(0.01, 0.02, 0.04, 0.75), true)
	c.draw_rect(_ammo_list_rect, Color(0.05, 0.08, 0.16, 0.99), true)
	c.draw_rect(_ammo_list_rect, COL_BORDER, false, 2.0)

	var r := _ammo_list_rect
	var modal_title := (_t("TB_AMMO_MODAL_2P", "MUNITION – %s") % _active_player_label().to_upper()) if local_two_player else _t("TB_AMMO_MODAL_TITLE", "MUNITION – DEIN ZUG")
	c.draw_string(font, Vector2(r.position.x + 16.0, r.position.y + 28.0), modal_title, HORIZONTAL_ALIGNMENT_LEFT, int(r.size.x - 72.0), 17, COL_ACCENT)

	c.draw_rect(_ammo_close_rect, Color(0.78, 0.16, 0.24, 0.96), true)
	c.draw_rect(_ammo_close_rect, Color(1.0, 0.55, 0.62, 0.95), false, 1.4)
	c.draw_string(font, Vector2(_ammo_close_rect.position.x, _ammo_close_rect.position.y + 19.0), "X", HORIZONTAL_ALIGNMENT_CENTER, int(_ammo_close_rect.size.x), 15, COL_TEXT)

	for f_entry in _ammo_filter_rects:
		var fr: Rect2 = f_entry["rect"]
		var fkey: String = String(f_entry["key"])
		var flabel: String = String(f_entry["label"])
		var is_f_sel := (ammo_filter == fkey)
		c.draw_rect(fr, Color(0.18, 0.28, 0.44, 0.98) if is_f_sel else Color(0.08, 0.12, 0.20, 0.92), true)
		c.draw_rect(fr, COL_ACCENT if is_f_sel else COL_BORDER.darkened(0.35), false, 1.4 if is_f_sel else 1.0)
		c.draw_string(font, Vector2(fr.position.x, fr.position.y + 16.0), flabel, HORIZONTAL_ALIGNMENT_CENTER, int(fr.size.x), 11, COL_ACCENT if is_f_sel else COL_TEXT)

	_ammo_list_entries.clear()
	var ids := _get_filtered_ammo_ids()
	var per_page := 4
	var page_count := maxi(1, int(ceil(float(ids.size()) / float(per_page))))
	ammo_page = clampi(ammo_page, 0, page_count - 1)
	var start_idx := ammo_page * per_page
	var end_idx := mini(ids.size(), start_idx + per_page)

	var row_h := 52.0
	var start_y := r.position.y + 74.0
	var y_cur := start_y
	for idx in range(start_idx, end_idx):
		var id := ids[idx]
		var row_rect := Rect2(r.position.x + 16.0, y_cur, r.size.x - 32.0, row_h)
		if id == -1:
			var std_selected := (selected_ammo_id == -1)
			c.draw_rect(row_rect, Color(0.11, 0.17, 0.28, 0.97), true)
			c.draw_rect(row_rect, COL_ACCENT if std_selected else COL_BORDER.darkened(0.25), false, 1.6)
			c.draw_circle(Vector2(row_rect.position.x + 18.0, row_rect.position.y + 20.0), 4.8, COL_ACCENT)
			c.draw_string(font, Vector2(row_rect.position.x + 30.0, row_rect.position.y + 23.0), _t("TB_STARTER_GRENADE", "Startgranate"), HORIZONTAL_ALIGNMENT_LEFT, int(row_rect.size.x - 160.0), 15, COL_TEXT)
			c.draw_string(font, Vector2(row_rect.position.x + 30.0, row_rect.position.y + 42.0), _t("TB_STARTER_DESC", "Normal · DMG nach Sternen · Ausgewogene Weite"), HORIZONTAL_ALIGNMENT_LEFT, int(row_rect.size.x - 45.0), 12, COL_MUTED)
			c.draw_string(font, Vector2(row_rect.position.x + row_rect.size.x - 145.0, row_rect.position.y + 23.0), _t("TB_UNLIMITED_STAR", "★ | unbegrenzt"), HORIZONTAL_ALIGNMENT_RIGHT, 132, 14, COL_ACCENT)
		else:
			var item := ammo_catalog[id]
			var left: int = int(ammo_inventory[id])
			var tier_stars := int(item["stars"])
			var stars_txt := "★".repeat(tier_stars)
			var col: Color = item["color"]
			var is_sel := (selected_ammo_id == id)
			var role_txt := _role_label_for(String(item["role"]))
			var eff_txt := _effect_label_for(String(item.get("effect", "none")))
			c.draw_rect(row_rect, Color(0.11, 0.17, 0.28, 0.97), true)
			c.draw_rect(row_rect, COL_ACCENT if is_sel else COL_BORDER.darkened(0.25), false, 1.6)
			c.draw_circle(Vector2(row_rect.position.x + 18.0, row_rect.position.y + 20.0), 4.8, col)
			var title_str := "%s%s" % [item["name"], " (x%d)" % int(item["sub_count"]) if int(item["sub_count"]) > 1 else ""]
			c.draw_string(font, Vector2(row_rect.position.x + 30.0, row_rect.position.y + 23.0), title_str, HORIZONTAL_ALIGNMENT_LEFT, int(row_rect.size.x - 160.0), 15, COL_TEXT)
			var info_str := _t("TB_AMMO_DMG_EFF", "%s · %.1fx DMG · %s") % [role_txt, float(item["dmg_mult"]), eff_txt]
			c.draw_string(font, Vector2(row_rect.position.x + 30.0, row_rect.position.y + 42.0), info_str, HORIZONTAL_ALIGNMENT_LEFT, int(row_rect.size.x - 45.0), 12, col)
			c.draw_string(font, Vector2(row_rect.position.x + row_rect.size.x - 145.0, row_rect.position.y + 23.0), "%s | %d" % [stars_txt, left], HORIZONTAL_ALIGNMENT_RIGHT, 132, 14, col)

		_ammo_list_entries.append({"rect": row_rect, "ammo_id": id})
		y_cur += row_h + 6.0

	var has_multi_pages := page_count > 1
	c.draw_rect(_ammo_prev_rect, Color(0.11, 0.16, 0.26, 0.95) if has_multi_pages else Color(0.06, 0.09, 0.15, 0.65), true)
	c.draw_rect(_ammo_prev_rect, COL_BORDER if has_multi_pages else COL_MUTED.darkened(0.35), false, 1.4)
	c.draw_string(font, Vector2(_ammo_prev_rect.position.x, _ammo_prev_rect.position.y + 20.0), "<", HORIZONTAL_ALIGNMENT_CENTER, int(_ammo_prev_rect.size.x), 15, COL_TEXT if has_multi_pages else COL_MUTED)

	c.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y - 20.0), "%d / %d" % [ammo_page + 1, page_count], HORIZONTAL_ALIGNMENT_CENTER, int(r.size.x), 14, COL_MUTED)

	c.draw_rect(_ammo_next_rect, Color(0.11, 0.16, 0.26, 0.95) if has_multi_pages else Color(0.06, 0.09, 0.15, 0.65), true)
	c.draw_rect(_ammo_next_rect, COL_BORDER if has_multi_pages else COL_MUTED.darkened(0.35), false, 1.4)
	c.draw_string(font, Vector2(_ammo_next_rect.position.x, _ammo_next_rect.position.y + 20.0), ">", HORIZONTAL_ALIGNMENT_CENTER, int(_ammo_next_rect.size.x), 15, COL_TEXT if has_multi_pages else COL_MUTED)


func _on_hud_draw() -> void:
	var c := _ui_control
	var font := ThemeDB.fallback_font

	if not _is_landscape_allowed():
		c.draw_rect(Rect2(Vector2.ZERO, screen), Color(0.02, 0.03, 0.06, 0.90), true)
		var box_w: float = maxf(screen.x - 40.0, 140.0)
		var t_size: int = clampi(int(screen.y * 0.055), 22, 34)
		var m_size: int = clampi(int(screen.y * 0.035), 16, 22)
		var y_msg: float = screen.y * 0.44
		c.draw_string(font, Vector2(20.0, y_msg), _t("TB_LANDSCAPE_ONLY", "NUR QUERFORMAT"), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), t_size, COL_ACCENT)
		y_msg += float(t_size) + 14.0
		c.draw_string(font, Vector2(20.0, y_msg), _t("TB_ROTATE_LANDSCAPE", "Bitte Gerät ins Querformat drehen"), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), m_size, COL_TEXT)
		return

	var p1_title := _t("TB_PLAYER_1", "Spieler 1") if local_two_player else _t("TB_MY_TANK", "Mein Panzer")
	_draw_hp_bar(c, Rect2(16.0, 12.0, 220.0, 24.0), player_hp, player_max_hp, p1_title)

	if local_two_player:
		_draw_hp_bar(c, Rect2(screen.x - 266.0, 12.0, 250.0, 24.0), p2_hp, p2_max_hp, _t("TB_PLAYER_2", "Spieler 2"))
	else:
		var total_bot_hp := 0
		var total_bot_max_hp := 0
		for b in enemies:
			total_bot_hp += int(b["hp"])
			total_bot_max_hp += int(b["max_hp"])
		var bots_label := _t("TB_BOTS_BAR", "Bots (%d)") % enemies.size()
		_draw_hp_bar(c, Rect2(screen.x - 266.0, 12.0, 250.0, 24.0), total_bot_hp, maxi(1, total_bot_max_hp), bots_label)

	var wind_txt := (_t("TB_WIND_RIGHT", "Wind: %.0f →") % wind) if wind >= 0.0 else (_t("TB_WIND_LEFT", "Wind: ← %.0f") % absf(wind))
	var combo_txt := ("  |  %dx" % combo_streak) if combo_streak > 0 else ""
	var active_slow := p2_frost_slow_turns if _is_p2_active() else player_frost_slow_turns
	var frost_txt := ("  |  " + (_t("TB_FROST_SLOW_HUD", "EIS-TEMPO (%d)") % active_slow)) if active_slow > 0 else ""
	var cur_ang := _get_active_aim_angle()
	var cur_pwr := _get_active_shot_power()
	var hud_top_txt: String
	if local_two_player:
		hud_top_txt = _t("TB_HUD_TOP_2P", "%s  |  %s  |  Winkel: %.0f°  |  Kraft: %.0f%s%s") % [_active_player_label(), wind_txt, cur_ang, cur_pwr, combo_txt, frost_txt]
	else:
		hud_top_txt = _t("TB_HUD_TOP_EXT", "Welle %d [%s]  |  %s  |  Winkel: %.0f°  |  Kraft: %.0f  |  Punkte: %d%s%s") % [wave_number, _weather_label(), wind_txt, cur_ang, cur_pwr, score, combo_txt, frost_txt]

	c.draw_string(font, Vector2(0.0, 30.0), hud_top_txt, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 15, COL_TEXT)
	c.draw_string(font, Vector2(0.0, 54.0), status_text, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 17, COL_ACCENT)

	var left_pressed := not _left_touch_indices.is_empty()
	var right_pressed := not _right_touch_indices.is_empty()
	c.draw_rect(_left_btn_rect, Color(0.20, 0.30, 0.46, 0.96) if left_pressed else Color(0.11, 0.15, 0.24, 0.92), true)
	c.draw_rect(_left_btn_rect, COL_ACCENT if left_pressed else COL_BORDER, false, 1.8)
	c.draw_string(font, _left_btn_rect.position + Vector2(0.0, 36.0), "◀", HORIZONTAL_ALIGNMENT_CENTER, int(_left_btn_rect.size.x), 24, COL_TEXT)

	c.draw_rect(_right_btn_rect, Color(0.20, 0.30, 0.46, 0.96) if right_pressed else Color(0.11, 0.15, 0.24, 0.92), true)
	c.draw_rect(_right_btn_rect, COL_ACCENT if right_pressed else COL_BORDER, false, 1.8)
	c.draw_string(font, _right_btn_rect.position + Vector2(0.0, 36.0), "▶", HORIZONTAL_ALIGNMENT_CENTER, int(_right_btn_rect.size.x), 24, COL_TEXT)

	var can_act := _can_player_act()
	c.draw_rect(_fire_button_rect, Color(0.28, 0.14, 0.08, 0.96) if can_act else Color(0.11, 0.08, 0.07, 0.65), true)
	c.draw_rect(_fire_button_rect, COL_ACCENT if can_act else COL_MUTED, false, 2.2)
	c.draw_string(font, _fire_button_rect.position + Vector2(0.0, 36.0), _t("TB_BTN_FIRE", "FEUER"), HORIZONTAL_ALIGNMENT_CENTER, int(_fire_button_rect.size.x), 22, COL_ACCENT if can_act else COL_MUTED)

	for fp in floating_popups:
		var alpha := clampf(float(fp.get("life", 0.0)) / float(maxf(0.01, float(fp.get("max_life", 1.0)))), 0.0, 1.0)
		var fcol: Color = fp["color"]
		fcol.a = alpha
		var fpos: Vector2 = fp["pos"]
		c.draw_string(font, Vector2(fpos.x - 55.0, fpos.y), String(fp.get("text", "")), HORIZONTAL_ALIGNMENT_CENTER, 110, 16, fcol)

	if victory_anim_active and not local_two_player:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.06
		var box_w := minf(480.0, screen.x - 80.0) * pulse
		var box_h := 84.0 * pulse
		var bx := (screen.x - box_w) * 0.5
		var by := screen.y * 0.26
		c.draw_rect(Rect2(bx, by, box_w, box_h), Color(0.05, 0.12, 0.10, 0.92), true)
		c.draw_rect(Rect2(bx, by, box_w, box_h), COL_ACCENT, false, 2.5)
		c.draw_string(font, Vector2(bx, by + 38.0), _t("TB_YOU_WON", "DU HAST GEWONNEN!"), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), 28, COL_ACCENT)
		var win_sub := _t("TB_WAVE_CLEARED_SCORE", "Welle %d geschafft  •  Punkte: %d") % [wave_number, score]
		c.draw_string(font, Vector2(bx, by + 66.0), win_sub, HORIZONTAL_ALIGNMENT_CENTER, int(box_w), 15, COL_PLAYER)


func _draw() -> void:
	var font := ThemeDB.fallback_font

	var h1 := screen.y * 0.35
	var h2 := screen.y * 0.72
	draw_rect(Rect2(Vector2.ZERO, Vector2(screen.x, h1)), COL_SKY_ZENITH, true)
	draw_rect(Rect2(Vector2(0.0, h1), Vector2(screen.x, h2 - h1)), COL_SKY_MID, true)
	draw_rect(Rect2(Vector2(0.0, h2), Vector2(screen.x, screen.y - h2)), COL_SKY_HORIZON, true)

	for st in stars:
		var sx: float = float(st.get("x", 0.0))
		var sy: float = float(st.get("y", 0.0))
		var sr: float = float(st.get("r", 1.5))
		var sp: float = float(st.get("phase", 0.0))
		var twinkle := 0.35 + 0.55 * absf(sin(anim_clock * 2.2 + sp))
		draw_circle(Vector2(sx, sy), sr, Color(0.92, 0.96, 1.0, twinkle))

	_draw_sun_in_sky(self)

	for cl in clouds:
		var cx: float = float(cl.get("x", 0.0))
		var cy: float = float(cl.get("y", 0.0))
		var cw: float = float(cl.get("w", 120.0))
		var ch: float = float(cl.get("h", 24.0))
		draw_rect(Rect2(cx, cy + ch * 0.35, cw, ch * 0.65), Color(0.18, 0.28, 0.42, 0.24), true)
		draw_rect(Rect2(cx, cy + ch * 0.25, cw, ch * 0.65), Color(0.84, 0.90, 0.98, 0.18), true)
		draw_circle(Vector2(cx + cw * 0.25, cy + ch * 0.25), ch * 0.65, Color(0.88, 0.93, 1.0, 0.22))
		draw_circle(Vector2(cx + cw * 0.55, cy + ch * 0.12), ch * 0.80, Color(0.94, 0.97, 1.0, 0.25))
		draw_circle(Vector2(cx + cw * 0.80, cy + ch * 0.28), ch * 0.58, Color(0.85, 0.90, 0.98, 0.19))

	if bg_far_peaks.size() >= 9:
		var far_pts := PackedVector2Array([Vector2(0.0, screen.y)])
		for j in bg_far_peaks.size():
			var fx := screen.x * (float(j) / float(bg_far_peaks.size() - 1))
			far_pts.append(Vector2(fx, bg_far_peaks[j]))
		far_pts.append(Vector2(screen.x, screen.y))
		draw_colored_polygon(far_pts, COL_MOUNTAIN_FAR)

	if bg_near_peaks.size() >= 7:
		var near_pts := PackedVector2Array([Vector2(0.0, screen.y)])
		for k in bg_near_peaks.size():
			var nx := screen.x * (float(k) / float(bg_near_peaks.size() - 1))
			near_pts.append(Vector2(nx, bg_near_peaks[k]))
		near_pts.append(Vector2(screen.x, screen.y))
		draw_colored_polygon(near_pts, COL_MOUNTAIN_NEAR)

	if heights.size() >= 2:
		var poly_rock_deep := PackedVector2Array()
		var poly_rock_mid := PackedVector2Array()
		var poly_soil := PackedVector2Array()
		var line_pts := PackedVector2Array()
		for i in heights.size():
			var pt := Vector2(float(i) * TERRAIN_STEP, heights[i])
			poly_soil.append(pt)
			poly_rock_mid.append(Vector2(pt.x, minf(screen.y, pt.y + 24.0)))
			poly_rock_deep.append(Vector2(pt.x, minf(screen.y, pt.y + 68.0)))
			line_pts.append(pt)

		poly_soil.append(Vector2(screen.x, screen.y))
		poly_soil.append(Vector2(0.0, screen.y))
		draw_colored_polygon(poly_soil, COL_TOPSOIL)

		poly_rock_mid.append(Vector2(screen.x, screen.y))
		poly_rock_mid.append(Vector2(0.0, screen.y))
		draw_colored_polygon(poly_rock_mid, COL_ROCK_MID)

		poly_rock_deep.append(Vector2(screen.x, screen.y))
		poly_rock_deep.append(Vector2(0.0, screen.y))
		draw_colored_polygon(poly_rock_deep, COL_ROCK_DEEP)

		for i in range(line_pts.size() - 1):
			draw_line(line_pts[i], line_pts[i + 1], COL_GRASS_TOP, 5.5)
			if i % 2 == 0:
				draw_line(line_pts[i], line_pts[i] + Vector2(0.0, 6.0), COL_GRASS_TOP.lightened(0.18), 1.6)
			if i % 5 == 0:
				draw_circle(Vector2(line_pts[i].x, minf(screen.y, line_pts[i].y + 38.0)), 3.2, Color(0.24, 0.25, 0.30, 0.45))

	for dz in dot_zones:
		var dx: float = float(dz.get("x", 0.0))
		var dy: float = float(dz.get("y", 0.0))
		var drad: float = float(dz.get("radius", 38.0))
		var d_kind: String = String(dz.get("kind", "burn"))
		var fa := clampf(float(dz.get("fade_alpha", 1.0)), 0.0, 1.0)
		if fa <= 0.01:
			continue

		if d_kind == "freeze":
			draw_rect(Rect2(dx - drad, dy - 3.0, drad * 2.0, 5.0), Color(COL_FROST.r, COL_FROST.g, COL_FROST.b, 0.72 * fa), true)
			for f_i in 5:
				var fx_f := dx + lerpf(-drad * 0.72, drad * 0.72, float(f_i) / 4.0)
				var crystal_h := (6.5 + sin(anim_clock * 5.0 + float(f_i)) * 1.5) * fa
				draw_colored_polygon(PackedVector2Array([
					Vector2(fx_f - 3.5, dy - 1.5),
					Vector2(fx_f, dy - 1.5 - crystal_h),
					Vector2(fx_f + 3.5, dy - 1.5)
				]), Color(COL_FROST.r, COL_FROST.g, COL_FROST.b, 0.65 * fa))
		elif d_kind == "shock":
			var ring_r := drad * (0.55 + 0.35 * absf(sin(anim_clock * 4.0)))
			draw_arc(Vector2(dx, dy - 2.0), ring_r, PI, TAU, 20, Color(0.84, 0.52, 1.0, 0.68 * fa), 2.2)
			draw_rect(Rect2(dx - drad * 0.85, dy - 2.5, drad * 1.7, 4.0), Color(0.84, 0.52, 1.0, 0.45 * fa), true)
		elif d_kind in ["spark", "ember"]:
			var z_col: Color = dz.get("color", COL_ACCENT)
			draw_rect(Rect2(dx - drad * 0.85, dy - 3.0, drad * 1.7, 5.0), Color(z_col.r, z_col.g, z_col.b, 0.52 * fa), true)
			for s_i in 4:
				var sx_e := dx + lerpf(-drad * 0.65, drad * 0.65, float(s_i) / 3.0)
				var sy_e := dy - 3.0 - absf(sin(anim_clock * 9.0 + float(s_i) * 1.4)) * 6.0 * fa
				draw_circle(Vector2(sx_e, sy_e), 2.4, Color(z_col.r, z_col.g, z_col.b, 0.78 * fa))
		else:
			var d_col: Color = COL_ACID if d_kind == "acid" else COL_BURN
			var d_tip_col: Color = COL_ACID.lightened(0.25) if d_kind == "acid" else COL_ACCENT
			draw_rect(Rect2(dx - drad, dy - 4.0, drad * 2.0, 7.0), Color(d_col.r, d_col.g, d_col.b, 0.68 * fa), true)
			for f_i in 6:
				var fx_b := dx + lerpf(-drad * 0.76, drad * 0.76, float(f_i) / 5.0)
				var fh_b := (9.0 + sin(anim_clock * 14.0 + float(f_i) * 1.7) * 3.8) * (0.45 + 0.55 * fa)
				draw_colored_polygon(PackedVector2Array([
					Vector2(fx_b - 4.2, dy - 2.0),
					Vector2(fx_b, dy - 2.0 - fh_b),
					Vector2(fx_b + 4.2, dy - 2.0)
				]), Color(d_tip_col.r, d_tip_col.g, d_tip_col.b, 0.82 * fa))

	for obs in obstacles:
		var ox: float = float(obs.get("x", 0.0))
		var oy: float = float(obs.get("y", 0.0))
		var ow: float = float(obs.get("w", 24.0))
		var oh: float = float(obs.get("h", 18.0))
		var ohp: int = int(obs.get("hp", 40))
		var omax: int = maxi(1, int(obs.get("max_hp", 40)))
		var is_bunker: bool = bool(obs.get("is_bunker", false))
		var r_obs := Rect2(ox - ow * 0.5, oy - oh, ow, oh)
		if is_bunker:
			draw_rect(r_obs, Color(0.36, 0.29, 0.20, 0.98), true)
			draw_line(Vector2(ox - ow * 0.5, oy - oh * 0.5), Vector2(ox + ow * 0.5, oy - oh * 0.5), Color(0.22, 0.17, 0.11, 0.9), 1.5)
			draw_rect(r_obs, Color(0.80, 0.70, 0.50, 0.90), false, 1.6)
		else:
			var poly_rock := PackedVector2Array([
				Vector2(ox - ow * 0.5, oy),
				Vector2(ox - ow * 0.36, oy - oh),
				Vector2(ox + ow * 0.14, oy - oh * 1.08),
				Vector2(ox + ow * 0.5, oy)
			])
			draw_colored_polygon(poly_rock, Color(0.28, 0.30, 0.36, 0.98))
			draw_polyline(poly_rock + PackedVector2Array([poly_rock[0]]), COL_BORDER.darkened(0.15), 1.5)
		var hp_ratio: float = clampf(float(ohp) / float(omax), 0.0, 1.0)
		draw_rect(Rect2(ox - 12.0, oy - oh - 7.0, 24.0, 3.5), Color(0.05, 0.07, 0.12, 0.85), true)
		draw_rect(Rect2(ox - 12.0, oy - oh - 7.0, 24.0 * hp_ratio, 3.5), COL_ACCENT, true)

	for cry in buried_crystals:
		if cry["collected"]:
			continue
		var cpos: Vector2 = cry["pos"]
		var is_heal_cry := int(cry.get("heal_amount", 0)) > 0
		var c_item := ammo_catalog[int(cry["ammo_id"])]
		var c_col: Color = COL_HEAL if is_heal_cry else c_item["color"]
		var pts_dia := PackedVector2Array([
			cpos + Vector2(0.0, -9.0),
			cpos + Vector2(6.5, 0.0),
			cpos + Vector2(0.0, 9.0),
			cpos + Vector2(-6.5, 0.0)
		])
		if cry["exposed"]:
			draw_circle(cpos, 12.5 + sin(anim_clock * 8.0) * 1.5, Color(c_col.r, c_col.g, c_col.b, 0.24))
		draw_colored_polygon(pts_dia, c_col if cry["exposed"] else c_col.darkened(0.35))
		draw_polyline(pts_dia + PackedVector2Array([pts_dia[0]]), COL_TEXT if cry["exposed"] else COL_BORDER, 1.2)
		if is_heal_cry and cry["exposed"]:
			draw_string(font, Vector2(cpos.x - 10.0, cpos.y - 12.0), "+", HORIZONTAL_ALIGNMENT_CENTER, 20, 13, COL_HEAL)

	for d in supply_drops:
		var dpos: Vector2 = d["pos"]
		var heal_amt := int(d.get("heal_amount", 0))
		var fuel_b := float(d.get("fuel_boost", 0.0))
		var shield_g := float(d.get("shield_grant", 0.0))
		var ditem := ammo_catalog[int(d["ammo_id"])]
		var dcol: Color = ditem["color"]
		var badge_txt := "★".repeat(int(ditem["stars"]))
		var box_bg := Color(0.24, 0.16, 0.10, 0.96)

		if heal_amt > 0:
			dcol = COL_HEAL
			badge_txt = "+HP"
			box_bg = Color(0.10, 0.24, 0.18, 0.96)
		elif fuel_b > 0.0:
			dcol = COL_BORDER
			badge_txt = "SPRIT"
			box_bg = Color(0.08, 0.18, 0.28, 0.96)
		elif shield_g > 0.0:
			dcol = COL_ACCENT
			badge_txt = "SCHILD"
			box_bg = Color(0.22, 0.18, 0.08, 0.96)

		if not d["landed"]:
			var canopy_center := dpos + Vector2(0.0, -38.0)
			draw_arc(canopy_center, 21.0, PI, TAU, 18, Color(0.95, 0.96, 0.98, 0.92), 3.0)
			draw_line(canopy_center + Vector2(-21.0, 0.0), canopy_center + Vector2(21.0, 0.0), dcol, 2.0)
			draw_line(canopy_center + Vector2(-18.0, 0.0), dpos + Vector2(-8.0, -16.0), Color(0.85, 0.88, 0.94, 0.75), 1.0)
			draw_line(canopy_center + Vector2(0.0, 0.0), dpos, Color(0.85, 0.88, 0.94, 0.75), 1.0)
			draw_line(canopy_center + Vector2(18.0, 0.0), dpos + Vector2(8.0, -16.0), Color(0.85, 0.88, 0.94, 0.75), 1.0)
		var pod_pulse := sin(anim_clock * 7.0) * 1.2
		var box_r := Rect2(dpos.x - 13.0 - pod_pulse * 0.5, dpos.y - 17.0 - pod_pulse * 0.5, 26.0 + pod_pulse, 17.0 + pod_pulse)
		draw_circle(dpos + Vector2(0.0, -8.5), 19.0, Color(dcol.r, dcol.g, dcol.b, 0.24))
		draw_rect(box_r, box_bg, true)
		draw_rect(box_r.grow(-2.5), Color(0.05, 0.07, 0.12, 0.45), true)
		draw_line(box_r.position, box_r.end, dcol, 1.5)
		draw_rect(box_r, dcol, false, 2.0)
		draw_string(font, Vector2(dpos.x - 24.0, dpos.y - 21.0), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 12, dcol)

	if _can_player_act() and not ammo_list_open:
		var p_mult := 1.0
		var a_bias := 0.0
		var sub_count := 1
		var proj_col := COL_ACCENT
		if selected_ammo_id >= 0 and selected_ammo_id < ammo_catalog.size():
			var sel_item: Dictionary = ammo_catalog[selected_ammo_id]
			p_mult = float(sel_item["power_mult"])
			a_bias = float(sel_item["angle_bias_deg"])
			sub_count = maxi(1, int(sel_item["sub_count"]))
			proj_col = sel_item["color"]
		var shooter_p2 := _is_p2_active()
		var base_deg_v := p2_aim_angle_deg if shooter_p2 else aim_angle_deg
		var base_pow_v := p2_shot_power if shooter_p2 else shot_power
		var origin_v := p2_pos if shooter_p2 else player_pos

		var rad := deg_to_rad(clampf(base_deg_v + a_bias, 10.0, 80.0))
		var dir := Vector2(-cos(rad), -sin(rad)).normalized() if shooter_p2 else Vector2(cos(rad), -sin(rad)).normalized()
		var p_start := origin_v + Vector2(0.0, -23.5) + dir * 30.0
		var base_pow := clampf(base_pow_v * p_mult, MIN_SHOT_POWER, MAX_SHOT_POWER)
		var center_idx := float(sub_count - 1) * 0.5
		var preview_steps := 9 if weather_mode == "fog" else 17

		for s in sub_count:
			var spread := 0.0
			if sub_count > 1:
				spread = deg_to_rad(lerpf(-5.5, 5.5, float(s) / float(maxi(1, sub_count - 1))))
			var s_dir := dir.rotated(spread)
			var sub_offset := float(s) - center_idx
			var s_vel := s_dir * (base_pow * (1.0 + sub_offset * 0.04))
			var is_center := (sub_count == 1) or (absf(sub_offset) < 0.25)
			var dot_rad := 3.1 if is_center else 2.3
			var dot_alpha := 0.76 if is_center else 0.48
			var dot_col := Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, dot_alpha) if is_center else Color(proj_col.r, proj_col.g, proj_col.b, dot_alpha)

			for step_i in range(1, preview_steps):
				var t := float(step_i) * 0.065
				var sp := p_start + s_vel * t + 0.5 * Vector2(wind, GRAVITY) * t * t
				if sp.y >= _sample_ground_y(sp.x):
					break
				draw_circle(sp, dot_rad, dot_col)

	if not player_destroyed:
		var p_frozen := player_skip_turns > 0
		var p_slow := player_frost_slow_turns > 0
		_draw_tank(player_pos, COL_PLAYER, false, aim_angle_deg, player_tilt, player_susp_bounce, false, revive_shield_timer > 0.0, p_frozen, p_slow)
		_draw_stamina_bar_beside_tank(player_pos, player_fuel, player_max_fuel, false, p_frozen, p_slow)
		if local_two_player:
			var p1_tag := _t("TB_P1_TAG", "S1") + (" ★" if not p2_turn and _can_player_act() else "")
			draw_string(font, Vector2(player_pos.x - 42.0, player_pos.y - 38.0), p1_tag, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, COL_PLAYER)
		elif p_slow and not p_frozen:
			draw_string(font, Vector2(player_pos.x - 42.0, player_pos.y - 38.0), _t("TB_FROST_SLOW_TAG", "EIS-TEMPO"), HORIZONTAL_ALIGNMENT_CENTER, 84, 12, COL_FROST)

	if local_two_player and not p2_destroyed:
		var p2_frozen := p2_skip_turns > 0
		var p2_slow := p2_frost_slow_turns > 0
		_draw_tank(p2_pos, COL_ENEMY, true, p2_aim_angle_deg, p2_tilt, p2_susp_bounce, false, false, p2_frozen, p2_slow)
		_draw_stamina_bar_beside_tank(p2_pos, p2_fuel, p2_max_fuel, false, p2_frozen, p2_slow)
		var p2_tag := _t("TB_P2_TAG", "S2") + (" ★" if p2_turn and _can_player_act() else "")
		draw_string(font, Vector2(p2_pos.x - 42.0, p2_pos.y - 38.0), p2_tag, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, COL_ENEMY)

	if not local_two_player:
		for i in enemies.size():
			var b: Dictionary = enemies[i]
			var is_boss := bool(b["is_boss"])
			var b_role := String(b.get("role", "assault"))
			var b_skipped := int(b.get("skip_turns", 0)) > 0
			var b_slow := int(b.get("frost_slow_turns", 0)) > 0
			var bcol := COL_BOSS if is_boss else (COL_HEAL if b_role == "medic" else (COL_ACCENT if b_role == "mortar" else COL_ENEMY))
			var bpos_d: Vector2 = b["pos"]
			_draw_tank(bpos_d, bcol, true, float(b.get("aim_deg", 40.0)), float(b.get("tilt", 0.0)), float(b.get("bounce", 0.0)), is_boss, false, b_skipped, b_slow)
			_draw_stamina_bar_beside_tank(bpos_d, float(b.get("fuel", 0.0)), float(b.get("max_fuel", 100.0)), is_boss, b_skipped, b_slow)
			var tag_txt := _t("TB_BOSS_TAG", "BOSS") if is_boss else _bot_role_tag(b_role)
			if b_slow and not b_skipped:
				tag_txt += " · " + _t("TB_FROST_SLOW_SHORT", "EIS")
			draw_string(font, Vector2(bpos_d.x - 48.0, bpos_d.y - (46.0 if is_boss else 38.0)), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, 96, 12, COL_FROST if b_slow else bcol)

	_draw_wreck_parts()

	for pr in projectiles:
		_draw_rocket(pr)

	for pt in particles:
		var alpha := clampf(float(pt.get("life", 0.0)) / float(maxf(0.01, float(pt.get("max_life", 1.0)))), 0.0, 1.0)
		var pc: Color = pt["color"]
		pc.a = alpha
		var ppos_d: Vector2 = pt["pos"]
		draw_circle(ppos_d, float(pt.get("radius", 3.0)), pc)

	if weather_mode == "fog":
		draw_rect(Rect2(0.0, screen.y * 0.25, screen.x, screen.y * 0.55), Color(0.68, 0.78, 0.88, 0.16), true)

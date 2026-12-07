extends Control

const GAMES: Array[Dictionary] = [
	{"key": "snake", "label": "Snake"},
	{"key": "pong", "label": "Pong"},
	{"key": "breakout", "label": "Breakout"},
	{"key": "shooter", "label": "Shooter"},
	{"key": "tower_defense", "label": "Tower Defense"},
	{"key": "gravity_surge", "label": "Gravity Surge"}
]
const DIFF_KEYS := ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]
const MAX_RANK_ENTRIES := 1000
const PERSISTENT_MUSIC_NODE_NAME := "_PersistentMenuMusicPlayer"
const LOGIN_UI_SCENE := "res://Hauptordner/login_ui.tscn"

# Farbpalette (passend zu Kernverteidigung / Neon Space UI)
const COL_BG := Color(0.05, 0.06, 0.10, 0.98)
const COL_PANEL := Color(0.08, 0.10, 0.17, 0.96)
const COL_PANEL_ALT := Color(0.11, 0.14, 0.23, 0.96)
const COL_SELF_BG := Color(0.12, 0.24, 0.34, 0.96)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.65)
const COL_BORDER_SOFT := Color(0.24, 0.88, 0.98, 0.25)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_GOLD := Color(1.0, 0.80, 0.20, 1.0)
const COL_SILVER := Color(0.78, 0.84, 0.92, 1.0)
const COL_BRONZE := Color(0.88, 0.56, 0.32, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_MUTED := Color(0.64, 0.72, 0.84, 1.0)
const COL_SUCCESS := Color(0.45, 0.92, 0.65, 1.0)

var selected_game: int = 0
var selected_diff: int = 1
var _game_picker_open: bool = false

var _margin_container: MarginContainer
var _main_box: VBoxContainer
var _title_label: Label
var _game_picker_btn: Button
var _auth_btn: Button
var _status_label: Label
var _game_list_panel: PanelContainer
var _game_option_buttons: Array[Button] = []
var _diff_buttons: Array[Button] = []
var _top5_card: PanelContainer
var _top5_title_label: Label
var _top5_container: VBoxContainer
var _self_panel: PanelContainer
var _self_caption_label: Label
var _self_rank_label: Label
var _self_name_label: Label
var _self_score_label: Label
var _list_card: PanelContainer
var _list_header_label: Label
var _entries_container: VBoxContainer
var _back_button: Button
var _login_popup: Control
var _login_back_button: Button
var _klick_spieler: AudioStreamPlayer
var _klick_stream: AudioStreamWAV


func _ready() -> void:
	_erstelle_audio()

	var overlay: Node = _get_overlay()
	if overlay != null:
		if "difficulty" in overlay:
			selected_diff = clampi(int(overlay.get("difficulty")), 0, DIFF_KEYS.size() - 1)
		if overlay.has_signal("difficulty_changed") and not overlay.difficulty_changed.is_connected(_on_overlay_difficulty_changed):
			overlay.difficulty_changed.connect(_on_overlay_difficulty_changed)
		if overlay.has_signal("music_volume_changed") and not overlay.music_volume_changed.is_connected(_on_overlay_audio_geaendert):
			overlay.music_volume_changed.connect(_on_overlay_audio_geaendert)
		if overlay.has_signal("sound_changed") and not overlay.sound_changed.is_connected(_on_overlay_sound_geaendert):
			overlay.sound_changed.connect(_on_overlay_sound_geaendert)
		if overlay.has_signal("language_changed") and not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)

	_build_ui()
	_connect_highscore_manager()
	_musik_lautstaerke_synchronisieren()
	_set_game_picker_open(false)
	_select_game(selected_game, false)
	_select_difficulty(selected_diff, true)
	refresh_translations()

	var vp := get_viewport() if is_inside_tree() else null
	if vp != null and not vp.size_changed.is_connected(_layout_rangliste):
		vp.size_changed.connect(_layout_rangliste)
	_layout_rangliste()


func _on_overlay_language_changed(_locale_code: String) -> void:
	if not is_inside_tree():
		return
	refresh_translations()


func refresh_translations() -> void:
	if not is_inside_tree():
		return
	if _title_label != null:
		_title_label.text = tr("LB_TITLE")
	if _top5_title_label != null:
		_top5_title_label.text = tr("LB_TOP_5")
	if _self_caption_label != null:
		_self_caption_label.text = tr("LB_YOUR_RANK")
	if _list_header_label != null:
		_list_header_label.text = tr("LB_OVERALL_LEADERBOARD")
	if _back_button != null:
		_back_button.text = tr("LB_BACK_BTN")
	if _login_back_button != null:
		_login_back_button.text = tr("LB_BACK_BTN")

	for i: int in range(_diff_buttons.size()):
		if i < DIFF_KEYS.size():
			_diff_buttons[i].text = tr(DIFF_KEYS[i])

	_update_auth_button_text()
	_update_game_picker_button_text()
	_refresh_entries_from_cache()


func _find_root_node(node_name: String) -> Node:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	var direct := tree.root.get_node_or_null(NodePath(node_name))
	if direct != null:
		return direct
	return tree.root.find_child(node_name, true, false)


func _get_overlay() -> Node:
	return _find_root_node("GameOverlay")


func _get_highscore_manager() -> Node:
	return _find_root_node("HighscoreManager")


func _current_game_key() -> String:
	if GAMES.is_empty():
		return "default"
	var idx: int = clampi(selected_game, 0, GAMES.size() - 1)
	var entry: Dictionary = GAMES[idx]
	return str(entry.get("key", "default")).strip_edges().to_lower()


func _current_game_label() -> String:
	if GAMES.is_empty():
		return tr("LB_GAME_FALLBACK")
	var idx: int = clampi(selected_game, 0, GAMES.size() - 1)
	var entry: Dictionary = GAMES[idx]
	return str(entry.get("label", tr("LB_GAME_FALLBACK")))


func _default_player_name() -> String:
	return tr("LB_DEFAULT_PLAYER")


func _ui_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return 1.0
	var base: float = minf(vp.x / 540.0, vp.y / 960.0)
	return clampf(base, 0.95, 2.2)


# ===================== STYLE HELPERS =====================
func _make_stylebox(
	fill: Color,
	border_color: Color = COL_BORDER_SOFT,
	border_width: int = 1,
	radius: int = 10,
	pad_h: int = 12,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_button(
	btn: Button,
	fill: Color,
	border_color: Color,
	text_color: Color = COL_TEXT,
	hover_fill: Color = Color.TRANSPARENT,
	active_fill: Color = Color.TRANSPARENT,
	radius: int = 10
) -> void:
	if hover_fill == Color.TRANSPARENT:
		hover_fill = fill.lightened(0.14)
	if active_fill == Color.TRANSPARENT:
		active_fill = fill.darkened(0.12)

	var normal_sb := _make_stylebox(fill, border_color, 2, radius, 14, 6)
	var hover_sb := _make_stylebox(hover_fill, COL_ACCENT, 2, radius, 14, 6)
	var pressed_sb := _make_stylebox(active_fill, COL_ACCENT, 2, radius, 14, 6)
	var disabled_sb := _make_stylebox(
		Color(0.16, 0.34, 0.46, 0.98),
		COL_ACCENT,
		2,
		radius,
		14,
		6
	)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)

	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", COL_ACCENT)
	btn.add_theme_color_override("font_disabled_color", COL_ACCENT)


func _rank_color(rank_num: int) -> Color:
	match rank_num:
		1:
			return COL_GOLD
		2:
			return COL_SILVER
		3:
			return COL_BRONZE
		_:
			return COL_MUTED


func _rank_badge_text(rank_num: int) -> String:
	match rank_num:
		1:
			return "🥇 #1"
		2:
			return "🥈 #2"
		3:
			return "🥉 #3"
		_:
			return "#%d" % rank_num


# ===================== AUDIO =====================
func _erstelle_audio() -> void:
	_klick_stream = _baue_klick_stream()
	_klick_spieler = AudioStreamPlayer.new()
	_klick_spieler.stream = _klick_stream
	add_child(_klick_spieler)


func _baue_klick_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.055
	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var env := (1.0 - prog) * minf(1.0, prog * 35.0)
		var freq := lerpf(680.0, 1040.0, prog)
		phase += TAU * freq / float(mix_rate)
		var raw := (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * 0.28
		var v := clampi(int(raw * env * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _musik_vol_0_100() -> int:
	var ov := _get_overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "music_volume" in ov:
			return clampi(int(ov.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var ov := _get_overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "sfx_volume" in ov:
			return clampi(int(ov.sfx_volume), 0, 100)
	return 80


func _vol_zu_db(vol: int, basis_skala: float) -> float:
	var ov := _get_overlay()
	if ov != null and ov.has_method("volume_to_db"):
		return float(ov.volume_to_db(vol, basis_skala))
	var g := clampi(vol, 0, 100)
	if g <= 0 or basis_skala <= 0.0:
		return -80.0
	return linear_to_db(maxf((float(g) / 100.0) * basis_skala, 0.0001))


func _musik_lautstaerke_synchronisieren() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var player := tree.root.find_child(PERSISTENT_MUSIC_NODE_NAME, false, false) as AudioStreamPlayer
	if not is_instance_valid(player):
		return
	var m_vol := _musik_vol_0_100()
	if m_vol <= 0:
		player.volume_db = -80.0
		if player.playing:
			player.stop()
	else:
		player.volume_db = _vol_zu_db(m_vol, 0.22)
		if not player.playing and player.stream != null:
			player.play()


func _spiele_klick() -> void:
	var s_vol := _sfx_vol_0_100()
	if not is_inside_tree() or s_vol <= 0 or not is_instance_valid(_klick_spieler):
		return
	_klick_spieler.volume_db = _vol_zu_db(s_vol, 0.45)
	if _klick_spieler.stream == null and _klick_stream != null:
		_klick_spieler.stream = _klick_stream
	_klick_spieler.stop()
	_klick_spieler.play()


func _on_overlay_audio_geaendert(_vol: int) -> void:
	_musik_lautstaerke_synchronisieren()


func _on_overlay_sound_geaendert(_aktiv: bool) -> void:
	_musik_lautstaerke_synchronisieren()


# ===================== HIGHSCORE & LOGIN =====================
func _connect_highscore_manager() -> void:
	var hm: Node = _get_highscore_manager()
	if hm == null:
		return
	if hm.has_signal("leaderboard_updated") and not hm.leaderboard_updated.is_connected(_on_leaderboard_updated):
		hm.leaderboard_updated.connect(_on_leaderboard_updated)
	if hm.has_signal("auth_status_changed") and not hm.auth_status_changed.is_connected(_on_auth_status_changed):
		hm.auth_status_changed.connect(_on_auth_status_changed)
	if hm.has_signal("sync_status_changed") and not hm.sync_status_changed.is_connected(_on_sync_status_changed):
		hm.sync_status_changed.connect(_on_sync_status_changed)


func _on_auth_status_changed(_logged_in: bool) -> void:
	if not is_inside_tree():
		return
	_update_auth_button_text()
	_refresh_entries_from_cache()
	var hm: Node = _get_highscore_manager()
	if hm != null and hm.has_method("fetch_global_leaderboard"):
		hm.call("fetch_global_leaderboard", selected_diff, _current_game_key())


func _on_sync_status_changed(status_text: String) -> void:
	if is_inside_tree() and _status_label != null:
		_status_label.text = status_text


func _update_auth_button_text() -> void:
	if not is_inside_tree() or _auth_btn == null:
		return
	var hm: Node = _get_highscore_manager()
	var logged_in: bool = bool(hm.get("is_logged_in")) if (hm != null and "is_logged_in" in hm) else false
	var uname: String = str(hm.get("player_name")).strip_edges() if (hm != null and "player_name" in hm) else ""
	if logged_in and not uname.is_empty():
		_auth_btn.text = "● %s" % uname
		_style_button(
			_auth_btn,
			Color(0.11, 0.25, 0.22, 0.96),
			COL_SUCCESS,
			COL_SUCCESS
		)
	else:
		_auth_btn.text = tr("LB_LOGIN_BTN")
		_style_button(
			_auth_btn,
			COL_PANEL_ALT,
			COL_BORDER,
			COL_TEXT
		)


func _ensure_login_back_button() -> void:
	if not is_inside_tree() or not is_instance_valid(_login_popup):
		return
	if not is_instance_valid(_login_back_button):
		var found := _login_popup.find_child("BackButton", true, false)
		if found is Button:
			_login_back_button = found as Button
		else:
			_login_back_button = Button.new()
			_login_back_button.name = "AccountBackButton"
			_login_popup.add_child(_login_back_button)
		_login_back_button.text = tr("LB_BACK_BTN")
		_login_back_button.custom_minimum_size = Vector2(160, 44)
		_login_back_button.add_theme_font_size_override("font_size", 18)
		_style_button(_login_back_button, COL_PANEL_ALT, COL_BORDER, COL_TEXT)
		if not _login_back_button.pressed.is_connected(_on_login_back_pressed):
			_login_back_button.pressed.connect(_on_login_back_pressed)

	_login_back_button.visible = true
	_login_back_button.move_to_front()
	var psize: Vector2 = _login_popup.size
	if psize.x <= 1.0 or psize.y <= 1.0:
		psize = get_viewport_rect().size
	var bw: float = clampf(psize.x * 0.45, 140.0, 260.0)
	var bh: float = 44.0
	_login_back_button.size = Vector2(bw, bh)
	_login_back_button.position = Vector2((psize.x - bw) * 0.5, maxf(14.0, psize.y - bh - 20.0))


func _on_login_back_pressed() -> void:
	_spiele_klick()
	if is_instance_valid(_login_popup):
		if _login_popup.has_method("close_dialog"):
			_login_popup.call("close_dialog")
		_login_popup.visible = false
	_update_auth_button_text()
	_refresh_entries_from_cache()


func _on_auth_button_pressed() -> void:
	if not is_inside_tree():
		return
	_spiele_klick()
	if not ResourceLoader.exists(LOGIN_UI_SCENE):
		if _status_label != null:
			_status_label.text = tr("LB_LOGIN_SCENE_MISSING") % LOGIN_UI_SCENE
		return

	if not is_instance_valid(_login_popup):
		var packed: PackedScene = load(LOGIN_UI_SCENE)
		var inst: Node = packed.instantiate()
		if inst is Control:
			_login_popup = inst
			if "start_hidden_as_popup" in _login_popup:
				_login_popup.set("start_hidden_as_popup", true)
			add_child(_login_popup)
			if _login_popup.has_signal("login_succeeded") and not _login_popup.login_succeeded.is_connected(_on_login_popup_succeeded):
				_login_popup.login_succeeded.connect(_on_login_popup_succeeded)
			if _login_popup.has_signal("logged_out") and not _login_popup.logged_out.is_connected(_on_login_popup_logged_out):
				_login_popup.logged_out.connect(_on_login_popup_logged_out)

	if is_instance_valid(_login_popup):
		if _login_popup.has_method("open_dialog"):
			_login_popup.call("open_dialog", false)
		else:
			_login_popup.visible = true
			_login_popup.move_to_front()
		_ensure_login_back_button()


func _on_login_popup_succeeded(_username: String, _user_id: String) -> void:
	if not is_inside_tree():
		return
	_update_auth_button_text()
	_refresh_entries_from_cache()
	var hm: Node = _get_highscore_manager()
	if hm != null and hm.has_method("fetch_global_leaderboard"):
		hm.call("fetch_global_leaderboard", selected_diff, _current_game_key())


func _on_login_popup_logged_out() -> void:
	if not is_inside_tree():
		return
	_update_auth_button_text()
	_refresh_entries_from_cache()


func _build_ui() -> void:
	_diff_buttons.clear()
	_game_option_buttons.clear()

	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_margin_container = MarginContainer.new()
	_margin_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin_container.add_theme_constant_override("margin_left", 16)
	_margin_container.add_theme_constant_override("margin_right", 16)
	_margin_container.add_theme_constant_override("margin_top", 12)
	_margin_container.add_theme_constant_override("margin_bottom", 12)
	add_child(_margin_container)

	_main_box = VBoxContainer.new()
	_main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_box.add_theme_constant_override("separation", 10)
	_margin_container.add_child(_main_box)

	# Kopfzeile mit Titel & Account-Button
	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 10)
	_main_box.add_child(top_bar)

	_title_label = Label.new()
	_title_label.text = tr("LB_TITLE")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 32)
	_title_label.add_theme_color_override("font_color", COL_ACCENT)
	top_bar.add_child(_title_label)

	_auth_btn = Button.new()
	_auth_btn.custom_minimum_size = Vector2(170, 44)
	_auth_btn.add_theme_font_size_override("font_size", 18)
	_auth_btn.pressed.connect(_on_auth_button_pressed)
	top_bar.add_child(_auth_btn)
	_update_auth_button_text()

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.visible = false
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", COL_BORDER)
	_main_box.add_child(_status_label)

	# Steuerungs-Karte: Spielauswahl + Schwierigkeit
	var filter_card := PanelContainer.new()
	filter_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_card.add_theme_stylebox_override(
		"panel",
		_make_stylebox(COL_PANEL, COL_BORDER, 2, 12, 12, 10)
	)
	_main_box.add_child(filter_card)

	var filter_box := VBoxContainer.new()
	filter_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_box.add_theme_constant_override("separation", 8)
	filter_card.add_child(filter_box)

	var picker_center := CenterContainer.new()
	picker_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_box.add_child(picker_center)

	_game_picker_btn = Button.new()
	_game_picker_btn.custom_minimum_size = Vector2(300, 46)
	_game_picker_btn.add_theme_font_size_override("font_size", 21)
	_game_picker_btn.pressed.connect(_on_game_picker_button_pressed)
	_style_button(_game_picker_btn, COL_PANEL_ALT, COL_BORDER, COL_TEXT)
	picker_center.add_child(_game_picker_btn)

	# Aufklappbare Spieleliste
	_game_list_panel = PanelContainer.new()
	_game_list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_list_panel.visible = false
	_game_list_panel.add_theme_stylebox_override(
		"panel",
		_make_stylebox(Color(0.06, 0.08, 0.14, 0.99), COL_ACCENT, 2, 10, 8, 8)
	)
	filter_box.add_child(_game_list_panel)

	var game_grid := GridContainer.new()
	game_grid.columns = 2
	game_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game_grid.add_theme_constant_override("h_separation", 8)
	game_grid.add_theme_constant_override("v_separation", 6)
	_game_list_panel.add_child(game_grid)

	for g_idx: int in range(GAMES.size()):
		var g_entry: Dictionary = GAMES[g_idx]
		var g_btn := Button.new()
		g_btn.text = str(g_entry.get("label", tr("LB_GAME_FALLBACK")))
		g_btn.custom_minimum_size = Vector2(0, 42)
		g_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_btn.add_theme_font_size_override("font_size", 18)
		g_btn.pressed.connect(_on_game_option_selected.bind(g_idx))
		_style_button(g_btn, COL_PANEL_ALT, COL_BORDER_SOFT, COL_TEXT, COL_SELF_BG, COL_PANEL_ALT, 8)
		game_grid.add_child(g_btn)
		_game_option_buttons.append(g_btn)

	# 3 Schwierigkeiten
	var tabs_row := HBoxContainer.new()
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_row.add_theme_constant_override("separation", 10)
	filter_box.add_child(tabs_row)

	for i: int in range(DIFF_KEYS.size()):
		var btn := Button.new()
		btn.text = tr(DIFF_KEYS[i])
		btn.custom_minimum_size = Vector2(120, 42)
		btn.add_theme_font_size_override("font_size", 19)
		btn.pressed.connect(_on_diff_button_pressed.bind(i))
		_style_button(btn, COL_PANEL_ALT, COL_BORDER_SOFT, COL_MUTED, COL_SELF_BG, COL_PANEL_ALT, 9)
		tabs_row.add_child(btn)
		_diff_buttons.append(btn)

	# 1. Top 5 Karte
	_top5_card = PanelContainer.new()
	_top5_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top5_card.add_theme_stylebox_override(
		"panel",
		_make_stylebox(COL_PANEL, COL_BORDER_SOFT, 1, 12, 12, 12)
	)
	_main_box.add_child(_top5_card)

	var top5_box := VBoxContainer.new()
	top5_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top5_box.add_theme_constant_override("separation", 8)
	_top5_card.add_child(top5_box)

	_top5_title_label = Label.new()
	_top5_title_label.text = tr("LB_TOP_5")
	_top5_title_label.add_theme_font_size_override("font_size", 18)
	_top5_title_label.add_theme_color_override("font_color", COL_ACCENT)
	top5_box.add_child(_top5_title_label)

	_top5_container = VBoxContainer.new()
	_top5_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top5_container.add_theme_constant_override("separation", 7)
	top5_box.add_child(_top5_container)

	# 2. Eigener Platz, eigener Name und eigene Punkte (immer sichtbar)
	_self_panel = PanelContainer.new()
	_self_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_self_panel.custom_minimum_size = Vector2(0, 78)
	_self_panel.add_theme_stylebox_override(
		"panel",
		_make_stylebox(COL_SELF_BG, COL_BORDER, 2, 12, 14, 12)
	)
	_main_box.add_child(_self_panel)

	var self_outer := VBoxContainer.new()
	self_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	self_outer.add_theme_constant_override("separation", 4)
	_self_panel.add_child(self_outer)

	_self_caption_label = Label.new()
	_self_caption_label.text = tr("LB_YOUR_RANK")
	_self_caption_label.add_theme_font_size_override("font_size", 13)
	_self_caption_label.add_theme_color_override("font_color", COL_BORDER)
	self_outer.add_child(_self_caption_label)

	var self_row := HBoxContainer.new()
	self_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	self_row.add_theme_constant_override("separation", 12)
	self_outer.add_child(self_row)

	_self_rank_label = Label.new()
	_self_rank_label.text = "#1"
	_self_rank_label.custom_minimum_size = Vector2(92, 0)
	_self_rank_label.add_theme_font_size_override("font_size", 26)
	_self_rank_label.add_theme_color_override("font_color", COL_ACCENT)
	self_row.add_child(_self_rank_label)

	_self_name_label = Label.new()
	_self_name_label.text = _default_player_name()
	_self_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_self_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_self_name_label.add_theme_font_size_override("font_size", 28)
	_self_name_label.add_theme_color_override("font_color", COL_TEXT)
	self_row.add_child(_self_name_label)

	_self_score_label = Label.new()
	_self_score_label.text = "0"
	_self_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_self_score_label.add_theme_font_size_override("font_size", 26)
	_self_score_label.add_theme_color_override("font_color", COL_ACCENT)
	self_row.add_child(_self_score_label)

	# 3. Scrollbare Rangliste bis Platz 1000
	_list_card = PanelContainer.new()
	_list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_card.add_theme_stylebox_override(
		"panel",
		_make_stylebox(COL_PANEL, COL_BORDER_SOFT, 1, 12, 12, 12)
	)
	_main_box.add_child(_list_card)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	_list_card.add_child(list_box)

	_list_header_label = Label.new()
	_list_header_label.text = tr("LB_OVERALL_LEADERBOARD")
	_list_header_label.add_theme_font_size_override("font_size", 16)
	_list_header_label.add_theme_color_override("font_color", COL_MUTED)
	list_box.add_child(_list_header_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_box.add_child(scroll)

	_entries_container = VBoxContainer.new()
	_entries_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries_container.add_theme_constant_override("separation", 8)
	scroll.add_child(_entries_container)

	_back_button = Button.new()
	_back_button.text = tr("LB_BACK_BTN")
	_back_button.custom_minimum_size = Vector2(200, 48)
	_back_button.add_theme_font_size_override("font_size", 20)
	_back_button.pressed.connect(_on_back_pressed)
	_style_button(_back_button, COL_PANEL_ALT, COL_BORDER, COL_TEXT)
	_main_box.add_child(_back_button)


func _layout_rangliste() -> void:
	if not is_inside_tree() or not is_instance_valid(_margin_container):
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	var sc: float = _ui_scale()
	var portrait: bool = vp.y > vp.x

	# Immer Vollbild mit angepassten Rändern
	_margin_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin_container.offset_left = 0.0
	_margin_container.offset_top = 0.0
	_margin_container.offset_right = 0.0
	_margin_container.offset_bottom = 0.0

	var pad_h: int = int(round((16.0 if portrait else 20.0) * sc))
	var pad_v: int = int(round((14.0 if portrait else 10.0) * sc))
	_margin_container.add_theme_constant_override("margin_left", pad_h)
	_margin_container.add_theme_constant_override("margin_right", pad_h)
	_margin_container.add_theme_constant_override("margin_top", pad_v)
	_margin_container.add_theme_constant_override("margin_bottom", pad_v)

	if _main_box != null:
		_main_box.add_theme_constant_override("separation", int(round((12.0 if portrait else 8.0) * sc)))
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", int(round((34.0 if portrait else 28.0) * sc)))
	if _auth_btn != null:
		_auth_btn.custom_minimum_size = Vector2(180.0 * sc, 46.0 * sc)
		_auth_btn.add_theme_font_size_override("font_size", int(round(19.0 * sc)))
	if _game_picker_btn != null:
		_game_picker_btn.custom_minimum_size = Vector2(300.0 * sc, 50.0 * sc)
		_game_picker_btn.add_theme_font_size_override("font_size", int(round(22.0 * sc)))
	for btn: Button in _diff_buttons:
		btn.custom_minimum_size = Vector2(124.0 * sc, 44.0 * sc)
		btn.add_theme_font_size_override("font_size", int(round(20.0 * sc)))
	if _top5_title_label != null:
		_top5_title_label.add_theme_font_size_override("font_size", int(round(19.0 * sc)))
	if _top5_container != null:
		_top5_container.add_theme_constant_override("separation", int(round(8.0 * sc)))
	if _self_panel != null:
		_self_panel.custom_minimum_size = Vector2(0.0, 84.0 * sc)
	if _self_caption_label != null:
		_self_caption_label.add_theme_font_size_override("font_size", int(round(14.0 * sc)))
	if _self_rank_label != null:
		_self_rank_label.custom_minimum_size = Vector2(96.0 * sc, 0.0)
		_self_rank_label.add_theme_font_size_override("font_size", int(round(27.0 * sc)))
	if _self_name_label != null:
		_self_name_label.add_theme_font_size_override("font_size", int(round(30.0 * sc)))
	if _self_score_label != null:
		_self_score_label.add_theme_font_size_override("font_size", int(round(27.0 * sc)))
	if _list_header_label != null:
		_list_header_label.add_theme_font_size_override("font_size", int(round(17.0 * sc)))
	if _entries_container != null:
		_entries_container.add_theme_constant_override("separation", int(round(8.0 * sc)))
	if _back_button != null:
		_back_button.custom_minimum_size = Vector2(220.0 * sc, 52.0 * sc)
		_back_button.add_theme_font_size_override("font_size", int(round(21.0 * sc)))

	_refresh_entries_from_cache()

	if is_instance_valid(_login_popup) and _login_popup.visible:
		_ensure_login_back_button()


func _refresh_game_option_styles() -> void:
	for idx: int in range(_game_option_buttons.size()):
		var is_sel := (idx == selected_game)
		_style_button(
			_game_option_buttons[idx],
			COL_SELF_BG if is_sel else COL_PANEL_ALT,
			COL_ACCENT if is_sel else COL_BORDER_SOFT,
			COL_ACCENT if is_sel else COL_TEXT,
			COL_SELF_BG,
			COL_PANEL_ALT,
			8
		)


func _set_game_picker_open(open: bool) -> void:
	_game_picker_open = open
	if _game_list_panel != null:
		_game_list_panel.visible = _game_picker_open
	_update_game_picker_button_text()


func _update_game_picker_button_text() -> void:
	if _game_picker_btn == null:
		return
	var arrow: String = "▲" if _game_picker_open else "▼"
	_game_picker_btn.text = "%s   %s" % [_current_game_label(), arrow]


func _on_game_picker_button_pressed() -> void:
	_spiele_klick()
	_set_game_picker_open(not _game_picker_open)


func _on_game_option_selected(game_idx: int) -> void:
	_spiele_klick()
	_select_game(game_idx, true)
	_set_game_picker_open(false)


func _select_game(game_idx: int, request_remote: bool) -> void:
	if not is_inside_tree():
		return
	selected_game = clampi(game_idx, 0, maxi(0, GAMES.size() - 1))
	_update_game_picker_button_text()
	_refresh_game_option_styles()
	_refresh_entries_from_cache()

	var hm: Node = _get_highscore_manager()
	if hm != null and request_remote and hm.has_method("fetch_global_leaderboard"):
		hm.call("fetch_global_leaderboard", selected_diff, _current_game_key())


func _on_diff_button_pressed(diff_idx: int) -> void:
	_spiele_klick()
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_method("set_difficulty"):
		overlay.call("set_difficulty", diff_idx, true)
	_select_difficulty(diff_idx, true)


func _on_overlay_difficulty_changed(level: int) -> void:
	_select_difficulty(level, false)


func _select_difficulty(diff_idx: int, request_remote: bool) -> void:
	if not is_inside_tree():
		return
	selected_diff = clampi(diff_idx, 0, DIFF_KEYS.size() - 1)
	for i: int in range(_diff_buttons.size()):
		_diff_buttons[i].disabled = (i == selected_diff)

	_refresh_entries_from_cache()

	var hm: Node = _get_highscore_manager()
	if hm != null and request_remote and hm.has_method("fetch_global_leaderboard"):
		hm.call("fetch_global_leaderboard", selected_diff, _current_game_key())


func _refresh_entries_from_cache() -> void:
	if not is_inside_tree():
		return
	var hm: Node = _get_highscore_manager()
	var fallback_name := _default_player_name()
	if hm == null:
		_render_all([], 0, fallback_name, "")
		return

	var g_key: String = _current_game_key()
	var entries: Array = []
	if hm.has_method("get_cached_leaderboard"):
		var cached: Variant = hm.call("get_cached_leaderboard", selected_diff, g_key)
		if cached is Array:
			entries = cached

	var local_best: int = 0
	if hm.has_method("get_local_best"):
		local_best = int(hm.call("get_local_best", selected_diff, g_key))

	var my_name: String = str(hm.get("player_name")) if "player_name" in hm else fallback_name
	if my_name.strip_edges().is_empty():
		my_name = fallback_name

	var my_id: String = str(hm.get("player_id")) if "player_id" in hm else ""
	_render_all(entries, local_best, my_name, my_id)


func _on_leaderboard_updated(game_key: String, diff_idx: int, entries: Array) -> void:
	if not is_inside_tree():
		return
	if game_key.strip_edges().to_lower() != _current_game_key():
		return
	if diff_idx != selected_diff:
		return

	var fallback_name := _default_player_name()
	var hm: Node = _get_highscore_manager()
	var local_best: int = 0
	var my_name: String = fallback_name
	var my_id: String = ""
	if hm != null:
		if hm.has_method("get_local_best"):
			local_best = int(hm.call("get_local_best", selected_diff, _current_game_key()))
		if "player_name" in hm and not str(hm.get("player_name")).strip_edges().is_empty():
			my_name = str(hm.get("player_name")).strip_edges()
		if "player_id" in hm:
			my_id = str(hm.get("player_id")).strip_edges()

	_render_all(entries, local_best, my_name, my_id)


func _render_all(entries: Array, local_best: int, my_name: String, my_id: String) -> void:
	if not is_inside_tree():
		return
	var fallback_name := _default_player_name()
	var display_entries: Array = entries.duplicate()
	var found_rank: int = -1
	var my_score: int = local_best

	for i: int in range(display_entries.size()):
		if display_entries[i] is Dictionary:
			var row_dict: Dictionary = display_entries[i]
			var row_uid: String = str(row_dict.get("user_id", "")).strip_edges()
			var row_uname: String = str(row_dict.get("username", row_dict.get("player_name", ""))).strip_edges()
			var is_me: bool = false
			if not my_id.is_empty() and not row_uid.is_empty():
				is_me = (row_uid == my_id)
			elif not my_name.is_empty() and row_uname.to_lower() == my_name.to_lower():
				is_me = true

			if is_me:
				found_rank = i + 1
				my_score = maxi(my_score, int(row_dict.get("score", 0)))
				break

	if found_rank < 0 and display_entries.is_empty() and my_score > 0:
		display_entries.append({
			"username": my_name,
			"player_name": my_name,
			"score": my_score,
			"user_id": my_id,
			"game": _current_game_key()
		})
		found_rank = 1

	var limited_count: int = mini(display_entries.size(), MAX_RANK_ENTRIES)

	# 1. Top 5 oben
	for child: Node in _top5_container.get_children():
		child.queue_free()

	for i: int in range(5):
		var rank_num: int = i + 1
		var p_name: String = "–"
		var p_score_text: String = "–"

		if i < limited_count and display_entries[i] is Dictionary:
			var d: Dictionary = display_entries[i]
			p_name = str(d.get("username", d.get("player_name", fallback_name)))
			p_score_text = str(int(d.get("score", 0)))

		_top5_container.add_child(_make_row(rank_num, p_name, p_score_text, true, false))

	# 2. Eigener Platz, eigener Name und eigene Punkte (bleibt immer sichtbar)
	_self_rank_label.text = "#%d" % found_rank if found_rank > 0 else "#–"
	_self_name_label.text = my_name
	_self_score_label.text = str(my_score)

	# 3. Scrollbare Liste bis 1000
	for child: Node in _entries_container.get_children():
		child.queue_free()

	if limited_count == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = tr("LB_NO_ENTRIES")
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", int(round(20.0 * _ui_scale())))
		empty_lbl.add_theme_color_override("font_color", COL_MUTED)
		_entries_container.add_child(empty_lbl)
		return

	for i: int in range(limited_count):
		var item_var: Variant = display_entries[i]
		if item_var is Dictionary:
			var item: Dictionary = item_var
			var p_name: String = str(item.get("username", item.get("player_name", fallback_name)))
			var p_score: int = int(item.get("score", 0))
			var row_uid: String = str(item.get("user_id", "")).strip_edges()
			var is_me: bool = false
			if not my_id.is_empty() and not row_uid.is_empty():
				is_me = (row_uid == my_id)
			elif not my_name.is_empty() and p_name.strip_edges().to_lower() == my_name.to_lower():
				is_me = true

			_entries_container.add_child(_make_row(i + 1, p_name, str(p_score), false, is_me))


func _make_row(
	rank_num: int,
	p_name: String,
	score_text: String,
	compact: bool,
	is_self: bool
) -> PanelContainer:
	var sc: float = _ui_scale()
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Höhere Boxen für deutlich größere Namen
	var min_h: float = (52.0 if compact else 60.0) * sc
	var pad_v: int = int(round((10.0 if compact else 13.0) * sc))
	card.custom_minimum_size = Vector2(0.0, min_h)

	var fill: Color = COL_SELF_BG if is_self else (COL_PANEL_ALT if compact else Color(0.10, 0.13, 0.21, 0.92))
	var border: Color = COL_ACCENT if is_self else (_rank_color(rank_num) if rank_num <= 3 else COL_BORDER_SOFT)
	var border_w: int = 2 if (is_self or rank_num <= 3) else 1

	card.add_theme_stylebox_override(
		"panel",
		_make_stylebox(fill, border, border_w, 10, int(round(14.0 * sc)), pad_v)
	)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(12.0 * sc)))
	card.add_child(row)

	var rank_size: int = int(round((22.0 if compact else 24.0) * sc))
	var name_size: int = int(round((26.0 if compact else 28.0) * sc))
	var score_size: int = int(round((23.0 if compact else 25.0) * sc))
	var r_col: Color = _rank_color(rank_num)

	var rank_lbl := Label.new()
	rank_lbl.text = _rank_badge_text(rank_num) if rank_num <= 3 else "#%d" % rank_num
	rank_lbl.custom_minimum_size = Vector2(96.0 * sc, 0.0)
	rank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_lbl.add_theme_font_size_override("font_size", rank_size)
	rank_lbl.add_theme_color_override("font_color", r_col)
	row.add_child(rank_lbl)

	var name_lbl := Label.new()
	name_lbl.text = tr("LB_YOU_SUFFIX") % p_name if is_self else p_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_font_size_override("font_size", name_size)
	name_lbl.add_theme_color_override("font_color", COL_ACCENT if is_self else COL_TEXT)
	row.add_child(name_lbl)

	var score_lbl := Label.new()
	score_lbl.text = score_text
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_lbl.add_theme_font_size_override("font_size", score_size)
	score_lbl.add_theme_color_override("font_color", COL_ACCENT if rank_num == 1 or is_self else COL_TEXT)
	row.add_child(score_lbl)

	return card


func _on_back_pressed() -> void:
	_spiele_klick()
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_method("quit_to_menu"):
		overlay.call("quit_to_menu")
	elif is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file("res://Hauptordner/main_menu.tscn")

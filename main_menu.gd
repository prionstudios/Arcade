extends Control

const SNAKE_SCENE = "res://Hauptordner/Einzelne Games/snake.tscn"
const PONG_SCENE = "res://Hauptordner/Einzelne Games/pong.tscn"
const BREAKOUT_SCENE = "res://Hauptordner/Einzelne Games/breakout.tscn"
const SHOOTER_SCENE = "res://Hauptordner/Einzelne Games/shooter.tscn"
const TANK_SCENE = "res://Hauptordner/Einzelne Games/TankBattle/tank_menue.tscn"
const TOWER_SCENE = "res://Hauptordner/Einzelne Games/tower_defense.tscn"
const GRAVITY_SURGE_SCENE = "res://Hauptordner/Einzelne Games/Gravity Surge.tscn"
const RANGLISTE_SCENE = "res://Hauptordner/rangliste.tscn"
const LOGIN_UI_SCENE = "res://Hauptordner/login_ui.tscn"
const PERSISTENT_MUSIC_NODE_NAME := "_PersistentMenuMusicPlayer"


const COL_BG_TOP := Color(0.03, 0.04, 0.09, 1.0)
const COL_BG_BOT := Color(0.09, 0.05, 0.19, 1.0)
const COL_BORDER := Color(0.26, 0.90, 1.0, 0.72)
const COL_BORDER_SOFT := Color(0.26, 0.90, 1.0, 0.22)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_NEON := Color(0.26, 0.90, 1.0, 1.0)
const COL_TEXT := Color(0.96, 0.98, 1.0, 1.0)
const COL_BTN := Color(0.09, 0.12, 0.22, 0.94)
const COL_BTN_HOVER := Color(0.15, 0.21, 0.35, 0.98)
const COL_BTN_PRESSED := Color(0.18, 0.26, 0.42, 1.0)

var _sterne_schicht: _MenueSterne
var _zeit: float = 0.0
var _normal_style: StyleBoxFlat
var _hover_style: StyleBoxFlat
var _pressed_style: StyleBoxFlat
var _ranglisten_button: Button = null
var _raw_button_texts: Dictionary = {}
var _raw_label_texts: Dictionary = {}

var _musik_spieler: AudioStreamPlayer
var _klick_spieler: AudioStreamPlayer
var _musik_stream: AudioStreamWAV
var _klick_stream: AudioStreamWAV


func _ready() -> void:
	print("Hauptmenü gestartet")
	visible = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_erstelle_audio()
	_verbinde_overlay_audio()
	_verbinde_overlay_sprache()
	_init_styles()

	_sterne_schicht = _MenueSterne.new()
	_sterne_schicht.menue = self
	_sterne_schicht.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sterne_schicht.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sterne_schicht)
	move_child(_sterne_schicht, 0)

	if has_node("Background"):
		var bg := get_node("Background")
		if bg is CanvasItem:
			bg.visible = false
		if bg is Control:
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if has_node("Title"):
		var title := get_node("Title")
		if title is CanvasItem:
			title.visible = true
		if title is Label:
			if title.text.strip_edges().is_empty():
				title.text = "ARCADE HUB"
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			title.add_theme_color_override("font_color", COL_ACCENT)
			title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
			title.add_theme_constant_override("shadow_offset_x", 0)
			title.add_theme_constant_override("shadow_offset_y", 3)
			title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_setup_ranglisten_button()

	if has_node("GameList"):
		var list := get_node("GameList")
		if list is CanvasItem:
			list.visible = true
		for child in list.get_children():
			if child == _ranglisten_button:
				continue
			if child is CanvasItem:
				child.visible = true
			if child is Button:
				_raw_button_texts[child.get_instance_id()] = child.text
				_style_knopf_basis(child)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_menue):
		vp.size_changed.connect(_layout_menue)
	_musik_synchronisieren()
	refresh_translations()
	_layout_menue()

	if has_node("/root/AdManager"):
		AdsManager.on_returned_to_main_menu()


# ===================== ÜBERSETZUNG & GAMEOVERLAY =====================
func _t(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _verbinde_overlay_sprache() -> void:
	var ov := _overlay()
	if ov != null and ov.has_signal("language_changed"):
		if not ov.language_changed.is_connected(_on_overlay_sprache_geaendert):
			ov.language_changed.connect(_on_overlay_sprache_geaendert)


func _on_overlay_sprache_geaendert(_locale_code: String) -> void:
	refresh_translations()


func _uebersetze_spiel_button(btn: Button) -> String:
	var id := btn.get_instance_id()
	if not _raw_button_texts.has(id):
		_raw_button_texts[id] = btn.text
	var orig: String = str(_raw_button_texts.get(id, btn.text))
	if orig.strip_edges().is_empty():
		return orig

	var direct := tr(orig)
	if not direct.is_empty() and direct != orig:
		return direct

	match orig.strip_edges().to_lower():
		"snake":
			return _t("GAME_SNAKE", "Snake")
		"pong":
			return _t("GAME_PONG", "Pong")
		"breakout":
			return _t("GAME_BREAKOUT", "Breakout")
		"shooter", "space shooter":
			return _t("GAME_SHOOTER", "Shooter")
		"tank battle", "tank", "panzer":
			return _t("GAME_TANK_BATTLE", "Tank Battle")
		"tower defense", "tower":
			return _t("GAME_TOWER_DEFENSE", "Tower Defense")
		"gravity surge":
			return _t("GAME_GRAVITY_SURGE", "Gravity Surge")
		"login", "account":
			return _t("MAIN_BTN_LOGIN", "Login")
		"zurück", "zurueck", "back":
			return _t("MAIN_BTN_BACK", "Zurück")
		_:
			return orig


func _translate_node_recursive(node: Node) -> void:
	if node == _ranglisten_button:
		return
	if node is Button:
		var btn := node as Button
		btn.text = _uebersetze_spiel_button(btn)
	elif node is Label and node.name != "Title":
		var lbl := node as Label
		var id := lbl.get_instance_id()
		if not _raw_label_texts.has(id):
			_raw_label_texts[id] = lbl.text
		var raw_key: String = str(_raw_label_texts.get(id, lbl.text)).strip_edges()
		if not raw_key.is_empty():
			var translated := tr(raw_key)
			if not translated.is_empty() and translated != raw_key:
				lbl.text = translated

	for child in node.get_children():
		_translate_node_recursive(child)


func refresh_translations() -> void:
	if has_node("Title"):
		var title := get_node("Title")
		if title is Label:
			if title.text.strip_edges().is_empty() or title.text.strip_edges() == "ARCADE HUB":
				title.text = _t("MAIN_TITLE", "ARCADE HUB")
			else:
				var mapped := tr(title.text)
				if not mapped.is_empty() and mapped != title.text:
					title.text = mapped

	if is_instance_valid(_ranglisten_button):
		_ranglisten_button.text = _t("MAIN_BTN_LEADERBOARD", "Rangliste")

	if has_node("GameList"):
		var list := get_node("GameList")
		_translate_node_recursive(list)

	var back_node: Node = find_child("BackButton", true, false)
	if back_node == null:
		back_node = find_child("ZurueckButton", true, false)
	if back_node is Button:
		(back_node as Button).text = _t("MAIN_BTN_BACK", "Zurück")


func _setup_ranglisten_button() -> void:
	var found: Node = find_child("RanglistenButton", true, false)
	if found is Button:
		_ranglisten_button = found as Button
		var current_parent: Node = _ranglisten_button.get_parent()
		if current_parent != null and current_parent != self:
			current_parent.remove_child(_ranglisten_button)
			add_child(_ranglisten_button)
	else:
		_ranglisten_button = Button.new()
		_ranglisten_button.name = "RanglistenButton"
		_ranglisten_button.text = _t("MAIN_BTN_LEADERBOARD", "Rangliste")
		add_child(_ranglisten_button)

	if _ranglisten_button.text.strip_edges().is_empty():
		_ranglisten_button.text = _t("MAIN_BTN_LEADERBOARD", "Rangliste")
	_ranglisten_button.visible = true
	_style_knopf_basis(_ranglisten_button)
	if not _ranglisten_button.pressed.is_connected(_on_ranglisten_button_pressed):
		_ranglisten_button.pressed.connect(_on_ranglisten_button_pressed)


# ===================== AUDIO =====================
func _overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _verbinde_overlay_audio() -> void:
	var ov := _overlay()
	if ov == null:
		return
	if ov.has_signal("music_volume_changed") and not ov.music_volume_changed.is_connected(_on_overlay_audio_geaendert):
		ov.music_volume_changed.connect(_on_overlay_audio_geaendert)
	if ov.has_signal("sfx_volume_changed") and not ov.sfx_volume_changed.is_connected(_on_overlay_audio_geaendert):
		ov.sfx_volume_changed.connect(_on_overlay_audio_geaendert)
	if ov.has_signal("sound_changed") and not ov.sound_changed.is_connected(_on_overlay_sound_geaendert):
		ov.sound_changed.connect(_on_overlay_sound_geaendert)
	_lautstaerken_anwenden()


func _on_overlay_audio_geaendert(_vol: int) -> void:
	_lautstaerken_anwenden()
	_musik_synchronisieren()


func _on_overlay_sound_geaendert(_aktiv: bool) -> void:
	_lautstaerken_anwenden()
	_musik_synchronisieren()


func _musik_vol_0_100() -> int:
	var ov := _overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "music_volume" in ov:
			return clampi(int(ov.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var ov := _overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "sfx_volume" in ov:
			return clampi(int(ov.sfx_volume), 0, 100)
	return 80


func _vol_zu_db(vol: int, basis_skala: float) -> float:
	var ov := _overlay()
	if ov != null and ov.has_method("volume_to_db"):
		return float(ov.volume_to_db(vol, basis_skala))
	var g := clampi(vol, 0, 100)
	if g <= 0 or basis_skala <= 0.0:
		return -80.0
	return linear_to_db(maxf((float(g) / 100.0) * basis_skala, 0.0001))


func _lautstaerken_anwenden() -> void:
	var m_vol := _musik_vol_0_100()
	var s_vol := _sfx_vol_0_100()

	if is_instance_valid(_musik_spieler):
		if m_vol <= 0:
			_musik_spieler.volume_db = -80.0
			if _musik_spieler.playing:
				_musik_spieler.stop()
		else:
			_musik_spieler.volume_db = _vol_zu_db(m_vol, 0.22)

	if is_instance_valid(_klick_spieler):
		if s_vol <= 0:
			_klick_spieler.volume_db = -80.0
			if _klick_spieler.playing:
				_klick_spieler.stop()
		else:
			_klick_spieler.volume_db = _vol_zu_db(s_vol, 0.45)


func _erstelle_audio() -> void:
	_klick_stream = _baue_klick_stream()
	_klick_spieler = AudioStreamPlayer.new()
	_klick_spieler.stream = _klick_stream
	add_child(_klick_spieler)

	_musik_stream = _baue_musik_loop()
	var existing: Node = get_tree().root.find_child(PERSISTENT_MUSIC_NODE_NAME, true, false)
	if existing is AudioStreamPlayer:
		_musik_spieler = existing as AudioStreamPlayer
		_musik_spieler.process_mode = Node.PROCESS_MODE_ALWAYS
		if not _musik_spieler.finished.is_connected(_on_musik_beendet):
			_musik_spieler.finished.connect(_on_musik_beendet)
	else:
		_musik_spieler = AudioStreamPlayer.new()
		_musik_spieler.name = PERSISTENT_MUSIC_NODE_NAME
		_musik_spieler.stream = _musik_stream
		_musik_spieler.process_mode = Node.PROCESS_MODE_ALWAYS
		_musik_spieler.finished.connect(_on_musik_beendet)
		add_child(_musik_spieler)

	_lautstaerken_anwenden()


func _on_musik_beendet() -> void:
	if not is_inside_tree() or not is_instance_valid(_musik_spieler):
		return
	if _musik_vol_0_100() <= 0:
		return
	if _musik_spieler.stream == null and _musik_stream != null:
		_musik_spieler.stream = _musik_stream
	if _musik_spieler.stream != null:
		_musik_spieler.play()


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


func _baue_musik_loop() -> AudioStreamWAV:
	var mix_rate := 22050
	var bpm := 104.0
	var beat_dur := 60.0 / bpm
	var beats := 32
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_seq := [110.0, 110.0, 130.81, 146.83, 164.81, 146.83, 130.81, 98.0]
	var arp_seq := [440.0, 523.25, 659.25, 587.33, 523.25, 440.0, 392.0, 440.0]
	var akkorde := [
		[220.0, 261.63, 329.63],
		[196.0, 246.94, 293.66],
		[174.61, 220.0, 261.63],
		[164.81, 246.94, 329.63],
	]

	var p_bass := 0.0
	var p_arp := 0.0
	var p_c1 := 0.0
	var p_c2 := 0.0
	var p_c3 := 0.0

	for i in samples:
		var t := float(i) / float(mix_rate)
		var beat_pos := t / beat_dur
		var step := int(beat_pos * 2.0) % 8
		var frac := fposmod(beat_pos * 2.0, 1.0)
		var ak_idx := int(beat_pos / 8.0) % 4
		var ch: Array = akkorde[ak_idx]

		p_bass += TAU * float(bass_seq[step]) / float(mix_rate)
		p_arp += TAU * float(arp_seq[step]) / float(mix_rate)
		p_c1 += TAU * float(ch[0]) / float(mix_rate)
		p_c2 += TAU * float(ch[1]) / float(mix_rate)
		p_c3 += TAU * float(ch[2]) / float(mix_rate)

		var env := 1.0 - frac * 0.70
		var pad := (sin(p_c1) + sin(p_c2) * 0.65 + sin(p_c3) * 0.45) * 0.065
		var bass := sin(p_bass) * env * 0.115
		var arp := sin(p_arp) * env * 0.055

		var mix := clampf(pad + bass + arp, -0.85, 0.85)
		pcm.encode_s16(i * 2, int(mix * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _musik_synchronisieren() -> void:
	_lautstaerken_anwenden()
	if not is_inside_tree() or not is_instance_valid(_musik_spieler):
		return
	if _musik_vol_0_100() <= 0:
		if _musik_spieler.playing:
			_musik_spieler.stop()
		return
	if _musik_spieler.stream == null and _musik_stream != null:
		_musik_spieler.stream = _musik_stream
	if not _musik_spieler.playing:
		_musik_spieler.play()


func _spiele_klick() -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0:
		return
	if is_instance_valid(_klick_spieler):
		if _klick_spieler.stream == null and _klick_stream != null:
			_klick_spieler.stream = _klick_stream
		_klick_spieler.play()


# ===================== DESIGN & LAYOUT =====================
func _init_styles() -> void:
	_normal_style = StyleBoxFlat.new()
	_normal_style.bg_color = COL_BTN
	_normal_style.border_color = COL_BORDER
	_normal_style.set_border_width_all(2)
	_normal_style.set_corner_radius_all(12)
	_normal_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_normal_style.shadow_size = 6
	_normal_style.shadow_offset = Vector2(0, 3)

	_hover_style = StyleBoxFlat.new()
	_hover_style.bg_color = COL_BTN_HOVER
	_hover_style.border_color = COL_ACCENT
	_hover_style.set_border_width_all(2)
	_hover_style.set_corner_radius_all(12)
	_hover_style.shadow_color = Color(1.0, 0.82, 0.25, 0.22)
	_hover_style.shadow_size = 10
	_hover_style.shadow_offset = Vector2(0, 4)

	_pressed_style = StyleBoxFlat.new()
	_pressed_style.bg_color = COL_BTN_PRESSED
	_pressed_style.border_color = COL_NEON
	_pressed_style.set_border_width_all(2)
	_pressed_style.set_corner_radius_all(12)


func _style_knopf_basis(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_ACCENT)
	btn.add_theme_color_override("font_pressed_color", COL_NEON)
	btn.add_theme_stylebox_override("normal", _normal_style)
	btn.add_theme_stylebox_override("hover", _hover_style)
	btn.add_theme_stylebox_override("pressed", _pressed_style)
	btn.add_theme_stylebox_override("focus", _hover_style)


func _layout_menue() -> void:
	if not is_inside_tree():
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	var landscape: bool = vp.x > vp.y

	var btn_w: float
	var btn_h: float
	var btn_font: int
	var sep: int
	var title_font: int
	var title_top: float

	if landscape:
		title_font = clampi(int(vp.y * 0.085), 28, 42)
		title_top = 14.0
		sep = 7
		btn_w = clampf(vp.x * 0.44, 290.0, 540.0)
		btn_h = clampf(vp.y * 0.088, 38.0, 48.0)
		btn_font = clampi(int(btn_h * 0.48), 18, 24)
	else:
		title_font = clampi(int(vp.x * 0.102), 40, 58)
		title_top = maxf(76.0, vp.y * 0.10)
		sep = 14
		btn_w = clampf(vp.x * 0.86, 290.0, 640.0)
		btn_h = clampf(vp.y * 0.064, 60.0, 78.0)
		btn_font = clampi(int(btn_h * 0.46), 24, 34)

	if has_node("Title"):
		var title := get_node("Title")
		if title is Label:
			title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			title.offset_top = title_top
			title.offset_bottom = title_top + float(title_font) + 24.0
			title.add_theme_font_size_override("font_size", title_font)

	var header_bottom: float = title_top + float(title_font) + (28.0 if landscape else 46.0)
	var rank_h: float = 0.0
	if is_instance_valid(_ranglisten_button):
		var rank_w: float = clampf(vp.x * (0.20 if landscape else 0.62), 130.0, 380.0)
		rank_h = clampf(btn_h * (0.92 if landscape else 0.96), 38.0, 64.0)
		var rank_font: int = clampi(int(rank_h * 0.46), 16, 28)
		_ranglisten_button.custom_minimum_size = Vector2(rank_w, rank_h)
		_ranglisten_button.size = Vector2(rank_w, rank_h)
		_ranglisten_button.add_theme_font_size_override("font_size", rank_font)
		if landscape:
			_ranglisten_button.position = Vector2(vp.x - rank_w - 24.0, header_bottom)
		else:
			_ranglisten_button.position = Vector2((vp.x - rank_w) * 0.5, header_bottom)

	var back_node: Node = find_child("BackButton", true, false)
	if back_node == null:
		back_node = find_child("ZurueckButton", true, false)

	if has_node("GameList"):
		var list := get_node("GameList")
		if list is BoxContainer:
			list.add_theme_constant_override("separation", sep)
		for child in list.get_children():
			if child == _ranglisten_button or child == back_node:
				continue
			if child is Button:
				child.custom_minimum_size = Vector2(btn_w, btn_h)
				child.add_theme_font_size_override("font_size", btn_font)

		if list is Control:
			var list_ctrl: Control = list
			list_ctrl.reset_size()
			await get_tree().process_frame
			if is_inside_tree() and is_instance_valid(list_ctrl):
				var vp_now: Vector2 = get_viewport_rect().size
				var pos_x: float = (vp_now.x - list_ctrl.size.x) * 0.5
				var list_y: float = 0.0
				if landscape:
					var min_top_land: float = header_bottom + (rank_h + 14.0 if is_instance_valid(_ranglisten_button) else 12.0)
					var centered_y_land: float = (vp_now.y - list_ctrl.size.y) * 0.5
					list_y = maxf(min_top_land, centered_y_land)
				else:
					var min_top_port: float = header_bottom + (rank_h + 20.0 if is_instance_valid(_ranglisten_button) else 18.0)
					var centered_y_port: float = (vp_now.y - list_ctrl.size.y) * 0.53
					list_y = maxf(min_top_port, centered_y_port)
				list_ctrl.position = Vector2(pos_x, list_y)

				if not landscape and back_node is Button:
					var back_btn := back_node as Button
					var back_w := clampf(vp_now.x * 0.62, 220.0, 380.0)
					var back_h := clampf(btn_h * 0.90, 50.0, 62.0)
					back_btn.custom_minimum_size = Vector2(back_w, back_h)
					back_btn.size = Vector2(back_w, back_h)
					back_btn.add_theme_font_size_override("font_size", btn_font)
					var list_bottom: float = (list_ctrl.position.y + list_ctrl.size.y) if list_ctrl.visible else (header_bottom + rank_h)
					back_btn.position = Vector2((vp_now.x - back_w) * 0.5, list_bottom + 12.0)


func _process(delta: float) -> void:
	_zeit += delta
	if is_instance_valid(_sterne_schicht):
		_sterne_schicht.queue_redraw()


func _start_game(path: String, keep_menu_music: bool = false) -> void:
	_spiele_klick()
	print("Lade Szene: ", path)
	if path == "" or not ResourceLoader.exists(path):
		push_error("Szene nicht gefunden: '" + path + "'")
		return
	if is_instance_valid(_musik_spieler) and not keep_menu_music:
		if _musik_spieler.playing:
			_musik_spieler.stop()
		_musik_spieler.queue_free()
		_musik_spieler = null
	get_tree().change_scene_to_file(path)


func _on_snake_button_pressed() -> void:
	_start_game(SNAKE_SCENE)


func _on_pong_button_pressed() -> void:
	_start_game(PONG_SCENE)


func _on_breakout_button_pressed() -> void:
	_start_game(BREAKOUT_SCENE)


func _on_shooter_button_pressed() -> void:
	_start_game(SHOOTER_SCENE)


func _on_tank_button_pressed() -> void:
	print("Tank-Button gedrückt")
	_start_game(TANK_SCENE)


func _on_tower_defense_button_pressed() -> void:
	_start_game(TOWER_SCENE)


func _on_gravity_surge_button_pressed() -> void:
	_start_game(GRAVITY_SURGE_SCENE)


func _on_ranglisten_button_pressed() -> void:
	_start_game(RANGLISTE_SCENE, true)


func _on_login_button_pressed() -> void:
	_start_game(LOGIN_UI_SCENE, true)


class _MenueSterne extends Control:
	var menue = null

	func _draw() -> void:
		if menue == null:
			return
		var gr: Vector2 = size
		if gr.x <= 0.0 or gr.y <= 0.0:
			gr = get_viewport_rect().size
		var t: float = menue._zeit

		draw_polygon(
			PackedVector2Array([Vector2.ZERO, Vector2(gr.x, 0.0), gr, Vector2(0.0, gr.y)]),
			PackedColorArray([COL_BG_TOP, COL_BG_TOP, COL_BG_BOT, COL_BG_BOT])
		)

		var orb1_pos := Vector2(gr.x * 0.22 + sin(t * 0.35) * 45.0, gr.y * 0.28 + cos(t * 0.28) * 30.0)
		var orb2_pos := Vector2(gr.x * 0.78 + cos(t * 0.30) * 50.0, gr.y * 0.72 + sin(t * 0.25) * 35.0)
		draw_circle(orb1_pos, minf(gr.x, gr.y) * 0.34, Color(0.24, 0.88, 0.98, 0.055))
		draw_circle(orb2_pos, minf(gr.x, gr.y) * 0.38, Color(0.65, 0.30, 0.95, 0.06))

		for i in range(56):
			var layer: int = i % 3
			var spd_x: float = 4.0 + float(layer) * 3.2
			var spd_y: float = 2.0 + float(layer) * 2.0
			var sx: float = fmod(float(i) * 149.0 + t * spd_x, maxf(gr.x, 1.0))
			var sy: float = fmod(float(i) * 97.0 + t * spd_y, maxf(gr.y, 1.0))
			var alpha: float = 0.18 + 0.22 * sin(t * 2.4 + float(i) * 0.9)
			var r: float = 1.2 + float(layer) * 0.65
			draw_circle(Vector2(sx, sy), r, Color(0.88, 0.94, 1.0, alpha))

		var pad := 16.0
		var frame_r := Rect2(Vector2(pad, pad), gr - Vector2(pad * 2.0, pad * 2.0))
		draw_rect(frame_r, COL_BORDER_SOFT, false, 1.5)

		var corner_len := 22.0
		var corners := [
			[frame_r.position, Vector2(corner_len, 0.0), Vector2(0.0, corner_len)],
			[Vector2(frame_r.end.x, frame_r.position.y), Vector2(-corner_len, 0.0), Vector2(0.0, corner_len)],
			[Vector2(frame_r.position.x, frame_r.end.y), Vector2(corner_len, 0.0), Vector2(0.0, -corner_len)],
			[frame_r.end, Vector2(-corner_len, 0.0), Vector2(0.0, -corner_len)],
		]
		for c in corners:
			var origin: Vector2 = c[0]
			draw_line(origin, origin + c[1], COL_ACCENT, 2.5)
			draw_line(origin, origin + c[2], COL_ACCENT, 2.5)

		var line_y := minf(gr.y * 0.16, 125.0)
		draw_line(
			Vector2(gr.x * 0.20, line_y),
			Vector2(gr.x * 0.80, line_y),
			Color(1.0, 0.82, 0.25, 0.24),
			1.5
		)

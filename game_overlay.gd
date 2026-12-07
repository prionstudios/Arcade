extends CanvasLayer

const MENU_SCENE = "res://Hauptordner/main_menu.tscn"
const TANK_MENU_SCENE = "res://Hauptordner/Einzelne Games/TankBattle/tank_menue.tscn"
const DIFF_KEYS = ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]
const DIFF_SPEED = [0.7, 1.0, 1.5]
const SCORE_PROPERTY_NAMES := ["score", "punkte", "current_score", "points", "run_score"]
const SCORE_METHOD_NAMES := ["get_score", "get_punkte", "get_current_score"]

const SUPPORTED_LOCALES := ["de", "en", "es", "it", "fr"]
const FALLBACK_LOCALE := "en"
const SETTINGS_PATH := "user://overlay_settings.cfg"

const COL_PAUSE_BG := Color(0.09, 0.12, 0.22, 0.92)
const COL_PAUSE_BG_HOVER := Color(0.15, 0.21, 0.35, 0.98)
const COL_PAUSE_BG_PRESSED := Color(0.18, 0.26, 0.42, 1.0)
const COL_PAUSE_BORDER := Color(0.26, 0.90, 1.0, 0.85)
const COL_PAUSE_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_PAUSE_TEXT := Color(0.96, 0.98, 1.0, 1.0)

signal difficulty_changed(level: int)
signal sound_changed(enabled: bool)
signal music_volume_changed(vol: int)
signal sfx_volume_changed(vol: int)
signal language_changed(locale_code: String)
signal revive_granted

var difficulty := 1
var music_volume := 80
var sfx_volume := 80
var sound := true
var in_game := false
var busy := false
var last_scene: Node = null
var _countdown_id := 0
var _last_menu_sound_scene: String = ""
var _paused_by_orientation := false
var _countdown_after_resume_on_diff_change := false
var _last_locale: String = ""
var _is_game_over_mode: bool = false
var _ad_active: bool = false

var _tracked_scene: Node = null
var _last_seen_score: int = 0
var _score_already_submitted_for_scene: bool = false

var countdown_view: _CountdownOverlay
var pause_button: Button
var pause_panel: Control
var _pause_vbox: VBoxContainer
var _diff_reload_curtain: ColorRect = null
var revive_button: Button
var diff_button: Button
var lang_button: Button
var resume_button: Button
var restart_button: Button
var quit_button: Button
var music_slider: HSlider
var music_label: Label
var sfx_slider: HSlider
var sfx_label: Label
var _volume_rows: Array[HBoxContainer] = []
var _menu_buttons: Array[Button] = []

var _sfx_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_device_locale()
	_setup_audio()
	_build_ui()
	_connect_ads_manager()
	_refresh_translated_texts()
	call_deferred("_refresh_panel_layout")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	_sync_sound_flag(false)
	_apply_sfx_volume()


func _on_viewport_size_changed() -> void:
	_refresh_panel_layout()
	var s := get_tree().current_scene
	if in_game and s != null and is_instance_valid(s) and not _is_menu_scene(s.scene_file_path):
		_check_wrong_orientation_pause(s)


func _connect_ads_manager() -> void:
	if has_node("/root/AdsManager"):
		var ads := get_node("/root/AdsManager")
		if ads.has_signal("revive_granted") and not ads.revive_granted.is_connected(_on_ads_revive_granted):
			ads.revive_granted.connect(_on_ads_revive_granted)


func _get_ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func set_ad_active(active: bool) -> void:
	_ad_active = active
	if _ad_active and pause_panel != null and _is_game_over_mode:
		pause_panel.hide()


func _format_revive_button_text() -> String:
	var ads := _get_ads_manager()
	var left := 3
	if ads != null and ads.has_method("get_remaining_revives"):
		left = int(ads.call("get_remaining_revives"))
	return "Ad: Wiederbeleben (%d/h)" % left


func _update_revive_button_state() -> void:
	if revive_button == null:
		return
	if not _is_game_over_mode:
		revive_button.hide()
		return
	var ads := _get_ads_manager()
	var allowed := false
	if ads != null and ads.has_method("can_use_revive") and ads.has_method("is_rewarded_ready"):
		allowed = bool(ads.call("can_use_revive")) and bool(ads.call("is_rewarded_ready"))
	revive_button.visible = allowed
	revive_button.disabled = not allowed
	if allowed:
		revive_button.text = _format_revive_button_text()


func _on_revive_button_pressed() -> void:
	var ads := _get_ads_manager()
	if ads == null:
		return
	if not bool(ads.call("can_use_revive")) or not bool(ads.call("is_rewarded_ready")):
		_update_revive_button_state()
		return
	revive_button.disabled = true
	_play_sfx("menu_click", 1.05)
	ads.call("show_revive_ad")


func _on_ads_revive_granted() -> void:
	_ad_active = false
	_is_game_over_mode = false
	_countdown_after_resume_on_diff_change = false
	if revive_button != null:
		revive_button.disabled = false
		revive_button.hide()
	if pause_panel != null:
		pause_panel.hide()
	_score_already_submitted_for_scene = false

	var curr := get_tree().current_scene
	var has_revivable_in_scene := false
	for node in get_tree().get_nodes_in_group("revivable"):
		if node is Node and is_instance_valid(node) and node.is_inside_tree():
			if curr == null or curr == node or curr.is_ancestor_of(node):
				has_revivable_in_scene = true
				break

	if not has_revivable_in_scene:
		revive_granted.emit()
		get_tree().call_group("revivable", "on_revive")

	get_tree().paused = false
	busy = false
	_show_pause_button_if_ready()


func get_difficulty_name(level: int) -> String:
	var idx := clampi(level, 0, DIFF_KEYS.size() - 1)
	return tr(DIFF_KEYS[idx])


func _format_music_label() -> String:
	return "%s: %d" % [tr("LABEL_MUSIC"), music_volume]


func _format_sfx_label() -> String:
	return "%s: %d" % [tr("LABEL_SFX"), sfx_volume]


func _format_diff_button_text() -> String:
	return "%s: %s" % [tr("BTN_DIFFICULTY"), get_difficulty_name(difficulty)]


func _format_lang_button_text(locale_code: String) -> String:
	var lbl := tr("BTN_LANGUAGE")
	if lbl == "BTN_LANGUAGE" or lbl.is_empty():
		lbl = "Language"
	return "%s: %s" % [lbl, locale_code.to_upper()]


func _load_saved_locale_preference() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		return str(cfg.get_value("localization", "locale", "auto")).strip_edges().to_lower()
	return "auto"


func _save_locale_preference(pref: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("localization", "locale", pref)
	cfg.save(SETTINGS_PATH)


func _resolve_device_locale() -> String:
	var raw_locale := OS.get_locale().strip_edges()
	var selected_locale := FALLBACK_LOCALE

	if not raw_locale.is_empty():
		var base_lang := raw_locale.replace("-", "_").to_lower().split("_")[0]
		if base_lang in SUPPORTED_LOCALES:
			selected_locale = base_lang

	return selected_locale


func _apply_device_locale() -> void:
	var pref := _load_saved_locale_preference()
	if pref != "" and pref != "auto" and pref in SUPPORTED_LOCALES:
		TranslationServer.set_locale(pref)
		_last_locale = TranslationServer.get_locale()
		return

	var selected_locale := _resolve_device_locale()
	TranslationServer.set_locale(selected_locale)
	_last_locale = TranslationServer.get_locale()


func set_language(locale_code: String, persist: bool = true) -> void:
	var clean := locale_code.strip_edges().to_lower()
	if clean == "auto" or clean == "system":
		if persist:
			_save_locale_preference("auto")
		var auto_locale := _resolve_device_locale()
		TranslationServer.set_locale(auto_locale)
		_last_locale = TranslationServer.get_locale()
		_refresh_translated_texts()
		language_changed.emit(auto_locale)
		return

	var base_lang := clean.replace("-", "_").split("_")[0]
	var target := base_lang if base_lang in SUPPORTED_LOCALES else FALLBACK_LOCALE
	TranslationServer.set_locale(target)
	_last_locale = TranslationServer.get_locale()
	if persist:
		_save_locale_preference(target)
	_refresh_translated_texts()
	language_changed.emit(target)


func cycle_language(persist: bool = true) -> void:
	var curr := TranslationServer.get_locale().replace("-", "_").to_lower().split("_")[0]
	var idx := SUPPORTED_LOCALES.find(curr)
	var next_locale: String = SUPPORTED_LOCALES[(idx + 1) % SUPPORTED_LOCALES.size()] if idx >= 0 else FALLBACK_LOCALE
	_play_sfx("menu_click", 1.04)
	set_language(next_locale, persist)


func refresh_scene_translations(scene: Node = null) -> void:
	var target: Node = scene if scene != null else get_tree().current_scene
	if target == null or not is_instance_valid(target):
		return
	if target.has_method("refresh_translations"):
		target.call("refresh_translations")
	elif target.has_method("apply_language"):
		target.call("apply_language")


func _refresh_translated_texts() -> void:
	var curr_code := TranslationServer.get_locale().replace("-", "_").to_lower().split("_")[0]
	if curr_code.is_empty():
		curr_code = FALLBACK_LOCALE

	if music_label != null:
		music_label.text = _format_music_label()
	if sfx_label != null:
		sfx_label.text = _format_sfx_label()
	if resume_button != null:
		resume_button.text = tr("BTN_RESUME")
	if restart_button != null:
		restart_button.text = tr("BTN_RESTART")
	if diff_button != null:
		diff_button.text = _format_diff_button_text()
	if lang_button != null:
		lang_button.text = _format_lang_button_text(curr_code)
	if quit_button != null:
		quit_button.text = tr("BTN_QUIT")
	_update_revive_button_state()
	if countdown_view != null and countdown_view.waiting_mode:
		var curr := get_tree().current_scene
		var scene_path := curr.scene_file_path if curr != null else ""
		countdown_view.set_waiting_orientation(_expected_orientation_for_scene(scene_path))
	refresh_scene_translations()


func _get_highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	return null


func _detect_game_key(node: Node) -> String:
	if node == null or not is_instance_valid(node):
		return "default"
	if "GAME_KEY" in node:
		var gk := str(node.get("GAME_KEY")).strip_edges().to_lower()
		if not gk.is_empty():
			return gk
	var fname := node.scene_file_path.get_file().get_basename().strip_edges().to_lower().replace(" ", "_")
	return fname if not fname.is_empty() else "default"


func record_score(score: int, diff_override: int = -1, game_key: String = "default") -> bool:
	var hm: Node = _get_highscore_manager()
	if hm == null:
		push_warning("HighscoreManager Autoload nicht gefunden.")
		return false
	var target_diff: int = difficulty if diff_override < 0 else clampi(diff_override, 0, DIFF_KEYS.size() - 1)
	var clean_key: String = game_key.strip_edges().to_lower()
	if clean_key.is_empty():
		clean_key = "default"
	return bool(hm.call("submit_run_score", score, target_diff, clean_key))


func _sync_and_refresh_leaderboard() -> void:
	var hm: Node = _get_highscore_manager()
	if hm == null:
		return
	if bool(hm.get("is_logged_in")):
		hm.call("sync_pending_scores")
		hm.call("fetch_global_leaderboard", difficulty)


func _extract_score_from_node(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	for method_name: String in SCORE_METHOD_NAMES:
		if node.has_method(method_name):
			return int(node.call(method_name))
	for prop_name: String in SCORE_PROPERTY_NAMES:
		if _has_property_safe(node, prop_name):
			var val: Variant = node.get(prop_name)
			if val is int or val is float:
				return int(val)
	return 0


func _has_property_safe(obj: Object, prop_name: String) -> bool:
	for p: Dictionary in obj.get_property_list():
		if str(p.get("name", "")) == prop_name:
			return true
	return false


func _flush_tracked_score() -> void:
	if _tracked_scene == null or not is_instance_valid(_tracked_scene) or _score_already_submitted_for_scene:
		return
	var final_score: int = maxi(_last_seen_score, _extract_score_from_node(_tracked_scene))
	var g_key: String = _detect_game_key(_tracked_scene)
	_score_already_submitted_for_scene = true
	if final_score > 0:
		record_score(final_score, -1, g_key)


func _reset_score_tracking_for_new_run() -> void:
	_tracked_scene = null
	_last_seen_score = 0
	_score_already_submitted_for_scene = false


func _update_score_tracking(current_scene: Node) -> void:
	if in_game and current_scene != null and not _is_menu_scene(current_scene.scene_file_path):
		if _tracked_scene != current_scene:
			_tracked_scene = current_scene
			_last_seen_score = 0
			_score_already_submitted_for_scene = false
		var live_score: int = _extract_score_from_node(current_scene)
		if live_score > _last_seen_score:
			_last_seen_score = live_score


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	for n in ["tick", "tick_final", "go", "menu_click", "menu_open", "menu_back"]:
		_sfx_cache[n] = _build_tone_stream(n)

	_apply_sfx_volume()


func _build_tone_stream(n: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.10
	var f0 := 440.0
	var f1 := 440.0
	var amp := 0.28
	var wave := "sine"

	match n:
		"tick":
			dur = 0.09; f0 = 523.25; f1 = 523.25; wave = "sine"; amp = 0.28
		"tick_final":
			dur = 0.11; f0 = 659.25; f1 = 659.25; wave = "sine"; amp = 0.32
		"go":
			dur = 0.22; f0 = 523.25; f1 = 1046.50; wave = "tri"; amp = 0.32
		"menu_click":
			dur = 0.07; f0 = 740.0; f1 = 987.77; wave = "sine"; amp = 0.22
		"menu_open":
			dur = 0.11; f0 = 440.0; f1 = 660.0; wave = "sine"; amp = 0.22
		"menu_back":
			dur = 0.09; f0 = 620.0; f1 = 390.0; wave = "sine"; amp = 0.22

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var freq: float = lerpf(f0, f1, prog)
		if n == "go":
			freq = 523.25 if prog < 0.35 else (783.99 if prog < 0.68 else 1046.50)

		phase += TAU * freq / float(mix_rate)
		var raw: float = sin(phase)
		if wave == "tri":
			raw = absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0

		var env: float = (1.0 - prog) * minf(1.0, prog * 35.0)
		var v: int = clampi(int(raw * amp * env * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func volume_to_db(vol: int, base_scale: float = 1.0) -> float:
	var clamped := clampi(vol, 0, 100)
	if clamped <= 0 or base_scale <= 0.0:
		return -80.0
	var linear := (float(clamped) / 100.0) * base_scale
	return linear_to_db(maxf(linear, 0.0001))


func _apply_sfx_volume() -> void:
	if not is_instance_valid(_sfx_player):
		return
	if sfx_volume <= 0:
		_sfx_player.volume_db = -80.0
		_sfx_player.stop()
	else:
		_sfx_player.volume_db = volume_to_db(sfx_volume, 0.5)


func _sync_sound_flag(emit_signal_flag: bool = true) -> void:
	var next_sound := (music_volume > 0) or (sfx_volume > 0)
	if sound == next_sound:
		return
	sound = next_sound
	if emit_signal_flag:
		sound_changed.emit(sound)


func set_music_volume(vol: int, emit_signal_flag: bool = true) -> void:
	var clamped := clampi(vol, 0, 100)
	var changed := (clamped != music_volume)
	music_volume = clamped
	if music_slider != null and int(music_slider.value) != music_volume:
		music_slider.set_value_no_signal(music_volume)
	if music_label != null:
		music_label.text = _format_music_label()
	_sync_sound_flag(emit_signal_flag)
	if changed and emit_signal_flag:
		music_volume_changed.emit(music_volume)


func set_sfx_volume(vol: int, emit_signal_flag: bool = true) -> void:
	var clamped := clampi(vol, 0, 100)
	var changed := (clamped != sfx_volume)
	sfx_volume = clamped
	if sfx_slider != null and int(sfx_slider.value) != sfx_volume:
		sfx_slider.set_value_no_signal(sfx_volume)
	if sfx_label != null:
		sfx_label.text = _format_sfx_label()
	_apply_sfx_volume()
	_sync_sound_flag(emit_signal_flag)
	if changed and emit_signal_flag:
		sfx_volume_changed.emit(sfx_volume)


func _play_sfx(n: String, pitch: float = 1.0) -> void:
	if not is_inside_tree() or not sound or sfx_volume <= 0:
		return
	if not is_instance_valid(_sfx_player):
		return
	_apply_sfx_volume()
	var st: AudioStream = _sfx_cache.get(n, null)
	if st != null:
		_sfx_player.pitch_scale = pitch
		_sfx_player.stream = st
		_sfx_player.play()


func set_sound(enabled: bool, emit_signal_flag: bool = true) -> void:
	if not enabled:
		set_music_volume(0, false)
		set_sfx_volume(0, false)
	else:
		if music_volume <= 0 and sfx_volume <= 0:
			music_volume = 80
			sfx_volume = 80
			if music_slider != null:
				music_slider.set_value_no_signal(music_volume)
			if sfx_slider != null:
				sfx_slider.set_value_no_signal(sfx_volume)
			if music_label != null:
				music_label.text = _format_music_label()
			if sfx_label != null:
				sfx_label.text = _format_sfx_label()
			_apply_sfx_volume()
	if sound != enabled:
		sound = enabled
		if emit_signal_flag:
			sound_changed.emit(sound)


func _show_diff_reload_curtain() -> void:
	if _diff_reload_curtain != null and is_instance_valid(_diff_reload_curtain):
		_diff_reload_curtain.show()
		_diff_reload_curtain.move_to_front()


func _hide_diff_reload_curtain_deferred() -> void:
	await get_tree().process_frame
	if is_inside_tree() and _diff_reload_curtain != null and is_instance_valid(_diff_reload_curtain):
		if pause_panel != null and pause_panel.visible:
			pause_panel.move_to_front()
		_diff_reload_curtain.hide()


func _can_show_pause_button() -> bool:
	if pause_button == null or not is_instance_valid(pause_button):
		return false
	if not in_game or busy or _paused_by_orientation:
		return false
	if pause_panel != null and pause_panel.visible:
		return false
	if countdown_view != null and countdown_view.visible:
		return false
	return true


func _show_pause_button_if_ready() -> void:
	if pause_button == null or not is_instance_valid(pause_button):
		return
	if not _can_show_pause_button():
		pause_button.hide()
		return
	_refresh_panel_layout()
	pause_button.visible = true
	pause_button.show()
	pause_button.move_to_front()


func _process(delta: float) -> void:
	var curr_locale := TranslationServer.get_locale()
	if curr_locale != _last_locale:
		_last_locale = curr_locale
		_refresh_translated_texts()

	if countdown_view != null and countdown_view.visible:
		countdown_view.step_animation(delta)

	var s := get_tree().current_scene
	if s == null or not is_instance_valid(s):
		return
	if s == last_scene:
		_update_score_tracking(s)
		if in_game and not busy and not _paused_by_orientation and (pause_panel == null or not pause_panel.visible):
			if not pause_button.visible:
				_show_pause_button_if_ready()
		return

	_flush_tracked_score()
	_reset_score_tracking_for_new_run()
	_paused_by_orientation = false
	_is_game_over_mode = false
	last_scene = s
	refresh_scene_translations(s)
	_apply_orientation(s.scene_file_path)

	if _is_menu_scene(s.scene_file_path):
		_countdown_after_resume_on_diff_change = false
		_cancel_countdown()
		in_game = false
		busy = false
		_paused_by_orientation = false
		_is_game_over_mode = false
		if revive_button != null:
			revive_button.hide()
		if countdown_view != null:
			countdown_view.hide()
		pause_button.hide()
		pause_panel.hide()
		_hide_diff_reload_curtain_deferred()
		get_tree().paused = false
		if s is CanvasItem:
			s.visible = true
		if _last_menu_sound_scene != s.scene_file_path:
			_last_menu_sound_scene = s.scene_file_path
			_play_sfx("menu_open", 0.98)
		_sync_and_refresh_leaderboard()
	else:
		_last_menu_sound_scene = ""
		in_game = true
		_refresh_panel_layout()
		_update_score_tracking(s)
		if _skips_countdown(s.scene_file_path):
			_countdown_after_resume_on_diff_change = false
			_cancel_countdown()
			if countdown_view != null:
				countdown_view.hide()
			pause_panel.hide()
			_hide_diff_reload_curtain_deferred()
			busy = false
			get_tree().paused = false
			_show_pause_button_if_ready()
		elif _countdown_after_resume_on_diff_change:
			_cancel_countdown()
			busy = false
			get_tree().paused = true
			pause_button.hide()
			_refresh_translated_texts()
			_refresh_panel_layout()
			if pause_panel != null:
				pause_panel.show()
				pause_panel.move_to_front()
			_hide_diff_reload_curtain_deferred()
		else:
			_hide_diff_reload_curtain_deferred()
			_countdown()


func _is_menu_scene(path: String) -> bool:
	var file_name := path.get_file().to_lower()
	return (
		file_name == "main_menu.tscn"
		or file_name == "tank_menue.tscn"
		or file_name.contains("menue")
		or file_name.contains("rangliste")
		or file_name.contains("leaderboard")
		or file_name.contains("login_ui")
	)


func _is_pong_scene() -> bool:
	var s := get_tree().current_scene
	if s == null or not is_instance_valid(s):
		return false
	return s.scene_file_path.get_file().to_lower().contains("pong")


func _skips_countdown(path: String) -> bool:
	var file_name := path.get_file().to_lower()
	return file_name == "tower_defense.tscn" or file_name == "ride_score.tscn" or file_name == "pong.tscn"


func _skips_countdown_after_rotate(path: String) -> bool:
	var file_name := path.get_file().to_lower()
	return file_name.contains("pong")


func _expected_orientation_for_scene(path: String) -> String:
	var n := path.get_file().to_lower()
	if n.contains("gravity"):
		return "any"
	if n.contains("snake") or n.contains("shooter") or n.contains("breakout"):
		return "portrait"
	if n.contains("tank") or n.contains("tower_defense") or n.contains("pong") or n.contains("ride_score") or n.contains("flachland"):
		return "landscape"
	return "any"


func _is_orientation_correct(path: String) -> bool:
	var expected := _expected_orientation_for_scene(path)
	if expected == "any" or get_viewport() == null:
		return true
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return true
	if expected == "portrait":
		return vp.y >= vp.x
	if expected == "landscape":
		return vp.x >= vp.y
	return true


func _resume_without_countdown() -> void:
	_cancel_countdown()
	_paused_by_orientation = false
	busy = false
	if pause_panel != null:
		pause_panel.hide()
	get_tree().paused = false
	_show_pause_button_if_ready()


func _check_wrong_orientation_pause(scene: Node) -> void:
	if not in_game or scene == null or not is_instance_valid(scene):
		return
	if _is_menu_scene(scene.scene_file_path):
		return
	if _is_orientation_correct(scene.scene_file_path):
		if _paused_by_orientation and countdown_view != null and countdown_view.waiting_mode:
			if _skips_countdown_after_rotate(scene.scene_file_path):
				_resume_without_countdown()
			else:
				_paused_by_orientation = false
				_countdown()
		return
	if pause_panel != null and pause_panel.visible:
		pause_panel.hide()
	pause_button.hide()
	get_tree().paused = true
	_paused_by_orientation = true
	if countdown_view != null:
		countdown_view.show()
		countdown_view.move_to_front()
		countdown_view.set_waiting_orientation(_expected_orientation_for_scene(scene.scene_file_path))


func start_countdown() -> void:
	if not in_game:
		in_game = true
	_countdown()


func _cancel_countdown() -> void:
	_countdown_id += 1
	if countdown_view != null:
		countdown_view.reset_state()
		countdown_view.hide()


func _apply_orientation(path: String) -> void:
	var n := path.get_file().to_lower()
	if n.contains("snake") or n.contains("shooter") or n.contains("breakout"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	else:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)


func speed_multiplier() -> float:
	return DIFF_SPEED[difficulty]


func set_difficulty(level: int, emit_signal_flag: bool = false) -> void:
	var clamped := clampi(level, 0, DIFF_KEYS.size() - 1)
	if clamped == difficulty:
		if diff_button != null:
			diff_button.text = _format_diff_button_text()
		return
	difficulty = clamped
	print("[GameOverlay] Schwierigkeit gesetzt auf: %d (%s)" % [difficulty, get_difficulty_name(difficulty)])
	if diff_button != null:
		diff_button.text = _format_diff_button_text()
	if emit_signal_flag:
		difficulty_changed.emit(difficulty)

	var curr := get_tree().current_scene
	if in_game and curr != null and not _is_menu_scene(curr.scene_file_path):
		_reset_score_tracking_for_new_run()
		_cancel_countdown()
		_countdown_after_resume_on_diff_change = not _skips_countdown(curr.scene_file_path)
		if _countdown_after_resume_on_diff_change:
			_show_diff_reload_curtain()
		pause_panel.hide()
		last_scene = null
		get_tree().paused = false
		var err := get_tree().reload_current_scene()
		if err != OK:
			_countdown_after_resume_on_diff_change = false
			_hide_diff_reload_curtain_deferred()
			push_error("GameOverlay.set_difficulty Reload fehlgeschlagen: %d" % err)
		return

	var hm: Node = _get_highscore_manager()
	if hm != null and bool(hm.get("is_logged_in")):
		hm.call("fetch_global_leaderboard", difficulty)


func start_game(path: String) -> void:
	_flush_tracked_score()
	_reset_score_tracking_for_new_run()
	_countdown_after_resume_on_diff_change = false
	_play_sfx("menu_click", 1.04)
	_cancel_countdown()
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("GameOverlay.start_game fehlgeschlagen (%s): %d" % [path, err])


func restart_game() -> void:
	_flush_tracked_score()
	_reset_score_tracking_for_new_run()
	_countdown_after_resume_on_diff_change = false
	_hide_diff_reload_curtain_deferred()
	_play_sfx("menu_click", 1.0)
	_cancel_countdown()
	pause_panel.hide()
	last_scene = null
	get_tree().paused = false
	var err := get_tree().reload_current_scene()
	if err != OK:
		push_error("GameOverlay.restart_game fehlgeschlagen: %d" % err)


func quit_to_menu() -> void:
	_flush_tracked_score()
	_reset_score_tracking_for_new_run()
	_countdown_after_resume_on_diff_change = false
	_hide_diff_reload_curtain_deferred()
	_play_sfx("menu_back", 0.96)
	_cancel_countdown()
	pause_panel.hide()
	pause_button.hide()
	if countdown_view != null:
		countdown_view.hide()
	in_game = false
	busy = false
	_paused_by_orientation = false
	_is_game_over_mode = false
	_ad_active = false
	last_scene = null
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(MENU_SCENE)
	if err != OK:
		push_error("GameOverlay.quit_to_menu fehlgeschlagen (%s): %d" % [MENU_SCENE, err])


func _countdown() -> void:
	if not is_inside_tree():
		return
	_countdown_id += 1
	var my_id := _countdown_id
	busy = true
	in_game = true
	pause_button.hide()
	pause_panel.hide()
	get_tree().paused = true

	var curr := get_tree().current_scene
	var scene_path := curr.scene_file_path if curr != null else ""

	var wait_loops := 0
	while is_inside_tree() and my_id == _countdown_id and in_game and not _is_orientation_correct(scene_path) and wait_loops < 12:
		wait_loops += 1
		if countdown_view != null:
			countdown_view.show()
			countdown_view.move_to_front()
			countdown_view.set_waiting_orientation(_expected_orientation_for_scene(scene_path))
		await get_tree().create_timer(0.12, true).timeout
		curr = get_tree().current_scene
		scene_path = curr.scene_file_path if curr != null else ""

	if not is_inside_tree() or my_id != _countdown_id or not in_game:
		if is_inside_tree() and my_id == _countdown_id:
			if countdown_view != null:
				countdown_view.hide()
			busy = false
			if in_game and not _is_menu_scene(scene_path):
				get_tree().paused = false
				_show_pause_button_if_ready()
		return

	if countdown_view != null:
		countdown_view.show()
		countdown_view.move_to_front()

	for i in [3, 2, 1]:
		if not is_inside_tree() or my_id != _countdown_id or not in_game:
			if is_inside_tree() and my_id == _countdown_id:
				if countdown_view != null:
					countdown_view.hide()
				busy = false
			return
		if countdown_view != null:
			countdown_view.set_step(str(i), 1.0, i == 1)
		if i == 1:
			_play_sfx("tick_final", 1.06)
		else:
			_play_sfx("tick", 1.0)
		await get_tree().create_timer(1.0, true).timeout

	if not is_inside_tree() or my_id != _countdown_id:
		return

	var go_text := tr("COUNTDOWN_GO")
	_play_sfx("go", 1.0)
	if countdown_view != null:
		countdown_view.set_step(go_text, 0.42, true, true)
	await get_tree().create_timer(0.42, true).timeout

	if not is_inside_tree() or my_id != _countdown_id:
		return

	if countdown_view != null:
		countdown_view.reset_state()
		countdown_view.hide()
	get_tree().paused = false
	busy = false
	_show_pause_button_if_ready()


func pause_game() -> void:
	_is_game_over_mode = false
	in_game = true
	_play_sfx("menu_open", 1.0)
	_cancel_countdown()
	busy = false
	pause_button.hide()
	get_tree().paused = true
	_refresh_translated_texts()
	_refresh_panel_layout()
	pause_panel.show()
	pause_panel.move_to_front()


func open_game_over_menu() -> void:
	_is_game_over_mode = true
	in_game = true
	_play_sfx("menu_open", 0.95)
	_cancel_countdown()
	busy = false
	pause_button.hide()
	get_tree().paused = true
	_refresh_translated_texts()
	_refresh_panel_layout()
	pause_panel.show()
	pause_panel.move_to_front()


func resume_game() -> void:
	_is_game_over_mode = false
	_update_revive_button_state()
	_play_sfx("menu_click", 1.05)
	var was_rotated := _paused_by_orientation
	var wait_diff_countdown := _countdown_after_resume_on_diff_change
	_countdown_after_resume_on_diff_change = false
	pause_panel.hide()
	_paused_by_orientation = false
	var curr := get_tree().current_scene
	if in_game and curr != null and not _skips_countdown(curr.scene_file_path):
		if wait_diff_countdown or not (was_rotated and _skips_countdown_after_rotate(curr.scene_file_path)):
			_countdown()
			return
	get_tree().paused = false
	busy = false
	_show_pause_button_if_ready()


func _cycle_difficulty() -> void:
	_play_sfx("menu_click", 1.02)
	set_difficulty((difficulty + 1) % 3, true)


func _on_music_slider_changed(val: float) -> void:
	set_music_volume(int(round(val)), true)


func _on_sfx_slider_changed(val: float) -> void:
	set_sfx_volume(int(round(val)), true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and in_game and not busy:
		if pause_panel.visible:
			resume_game()
		else:
			pause_game()


func _apply_pause_button_styles() -> void:
	if pause_button == null:
		return

	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = COL_PAUSE_BG
	normal_sb.border_color = COL_PAUSE_BORDER
	normal_sb.set_border_width_all(3)
	normal_sb.set_corner_radius_all(18)
	normal_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	normal_sb.shadow_size = 10
	normal_sb.shadow_offset = Vector2(0, 4)

	var hover_sb := normal_sb.duplicate()
	hover_sb.bg_color = COL_PAUSE_BG_HOVER
	hover_sb.border_color = COL_PAUSE_ACCENT
	hover_sb.shadow_color = Color(1.0, 0.82, 0.25, 0.30)
	hover_sb.shadow_size = 14

	var pressed_sb := normal_sb.duplicate()
	pressed_sb.bg_color = COL_PAUSE_BG_PRESSED
	pressed_sb.border_color = COL_PAUSE_BORDER
	pressed_sb.shadow_size = 4
	pressed_sb.shadow_offset = Vector2(0, 1)

	pause_button.add_theme_stylebox_override("normal", normal_sb)
	pause_button.add_theme_stylebox_override("hover", hover_sb)
	pause_button.add_theme_stylebox_override("pressed", pressed_sb)
	pause_button.add_theme_stylebox_override("focus", hover_sb)

	pause_button.add_theme_color_override("font_color", COL_PAUSE_TEXT)
	pause_button.add_theme_color_override("font_hover_color", COL_PAUSE_ACCENT)
	pause_button.add_theme_color_override("font_pressed_color", COL_PAUSE_ACCENT)
	pause_button.add_theme_color_override("font_focus_color", COL_PAUSE_ACCENT)


func _apply_pause_button_layout(vp_size: Vector2) -> void:
	if pause_button == null:
		return
	var landscape := vp_size.x > vp_size.y
	var min_side := minf(vp_size.x, vp_size.y)
	var is_pong := _is_pong_scene()
	var btn_size := clampf(min_side * (0.13 if landscape else 0.14), 52.0, 108.0)
	var right_margin := clampf(vp_size.x * 0.03, 14.0, 40.0)
	var pong_extra_down := clampf(vp_size.y * 0.035, 18.0, 36.0) if is_pong else 0.0
	var top_offset := maxf(clampf(vp_size.y * 0.055, 36.0, 88.0), DisplayServer.get_display_safe_area().position.y + 12.0) + pong_extra_down
	var font_sz := clampi(int(btn_size * 0.44), 22, 48)

	pause_button.anchor_left = 1.0
	pause_button.anchor_top = 0.0
	pause_button.anchor_right = 1.0
	pause_button.anchor_bottom = 0.0
	pause_button.custom_minimum_size = Vector2(btn_size, btn_size)
	pause_button.offset_left = -right_margin - btn_size
	pause_button.offset_top = top_offset
	pause_button.offset_right = -right_margin
	pause_button.offset_bottom = top_offset + btn_size
	pause_button.add_theme_font_size_override("font_size", font_sz)


func _refresh_panel_layout() -> void:
	var vp_size := Vector2(480.0, 800.0)
	if get_viewport() != null:
		var r := get_viewport().get_visible_rect().size
		if r.x > 1.0 and r.y > 1.0:
			vp_size = r

	var landscape := vp_size.x > vp_size.y
	var aspect := vp_size.x / maxf(vp_size.y, 1.0)
	var max_w := vp_size.x * (0.56 if landscape else 0.86)
	var target_w := clampf(max_w, 240.0, 440.0)

	var max_stack_h := vp_size.y * (0.76 if landscape else 0.80)
	var row_count := float(maxi(1, _volume_rows.size()))
	var visible_btns := 0
	for b in _menu_buttons:
		if is_instance_valid(b) and b.visible:
			visible_btns += 1
	var btn_count := float(maxi(1, visible_btns))
	var item_count := row_count + btn_count
	var sep := clampi(int(vp_size.y * (0.012 if landscape else 0.016)), 5, 14)
	var total_sep := float(maxi(0, int(item_count) - 1)) * float(sep)

	var avail_h := maxf(180.0, max_stack_h - total_sep)
	var unit_h := avail_h / (row_count * 0.68 + btn_count)
	var btn_h := clampf(unit_h, 36.0, 76.0 if landscape else 86.0)
	var row_h := clampf(btn_h * 0.68, 28.0, 52.0)

	var btn_font := clampi(int(btn_h * (0.40 if aspect > 1.7 else 0.44)), 16, 30)
	var lbl_font := clampi(int(row_h * 0.50), 14, 24)
	var lbl_w := clampf(target_w * 0.38, 105.0, 155.0)
	var slider_w := maxf(95.0, target_w - lbl_w - 14.0)

	if is_instance_valid(_pause_vbox):
		_pause_vbox.add_theme_constant_override("separation", sep)

	_apply_pause_button_layout(vp_size)
	if countdown_view != null:
		countdown_view.size = vp_size
		countdown_view.queue_redraw()

	for row in _volume_rows:
		if is_instance_valid(row):
			row.custom_minimum_size = Vector2(target_w, row_h)
			for child in row.get_children():
				if child is Label:
					child.custom_minimum_size = Vector2(lbl_w, 0)
					child.add_theme_font_size_override("font_size", lbl_font)
				elif child is HSlider:
					child.custom_minimum_size = Vector2(slider_w, maxf(24.0, row_h * 0.68))

	for b in _menu_buttons:
		if is_instance_valid(b):
			b.custom_minimum_size = Vector2(target_w, btn_h)
			b.add_theme_font_size_override("font_size", btn_font)


func _build_ui() -> void:
	_volume_rows.clear()
	_menu_buttons.clear()

	countdown_view = _CountdownOverlay.new()
	countdown_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	countdown_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_view.hide()
	add_child(countdown_view)

	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.anchor_left = 1.0
	pause_button.anchor_top = 0.0
	pause_button.anchor_right = 1.0
	pause_button.anchor_bottom = 0.0
	_apply_pause_button_styles()
	pause_button.pressed.connect(pause_game)
	pause_button.hide()
	add_child(pause_button)

	pause_panel = Control.new()
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.hide()
	add_child(pause_panel)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)

	_pause_vbox = VBoxContainer.new()
	_pause_vbox.add_theme_constant_override("separation", 10)
	center.add_child(_pause_vbox)

	revive_button = _add_button(_pause_vbox, _format_revive_button_text(), _on_revive_button_pressed)
	revive_button.hide()

	var music_row := _add_volume_row(_pause_vbox, _format_music_label(), music_volume, _on_music_slider_changed)
	music_label = music_row["label"]
	music_slider = music_row["slider"]

	var sfx_row := _add_volume_row(_pause_vbox, _format_sfx_label(), sfx_volume, _on_sfx_slider_changed)
	sfx_label = sfx_row["label"]
	sfx_slider = sfx_row["slider"]

	resume_button = _add_button(_pause_vbox, tr("BTN_RESUME"), resume_game)
	restart_button = _add_button(_pause_vbox, tr("BTN_RESTART"), restart_game)
	diff_button = _add_button(_pause_vbox, _format_diff_button_text(), _cycle_difficulty)
	lang_button = _add_button(_pause_vbox, _format_lang_button_text(TranslationServer.get_locale()), cycle_language)
	quit_button = _add_button(_pause_vbox, tr("BTN_QUIT"), quit_to_menu)

	_diff_reload_curtain = ColorRect.new()
	_diff_reload_curtain.color = Color(0.02, 0.03, 0.06, 1.0)
	_diff_reload_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diff_reload_curtain.process_mode = Node.PROCESS_MODE_ALWAYS
	_diff_reload_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_diff_reload_curtain.hide()
	add_child(_diff_reload_curtain)


func _add_volume_row(parent: Control, initial_text: String, initial_val: int, callback: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(400, 44)
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	_volume_rows.append(row)

	var lbl := Label.new()
	lbl.text = initial_text
	lbl.custom_minimum_size = Vector2(140, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = initial_val
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(180, 32)
	slider.value_changed.connect(callback)
	row.add_child(slider)

	return {"label": lbl, "slider": slider}


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(400, 64)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(callback)
	parent.add_child(b)
	_menu_buttons.append(b)
	return b


class _CountdownOverlay extends Control:
	var label_text: String = ""
	var sub_text: String = ""
	var step_duration: float = 1.0
	var elapsed: float = 0.0
	var final_accent: bool = false
	var waiting_mode: bool = false
	var is_go_step: bool = false

	func reset_state() -> void:
		label_text = ""
		sub_text = ""
		elapsed = 0.0
		final_accent = false
		waiting_mode = false
		is_go_step = false
		queue_redraw()

	func set_waiting_orientation(expected: String) -> void:
		waiting_mode = true
		final_accent = false
		is_go_step = false
		step_duration = 1.2
		label_text = tr("OVERLAY_ROTATE")
		sub_text = tr("ROTATE_PORTRAIT") if expected == "portrait" else tr("ROTATE_LANDSCAPE")
		queue_redraw()

	func set_step(txt: String, dur: float, is_final: bool, go_step: bool = false) -> void:
		waiting_mode = false
		label_text = txt
		sub_text = ""
		step_duration = maxf(0.1, dur)
		elapsed = 0.0
		final_accent = is_final
		is_go_step = go_step
		queue_redraw()

	func step_animation(delta: float) -> void:
		elapsed += delta
		queue_redraw()

	func _draw() -> void:
		if label_text.is_empty():
			return

		var vp := size if size.x > 1.0 and size.y > 1.0 else get_viewport_rect().size
		var center := vp * 0.5
		var prog := clampf(elapsed / step_duration, 0.0, 1.0)
		var pop := lerpf(1.38, 1.0, ease(minf(prog * 3.2, 1.0), 0.35)) if not waiting_mode else (1.0 + 0.04 * sin(elapsed * 5.0))
		var alpha := 1.0 if waiting_mode else (1.0 - ease(maxf((prog - 0.65) / 0.35, 0.0), 2.0))

		var primary_col := COL_PAUSE_ACCENT if waiting_mode else (Color(0.26, 0.96, 0.72, 1.0) if is_go_step else (COL_PAUSE_ACCENT if final_accent else COL_PAUSE_BORDER))
		var secondary_col := COL_PAUSE_BORDER if waiting_mode else (COL_PAUSE_ACCENT if is_go_step else COL_PAUSE_BORDER)

		var bg_alpha := 0.88 if waiting_mode else (0.52 * alpha)
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.06, bg_alpha), true)

		var base_rad := minf(vp.x, vp.y) * 0.17
		draw_arc(center, base_rad + 14.0, 0.0, TAU, 64, Color(secondary_col.r, secondary_col.g, secondary_col.b, 0.22 * alpha), 3.0)
		draw_circle(center, base_rad, Color(0.06, 0.08, 0.15, 0.85 * alpha))
		draw_arc(center, base_rad, 0.0, TAU, 64, Color(secondary_col.r, secondary_col.g, secondary_col.b, 0.35 * alpha), 4.0)

		if waiting_mode:
			var rot_ang := elapsed * 2.4
			draw_arc(center, base_rad, rot_ang, rot_ang + PI * 0.75, 48, Color(primary_col.r, primary_col.g, primary_col.b, 0.95 * alpha), 7.0)
		else:
			var remaining_arc := TAU * (1.0 - prog)
			if remaining_arc > 0.01:
				draw_arc(center, base_rad, -PI * 0.5, -PI * 0.5 + remaining_arc, 64, Color(primary_col.r, primary_col.g, primary_col.b, 0.95 * alpha), 7.0)

		for idx in range(12):
			var ang := float(idx) * (TAU / 12.0) - PI * 0.5
			var p_in := center + Vector2(cos(ang), sin(ang)) * (base_rad + 6.0)
			var p_out := center + Vector2(cos(ang), sin(ang)) * (base_rad + 12.0)
			draw_line(p_in, p_out, Color(primary_col.r, primary_col.g, primary_col.b, 0.55 * alpha), 2.0)

		var font := ThemeDB.fallback_font
		var is_word := label_text.length() > 1
		var base_font_size := int(clampf(minf(vp.x, vp.y) * (0.095 if is_word else 0.19) * pop, 28.0, 165.0))

		var shadow_offset := Vector2(0.0, 5.0)
		draw_string(
			font,
			center + shadow_offset + Vector2(-vp.x * 0.45, base_font_size * 0.34),
			label_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			int(vp.x * 0.9),
			base_font_size,
			Color(0.0, 0.0, 0.0, 0.78 * alpha)
		)
		draw_string(
			font,
			center + Vector2(-vp.x * 0.45, base_font_size * 0.34),
			label_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			int(vp.x * 0.9),
			base_font_size,
			Color(primary_col.r, primary_col.g, primary_col.b, alpha)
		)

		if not sub_text.is_empty():
			var sub_size := int(clampf(minf(vp.x, vp.y) * 0.042, 18.0, 34.0))
			draw_string(
				font,
				center + Vector2(-vp.x * 0.45, base_rad + sub_size + 28.0),
				sub_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				int(vp.x * 0.9),
				sub_size,
				Color(0.96, 0.98, 1.0, 0.92 * alpha)
			)

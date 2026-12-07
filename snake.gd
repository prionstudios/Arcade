extends Node2D

const GAME_KEY := "snake"
const SCORE_PER_FOOD := 10
const GOLD_SCORE := 25
const MOUTH_OPEN_DURATION := 0.28
const INITIAL_GRID_SIZE := 20
const MAX_GRID_SIZE := 44
const EXPAND_STEP := 2
const EXPAND_FILL_THRESHOLD := 0.72
const BASE_STEP_TIME := 0.15
const MAX_FOODS := 3
const OTHERS_VANISH_CHANCE := 0.5
const TWO_FOODS_CHANCE := 0.25
const THREE_FOODS_CHANCE := 0.08
const DIFF_HARD := 2

# 9:16-Hochformat-Regeln (9 / 16 = 0.5625)
const TARGET_ASPECT_9_16 := 9.0 / 16.0
const MIN_PORTRAIT_RATIO := 0.42
const MAX_PORTRAIT_RATIO := 0.72

# Arcade-Farbpalette
const COL_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_BOARD_A := Color(0.09, 0.11, 0.17, 1.0)
const COL_BOARD_B := Color(0.11, 0.13, 0.20, 1.0)
const COL_GRID := Color(1.0, 1.0, 1.0, 0.04)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.85)
const COL_SNAKE_HEAD := Color(0.25, 1.0, 0.58, 1.0)
const COL_SNAKE_TAIL := Color(0.08, 0.68, 0.45, 1.0)
const COL_MOUTH_INSIDE := Color(0.65, 0.08, 0.18, 1.0)
const COL_FOOD := Color(1.0, 0.26, 0.45, 1.0)
const COL_FOOD_GLOW := Color(1.0, 0.26, 0.45, 0.24)
const COL_GOLD := Color(1.0, 0.82, 0.18, 1.0)
const COL_GOLD_GLOW := Color(1.0, 0.82, 0.18, 0.30)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color

var grid_size: int = INITIAL_GRID_SIZE
var expansions: int = 0
var step_time: float = BASE_STEP_TIME
var snake: Array[Vector2i] = []
var prev_snake: Array[Vector2i] = []
var direction: Vector2i = Vector2i.RIGHT
var input_queue: Array[Vector2i] = []
var foods: Array[Vector2i] = []
var timer: float = 0.0
var anim_clock: float = 0.0
var mouth_open_t: float = 0.0
var score: int = 0
var game_over: bool = false
var _revive_loading: bool = false
var _btn_revive: Rect2 = Rect2()
var _btn_restart: Rect2 = Rect2()
var _score_submitted: bool = false
var _is_new_record: bool = false
var _record_best_val: int = 0
var _record_prev_best_val: int = 0
var _has_hm_error: bool = false
var _was_logged_in: bool = false
var swipe_start: Vector2 = Vector2.ZERO
var _used_touch_input: bool = false

# Juice: Partikel & Screen-Shake
var particles: Array[Particle] = []
var shake_strength: float = 0.0

# Sounds & Hintergrundmusik
var _sfx_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	randomize()
	_setup_audio()
	_connect_overlay_audio()
	_connect_overlay_language()

	var overlay := _get_overlay()
	if overlay != null:
		if overlay.has_signal("difficulty_changed") and not overlay.difficulty_changed.is_connected(_on_difficulty_changed):
			overlay.difficulty_changed.connect(_on_difficulty_changed)
		_on_difficulty_changed(_get_difficulty_index())
	else:
		step_time = BASE_STEP_TIME

	_start_new_run()
	refresh_translations()
	call_deferred("_sync_music")
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)


func _get_ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func _can_offer_revive() -> bool:
	if not game_over or not _is_portrait_9_16_allowed():
		return false
	var ads := _get_ads_manager()
	if ads == null or not ads.has_method("can_show_revive_ad"):
		return false
	return _to_bool(ads.call("can_show_revive_ad", true))


func _start_revive_ad() -> void:
	if _revive_loading or not _can_offer_revive():
		return
	var ads := _get_ads_manager()
	if ads == null or not ads.has_method("request_revive_ad"):
		return

	_revive_loading = true
	queue_redraw()

	ads.call("request_revive_ad", true)
	var rewarded := false
	if ads.has_signal("rewarded_finished"):
		rewarded = _to_bool(await ads.rewarded_finished)

	_revive_loading = false
	if rewarded and game_over:
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false

	var cur_len: int = maxi(snake.size(), 3)
	var mid := int(grid_size / 2.0)
	var revived_snake: Array[Vector2i] = []

	for i in range(cur_len):
		var candidate := Vector2i(mid - i, mid)
		if candidate.x < 0:
			candidate.x = 0
		if candidate.x >= grid_size:
			candidate.x = grid_size - 1
		if candidate.y < 0:
			candidate.y = 0
		if candidate.y >= grid_size:
			candidate.y = grid_size - 1
		if not revived_snake.has(candidate):
			revived_snake.append(candidate)

	if revived_snake.is_empty():
		revived_snake = [Vector2i(mid, mid), Vector2i(mid - 1, mid), Vector2i(mid - 2, mid)]

	snake = revived_snake
	prev_snake = snake.duplicate()
	direction = Vector2i.RIGHT
	input_queue.clear()
	foods.clear()
	timer = 0.0
	mouth_open_t = 0.0
	game_over = false
	_revive_loading = false
	_score_submitted = false
	_is_new_record = false
	_record_best_val = 0
	_record_prev_best_val = 0
	_has_hm_error = false
	_was_logged_in = false
	shake_strength = 0.0
	spawn_foods()
	_spawn_burst(Vector2(snake[0]) + Vector2(0.5, 0.5), COL_SNAKE_HEAD, 18)
	_play_sfx("expand")
	_sync_music()
	queue_redraw()


func _to_bool(val: Variant) -> bool:
	if val == null:
		return false
	if val is bool:
		return val
	if val is int or val is float:
		return val != 0
	if val is String:
		match val.strip_edges().to_lower():
			"true", "1", "yes", "on":
				return true
			_:
				return false
	return false


func _expand_outward_by_step(keep_existing_foods: bool) -> void:
	if grid_size >= MAX_GRID_SIZE:
		return
	var old_size: int = grid_size
	grid_size = mini(grid_size + EXPAND_STEP, MAX_GRID_SIZE)
	if grid_size == old_size:
		return
	expansions += 1
	var offset: int = int((grid_size - old_size) / 2.0)
	for i in range(snake.size()):
		snake[i] += Vector2i(offset, offset)
	for i in range(prev_snake.size()):
		prev_snake[i] += Vector2i(offset, offset)

	if keep_existing_foods:
		for i in range(foods.size()):
			foods[i] += Vector2i(offset, offset)
	else:
		foods.clear()
		spawn_foods()

	shake_strength = maxf(shake_strength, 5.0)
	_spawn_burst(Vector2(snake[0]) + Vector2(0.5, 0.5), COL_ACCENT, 20)
	_play_sfx("expand")


func _restart_after_game_over() -> void:
	_start_new_run()


func _connect_overlay_language() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(_locale_code: String) -> void:
	refresh_translations()


func refresh_translations() -> void:
	queue_redraw()


func _on_viewport_resized() -> void:
	queue_redraw()
	_sync_music()


func _is_mobile_or_tablet() -> bool:
	var os_name := OS.get_name().to_lower()
	if os_name in ["android", "ios"]:
		return true
	return DisplayServer.is_touchscreen_available()


func _is_portrait_9_16_allowed() -> bool:
	if not _is_mobile_or_tablet():
		return false
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return false
	if vp.y <= vp.x:
		return false
	var ratio: float = vp.x / vp.y
	return ratio >= MIN_PORTRAIT_RATIO and ratio <= MAX_PORTRAIT_RATIO


func _get_orientation_block_reason() -> String:
	if not _is_mobile_or_tablet():
		return tr("SNAKE_MOBILE_ONLY")
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		return tr("SNAKE_ROTATE_9_16")
	return tr("SNAKE_PLAY_9_16")


func _get_round_score_text() -> String:
	if not _score_submitted:
		return ""
	return tr("SNAKE_ROUND_SCORE") % score


func _get_record_status_text() -> String:
	if not _score_submitted:
		return ""
	if _has_hm_error:
		return tr("SNAKE_HM_MISSING")
	if _is_new_record:
		return tr("SNAKE_NEW_RECORD") % [_record_best_val, _record_prev_best_val]
	return tr("SNAKE_RECORD_KEPT") % [_record_best_val, _record_best_val]


func _get_sync_hint_text() -> String:
	if not _score_submitted:
		return ""
	if _has_hm_error:
		return tr("SNAKE_HM_CHECK_AUTOLOAD")
	return tr("SNAKE_SYNC_ONLINE") if _was_logged_in else tr("SNAKE_SYNC_LOCAL")


func _get_play_area_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var area_h: float = vp.y
	var area_w: float = area_h * TARGET_ASPECT_9_16
	if area_w > vp.x:
		area_w = vp.x
		area_h = area_w / TARGET_ASPECT_9_16
	var pos := Vector2((vp.x - area_w) * 0.5, (vp.y - area_h) * 0.5).floor()
	return Rect2(pos, Vector2(area_w, area_h).floor())


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _get_highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	var found := get_tree().root.find_child("HighscoreManager", true, false)
	return found


func _parse_diff_value(val: Variant) -> int:
	if val is int or val is float:
		return clampi(int(val), 0, 2)
	if val is String:
		match val.strip_edges().to_lower():
			"leicht", "easy", "0":
				return 0
			"normal", "medium", "1":
				return 1
			"schwer", "hard", "2":
				return 2
	return -1


func _get_difficulty_index() -> int:
	var overlay := _get_overlay()
	if overlay != null:
		for prop in ["difficulty", "difficulty_index", "selected_diff", "current_difficulty"]:
			if prop in overlay:
				var parsed := _parse_diff_value(overlay.get(prop))
				if parsed != -1:
					return parsed
		if overlay.has_method("get_difficulty_index"):
			var m_val: Variant = overlay.call("get_difficulty_index")
			var parsed_m := _parse_diff_value(m_val)
			if parsed_m != -1:
				return parsed_m
	return 1


func _is_hard_mode() -> bool:
	return _get_difficulty_index() == DIFF_HARD


func _submit_run_highscore() -> void:
	if _score_submitted:
		return
	_score_submitted = true
	_has_hm_error = false
	_is_new_record = false
	_record_best_val = score
	_record_prev_best_val = score
	_was_logged_in = false

	var diff_idx: int = _get_difficulty_index()
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("record_score"):
		overlay.call("record_score", score, diff_idx, GAME_KEY)

	var hm := _get_highscore_manager()
	if hm == null:
		_has_hm_error = true
		push_warning("[Snake] %s" % tr("SNAKE_HM_MISSING"))
		return

	print("[Snake] Submit Score=%d | diff_idx=%d | game=%s" % [score, diff_idx, GAME_KEY])

	var old_best: int = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else 0
	var is_new_best: bool = false
	if hm.has_method("submit_run_score"):
		is_new_best = _to_bool(hm.call("submit_run_score", score, diff_idx, GAME_KEY))

	var new_best: int = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else maxi(old_best, score)
	var logged_in: bool = _to_bool(hm.get("is_logged_in")) if "is_logged_in" in hm else false

	_is_new_record = is_new_best
	_record_best_val = new_best
	_record_prev_best_val = old_best
	_was_logged_in = logged_in
	print("[Snake] Score=%d | new_best=%d | logged_in=%s" % [score, new_best, str(logged_in)])


func _connect_overlay_audio() -> void:
	var overlay := _get_overlay()
	if overlay == null:
		return
	if overlay.has_signal("music_volume_changed") and not overlay.music_volume_changed.is_connected(_on_overlay_audio_changed):
		overlay.music_volume_changed.connect(_on_overlay_audio_changed)
	if overlay.has_signal("sfx_volume_changed") and not overlay.sfx_volume_changed.is_connected(_on_overlay_audio_changed):
		overlay.sfx_volume_changed.connect(_on_overlay_audio_changed)
	if overlay.has_signal("sound_changed") and not overlay.sound_changed.is_connected(_on_overlay_sound_changed):
		overlay.sound_changed.connect(_on_overlay_sound_changed)
	_apply_volumes()


func _on_overlay_audio_changed(_vol: int) -> void:
	_apply_volumes()
	_sync_music()


func _on_overlay_sound_changed(_enabled: bool) -> void:
	_apply_volumes()
	_sync_music()


func _music_vol_0_100() -> int:
	var overlay := _get_overlay()
	if overlay != null:
		if "sound" in overlay and not _to_bool(overlay.get("sound")):
			return 0
		if "music_volume" in overlay:
			return clampi(int(overlay.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var overlay := _get_overlay()
	if overlay != null:
		if "sound" in overlay and not _to_bool(overlay.get("sound")):
			return 0
		if "sfx_volume" in overlay:
			return clampi(int(overlay.sfx_volume), 0, 100)
	return 80


func _vol_to_db(vol: int, base_scale: float) -> float:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("volume_to_db"):
		return float(overlay.volume_to_db(vol, base_scale))
	var clamped := clampi(vol, 0, 100)
	if clamped <= 0 or base_scale <= 0.0:
		return -80.0
	var linear := (float(clamped) / 100.0) * base_scale
	return linear_to_db(maxf(linear, 0.0001))


func _apply_volumes() -> void:
	var m_vol := _music_vol_0_100()
	var s_vol := _sfx_vol_0_100()
	if is_instance_valid(_music_player):
		if m_vol <= 0:
			_music_player.volume_db = -80.0
			if _music_player.playing:
				_music_player.stop()
		else:
			_music_player.volume_db = _vol_to_db(m_vol, 0.22)
	if is_instance_valid(_sfx_player):
		if s_vol <= 0:
			_sfx_player.volume_db = -80.0
			if _sfx_player.playing:
				_sfx_player.stop()
		else:
			_sfx_player.volume_db = _vol_to_db(s_vol, 0.50)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	add_child(_sfx_player)
	for n in ["turn", "eat", "expand", "game_over"]:
		_sfx_cache[n] = _build_tone_stream(n)

	_music_stream = _build_music_stream()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.stream = _music_stream
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)
	_apply_volumes()


func _on_music_finished() -> void:
	if not is_inside_tree() or not is_instance_valid(_music_player):
		return
	if _music_vol_0_100() <= 0 or not _is_portrait_9_16_allowed():
		return
	if _music_player.stream == null and _music_stream != null:
		_music_player.stream = _music_stream
	if _music_player.stream != null:
		_music_player.play()


func _build_tone_stream(n: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.12
	var f0 := 520.0
	var f1 := 520.0
	var amp := 0.30
	var wave := "sine"
	match n:
		"turn":
			dur = 0.035; f0 = 380.0; f1 = 460.0; wave = "tri"; amp = 0.16
		"eat":
			dur = 0.12; f0 = 660.0; f1 = 1120.0; wave = "tri"; amp = 0.30
		"expand":
			dur = 0.28; f0 = 440.0; f1 = 880.0; wave = "tri"; amp = 0.32
		"game_over":
			dur = 0.32; f0 = 240.0; f1 = 75.0; wave = "tri"; amp = 0.36

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var freq: float = lerpf(f0, f1, prog)
		if n == "expand":
			freq = 440.0 if prog < 0.5 else 659.25
		phase += TAU * freq / float(mix_rate)
		var raw: float = sin(phase)
		if wave == "tri":
			raw = absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0
		var env: float = (1.0 - prog) * minf(1.0, prog * 30.0)
		var v: int = clampi(int(raw * amp * env * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _build_music_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var bpm := 112.0
	var beat_dur := 60.0 / bpm
	var beats := 16
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_notes := [98.0, 98.0, 110.0, 130.81, 146.83, 130.81, 110.0, 98.0]
	var arp_notes := [392.0, 493.88, 587.33, 659.25, 587.33, 493.88, 440.0, 493.88]

	var p_bass := 0.0
	var p_arp := 0.0
	var p_pad1 := 0.0
	var p_pad2 := 0.0

	for i in samples:
		var t := float(i) / float(mix_rate)
		var beat_pos := t / beat_dur
		var step_idx := int(beat_pos * 2.0) % 8
		var step_frac := fposmod(beat_pos * 2.0, 1.0)

		var f_bass: float = bass_notes[step_idx]
		var f_arp: float = arp_notes[step_idx]

		p_bass += TAU * f_bass / float(mix_rate)
		p_arp += TAU * f_arp / float(mix_rate)
		p_pad1 += TAU * 196.0 / float(mix_rate)
		p_pad2 += TAU * 293.66 / float(mix_rate)

		var env_step := 1.0 - step_frac * 0.72
		var pad := (sin(p_pad1) * 0.7 + sin(p_pad2) * 0.5) * 0.075
		var bass := sin(p_bass) * env_step * 0.12
		var arp := sin(p_arp) * env_step * 0.075

		var mix := clampf(pad + bass + arp, -0.85, 0.85)
		pcm.encode_s16(i * 2, int(mix * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _sync_music() -> void:
	_apply_volumes()
	if not is_inside_tree() or not is_instance_valid(_music_player):
		return
	if _music_vol_0_100() <= 0 or not _is_portrait_9_16_allowed():
		if _music_player.playing:
			_music_player.stop()
		return
	if _music_player.stream == null and _music_stream != null:
		_music_player.stream = _music_stream
	if not _music_player.playing:
		_music_player.play()


func _play_sfx(n: String) -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0 or not _is_portrait_9_16_allowed():
		return
	if not is_instance_valid(_sfx_player):
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st != null:
		_sfx_player.stop()
		_sfx_player.stream = st
		_sfx_player.play()


func _on_difficulty_changed(_level: int) -> void:
	var mult: float = 1.0
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("speed_multiplier"):
		var raw_mult: float = float(overlay.speed_multiplier())
		if is_finite(raw_mult) and raw_mult > 0.0:
			mult = raw_mult
	var computed_step: float = BASE_STEP_TIME / maxf(mult, 0.1)
	step_time = computed_step if is_finite(computed_step) and computed_step > 0.0 else BASE_STEP_TIME

	if not _is_hard_mode() and not game_over:
		while foods.size() > 1:
			foods.pop_back()
		if foods.is_empty() and not snake.is_empty():
			add_food()


func _start_new_run() -> void:
	grid_size = INITIAL_GRID_SIZE
	expansions = 0
	var mid := int(grid_size / 2.0)
	snake = [Vector2i(mid, mid), Vector2i(mid - 1, mid), Vector2i(mid - 2, mid)]
	prev_snake = snake.duplicate()
	direction = Vector2i.RIGHT
	input_queue.clear()
	foods.clear()
	particles.clear()
	timer = 0.0
	mouth_open_t = 0.0
	score = 0
	game_over = false
	_revive_loading = false
	_score_submitted = false
	_is_new_record = false
	_record_best_val = 0
	_record_prev_best_val = 0
	_has_hm_error = false
	_was_logged_in = false
	shake_strength = 0.0
	spawn_foods()
	queue_redraw()


func _process(delta: float) -> void:
	anim_clock += delta
	mouth_open_t = maxf(0.0, mouth_open_t - delta)
	if not _is_portrait_9_16_allowed():
		queue_redraw()
		return

	_update_particles(delta)
	shake_strength = maxf(shake_strength - delta * 28.0, 0.0)

	if get_tree() != null and get_tree().paused:
		get_tree().paused = false

	if game_over:
		queue_redraw()
		return

	if not is_finite(step_time) or step_time <= 0.0:
		step_time = BASE_STEP_TIME

	controls()
	timer += delta
	if timer >= step_time:
		timer = fmod(timer, step_time)
		step()
	queue_redraw()


# ---------- Steuerung ----------

func controls() -> void:
	if not _is_portrait_9_16_allowed():
		return
	queue_turn("ui_up", Vector2i.UP)
	queue_turn("ui_down", Vector2i.DOWN)
	queue_turn("ui_left", Vector2i.LEFT)
	queue_turn("ui_right", Vector2i.RIGHT)


func queue_turn(action: String, wanted: Vector2i) -> void:
	if Input.is_action_just_pressed(action):
		_push_direction(wanted)


func _handle_game_over_tap(pos: Vector2) -> void:
	if _revive_loading:
		return
	if _can_offer_revive() and _btn_revive.size.y > 0.0 and _btn_revive.has_point(pos):
		_start_revive_ad()
		return
	if _btn_restart.size.y > 0.0 and _btn_restart.has_point(pos):
		_restart_after_game_over()
		return
	_restart_after_game_over()


func _input(event: InputEvent) -> void:
	if not _is_portrait_9_16_allowed():
		return

	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and game_over and not _revive_loading:
			_restart_after_game_over()
			return

	if event is InputEventScreenTouch:
		_used_touch_input = true
		if event.pressed:
			swipe_start = event.position
		else:
			var d: Vector2 = event.position - swipe_start
			if d.length() < 30.0:
				on_tap()
			else:
				turn_by_swipe(d)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _used_touch_input:
			return
		swipe_start = event.position
		on_tap()


func turn_by_swipe(d: Vector2) -> void:
	if absf(d.x) > absf(d.y):
		_push_direction(Vector2i(signi(int(d.x)), 0))
	else:
		_push_direction(Vector2i(0, signi(int(d.y))))


func _push_direction(wanted: Vector2i) -> void:
	var reference_dir: Vector2i = input_queue.back() if not input_queue.is_empty() else direction
	if wanted != -reference_dir and wanted != reference_dir and input_queue.size() < 2:
		input_queue.append(wanted)
		_play_sfx("turn")


func on_tap() -> void:
	if swipe_start.y <= 120.0:
		return
	if game_over:
		_handle_game_over_tap(swipe_start)


# ---------- Spiellogik, Goldene Äpfel & Wachsendes Feld ----------

func _is_edge_cell(cell: Vector2i) -> bool:
	return cell.x == 0 or cell.y == 0 or cell.x == grid_size - 1 or cell.y == grid_size - 1


func _food_points(cell: Vector2i) -> int:
	return GOLD_SCORE if _is_edge_cell(cell) else SCORE_PER_FOOD


func _should_expand_board() -> bool:
	if grid_size >= MAX_GRID_SIZE:
		return false
	var total_cells: int = grid_size * grid_size
	var threshold_cells: int = int(floor(float(total_cells) * EXPAND_FILL_THRESHOLD))
	return snake.size() >= threshold_cells


func _expand_board() -> void:
	_expand_outward_by_step(false)


func step() -> void:
	if not input_queue.is_empty():
		direction = input_queue.pop_front()

	prev_snake = snake.duplicate()
	var next_head: Vector2i = snake[0] + direction
	var hit_wall: bool = next_head.x < 0 or next_head.y < 0 or next_head.x >= grid_size or next_head.y >= grid_size
	var will_eat: bool = foods.has(next_head)

	var body_to_check: Array[Vector2i] = snake.slice(0, snake.size() - 1) if not will_eat else snake
	var hit_self: bool = body_to_check.has(next_head)

	if hit_wall or hit_self:
		game_over = true
		_submit_run_highscore()
		shake_strength = 12.0
		_spawn_burst(Vector2(snake[0]) + Vector2(0.5, 0.5), COL_SNAKE_HEAD, 22)
		_play_sfx("game_over")
		return

	move(next_head, will_eat)


func move(head: Vector2i, ate: bool) -> void:
	snake.push_front(head)
	if ate:
		var gained: int = _food_points(head)
		var is_gold: bool = gained == GOLD_SCORE
		score += gained
		mouth_open_t = MOUTH_OPEN_DURATION
		shake_strength = maxf(shake_strength, 5.0 if is_gold else 3.5)
		_spawn_burst(Vector2(head) + Vector2(0.5, 0.5), COL_GOLD if is_gold else COL_FOOD, 20 if is_gold else 14)
		_play_sfx("eat")
		foods.erase(head)

		if _should_expand_board():
			_expand_board()
		elif _is_hard_mode():
			if randf() < OTHERS_VANISH_CHANCE:
				foods.clear()
			if foods.is_empty():
				spawn_foods()
		else:
			if foods.is_empty():
				add_food()
	else:
		snake.pop_back()

	while prev_snake.size() < snake.size():
		prev_snake.append(prev_snake.back())
	while prev_snake.size() > snake.size():
		prev_snake.pop_back()


func spawn_foods() -> void:
	if not _is_hard_mode():
		add_food()
		return

	var count: int = 1
	var r: float = randf()
	if r < THREE_FOODS_CHANCE:
		count = 3
	elif r < THREE_FOODS_CHANCE + TWO_FOODS_CHANCE:
		count = 2
	for i in count:
		add_food()


func add_food() -> void:
	var max_allowed: int = MAX_FOODS if _is_hard_mode() else 1
	if foods.size() >= max_allowed:
		return
	var max_cells: int = grid_size * grid_size
	if snake.size() + foods.size() >= max_cells:
		return
	var cell: Vector2i = Vector2i(randi() % grid_size, randi() % grid_size)
	while snake.has(cell) or foods.has(cell):
		cell = Vector2i(randi() % grid_size, randi() % grid_size)
	foods.append(cell)


# ---------- Partikel ----------

func _spawn_burst(grid_center: Vector2, color: Color, amount: int) -> void:
	for i in amount:
		var angle: float = randf() * TAU
		var speed: float = randf_range(1.8, 6.5)
		var p := Particle.new()
		p.pos = grid_center
		p.vel = Vector2(cos(angle), sin(angle)) * speed
		p.life = randf_range(0.25, 0.55)
		p.max_life = 0.55
		p.size = randf_range(0.14, 0.28)
		p.color = color
		particles.append(p)


func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Particle = particles[i]
		p.pos += p.vel * delta
		p.vel *= 0.90
		p.life -= delta
		if p.life <= 0.0:
			particles.remove_at(i)


# ---------- Zeichnen ----------

func _get_board_layout() -> Dictionary:
	var play_area: Rect2 = _get_play_area_rect()
	var usable_w: float = maxf(play_area.size.x - 24.0, 120.0)
	var usable_h: float = maxf(play_area.size.y - 160.0, 120.0)
	var cell: float = floorf(minf(usable_w, usable_h) / float(grid_size))
	cell = maxf(cell, 8.0)
	var board_px: float = cell * float(grid_size)
	var origin: Vector2 = (play_area.position + (play_area.size - Vector2(board_px, board_px)) * 0.5).floor()
	return {"cell": cell, "board_px": board_px, "origin": origin, "play_area": play_area}


func _draw_go_button(font: Font, rect: Rect2, label: String, border_col: Color, fill_col: Color, text_col: Color, f_size: int) -> void:
	draw_rect(rect, fill_col, true)
	draw_rect(rect, border_col, false, 2.0)
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.66), label, HORIZONTAL_ALIGNMENT_CENTER, int(rect.size.x), f_size, text_col)


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var layout: Dictionary = _get_board_layout()
	var cell: float = layout["cell"]
	var board_px: float = layout["board_px"]
	var origin: Vector2 = layout["origin"]
	var play_area: Rect2 = layout["play_area"]

	draw_rect(Rect2(Vector2.ZERO, vp), COL_BG)
	var shake_offset := Vector2(
		randf_range(-shake_strength, shake_strength),
		randf_range(-shake_strength, shake_strength)
	) if _is_portrait_9_16_allowed() else Vector2.ZERO
	var board_origin: Vector2 = origin + shake_offset

	for y in grid_size:
		for x in grid_size:
			var tile_col: Color = COL_BOARD_A if (x + y) % 2 == 0 else COL_BOARD_B
			var r := Rect2(board_origin + Vector2(x, y) * cell, Vector2(cell, cell))
			draw_rect(r, tile_col)
			draw_rect(r, COL_GRID, false, 1.0)

	var pulse: float = 0.5 + 0.5 * sin(anim_clock * 7.0)
	for f in foods:
		var is_gold: bool = _is_edge_cell(f)
		var center: Vector2 = board_origin + (Vector2(f) + Vector2(0.5, 0.5)) * cell
		var glow_radius: float = cell * ((0.54 if is_gold else 0.48) + pulse * 0.14)
		var core_radius: float = cell * ((0.36 if is_gold else 0.33) + pulse * 0.05)
		draw_circle(center, glow_radius, COL_GOLD_GLOW if is_gold else COL_FOOD_GLOW)
		draw_circle(center, core_radius, COL_GOLD if is_gold else COL_FOOD)
		if is_gold:
			draw_arc(center, core_radius * 0.92, 0.0, TAU, 16, Color(1.0, 0.96, 0.72, 0.85), 1.4)
		draw_circle(center - Vector2(core_radius * 0.32, core_radius * 0.32), core_radius * 0.24, Color(1.0, 1.0, 1.0, 0.8))

	var t: float = 1.0 if game_over else clampf(timer / maxf(step_time, 0.001), 0.0, 1.0)
	var count: int = snake.size()
	for i in range(count - 1, -1, -1):
		var start_cell: Vector2 = Vector2(prev_snake[min(i, prev_snake.size() - 1)])
		var end_cell: Vector2 = Vector2(snake[i])
		var interp_cell: Vector2 = start_cell.lerp(end_cell, t)
		var seg_center: Vector2 = board_origin + (interp_cell + Vector2(0.5, 0.5)) * cell

		var ratio: float = float(i) / float(max(count - 1, 1))
		var seg_col: Color = COL_SNAKE_HEAD.lerp(COL_SNAKE_TAIL, ratio)
		var radius_factor: float = lerpf(0.45, 0.31, ratio)
		var radius: float = cell * radius_factor

		draw_circle(seg_center, radius, seg_col)
		if i > 0:
			var prev_i: int = i - 1
			var p_start: Vector2 = Vector2(prev_snake[min(prev_i, prev_snake.size() - 1)])
			var p_end: Vector2 = Vector2(snake[prev_i])
			var prev_center: Vector2 = board_origin + (p_start.lerp(p_end, t) + Vector2(0.5, 0.5)) * cell
			var prev_radius: float = cell * lerpf(0.45, 0.31, float(prev_i) / float(max(count - 1, 1)))
			draw_line(seg_center, prev_center, seg_col, (radius + prev_radius) * 0.92, true)
		else:
			_draw_snake_head_details(seg_center, radius, direction, interp_cell)

	for p in particles:
		var alpha: float = clampf(p.life / p.max_life, 0.0, 1.0)
		var p_pos: Vector2 = board_origin + p.pos * cell
		var p_size: float = p.size * cell * alpha
		var p_col: Color = p.color
		p_col.a *= alpha
		draw_rect(Rect2(p_pos - Vector2(p_size, p_size) * 0.5, Vector2(p_size, p_size)), p_col)

	draw_rect(Rect2(board_origin, Vector2(board_px, board_px)), COL_BORDER, false, 2.5)

	var font: Font = ThemeDB.fallback_font
	var font_size: int = clampi(int(cell * 0.72), 15, 26)
	var badge_text: String = "%s %d  •  %s %dx%d" % [tr("HUD_SCORE"), score, tr("SNAKE_GRID"), grid_size, grid_size]
	var text_size: Vector2 = font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var badge_pos: Vector2 = board_origin + Vector2(10.0, 10.0)
	var badge_rect := Rect2(badge_pos, text_size + Vector2(20.0, 10.0))
	draw_rect(badge_rect, Color(0.04, 0.05, 0.09, 0.78), true)
	draw_rect(badge_rect, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	draw_string(font, badge_pos + Vector2(10.0, text_size.y + 2.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COL_ACCENT)

	_btn_revive = Rect2()
	_btn_restart = Rect2()

	if game_over:
		draw_rect(Rect2(board_origin, Vector2(board_px, board_px)), Color(0.02, 0.03, 0.06, 0.74))
		var title_size: int = clampi(int(cell * 1.15), 22, 42)
		var sub_size: int = clampi(int(cell * 0.62), 14, 22)
		var small_size: int = maxi(13, sub_size - 2)
		var y_cursor: float = board_origin.y + board_px * 0.20

		draw_string(font, Vector2(board_origin.x, y_cursor), tr("GAME_OVER"), HORIZONTAL_ALIGNMENT_CENTER, int(board_px), title_size, COL_TEXT)
		y_cursor += title_size + 10.0

		var round_txt := _get_round_score_text()
		if not round_txt.is_empty():
			draw_string(font, Vector2(board_origin.x, y_cursor), round_txt, HORIZONTAL_ALIGNMENT_CENTER, int(board_px), sub_size, COL_ACCENT)
			y_cursor += sub_size + 6.0

		var rec_txt := _get_record_status_text()
		if not rec_txt.is_empty():
			draw_string(font, Vector2(board_origin.x, y_cursor), rec_txt, HORIZONTAL_ALIGNMENT_CENTER, int(board_px), small_size, COL_SNAKE_HEAD)
			y_cursor += small_size + 5.0

		var sync_txt := _get_sync_hint_text()
		if not sync_txt.is_empty():
			draw_string(font, Vector2(board_origin.x, y_cursor), sync_txt, HORIZONTAL_ALIGNMENT_CENTER, int(board_px), small_size, COL_TEXT)
			y_cursor += small_size + 12.0

		var btn_w: float = clampf(board_px * 0.74, 170.0, 320.0)
		var btn_h: float = clampf(cell * 1.35, 36.0, 48.0)
		var btn_x: float = board_origin.x + (board_px - btn_w) * 0.5
		var btn_font_size: int = clampi(int(btn_h * 0.42), 13, 20)

		if _can_offer_revive():
			_btn_revive = Rect2(btn_x, y_cursor, btn_w, btn_h)
			var ads := _get_ads_manager()
			var rem: int = int(ads.call("get_remaining_revives")) if (ads != null and ads.has_method("get_remaining_revives")) else 3
			var rev_label: String = tr("REVIVE_LOADING") if _revive_loading else (tr("REVIVE_BTN") % rem)
			_draw_go_button(font, _btn_revive, rev_label, COL_BORDER, Color(0.08, 0.18, 0.22, 0.95), COL_ACCENT, btn_font_size)
			y_cursor += btn_h + 10.0

		_btn_restart = Rect2(btn_x, y_cursor, btn_w, btn_h)
		_draw_go_button(font, _btn_restart, tr("RESTART_BTN"), COL_ACCENT, Color(0.09, 0.12, 0.20, 0.92), COL_TEXT, btn_font_size)
		y_cursor += btn_h + 16.0

		draw_string(font, Vector2(board_origin.x, y_cursor), tr("SNAKE_TAP_RESTART"), HORIZONTAL_ALIGNMENT_CENTER, int(board_px), small_size, COL_ACCENT)

	if not _is_portrait_9_16_allowed():
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.06, 0.88))
		var box_w: float = minf(play_area.size.x, vp.x) - 32.0
		var box_x: float = (vp.x - box_w) * 0.5
		var t_size: int = clampi(int(vp.y * 0.032), 20, 34)
		var m_size: int = clampi(int(vp.y * 0.022), 15, 22)
		var y_msg: float = vp.y * 0.42
		draw_string(font, Vector2(box_x, y_msg), tr("SNAKE_PORTRAIT_ONLY_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), t_size, COL_ACCENT)
		y_msg += t_size + 14.0
		draw_string(font, Vector2(box_x, y_msg), _get_orientation_block_reason(), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), m_size, COL_TEXT)


func _draw_snake_head_details(head_center: Vector2, head_radius: float, dir: Vector2i, interp_cell: Vector2) -> void:
	var f_dir: Vector2 = Vector2(dir).normalized()
	if f_dir.length_squared() < 0.01:
		f_dir = Vector2.RIGHT
	var perp := Vector2(-f_dir.y, f_dir.x)

	var near_food := false
	for f in foods:
		if interp_cell.distance_to(Vector2(f)) < 1.35:
			near_food = true
			break

	var eat_ratio: float = clampf(mouth_open_t / MOUTH_OPEN_DURATION, 0.0, 1.0)
	var open_amount: float = maxf(eat_ratio, 0.45 if near_food else 0.0)

	if open_amount > 0.02:
		var mouth_center: Vector2 = head_center + f_dir * (head_radius * 0.62)
		var mouth_w: float = head_radius * (0.45 + 0.35 * open_amount)
		var mouth_h: float = head_radius * (0.25 + 0.45 * open_amount)
		var mouth_poly := PackedVector2Array([
			mouth_center - f_dir * (mouth_w * 0.4) - perp * mouth_h,
			mouth_center + f_dir * (mouth_w * 0.65) - perp * (mouth_h * 0.55),
			mouth_center + f_dir * (mouth_w * 0.65) + perp * (mouth_h * 0.55),
			mouth_center - f_dir * (mouth_w * 0.4) + perp * mouth_h,
		])
		draw_colored_polygon(mouth_poly, COL_MOUTH_INSIDE)
		var closed_mouth := PackedVector2Array(mouth_poly)
		closed_mouth.append(mouth_poly[0])
		draw_polyline(closed_mouth, Color(1.0, 0.85, 0.88, 0.9), 1.4, true)

	var eye_offset_forward: float = head_radius * 0.22
	var eye_offset_side: float = head_radius * 0.46
	var eye_r: float = maxf(head_radius * 0.24, 2.0)
	var pupil_r: float = maxf(eye_r * 0.55, 1.2)

	for side in [-1.0, 1.0]:
		var eye_pos: Vector2 = head_center + f_dir * eye_offset_forward + perp * (eye_offset_side * side)
		draw_circle(eye_pos, eye_r, Color.WHITE)
		draw_circle(eye_pos + f_dir * (eye_r * 0.25), pupil_r, Color(0.05, 0.07, 0.12))

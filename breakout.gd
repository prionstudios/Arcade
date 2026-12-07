extends Node2D

const GAME_KEY := "breakout"

const BASE_PADDLE := Vector2(215.0, 32.0)
const BALL_RADIUS := 8.0
const MAX_BALLS := 8
const MULTIBALL_EVERY_BRICKS := 25

const ROWS := 10
const COLS := 14
const BRICK_H := 22.0
const GAP := 3.0
const MARGIN := 18.0
const DRAG_TAP_THRESHOLD := 10.0

const BASE_BALL_SPEED := 420.0
const DROP_CHANCE := 0.018
const GUARANTEED_DROP_EVERY := 15
const DROP_SPEED := 175.0
const MAGNET_RADIUS := 95.0
const MAGNET_PULL_SPEED := 240.0
const EFFECT_TIME := 10.0
const FIRE_TIME := 7.0
const MAX_LIVES := 6

const DIFF_EASY := 0
const DIFF_NORMAL := 1
const DIFF_HARD := 2
const DIFF_KEYS: Array[String] = ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]
const DIFF_FALLBACKS: Array[String] = ["Leicht", "Normal", "Schwer"]

const WIDE := 0
const SLOW := 1
const FIRE := 2
const LIFE := 3
const MULTI := 4
const DROP_COLORS: Array[Color] = [
	Color(0.25, 1.0, 0.58, 1.0),
	Color(0.24, 0.88, 0.98, 1.0),
	Color(1.0, 0.26, 0.45, 1.0),
	Color(1.0, 0.82, 0.25, 1.0),
	Color(0.95, 0.42, 0.85, 1.0),
]
const DROP_LETTERS: Array[String] = ["B", "S", "F", "+", "M"]

# Gemeinsame Arcade-Farbpalette
const COL_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.55)
const COL_PADDLE := Color(0.95, 0.97, 1.0, 1.0)
const COL_WIDE := Color(0.25, 1.0, 0.58, 1.0)
const COL_FIRE := Color(1.0, 0.26, 0.45, 1.0)
const COL_SLOW := Color(0.24, 0.88, 0.98, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)

class BallData:
	var pos: Vector2
	var vel: Vector2

class DropData:
	var pos: Vector2
	var type: int

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color

@export var is_bot_match: bool = true

var screen: Vector2
var top_hud_offset: float = 110.0
var difficulty: int = DIFF_NORMAL
var diff_btn_rect := Rect2()
var revive_btn_rect := Rect2()
var _revive_loading: bool = false

var paddle_x: float = 0.0
var paddle_y: float = 0.0
var paddle_w: float = 215.0
var base_paddle_w: float = 215.0

var _pointer_down: bool = false
var _pointer_moved: bool = false
var _pointer_start: Vector2 = Vector2.ZERO

var balls: Array[BallData] = []
var base_speed: float = 425.0
var speed_bonus: float = 0.0
var launched: bool = false

var bricks: Array[Rect2] = []
var brick_colors: Array[Color] = []
var drops: Array[DropData] = []
var particles: Array[Particle] = []

var score: int = 0
var run_time: float = 0.0
var last_speed_bonus_points: int = 0
var lives: int = 3
var start_lives: int = 3
var game_over: bool = false
var won: bool = false

var bricks_broken: int = 0
var kills_since_drop: int = 0
var drop_pulse_t: float = 0.0
var multiball_banner_t: float = 0.0
var shake_strength: float = 0.0
var wide_t: float = 0.0
var slow_t: float = 0.0
var fire_t: float = 0.0

# Sounds & Hintergrundmusik
var _sfx_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	randomize()
	_setup_audio()
	_refresh_screen_size(true)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_size_changed):
		vp.size_changed.connect(_on_size_changed)

	var overlay := _get_overlay()
	if overlay != null:
		if overlay.has_signal("language_changed") and not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)
		if overlay.has_signal("difficulty_changed") and not overlay.difficulty_changed.is_connected(_on_external_difficulty_changed):
			overlay.difficulty_changed.connect(_on_external_difficulty_changed)
		if overlay.has_signal("music_volume_changed") and not overlay.music_volume_changed.is_connected(_on_overlay_audio_changed):
			overlay.music_volume_changed.connect(_on_overlay_audio_changed)
		if overlay.has_signal("sfx_volume_changed") and not overlay.sfx_volume_changed.is_connected(_on_overlay_audio_changed):
			overlay.sfx_volume_changed.connect(_on_overlay_audio_changed)
		if overlay.has_signal("sound_changed") and not overlay.sound_changed.is_connected(_on_overlay_sound_changed):
			overlay.sound_changed.connect(_on_overlay_sound_changed)
		if "difficulty" in overlay:
			initial_level_from_overlay(overlay)

	var initial_level: int = DIFF_NORMAL
	if overlay != null and "difficulty" in overlay:
		initial_level = clampi(int(overlay.difficulty), DIFF_EASY, DIFF_HARD)

	_apply_difficulty(initial_level, false, false)
	_sync_music()
	refresh_translations()


func initial_level_from_overlay(overlay: Node) -> void:
	if overlay != null and "difficulty" in overlay:
		difficulty = clampi(int(overlay.difficulty), DIFF_EASY, DIFF_HARD)


func _can_offer_revive() -> bool:
	if not game_over or won:
		return false
	if not has_node("/root/AdManager"):
		return false
	return AdsManager.can_show_revive_ad(is_bot_match)


func _start_revive_ad() -> void:
	if _revive_loading or not _can_offer_revive():
		return
	_revive_loading = true
	queue_redraw()

	AdsManager.request_revive_ad(is_bot_match)
	var rewarded: bool = await AdsManager.rewarded_finished

	_revive_loading = false
	if rewarded and game_over and not won:
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	game_over = false
	won = false
	lives = 1
	multiball_banner_t = 0.0
	shake_strength = 0.0
	_pointer_down = false
	_pointer_moved = false
	_reset_balls()
	_sync_music()
	queue_redraw()


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _t(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _on_overlay_language_changed(_locale_code: String = "") -> void:
	refresh_translations()


func refresh_translations() -> void:
	queue_redraw()


func _difficulty_name(level: int) -> String:
	var idx: int = clampi(level, DIFF_EASY, DIFF_HARD)
	return _t(DIFF_KEYS[idx], DIFF_FALLBACKS[idx])


func _on_overlay_audio_changed(_vol: int) -> void:
	_apply_volumes()
	_sync_music()


func _on_overlay_sound_changed(_enabled: bool) -> void:
	_apply_volumes()
	_sync_music()


func _music_vol_0_100() -> int:
	var overlay := _get_overlay()
	if overlay != null:
		if "sound" in overlay and not bool(overlay.sound):
			return 0
		if "music_volume" in overlay:
			return clampi(int(overlay.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var overlay := _get_overlay()
	if overlay != null:
		if "sound" in overlay and not bool(overlay.sound):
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
	return linear_to_db(maxf((float(clamped) / 100.0) * base_scale, 0.0001))


func _apply_volumes() -> void:
	var m_vol := _music_vol_0_100()
	var s_vol := _sfx_vol_0_100()

	if is_instance_valid(_music_player):
		if m_vol <= 0:
			_music_player.volume_db = -80.0
			if _music_player.playing:
				_music_player.stop()
		else:
			_music_player.volume_db = _vol_to_db(m_vol, 0.25)

	if is_instance_valid(_sfx_player):
		if s_vol <= 0:
			_sfx_player.volume_db = -80.0
			if _sfx_player.playing:
				_sfx_player.stop()
		else:
			_sfx_player.volume_db = _vol_to_db(s_vol, 0.50)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	for n in ["launch", "wall", "paddle", "brick", "power", "multiball", "lost_ball", "win", "game_over"]:
		_sfx_cache[n] = _build_tone_stream(n)

	_music_stream = _build_music_stream()
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _music_stream
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)
	_apply_volumes()


func _on_music_finished() -> void:
	if not is_inside_tree() or not is_instance_valid(_music_player):
		return
	if _music_vol_0_100() <= 0:
		return
	if _music_player.stream == null and _music_stream != null:
		_music_player.stream = _music_stream
	if _music_player.stream != null:
		_music_player.play()


func _build_tone_stream(n: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.09
	var f0 := 440.0
	var f1 := 520.0
	var amp := 0.26
	var wave := "sine"

	match n:
		"launch":
			dur = 0.11; f0 = 380.0; f1 = 760.0; wave = "tri"; amp = 0.26
		"wall":
			dur = 0.04; f0 = 260.0; f1 = 210.0; wave = "sine"; amp = 0.18
		"paddle":
			dur = 0.065; f0 = 460.0; f1 = 680.0; wave = "tri"; amp = 0.26
		"brick":
			dur = 0.075; f0 = 587.33; f1 = 880.0; wave = "sine"; amp = 0.24
		"power":
			dur = 0.18; f0 = 523.25; f1 = 1046.5; wave = "sine"; amp = 0.30
		"multiball":
			dur = 0.24; f0 = 440.0; f1 = 1174.66; wave = "tri"; amp = 0.32
		"lost_ball":
			dur = 0.18; f0 = 280.0; f1 = 110.0; wave = "tri"; amp = 0.30
		"win":
			dur = 0.36; f0 = 523.25; f1 = 1046.5; wave = "sine"; amp = 0.34
		"game_over":
			dur = 0.34; f0 = 260.0; f1 = 75.0; wave = "tri"; amp = 0.34

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var freq: float = lerpf(f0, f1, prog)
		if n == "win":
			freq = 523.25 if prog < 0.33 else (659.25 if prog < 0.66 else 1046.5)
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
	var bpm := 124.0
	var beat_dur := 60.0 / bpm
	var beats := 16
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_notes := [110.0, 110.0, 130.81, 146.83, 164.81, 146.83, 130.81, 110.0]
	var arp_notes := [440.0, 523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 493.88]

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
		p_pad1 += TAU * 220.0 / float(mix_rate)
		p_pad2 += TAU * 329.63 / float(mix_rate)

		var env_step := 1.0 - step_frac * 0.72
		var pad := (sin(p_pad1) * 0.65 + sin(p_pad2) * 0.45) * 0.07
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
	if _music_vol_0_100() <= 0:
		if _music_player.playing:
			_music_player.stop()
		return
	if _music_player.stream == null and _music_stream != null:
		_music_player.stream = _music_stream
	if not _music_player.playing:
		_music_player.play()


func _play_sfx(n: String, min_pitch: float = 0.96, max_pitch: float = 1.04) -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0:
		return
	if not is_instance_valid(_sfx_player):
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st != null:
		_sfx_player.pitch_scale = randf_range(min_pitch, max_pitch)
		_sfx_player.stream = st
		_sfx_player.play()


func _compute_top_hud_offset(sz: Vector2) -> float:
	var base_top := maxf(108.0, sz.y * 0.095)
	var safe_rect := DisplayServer.get_display_safe_area()
	if safe_rect.size.y > 0.0 and safe_rect.position.y > 0.0:
		base_top = maxf(base_top, safe_rect.position.y + 36.0)
	return minf(base_top, sz.y * 0.24)


func _paddle_default_y(sz: Vector2) -> float:
	return sz.y - 88.0


func _hud_font_size() -> int:
	return clampi(int(screen.x * 0.042), 24, 38)


func _timer_font_size() -> int:
	return clampi(int(screen.x * 0.036), 20, 32)


func _btn_font_size() -> int:
	return clampi(int(screen.x * 0.036), 20, 32)


func _timer_text_y() -> float:
	return top_hud_offset - 8.0


func _arena_top_y() -> float:
	var btn_bottom: float = diff_btn_rect.end.y if diff_btn_rect.size.y > 0.0 else (top_hud_offset + float(_btn_font_size()) + 16.0)
	return maxf(top_hud_offset + float(_hud_font_size()) + 28.0, btn_bottom + 20.0)


func _bricks_start_y() -> float:
	return _arena_top_y() + 18.0


func _clamp_paddle() -> void:
	var half_w := paddle_w * 0.5
	paddle_x = clampf(paddle_x, half_w, maxf(screen.x - half_w, half_w))


func _refresh_screen_size(initial: bool = false) -> void:
	var new_screen: Vector2 = get_viewport_rect().size
	if new_screen.x <= 10.0 or new_screen.y <= 10.0:
		new_screen = Vector2(1280.0, 720.0)
	if initial:
		screen = new_screen
		top_hud_offset = _compute_top_hud_offset(screen)
		paddle_x = screen.x * 0.5
		paddle_y = _paddle_default_y(screen)
		_clamp_paddle()
		_update_diff_button_rect()
		_update_revive_button_rect()
		return
	if new_screen == screen:
		return
	var k := Vector2(new_screen.x / screen.x, new_screen.y / screen.y)
	for i in bricks.size():
		var r: Rect2 = bricks[i]
		bricks[i] = Rect2(r.position * k, r.size * k)
	for d in drops:
		d.pos = d.pos * k
	for b in balls:
		b.pos = b.pos * k
	for p in particles:
		p.pos = p.pos * k
	screen = new_screen
	top_hud_offset = _compute_top_hud_offset(screen)
	paddle_x *= k.x
	paddle_y = _paddle_default_y(screen)
	_clamp_paddle()
	_update_diff_button_rect()
	_update_revive_button_rect()


func _update_diff_button_rect() -> void:
	var btn_w: float = clampf(screen.x * 0.34, 210.0, 320.0)
	var btn_h: float = float(_btn_font_size()) + 16.0
	var btn_y: float = _timer_text_y() + 8.0
	diff_btn_rect = Rect2(screen.x * 0.5 - btn_w * 0.5, btn_y, btn_w, btn_h)


func _update_revive_button_rect() -> void:
	var btn_w: float = clampf(screen.x * 0.52, 260.0, 440.0)
	var btn_h: float = float(_btn_font_size()) + 24.0
	var btn_y: float = screen.y * 0.56
	revive_btn_rect = Rect2(screen.x * 0.5 - btn_w * 0.5, btn_y, btn_w, btn_h)


func _on_size_changed() -> void:
	_refresh_screen_size(false)


func _sync_with_overlay() -> void:
	var overlay := _get_overlay()
	if overlay == null:
		return
	if "difficulty" in overlay:
		var overlay_level: int = clampi(int(overlay.difficulty), DIFF_EASY, DIFF_HARD)
		if overlay_level != difficulty:
			_apply_difficulty(overlay_level, not launched, false)


func _on_external_difficulty_changed(level: int) -> void:
	var clamped: int = clampi(level, DIFF_EASY, DIFF_HARD)
	_apply_difficulty(clamped, not launched, false)


func _apply_difficulty(level: int, restart: bool, push_to_overlay: bool = true) -> void:
	difficulty = clampi(level, DIFF_EASY, DIFF_HARD)
	match difficulty:
		DIFF_EASY:
			base_speed = BASE_BALL_SPEED * 0.80 + 4.0
			base_paddle_w = BASE_PADDLE.x * 1.25
			start_lives = 5
		DIFF_HARD:
			base_speed = BASE_BALL_SPEED * 1.22 + 8.0
			base_paddle_w = BASE_PADDLE.x * 0.82
			start_lives = 2
		_:
			base_speed = BASE_BALL_SPEED + 5.0
			base_paddle_w = BASE_PADDLE.x
			start_lives = 3

	var overlay := _get_overlay()
	if push_to_overlay and overlay != null:
		if overlay.has_method("set_difficulty"):
			overlay.set_difficulty(difficulty, false)
		elif "difficulty" in overlay:
			overlay.difficulty = difficulty

	lives = start_lives
	paddle_w = cur_paddle_w()
	_clamp_paddle()
	if restart:
		_new_game()
	else:
		_build_bricks()
		_reset_balls()


func _cycle_difficulty() -> void:
	_apply_difficulty((difficulty + 1) % 3, true, true)


func cur_speed() -> float:
	var mult: float = 1.0
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("speed_multiplier"):
		mult = float(overlay.speed_multiplier())
	var v: float = (base_speed * mult) + speed_bonus
	if slow_t > 0.0:
		v *= 0.70
	return v


func cur_paddle_w() -> float:
	var w: float = base_paddle_w
	if wide_t > 0.0:
		w *= 1.60
	return minf(w, screen.x * 0.85)


func _compute_clear_speed_bonus() -> int:
	var ratio: float = clampf(1.0 - (run_time / 120.0), 0.0, 1.0)
	return 200 + int(roundf(ratio * 1300.0))


func _new_game() -> void:
	_refresh_screen_size(true)
	score = 0
	run_time = 0.0
	last_speed_bonus_points = 0
	lives = start_lives
	game_over = false
	won = false
	_revive_loading = false
	speed_bonus = 0.0
	bricks_broken = 0
	kills_since_drop = 0
	drop_pulse_t = 0.0
	multiball_banner_t = 0.0
	shake_strength = 0.0
	wide_t = 0.0
	slow_t = 0.0
	fire_t = 0.0
	_pointer_down = false
	_pointer_moved = false
	drops.clear()
	particles.clear()
	_build_bricks()
	_reset_balls()
	_sync_music()


func _build_bricks() -> void:
	bricks.clear()
	brick_colors.clear()
	var row_colors: Array[Color] = [
		Color(1.0, 0.28, 0.44, 1.0),
		Color(1.0, 0.52, 0.22, 1.0),
		Color(1.0, 0.82, 0.25, 1.0),
		Color(0.25, 1.0, 0.58, 1.0),
		Color(0.24, 0.88, 0.98, 1.0),
		Color(0.32, 0.58, 1.0, 1.0),
		Color(0.76, 0.36, 1.0, 1.0),
		Color(0.95, 0.42, 0.85, 1.0),
		Color(1.0, 0.44, 0.44, 1.0),
		Color(0.45, 1.0, 0.82, 1.0),
	]
	var usable_w: float = maxf(240.0, screen.x - 2.0 * MARGIN - float(COLS - 1) * GAP)
	var bw: float = usable_w / float(COLS)
	var start_y: float = _bricks_start_y()
	var max_wall_h: float = maxf(120.0, (paddle_y - 95.0) - start_y)
	var bh: float = minf(BRICK_H, maxf(12.0, (max_wall_h - float(ROWS - 1) * GAP) / float(ROWS)))
	for r in ROWS:
		for c in COLS:
			var pos := Vector2(MARGIN + float(c) * (bw + GAP), start_y + float(r) * (bh + GAP))
			bricks.append(Rect2(pos, Vector2(bw, bh)))
			brick_colors.append(row_colors[r % row_colors.size()])


func _reset_balls() -> void:
	launched = false
	wide_t = 0.0
	slow_t = 0.0
	fire_t = 0.0
	drops.clear()
	paddle_w = cur_paddle_w()
	_clamp_paddle()
	var b := BallData.new()
	b.pos = Vector2(paddle_x, paddle_y - BALL_RADIUS - 2.0)
	b.vel = Vector2.ZERO
	balls = [b]


func _launch() -> void:
	if launched or game_over or won:
		return
	launched = true
	for b in balls:
		b.vel = Vector2(randf_range(-0.4, 0.4), -1.0).normalized() * cur_speed()
	_play_sfx("launch", 0.96, 1.04)


func _trigger_multiball() -> void:
	if balls.is_empty():
		return
	multiball_banner_t = 2.0
	shake_strength = maxf(shake_strength, 3.0)
	_play_sfx("multiball", 0.96, 1.05)
	var existing: Array[BallData] = balls.duplicate()
	for b in existing:
		if balls.size() >= MAX_BALLS:
			break
		var vel: Vector2 = b.vel
		if vel.length_squared() < 0.001:
			vel = Vector2(randf_range(-0.35, 0.35), -1.0).normalized() * cur_speed()
		var split_vel: Vector2 = vel.rotated(randf_range(-0.38, 0.38)).normalized() * cur_speed()
		var nb := BallData.new()
		nb.pos = b.pos
		nb.vel = split_vel
		balls.append(nb)


func _in_pause_area(p: Vector2) -> bool:
	return p.x > screen.x - 150.0 and p.y < top_hud_offset + 95.0


func _handle_tap_action(tap_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if _revive_loading:
		return
	if game_over and _can_offer_revive() and tap_pos.x >= 0.0 and revive_btn_rect.grow(10.0).has_point(tap_pos):
		_start_revive_ad()
		return
	if game_over or won:
		_new_game()
	elif not launched:
		_launch()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_1:
			_apply_difficulty(DIFF_EASY, true, true)
			return
		elif event.keycode == KEY_2:
			_apply_difficulty(DIFF_NORMAL, true, true)
			return
		elif event.keycode == KEY_3:
			_apply_difficulty(DIFF_HARD, true, true)
			return
		elif event.is_action_pressed("ui_accept"):
			_handle_tap_action()
			return

	if event is InputEventScreenTouch:
		if event.pressed:
			if _in_pause_area(event.position):
				return
			if diff_btn_rect.grow(10.0).has_point(event.position):
				_cycle_difficulty()
				return
			_pointer_down = true
			_pointer_moved = false
			_pointer_start = event.position
		else:
			if _pointer_down and not _pointer_moved:
				_handle_tap_action(event.position)
			_pointer_down = false
			_pointer_moved = false
		return

	if event is InputEventScreenDrag:
		if _in_pause_area(event.position):
			return
		paddle_x += event.relative.x
		_clamp_paddle()
		if _pointer_down and event.position.distance_to(_pointer_start) > DRAG_TAP_THRESHOLD:
			_pointer_moved = true
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _in_pause_area(event.position):
				return
			if diff_btn_rect.grow(8.0).has_point(event.position):
				_cycle_difficulty()
				return
			_pointer_down = true
			_pointer_moved = false
			_pointer_start = event.position
		else:
			if _pointer_down and not _pointer_moved:
				_handle_tap_action(event.position)
			_pointer_down = false
			_pointer_moved = false
		return

	if event is InputEventMouseMotion:
		if _pointer_down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and not _in_pause_area(event.position):
			paddle_x += event.relative.x
			_clamp_paddle()
			if event.position.distance_to(_pointer_start) > DRAG_TAP_THRESHOLD:
				_pointer_moved = true
		return


func _process(delta: float) -> void:
	_sync_with_overlay()
	_refresh_screen_size(false)
	_update_particles(delta)
	shake_strength = maxf(shake_strength - delta * 28.0, 0.0)

	paddle_w = cur_paddle_w()
	paddle_x += Input.get_axis("ui_left", "ui_right") * 640.0 * delta
	_clamp_paddle()

	if game_over or won:
		queue_redraw()
		return

	drop_pulse_t += delta * 6.0
	multiball_banner_t = maxf(multiball_banner_t - delta, 0.0)

	if not launched:
		for i in balls.size():
			var offset_x: float = (float(i) - float(balls.size() - 1) * 0.5) * 24.0
			balls[i].pos = Vector2(paddle_x + offset_x, paddle_y - BALL_RADIUS - 2.0)
		queue_redraw()
		return

	run_time += delta
	wide_t = maxf(wide_t - delta, 0.0)
	slow_t = maxf(slow_t - delta, 0.0)
	fire_t = maxf(fire_t - delta, 0.0)

	var spd: float = cur_speed()
	var paddle_rect := Rect2(paddle_x - paddle_w * 0.5, paddle_y, paddle_w, BASE_PADDLE.y)
	var arena_top: float = _arena_top_y()

	for b_idx in range(balls.size() - 1, -1, -1):
		var b: BallData = balls[b_idx]
		var pos: Vector2 = b.pos
		var vel: Vector2 = b.vel
		if vel.length_squared() < 0.001:
			vel = Vector2(0.0, -1.0)
		vel = vel.normalized() * spd
		pos += vel * delta

		if pos.x < BALL_RADIUS:
			pos.x = BALL_RADIUS
			vel.x = absf(vel.x)
			_play_sfx("wall", 0.95, 1.05)
		elif pos.x > screen.x - BALL_RADIUS:
			pos.x = screen.x - BALL_RADIUS
			vel.x = -absf(vel.x)
			_play_sfx("wall", 0.95, 1.05)
		if pos.y < BALL_RADIUS + arena_top:
			pos.y = BALL_RADIUS + arena_top
			vel.y = absf(vel.y)
			_play_sfx("wall", 0.96, 1.06)

		if pos.y > screen.y + BALL_RADIUS:
			_spawn_burst(Vector2(pos.x, screen.y - 6.0), COL_FIRE, 10)
			balls.remove_at(b_idx)
			continue

		if vel.y > 0.0 and paddle_rect.grow(BALL_RADIUS).has_point(pos):
			var hit_offset: float = clampf((pos.x - paddle_x) / maxf(paddle_w * 0.5, 1.0), -1.0, 1.0)
			var angle: float = hit_offset * deg_to_rad(60.0)
			vel = Vector2(sin(angle), -cos(angle)) * spd
			pos.y = paddle_y - BALL_RADIUS - 1.0
			_spawn_burst(Vector2(pos.x, paddle_y), COL_SLOW if slow_t > 0.0 else COL_PADDLE, 6)
			_play_sfx("paddle", 0.94, 1.08)

		for i in range(bricks.size() - 1, -1, -1):
			var rect: Rect2 = bricks[i]
			if not rect.grow(BALL_RADIUS).has_point(pos):
				continue
			if fire_t <= 0.0:
				var d: Vector2 = pos - rect.get_center()
				var nx: float = absf(d.x) / (rect.size.x * 0.5 + BALL_RADIUS)
				var ny: float = absf(d.y) / (rect.size.y * 0.5 + BALL_RADIUS)
				if nx > ny:
					vel.x = -vel.x
				else:
					vel.y = -vel.y
				_destroy_brick(i)
				break
			_destroy_brick(i)

		b.pos = pos
		b.vel = vel

	if balls.is_empty():
		lives -= 1
		shake_strength = 9.0
		if lives <= 0:
			lives = 0
			game_over = true
			_pointer_down = false
			_pointer_moved = false
			_play_sfx("game_over", 0.94, 1.02)
		else:
			_play_sfx("lost_ball", 0.95, 1.05)
			_reset_balls()
		queue_redraw()
		return

	_update_drops(delta)

	if bricks.is_empty() and not game_over and not won:
		won = true
		last_speed_bonus_points = _compute_clear_speed_bonus()
		score += last_speed_bonus_points
		_play_sfx("win", 0.96, 1.04)
		if has_node("/root/SoundManager"):
			var sm: Node = get_node("/root/SoundManager")
			if sm.has_method("spiele_gewinn"):
				sm.spiele_gewinn()

	queue_redraw()


func _destroy_brick(i: int) -> void:
	var center: Vector2 = bricks[i].get_center()
	var col: Color = brick_colors[i]
	bricks.remove_at(i)
	brick_colors.remove_at(i)
	score += 10
	speed_bonus += 1.5
	bricks_broken += 1
	kills_since_drop += 1
	_spawn_burst(center, col, 10)
	_play_sfx("brick", 0.92, 1.12)

	if bricks_broken % MULTIBALL_EVERY_BRICKS == 0:
		_trigger_multiball()

	if randf() < DROP_CHANCE or kills_since_drop >= GUARANTEED_DROP_EVERY:
		kills_since_drop = 0
		var drop := DropData.new()
		drop.pos = center
		drop.type = randi() % 5
		drops.append(drop)


func _update_drops(delta: float) -> void:
	var catch_rect := Rect2(paddle_x - paddle_w * 0.5, paddle_y, paddle_w, BASE_PADDLE.y).grow(18.0)
	var paddle_center := Vector2(paddle_x, paddle_y + BASE_PADDLE.y * 0.5)

	for i in range(drops.size() - 1, -1, -1):
		var p: Vector2 = drops[i].pos
		p.y += DROP_SPEED * delta

		var to_paddle: Vector2 = paddle_center - p
		if to_paddle.length() <= MAGNET_RADIUS:
			p += to_paddle.normalized() * MAGNET_PULL_SPEED * delta

		drops[i].pos = p
		if catch_rect.has_point(p):
			var d_type: int = drops[i].type
			_apply_drop(d_type)
			_spawn_burst(p, DROP_COLORS[d_type], 12)
			drops.remove_at(i)
		elif p.y > screen.y + 24.0:
			drops.remove_at(i)


func _apply_drop(type: int) -> void:
	match type:
		WIDE:
			wide_t = EFFECT_TIME
			_play_sfx("power", 0.96, 1.06)
		SLOW:
			slow_t = EFFECT_TIME
			_play_sfx("power", 0.90, 1.00)
		FIRE:
			fire_t = FIRE_TIME
			_play_sfx("power", 1.00, 1.12)
		LIFE:
			lives = mini(lives + 1, MAX_LIVES)
			_play_sfx("power", 1.02, 1.15)
		MULTI:
			_trigger_multiball()


func _spawn_burst(world_pos: Vector2, color: Color, amount: int) -> void:
	for i in amount:
		var angle: float = randf() * TAU
		var speed: float = randf_range(55.0, 190.0)
		var p := Particle.new()
		p.pos = world_pos
		p.vel = Vector2(cos(angle), sin(angle)) * speed
		p.life = randf_range(0.20, 0.45)
		p.max_life = 0.45
		p.size = randf_range(3.5, 7.0)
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


func _draw_paddle(shake_offset: Vector2) -> void:
	var rect := Rect2(Vector2(paddle_x - paddle_w * 0.5, paddle_y) + shake_offset, Vector2(paddle_w, BASE_PADDLE.y))
	var fill_color: Color = COL_PADDLE
	var border_color: Color = COL_BORDER

	if fire_t > 0.0:
		fill_color = COL_FIRE
		border_color = COL_ACCENT
	elif wide_t > 0.0:
		fill_color = COL_WIDE
		border_color = COL_TEXT

	if slow_t > 0.0:
		fill_color = fill_color.lerp(COL_SLOW, 0.45)
		border_color = COL_SLOW

	draw_rect(rect, fill_color)
	draw_rect(rect, border_color, false, 2.0)

	if wide_t > 0.0:
		draw_rect(Rect2(rect.position.x - 6.0, rect.position.y + 3.0, 6.0, rect.size.y - 6.0), COL_WIDE)
		draw_rect(Rect2(rect.end.x, rect.position.y + 3.0, 6.0, rect.size.y - 6.0), COL_WIDE)

	if slow_t > 0.0:
		draw_circle(Vector2(rect.position.x + 12.0, rect.get_center().y), 4.0, COL_SLOW)
		draw_circle(Vector2(rect.end.x - 12.0, rect.get_center().y), 4.0, COL_SLOW)

	if fire_t > 0.0:
		draw_circle(Vector2(rect.get_center().x, rect.get_center().y), 5.0, COL_ACCENT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, screen), COL_BG)
	var shake_offset := Vector2(
		randf_range(-shake_strength, shake_strength),
		randf_range(-shake_strength, shake_strength)
	)

	var arena_top: float = _arena_top_y()
	var arena_rect := Rect2(Vector2(12.0, arena_top) + shake_offset, screen - Vector2(24.0, arena_top + 14.0))
	draw_rect(arena_rect, COL_BORDER, false, 1.5)

	for i in bricks.size():
		var b_rect := Rect2(bricks[i].position + shake_offset, bricks[i].size)
		var b_col: Color = brick_colors[i]
		draw_rect(b_rect, b_col)
		draw_rect(Rect2(b_rect.position, Vector2(b_rect.size.x, 3.0)), Color(1.0, 1.0, 1.0, 0.25))
		draw_rect(b_rect, Color(0.02, 0.03, 0.06, 0.45), false, 1.2)

	var font: Font = ThemeDB.fallback_font
	var hud_size: int = _hud_font_size()
	var timer_size: int = _timer_font_size()
	var btn_size: int = _btn_font_size()
	var drop_font_size: int = clampi(int(screen.x * 0.042), 26, 36)
	var effect_font_size: int = clampi(int(screen.x * 0.034), 22, 30)
	var banner_font_size: int = clampi(int(screen.x * 0.055), 32, 48)
	var title_font_size: int = clampi(int(screen.x * 0.075), 44, 66)
	var subtitle_font_size: int = clampi(int(screen.x * 0.044), 26, 40)

	for drop in drops:
		var pos: Vector2 = drop.pos + shake_offset
		var col: Color = DROP_COLORS[drop.type]
		var radius: float = 20.0 + sin(drop_pulse_t) * 1.8
		draw_circle(pos, radius + 5.0, Color(col.r, col.g, col.b, 0.28))
		draw_circle(pos, radius, col)
		draw_arc(pos, radius, 0.0, TAU, 24, COL_TEXT, 2.2)
		draw_string(font, pos + Vector2(-22.0, float(drop_font_size) * 0.34), DROP_LETTERS[drop.type], HORIZONTAL_ALIGNMENT_CENTER, 44, drop_font_size, COL_BG)

	_draw_paddle(shake_offset)

	for b in balls:
		var pos: Vector2 = b.pos + shake_offset
		if fire_t > 0.0:
			draw_circle(pos, BALL_RADIUS + 4.5, Color(COL_FIRE.r, COL_FIRE.g, COL_FIRE.b, 0.35))
			draw_circle(pos, BALL_RADIUS, COL_FIRE)
			draw_circle(pos, BALL_RADIUS * 0.48, COL_ACCENT)
		else:
			draw_circle(pos, BALL_RADIUS, COL_SLOW if slow_t > 0.0 else COL_PADDLE)
			draw_circle(pos - Vector2(BALL_RADIUS * 0.28, BALL_RADIUS * 0.28), BALL_RADIUS * 0.22, Color(1.0, 1.0, 1.0, 0.75))

	for p in particles:
		var alpha: float = clampf(p.life / p.max_life, 0.0, 1.0)
		var p_pos: Vector2 = p.pos + shake_offset
		var p_size: float = p.size * alpha
		var part_col: Color = p.color
		part_col.a *= alpha
		draw_rect(Rect2(p_pos - Vector2(p_size, p_size) * 0.5, Vector2(p_size, p_size)), part_col)

	var hud_text_y: float = top_hud_offset + float(hud_size) * 0.35
	var score_hud := "%s • %s" % [_t("BREAKOUT_SCORE", "SCORE %d") % score, _t("BREAKOUT_BALLS", "BÄLLE %d") % balls.size()]
	var lives_hud := _t("BREAKOUT_LIVES", "LEBEN %d") % lives
	var time_hud := _t("BREAKOUT_TIME", "ZEIT %.1fs") % run_time
	var mode_hud := _t("BREAKOUT_MODE", "MODUS: %s") % _difficulty_name(difficulty)

	draw_string(font, Vector2(20.0, hud_text_y) + shake_offset, score_hud, HORIZONTAL_ALIGNMENT_LEFT, -1, hud_size, COL_ACCENT)
	draw_string(font, Vector2(20.0, hud_text_y) + shake_offset, lives_hud, HORIZONTAL_ALIGNMENT_RIGHT, int(screen.x - 185.0), hud_size, COL_TEXT)

	draw_string(font, Vector2(0.0, _timer_text_y()) + shake_offset, time_hud, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), timer_size, COL_SLOW)

	var btn_draw := Rect2(diff_btn_rect.position + shake_offset, diff_btn_rect.size)
	draw_rect(btn_draw, Color(0.11, 0.14, 0.22, 0.95), true)
	draw_rect(btn_draw, COL_ACCENT, false, 2.2)
	var btn_text_y: float = btn_draw.position.y + btn_draw.size.y * 0.5 + float(btn_size) * 0.35
	draw_string(font, Vector2(btn_draw.position.x, btn_text_y), mode_hud, HORIZONTAL_ALIGNMENT_CENTER, int(btn_draw.size.x), btn_size, COL_TEXT)

	if multiball_banner_t > 0.0:
		draw_string(font, Vector2(0.0, screen.y * 0.42), _t("BREAKOUT_MULTIBALL", "MULTIBALL AKTIV!"), HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), banner_font_size, COL_ACCENT)

	var effects := ""
	if wide_t > 0.0:
		effects += _t("BREAKOUT_EFFECT_WIDE", "Breit %ds") % ceili(wide_t) + "  "
	if slow_t > 0.0:
		effects += _t("BREAKOUT_EFFECT_SLOW", "Langsam %ds") % ceili(slow_t) + "  "
	if fire_t > 0.0:
		effects += _t("BREAKOUT_EFFECT_FIRE", "Feuerball %ds") % ceili(fire_t)
	if effects != "":
		draw_string(font, Vector2(20.0, screen.y - 34.0), effects, HORIZONTAL_ALIGNMENT_LEFT, -1, effect_font_size, COL_SLOW)

	if game_over or won:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.02, 0.03, 0.06, 0.72))
		var msg: String = _t("PONG_YOU_WON", "GEWONNEN!") if won else _t("GAME_OVER", "GAME OVER")
		var msg_col: Color = COL_WIDE if won else COL_FIRE
		draw_string(font, Vector2(0.0, screen.y * 0.36), msg, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), title_font_size, msg_col)
		if won:
			var win_sub := _t("BREAKOUT_WIN_BONUS", "Punkte: %d (+%d Tempo in %.1fs) • Tippen für Neustart") % [score, last_speed_bonus_points, run_time]
			draw_string(font, Vector2(0.0, screen.y * 0.46), win_sub, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), subtitle_font_size, COL_TEXT)
		else:
			var over_sub := _t("BREAKOUT_GAME_OVER_TAP", "Punkte: %d • Tippen/Klicken für Neustart") % score
			draw_string(font, Vector2(0.0, screen.y * 0.45), over_sub, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), subtitle_font_size, COL_TEXT)

			if _can_offer_revive():
				var rem: int = AdsManager.get_remaining_revives()
				var revive_txt: String = _t("BREAKOUT_REVIVE_LOADING", "Werbung wird geladen...") if _revive_loading else (_t("BREAKOUT_REVIVE_BTN", "Werbung schauen & weiter (%d/3)") % rem)
				draw_rect(revive_btn_rect, Color(0.11, 0.16, 0.26, 0.96), true)
				draw_rect(revive_btn_rect, COL_WIDE, false, 2.5)
				var revive_text_y: float = revive_btn_rect.position.y + revive_btn_rect.size.y * 0.5 + float(btn_size) * 0.35
				draw_string(font, Vector2(revive_btn_rect.position.x, revive_text_y), revive_txt, HORIZONTAL_ALIGNMENT_CENTER, int(revive_btn_rect.size.x), btn_size, COL_WIDE)
	elif not launched:
		var launch_txt := _t("BREAKOUT_LAUNCH_TAP", "Tippen/Klicken zum Starten (1/2/3 = Modus)")
		draw_string(font, Vector2(0.0, screen.y * 0.56), launch_txt, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), subtitle_font_size, COL_ACCENT)

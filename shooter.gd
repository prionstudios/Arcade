extends Node2D

const MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const GAME_KEY := "space_shooter"

const PLAYER_Y_OFFSET := 90.0
const TOP_MARGIN := 64.0
const BOTTOM_MARGIN := 32.0
const BULLET_SPEED := 650.0
const ENEMY_BULLET_SPEED := 275.0
const FIRE_DELAY := 0.22
const RAPID_FIRE_DELAY := 0.11
const PLAYER_SPEED := 600.0
const SHIP_SCALE := 1.24

const DROP_CHANCE := 0.02
const STARTER_GUARANTEED_DROP_KILLS := 15
const DROP_SPEED := 145.0
const EFFECT_TIME := 8.0
const BASE_LIVES := 3
const BASE_MAX_LIVES := 3
const ABSOLUTE_MAX_LIVES := 10
const MAX_MULTI_SHOT := 8
const SKIN_COUNT := 4

const MAX_WAVE_ALIENS := 5
const BOSS_WAVE_INTERVAL := 10
const MAX_ESCORT_SHIPS := 10
const ALIEN_SPAWN_MIN := 6.8
const ALIEN_SPAWN_MAX := 11.2
const ALIEN_FIRE_MIN := 1.65
const ALIEN_FIRE_MAX := 2.75
const BOSS_CLEAN_KILL_TIME := 25.0
const WAVE_BANNER_TIME := 2.2

const DIFF_EASY := 0
const DIFF_NORMAL := 1
const DIFF_HARD := 2

const WIDE := 0
const SLOW := 1
const FIRE := 2
const LIFE := 3
const MAX_HP := 4

const DROP_COLORS: Array[Color] = [
	Color(0.25, 1.0, 0.58, 1.0),
	Color(0.24, 0.88, 0.98, 1.0),
	Color(1.0, 0.26, 0.45, 1.0),
	Color(1.0, 0.82, 0.25, 1.0),
	Color(0.95, 0.42, 0.85, 1.0),
]
const DROP_LETTERS: Array[String] = ["B", "S", "F", "+", "M"]

const SKIN_KEYS: Array[String] = [
	"SHOOTER_SKIN_CYBER",
	"SHOOTER_SKIN_SOLAR",
	"SHOOTER_SKIN_PLASMA",
	"SHOOTER_SKIN_NOVA",
]
const SKIN_FALLBACKS: Array[String] = [
	"Cyber",
	"Solar",
	"Plasma",
	"Nova",
]
const TRANSLATION_FALLBACKS: Dictionary = {
	"SHOOTER_SCORE": "SCORE %d",
	"SHOOTER_LIVES": "LEBEN %d/%d",
	"SHOOTER_WAVES": "WELLEN %d",
	"SHOOTER_SLOW": "LANGSAM",
	"SHOOTER_FIRE": "SCHNELL",
	"SHOOTER_SHOTS": "SCHÜSSE %d/%d",
	"SHOOTER_MAX_HP": "MAX LEBEN %d/%d",
	"SHOOTER_SKIN": "SKIN: %s",
	"SHOOTER_GAME_OVER": "GAME OVER",
	"SHOOTER_ROUND_SCORE": "PUNKTE: %d",
	"SHOOTER_RESTART_BTN": "NEUE RUNDE",
	"SHOOTER_RESTART_HINT": "Tippen / Klicken zum Neustart",
	"SHOOTER_NEW_RECORD": "NEUER REKORD: %d (alt: %d)",
	"SHOOTER_RECORD_KEPT": "REKORD: %d",
	"SHOOTER_SYNC_ONLINE": "Online gespeichert",
	"SHOOTER_SYNC_LOCAL": "Lokal gespeichert",
	"SHOOTER_HM_MISSING": "Highscore nicht verfügbar",
	"SHOOTER_HM_HINT": "Lokaler Spielstand aktiv",
	"SHOOTER_REVIVE_BTN": "WERBUNG & WEITER (%d/3)",
	"SHOOTER_REVIVE_LOADING": "WERBUNG WIRD GELADEN...",
}
const SKIN_PALETTES: Array[Dictionary] = [
	{"base": Color(0.24, 0.88, 0.98, 1.0), "trim": Color(1.0, 0.82, 0.25, 1.0), "canopy": Color(0.06, 0.10, 0.18, 0.95)},
	{"base": Color(1.0, 0.56, 0.18, 1.0), "trim": Color(0.25, 1.0, 0.68, 1.0), "canopy": Color(0.14, 0.06, 0.04, 0.95)},
	{"base": Color(0.72, 0.38, 1.0, 1.0), "trim": Color(0.24, 0.94, 0.98, 1.0), "canopy": Color(0.08, 0.05, 0.16, 0.95)},
	{"base": Color(0.28, 1.0, 0.54, 1.0), "trim": Color(1.0, 0.28, 0.48, 1.0), "canopy": Color(0.05, 0.14, 0.09, 0.95)},
]

const COL_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_PLAYER := Color(0.24, 0.88, 0.98, 1.0)
const COL_WIDE := Color(0.25, 1.0, 0.58, 1.0)
const COL_FIRE := Color(1.0, 0.26, 0.45, 1.0)
const COL_SLOW := Color(0.55, 0.45, 1.0, 1.0)
const COL_MAX_HP := Color(0.95, 0.42, 0.85, 1.0)
const COL_ENEMY_1 := Color(0.62, 0.48, 0.42, 1.0)
const COL_ENEMY_2 := Color(0.46, 0.36, 0.54, 1.0)
const COL_ALIEN := Color(0.22, 0.95, 0.52, 1.0)
const COL_SMALL_SHIP := Color(0.98, 0.62, 0.22, 1.0)
const COL_BOSS := Color(0.95, 0.22, 0.48, 1.0)
const COL_ALIEN_SHOT := Color(1.0, 0.24, 0.42, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)

class Meteor:
	var pos: Vector2
	var speed: float
	var radius: float
	var hp: int
	var max_hp: int
	var rot: float
	var rot_speed: float
	var flash_t: float
	var shape: PackedVector2Array
	var craters: Array = []

class AlienShip:
	var pos: Vector2
	var dir_x: float
	var speed_x: float
	var speed_y: float
	var base_y: float
	var wave_phase: float
	var radius: float
	var hp: int
	var max_hp: int
	var fire_timer: float
	var flash_t: float
	var is_small_escort: bool = false
	var orbit_angle: float = 0.0
	var orbit_radius: float = 0.0

class BossShip:
	var pos: Vector2
	var anchor_pos: Vector2
	var move_phase: float
	var radius: float
	var hp: int
	var max_hp: int
	var fire_timer: float
	var telegraph_t: float
	var flash_t: float
	var fight_time: float
	var escort_spawned: int = 0
	var escort_target: int = 0
	var escort_timer: float = 0.0

class EnemyBullet:
	var pos: Vector2
	var vel: Vector2

class PlayerBullet:
	var pos: Vector2
	var vel: Vector2
	var damage: int

class DebrisChunk:
	var pos: Vector2
	var vel: Vector2
	var rot: float
	var rot_speed: float
	var life: float
	var max_life: float
	var size: float
	var color: Color

class Drop:
	var pos: Vector2
	var type: int

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color

var screen: Vector2
var player_x: float = 0.0
var player_y: float = 0.0
var ship_tilt: float = 0.0
var skin_index: int = 0
var bullets: Array[PlayerBullet] = []
var enemies: Array[Meteor] = []
var aliens: Array[AlienShip] = []
var bosses: Array[BossShip] = []
var enemy_bullets: Array[EnemyBullet] = []
var chunks: Array[DebrisChunk] = []
var drops: Array[Drop] = []
var stars: Array[Vector2] = []
var particles: Array[Particle] = []

var _drag_active: bool = false
var _last_pointer_pos: Vector2 = Vector2.ZERO

var fire_timer: float = 0.0
var spawn_timer: float = 0.0
var spawn_delay: float = 1.35
var alien_spawn_timer: float = 5.5
var wave_number: int = 0
var completed_waves: int = 0
var alien_wave_level: int = 1
var aliens_spawned_in_step: int = 0
var boss_wave_count: int = 0
var clean_boss_kills: int = 0
var invulnerable: float = 0.0
var total_kills_in_run: int = 0
var _starter_drop_used: bool = false
var _wave_banner_text: String = ""
var _wave_banner_timer: float = 0.0
var drop_pulse_t: float = 0.0
var anim_clock: float = 0.0
var shake_strength: float = 0.0

var multi_shot: int = 1
var max_lives: int = BASE_MAX_LIVES

var slow_t: float = 0.0
var fire_t: float = 0.0

var score: int = 0
var lives: int = BASE_LIVES
var game_over: bool = false
var _revive_loading: bool = false

var _btn_revive: Rect2 = Rect2()
var _btn_restart: Rect2 = Rect2()

var _score_submitted: bool = false
var _submitted_score: int = 0
var _record_status_key: String = ""
var _record_status_args: Array = []
var _sync_hint_key: String = ""
var _sync_hint_args: Array = []

var _sfx_player: AudioStreamPlayer
var _shoot_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV


func _ready() -> void:
	randomize()
	_setup_audio()
	_connect_overlay_audio()
	_connect_overlay_language()
	_refresh_screen(true)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_size_changed):
		vp.size_changed.connect(_on_size_changed)
	for i in 75:
		stars.append(Vector2(randf() * screen.x, randf() * screen.y))
	_new_game()
	refresh_translations()
	_sync_music()


func _get_ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func _can_offer_revive() -> bool:
	if not game_over:
		return false
	var ads := _get_ads_manager()
	if ads == null or not ads.has_method("can_show_revive_ad"):
		return false
	return bool(ads.call("can_show_revive_ad", true))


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
		rewarded = bool(await ads.rewarded_finished)

	_revive_loading = false
	if rewarded and game_over:
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	_refresh_screen(true)
	lives = clampi(1, 1, maxi(max_lives, 1))
	invulnerable = 2.0
	game_over = false
	_revive_loading = false
	_score_submitted = false
	_submitted_score = 0
	_clear_game_over_texts()
	_drag_active = false
	enemy_bullets.clear()
	player_x = screen.x * 0.5
	player_y = screen.y - PLAYER_Y_OFFSET
	ship_tilt = 0.0
	_clamp_player_pos()
	_spawn_burst(Vector2(player_x, player_y), COL_PLAYER, 18, 60.0, 210.0)
	_play_sfx("power")
	_sync_music()
	queue_redraw()


func _restart_after_game_over() -> void:
	_new_game()


func _connect_overlay_language() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(locale_code: String) -> void:
	if not locale_code.is_empty() and TranslationServer.get_locale() != locale_code:
		TranslationServer.set_locale(locale_code)
	refresh_translations()


func refresh_translations() -> void:
	queue_redraw()


func _safe_tr(key: String, args: Array = []) -> String:
	var translated := tr(key)
	var base := translated
	if base.is_empty() or base == key:
		base = str(TRANSLATION_FALLBACKS.get(key, key))
	if args.is_empty():
		return base
	var placeholder_count := _count_format_placeholders(base)
	if placeholder_count <= 0:
		var parts: PackedStringArray = [base]
		for item in args:
			parts.append(str(item))
		return " ".join(parts)
	if placeholder_count == args.size():
		return base % args
	var trimmed_args: Array = []
	for i in mini(placeholder_count, args.size()):
		trimmed_args.append(args[i])
	return base % trimmed_args


func _count_format_placeholders(text: String) -> int:
	var count := 0
	var i := 0
	while i < text.length() - 1:
		if text[i] == "%":
			if text[i + 1] == "%":
				i += 2
				continue
			count += 1
			i += 2
			continue
		i += 1
	return count


func _format_translated(key: String, args: Array = []) -> String:
	return _safe_tr(key, args)


func _set_record_status(key: String, args: Array = []) -> void:
	_record_status_key = key
	_record_status_args = args.duplicate()


func _set_sync_hint(key: String, args: Array = []) -> void:
	_sync_hint_key = key
	_sync_hint_args = args.duplicate()


func _clear_game_over_texts() -> void:
	_record_status_key = ""
	_record_status_args.clear()
	_sync_hint_key = ""
	_sync_hint_args.clear()


func _show_wave_banner(text: String) -> void:
	_wave_banner_text = text
	_wave_banner_timer = WAVE_BANNER_TIME


func _get_skin_name(idx: int) -> String:
	var clamped := clampi(idx, 0, SKIN_KEYS.size() - 1)
	var key := SKIN_KEYS[clamped]
	var translated := tr(key)
	if translated.is_empty() or translated == key:
		return SKIN_FALLBACKS[clamped]
	return translated


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _get_highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	return get_tree().root.find_child("HighscoreManager", true, false)


func _get_difficulty_index() -> int:
	var overlay := _get_overlay()
	if overlay != null and "difficulty" in overlay:
		return clampi(int(overlay.difficulty), 0, 2)
	return DIFF_NORMAL


# ===================== SCHWIERIGKEIT & PACE =====================
func _meteor_pace_factor() -> float:
	var diff := _get_difficulty_index()
	var diff_mult := 0.80 if diff == DIFF_EASY else (1.22 if diff == DIFF_HARD else 1.0)
	var score_ramp := minf(float(score) * 0.00045, 0.45)
	var wave_ramp := minf(float(completed_waves) * 0.015, 0.25)
	return (0.85 + score_ramp + wave_ramp) * diff_mult


func _meteor_spawn_delay() -> float:
	var diff := _get_difficulty_index()
	var base_delay := 1.65 if diff == DIFF_EASY else (1.05 if diff == DIFF_HARD else 1.35)
	var min_delay := 0.78 if diff == DIFF_EASY else (0.45 if diff == DIFF_HARD else 0.60)
	var reduction := minf(float(score) * 0.0012 + float(completed_waves) * 0.02, base_delay - min_delay)
	return maxf(min_delay, base_delay - reduction)


func _meteor_speed_range() -> Vector2:
	var diff := _get_difficulty_index()
	var min_spd := 62.0 if diff == DIFF_EASY else (92.0 if diff == DIFF_HARD else 76.0)
	var max_spd := 105.0 if diff == DIFF_EASY else (152.0 if diff == DIFF_HARD else 126.0)
	var bonus := minf(float(score) * 0.12 + float(completed_waves) * 2.5, 55.0)
	return Vector2(min_spd + bonus * 0.75, max_spd + bonus)


func _meteor_batch_count() -> int:
	var diff := _get_difficulty_index()
	var r := randf()
	match diff:
		DIFF_EASY:
			return 2 if r < 0.12 else 1
		DIFF_HARD:
			if r < 0.22:
				return 3
			elif r < 0.62:
				return 2
			return 1
		_:
			if r < 0.08:
				return 3
			elif r < 0.34:
				return 2
			return 1


func _spawn_meteor_batch() -> void:
	var count := _meteor_batch_count()
	var spd_rng := _meteor_speed_range()
	var used_x: Array[float] = []
	for i in count:
		var radius: float = randf_range(16.0, 28.0)
		var hp_val: int = 1 if radius < 22.0 else 2
		var m := _create_meteor(radius, hp_val, spd_rng)
		var min_x := radius + 12.0
		var max_x := maxf(min_x + 10.0, screen.x - radius - 12.0)
		var chosen_x := randf_range(min_x, max_x)
		for attempt in 6:
			var too_close := false
			for ux in used_x:
				if absf(chosen_x - ux) < radius * 2.4 + 14.0:
					too_close = true
					break
			if not too_close:
				break
			chosen_x = randf_range(min_x, max_x)
		m.pos.x = chosen_x
		m.pos.y = -radius - 8.0 - float(i) * 18.0
		used_x.append(chosen_x)
		enemies.append(m)


func _submit_run_highscore(final_score: int) -> void:
	if _score_submitted:
		return
	_score_submitted = true
	_submitted_score = final_score

	var diff_idx: int = _get_difficulty_index()
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("record_score"):
		overlay.call("record_score", final_score, diff_idx, GAME_KEY)

	var hm := _get_highscore_manager()
	if hm == null:
		_set_record_status("SHOOTER_HM_MISSING")
		_set_sync_hint("SHOOTER_HM_HINT")
		return

	var old_best: int = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else 0
	var is_new_best: bool = false
	if hm.has_method("submit_run_score"):
		is_new_best = bool(hm.call("submit_run_score", final_score, diff_idx, GAME_KEY))

	var new_best: int = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else maxi(old_best, final_score)
	var logged_in: bool = bool(hm.get("is_logged_in")) if "is_logged_in" in hm else false

	if is_new_best:
		_set_record_status("SHOOTER_NEW_RECORD", [new_best, old_best])
	else:
		_set_record_status("SHOOTER_RECORD_KEPT", [new_best, new_best])

	_set_sync_hint("SHOOTER_SYNC_ONLINE" if logged_in else "SHOOTER_SYNC_LOCAL")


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
			_music_player.volume_db = _vol_to_db(m_vol, 0.25)
	if is_instance_valid(_sfx_player):
		if s_vol <= 0:
			_sfx_player.volume_db = -80.0
			if _sfx_player.playing:
				_sfx_player.stop()
		else:
			_sfx_player.volume_db = _vol_to_db(s_vol, 0.50)
	if is_instance_valid(_shoot_player):
		if s_vol <= 0:
			_shoot_player.volume_db = -80.0
			if _shoot_player.playing:
				_shoot_player.stop()
		else:
			_shoot_player.volume_db = _vol_to_db(s_vol, 0.22)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	_shoot_player = AudioStreamPlayer.new()
	add_child(_shoot_player)

	for n in ["shoot", "hit", "boom", "power", "hurt", "game_over"]:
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
	var dur := 0.10
	var f0 := 520.0
	var f1 := 520.0
	var amp := 0.25
	var wave := "sine"
	match n:
		"shoot":
			dur = 0.045; f0 = 920.0; f1 = 420.0; wave = "tri"; amp = 0.14
		"hit":
			dur = 0.055; f0 = 340.0; f1 = 210.0; wave = "sine"; amp = 0.20
		"boom":
			dur = 0.16; f0 = 180.0; f1 = 55.0; wave = "tri"; amp = 0.32
		"power":
			dur = 0.20; f0 = 587.33; f1 = 1174.66; amp = 0.30
		"hurt":
			dur = 0.22; f0 = 220.0; f1 = 80.0; wave = "tri"; amp = 0.34
		"game_over":
			dur = 0.36; f0 = 280.0; f1 = 65.0; wave = "tri"; amp = 0.36

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var freq: float = lerpf(f0, f1, prog)
		if n == "power":
			freq = 587.33 if prog < 0.5 else 1174.66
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
	var bpm := 128.0
	var beat_dur := 60.0 / bpm
	var beats := 16
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_notes := [82.41, 82.41, 98.0, 110.0, 123.47, 110.0, 98.0, 73.42]
	var arp_notes := [329.63, 392.0, 493.88, 659.25, 493.88, 392.0, 440.0, 392.0]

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
		p_pad1 += TAU * 164.81 / float(mix_rate)
		p_pad2 += TAU * 246.94 / float(mix_rate)

		var env_step := 1.0 - step_frac * 0.75
		var pad := (sin(p_pad1) * 0.65 + sin(p_pad2) * 0.45) * 0.07
		var bass := sin(p_bass) * env_step * 0.13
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


func _play_sfx(n: String) -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0:
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st == null:
		return
	if n == "shoot":
		if is_instance_valid(_shoot_player):
			_shoot_player.stream = st
			_shoot_player.play()
		return
	if is_instance_valid(_sfx_player):
		_sfx_player.stream = st
		_sfx_player.play()


func _wing_spread() -> float:
	var bonus: float = float(maxi(multi_shot - 1, 0)) * 2.6
	return minf((20.0 + bonus) * SHIP_SCALE, 46.0)


func _clamp_player_pos() -> void:
	var spread_w: float = _wing_spread()
	var top_limit: float = TOP_MARGIN + 22.0 * SHIP_SCALE
	var bot_limit: float = maxf(screen.y - BOTTOM_MARGIN - 16.0 * SHIP_SCALE, top_limit)
	player_x = clampf(player_x, spread_w + 4.0, maxf(screen.x - spread_w - 4.0, spread_w + 4.0))
	player_y = clampf(player_y, top_limit, bot_limit)


func _refresh_screen(initial: bool = false) -> void:
	var new_screen: Vector2 = get_viewport_rect().size
	if new_screen.x <= 10.0 or new_screen.y <= 10.0:
		new_screen = Vector2(720.0, 1280.0)
	if initial:
		screen = new_screen
		player_x = screen.x * 0.5
		player_y = screen.y - PLAYER_Y_OFFSET
		_clamp_player_pos()
		return
	if new_screen == screen:
		return
	var k := Vector2(new_screen.x / screen.x, new_screen.y / screen.y)
	for i in stars.size():
		stars[i] = stars[i] * k
	for b in bullets:
		b.pos = b.pos * k
	for e in enemies:
		e.pos = e.pos * k
	for a in aliens:
		a.pos = a.pos * k
		a.base_y *= k.y
	for boss in bosses:
		boss.pos = boss.pos * k
		boss.anchor_pos = boss.anchor_pos * k
	for eb in enemy_bullets:
		eb.pos = eb.pos * k
	for c in chunks:
		c.pos = c.pos * k
	for d in drops:
		d.pos = d.pos * k
	for p in particles:
		p.pos = p.pos * k
	player_x *= k.x
	player_y *= k.y
	screen = new_screen
	_clamp_player_pos()


func _on_size_changed() -> void:
	_refresh_screen(false)


func _new_game() -> void:
	_refresh_screen(true)
	score = 0
	max_lives = BASE_MAX_LIVES
	lives = BASE_LIVES
	multi_shot = 1
	skin_index = 0
	ship_tilt = 0.0
	game_over = false
	_revive_loading = false
	_score_submitted = false
	_submitted_score = 0
	_clear_game_over_texts()
	_drag_active = false
	spawn_delay = _meteor_spawn_delay()
	spawn_timer = 0.45
	alien_spawn_timer = 5.5
	wave_number = 0
	completed_waves = 0
	alien_wave_level = 1
	aliens_spawned_in_step = 0
	boss_wave_count = 0
	clean_boss_kills = 0
	invulnerable = 0.0
	total_kills_in_run = 0
	_starter_drop_used = false
	_wave_banner_text = ""
	_wave_banner_timer = 0.0
	drop_pulse_t = 0.0
	shake_strength = 0.0
	slow_t = 0.0
	fire_t = 0.0
	player_x = screen.x * 0.5
	player_y = screen.y - PLAYER_Y_OFFSET
	_clamp_player_pos()
	bullets.clear()
	enemies.clear()
	aliens.clear()
	bosses.clear()
	enemy_bullets.clear()
	chunks.clear()
	drops.clear()
	particles.clear()
	_sync_music()


func _cycle_skin() -> void:
	skin_index = (skin_index + 1) % SKIN_COUNT
	_spawn_burst(Vector2(player_x, player_y), _current_skin_base_color(), 12, 40.0, 150.0)


func _current_skin_palette() -> Dictionary:
	return SKIN_PALETTES[clampi(skin_index, 0, SKIN_COUNT - 1)]


func _current_skin_base_color() -> Color:
	if fire_t > 0.0:
		return COL_FIRE
	if multi_shot > 1:
		return COL_WIDE
	var base_c: Color = _current_skin_palette()["base"]
	if slow_t > 0.0:
		return base_c.lerp(COL_SLOW, 0.45)
	return base_c


func _try_spawn_drop_on_kill(spawn_pos: Vector2, force_chance: float = DROP_CHANCE) -> void:
	total_kills_in_run += 1
	var guaranteed_starter_hit := (not _starter_drop_used) and total_kills_in_run >= STARTER_GUARANTEED_DROP_KILLS
	if guaranteed_starter_hit:
		_starter_drop_used = true
	if guaranteed_starter_hit or randf() < force_chance:
		var drop_item := Drop.new()
		drop_item.pos = spawn_pos
		drop_item.type = WIDE
		drops.append(drop_item)


func _create_meteor(radius: float, hp_val: int, speed_range: Vector2 = Vector2.ZERO) -> Meteor:
	var m := Meteor.new()
	m.pos = Vector2(randf_range(radius + 10.0, screen.x - radius - 10.0), -radius - 8.0)
	var rng := speed_range if speed_range != Vector2.ZERO else _meteor_speed_range()
	m.speed = randf_range(rng.x, rng.y)
	m.radius = radius
	m.hp = hp_val
	m.max_hp = hp_val
	m.rot = randf() * TAU
	m.rot_speed = randf_range(-1.35, 1.35)
	m.flash_t = 0.0

	var verts := 12
	var pts := PackedVector2Array()
	for i in verts:
		var ang: float = TAU * float(i) / float(verts)
		var jag: float = randf_range(0.76, 1.14)
		pts.append(Vector2(cos(ang), sin(ang)) * radius * jag)
	m.shape = pts

	var crater_count := 3 if radius >= 21.0 else 2
	for c_idx in crater_count:
		var c_ang: float = randf() * TAU
		var c_dist: float = randf_range(0.18, 0.52) * radius
		var c_rad: float = randf_range(0.14, 0.25) * radius
		m.craters.append({
			"offset": Vector2(cos(c_ang), sin(c_ang)) * c_dist,
			"r": c_rad,
		})
	return m


func _create_alien_ship(is_small: bool = false, orbit_center: Vector2 = Vector2.ZERO, idx: int = 0, total: int = 1) -> AlienShip:
	var a := AlienShip.new()
	a.is_small_escort = is_small
	if is_small:
		a.radius = 13.0
		a.orbit_angle = TAU * float(idx) / float(maxi(total, 1))
		a.orbit_radius = 68.0 + float(idx % 3) * 20.0
		a.pos = orbit_center + Vector2(cos(a.orbit_angle), sin(a.orbit_angle)) * a.orbit_radius
		a.base_y = a.pos.y
		a.dir_x = 1.0
		a.speed_x = 1.85
		a.speed_y = 0.0
		a.wave_phase = a.orbit_angle
		a.max_hp = 2
		a.hp = 2
		a.fire_timer = randf_range(1.4, 2.5)
	else:
		var from_left := randf() < 0.5
		a.radius = 22.0
		a.dir_x = 1.0 if from_left else -1.0
		a.pos = Vector2(-a.radius - 16.0 if from_left else screen.x + a.radius + 16.0, randf_range(TOP_MARGIN + 52.0, screen.y * 0.36))
		a.base_y = a.pos.y
		a.speed_x = randf_range(82.0, 124.0)
		a.speed_y = randf_range(22.0, 38.0)
		a.wave_phase = randf() * TAU
		a.max_hp = 3
		a.hp = 3
		a.fire_timer = randf_range(ALIEN_FIRE_MIN, ALIEN_FIRE_MAX)
	a.flash_t = 0.0
	return a


func _spawn_boss_wave() -> void:
	boss_wave_count += 1
	var boss := BossShip.new()
	boss.radius = 48.0
	boss.anchor_pos = Vector2(screen.x * 0.5, clampf(screen.y * 0.27, TOP_MARGIN + 85.0, 330.0))
	boss.pos = Vector2(screen.x * 0.5, -boss.radius - 28.0)
	boss.move_phase = randf() * TAU
	boss.max_hp = 26 + boss_wave_count * 9
	boss.hp = boss.max_hp
	boss.fire_timer = 1.45
	boss.telegraph_t = 0.0
	boss.flash_t = 0.0
	boss.fight_time = 0.0
	boss.escort_spawned = 0
	boss.escort_target = clampi(clean_boss_kills, 0, MAX_ESCORT_SHIPS) if clean_boss_kills > 0 else 0
	boss.escort_timer = 0.65
	bosses.append(boss)


func _fire_alien_attack(alien: AlienShip) -> void:
	var to_player := Vector2(player_x, player_y) - alien.pos
	var dir: Vector2 = to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.DOWN
	var spread_angles := [-0.18, 0.0, 0.18] if (not alien.is_small_escort and randf() < 0.35) else [0.0]
	for ang in spread_angles:
		var eb := EnemyBullet.new()
		eb.pos = alien.pos + Vector2(0.0, alien.radius * 0.7)
		eb.vel = dir.rotated(ang) * (ENEMY_BULLET_SPEED * (1.05 if alien.is_small_escort else 0.96))
		enemy_bullets.append(eb)


func _fire_boss_attack(boss: BossShip) -> void:
	var to_player := Vector2(player_x, player_y) - boss.pos
	var aim_dir: Vector2 = to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.DOWN
	var angles := [-0.28, -0.12, 0.0, 0.12, 0.28] if boss_wave_count >= 2 else [-0.22, 0.0, 0.22]
	for ang in angles:
		var eb := EnemyBullet.new()
		eb.pos = boss.pos + Vector2(sin(ang) * boss.radius * 0.68, boss.radius * 0.58)
		eb.vel = aim_dir.rotated(ang) * (ENEMY_BULLET_SPEED * 0.98)
		enemy_bullets.append(eb)


func _spawn_chunks(world_pos: Vector2, base_col: Color, count: int, min_size: float, max_size: float, speed_scale: float) -> void:
	for i in count:
		var ch := DebrisChunk.new()
		ch.pos = world_pos + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
		var ang: float = randf() * TAU
		var spd: float = randf_range(55.0, 195.0) * speed_scale
		ch.vel = Vector2(cos(ang), sin(ang)) * spd
		ch.rot = randf() * TAU
		ch.rot_speed = randf_range(-7.5, 7.5)
		ch.max_life = randf_range(0.35, 0.72)
		ch.life = ch.max_life
		ch.size = randf_range(min_size, max_size)
		ch.color = base_col.lightened(randf_range(-0.12, 0.18))
		chunks.append(ch)


func _update_chunks(delta: float) -> void:
	for i in range(chunks.size() - 1, -1, -1):
		var ch: DebrisChunk = chunks[i]
		ch.pos += ch.vel * delta
		ch.vel *= 0.94
		ch.rot += ch.rot_speed * delta
		ch.life -= delta
		if ch.life <= 0.0:
			chunks.remove_at(i)


func _handle_game_over_click(pos: Vector2) -> void:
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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C and not game_over:
		_cycle_skin()
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if game_over:
				_handle_game_over_click(event.position)
				return
			_drag_active = true
			_last_pointer_pos = event.position
		else:
			_drag_active = false
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if game_over:
				_handle_game_over_click(event.position)
				return
			_drag_active = true
			_last_pointer_pos = event.position
		else:
			_drag_active = false
		return

	if event is InputEventScreenDrag:
		if not game_over:
			if not _drag_active:
				_drag_active = true
				_last_pointer_pos = event.position
				return
			var delta_pos: Vector2 = event.position - _last_pointer_pos
			_last_pointer_pos = event.position
			player_x += delta_pos.x
			player_y += delta_pos.y
			ship_tilt = clampf(ship_tilt + delta_pos.x * 0.008, -0.24, 0.24)
			_clamp_player_pos()
		return

	if event is InputEventMouseMotion:
		if not game_over and _drag_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var delta_pos: Vector2 = event.position - _last_pointer_pos
			_last_pointer_pos = event.position
			player_x += delta_pos.x
			player_y += delta_pos.y
			ship_tilt = clampf(ship_tilt + delta_pos.x * 0.008, -0.24, 0.24)
			_clamp_player_pos()
		elif (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_drag_active = false
		return

	if event.is_action_pressed("ui_accept") and game_over and not _revive_loading:
		_restart_after_game_over()
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_music_player) and _music_player.playing:
			_music_player.stop()
		var overlay := _get_overlay()
		if overlay != null and overlay.has_method("quit_to_menu"):
			overlay.call("quit_to_menu")
		else:
			get_tree().change_scene_to_file(MENU_SCENE)


func _process(delta: float) -> void:
	anim_clock += delta
	_update_particles(delta)
	_update_chunks(delta)
	if _wave_banner_timer > 0.0:
		_wave_banner_timer = maxf(0.0, _wave_banner_timer - delta)
	shake_strength = maxf(shake_strength - delta * 28.0, 0.0)

	for i in stars.size():
		stars[i].y += (24.0 + float(i % 3) * 22.0) * delta
		if stars[i].y > screen.y:
			stars[i] = Vector2(randf() * screen.x, 0.0)

	if game_over:
		queue_redraw()
		return

	drop_pulse_t += delta * 6.0
	slow_t = maxf(0.0, slow_t - delta)
	fire_t = maxf(0.0, fire_t - delta)
	invulnerable = maxf(0.0, invulnerable - delta)

	var move_vec: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if move_vec != Vector2.ZERO:
		player_x += move_vec.x * PLAYER_SPEED * delta
		player_y += move_vec.y * PLAYER_SPEED * delta
		ship_tilt = lerpf(ship_tilt, move_vec.x * 0.20, delta * 12.0)
	else:
		ship_tilt = lerpf(ship_tilt, 0.0, delta * 9.0)
	_clamp_player_pos()

	var spread_w: float = _wing_spread()

	fire_timer -= delta
	if fire_timer <= 0.0:
		fire_timer = RAPID_FIRE_DELAY if fire_t > 0.0 else FIRE_DELAY
		_spawn_salvo(spread_w)
		_play_sfx("shoot")

	var slow_mult: float = 0.62 if slow_t > 0.0 else 1.0
	var pace_mult: float = _meteor_pace_factor() * slow_mult
	spawn_timer -= delta * pace_mult
	if spawn_timer <= 0.0:
		_spawn_meteor_batch()
		spawn_delay = _meteor_spawn_delay()
		spawn_timer = spawn_delay

	alien_spawn_timer -= delta * slow_mult
	if alien_spawn_timer <= 0.0:
		alien_spawn_timer = randf_range(ALIEN_SPAWN_MIN, ALIEN_SPAWN_MAX)
		if bosses.is_empty():
			wave_number += 1
			if wave_number % BOSS_WAVE_INTERVAL == 0:
				_spawn_boss_wave()
			else:
				var main_aliens_active := 0
				for a in aliens:
					if not a.is_small_escort:
						main_aliens_active += 1
				var desired_aliens := mini(alien_wave_level, MAX_WAVE_ALIENS)
				if main_aliens_active < desired_aliens:
					aliens.append(_create_alien_ship(false))
					aliens_spawned_in_step += 1
					if aliens_spawned_in_step >= desired_aliens:
						aliens_spawned_in_step = 0
						alien_wave_level = mini(alien_wave_level + 1, MAX_WAVE_ALIENS)

	for i in range(bullets.size() - 1, -1, -1):
		var b: PlayerBullet = bullets[i]
		b.pos += b.vel * delta
		if b.pos.y < -20.0 or b.pos.x < -30.0 or b.pos.x > screen.x + 30.0:
			bullets.remove_at(i)

	for b_idx in range(bosses.size() - 1, -1, -1):
		var boss: BossShip = bosses[b_idx]
		boss.fight_time += delta * slow_mult
		boss.move_phase += delta * 1.15 * slow_mult
		boss.flash_t = maxf(0.0, boss.flash_t - delta)
		var desired_pos := Vector2(
			screen.x * 0.5 + sin(boss.move_phase) * minf(screen.x * 0.22, 140.0),
			clampf(screen.y * 0.27 + cos(boss.move_phase * 2.0) * 22.0, TOP_MARGIN + 82.0, 335.0)
		)
		boss.pos = boss.pos.lerp(desired_pos, minf(1.0, delta * 3.0 * slow_mult))

		if boss.escort_spawned < boss.escort_target:
			boss.escort_timer -= delta * slow_mult
			if boss.escort_timer <= 0.0:
				boss.escort_timer = 0.45
				var escort_idx := boss.escort_spawned
				boss.escort_spawned += 1
				aliens.append(_create_alien_ship(true, boss.pos, escort_idx, boss.escort_target))

		if boss.pos.y > 40.0:
			boss.fire_timer -= delta * slow_mult
			if boss.fire_timer <= 0.35:
				boss.telegraph_t = clampf(boss.fire_timer / 0.35, 0.0, 1.0)
			else:
				boss.telegraph_t = 0.0
			if boss.fire_timer <= 0.0:
				boss.fire_timer = maxf(1.25, 1.85 - float(boss_wave_count) * 0.06)
				boss.telegraph_t = 0.0
				_fire_boss_attack(boss)

		var boss_destroyed := false
		for p_idx in range(bullets.size() - 1, -1, -1):
			var pb: PlayerBullet = bullets[p_idx]
			if pb.pos.distance_to(boss.pos) < boss.radius + 8.0:
				var hit_pos: Vector2 = pb.pos
				var dmg: int = pb.damage
				bullets.remove_at(p_idx)
				boss.hp -= dmg
				boss.flash_t = 0.08
				_spawn_burst(hit_pos, COL_BOSS, 7, 50.0, 170.0)
				if boss.hp <= 0:
					boss_destroyed = true
					break
				else:
					_play_sfx("hit")

		if boss_destroyed:
			score += 200
			completed_waves += 1
			if boss.fight_time <= BOSS_CLEAN_KILL_TIME:
				clean_boss_kills = mini(clean_boss_kills + 1, MAX_ESCORT_SHIPS)
			else:
				clean_boss_kills = maxi(1, clean_boss_kills)
			_show_wave_banner("%d. Boss-Welle besiegt" % boss_wave_count)
			alien_wave_level = 1
			aliens_spawned_in_step = 0
			alien_spawn_timer = 4.2
			_play_sfx("boom")
			shake_strength = maxf(shake_strength, 9.0)
			_spawn_burst(boss.pos, COL_BOSS, 36, 80.0, 290.0)
			_spawn_chunks(boss.pos, COL_BOSS, 14, 5.0, 12.0, 1.3)
			for d_i in 3:
				var drop_item := Drop.new()
				drop_item.pos = boss.pos + Vector2((d_i - 1) * 28.0, 0.0)
				drop_item.type = WIDE
				drops.append(drop_item)
			bosses.remove_at(b_idx)
			continue

		if invulnerable <= 0.0 and boss.pos.distance_to(Vector2(player_x, player_y)) < boss.radius + 16.0 * SHIP_SCALE:
			_spawn_chunks(Vector2(player_x, player_y), COL_BOSS, 6, 4.0, 8.0, 1.0)
			_hit()

	for a_idx in range(aliens.size() - 1, -1, -1):
		var alien: AlienShip = aliens[a_idx]
		if alien.is_small_escort:
			var center_pt := bosses[0].pos if not bosses.is_empty() else Vector2(screen.x * 0.5, screen.y * 0.28)
			alien.orbit_angle += alien.speed_x * slow_mult * delta
			alien.pos = center_pt + Vector2(cos(alien.orbit_angle), sin(alien.orbit_angle) * 0.72) * alien.orbit_radius
		else:
			alien.pos.x += alien.dir_x * alien.speed_x * slow_mult * delta
			alien.wave_phase += delta * 2.4 * slow_mult
			alien.pos.y = alien.base_y + sin(alien.wave_phase) * alien.speed_y
		alien.flash_t = maxf(0.0, alien.flash_t - delta)
		alien.fire_timer -= delta * slow_mult
		if alien.fire_timer <= 0.0 and alien.pos.x > 24.0 and alien.pos.x < screen.x - 24.0:
			alien.fire_timer = randf_range(ALIEN_FIRE_MIN, ALIEN_FIRE_MAX)
			_fire_alien_attack(alien)

		var alien_destroyed := false
		for b_idx in range(bullets.size() - 1, -1, -1):
			var b: PlayerBullet = bullets[b_idx]
			if b.pos.distance_to(alien.pos) < alien.radius + 7.0:
				var hit_pos: Vector2 = b.pos
				var dmg: int = b.damage
				bullets.remove_at(b_idx)
				alien.hp -= dmg
				alien.flash_t = 0.09
				_spawn_burst(hit_pos, COL_SMALL_SHIP if alien.is_small_escort else COL_ALIEN, 6, 50.0, 150.0)
				if alien.hp <= 0:
					alien_destroyed = true
					break
				else:
					_play_sfx("hit")

		if alien_destroyed:
			var was_main_alien := not alien.is_small_escort
			score += 20 if alien.is_small_escort else 35
			_play_sfx("boom")
			var col_a: Color = COL_SMALL_SHIP if alien.is_small_escort else COL_ALIEN
			_spawn_burst(alien.pos, col_a, 16 if alien.is_small_escort else 22, 70.0, 230.0)
			_spawn_chunks(alien.pos, col_a, 5 if alien.is_small_escort else 7, 4.0, 9.0, 1.1)
			shake_strength = maxf(shake_strength, 2.2 if alien.is_small_escort else 3.2)
			_try_spawn_drop_on_kill(alien.pos, DROP_CHANCE if was_main_alien else 0.0)
			aliens.remove_at(a_idx)
			if was_main_alien and bosses.is_empty():
				var remaining_main := 0
				for other_a in aliens:
					if not other_a.is_small_escort:
						remaining_main += 1
				if remaining_main == 0:
					completed_waves += 1
					_show_wave_banner("%d. Welle besiegt" % completed_waves)
			continue

		if invulnerable <= 0.0 and alien.pos.distance_to(Vector2(player_x, player_y)) < alien.radius + 16.0 * SHIP_SCALE:
			_spawn_chunks(alien.pos, COL_SMALL_SHIP if alien.is_small_escort else COL_ALIEN, 5, 4.0, 8.0, 1.0)
			aliens.remove_at(a_idx)
			_hit()
			continue

		if not alien.is_small_escort:
			if (alien.dir_x > 0.0 and alien.pos.x > screen.x + alien.radius + 40.0) or (alien.dir_x < 0.0 and alien.pos.x < -alien.radius - 40.0):
				aliens.remove_at(a_idx)

	for eb_idx in range(enemy_bullets.size() - 1, -1, -1):
		var eb: EnemyBullet = enemy_bullets[eb_idx]
		eb.pos += eb.vel * slow_mult * delta
		if eb.pos.y < -20.0 or eb.pos.y > screen.y + 20.0 or eb.pos.x < -20.0 or eb.pos.x > screen.x + 20.0:
			enemy_bullets.remove_at(eb_idx)
			continue
		if invulnerable <= 0.0 and eb.pos.distance_to(Vector2(player_x, player_y)) < 14.0 * SHIP_SCALE:
			_spawn_burst(eb.pos, COL_ALIEN_SHOT, 10, 40.0, 140.0)
			enemy_bullets.remove_at(eb_idx)
			_hit()

	for e in range(enemies.size() - 1, -1, -1):
		var enemy: Meteor = enemies[e]
		enemy.pos.y += enemy.speed * pace_mult * delta
		enemy.rot += enemy.rot_speed * pace_mult * delta
		enemy.flash_t = maxf(0.0, enemy.flash_t - delta)
		var pos: Vector2 = enemy.pos
		var r: float = enemy.radius
		var base_col: Color = COL_ENEMY_2 if enemy.max_hp > 1 else COL_ENEMY_1

		var destroyed := false
		for b in range(bullets.size() - 1, -1, -1):
			var p_bullet: PlayerBullet = bullets[b]
			var hit_rad: float = r + (14.0 if multi_shot >= MAX_MULTI_SHOT else 5.0)
			if p_bullet.pos.distance_to(pos) < hit_rad:
				var hit_pos: Vector2 = p_bullet.pos
				var dmg: int = p_bullet.damage
				bullets.remove_at(b)
				enemy.hp -= dmg
				enemy.flash_t = 0.09
				_spawn_burst(hit_pos, COL_ACCENT if fire_t > 0.0 else COL_TEXT, 5, 40.0, 130.0)
				_spawn_chunks(hit_pos, base_col, 2, 3.0, 6.0, 0.75)
				if enemy.hp <= 0:
					destroyed = true
					break
				else:
					_play_sfx("hit")
		if destroyed:
			score += 10
			_play_sfx("boom")
			_spawn_burst(pos, base_col.lightened(0.25), 16, 60.0, 210.0)
			_spawn_chunks(pos, base_col, 6 if enemy.max_hp > 1 else 4, 4.5, 9.5, 1.0)
			shake_strength = maxf(shake_strength, 2.2)
			_try_spawn_drop_on_kill(pos, DROP_CHANCE)
			enemies.remove_at(e)
			continue

		if invulnerable <= 0.0 and pos.distance_to(Vector2(player_x, player_y)) < r + 16.0 * SHIP_SCALE:
			_spawn_chunks(pos, base_col, 5, 4.0, 8.0, 1.0)
			enemies.remove_at(e)
			_hit()
			continue

		if pos.y > screen.y + r:
			enemies.remove_at(e)
			_hit()

	for d in range(drops.size() - 1, -1, -1):
		var drop: Drop = drops[d]
		drop.pos.y += DROP_SPEED * delta
		if drop.pos.distance_to(Vector2(player_x, player_y)) < spread_w + 22.0:
			_apply_drop(drop.type)
			_play_sfx("power")
			_spawn_burst(drop.pos, DROP_COLORS[drop.type], 14, 50.0, 170.0)
			drops.remove_at(d)
		elif drop.pos.y > screen.y + 24.0:
			drops.remove_at(d)

	queue_redraw()


func _spawn_salvo(_spread: float) -> void:
	var count: int = clampi(multi_shot, 1, MAX_MULTI_SHOT)
	var ship_xf := Transform2D(ship_tilt, Vector2(player_x, player_y))
	var tip_pos: Vector2 = ship_xf * Vector2(0.0, -24.0 * SHIP_SCALE)
	var dmg: int = (2 if fire_t > 0.0 else 1) + (2 if count >= MAX_MULTI_SHOT else 0)

	if count == 1:
		var pb := PlayerBullet.new()
		pb.pos = tip_pos
		pb.vel = Vector2(0.0, -BULLET_SPEED).rotated(ship_tilt)
		pb.damage = dmg
		bullets.append(pb)
		return

	var max_fan_angle: float = 0.62 if count >= MAX_MULTI_SHOT else (0.36 if count >= 3 else 0.08)

	for i in count:
		var t: float = (float(i) / float(count - 1)) * 2.0 - 1.0
		var fan_angle: float = ship_tilt + t * max_fan_angle

		var pb := PlayerBullet.new()
		pb.pos = tip_pos
		pb.vel = Vector2(sin(fan_angle) * BULLET_SPEED, -cos(fan_angle) * BULLET_SPEED)
		pb.damage = dmg
		bullets.append(pb)


func _apply_drop(type: int) -> void:
	skin_index = (skin_index + 1) % SKIN_COUNT
	multi_shot = mini(multi_shot + 1, MAX_MULTI_SHOT)
	_clamp_player_pos()
	match type:
		SLOW:
			slow_t = EFFECT_TIME
		FIRE:
			fire_t = EFFECT_TIME
		LIFE:
			lives = mini(lives + 1, max_lives)
		MAX_HP:
			max_lives = mini(max_lives + 1, ABSOLUTE_MAX_LIVES)
			lives = mini(lives + 1, max_lives)


func _hit() -> void:
	lives -= 1
	invulnerable = 1.5
	slow_t = 0.0
	fire_t = 0.0
	shake_strength = 10.0
	_spawn_burst(Vector2(player_x, player_y), COL_FIRE, 22, 70.0, 250.0)
	if lives <= 0:
		game_over = true
		_drag_active = false
		_submit_run_highscore(score)
		_play_sfx("game_over")
	else:
		_play_sfx("hurt")


func _spawn_burst(world_pos: Vector2, color: Color, amount: int, min_spd: float, max_spd: float) -> void:
	for i in amount:
		var angle: float = randf() * TAU
		var speed: float = randf_range(min_spd, max_spd)
		var p := Particle.new()
		p.pos = world_pos
		p.vel = Vector2(cos(angle), sin(angle)) * speed
		p.life = randf_range(0.22, 0.48)
		p.max_life = 0.48
		p.size = randf_range(3.5, 7.5)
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


func _draw_meteor(enemy: Meteor, shake_offset: Vector2) -> void:
	var center: Vector2 = enemy.pos + shake_offset
	var base_col: Color = COL_ENEMY_2 if enemy.max_hp > 1 else COL_ENEMY_1
	if enemy.flash_t > 0.0:
		base_col = base_col.lerp(COL_TEXT, 0.55)

	var poly := PackedVector2Array()
	for pt in enemy.shape:
		poly.append(center + pt.rotated(enemy.rot))

	draw_colored_polygon(poly, base_col)
	var closed := PackedVector2Array(poly)
	if closed.size() > 0:
		closed.append(poly[0])
		draw_polyline(closed, base_col.lightened(0.32), 2.0, true)

	for c_data in enemy.craters:
		var c_pos: Vector2 = center + Vector2(c_data["offset"]).rotated(enemy.rot)
		var c_r: float = float(c_data["r"])
		draw_circle(c_pos, c_r, base_col.darkened(0.38))
		draw_arc(c_pos, c_r, 0.0, TAU, 16, base_col.lightened(0.18), 1.2)


func _draw_alien_ship(alien: AlienShip, shake_offset: Vector2) -> void:
	var c: Vector2 = alien.pos + shake_offset
	var base_c: Color = COL_SMALL_SHIP if alien.is_small_escort else COL_ALIEN
	var body_col: Color = base_c.lerp(COL_TEXT, 0.6) if alien.flash_t > 0.0 else base_c
	var dome_col := Color(0.24, 0.88, 0.98, 0.92)
	var sc: float = 0.65 if alien.is_small_escort else 1.0

	var saucer := PackedVector2Array([
		c + Vector2(-26.0 * sc, 2.0 * sc),
		c + Vector2(-14.0 * sc, -9.0 * sc),
		c + Vector2(14.0 * sc, -9.0 * sc),
		c + Vector2(26.0 * sc, 2.0 * sc),
		c + Vector2(14.0 * sc, 10.0 * sc),
		c + Vector2(-14.0 * sc, 10.0 * sc),
	])
	draw_colored_polygon(saucer, body_col.darkened(0.15))
	draw_polyline(saucer + PackedVector2Array([saucer[0]]), COL_TEXT, 1.6 if alien.is_small_escort else 1.8, true)

	draw_circle(c + Vector2(0.0, -8.0 * sc), 10.5 * sc, dome_col)
	draw_arc(c + Vector2(0.0, -8.0 * sc), 10.5 * sc, 0.0, TAU, 18, COL_TEXT, 1.4)

	for lx in [-14.0, 0.0, 14.0]:
		var pulse: float = 0.5 + 0.5 * sin(anim_clock * 12.0 + lx)
		draw_circle(c + Vector2(lx * sc, 2.0 * sc), 3.2 * sc, COL_ACCENT.lerp(COL_ALIEN_SHOT, pulse))


func _draw_boss_ship(boss: BossShip, shake_offset: Vector2) -> void:
	var c: Vector2 = boss.pos + shake_offset
	var body_col: Color = COL_BOSS.lerp(COL_TEXT, 0.65) if boss.flash_t > 0.0 else COL_BOSS
	var armor_col: Color = body_col.darkened(0.28)
	var charge: float = 1.0 - clampf(boss.telegraph_t, 0.0, 1.0) if boss.telegraph_t > 0.0 else 0.0

	var ring_r: float = boss.radius + 9.0 + sin(anim_clock * 5.0) * 2.5
	draw_arc(c, ring_r, anim_clock * 1.4, anim_clock * 1.4 + TAU * 0.72, 28, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.35 + charge * 0.45), 2.2)

	var left_wing := PackedVector2Array([
		c + Vector2(-34.0, -14.0),
		c + Vector2(-68.0, -4.0),
		c + Vector2(-62.0, 18.0),
		c + Vector2(-32.0, 24.0),
	])
	var right_wing := PackedVector2Array([
		c + Vector2(34.0, -14.0),
		c + Vector2(68.0, -4.0),
		c + Vector2(62.0, 18.0),
		c + Vector2(32.0, 24.0),
	])
	draw_colored_polygon(left_wing, armor_col)
	draw_colored_polygon(right_wing, armor_col)
	draw_polyline(left_wing + PackedVector2Array([left_wing[0]]), COL_ACCENT, 2.0, true)
	draw_polyline(right_wing + PackedVector2Array([right_wing[0]]), COL_ACCENT, 2.0, true)

	var hull := PackedVector2Array([
		c + Vector2(0.0, -36.0),
		c + Vector2(36.0, -18.0),
		c + Vector2(46.0, 8.0),
		c + Vector2(26.0, 32.0),
		c + Vector2(-26.0, 32.0),
		c + Vector2(-46.0, 8.0),
		c + Vector2(-36.0, -18.0),
	])
	draw_colored_polygon(hull, body_col.darkened(0.08))
	draw_polyline(hull + PackedVector2Array([hull[0]]), COL_TEXT, 2.2, true)

	for tx in [-22.0, 0.0, 22.0]:
		var thruster_h := 9.0 + sin(anim_clock * 22.0 + tx) * 3.5
		var t_poly := PackedVector2Array([
			c + Vector2(tx - 5.5, -34.0),
			c + Vector2(tx + 5.5, -34.0),
			c + Vector2(tx, -34.0 - thruster_h),
		])
		draw_colored_polygon(t_poly, COL_PLAYER if tx == 0.0 else COL_ACCENT)

	var pylon_col: Color = COL_ACCENT.lerp(COL_TEXT, charge * 0.7) if charge > 0.0 else COL_ACCENT
	for px in [-38.0, 38.0]:
		draw_rect(Rect2(c + Vector2(px - 5.0, 12.0), Vector2(10.0, 18.0)), armor_col)
		draw_rect(Rect2(c + Vector2(px - 5.0, 12.0), Vector2(10.0, 18.0)), pylon_col, false, 1.5)
		draw_circle(c + Vector2(px, 31.0), 4.2 + charge * 2.5, pylon_col)

	var core_r: float = 17.5 + charge * 3.0
	draw_circle(c + Vector2(0.0, -4.0), core_r + 3.5, Color(COL_PLAYER.r, COL_PLAYER.g, COL_PLAYER.b, 0.25 + charge * 0.45))
	draw_circle(c + Vector2(0.0, -4.0), core_r, Color(0.10, 0.06, 0.18, 0.96))
	draw_circle(c + Vector2(0.0, -4.0), core_r * 0.52, COL_ACCENT if charge > 0.1 else COL_PLAYER)
	draw_arc(c + Vector2(0.0, -4.0), core_r, 0.0, TAU, 24, COL_PLAYER, 2.2)

	var bar_w: float = 124.0
	var bar_h: float = 9.0
	var bar_x: float = c.x - bar_w * 0.5
	var bar_y: float = c.y + boss.radius + 10.0
	var ratio: float = clampf(float(boss.hp) / float(maxi(boss.max_hp, 1)), 0.0, 1.0)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.08, 0.09, 0.14, 0.92))
	draw_rect(Rect2(bar_x, bar_y, bar_w * ratio, bar_h), COL_BOSS)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), COL_TEXT, false, 1.4)


func _draw_ship(shake_offset: Vector2) -> void:
	var wing_w: float = _wing_spread()
	var palette := _current_skin_palette()
	var ship_col: Color = _current_skin_base_color()
	var trim_col: Color = COL_FIRE if fire_t > 0.0 else palette["trim"]
	var canopy_col: Color = palette["canopy"]

	var p_pos := Vector2(player_x, player_y) + shake_offset
	var s := SHIP_SCALE
	var flame_len: float = (12.0 + sin(anim_clock * 30.0) * 4.5) * s

	var xform := Transform2D(ship_tilt, p_pos)

	draw_colored_polygon(PackedVector2Array([
		xform * Vector2(-10.0 * s, 14.0 * s),
		xform * Vector2(-4.0 * s, 14.0 * s),
		xform * Vector2(-7.0 * s, 14.0 * s + flame_len * 0.85),
	]), trim_col)
	draw_colored_polygon(PackedVector2Array([
		xform * Vector2(4.0 * s, 14.0 * s),
		xform * Vector2(10.0 * s, 14.0 * s),
		xform * Vector2(7.0 * s, 14.0 * s + flame_len * 0.85),
	]), trim_col)
	draw_colored_polygon(PackedVector2Array([
		xform * Vector2(-4.5 * s, 12.0 * s),
		xform * Vector2(4.5 * s, 12.0 * s),
		xform * Vector2(0.0, 12.0 * s + flame_len),
	]), COL_FIRE if fire_t > 0.0 else trim_col)

	var wings := PackedVector2Array([
		xform * Vector2(0.0, -10.0 * s),
		xform * Vector2(wing_w, 15.0 * s),
		xform * Vector2(wing_w * 0.82, 18.0 * s),
		xform * Vector2(0.0, 11.0 * s),
		xform * Vector2(-wing_w * 0.82, 18.0 * s),
		xform * Vector2(-wing_w, 15.0 * s),
	])
	draw_colored_polygon(wings, ship_col.darkened(0.20))
	draw_polyline(wings + PackedVector2Array([wings[0]]), COL_TEXT, 1.5, true)

	var hull := PackedVector2Array([
		xform * Vector2(0.0, -24.0 * s),
		xform * Vector2(10.0 * s, 4.0 * s),
		xform * Vector2(7.0 * s, 15.0 * s),
		xform * Vector2(-7.0 * s, 15.0 * s),
		xform * Vector2(-10.0 * s, 4.0 * s),
	])
	draw_colored_polygon(hull, ship_col)
	draw_polyline(hull + PackedVector2Array([hull[0]]), COL_TEXT, 1.8, true)

	if skin_index == 1 or skin_index == 2:
		draw_line(xform * Vector2(-wing_w * 0.65, 11.0 * s), xform * Vector2(-6.0 * s, 2.0 * s), trim_col, 2.2)
		draw_line(xform * Vector2(wing_w * 0.65, 11.0 * s), xform * Vector2(6.0 * s, 2.0 * s), trim_col, 2.2)

	var canopy := PackedVector2Array([
		xform * Vector2(0.0, -13.0 * s),
		xform * Vector2(5.2 * s, -2.0 * s),
		xform * Vector2(0.0, 4.0 * s),
		xform * Vector2(-5.2 * s, -2.0 * s),
	])
	draw_colored_polygon(canopy, canopy_col)
	draw_polyline(canopy + PackedVector2Array([canopy[0]]), trim_col, 1.4, true)


func _draw_go_button(font: Font, rect: Rect2, label: String, border_col: Color, fill_col: Color, text_col: Color) -> void:
	draw_rect(rect, fill_col, true)
	draw_rect(rect, border_col, false, 2.5)
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.66), label, HORIZONTAL_ALIGNMENT_CENTER, int(rect.size.x), 22, text_col)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, screen), COL_BG)
	var shake_offset := Vector2(
		randf_range(-shake_strength, shake_strength),
		randf_range(-shake_strength, shake_strength)
	)

	for i in stars.size():
		var layer: int = i % 3
		var star_r: float = 1.2 + float(layer) * 0.65
		var star_a: float = 0.25 + float(layer) * 0.18
		var s_pos: Vector2 = stars[i] + shake_offset * (0.3 + float(layer) * 0.2)
		draw_circle(s_pos, star_r, Color(0.85, 0.92, 1.0, star_a))
		if layer == 2:
			draw_line(s_pos, s_pos + Vector2(0.0, -8.0), Color(0.7, 0.88, 1.0, star_a * 0.45), 1.0)

	for enemy in enemies:
		_draw_meteor(enemy, shake_offset)

	for alien in aliens:
		_draw_alien_ship(alien, shake_offset)

	for boss in bosses:
		_draw_boss_ship(boss, shake_offset)

	for ch in chunks:
		var alpha: float = clampf(ch.life / ch.max_life, 0.0, 1.0)
		var c_pos: Vector2 = ch.pos + shake_offset
		var xf := Transform2D(ch.rot, c_pos)
		var poly := PackedVector2Array([
			xf * Vector2(-ch.size, -ch.size * 0.6),
			xf * Vector2(ch.size * 0.8, -ch.size * 0.8),
			xf * Vector2(ch.size, ch.size * 0.5),
			xf * Vector2(-ch.size * 0.5, ch.size),
		])
		var col := ch.color
		col.a *= alpha
		draw_colored_polygon(poly, col)

	for eb in enemy_bullets:
		var eb_pos: Vector2 = eb.pos + shake_offset
		draw_circle(eb_pos, 8.0, Color(COL_ALIEN_SHOT.r, COL_ALIEN_SHOT.g, COL_ALIEN_SHOT.b, 0.25))
		draw_circle(eb_pos, 5.0, COL_ALIEN_SHOT)
		draw_circle(eb_pos, 2.2, COL_TEXT)

	for b in bullets:
		var b_pos: Vector2 = b.pos + shake_offset
		var ang: float = b.vel.angle() + PI * 0.5
		var xf := Transform2D(ang, b_pos)
		if fire_t > 0.0 or multi_shot >= MAX_MULTI_SHOT:
			draw_circle(b_pos, 7.5 if multi_shot >= MAX_MULTI_SHOT else 7.0, Color(COL_FIRE.r, COL_FIRE.g, COL_FIRE.b, 0.28))
			draw_circle(b_pos, 5.0 if multi_shot >= MAX_MULTI_SHOT else 4.5, COL_FIRE if fire_t > 0.0 else COL_WIDE)
			draw_circle(b_pos, 2.4, COL_ACCENT)
		else:
			var shot_poly := PackedVector2Array([
				xf * Vector2(-2.5, -9.0),
				xf * Vector2(2.5, -9.0),
				xf * Vector2(2.5, 9.0),
				xf * Vector2(-2.5, 9.0),
			])
			draw_colored_polygon(shot_poly, COL_ACCENT)

	var font: Font = ThemeDB.fallback_font
	for drop in drops:
		var pos: Vector2 = drop.pos + shake_offset
		var col: Color = DROP_COLORS[drop.type]
		var rad: float = 16.0 + sin(drop_pulse_t) * 1.8
		draw_circle(pos, rad + 5.0, Color(col.r, col.g, col.b, 0.25))
		draw_circle(pos, rad, col)
		draw_arc(pos, rad, 0.0, TAU, 24, COL_TEXT, 2.0)
		draw_string(font, pos + Vector2(-16.0, 7.5), DROP_LETTERS[drop.type], HORIZONTAL_ALIGNMENT_CENTER, 32, 24, COL_BG)

	if not game_over and (invulnerable <= 0.0 or int(invulnerable * 10.0) % 2 == 0):
		_draw_ship(shake_offset)

	for p in particles:
		var alpha: float = clampf(p.life / p.max_life, 0.0, 1.0)
		var p_pos: Vector2 = p.pos + shake_offset
		var p_size: float = p.size * alpha
		var part_col: Color = p.color
		part_col.a *= alpha
		draw_rect(Rect2(p_pos - Vector2(p_size, p_size) * 0.5, Vector2(p_size, p_size)), part_col)

	if not game_over and _wave_banner_timer > 0.0 and not _wave_banner_text.is_empty():
		var banner_alpha: float = clampf(minf(_wave_banner_timer / 0.35, (WAVE_BANNER_TIME - _wave_banner_timer) / 0.2 + 1.0), 0.0, 1.0)
		var banner_y: float = screen.y * 0.45 + shake_offset.y
		draw_rect(Rect2(0.0, banner_y - 28.0, screen.x, 46.0), Color(0.04, 0.05, 0.09, 0.65 * banner_alpha))
		draw_string(font, Vector2(shake_offset.x, banner_y), _wave_banner_text, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 32, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, banner_alpha))

	# Innenabstände (Safe Padding) & größere HUD-Schriften
	var pad_x: float = maxf(30.0, screen.x * 0.045)
	var top_y: float = maxf(42.0, screen.y * 0.036)
	var right_box_w: float = maxf(250.0, screen.x * 0.40)
	var right_box_x: float = screen.x - pad_x - right_box_w

	draw_string(font, Vector2(pad_x, top_y) + shake_offset, _safe_tr("SHOOTER_SCORE", [score]), HORIZONTAL_ALIGNMENT_LEFT, -1, 31, COL_ACCENT)
	draw_string(font, Vector2(right_box_x, top_y) + shake_offset, _safe_tr("SHOOTER_LIVES", [lives, max_lives]), HORIZONTAL_ALIGNMENT_RIGHT, int(right_box_w), 29, COL_TEXT)
	draw_string(font, Vector2(right_box_x, top_y + 33.0) + shake_offset, _safe_tr("SHOOTER_WAVES", [completed_waves]), HORIZONTAL_ALIGNMENT_RIGHT, int(right_box_w), 25, COL_PLAYER)

	# Untere Status-/Buff-Anzeigen weiter nach innen gerückt und noch größer
	var bar_y: float = screen.y - maxf(46.0, screen.y * 0.04)
	if slow_t > 0.0:
		_draw_effect_bar(font, Vector2(pad_x, bar_y), _safe_tr("SHOOTER_SLOW"), slow_t / EFFECT_TIME, COL_SLOW)
		bar_y -= 31.0
	if fire_t > 0.0:
		_draw_effect_bar(font, Vector2(pad_x, bar_y), _safe_tr("SHOOTER_FIRE"), fire_t / EFFECT_TIME, COL_FIRE)
		bar_y -= 31.0
	if multi_shot > 1:
		draw_string(font, Vector2(pad_x, bar_y), _safe_tr("SHOOTER_SHOTS", [multi_shot, MAX_MULTI_SHOT]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_WIDE)
		bar_y -= 31.0
	if max_lives > BASE_MAX_LIVES:
		draw_string(font, Vector2(pad_x, bar_y), _safe_tr("SHOOTER_MAX_HP", [max_lives, ABSOLUTE_MAX_LIVES]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_MAX_HP)
		bar_y -= 31.0
	draw_string(font, Vector2(pad_x, bar_y), _safe_tr("SHOOTER_SKIN", [_get_skin_name(skin_index)]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, _current_skin_base_color())

	_btn_revive = Rect2()
	_btn_restart = Rect2()

	if game_over:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.02, 0.03, 0.06, 0.72))
		draw_string(font, Vector2(0.0, screen.y * 0.30), _safe_tr("SHOOTER_GAME_OVER"), HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 50, COL_TEXT)
		var shown_score: int = _submitted_score if _score_submitted else score
		var round_line: String = _safe_tr("SHOOTER_ROUND_SCORE", [shown_score])
		draw_string(font, Vector2(0.0, screen.y * 0.37), round_line, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 30, COL_ACCENT)
		var info_y: float = screen.y * 0.43
		if not _record_status_key.is_empty():
			var rec_txt := _format_translated(_record_status_key, _record_status_args)
			draw_string(font, Vector2(0.0, info_y), rec_txt, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 25, COL_TEXT)
			info_y += 32.0
		if not _sync_hint_key.is_empty():
			var sync_txt := _format_translated(_sync_hint_key, _sync_hint_args)
			draw_string(font, Vector2(0.0, info_y), sync_txt, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 22, COL_PLAYER)
			info_y += 34.0

		var btn_w: float = clampf(screen.x * 0.68, 230.0, 380.0)
		var btn_h: float = 48.0
		var btn_x: float = screen.x * 0.5 - btn_w * 0.5
		var cur_y: float = maxf(info_y + 10.0, screen.y * 0.53)

		if _can_offer_revive():
			_btn_revive = Rect2(btn_x, cur_y, btn_w, btn_h)
			var ads := _get_ads_manager()
			var rem: int = int(ads.call("get_remaining_revives")) if (ads != null and ads.has_method("get_remaining_revives")) else 3
			var rev_label: String = _safe_tr("SHOOTER_REVIVE_LOADING") if _revive_loading else (_safe_tr("SHOOTER_REVIVE_BTN") % rem)
			_draw_go_button(font, _btn_revive, rev_label, COL_PLAYER, Color(0.08, 0.18, 0.22, 0.95), COL_ACCENT)
			cur_y += btn_h + 14.0

		_btn_restart = Rect2(btn_x, cur_y, btn_w, btn_h)
		_draw_go_button(font, _btn_restart, _safe_tr("SHOOTER_RESTART_BTN"), COL_ACCENT, Color(0.09, 0.12, 0.20, 0.92), COL_TEXT)
		draw_string(font, Vector2(0.0, cur_y + btn_h + 26.0), _safe_tr("SHOOTER_RESTART_HINT"), HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 22, COL_TEXT)


func _draw_effect_bar(font: Font, pos: Vector2, label: String, ratio: float, col: Color) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
	var bar_x: float = pos.x + 112.0
	draw_rect(Rect2(bar_x, pos.y - 15.0, 110.0, 15.0), Color(1.0, 1.0, 1.0, 0.14))
	draw_rect(Rect2(bar_x, pos.y - 15.0, 110.0 * r, 15.0), col)

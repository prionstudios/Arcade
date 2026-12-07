extends Node2D

const MENU_SCENE := "res://main_menu.tscn"
const ALT_MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const SAVE_PATH := "user://blocktetris.cfg"
const GAME_KEY := "blocktetris"

const GRID_SIZE := 8
const GRAVITY_TURNS_MAX := 3

enum Phase { PLAYING, GAME_OVER }

const SHAPES: Array = [
	{"cells": [Vector2i(0, 0)], "color": Color(0.24, 0.90, 1.0)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0)], "color": Color(0.32, 0.98, 0.62)},
	{"cells": [Vector2i(0, 0), Vector2i(0, 1)], "color": Color(0.32, 0.98, 0.62)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], "color": Color(1.0, 0.80, 0.24)},
	{"cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)], "color": Color(1.0, 0.80, 0.24)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "color": Color(0.98, 0.34, 0.56)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)], "color": Color(0.72, 0.42, 1.0)},
	{"cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)], "color": Color(1.0, 0.52, 0.18)},
	{"cells": [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 2)], "color": Color(0.22, 0.65, 1.0)},
	{"cells": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], "color": Color(0.28, 0.95, 0.78)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], "color": Color(1.0, 0.30, 0.52)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "color": Color(0.20, 0.88, 1.0)},
	{"cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)], "color": Color(0.20, 0.88, 1.0)},
	{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2)], "color": Color(1.0, 0.68, 0.20)},
]

const COL_BG_TOP := Color(0.03, 0.03, 0.09, 1.0)
const COL_BG_BOT := Color(0.11, 0.05, 0.22, 1.0)
const COL_BOARD_BG := Color(0.05, 0.06, 0.14, 0.94)
const COL_CELL_EMPTY := Color(0.10, 0.12, 0.24, 0.75)
const COL_TEXT := Color(0.96, 0.98, 1.0, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_NEON := Color(0.26, 0.92, 1.0, 1.0)

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color

class FloatingText:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var text: String
	var color: Color

@export var is_bot_match: bool = true

var screen: Vector2
var board_rect: Rect2 = Rect2()
var cell_size: float = 48.0
var dock_rects: Array[Rect2] = []
var revive_btn_rect: Rect2 = Rect2()
var _revive_loading: bool = false

var grid: Array = []          # [y][x] -> Color or null
var flash_grid: Array = []    # [y][x] -> float (0..1)
var hand: Array = []          # 3 Slots: Dictionary or null
var drag_slot: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var drag_offset: Vector2 = Vector2(0.0, -72.0)
var hover_cell: Vector2i = Vector2i(-1, -1)
var hover_valid: bool = false

var phase: Phase = Phase.PLAYING
var score: int = 0
var best_score: int = 0
var combo: int = 0
var turns_until_gravity: int = GRAVITY_TURNS_MAX
var shake: float = 0.0
var clock: float = 0.0

var _score_submitted: bool = false
var _last_final_score: int = 0
var _last_old_best: int = 0
var _last_is_new_best: bool = false
var _last_has_hm: bool = false
var _last_logged_in: bool = false
var _round_score_text: String = ""
var _record_status_text: String = ""
var _sync_hint_text: String = ""

var particles: Array[Particle] = []
var popups: Array[FloatingText] = []

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	randomize()
	_connect_overlay_language()
	_load_best()
	_setup_audio()
	_connect_overlay_audio()
	_init_grids()
	_refresh_layout(true)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_size_changed):
		vp.size_changed.connect(_on_size_changed)
	_new_game()
	_sync_music()
	refresh_translations()


func _can_offer_revive() -> bool:
	if phase != Phase.GAME_OVER:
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
	if rewarded and phase == Phase.GAME_OVER:
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false

	# Unterste 3 Reihen leeren, damit wieder Platz für Züge entsteht
	var clear_from_y := maxi(0, GRID_SIZE - 3)
	for y in range(clear_from_y, GRID_SIZE):
		for x in GRID_SIZE:
			if grid[y][x] != null:
				var center := board_rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell_size
				_spawn_burst(center, grid[y][x], 8, 60.0, 170.0)
				grid[y][x] = null
				flash_grid[y][x] = 0.0

	if _hand_empty() or not _has_any_valid_move():
		_refill_hand()

	turns_until_gravity = GRAVITY_TURNS_MAX
	combo = 0
	shake = 0.0
	phase = Phase.PLAYING
	drag_slot = -1
	hover_cell = Vector2i(-1, -1)
	hover_valid = false
	_score_submitted = false
	_add_popup(board_rect.position + board_rect.size * 0.5, _t("BT_REVIVED_POPUP", "WIEDERBELEBT!"), COL_NEON)
	_sync_music()
	queue_redraw()


func _t(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _connect_overlay_language() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(_locale_code: String) -> void:
	refresh_translations()


func _refresh_end_texts() -> void:
	if not _score_submitted:
		_round_score_text = ""
		_record_status_text = ""
		_sync_hint_text = ""
		return
	_round_score_text = _t("BT_ROUND_SCORE", "Runden-Score: %d") % _last_final_score
	if _last_is_new_best:
		_record_status_text = _t("BT_NEW_RECORD", "NEUER REKORD: %d (vorher: %d)") % [best_score, _last_old_best]
	else:
		_record_status_text = _t("BT_RECORD_KEPT", "Rekord bleibt: %d (mehr als %d nötig)") % [best_score, best_score]

	if not _last_has_hm:
		_sync_hint_text = _t("BT_NO_HM_LOCAL", "HighscoreManager nicht gefunden – nur lokal gespeichert")
	else:
		_sync_hint_text = _t("BT_ONLINE_SYNC", "Online-Sync aktiv") if _last_logged_in else _t("BT_LOCAL_ONLY", "Lokal gespeichert (nicht eingeloggt)")


func refresh_translations() -> void:
	_refresh_end_texts()
	queue_redraw()


func _get_highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	return get_tree().root.find_child("HighscoreManager", true, false)


func _get_difficulty_index() -> int:
	var overlay := _get_overlay()
	if overlay != null and "difficulty" in overlay:
		return clampi(int(overlay.difficulty), 0, 2)
	return 1


func _load_best() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	best_score = int(cfg.get_value("scores", "best", 0))
	var hm := _get_highscore_manager()
	if hm != null and hm.has_method("get_local_best"):
		best_score = maxi(best_score, int(hm.call("get_local_best", _get_difficulty_index(), GAME_KEY)))


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "best", best_score)
	cfg.save(SAVE_PATH)


func _submit_run_highscore(final_score: int) -> void:
	if _score_submitted:
		return
	_score_submitted = true
	_last_final_score = final_score

	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("record_score") and final_score > 0:
		overlay.call("record_score", final_score, -1, GAME_KEY)

	var hm := _get_highscore_manager()
	var diff_idx: int = _get_difficulty_index()
	var old_best: int = best_score

	if hm == null:
		_last_has_hm = false
		_last_logged_in = false
		if final_score > best_score:
			best_score = final_score
			_save_best()
			_last_is_new_best = true
		else:
			_last_is_new_best = false
		_last_old_best = old_best
		_refresh_end_texts()
		return

	_last_has_hm = true
	if hm.has_method("get_local_best"):
		old_best = maxi(old_best, int(hm.call("get_local_best", diff_idx, GAME_KEY)))
	_last_old_best = old_best

	var is_new_best: bool = false
	if hm.has_method("submit_run_score"):
		is_new_best = bool(hm.call("submit_run_score", final_score, diff_idx, GAME_KEY))
	_last_is_new_best = is_new_best

	var hm_best: int = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else maxi(old_best, final_score)
	best_score = maxi(best_score, hm_best)
	_save_best()

	_last_logged_in = bool(hm.get("is_logged_in")) if "is_logged_in" in hm else false
	_refresh_end_texts()


func _init_grids() -> void:
	grid.clear()
	flash_grid.clear()
	for y in GRID_SIZE:
		var row: Array = []
		var frow: Array = []
		for x in GRID_SIZE:
			row.append(null)
			frow.append(0.0)
		grid.append(row)
		flash_grid.append(frow)


# ===================== AUDIO & GAMEOVERLAY =====================
func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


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
			_music_player.volume_db = _vol_to_db(m_vol, 0.24)
	if is_instance_valid(_sfx_player):
		if s_vol <= 0:
			_sfx_player.volume_db = -80.0
			if _sfx_player.playing:
				_sfx_player.stop()
		else:
			_sfx_player.volume_db = _vol_to_db(s_vol, 0.55)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	for n in ["pickup", "place", "clear", "combo", "gravity", "gameover"]:
		_sfx_cache[n] = _build_sfx(n)

	_music_stream = _build_music_loop()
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


func _build_sfx(n: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.12
	match n:
		"pickup": dur = 0.055
		"place": dur = 0.09
		"clear": dur = 0.20
		"combo": dur = 0.26
		"gravity": dur = 0.16
		"gameover": dur = 0.38

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var env := (1.0 - prog) * minf(1.0, prog * 28.0)
		var raw := 0.0
		match n:
			"pickup":
				phase += TAU * lerpf(520.0, 780.0, prog) / float(mix_rate)
				raw = sin(phase) * 0.24
			"place":
				phase += TAU * lerpf(240.0, 150.0, prog) / float(mix_rate)
				raw = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * 0.30
			"clear":
				var f := 523.25 if prog < 0.45 else 783.99
				phase += TAU * f / float(mix_rate)
				raw = (sin(phase) * 0.65 + sin(phase * 1.5) * 0.35) * 0.34
			"combo":
				var f := 587.33 if prog < 0.33 else (880.0 if prog < 0.66 else 1174.66)
				phase += TAU * f / float(mix_rate)
				raw = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.4) * 0.36
			"gravity":
				phase += TAU * lerpf(320.0, 110.0, prog) / float(mix_rate)
				raw = sin(phase) * 0.28
			"gameover":
				phase += TAU * lerpf(310.0, 75.0, prog * prog) / float(mix_rate)
				raw = sin(phase) * 0.36

		var v := clampi(int(raw * env * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _build_music_loop() -> AudioStreamWAV:
	var mix_rate := 22050
	var bpm := 118.0
	var beat_dur := 60.0 / bpm
	var beats := 32
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_seq := [110.0, 110.0, 130.81, 146.83, 164.81, 146.83, 130.81, 98.0]
	var lead_seq := [440.0, 523.25, 659.25, 587.33, 523.25, 440.0, 392.0, 440.0]
	var chords := [
		[220.0, 261.63, 329.63],
		[196.0, 246.94, 293.66],
		[174.61, 220.0, 261.63],
		[164.81, 246.94, 329.63],
	]

	var p_bass := 0.0
	var p_lead := 0.0
	var p_c1 := 0.0
	var p_c2 := 0.0
	var p_c3 := 0.0

	for i in samples:
		var t := float(i) / float(mix_rate)
		var beat_pos := t / beat_dur
		var step := int(beat_pos * 2.0) % 8
		var frac := fposmod(beat_pos * 2.0, 1.0)
		var ch_idx := int(beat_pos / 8.0) % 4
		var ch: Array = chords[ch_idx]

		p_bass += TAU * float(bass_seq[step]) / float(mix_rate)
		p_lead += TAU * float(lead_seq[step]) / float(mix_rate)
		p_c1 += TAU * float(ch[0]) / float(mix_rate)
		p_c2 += TAU * float(ch[1]) / float(mix_rate)
		p_c3 += TAU * float(ch[2]) / float(mix_rate)

		var env := 1.0 - frac * 0.72
		var pad := (sin(p_c1) + sin(p_c2) * 0.65 + sin(p_c3) * 0.45) * 0.065
		var bass := sin(p_bass) * env * 0.125
		var lead := (sin(p_lead) * 0.65 + sin(p_lead * 0.5) * 0.35) * env * 0.075

		var mix := clampf(pad + bass + lead, -0.85, 0.85)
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
	if not is_instance_valid(_sfx_player):
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st != null:
		_sfx_player.stream = st
		_sfx_player.play()


# ===================== LAYOUT & SPIELLOGIK =====================
func _refresh_layout(initial: bool = false) -> void:
	var s := get_viewport_rect().size
	if s.x <= 20.0 or s.y <= 20.0:
		s = Vector2(720.0, 1280.0)
	if not initial and s == screen:
		return
	screen = s

	var top_hud_h := 112.0
	var dock_h := clampf(screen.y * 0.20, 130.0, 185.0)
	var avail_w := maxf(240.0, screen.x - 48.0)
	var avail_h := maxf(240.0, screen.y - top_hud_h - dock_h - 44.0)

	cell_size = floorf(minf(avail_w, avail_h) / float(GRID_SIZE))
	var board_px := cell_size * float(GRID_SIZE)
	var bx := floorf((screen.x - board_px) * 0.5)
	var by := floorf(top_hud_h + maxf(8.0, (avail_h - board_px) * 0.45))
	board_rect = Rect2(bx, by, board_px, board_px)

	dock_rects.clear()
	var slot_w := (screen.x - 64.0) / 3.0
	var dock_y := screen.y - dock_h - 14.0
	for i in 3:
		var sx := 24.0 + float(i) * (slot_w + 8.0)
		dock_rects.append(Rect2(sx, dock_y, slot_w, dock_h))

	var rev_w := clampf(screen.x * 0.68, 250.0, 440.0)
	var rev_h := 52.0
	revive_btn_rect = Rect2((screen.x - rev_w) * 0.5, screen.y * 0.555, rev_w, rev_h)


func _on_size_changed() -> void:
	_refresh_layout(false)
	queue_redraw()


func _new_game() -> void:
	_refresh_layout(true)
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			grid[y][x] = null
			flash_grid[y][x] = 0.0
	score = 0
	combo = 0
	turns_until_gravity = GRAVITY_TURNS_MAX
	drag_slot = -1
	hover_cell = Vector2i(-1, -1)
	hover_valid = false
	_revive_loading = false
	shake = 0.0
	_score_submitted = false
	_last_final_score = 0
	_last_old_best = 0
	_last_is_new_best = false
	_last_has_hm = false
	_last_logged_in = false
	_round_score_text = ""
	_record_status_text = ""
	_sync_hint_text = ""
	phase = Phase.PLAYING
	particles.clear()
	popups.clear()
	_refill_hand()
	_check_game_over()
	_sync_music()
	queue_redraw()


func _restart_after_game_over() -> void:
	_new_game()


func _random_shape() -> Dictionary:
	var src: Dictionary = SHAPES[randi() % SHAPES.size()]
	var cells_copy: Array[Vector2i] = []
	for c in src["cells"]:
		cells_copy.append(c)
	return {
		"cells": cells_copy,
		"color": Color(src["color"]),
	}


func _refill_hand() -> void:
	hand.clear()
	for i in 3:
		hand.append(_random_shape())


func _hand_empty() -> bool:
	for item in hand:
		if item != null:
			return false
	return true


func _can_place(shape_cells: Array, origin: Vector2i) -> bool:
	for c in shape_cells:
		var gx: int = origin.x + int(c.x)
		var gy: int = origin.y + int(c.y)
		if gx < 0 or gx >= GRID_SIZE or gy < 0 or gy >= GRID_SIZE:
			return false
		if grid[gy][gx] != null:
			return false
	return true


func _can_place_anywhere(shape_cells: Array) -> bool:
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			if _can_place(shape_cells, Vector2i(x, y)):
				return true
	return false


func _has_any_valid_move() -> bool:
	for item in hand:
		if item != null and _can_place_anywhere(item["cells"]):
			return true
	return false


func _check_game_over() -> void:
	if _has_any_valid_move():
		return
	phase = Phase.GAME_OVER
	drag_slot = -1
	hover_cell = Vector2i(-1, -1)
	hover_valid = false
	_submit_run_highscore(score)
	_play_sfx("gameover")


func _screen_to_grid_origin(world_pt: Vector2, shape_cells: Array) -> Vector2i:
	var min_x := 999
	var max_x := -999
	var min_y := 999
	var max_y := -999
	for c in shape_cells:
		min_x = mini(min_x, int(c.x))
		max_x = maxi(max_x, int(c.x))
		min_y = mini(min_y, int(c.y))
		max_y = maxi(max_y, int(c.y))

	var span_w := float(max_x - min_x + 1) * cell_size
	var span_h := float(max_y - min_y + 1) * cell_size
	var top_left := world_pt - Vector2(span_w * 0.5, span_h * 0.5)

	var gx := int(round((top_left.x - board_rect.position.x) / cell_size)) - min_x
	var gy := int(round((top_left.y - board_rect.position.y) / cell_size)) - min_y
	return Vector2i(gx, gy)


func _place_shape(slot_idx: int, origin: Vector2i) -> void:
	if slot_idx < 0 or slot_idx >= hand.size() or hand[slot_idx] == null:
		return
	var shape: Dictionary = hand[slot_idx]
	var cells: Array = shape["cells"]
	var col: Color = shape["color"]
	if not _can_place(cells, origin):
		return

	for c in cells:
		var gx: int = origin.x + int(c.x)
		var gy: int = origin.y + int(c.y)
		grid[gy][gx] = col
		flash_grid[gy][gx] = 0.55
		var center := board_rect.position + (Vector2(gx, gy) + Vector2(0.5, 0.5)) * cell_size
		_spawn_burst(center, col, 6, 45.0, 130.0)

	hand[slot_idx] = null
	score += cells.size() * 10
	_play_sfx("place")

	var cleared_lines := _clear_full_lines()

	turns_until_gravity -= 1
	if turns_until_gravity <= 0:
		turns_until_gravity = GRAVITY_TURNS_MAX
		var grav_lines := _apply_tetris_gravity()
		cleared_lines += grav_lines

	if cleared_lines > 0:
		combo += 1
		var mult := maxi(1, combo)
		var line_pts := cleared_lines * 100 * mult + (cleared_lines - 1) * 75 * mult
		score += line_pts
		shake = minf(14.0, 4.5 + float(cleared_lines) * 2.5)
		var mid := board_rect.position + board_rect.size * 0.5
		if combo >= 2:
			var combo_pop := _t("BT_COMBO_POPUP", "COMBO x%d  +%d") % [combo, line_pts]
			_add_popup(mid + Vector2(0.0, -28.0), combo_pop, COL_ACCENT)
			_play_sfx("combo")
		else:
			_add_popup(mid + Vector2(0.0, -28.0), "+%d" % line_pts, COL_NEON)
			_play_sfx("clear")
	else:
		combo = 0

	if score > best_score:
		best_score = score
		_save_best()

	if _hand_empty():
		_refill_hand()

	_check_game_over()
	queue_redraw()


func _clear_full_lines() -> int:
	var full_rows: Array[int] = []
	var full_cols: Array[int] = []

	for y in GRID_SIZE:
		var row_full := true
		for x in GRID_SIZE:
			if grid[y][x] == null:
				row_full = false
				break
		if row_full:
			full_rows.append(y)

	for x in GRID_SIZE:
		var col_full := true
		for y in GRID_SIZE:
			if grid[y][x] == null:
				col_full = false
				break
		if col_full:
			full_cols.append(x)

	if full_rows.is_empty() and full_cols.is_empty():
		return 0

	var to_clear := {}
	for y in full_rows:
		for x in GRID_SIZE:
			to_clear[Vector2i(x, y)] = true
	for x in full_cols:
		for y in GRID_SIZE:
			to_clear[Vector2i(x, y)] = true

	for k in to_clear:
		var pt: Vector2i = k
		var c_val = grid[pt.y][pt.x]
		var col: Color = c_val if c_val != null else COL_NEON
		var center := board_rect.position + (Vector2(pt.x, pt.y) + Vector2(0.5, 0.5)) * cell_size
		_spawn_burst(center, col.lightened(0.25), 10, 70.0, 210.0)
		grid[pt.y][pt.x] = null
		flash_grid[pt.y][pt.x] = 0.0

	return full_rows.size() + full_cols.size()


func _apply_tetris_gravity() -> int:
	var moved_any := false
	for x in GRID_SIZE:
		var write_y := GRID_SIZE - 1
		for y in range(GRID_SIZE - 1, -1, -1):
			if grid[y][x] != null:
				if y != write_y:
					grid[write_y][x] = grid[y][x]
					grid[y][x] = null
					flash_grid[write_y][x] = 0.35
					moved_any = true
				write_y -= 1

	if moved_any:
		_play_sfx("gravity")
		_add_popup(board_rect.position + Vector2(board_rect.size.x * 0.5, 24.0), _t("BT_GRAVITY_DROP", "GRAVITY DROP!"), COL_NEON)

	var extra_lines := 0
	var burst_clears := _clear_full_lines()
	while burst_clears > 0:
		extra_lines += burst_clears
		for x in GRID_SIZE:
			var write_y := GRID_SIZE - 1
			for y in range(GRID_SIZE - 1, -1, -1):
				if grid[y][x] != null:
					if y != write_y:
						grid[write_y][x] = grid[y][x]
						grid[y][x] = null
					write_y -= 1
		burst_clears = _clear_full_lines()

	return extra_lines


# ===================== EINGABE =====================
func _begin_pointer(pt: Vector2) -> void:
	if phase == Phase.GAME_OVER:
		if _revive_loading:
			return
		if _can_offer_revive() and revive_btn_rect.grow(10.0).has_point(pt):
			_start_revive_ad()
			return
		drag_slot = -1
		_restart_after_game_over()
		return
	for i in dock_rects.size():
		if i < hand.size() and hand[i] != null and dock_rects[i].has_point(pt):
			drag_slot = i
			drag_pos = pt
			_update_hover(drag_pos + drag_offset)
			_play_sfx("pickup")
			queue_redraw()
			return


func _move_pointer(pt: Vector2) -> void:
	if drag_slot < 0 or phase != Phase.PLAYING:
		return
	drag_pos = pt
	_update_hover(drag_pos + drag_offset)
	queue_redraw()


func _end_pointer(pt: Vector2) -> void:
	if phase != Phase.PLAYING or drag_slot < 0:
		drag_slot = -1
		hover_cell = Vector2i(-1, -1)
		hover_valid = false
		return
	drag_pos = pt
	var probe := drag_pos + drag_offset
	var shape: Dictionary = hand[drag_slot]
	var origin := _screen_to_grid_origin(probe, shape["cells"])
	if _can_place(shape["cells"], origin):
		_place_shape(drag_slot, origin)
	drag_slot = -1
	hover_cell = Vector2i(-1, -1)
	hover_valid = false
	queue_redraw()


func _update_hover(probe: Vector2) -> void:
	if drag_slot < 0 or drag_slot >= hand.size() or hand[drag_slot] == null:
		hover_cell = Vector2i(-1, -1)
		hover_valid = false
		return
	var cells: Array = hand[drag_slot]["cells"]
	var origin := _screen_to_grid_origin(probe, cells)
	if _can_place(cells, origin):
		hover_cell = origin
		hover_valid = true
	else:
		hover_cell = Vector2i(-1, -1)
		hover_valid = false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.position)
		else:
			_end_pointer(event.position)
	elif event is InputEventScreenDrag:
		_move_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(event.position)
		elif drag_slot >= 0:
			_end_pointer(event.position)
	elif event is InputEventMouseMotion:
		if drag_slot >= 0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_move_pointer(event.position)
		elif drag_slot >= 0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_pointer(event.position)
	elif event.is_action_pressed("ui_cancel"):
		for cand in [ALT_MENU_SCENE, MENU_SCENE]:
			if ResourceLoader.exists(cand):
				get_tree().change_scene_to_file(cand)
				break


# ===================== EFFEKT-LOOP & ZEICHNEN =====================
func _spawn_burst(world_pos: Vector2, col: Color, count: int, min_spd: float, max_spd: float) -> void:
	for i in count:
		var ang := randf() * TAU
		var spd := randf_range(min_spd, max_spd)
		var p := Particle.new()
		p.pos = world_pos
		p.vel = Vector2(cos(ang), sin(ang)) * spd
		p.max_life = randf_range(0.25, 0.55)
		p.life = p.max_life
		p.size = randf_range(4.0, 8.5)
		p.color = col
		particles.append(p)


func _add_popup(world_pos: Vector2, txt: String, col: Color) -> void:
	var pop := FloatingText.new()
	pop.pos = world_pos
	pop.vel = Vector2(0.0, -54.0)
	pop.max_life = 0.95
	pop.life = pop.max_life
	pop.text = txt
	pop.color = col
	popups.append(pop)


func _process(delta: float) -> void:
	_refresh_layout(false)
	clock += delta
	shake = maxf(shake - delta * 34.0, 0.0)

	for y in GRID_SIZE:
		for x in GRID_SIZE:
			if float(flash_grid[y][x]) > 0.0:
				flash_grid[y][x] = maxf(0.0, float(flash_grid[y][x]) - delta * 2.4)

	for i in range(particles.size() - 1, -1, -1):
		var p: Particle = particles[i]
		p.pos += p.vel * delta
		p.vel *= 0.91
		p.life -= delta
		if p.life <= 0.0:
			particles.remove_at(i)

	for i in range(popups.size() - 1, -1, -1):
		var ft: FloatingText = popups[i]
		ft.pos += ft.vel * delta
		ft.vel *= 0.94
		ft.life -= delta
		if ft.life <= 0.0:
			popups.remove_at(i)

	queue_redraw()


func _draw_bevel_tile(rect: Rect2, col: Color, flash_alpha: float = 0.0) -> void:
	draw_rect(rect, col)
	var top_bar := Rect2(rect.position.x, rect.position.y, rect.size.x, maxf(3.0, rect.size.y * 0.16))
	draw_rect(top_bar, col.lightened(0.35))
	var bot_bar := Rect2(rect.position.x, rect.end.y - maxf(3.0, rect.size.y * 0.16), rect.size.x, maxf(3.0, rect.size.y * 0.16))
	draw_rect(bot_bar, col.darkened(0.35))
	draw_rect(rect, col.lightened(0.45), false, 1.5)
	if flash_alpha > 0.01:
		draw_rect(rect, Color(1.0, 1.0, 1.0, clampf(flash_alpha, 0.0, 0.85)))


func _draw_shape_cells(cells: Array, col: Color, top_left: Vector2, tile_px: float, alpha: float = 1.0, is_ghost: bool = false) -> void:
	var pad := maxf(1.5, tile_px * 0.08)
	for c in cells:
		var r := Rect2(
			top_left + Vector2(float(c.x) * tile_px + pad, float(c.y) * tile_px + pad),
			Vector2(tile_px - pad * 2.0, tile_px - pad * 2.0)
		)
		if is_ghost:
			draw_rect(r, Color(col.r, col.g, col.b, 0.24 * alpha))
			draw_rect(r, Color(col.r, col.g, col.b, 0.85 * alpha), false, 2.0)
		else:
			var draw_col := Color(col.r, col.g, col.b, alpha)
			_draw_bevel_tile(r, draw_col)


func _draw() -> void:
	var shake_off := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))

	# Hintergrund-Gradient & dezentes Grid-Glühen
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(screen.x, 0.0), screen, Vector2(0.0, screen.y)]),
		PackedColorArray([COL_BG_TOP, COL_BG_TOP, COL_BG_BOT, COL_BG_BOT])
	)

	var font: Font = ThemeDB.fallback_font
	# Top-HUD: Score, Best, Combo & Gravity-Zähler
	var score_hud := _t("BT_HUD_SCORE", "PUNKTE  %d") % score
	var best_hud := _t("BT_HUD_BEST", "REKORD  %d") % best_score
	draw_string(font, Vector2(24.0, 38.0) + shake_off, score_hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_ACCENT)
	draw_string(font, Vector2(24.0, 72.0) + shake_off, best_hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.75, 0.82, 1.0))

	var grav_txt := _t("BT_HUD_GRAV", "GRAV: %d") % turns_until_gravity
	draw_string(font, Vector2(screen.x - 190.0, 38.0) + shake_off, grav_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_NEON)
	if combo >= 2:
		var combo_hud := _t("BT_HUD_COMBO", "COMBO x%d") % combo
		draw_string(font, Vector2(screen.x - 190.0, 72.0) + shake_off, combo_hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_ACCENT)

	# Spielfeld-Rahmen & Zellen
	var b_rect := Rect2(board_rect.position + shake_off, board_rect.size)
	draw_rect(b_rect.grow(8.0), Color(0.18, 0.08, 0.36, 0.45))
	draw_rect(b_rect, COL_BOARD_BG)
	draw_rect(b_rect, COL_NEON, false, 2.5)

	var pad := maxf(1.5, cell_size * 0.08)
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			var cell_r := Rect2(
				b_rect.position + Vector2(float(x) * cell_size + pad, float(y) * cell_size + pad),
				Vector2(cell_size - pad * 2.0, cell_size - pad * 2.0)
			)
			draw_rect(cell_r, COL_CELL_EMPTY)
			var occupied = grid[y][x]
			if occupied != null:
				_draw_bevel_tile(cell_r, occupied, float(flash_grid[y][x]))

	# Vorschau-Geist beim Ziehen
	if drag_slot >= 0 and drag_slot < hand.size() and hand[drag_slot] != null and hover_valid and hover_cell.x >= 0:
		var sh: Dictionary = hand[drag_slot]
		var ghost_tl := b_rect.position + Vector2(float(hover_cell.x) * cell_size, float(hover_cell.y) * cell_size)
		_draw_shape_cells(sh["cells"], sh["color"], ghost_tl, cell_size, 1.0, true)

	# Ablage-Slots unten (3 Formen)
	for i in dock_rects.size():
		var d_rect := Rect2(dock_rects[i].position + shake_off, dock_rects[i].size)
		draw_rect(d_rect, Color(0.07, 0.08, 0.18, 0.72))
		draw_rect(d_rect, Color(0.45, 0.55, 0.85, 0.35), false, 1.5)
		if i < hand.size() and hand[i] != null and i != drag_slot:
			var sh: Dictionary = hand[i]
			var cells: Array = sh["cells"]
			var min_c := Vector2i(99, 99)
			var max_c := Vector2i(-99, -99)
			for c in cells:
				min_c.x = mini(min_c.x, int(c.x))
				min_c.y = mini(min_c.y, int(c.y))
				max_c.x = maxi(max_c.x, int(c.x))
				max_c.y = maxi(max_c.y, int(c.y))
			var span := Vector2(float(max_c.x - min_c.x + 1), float(max_c.y - min_c.y + 1))
			var mini_tile := minf((d_rect.size.x - 24.0) / maxf(1.0, span.x), (d_rect.size.y - 24.0) / maxf(1.0, span.y))
			mini_tile = minf(mini_tile, cell_size * 0.65)
			var total_sz := span * mini_tile
			var start_pos := d_rect.position + (d_rect.size - total_sz) * 0.5 - Vector2(float(min_c.x) * mini_tile, float(min_c.y) * mini_tile)
			_draw_shape_cells(cells, sh["color"], start_pos, mini_tile, 1.0, false)

	# Gezogene Form über dem Finger/Mauszeiger
	if drag_slot >= 0 and drag_slot < hand.size() and hand[drag_slot] != null:
		var sh: Dictionary = hand[drag_slot]
		var cells: Array = sh["cells"]
		var min_c := Vector2i(99, 99)
		var max_c := Vector2i(-99, -99)
		for c in cells:
			min_c.x = mini(min_c.x, int(c.x))
			min_c.y = mini(min_c.y, int(c.y))
			max_c.x = maxi(max_c.x, int(c.x))
			max_c.y = maxi(max_c.y, int(c.y))
		var span := Vector2(float(max_c.x - min_c.x + 1), float(max_c.y - min_c.y + 1)) * cell_size
		var probe := drag_pos + drag_offset + shake_off
		var top_left := probe - span * 0.5 - Vector2(float(min_c.x) * cell_size, float(min_c.y) * cell_size)
		_draw_shape_cells(cells, sh["color"], top_left, cell_size, 0.95, false)

	# Partikel & schwebende Punktezahlen
	for p in particles:
		var a := clampf(p.life / p.max_life, 0.0, 1.0)
		var sz := p.size * a
		var col := p.color
		col.a *= a
		draw_rect(Rect2(p.pos - Vector2(sz, sz) * 0.5 + shake_off, Vector2(sz, sz)), col)

	for ft in popups:
		var a := clampf(ft.life / ft.max_life, 0.0, 1.0)
		var col := ft.color
		col.a *= a
		draw_string(font, ft.pos + shake_off, ft.text, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 26, col)

	# Game Over
	if phase == Phase.GAME_OVER:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.02, 0.02, 0.07, 0.78))
		draw_string(font, Vector2(0.0, screen.y * 0.30), _t("BT_NO_MOVES", "KEIN ZUG MEHR"), HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 42, COL_TEXT)
		var round_line: String = _round_score_text if not _round_score_text.is_empty() else (_t("BT_ROUND_SCORE", "Runden-Score: %d") % score)
		draw_string(font, Vector2(0.0, screen.y * 0.37), round_line, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 26, COL_ACCENT)
		var rec_line: String = _record_status_text if not _record_status_text.is_empty() else (_t("BT_RECORD_SIMPLE", "Rekord: %d") % best_score)
		draw_string(font, Vector2(0.0, screen.y * 0.42), rec_line, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 20, COL_TEXT)
		if not _sync_hint_text.is_empty():
			draw_string(font, Vector2(0.0, screen.y * 0.47), _sync_hint_text, HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 17, Color(0.75, 0.85, 1.0))

		if _can_offer_revive():
			var rem: int = AdsManager.get_remaining_revives()
			var rev_txt: String = _t("BT_REVIVE_LOADING", "Werbung wird geladen...") if _revive_loading else (_t("BT_REVIVE_BTN", "Werbung schauen & weiter (%d/3)") % rem)
			draw_rect(revive_btn_rect, Color(0.08, 0.14, 0.26, 0.96), true)
			draw_rect(revive_btn_rect, COL_NEON, false, 2.2)
			var rev_text_y: float = revive_btn_rect.position.y + revive_btn_rect.size.y * 0.5 + 8.0
			draw_string(font, Vector2(revive_btn_rect.position.x, rev_text_y), rev_txt, HORIZONTAL_ALIGNMENT_CENTER, int(revive_btn_rect.size.x), 21, COL_NEON)

		var restart_y := screen.y * 0.67
		draw_string(font, Vector2(0.0, restart_y), _t("BT_RESTART_HINT", "Tippen oder Klicken für neue Runde"), HORIZONTAL_ALIGNMENT_CENTER, int(screen.x), 20, COL_ACCENT)

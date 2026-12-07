extends Node2D

const PADDLE := Vector2(20.0, 120.0)
const BALL := 20.0
const AI_SPEED := 235.0
const BASE_BALL_SPEED := 450.0
const WIN_SCORE := 5
const POINTS_PER_GOAL := 10
const PENALTY_PER_OPPONENT_GOAL := 5
const BOOST_FACTOR := 1.6
const BOOST_TIME := 8.0
const POWER_RADIUS := 28.0
const GAME_KEY := "pong"
const FALLBACK_MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const DIFF_KEYS := ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]

# 16:9-Querformat-Regel (Querformat: Breite > Höhe, inkl. typischer Smartphone-/Fenster-Abweichungen)
const MIN_LANDSCAPE_RATIO := 1.45
const MAX_LANDSCAPE_RATIO := 2.45

# Supabase Realtime Broadcast (aus HighscoreManager)
const SUPABASE_REALTIME_URL := "https://ovjvhsetmbragwyrvvfo.supabase.co"
const SUPABASE_REALTIME_KEY := "sb_publishable_ItuA6NqWbe9E7lImJl3xZQ_y2trBTbJ"
const RANDOM_LOBBY_TOPIC := "realtime:pong-random"
const HEARTBEAT_INTERVAL := 25.0
const RANDOM_PING_INTERVAL := 0.4
const HANDSHAKE_RETRY_INTERVAL := 0.4
const RANDOM_ACCEPT_MAX_RETRIES := 16

# Code-Spiel (Freunde): 4-stelliger Raumcode
const CODE_LENGTH := 4

# Timeouts & Verbindungs-Überwachung
const RESERVE_TIMEOUT := 4.0          # Zufall-Host: Reservierung ohne client_join verfällt
const CLIENT_MATCH_TIMEOUT := 8.0     # Zufall-Client: kein start vom Host -> neu suchen
const CLAIM_LOCK_MS := 4000           # Zufall-Client: so lange bleibt er bei einem geclaimten Host
const CODE_JOIN_TIMEOUT := 12.0       # Code-Client: kein Host im Raum gefunden (zählt ab Serververbindung)
const PING_INTERVAL := 1.0            # Lebenszeichen an den Gegner (im Match)
const PEER_TIMEOUT_MS := 6000         # Kein Lebenszeichen vom Gegner -> hat verlassen
const CLICK_DEBOUNCE_MS := 250        # Touch + emulierte Maus nicht doppelt auswerten

enum MenuStep { MAIN, HOST_OPTIONS, JOIN_OPTIONS, ENTER_CODE }
enum GameMode { VS_BOT, LOCAL_2P, ONLINE_HOST, ONLINE_CLIENT }

# Arcade-Farbpalette
const COL_BG := Color(0.04, 0.05, 0.09, 1.0)
const COL_COURT_TINT := Color(0.07, 0.09, 0.15, 0.68)
const COL_GRID := Color(0.24, 0.88, 0.98, 0.055)
const COL_CENTER_LINE := Color(0.24, 0.88, 0.98, 0.28)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.82)
const COL_PLAYER := Color(0.25, 1.0, 0.58, 1.0)
const COL_AI := Color(1.0, 0.26, 0.45, 1.0)
const COL_BOOST := Color(0.24, 0.88, 0.98, 1.0)
const COL_BALL := Color(0.96, 0.98, 1.0, 1.0)
const COL_POWER := Color(1.0, 0.82, 0.25, 1.0)
const COL_POWER_GLOW := Color(1.0, 0.82, 0.25, 0.24)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color

var game_mode: GameMode = GameMode.VS_BOT
var menu_step: MenuStep = MenuStep.MAIN
var mode_selection_active: bool = true
var waiting_for_peer: bool = false
var _match_started: bool = false
var _game_over_lock_timer: float = 0.0
var _win_anim_clock: float = 0.0
var _win_confetti_timer: float = 0.0
var _local_difficulty: int = 1
var _run_difficulty: int = 1
var _difficulty_locked: bool = false
var _revive_loading: bool = false

var _room_code: String = ""
var _net_status_key: String = ""
var _net_status_args: Array = []
var _net_sync_timer: float = 0.0
var _client_paddle_send_timer: float = 0.0
var _handshake_retry_timer: float = 0.0
var _pending_random_accept_payload: Dictionary = {}
var _random_accept_retries_left: int = 0

# Verbindungs- & Suchanzeige für Spieler
var _conn_phase_text: String = ""
var _conn_found_timer: float = 0.0
var _conn_found_active: bool = false

# Supabase WebSocket / Realtime Zustand
var _ws: WebSocketPeer = null
var _ws_connected: bool = false
var _peer_connected: bool = false
var _connected_peer_id: String = ""
var _is_random_match: bool = false
var _session_id: String = ""
var _active_topic: String = ""
var _lobby_topic: String = ""
var _joined_topics: Dictionary = {}
var _pending_joins: Dictionary = {}
var _ready_topics: Dictionary = {}
var _queued_broadcasts: Array = []
var _heartbeat_timer: float = 0.0
var _random_ping_timer: float = 0.0
var _msg_ref_counter: int = 0

# Matching / Überwachung: Timer & Zustand
var _reserve_timer: float = 0.0
var _client_wait_timer: float = 0.0
var _claimed_host_id: String = ""
var _claim_time_ms: int = 0
var _last_peer_msg_ms: int = 0
var _ping_timer: float = 0.0
var _code_wait_timer: float = 0.0
var _last_click_ms: int = 0

# "Spieler hat das Spiel verlassen"-Zustand
var _opponent_left: bool = false
var _left_random: bool = false
var _left_was_host: bool = false
var _left_ranked: bool = false
var _left_midround: bool = false
var _left_award: int = 0
var _left_won: bool = false

var _code_input: LineEdit = null

# Button-Rechtecke für Menü-Navigation, Warten & Game-Over
var _btn_1: Rect2 = Rect2()
var _btn_2: Rect2 = Rect2()
var _btn_3: Rect2 = Rect2()
var _btn_4: Rect2 = Rect2()
var _btn_back: Rect2 = Rect2()
var _btn_wait_back: Rect2 = Rect2()
var _btn_revive: Rect2 = Rect2()
var _btn_next_round: Rect2 = Rect2()
var _btn_main_menu: Rect2 = Rect2()

var player_y: float = 0.0
var right_y: float = 0.0
var _ai_target_offset: float = 0.0
var _touch_p1_idx: int = -1
var _touch_p2_idx: int = -1
var _last_touch_p1_y: float = 0.0
var _last_touch_p2_y: float = 0.0
var _mouse_drag_active: bool = false
var _mouse_drag_side: int = 0 # 0 = keiner, 1 = links, 2 = rechts
var _last_mouse_y: float = 0.0

var ball: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var score_p: int = 0
var score_r: int = 0
var game_over: bool = false
var font: Font = ThemeDB.fallback_font

var ai_speed: float = AI_SPEED
var ball_speed: float = 0.0
var anim_clock: float = 0.0

var last_hitter: int = 0
var power_active: bool = false
var power_pos: Vector2 = Vector2.ZERO
var power_timer: float = 6.0
var player_boost: float = 0.0
var right_boost: float = 0.0
var trail: Array[Vector2] = []

var _round_number: int = 0
var _total_run_points: int = 0
var _last_round_points: int = 0
var _score_submitted: bool = false
var _submitted_points: int = 0
var _has_won_round: bool = false
var _has_hm_error: bool = false
var _record_best_val: int = 0
var _record_prev_best_val: int = 0
var _was_logged_in: bool = false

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
	_session_id = "%d_%d" % [Time.get_ticks_usec(), randi_range(1000, 9999)]
	_setup_audio()
	_connect_overlay_audio()
	_connect_overlay_language()
	_setup_inputs()

	var s: Vector2 = get_viewport_rect().size
	player_y = s.y * 0.5
	right_y = s.y * 0.5
	_roll_ai_offset()

	var overlay := _get_overlay()
	if overlay != null:
		if overlay.has_signal("difficulty_changed") and not overlay.difficulty_changed.is_connected(_on_difficulty_changed):
			overlay.difficulty_changed.connect(_on_difficulty_changed)
		if "difficulty" in overlay:
			_local_difficulty = clampi(int(overlay.difficulty), 0, 2)
			_apply_difficulty_params(_local_difficulty)
		else:
			ball_speed = BASE_BALL_SPEED
			ai_speed = AI_SPEED
	else:
		ball_speed = BASE_BALL_SPEED
		ai_speed = AI_SPEED

	_prepare_mode_selection()
	refresh_translations()
	_sync_music()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)


func _get_ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func _is_bot_match() -> bool:
	return game_mode == GameMode.VS_BOT and _room_code.is_empty()


func _can_offer_revive() -> bool:
	if not game_over or _did_i_win() or _opponent_left:
		return false
	if not _is_bot_match():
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
	if rewarded and game_over and not _did_i_win() and _is_bot_match():
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	var s: Vector2 = get_viewport_rect().size
	_apply_difficulty_params(_run_difficulty)
	score_r = maxi(0, WIN_SCORE - 1)
	game_over = false
	_opponent_left = false
	_game_over_lock_timer = 0.0
	_win_anim_clock = 0.0
	_win_confetti_timer = 0.0
	_score_submitted = false
	_submitted_points = 0
	_has_won_round = false
	_last_round_points = 0
	player_y = s.y * 0.5
	right_y = s.y * 0.5
	player_boost = 0.0
	right_boost = 0.0
	power_active = false
	power_timer = 6.0
	_touch_p1_idx = -1
	_touch_p2_idx = -1
	_mouse_drag_active = false
	_mouse_drag_side = 0
	reset_ball(1)
	_sync_music()
	queue_redraw()
	_trigger_local_countdown()


func _is_ranked_match() -> bool:
	# Code-Matches geben absichtlich keine Punkte (Schutz vor Boosting mit 2 Accounts)
	if not _room_code.is_empty():
		return false
	match game_mode:
		GameMode.VS_BOT:
			return true
		GameMode.ONLINE_HOST, GameMode.ONLINE_CLIENT:
			return _is_random_match
		GameMode.LOCAL_2P:
			return false
		_:
			return false


func _is_click_duplicate() -> bool:
	# Auf dem Handy kommt ein Tipp als Touch UND als emulierte Maus an -> nur einmal auswerten
	var now := Time.get_ticks_msec()
	if now - _last_click_ms < CLICK_DEBOUNCE_MS:
		return true
	_last_click_ms = now
	return false


# Nur Ziffern behalten (Raumcode besteht aus 4 Ziffern)
func _normalize_code(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		if ch.is_valid_int():
			out += ch
	return out


func _connect_overlay_language() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(_locale_code: String) -> void:
	refresh_translations()


func _default_fallback_for_key(key: String) -> String:
	match key:
		"PONG_SEARCHING_RANDOM":
			return "Suche Gegner... (~1–3 Sek.)"
		"PONG_WAITING_OPPONENT":
			return "Warte auf Gegner..."
		"PONG_BACK":
			return "Zurück"
		"PONG_CONNECTED":
			return "Gegner gefunden!"
		"PONG_NO_HOST_FOUND":
			return "Kein Host gefunden."
		"PONG_HOST_DISCONNECTED":
			return "Host hat Verbindung getrennt."
		"PONG_ENTER_CODE_FIRST":
			return "Bitte einen 4-stelligen Code eingeben."
		"PONG_HOST_WAITING_CODE":
			return "Raumcode: %s – Warte auf Gegner..."
		"PONG_HOST_WAITING_RANDOM":
			return "Suche Gegner... (~1–3 Sek.)"
		"PONG_CONNECTING_CODE":
			return "Verbinde mit Server (%s)..."
		"PONG_PEER_CONNECTED":
			return "Gegner gefunden!"
		"PONG_PEER_LEFT":
			return "Gegner hat das Spiel verlassen."
		"PONG_HOST_START_FAILED":
			return "Host konnte nicht gestartet werden."
		"PONG_CONNECT_FAILED":
			return "Verbindung fehlgeschlagen."
		"PONG_CONNECTION_LOST":
			return "Verbindung zum Server verloren."
		"PONG_ROOM_FULL":
			return "Raum ist bereits voll."
		"PONG_OPPONENT_LEFT":
			return "Spieler hat das Spiel verlassen"
		_:
			return key


func _tr(key: String, fallback: String = "") -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		if not fallback.is_empty():
			return fallback
		return _default_fallback_for_key(key)
	return out


func _tr_fmt(key: String, args: Array, fallback: String = "") -> String:
	var tmpl := _tr(key, fallback)
	if args.is_empty():
		return tmpl
	var placeholders := tmpl.count("%s") + tmpl.count("%d") + tmpl.count("%f")
	if placeholders == args.size():
		return tmpl % args
	return tmpl


func refresh_translations() -> void:
	if _code_input != null:
		_code_input.placeholder_text = _tr("PONG_PLACEHOLDER_CODE", "Code (4 Ziffern)")
	queue_redraw()


func _set_net_status(key: String, args: Array = []) -> void:
	_net_status_key = key
	_net_status_args = args.duplicate()


func _clear_net_status() -> void:
	_net_status_key = ""
	_net_status_args.clear()


func _set_conn_phase(text: String, found_banner: bool = false) -> void:
	_conn_phase_text = text
	_conn_found_active = found_banner
	_conn_found_timer = 0.75 if found_banner else 0.0


func _clear_conn_phase() -> void:
	_conn_phase_text = ""
	_conn_found_active = false
	_conn_found_timer = 0.0


func _format_translated(key: String, args: Array = []) -> String:
	return _tr_fmt(key, args)


func _get_net_status_text() -> String:
	if _net_status_key.is_empty():
		return ""
	return _format_translated(_net_status_key, _net_status_args)


func _is_aspect_16_9_allowed() -> bool:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return false
	if vp.x <= vp.y:
		return false
	var ratio: float = vp.x / vp.y
	return ratio >= MIN_LANDSCAPE_RATIO and ratio <= MAX_LANDSCAPE_RATIO


func _on_viewport_resized() -> void:
	_layout_code_inputs()
	if not _is_aspect_16_9_allowed():
		if _code_input != null:
			_code_input.hide()
	elif mode_selection_active and menu_step == MenuStep.ENTER_CODE:
		_set_code_inputs_visible(true)
	queue_redraw()


func _on_code_text_submitted(new_text: String) -> void:
	if mode_selection_active and menu_step == MenuStep.ENTER_CODE:
		_start_join_game(true, new_text)


# Eingabefeld: nur Ziffern, max. 4. Bei der 4. Ziffer wird automatisch beigetreten.
func _on_code_text_changed(new_text: String) -> void:
	var clean := _normalize_code(new_text)
	if clean.length() > CODE_LENGTH:
		clean = clean.substr(0, CODE_LENGTH)
	if clean != new_text and _code_input != null:
		_code_input.text = clean
		_code_input.caret_column = clean.length()
	if clean.length() == CODE_LENGTH and mode_selection_active and menu_step == MenuStep.ENTER_CODE:
		_start_join_game(true, clean)


func _setup_inputs() -> void:
	_code_input = LineEdit.new()
	_code_input.placeholder_text = _tr("PONG_PLACEHOLDER_CODE", "Code (4 Ziffern)")
	_code_input.max_length = CODE_LENGTH
	_code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_code_input.add_theme_font_size_override("font_size", 28)
	_code_input.text_submitted.connect(_on_code_text_submitted)
	_code_input.text_changed.connect(_on_code_text_changed)
	_code_input.hide()
	add_child(_code_input)


func _layout_code_inputs() -> void:
	if _code_input == null:
		return
	var s: Vector2 = get_viewport_rect().size
	var center_x: float = s.x * 0.5
	var w: float = clampf(s.x * 0.68, 220.0, 380.0)
	var x: float = center_x - w * 0.5
	_code_input.position = Vector2(x, s.y * 0.36)
	_code_input.size = Vector2(w, 48.0)


func _set_code_inputs_visible(vis: bool) -> void:
	var allowed := vis and _is_aspect_16_9_allowed()
	if _code_input != null:
		_code_input.visible = allowed
		if allowed:
			_layout_code_inputs()
			_code_input.grab_focus()
		else:
			_code_input.release_focus()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_hide()


func _exit_tree() -> void:
	_commit_run_highscore_on_exit()
	_send_bye_and_flush()
	_close_network_peer()


# ===================== MENÜ-LAYOUT =====================
# Berechnet die Button-Rechtecke für den aktuellen Menüschritt.
# Wird beim Zeichnen UND bei jedem Klick aufgerufen, damit die Rechtecke nie veraltet sind.
func _layout_menu_buttons() -> void:
	var s: Vector2 = get_viewport_rect().size
	var court_w: float = s.x - 28.0
	var center_x: float = s.x * 0.5
	var btn_w: float = clampf(court_w * 0.72, 230.0, 420.0)
	var btn_h: float = 54.0
	var gap: float = 14.0
	var btn_x: float = center_x - btn_w * 0.5
	_btn_1 = Rect2()
	_btn_2 = Rect2()
	_btn_3 = Rect2()
	_btn_4 = Rect2()
	_btn_back = Rect2()
	match menu_step:
		MenuStep.MAIN:
			var y1: float = s.y * 0.28
			var y2: float = y1 + btn_h + gap
			var y3: float = y2 + btn_h + gap
			var y4: float = y3 + btn_h + gap
			var yb: float = y4 + btn_h + 18.0
			_btn_1 = Rect2(btn_x, y1, btn_w, btn_h)
			_btn_2 = Rect2(btn_x, y2, btn_w, btn_h)
			_btn_3 = Rect2(btn_x, y3, btn_w, btn_h)
			_btn_4 = Rect2(btn_x, y4, btn_w, btn_h)
			_btn_back = Rect2(btn_x, yb, btn_w, 48.0)
		MenuStep.HOST_OPTIONS, MenuStep.JOIN_OPTIONS:
			var hy1: float = s.y * 0.34
			var hy2: float = hy1 + btn_h + gap
			var hyb: float = hy2 + btn_h + 20.0
			_btn_1 = Rect2(btn_x, hy1, btn_w, btn_h)
			_btn_2 = Rect2(btn_x, hy2, btn_w, btn_h)
			_btn_back = Rect2(btn_x, hyb, btn_w, 48.0)
		MenuStep.ENTER_CODE:
			var cy1: float = s.y * 0.52
			var cyb: float = cy1 + btn_h + gap
			_btn_1 = Rect2(btn_x, cy1, btn_w, btn_h)
			_btn_back = Rect2(btn_x, cyb, btn_w, 48.0)


# ===================== SUPABASE REALTIME BROADCAST =====================
func _get_supabase_url() -> String:
	var hm := _get_highscore_manager()
	if hm != null and "supabase_url" in hm:
		var u := str(hm.get("supabase_url")).strip_edges()
		if not u.is_empty():
			return u
	return SUPABASE_REALTIME_URL


func _get_supabase_key() -> String:
	var hm := _get_highscore_manager()
	if hm != null and "supabase_api_key" in hm:
		var k := str(hm.get("supabase_api_key")).strip_edges()
		if not k.is_empty():
			return k
	return SUPABASE_REALTIME_KEY


func _build_realtime_ws_url() -> String:
	var base := _get_supabase_url().trim_suffix("/")
	if base.begins_with("https://"):
		base = "wss://" + base.trim_prefix("https://")
	elif base.begins_with("http://"):
		base = "ws://" + base.trim_prefix("http://")
	var api_key := _get_supabase_key().uri_encode()
	return "%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [base, api_key]


func _next_ref() -> String:
	_msg_ref_counter += 1
	return str(_msg_ref_counter)


func _reset_handshake_retries() -> void:
	_handshake_retry_timer = 0.0
	_pending_random_accept_payload.clear()
	_random_accept_retries_left = 0


func _connect_realtime_socket(lobby_topic: String, game_topic: String) -> bool:
	# ACHTUNG: _close_network_peer() setzt u.a. _is_random_match zurück.
	# Aufrufer müssen _is_random_match deshalb NACH diesem Aufruf setzen.
	_close_network_peer()
	_lobby_topic = lobby_topic
	_active_topic = game_topic
	_joined_topics.clear()
	_pending_joins.clear()
	_ready_topics.clear()
	_queued_broadcasts.clear()
	_reset_handshake_retries()
	_ws_connected = false
	_peer_connected = false
	_connected_peer_id = ""
	_heartbeat_timer = 0.0
	_random_ping_timer = RANDOM_PING_INTERVAL
	_set_conn_phase("Verbinde mit Server... (~1–3 Sek.)")

	var ws := WebSocketPeer.new()
	var ws_url := _build_realtime_ws_url()
	print("[PongRealtime] Verbinde mit WebSocket: ", ws_url)
	var err := ws.connect_to_url(ws_url)
	if err != OK:
		push_warning("[PongRealtime] WebSocket connect_to_url fehlgeschlagen: %s" % err)
		_clear_conn_phase()
		return false
	_ws = ws
	return true


func _close_network_peer() -> void:
	waiting_for_peer = false
	_match_started = false
	_ws_connected = false
	_peer_connected = false
	_connected_peer_id = ""
	_is_random_match = false
	_active_topic = ""
	_lobby_topic = ""
	_joined_topics.clear()
	_pending_joins.clear()
	_ready_topics.clear()
	_queued_broadcasts.clear()
	_reset_handshake_retries()
	_clear_net_status()
	_clear_conn_phase()
	_net_sync_timer = 0.0
	_client_paddle_send_timer = 0.0
	_heartbeat_timer = 0.0
	_random_ping_timer = 0.0
	_reserve_timer = 0.0
	_client_wait_timer = 0.0
	_claimed_host_id = ""
	_claim_time_ms = 0
	_last_peer_msg_ms = 0
	_ping_timer = 0.0
	_code_wait_timer = 0.0
	if _ws != null:
		_ws.close()
		_ws = null


func _send_phoenix_json(msg: Dictionary) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(JSON.stringify(msg))


func _join_topic(topic: String) -> void:
	if topic.is_empty():
		return
	var ref := _next_ref()
	_pending_joins[ref] = topic
	_joined_topics[topic] = true
	_ready_topics[topic] = false
	var payload := {
		"config": {
			"broadcast": {
				"ack": false,
				"self": false
			}
		}
	}
	var hm := _get_highscore_manager()
	if hm != null and "auth_token" in hm:
		var token := str(hm.get("auth_token")).strip_edges()
		if not token.is_empty():
			payload["access_token"] = token
	print("[PongRealtime] Trete Channel bei: ", topic)
	_send_phoenix_json({
		"topic": topic,
		"event": "phx_join",
		"payload": payload,
		"ref": ref
	})


func _leave_topic(topic: String) -> void:
	if topic.is_empty():
		return
	_joined_topics.erase(topic)
	_ready_topics.erase(topic)
	# Wartende Broadcasts für diesen Channel verwerfen (würden sonst ewig in der Queue hängen)
	var kept: Array = []
	for item in _queued_broadcasts:
		if item is Dictionary and str(item.get("topic", "")) == topic:
			continue
		kept.append(item)
	_queued_broadcasts = kept
	_send_phoenix_json({
		"topic": topic,
		"event": "phx_leave",
		"payload": {},
		"ref": _next_ref()
	})


func _build_broadcast_msg(topic: String, event_name: String, data: Dictionary) -> Dictionary:
	return {
		"topic": topic,
		"event": "broadcast",
		"payload": {
			"type": "broadcast",
			"event": event_name,
			"payload": data
		},
		"ref": _next_ref()
	}


func _send_broadcast(topic: String, event_name: String, data: Dictionary) -> void:
	if topic.is_empty():
		return
	var msg := _build_broadcast_msg(topic, event_name, data)
	if not _ws_connected or not _ready_topics.get(topic, false):
		_queued_broadcasts.append(msg)
		return
	_send_phoenix_json(msg)


# Schickt "peer_bye" sofort (zweimal) und leert den Sendepuffer, BEVOR die Verbindung geschlossen wird.
func _send_bye_and_flush() -> void:
	if _ws == null or not _ws_connected or _active_topic.is_empty():
		return
	if not _ready_topics.get(_active_topic, false):
		return
	for i in 2:
		_send_phoenix_json(_build_broadcast_msg(_active_topic, "peer_bye", {"from": _session_id}))
	_ws.poll()


func _send_start() -> void:
	_send_broadcast(_active_topic, "start", {"diff": _run_difficulty, "host_id": _session_id})


func _flush_queued_broadcasts() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var remaining: Array = []
	for item in _queued_broadcasts:
		if item is Dictionary:
			var t := str(item.get("topic", ""))
			if _ready_topics.get(t, false):
				_send_phoenix_json(item)
			else:
				remaining.append(item)
	_queued_broadcasts = remaining


func _poll_handshake_retries(delta: float) -> void:
	if not _ws_connected or _peer_connected or _match_started:
		return
	_handshake_retry_timer += delta
	if _handshake_retry_timer < HANDSHAKE_RETRY_INTERVAL:
		return
	_handshake_retry_timer = 0.0

	if game_mode == GameMode.ONLINE_HOST and _is_random_match and not _pending_random_accept_payload.is_empty():
		if not _active_topic.is_empty() and _ready_topics.get(_active_topic, false):
			_send_broadcast(_active_topic, "random_accept", _pending_random_accept_payload)
		if _random_accept_retries_left > 0 and not _lobby_topic.is_empty() and _ready_topics.get(_lobby_topic, false):
			_random_accept_retries_left -= 1
			_send_broadcast(_lobby_topic, "random_accept", _pending_random_accept_payload)

	# Client (Zufall UND Code): client_join wiederholen, bis der Host mit "start" antwortet
	if game_mode == GameMode.ONLINE_CLIENT and waiting_for_peer and not _active_topic.is_empty():
		if _ready_topics.get(_active_topic, false):
			_send_broadcast(_active_topic, "client_join", {"client_id": _session_id})


# Überwachung: hängende Reservierung, hängender Client, Lebenszeichen des Gegners
func _poll_liveness(delta: float) -> void:
	# Zufall-Host: Client reserviert, aber nie client_join erhalten
	if game_mode == GameMode.ONLINE_HOST and _is_random_match and not _peer_connected and not _connected_peer_id.is_empty():
		_reserve_timer += delta
		if _reserve_timer >= RESERVE_TIMEOUT:
			_release_reservation()
	else:
		_reserve_timer = 0.0

	# Zufall-Client: Match-Channel beigetreten, aber kein start vom Host
	if game_mode == GameMode.ONLINE_CLIENT and _is_random_match and not _peer_connected and not _active_topic.is_empty() and not _match_started:
		_client_wait_timer += delta
		if _client_wait_timer >= CLIENT_MATCH_TIMEOUT:
			_client_restart_search()
	else:
		_client_wait_timer = 0.0

	# Code-Client: niemand im Raum (Zeit zählt erst, wenn die Serververbindung steht)
	if game_mode == GameMode.ONLINE_CLIENT and not _is_random_match and not _peer_connected and not _active_topic.is_empty() and not mode_selection_active and _ws_connected:
		_code_wait_timer += delta
		if _code_wait_timer >= CODE_JOIN_TIMEOUT:
			_on_connection_lost("PONG_NO_HOST_FOUND", MenuStep.ENTER_CODE)
			return
	else:
		_code_wait_timer = 0.0

	# Verbundener Gegner: Lebenszeichen senden und prüfen (Match UND Game-Over-Bildschirm)
	if _peer_connected and not mode_selection_active and not _active_topic.is_empty():
		_ping_timer += delta
		if _ping_timer >= PING_INTERVAL:
			_ping_timer = 0.0
			_send_broadcast(_active_topic, "ping", {"from": _session_id})
		if _last_peer_msg_ms > 0 and Time.get_ticks_msec() - _last_peer_msg_ms > PEER_TIMEOUT_MS:
			_on_opponent_left()


func _release_reservation() -> void:
	_reserve_timer = 0.0
	_reset_handshake_retries()
	_connected_peer_id = ""
	if not _active_topic.is_empty():
		_leave_topic(_active_topic)
		_active_topic = ""
	if _lobby_topic.is_empty():
		_lobby_topic = RANDOM_LOBBY_TOPIC
		_join_topic(_lobby_topic)
	_random_ping_timer = RANDOM_PING_INTERVAL
	_set_conn_phase("Suche Gegner... (~1–3 Sek.)")


func _client_restart_search() -> void:
	_client_wait_timer = 0.0
	_reset_handshake_retries()
	if not _active_topic.is_empty():
		_leave_topic(_active_topic)
	_active_topic = ""
	_connected_peer_id = ""
	_claimed_host_id = ""
	_set_conn_phase("Suche Gegner... (~1–3 Sek.)")
	if _lobby_topic.is_empty():
		_lobby_topic = RANDOM_LOBBY_TOPIC
		_join_topic(_lobby_topic)


# Der Gegner hat das Spiel verlassen (peer_bye oder keine Lebenszeichen mehr)
func _on_opponent_left() -> void:
	if _opponent_left:
		return
	_left_random = _is_random_match
	_left_was_host = (game_mode == GameMode.ONLINE_HOST)
	_left_ranked = _is_ranked_match()
	_left_midround = not game_over
	_left_award = 0
	_left_won = false
	if _left_ranked:
		if not game_over:
			# Runde läuft noch: automatisch gewonnen, Punkte vom aktuellen Stand
			_last_round_points = _round_points_for_score(_my_goals(), _opponent_goals())
			_left_award = _last_round_points
			_total_run_points += _last_round_points
			_left_won = true
		else:
			_left_won = _did_i_win()
		_has_won_round = _left_won
	# _close_network_peer() löscht _is_random_match -> danach wieder setzen,
	# sonst zählt die Streak nicht mehr als gewertet und wird nie gespeichert.
	var was_random := _is_random_match
	_close_network_peer()
	_is_random_match = was_random
	_opponent_left = true
	vel = Vector2.ZERO
	_game_over_lock_timer = 0.6
	_win_anim_clock = 0.0
	_win_confetti_timer = 0.0
	_touch_p1_idx = -1
	_touch_p2_idx = -1
	_mouse_drag_active = false
	_mouse_drag_side = 0
	if _left_won:
		_spawn_win_celebration()
		_play_sfx("win")
	queue_redraw()


func _poll_realtime_network(delta: float) -> void:
	if _conn_found_active and _conn_found_timer > 0.0:
		_conn_found_timer = maxf(0.0, _conn_found_timer - delta)
		if _conn_found_timer <= 0.0:
			_clear_conn_phase()

	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		return
	elif state == WebSocketPeer.STATE_OPEN:
		if not _ws_connected:
			_ws_connected = true
			print("[PongRealtime] WebSocket verbunden (STATE_OPEN)")
			if not _peer_connected:
				if _is_random_match:
					_set_conn_phase("Suche Gegner... (~1–3 Sek.)")
				elif game_mode == GameMode.ONLINE_HOST:
					_set_conn_phase("Warte auf Freund...")
				else:
					_set_conn_phase("Trete Raum bei...")
			if not _lobby_topic.is_empty():
				_join_topic(_lobby_topic)
			if not _active_topic.is_empty() and _active_topic != _lobby_topic:
				_join_topic(_active_topic)

		_heartbeat_timer += delta
		if _heartbeat_timer >= HEARTBEAT_INTERVAL:
			_heartbeat_timer = 0.0
			_send_phoenix_json({
				"topic": "phoenix",
				"event": "heartbeat",
				"payload": {},
				"ref": _next_ref()
			})

		# Zufall-Host pingt nur, solange er frei ist (keinen Client reserviert hat)
		if _is_random_match and game_mode == GameMode.ONLINE_HOST and not _peer_connected and _connected_peer_id.is_empty() and not _lobby_topic.is_empty():
			if _ready_topics.get(_lobby_topic, false):
				_random_ping_timer += delta
				if _random_ping_timer >= RANDOM_PING_INTERVAL:
					_random_ping_timer = 0.0
					_send_broadcast(_lobby_topic, "random_ping", {
						"host_id": _session_id,
						"is_random": true
					})

		_poll_handshake_retries(delta)
		_poll_liveness(delta)

		while _ws != null and _ws.get_available_packet_count() > 0:
			var raw_pkt := _ws.get_packet()
			var txt := raw_pkt.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(txt)
			if parsed is Dictionary:
				_handle_realtime_message(parsed)
	else:
		# Geschlossen oder Fehler (auch Verbindungsaufbau fehlgeschlagen)
		if mode_selection_active:
			_close_network_peer()
			return
		var lost_key := "PONG_CONNECT_FAILED" if not _ws_connected else "PONG_CONNECTION_LOST"
		if game_mode == GameMode.ONLINE_CLIENT or game_mode == GameMode.ONLINE_HOST:
			_on_connection_lost(lost_key)
		else:
			_close_network_peer()


func _handle_realtime_message(msg: Dictionary) -> void:
	var topic := str(msg.get("topic", ""))
	var ev := str(msg.get("event", ""))
	var payload_var: Variant = msg.get("payload", {})
	var payload: Dictionary = payload_var if payload_var is Dictionary else {}

	if ev == "phx_reply":
		var ref := str(msg.get("ref", ""))
		var status := str(payload.get("status", ""))
		if _pending_joins.has(ref):
			var joined_topic := str(_pending_joins[ref])
			_pending_joins.erase(ref)
			if status == "ok":
				print("[PongRealtime] Channel bereit: ", joined_topic)
				_ready_topics[joined_topic] = true
				_flush_queued_broadcasts()
				# Nur der Client verlässt die Lobby nach dem Match-Beitritt.
				# Der Host bleibt drin (für random_accept-Wiederholungen) und verlässt sie bei client_join.
				if game_mode == GameMode.ONLINE_CLIENT and joined_topic == _active_topic and not _lobby_topic.is_empty() and joined_topic != _lobby_topic:
					_leave_topic(_lobby_topic)
					_lobby_topic = ""
				if game_mode == GameMode.ONLINE_CLIENT and joined_topic == _active_topic:
					print("[PongRealtime] Sende client_join auf: ", _active_topic)
					_handshake_retry_timer = 0.0
					_send_broadcast(_active_topic, "client_join", {"client_id": _session_id})
			else:
				push_warning("[PongRealtime] Channel-Fehler auf %s: %s" % [joined_topic, str(payload.get("response", {}))])
				if _is_random_match and joined_topic == _active_topic and not _active_topic.is_empty():
					if game_mode == GameMode.ONLINE_CLIENT:
						_client_restart_search()
					else:
						_release_reservation()
				else:
					_on_connection_lost("PONG_CONNECT_FAILED")
		return

	if ev != "broadcast":
		return

	var inner_ev := str(payload.get("event", ""))
	var data_var: Variant = payload.get("payload", {})
	var data: Dictionary = data_var if data_var is Dictionary else {}

	# Zufallsspiel-Vermittlung mit Handshake über Lobby-Channel
	if topic == RANDOM_LOBBY_TOPIC:
		if inner_ev == "random_ping":
			if game_mode == GameMode.ONLINE_CLIENT and _is_random_match and not _peer_connected and _active_topic.is_empty():
				var host_id := str(data.get("host_id", ""))
				var is_rand := bool(data.get("is_random", true))
				if is_rand and not host_id.is_empty() and host_id != _session_id:
					var now_ms := Time.get_ticks_msec()
					# Nur einen Host gleichzeitig verfolgen (sonst reservieren mehrere Hosts denselben Client)
					var may_claim := _claimed_host_id.is_empty() or _claimed_host_id == host_id or now_ms - _claim_time_ms > CLAIM_LOCK_MS
					if may_claim:
						if _claimed_host_id != host_id:
							_claim_time_ms = now_ms
						_claimed_host_id = host_id
						print("[PongRealtime] Sende random_claim an Host: ", host_id)
						_set_conn_phase("Gegner gefunden! Verbinde...")
						_send_broadcast(RANDOM_LOBBY_TOPIC, "random_claim", {
							"host_id": host_id,
							"client_id": _session_id
						})
			return

		if inner_ev == "random_claim":
			if game_mode == GameMode.ONLINE_HOST and _is_random_match and not _peer_connected:
				var target_host := str(data.get("host_id", ""))
				var client_id := str(data.get("client_id", ""))
				if target_host == _session_id and not client_id.is_empty() and client_id != _session_id:
					if _active_topic.is_empty():
						var m_topic := "realtime:pong-match-" + _session_id
						_connected_peer_id = client_id
						_active_topic = m_topic
						_reserve_timer = 0.0
						print("[PongRealtime] Reserviere Match für Client %s auf %s" % [client_id, m_topic])
						_set_conn_phase("Gegner gefunden! Starte Match...")
						_join_topic(_active_topic)
						var accept_payload := {
							"host_id": _session_id,
							"client_id": client_id,
							"match_topic": m_topic
						}
						_pending_random_accept_payload = accept_payload
						_random_accept_retries_left = RANDOM_ACCEPT_MAX_RETRIES
						_handshake_retry_timer = 0.0
						_send_broadcast(RANDOM_LOBBY_TOPIC, "random_accept", accept_payload)
					elif _connected_peer_id == client_id:
						_send_broadcast(RANDOM_LOBBY_TOPIC, "random_accept", _pending_random_accept_payload)
					else:
						_send_broadcast(RANDOM_LOBBY_TOPIC, "room_full", {"target_id": client_id})
			return

		if inner_ev == "random_accept":
			if game_mode == GameMode.ONLINE_CLIENT and _is_random_match and not _peer_connected and _active_topic.is_empty():
				var client_id := str(data.get("client_id", ""))
				var match_topic := str(data.get("match_topic", ""))
				var host_id := str(data.get("host_id", ""))
				if client_id == _session_id and match_topic.begins_with("realtime:pong-match-"):
					print("[PongRealtime] Zufalls-Host akzeptiert, trete bei: ", match_topic)
					_connected_peer_id = host_id
					_claimed_host_id = host_id
					_client_wait_timer = 0.0
					_set_conn_phase("Gegner gefunden! Starte Match...")
					_active_topic = match_topic
					_join_topic(_active_topic)
			return

		if inner_ev == "room_full":
			if game_mode == GameMode.ONLINE_CLIENT and _is_random_match and not _peer_connected and str(data.get("target_id", "")) == _session_id:
				_active_topic = ""
				_connected_peer_id = ""
				_claimed_host_id = ""
				_set_conn_phase("Suche Gegner... (~1–3 Sek.)")
			return

	if topic != _active_topic:
		return

	match inner_ev:
		"random_accept":
			if game_mode == GameMode.ONLINE_CLIENT and _is_random_match and not _peer_connected:
				var client_id := str(data.get("client_id", ""))
				if client_id == _session_id and _ready_topics.get(_active_topic, false):
					_send_broadcast(_active_topic, "client_join", {"client_id": _session_id})
		"client_join":
			if game_mode == GameMode.ONLINE_HOST:
				var incoming_id := str(data.get("client_id", ""))
				print("[PongRealtime] client_join erhalten von: ", incoming_id)
				if not _peer_connected and (_connected_peer_id.is_empty() or _connected_peer_id == incoming_id):
					_connected_peer_id = incoming_id
					_reset_handshake_retries()
					_reserve_timer = 0.0
					if not _lobby_topic.is_empty():
						_leave_topic(_lobby_topic)
						_lobby_topic = ""
					_on_realtime_peer_joined()
				elif _peer_connected and incoming_id == _connected_peer_id:
					# Client wartet noch -> unser start ging evtl. verloren, erneut senden
					_last_peer_msg_ms = Time.get_ticks_msec()
					_send_start()
				elif not incoming_id.is_empty() and incoming_id != _connected_peer_id:
					_send_broadcast(_active_topic, "room_full", {"target_id": incoming_id})
		"room_full":
			if game_mode == GameMode.ONLINE_CLIENT and str(data.get("target_id", "")) == _session_id:
				if _is_random_match:
					_client_restart_search()
				else:
					_on_connection_lost("PONG_ROOM_FULL", MenuStep.ENTER_CODE)
		"paddle":
			if game_mode == GameMode.ONLINE_HOST:
				_last_peer_msg_ms = Time.get_ticks_msec()
				var s: Vector2 = get_viewport_rect().size
				var norm_y := clampf(float(data.get("norm_y", 0.5)), 0.0, 1.0)
				right_y = norm_y * s.y
		"ping":
			var ping_from := str(data.get("from", ""))
			if _peer_connected and (_connected_peer_id.is_empty() or ping_from == _connected_peer_id):
				_last_peer_msg_ms = Time.get_ticks_msec()
		"start":
			# Doppelte start-Nachrichten während eines laufenden Matches ignorieren
			if game_mode == GameMode.ONLINE_CLIENT and (not _match_started or game_over):
				print("[PongRealtime] start erhalten vom Host")
				_reset_handshake_retries()
				var host_diff := clampi(int(data.get("diff", 1)), 0, 2)
				var start_host_id := str(data.get("host_id", ""))
				if not start_host_id.is_empty():
					_connected_peer_id = start_host_id
				_apply_remote_match_start(host_diff)
		"state":
			if game_mode == GameMode.ONLINE_CLIENT:
				_last_peer_msg_ms = Time.get_ticks_msec()
				_apply_remote_state(data)
		"gameover":
			if game_mode == GameMode.ONLINE_CLIENT and not game_over:
				score_p = int(data.get("p1", score_p))
				score_r = int(data.get("p2", score_r))
				_finish_match()
				queue_redraw()
		"peer_bye":
			var bye_from := str(data.get("from", ""))
			var from_stranger := (not _connected_peer_id.is_empty()) and bye_from != _connected_peer_id
			if not from_stranger:
				if game_mode == GameMode.ONLINE_HOST:
					if _peer_connected:
						_on_opponent_left()
					elif _is_random_match and not _connected_peer_id.is_empty():
						_release_reservation()
				elif game_mode == GameMode.ONLINE_CLIENT:
					if _peer_connected:
						_on_opponent_left()
					elif _is_random_match:
						_client_restart_search()


func _on_realtime_peer_joined() -> void:
	if game_mode != GameMode.ONLINE_HOST:
		return
	# Frischer Stand für den neuen Gegner (auch falls vorher ein Match abgebrochen wurde / Game-Over aktiv war)
	_reset_match_state(false)
	_peer_connected = true
	waiting_for_peer = false
	_match_started = true
	_last_peer_msg_ms = Time.get_ticks_msec()
	_ping_timer = 0.0
	_round_number = maxi(1, _round_number)
	_set_net_status("PONG_PEER_CONNECTED", [2])
	if _is_random_match:
		_set_conn_phase("Gegner gefunden!", true)
	else:
		_clear_conn_phase()
	reset_ball(1 if randf() >= 0.5 else -1)
	_send_start()
	_trigger_local_countdown()
	var s: Vector2 = get_viewport_rect().size
	_broadcast_host_state(s)
	queue_redraw()


# Verbindung zum Server verloren / Beitritt fehlgeschlagen -> zurück ins Menü mit Meldung
func _on_connection_lost(status_key: String = "PONG_CONNECTION_LOST", back_step: MenuStep = MenuStep.MAIN) -> void:
	_commit_run_highscore_on_exit()
	_close_network_peer()
	_room_code = ""
	_reset_match_state(true)
	mode_selection_active = true
	menu_step = back_step
	_difficulty_locked = false
	_set_net_status(status_key)
	_set_code_inputs_visible(back_step == MenuStep.ENTER_CODE)
	queue_redraw()


func _apply_remote_match_start(host_diff: int) -> void:
	var keep_total := (_round_number > 0 and _total_run_points > 0 and _is_ranked_match())
	_reset_match_state(not keep_total)
	_lock_difficulty_for_run(host_diff)
	_round_number += 1
	_peer_connected = true
	waiting_for_peer = false
	mode_selection_active = false
	_match_started = true
	_client_wait_timer = 0.0
	_code_wait_timer = 0.0
	_ping_timer = 0.0
	_last_peer_msg_ms = Time.get_ticks_msec()
	_set_net_status("PONG_CONNECTED")
	if _is_random_match:
		_set_conn_phase("Gegner gefunden!", true)
	else:
		_clear_conn_phase()
	_trigger_local_countdown()
	queue_redraw()


func _apply_remote_state(data: Dictionary) -> void:
	if game_over:
		return
	var s: Vector2 = get_viewport_rect().size
	var prev_ball := ball
	var bx := float(data.get("bx", 0.5))
	var by := float(data.get("by", 0.5))
	var vx := float(data.get("vx", 0.0))
	var vy := float(data.get("vy", 0.0))
	ball = Vector2(bx * s.x, by * s.y)
	vel = Vector2(vx * s.x, vy * s.y)
	player_y = float(data.get("p1y", 0.5)) * s.y
	if not _match_started:
		right_y = float(data.get("p2y", 0.5)) * s.y
	score_p = int(data.get("sp", score_p))
	score_r = int(data.get("sr", score_r))
	player_boost = float(data.get("b1", 0.0))
	right_boost = float(data.get("b2", 0.0))
	power_active = bool(data.get("pwr", false))
	power_pos = Vector2(float(data.get("px", 0.5)) * s.x, float(data.get("py", 0.5)) * s.y)
	if vel.length_squared() > 1.0 and prev_ball.distance_to(ball) > 2.0:
		trail.push_back(ball)
		if trail.size() > 8:
			trail.pop_front()
	if bool(data.get("over", false)) and not game_over:
		_finish_match()
		queue_redraw()


func _cancel_waiting_for_peer() -> void:
	var was_host := (game_mode == GameMode.ONLINE_HOST)
	# Streak sichern, solange der Zufalls-Status noch bekannt ist
	_commit_run_highscore_on_exit()
	_send_bye_and_flush()
	_close_network_peer()
	_room_code = ""
	_reset_match_state(true)
	_apply_difficulty_params(_read_overlay_or_local_difficulty())
	mode_selection_active = true
	menu_step = MenuStep.HOST_OPTIONS if was_host else MenuStep.JOIN_OPTIONS
	_clear_net_status()
	_set_code_inputs_visible(false)
	_sync_music()
	queue_redraw()


func _leave_to_main_menu() -> void:
	_commit_run_highscore_on_exit()
	_send_bye_and_flush()
	_close_network_peer()
	_set_code_inputs_visible(false)
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("quit_to_menu"):
		overlay.call("quit_to_menu")
	else:
		get_tree().change_scene_to_file(FALLBACK_MENU_SCENE)


# 4-stelliger Raumcode (1000-9999)
func _generate_room_code() -> String:
	return str(randi_range(1000, 9999))


func _lock_difficulty_for_run(diff: int) -> void:
	_run_difficulty = clampi(diff, 0, 2)
	_difficulty_locked = true
	_apply_difficulty_params(_run_difficulty)


func _start_host_game(use_code: bool, keep_run_total: bool = false) -> void:
	if not _is_aspect_16_9_allowed():
		return
	if not keep_run_total:
		_commit_run_highscore_on_exit()
	_close_network_peer()
	_reset_match_state(not keep_run_total)
	_lock_difficulty_for_run(_read_overlay_or_local_difficulty())

	_room_code = _generate_room_code() if use_code else ""
	var lobby := "" if use_code else RANDOM_LOBBY_TOPIC
	var game_topic := ("realtime:pong-code-" + _room_code) if use_code else ""
	print("[PongRealtime] Host-Start, Code-Modus: ", use_code, " Code: ", _room_code)

	if not _connect_realtime_socket(lobby, game_topic):
		# Streak sichern (falls sie aus einer vorigen Runde mitgenommen wurde), dann zurück ins Menü
		_room_code = ""
		_is_random_match = not use_code
		_commit_run_highscore_on_exit()
		_is_random_match = false
		_reset_match_state(true)
		mode_selection_active = true
		menu_step = MenuStep.HOST_OPTIONS
		waiting_for_peer = false
		_difficulty_locked = false
		_set_net_status("PONG_HOST_START_FAILED", [ERR_CANT_CONNECT])
		queue_redraw()
		return

	# WICHTIG: erst NACH _connect_realtime_socket setzen (das ruft _close_network_peer() auf)
	_is_random_match = not use_code
	game_mode = GameMode.ONLINE_HOST
	mode_selection_active = false
	waiting_for_peer = true
	_match_started = false
	_set_code_inputs_visible(false)
	if use_code:
		_set_net_status("PONG_HOST_WAITING_CODE", [_room_code])
	else:
		_set_net_status("PONG_HOST_WAITING_RANDOM")
	_sync_music()
	queue_redraw()


func _start_join_game(use_code: bool, custom_code: String = "", keep_run_total: bool = false) -> void:
	if not _is_aspect_16_9_allowed():
		return

	# Code prüfen, BEVOR irgendetwas zurückgesetzt wird
	var typed_code := ""
	if use_code:
		typed_code = _normalize_code(custom_code)
		if typed_code.length() != CODE_LENGTH:
			_close_network_peer()
			_room_code = ""
			mode_selection_active = true
			menu_step = MenuStep.ENTER_CODE
			_set_code_inputs_visible(true)
			_set_net_status("PONG_ENTER_CODE_FIRST")
			queue_redraw()
			return

	if not keep_run_total:
		_commit_run_highscore_on_exit()
	_close_network_peer()
	_reset_match_state(not keep_run_total)
	_lock_difficulty_for_run(_read_overlay_or_local_difficulty())

	var lobby := ""
	var game_topic := ""

	if use_code:
		_room_code = typed_code
		game_topic = "realtime:pong-code-" + _room_code
	else:
		_room_code = ""
		lobby = RANDOM_LOBBY_TOPIC
		game_topic = ""
	print("[PongRealtime] Join-Start, Code-Modus: ", use_code, " Code: ", _room_code)

	if not _connect_realtime_socket(lobby, game_topic):
		_room_code = ""
		_is_random_match = not use_code
		_commit_run_highscore_on_exit()
		_is_random_match = false
		_reset_match_state(true)
		mode_selection_active = true
		menu_step = MenuStep.JOIN_OPTIONS
		waiting_for_peer = false
		_difficulty_locked = false
		_set_net_status("PONG_CONNECT_FAILED", [ERR_CANT_CONNECT])
		queue_redraw()
		return

	# WICHTIG: erst NACH _connect_realtime_socket setzen (das ruft _close_network_peer() auf)
	_is_random_match = not use_code
	game_mode = GameMode.ONLINE_CLIENT
	mode_selection_active = false
	waiting_for_peer = true
	_match_started = false
	_set_code_inputs_visible(false)
	if use_code:
		_set_net_status("PONG_CONNECTING_CODE", [_room_code])
	else:
		_set_net_status("PONG_SEARCHING_RANDOM")
	_sync_music()
	queue_redraw()


func _trigger_local_countdown() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("start_countdown"):
		overlay.call("start_countdown")


func _my_goals() -> int:
	return score_r if game_mode == GameMode.ONLINE_CLIENT else score_p


func _opponent_goals() -> int:
	return score_p if game_mode == GameMode.ONLINE_CLIENT else score_r


func _did_i_win() -> bool:
	return _my_goals() >= WIN_SCORE and _my_goals() > _opponent_goals()


func _broadcast_host_state(s: Vector2) -> void:
	if game_mode != GameMode.ONLINE_HOST or not _ws_connected or _active_topic.is_empty():
		return
	var safe_s := Vector2(maxf(s.x, 1.0), maxf(s.y, 1.0))
	_send_broadcast(_active_topic, "state", {
		"bx": ball.x / safe_s.x,
		"by": ball.y / safe_s.y,
		"vx": vel.x / safe_s.x,
		"vy": vel.y / safe_s.y,
		"p1y": clampf(player_y / safe_s.y, 0.0, 1.0),
		"p2y": clampf(right_y / safe_s.y, 0.0, 1.0),
		"sp": score_p,
		"sr": score_r,
		"b1": player_boost,
		"b2": right_boost,
		"pwr": power_active,
		"px": power_pos.x / safe_s.x,
		"py": power_pos.y / safe_s.y,
		"over": game_over
	})


func _reset_match_state(reset_run_total: bool = true) -> void:
	var s: Vector2 = get_viewport_rect().size
	score_p = 0
	score_r = 0
	player_y = s.y * 0.5
	right_y = s.y * 0.5
	ball = s * 0.5
	vel = Vector2.ZERO
	game_over = false
	_revive_loading = false
	_opponent_left = false
	_left_award = 0
	_left_won = false
	_left_midround = false
	_game_over_lock_timer = 0.0
	_win_anim_clock = 0.0
	_win_confetti_timer = 0.0
	_match_started = false
	if reset_run_total:
		_commit_run_highscore_on_exit()
		_round_number = 0
		_total_run_points = 0
		_score_submitted = false
		_submitted_points = 0
		_difficulty_locked = false
	_last_round_points = 0
	_has_won_round = false
	_has_hm_error = false
	_record_best_val = 0
	_record_prev_best_val = 0
	_was_logged_in = false
	player_boost = 0.0
	right_boost = 0.0
	power_active = false
	power_timer = 6.0
	trail.clear()
	particles.clear()
	shake_strength = 0.0
	_touch_p1_idx = -1
	_touch_p2_idx = -1
	_last_touch_p1_y = 0.0
	_last_touch_p2_y = 0.0
	_mouse_drag_active = false
	_mouse_drag_side = 0
	_last_mouse_y = 0.0


func _prepare_mode_selection() -> void:
	_commit_run_highscore_on_exit()
	_close_network_peer()
	_room_code = ""
	_reset_match_state(true)
	_apply_difficulty_params(_read_overlay_or_local_difficulty())
	mode_selection_active = true
	menu_step = MenuStep.MAIN
	_clear_net_status()
	_set_code_inputs_visible(false)
	queue_redraw()


func _start_local_mode(selected_mode: GameMode, keep_run_total: bool = false) -> void:
	if not _is_aspect_16_9_allowed():
		return
	_close_network_peer()
	_room_code = "" # sonst zählt "Gegen Bot" nach einem Code-Match nie als gewertet
	_reset_match_state(not keep_run_total)
	if not _difficulty_locked:
		_lock_difficulty_for_run(_read_overlay_or_local_difficulty())
	else:
		_apply_difficulty_params(_run_difficulty)
	game_mode = selected_mode
	mode_selection_active = false
	waiting_for_peer = false
	_match_started = true
	_round_number += 1
	_clear_net_status()
	_set_code_inputs_visible(false)
	reset_ball(1 if randf() >= 0.5 else -1)
	_sync_music()
	queue_redraw()
	_trigger_local_countdown()


func _start_next_round() -> void:
	if not game_over:
		return
	if game_mode == GameMode.ONLINE_CLIENT:
		return
	_apply_difficulty_params(_run_difficulty)
	if game_mode == GameMode.ONLINE_HOST:
		_reset_match_state(false)
		_round_number += 1
		if not _peer_connected:
			waiting_for_peer = true
			queue_redraw()
			return
		_match_started = true
		waiting_for_peer = false
		_last_peer_msg_ms = Time.get_ticks_msec()
		reset_ball(1 if randf() >= 0.5 else -1)
		_send_start()
		_trigger_local_countdown()
		var s: Vector2 = get_viewport_rect().size
		_broadcast_host_state(s)
		queue_redraw()
		return
	_start_local_mode(game_mode, true)


func _roll_ai_offset() -> void:
	var diff_idx := _get_active_difficulty_index()
	var max_err := 46.0 if diff_idx == 0 else (18.0 if diff_idx == 1 else 4.0)
	_ai_target_offset = randf_range(-max_err, max_err)


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _get_highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	return get_tree().root.find_child("HighscoreManager", true, false)


func _read_overlay_or_local_difficulty() -> int:
	var overlay := _get_overlay()
	if overlay != null and "difficulty" in overlay:
		_local_difficulty = clampi(int(overlay.difficulty), 0, 2)
		return _local_difficulty
	return clampi(_local_difficulty, 0, 2)


func _get_active_difficulty_index() -> int:
	if _difficulty_locked:
		return clampi(_run_difficulty, 0, 2)
	return _read_overlay_or_local_difficulty()


func _difficulty_label(level: int) -> String:
	var idx := clampi(level, 0, DIFF_KEYS.size() - 1)
	return _tr(DIFF_KEYS[idx], "Normal")


func _round_points_for_score(p_goals: int, r_goals: int) -> int:
	if not _is_ranked_match():
		return 0
	return maxi(0, p_goals * POINTS_PER_GOAL - r_goals * PENALTY_PER_OPPONENT_GOAL)


func _commit_run_highscore_on_exit() -> void:
	if _score_submitted:
		return
	if not _is_ranked_match() or _total_run_points <= 0:
		return
	var diff_idx: int = _get_active_difficulty_index()
	var overlay := _get_overlay()
	if overlay != null and overlay.has_method("record_score"):
		overlay.call("record_score", _total_run_points, diff_idx, GAME_KEY)
	var hm := _get_highscore_manager()
	if hm != null and hm.has_method("submit_run_score"):
		hm.call("submit_run_score", _total_run_points, diff_idx, GAME_KEY)
	_score_submitted = true
	_submitted_points = _total_run_points


func _update_round_summary(won_round: bool) -> void:
	_has_won_round = won_round
	_has_hm_error = false
	if not _is_ranked_match():
		return
	var hm := _get_highscore_manager()
	if hm == null:
		_has_hm_error = true
		return

	var diff_idx: int = _get_active_difficulty_index()
	_record_best_val = int(hm.call("get_local_best", diff_idx, GAME_KEY)) if hm.has_method("get_local_best") else 0
	_record_prev_best_val = _record_best_val
	_was_logged_in = bool(hm.get("is_logged_in")) if "is_logged_in" in hm else false


func _get_round_score_line() -> String:
	if not game_over:
		return ""
	if not _is_ranked_match():
		return "Endstand %d:%d (Keine Punkte)" % [score_p, score_r]
	var prefix := _tr("PONG_ROUND_WIN", "Sieg") if _has_won_round else _tr("PONG_ROUND_END", "Runde beendet")
	return _tr_fmt("PONG_ROUND_SUMMARY", [prefix, score_p, score_r, _last_round_points, _total_run_points], "%s (%d:%d) | +%d | Gesamt: %d")


func _get_record_status_text() -> String:
	if not game_over or not _is_ranked_match():
		return ""
	if _has_hm_error:
		return _tr("PONG_HM_MISSING", "Highscore-Manager nicht verfügbar")
	var diff_idx: int = _get_active_difficulty_index()
	if _total_run_points > _record_best_val:
		return _tr_fmt("PONG_RECORD_STAND", [_total_run_points, _record_prev_best_val], "Neuer Rekord: %d (vorher: %d)")
	return _tr_fmt("PONG_SAVED_RECORD", [_difficulty_label(diff_idx), _record_best_val], "Rekord (%s): %d")


func _get_sync_hint_text() -> String:
	if not game_over or not _is_ranked_match():
		return ""
	var mode_txt := _tr("PONG_SYNC_ONLINE", "Online") if _was_logged_in else _tr("PONG_SYNC_LOCAL", "Lokal")
	return _tr_fmt("PONG_SAVE_ON_EXIT", [mode_txt], "Speicherung (%s) beim Verlassen")


func _spawn_win_celebration() -> void:
	var s: Vector2 = get_viewport_rect().size
	var palette := [COL_PLAYER, COL_ACCENT, COL_BOOST, COL_TEXT]
	for burst_idx in range(3):
		var bx := s.x * (0.25 + 0.25 * float(burst_idx))
		var by := s.y * (0.22 + 0.06 * float(burst_idx % 2))
		_spawn_burst(Vector2(bx, by), palette[burst_idx % palette.size()], 14)


func _finish_match() -> void:
	game_over = true
	_game_over_lock_timer = 0.35
	_win_anim_clock = 0.0
	_win_confetti_timer = 0.0
	_touch_p1_idx = -1
	_touch_p2_idx = -1
	_mouse_drag_active = false
	_mouse_drag_side = 0
	_last_round_points = _round_points_for_score(_my_goals(), _opponent_goals())
	_total_run_points += _last_round_points
	var won: bool = _did_i_win()
	if won:
		_spawn_win_celebration()
	_update_round_summary(won)
	_play_sfx("win" if won else "lose")
	if game_mode == GameMode.ONLINE_HOST and _peer_connected:
		_send_broadcast(_active_topic, "gameover", {"p1": score_p, "p2": score_r})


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
	add_child(_sfx_player)
	for n in ["hit", "wall", "power", "score", "win", "lose"]:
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
	var f0 := 440.0
	var f1 := 440.0
	var amp := 0.28
	var wave := "sine"
	match n:
		"hit":
			dur = 0.065; f0 = 520.0; f1 = 760.0; wave = "tri"; amp = 0.28
		"wall":
			dur = 0.045; f0 = 280.0; f1 = 220.0; wave = "sine"; amp = 0.20
		"power":
			dur = 0.20; f0 = 587.33; f1 = 1174.66; amp = 0.32
		"score":
			dur = 0.16; f0 = 659.25; f1 = 880.0; amp = 0.30
		"win":
			dur = 0.36; f0 = 523.25; f1 = 1046.5; amp = 0.34
		"lose":
			dur = 0.32; f0 = 311.13; f1 = 98.0; wave = "tri"; amp = 0.34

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
	var bpm := 120.0
	var beat_dur := 60.0 / bpm
	var beats := 16
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_notes := [110.0, 110.0, 146.83, 146.83, 164.81, 164.81, 130.81, 123.47]
	var arp_notes := [440.0, 554.37, 659.25, 880.0, 659.25, 554.37, 587.33, 493.88]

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
	if _music_vol_0_100() <= 0 or not _is_aspect_16_9_allowed():
		if _music_player.playing:
			_music_player.stop()
		return
	if _music_player.stream == null and _music_stream != null:
		_music_player.stream = _music_stream
	if not _music_player.playing:
		_music_player.play()


func _play_sfx(n: String) -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0 or not _is_aspect_16_9_allowed():
		return
	if not is_instance_valid(_sfx_player):
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st != null:
		_sfx_player.stream = st
		_sfx_player.play()


func _apply_difficulty_params(level: int) -> void:
	var clamped := clampi(level, 0, 2)
	var overlay := _get_overlay()
	var m: float = float(overlay.speed_multiplier()) if (overlay != null and overlay.has_method("speed_multiplier")) else (0.9 if clamped == 0 else (1.0 if clamped == 1 else 1.2))
	var new_speed: float = BASE_BALL_SPEED * (1.0 + (m - 1.0) * 0.55)
	if ball_speed > 0.0:
		vel *= new_speed / ball_speed
	ball_speed = new_speed
	var ai_mult := 0.78 if clamped == 0 else (1.22 if clamped == 1 else 1.78)
	ai_speed = AI_SPEED * ai_mult
	_roll_ai_offset()


func _on_difficulty_changed(level: int) -> void:
	var clamped := clampi(level, 0, 2)
	_local_difficulty = clamped
	if _difficulty_locked:
		return
	_run_difficulty = clamped
	_apply_difficulty_params(clamped)


func player_h() -> float:
	return PADDLE.y * (BOOST_FACTOR if player_boost > 0.0 else 1.0)


func right_h() -> float:
	return PADDLE.y * (BOOST_FACTOR if right_boost > 0.0 else 1.0)


func reset_ball(dir: int) -> void:
	var s: Vector2 = get_viewport_rect().size
	ball = s * 0.5
	vel = Vector2(float(dir) * ball_speed, randf_range(-0.45, 0.45) * ball_speed)
	last_hitter = 0
	trail.clear()
	_roll_ai_offset()


func _handle_menu_click(pos: Vector2) -> void:
	# Rechtecke immer für den AKTUELLEN Menüschritt neu berechnen (verhindert Fehl-Klicks nach Schrittwechsel)
	_layout_menu_buttons()
	match menu_step:
		MenuStep.MAIN:
			if _btn_1.has_point(pos):
				_start_local_mode(GameMode.VS_BOT)
			elif _btn_2.has_point(pos):
				_start_local_mode(GameMode.LOCAL_2P)
			elif _btn_3.has_point(pos):
				menu_step = MenuStep.HOST_OPTIONS
				_clear_net_status()
				_set_code_inputs_visible(false)
				queue_redraw()
			elif _btn_4.has_point(pos):
				menu_step = MenuStep.JOIN_OPTIONS
				_clear_net_status()
				_set_code_inputs_visible(false)
				queue_redraw()
			elif _btn_back.has_point(pos):
				_leave_to_main_menu()

		MenuStep.HOST_OPTIONS:
			if _btn_1.has_point(pos):
				_start_host_game(true)
			elif _btn_2.has_point(pos):
				_start_host_game(false)
			elif _btn_back.has_point(pos):
				menu_step = MenuStep.MAIN
				_clear_net_status()
				queue_redraw()

		MenuStep.JOIN_OPTIONS:
			if _btn_1.has_point(pos):
				menu_step = MenuStep.ENTER_CODE
				_clear_net_status()
				if _code_input != null:
					_code_input.text = ""
				_set_code_inputs_visible(true)
				queue_redraw()
			elif _btn_2.has_point(pos):
				_start_join_game(false, "")
			elif _btn_back.has_point(pos):
				menu_step = MenuStep.MAIN
				_clear_net_status()
				queue_redraw()

		MenuStep.ENTER_CODE:
			if _btn_1.has_point(pos):
				var code_val := _code_input.text if _code_input != null else ""
				_start_join_game(true, code_val)
			elif _btn_back.has_point(pos):
				menu_step = MenuStep.JOIN_OPTIONS
				_clear_net_status()
				_set_code_inputs_visible(false)
				queue_redraw()


func _handle_game_over_click(pos: Vector2) -> void:
	if _game_over_lock_timer > 0.0 or _revive_loading:
		return
	if _can_offer_revive() and _btn_revive.size.y > 0.0 and _btn_revive.has_point(pos):
		_start_revive_ad()
		return
	if _btn_next_round.has_point(pos):
		_start_next_round()
		return
	if _btn_main_menu.has_point(pos):
		_leave_to_main_menu()
		return


func _handle_left_click(pos: Vector2) -> void:
	if _game_over_lock_timer > 0.0:
		return
	if _btn_next_round.has_point(pos):
		if _left_random:
			# Neu suchen, Streak bleibt erhalten
			if _left_was_host:
				_start_host_game(false, true)
			else:
				_start_join_game(false, "", true)
		else:
			_prepare_mode_selection()
			_sync_music()
		return
	if _btn_main_menu.has_point(pos):
		_leave_to_main_menu()
		return


func _input(event: InputEvent) -> void:
	if not _is_aspect_16_9_allowed():
		return

	var s: Vector2 = get_viewport_rect().size

	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.position.x > s.x - 140.0 and event.position.y < 140.0:
			return

	# Gegner hat das Spiel verlassen
	if _opponent_left:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_leave_to_main_menu()
			return
		var left_click := Vector2(-1.0, -1.0)
		if event is InputEventScreenTouch and event.pressed:
			left_click = event.position
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			left_click = event.position
		if left_click.x >= 0.0 and not _is_click_duplicate():
			_handle_left_click(left_click)
		return

	if waiting_for_peer:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_cancel_waiting_for_peer()
			return
		if event is InputEventScreenTouch and event.pressed:
			if _btn_wait_back.has_point(event.position) and not _is_click_duplicate():
				_cancel_waiting_for_peer()
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _btn_wait_back.has_point(event.position) and not _is_click_duplicate():
				_cancel_waiting_for_peer()
			return
		return

	if mode_selection_active:
		if event is InputEventScreenTouch and event.pressed:
			if not _is_click_duplicate():
				_handle_menu_click(event.position)
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _is_click_duplicate():
				_handle_menu_click(event.position)
			return
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			if menu_step == MenuStep.ENTER_CODE:
				menu_step = MenuStep.JOIN_OPTIONS
				_set_code_inputs_visible(false)
				queue_redraw()
			elif menu_step != MenuStep.MAIN:
				menu_step = MenuStep.MAIN
				_set_code_inputs_visible(false)
				queue_redraw()
			else:
				_leave_to_main_menu()
			return

	if game_over:
		if _game_over_lock_timer > 0.0:
			return
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_leave_to_main_menu()
			return
		if event is InputEventScreenTouch and event.pressed:
			if not _is_click_duplicate():
				_handle_game_over_click(event.position)
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _is_click_duplicate():
				_handle_game_over_click(event.position)
			return
		return

	if not _match_started:
		return

	if game_mode == GameMode.ONLINE_CLIENT:
		if event is InputEventScreenTouch:
			if event.pressed:
				_touch_p2_idx = event.index
				_last_touch_p2_y = event.position.y
			elif event.index == _touch_p2_idx:
				_touch_p2_idx = -1
		elif event is InputEventScreenDrag and event.index == _touch_p2_idx:
			var dy: float = event.position.y - _last_touch_p2_y
			_last_touch_p2_y = event.position.y
			right_y += dy
			_send_client_paddle(s, true)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_drag_active = true
				_last_mouse_y = event.position.y
			else:
				_mouse_drag_active = false
		elif event is InputEventMouseMotion and _mouse_drag_active:
			var dy: float = event.position.y - _last_mouse_y
			_last_mouse_y = event.position.y
			right_y += dy
			_send_client_paddle(s, true)
	elif game_mode == GameMode.LOCAL_2P:
		if event is InputEventScreenTouch:
			if event.pressed:
				if event.position.x < s.x * 0.5 and _touch_p1_idx == -1:
					_touch_p1_idx = event.index
					_last_touch_p1_y = event.position.y
				elif event.position.x >= s.x * 0.5 and _touch_p2_idx == -1:
					_touch_p2_idx = event.index
					_last_touch_p2_y = event.position.y
			else:
				if event.index == _touch_p1_idx:
					_touch_p1_idx = -1
				elif event.index == _touch_p2_idx:
					_touch_p2_idx = -1
		elif event is InputEventScreenDrag:
			if event.index == _touch_p1_idx:
				var dy1: float = event.position.y - _last_touch_p1_y
				_last_touch_p1_y = event.position.y
				player_y += dy1
			elif event.index == _touch_p2_idx:
				var dy2: float = event.position.y - _last_touch_p2_y
				_last_touch_p2_y = event.position.y
				right_y += dy2
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_drag_active = true
				_mouse_drag_side = 1 if event.position.x < s.x * 0.5 else 2
				_last_mouse_y = event.position.y
			else:
				_mouse_drag_active = false
				_mouse_drag_side = 0
		elif event is InputEventMouseMotion and _mouse_drag_active:
			var dy: float = event.position.y - _last_mouse_y
			_last_mouse_y = event.position.y
			if _mouse_drag_side == 1:
				player_y += dy
			elif _mouse_drag_side == 2:
				right_y += dy
	else:
		if event is InputEventScreenTouch:
			if event.pressed:
				_touch_p1_idx = event.index
				_last_touch_p1_y = event.position.y
			elif event.index == _touch_p1_idx:
				_touch_p1_idx = -1
		elif event is InputEventScreenDrag and event.index == _touch_p1_idx:
			var dy: float = event.position.y - _last_touch_p1_y
			_last_touch_p1_y = event.position.y
			player_y += dy
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_drag_active = true
				_last_mouse_y = event.position.y
			else:
				_mouse_drag_active = false
		elif event is InputEventMouseMotion and _mouse_drag_active:
			var dy: float = event.position.y - _last_mouse_y
			_last_mouse_y = event.position.y
			player_y += dy


func _send_client_paddle(s: Vector2, force: bool = false) -> void:
	if game_mode != GameMode.ONLINE_CLIENT or not _ws_connected or _active_topic.is_empty():
		return
	if not force and _client_paddle_send_timer < 0.033:
		return
	_client_paddle_send_timer = 0.0
	var safe_h := maxf(s.y, 1.0)
	_send_broadcast(_active_topic, "paddle", {
		"norm_y": clampf(right_y / safe_h, 0.0, 1.0)
	})


func restart() -> void:
	_prepare_mode_selection()
	_sync_music()


func update_powerup(delta: float, s: Vector2) -> void:
	player_boost = maxf(player_boost - delta, 0.0)
	right_boost = maxf(right_boost - delta, 0.0)
	if not power_active:
		power_timer -= delta
		if power_timer <= 0.0:
			power_active = true
			var min_y := minf(100.0, maxf(s.y * 0.2, 24.0))
			var max_y := maxf(s.y - 100.0, min_y + 20.0)
			power_pos = Vector2(
				randf_range(s.x * 0.35, s.x * 0.65),
				clampf(randf_range(min_y, max_y), 24.0, maxf(s.y - 24.0, 24.0))
			)
	elif last_hitter != 0 and ball.distance_to(power_pos) < POWER_RADIUS + BALL * 0.5:
		if last_hitter == 1:
			player_boost = BOOST_TIME
		else:
			right_boost = BOOST_TIME
		_spawn_burst(power_pos, COL_POWER, 18)
		shake_strength = maxf(shake_strength, 4.0)
		_play_sfx("power")
		power_active = false
		power_timer = randf_range(8.0, 14.0)


func _process(delta: float) -> void:
	anim_clock += delta
	_poll_realtime_network(delta)

	if _game_over_lock_timer > 0.0:
		_game_over_lock_timer = maxf(0.0, _game_over_lock_timer - delta)
	if not _is_aspect_16_9_allowed():
		queue_redraw()
		return

	_update_particles(delta)
	shake_strength = maxf(shake_strength - delta * 28.0, 0.0)

	var s: Vector2 = get_viewport_rect().size
	if (game_over and _did_i_win() and not _opponent_left) or (_opponent_left and _left_won):
		_win_anim_clock += delta
		_win_confetti_timer += delta
		if _win_confetti_timer >= 0.45:
			_win_confetti_timer = 0.0
			var cx := randf_range(s.x * 0.2, s.x * 0.8)
			var cy := randf_range(s.y * 0.14, s.y * 0.34)
			var colors := [COL_PLAYER, COL_ACCENT, COL_BOOST]
			_spawn_burst(Vector2(cx, cy), colors[randi() % colors.size()], 7)
	var key_speed := 520.0
	var active_play := (not mode_selection_active) and (not waiting_for_peer) and _match_started and (not game_over) and (not _opponent_left)

	if active_play:
		if game_mode == GameMode.ONLINE_CLIENT:
			_client_paddle_send_timer += delta
			var moved_by_key := false
			if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
				right_y -= key_speed * delta
				moved_by_key = true
			if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
				right_y += key_speed * delta
				moved_by_key = true
			if moved_by_key or _client_paddle_send_timer >= 0.033:
				_send_client_paddle(s, moved_by_key)
		elif game_mode == GameMode.LOCAL_2P:
			if Input.is_key_pressed(KEY_W):
				player_y -= key_speed * delta
			if Input.is_key_pressed(KEY_S):
				player_y += key_speed * delta
			if Input.is_key_pressed(KEY_UP):
				right_y -= key_speed * delta
			if Input.is_key_pressed(KEY_DOWN):
				right_y += key_speed * delta
		else:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				player_y -= key_speed * delta
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				player_y += key_speed * delta

	var p_half: float = player_h() * 0.5
	player_y = clampf(player_y, p_half, maxf(s.y - p_half, p_half))
	var r_half: float = right_h() * 0.5
	right_y = clampf(right_y, r_half, maxf(s.y - r_half, r_half))

	if active_play and game_mode != GameMode.ONLINE_CLIENT:
		update_powerup(delta, s)

		if game_mode == GameMode.VS_BOT:
			var diff_idx := _get_active_difficulty_index()
			var follow_x := 0.22 if diff_idx == 0 else (0.36 if diff_idx == 1 else 0.48)
			var target_y: float = s.y * 0.5
			if vel.x > 0.0 and ball.x > s.x * follow_x:
				target_y = ball.y + _ai_target_offset
			elif diff_idx >= 1:
				var center_pull := 0.20 if diff_idx == 1 else 0.45
				target_y = lerpf(right_y, ball.y + _ai_target_offset * 0.4, center_pull)
			var diff: float = target_y - right_y
			right_y += clampf(diff, -ai_speed * delta, ai_speed * delta)
			right_y = clampf(right_y, r_half, maxf(s.y - r_half, r_half))

		ball += vel * delta
		trail.push_back(ball)
		if trail.size() > 8:
			trail.pop_front()

		if ball.y < BALL * 0.5:
			ball.y = BALL * 0.5
			vel.y = absf(vel.y)
			_spawn_burst(Vector2(ball.x, 4.0), COL_BORDER, 6)
			_play_sfx("wall")
		elif ball.y > s.y - BALL * 0.5:
			ball.y = s.y - BALL * 0.5
			vel.y = -absf(vel.y)
			_spawn_burst(Vector2(ball.x, s.y - 4.0), COL_BORDER, 6)
			_play_sfx("wall")

		var player_rect := Rect2(Vector2(30.0, player_y - p_half), Vector2(PADDLE.x, player_h())).grow(BALL * 0.5)
		var right_rect := Rect2(Vector2(s.x - 30.0 - PADDLE.x, right_y - r_half), Vector2(PADDLE.x, right_h())).grow(BALL * 0.5)

		if vel.x < 0.0 and player_rect.has_point(ball):
			vel.x = minf(absf(vel.x) * 1.05, ball_speed * 2.5)
			vel.y = clampf((ball.y - player_y) / maxf(p_half, 1.0), -1.0, 1.0) * ball_speed
			last_hitter = 1
			_roll_ai_offset()
			_spawn_burst(Vector2(30.0 + PADDLE.x, ball.y), COL_BOOST if player_boost > 0.0 else COL_PLAYER, 10)
			shake_strength = maxf(shake_strength, 2.5)
			_play_sfx("hit")
		elif vel.x > 0.0 and right_rect.has_point(ball):
			var diff_idx := _get_active_difficulty_index()
			var speed_boost := 1.06 if diff_idx == 0 else (1.09 if diff_idx == 1 else 1.13)
			var angle_mult := 1.05 if diff_idx == 0 else (1.15 if diff_idx == 1 else 1.28)
			vel.x = -minf(absf(vel.x) * speed_boost, ball_speed * (2.4 if diff_idx == 0 else 3.0))
			vel.y = clampf((ball.y - right_y) / maxf(r_half, 1.0) * ball_speed * angle_mult, -ball_speed * 1.45, ball_speed * 1.45)
			last_hitter = 2
			_roll_ai_offset()
			_spawn_burst(Vector2(s.x - 30.0 - PADDLE.x, ball.y), COL_BOOST if right_boost > 0.0 else COL_AI, 10)
			shake_strength = maxf(shake_strength, 2.5)
			_play_sfx("hit")

		if ball.x < 0.0:
			score_r += 1
			_spawn_burst(Vector2(12.0, ball.y), COL_AI, 20)
			shake_strength = 8.0
			if score_p >= WIN_SCORE or score_r >= WIN_SCORE:
				_finish_match()
			else:
				_play_sfx("score")
			reset_ball(1)
		elif ball.x > s.x:
			score_p += 1
			_spawn_burst(Vector2(s.x - 12.0, ball.y), COL_PLAYER, 20)
			shake_strength = 8.0
			if score_p >= WIN_SCORE or score_r >= WIN_SCORE:
				_finish_match()
			else:
				_play_sfx("score")
			reset_ball(-1)

		if game_mode == GameMode.ONLINE_HOST:
			_net_sync_timer += delta
			if _net_sync_timer >= 0.033:
				_net_sync_timer = 0.0
				_broadcast_host_state(s)

	queue_redraw()


# ---------- Partikel ----------

func _spawn_burst(world_pos: Vector2, color: Color, amount: int) -> void:
	for i in amount:
		var angle: float = randf() * TAU
		var speed: float = randf_range(70.0, 260.0)
		var p := Particle.new()
		p.pos = world_pos
		p.vel = Vector2(cos(angle), sin(angle)) * speed
		p.life = randf_range(0.22, 0.48)
		p.max_life = 0.48
		p.size = randf_range(4.0, 8.5)
		p.color = color
		particles.append(p)


func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Particle = particles[i]
		p.pos += p.vel * delta
		p.vel *= 0.89
		p.life -= delta
		if p.life <= 0.0:
			particles.remove_at(i)


# ---------- Zeichnen ----------

func _draw_menu_button(rect: Rect2, label: String, border_col: Color, font_size: int = 23, active: bool = false) -> void:
	draw_rect(Rect2(rect.position + Vector2(0.0, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.42), true)
	var fill_col := Color(border_col.r * 0.24, border_col.g * 0.24, border_col.b * 0.28, 0.98) if active else Color(0.09, 0.14, 0.25, 0.96)
	draw_rect(rect, fill_col, true)
	draw_rect(Rect2(rect.position + Vector2(2.0, 2.0), Vector2(rect.size.x - 4.0, rect.size.y * 0.44)), Color(border_col.r, border_col.g, border_col.b, 0.22 if active else 0.11), true)
	draw_rect(rect, border_col, false, 3.0 if active else 2.5)
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.64), label, HORIZONTAL_ALIGNMENT_CENTER, int(rect.size.x), font_size, COL_ACCENT if active else COL_TEXT)


func _draw_styled_paddle(rect: Rect2, col: Color, boost_ratio: float) -> void:
	var glow_rect := rect.grow(5.0)
	draw_rect(glow_rect, Color(col.r, col.g, col.b, 0.18), true)
	draw_rect(rect, col, true)
	var inner_pad := Vector2(4.0, 6.0)
	if rect.size.x > inner_pad.x * 2.0 and rect.size.y > inner_pad.y * 2.0:
		draw_rect(Rect2(rect.position + inner_pad, rect.size - inner_pad * 2.0), Color(1.0, 1.0, 1.0, 0.22), true)
	draw_rect(rect, Color(1.0, 1.0, 1.0, 0.45), false, 1.5)
	if boost_ratio > 0.0:
		draw_rect(Rect2(rect.position - Vector2(7.0, 0.0), Vector2(3.5, rect.size.y * boost_ratio)), COL_POWER, true)


func _draw_streak_box(center_x: float, court_rect: Rect2, offset: Vector2) -> void:
	var box_w := 170.0
	var box_x := clampf(center_x - 347.0, court_rect.position.x + 8.0, maxf(court_rect.position.x + 8.0, center_x - 175.0))
	var box := Rect2(Vector2(box_x, 24.0) + offset, Vector2(box_w, 68.0))
	draw_rect(box, Color(0.04, 0.06, 0.11, 0.72), true)
	draw_rect(box, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.45), false, 1.5)
	draw_string(font, box.position + Vector2(0.0, 23.0), _tr("PONG_STREAK", "STREAK"), HORIZONTAL_ALIGNMENT_CENTER, int(box.size.x), 16, COL_TEXT)
	draw_string(font, box.position + Vector2(0.0, 57.0), str(_total_run_points), HORIZONTAL_ALIGNMENT_CENTER, int(box.size.x), 32, COL_ACCENT)


func _draw_connection_progress(s: Vector2, center_x: float) -> void:
	if _conn_phase_text.is_empty():
		return
	var bar_w: float = clampf(s.x * 0.48, 230.0, 400.0)
	var bar_h: float = 11.0
	var bar_x: float = center_x - bar_w * 0.5
	var bar_y: float = (s.y * 0.48) if waiting_for_peer else (s.y - 54.0)

	var label_col := COL_PLAYER if _conn_found_active else COL_TEXT
	draw_string(font, Vector2(bar_x, bar_y - 10.0), _conn_phase_text, HORIZONTAL_ALIGNMENT_CENTER, int(bar_w), 18, label_col)

	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.05, 0.08, 0.14, 0.92), true)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(COL_PLAYER.r if _conn_found_active else COL_BORDER.r, COL_PLAYER.g if _conn_found_active else COL_BORDER.g, COL_PLAYER.b if _conn_found_active else COL_BORDER.b, 0.72), false, 1.4)

	if _conn_found_active:
		draw_rect(Rect2(bar_x + 2.0, bar_y + 2.0, bar_w - 4.0, bar_h - 4.0), COL_PLAYER, true)
	else:
		var seg_w: float = bar_w * 0.34
		var travel: float = maxf(bar_w - seg_w - 4.0, 1.0)
		var t_norm: float = 0.5 - 0.5 * cos(anim_clock * 3.4)
		var seg_x: float = bar_x + 2.0 + travel * t_norm
		draw_rect(Rect2(seg_x, bar_y + 2.0, seg_w, bar_h - 4.0), COL_ACCENT, true)


func _draw() -> void:
	var s: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), COL_BG)

	var shake_offset := Vector2(
		randf_range(-shake_strength, shake_strength),
		randf_range(-shake_strength, shake_strength)
	) if _is_aspect_16_9_allowed() else Vector2.ZERO
	var court_rect := Rect2(Vector2(14.0, 14.0) + shake_offset, s - Vector2(28.0, 28.0))
	draw_rect(court_rect, COL_COURT_TINT)

	# Subtiles Arcade-Raster im Spielfeld
	var step_x := 64.0
	var step_y := 64.0
	var gx: float = court_rect.position.x + step_x
	while gx < court_rect.end.x - 4.0:
		draw_line(Vector2(gx, court_rect.position.y + 4.0), Vector2(gx, court_rect.end.y - 4.0), COL_GRID, 1.0)
		gx += step_x
	var gy: float = court_rect.position.y + step_y
	while gy < court_rect.end.y - 4.0:
		draw_line(Vector2(court_rect.position.x + 4.0, gy), Vector2(court_rect.end.x - 4.0, gy), COL_GRID, 1.0)
		gy += step_y

	draw_rect(court_rect, COL_BORDER, false, 2.5)
	draw_rect(court_rect.grow(-4.0), Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.16), false, 1.0)

	# Mittellinie & Mittelkreis
	var y: float = court_rect.position.y + 12.0
	var center_x: float = court_rect.position.x + court_rect.size.x * 0.5
	var center_y: float = court_rect.position.y + court_rect.size.y * 0.5
	draw_circle(Vector2(center_x, center_y) + shake_offset, 54.0, Color(COL_CENTER_LINE.r, COL_CENTER_LINE.g, COL_CENTER_LINE.b, 0.08))
	draw_arc(Vector2(center_x, center_y) + shake_offset, 54.0, 0.0, TAU, 36, COL_CENTER_LINE, 1.8)
	while y < court_rect.end.y - 12.0:
		draw_rect(Rect2(center_x - 2.0, y, 4.0, 18.0), COL_CENTER_LINE)
		y += 34.0

	# Punktestand oben zentral mit Badge-Hintergrund
	var score_plate := Rect2(Vector2(center_x - 165.0, 24.0) + shake_offset, Vector2(330.0, 68.0))
	draw_rect(score_plate, Color(0.04, 0.06, 0.11, 0.72), true)
	draw_rect(score_plate, Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.35), false, 1.5)
	draw_string(font, Vector2(center_x - 150.0, 76.0) + shake_offset, str(score_p), HORIZONTAL_ALIGNMENT_CENTER, 110, 52, COL_PLAYER)
	draw_string(font, Vector2(center_x - 20.0, 72.0) + shake_offset, ":", HORIZONTAL_ALIGNMENT_CENTER, 40, 44, COL_CENTER_LINE)
	draw_string(font, Vector2(center_x + 40.0, 76.0) + shake_offset, str(score_r), HORIZONTAL_ALIGNMENT_CENTER, 110, 52, COL_AI)
	if not mode_selection_active and _is_ranked_match():
		_draw_streak_box(center_x, court_rect, shake_offset)

	# Power-Up mit Puls-Glow & Ring
	if power_active:
		var pulse: float = 0.5 + 0.5 * sin(anim_clock * 8.0)
		var p_center: Vector2 = power_pos + shake_offset
		draw_circle(p_center, POWER_RADIUS * (1.32 + pulse * 0.24), Color(COL_POWER.r, COL_POWER.g, COL_POWER.b, 0.12))
		draw_circle(p_center, POWER_RADIUS * (1.14 + pulse * 0.16), COL_POWER_GLOW)
		draw_circle(p_center, POWER_RADIUS * (0.90 + pulse * 0.06), COL_POWER)
		draw_arc(p_center, POWER_RADIUS * (0.98 + pulse * 0.08), 0.0, TAU, 28, Color(1.0, 0.96, 0.75, 0.75), 2.0)
		draw_string(font, p_center + Vector2(-POWER_RADIUS, 14.0), "+", HORIZONTAL_ALIGNMENT_CENTER, int(POWER_RADIUS * 2.0), 40, COL_BG)

	# Linker & rechter Schläger
	var p_h: float = player_h()
	var p_col: Color = COL_BOOST if player_boost > 0.0 else COL_PLAYER
	var p_rect := Rect2(Vector2(30.0, player_y - p_h * 0.5) + shake_offset, Vector2(PADDLE.x, p_h))
	_draw_styled_paddle(p_rect, p_col, clampf(player_boost / BOOST_TIME, 0.0, 1.0) if player_boost > 0.0 else 0.0)

	var r_h: float = right_h()
	var r_col: Color = COL_BOOST if right_boost > 0.0 else COL_AI
	var r_rect := Rect2(Vector2(s.x - 30.0 - PADDLE.x, right_y - r_h * 0.5) + shake_offset, Vector2(PADDLE.x, r_h))
	_draw_styled_paddle(r_rect, r_col, clampf(right_boost / BOOST_TIME, 0.0, 1.0) if right_boost > 0.0 else 0.0)

	# Ball-Spur & Ball mit Halo
	for i in trail.size():
		var frac := float(i + 1) / float(trail.size())
		var a: float = frac * 0.34
		var t_pos: Vector2 = trail[i] + shake_offset
		draw_circle(t_pos, BALL * (0.28 + 0.22 * frac), Color(COL_BOOST.r, COL_BOOST.g, COL_BOOST.b, a))

	var ball_center: Vector2 = ball + shake_offset
	draw_circle(ball_center, BALL * 0.85, Color(COL_BOOST.r, COL_BOOST.g, COL_BOOST.b, 0.16))
	draw_circle(ball_center, BALL * 0.5, COL_BALL)
	draw_circle(ball_center - Vector2(BALL * 0.15, BALL * 0.15), BALL * 0.16, Color(1.0, 1.0, 1.0, 0.8))

	# Partikel
	for p in particles:
		var alpha: float = clampf(p.life / p.max_life, 0.0, 1.0)
		var p_pos: Vector2 = p.pos + shake_offset
		var p_size: float = p.size * alpha
		var part_col: Color = p.color
		part_col.a *= alpha
		draw_rect(Rect2(p_pos - Vector2(p_size, p_size) * 0.5, Vector2(p_size, p_size)), part_col)

	var net_status := _get_net_status_text()
	_btn_wait_back = Rect2()
	_btn_revive = Rect2()

	# Modus-Auswahl vor dem Spiel
	if mode_selection_active:
		draw_rect(court_rect, Color(0.02, 0.03, 0.06, 0.84))
		_layout_menu_buttons()

		match menu_step:
			MenuStep.MAIN:
				draw_string(font, Vector2(court_rect.position.x, s.y * 0.20), _tr("PONG_TITLE", "PONG"), HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 42, COL_ACCENT)
				_draw_menu_button(_btn_1, _tr("PONG_VS_BOT", "Gegen Bot"), COL_PLAYER)
				_draw_menu_button(_btn_2, _tr("PONG_LOCAL_2P", "Lokal 2P"), COL_BORDER)
				_draw_menu_button(_btn_3, _tr("PONG_CREATE_HOST", "Host erstellen"), COL_ACCENT)
				_draw_menu_button(_btn_4, _tr("PONG_JOIN_HOST", "Host beitreten"), COL_BOOST)
				_draw_menu_button(_btn_back, _tr("PONG_BACK", "Zurück"), COL_CENTER_LINE)

			MenuStep.HOST_OPTIONS:
				draw_string(font, Vector2(court_rect.position.x, s.y * 0.22), _tr("PONG_CREATE_HOST_UPPER", "HOST ERSTELLEN"), HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 36, COL_BORDER)
				_draw_menu_button(_btn_1, _tr("PONG_CREATE_CODE", "Mit Code erstellen"), COL_ACCENT)
				_draw_menu_button(_btn_2, _tr("PONG_RANDOM_GAME", "Zufallsspiel"), COL_PLAYER)
				_draw_menu_button(_btn_back, _tr("PONG_BACK", "Zurück"), COL_CENTER_LINE)

			MenuStep.JOIN_OPTIONS:
				draw_string(font, Vector2(court_rect.position.x, s.y * 0.22), _tr("PONG_JOIN_HOST_UPPER", "HOST BEITRETEN"), HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 36, COL_ACCENT)
				_draw_menu_button(_btn_1, _tr("PONG_ENTER_CODE", "Mit Code beitreten"), COL_ACCENT)
				_draw_menu_button(_btn_2, _tr("PONG_RANDOM_GAME", "Zufallsspiel"), COL_PLAYER)
				_draw_menu_button(_btn_back, _tr("PONG_BACK", "Zurück"), COL_CENTER_LINE)

			MenuStep.ENTER_CODE:
				draw_string(font, Vector2(court_rect.position.x, s.y * 0.22), _tr("PONG_ENTER_CODE_UPPER", "CODE EINGEBEN"), HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 36, COL_ACCENT)
				draw_string(font, Vector2(court_rect.position.x, s.y * 0.31), "4-stelliger Code vom Host", HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 18, COL_TEXT)
				_layout_code_inputs()
				_draw_menu_button(_btn_1, _tr("PONG_JOIN_BTN", "Beitreten"), COL_PLAYER)
				_draw_menu_button(_btn_back, _tr("PONG_BACK", "Zurück"), COL_CENTER_LINE)

		if not net_status.is_empty():
			draw_string(font, Vector2(court_rect.position.x, s.y * 0.84), net_status, HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 19, COL_AI)
	elif _opponent_left:
		# "Spieler hat das Spiel verlassen" (Streak bleibt bei gewertetem Zufallsspiel erhalten)
		draw_rect(court_rect, Color(0.02, 0.03, 0.06, 0.84))
		var lp_w := minf(560.0, court_rect.size.x * 0.86)
		var lp_h := minf(court_rect.size.y * 0.82, s.y * 0.80)
		var lpanel := Rect2(Vector2(center_x - lp_w * 0.5, center_y - lp_h * 0.5), Vector2(lp_w, lp_h))
		draw_rect(lpanel, Color(0.06, 0.08, 0.15, 0.92), true)
		draw_rect(lpanel, COL_BORDER, false, 2.0)

		var l_y: float = lpanel.position.y + 52.0
		draw_string(font, Vector2(lpanel.position.x, l_y), _tr("PONG_OPPONENT_LEFT", "Spieler hat das Spiel verlassen"), HORIZONTAL_ALIGNMENT_CENTER, int(lpanel.size.x), 30, COL_ACCENT)
		l_y += 40.0

		if _left_ranked:
			if _left_midround:
				var win_pulse: float = sin(_win_anim_clock * 7.5) * 2.0
				draw_string(font, Vector2(lpanel.position.x, l_y + win_pulse), "Runde gewonnen!  +%d" % _left_award, HORIZONTAL_ALIGNMENT_CENTER, int(lpanel.size.x), 26, COL_PLAYER)
				l_y += 34.0
			draw_string(font, Vector2(lpanel.position.x, l_y), "Streak: %d" % _total_run_points, HORIZONTAL_ALIGNMENT_CENTER, int(lpanel.size.x), 22, COL_TEXT)
			l_y += 28.0
			draw_string(font, Vector2(lpanel.position.x, l_y), "Deine Streak bleibt erhalten", HORIZONTAL_ALIGNMENT_CENTER, int(lpanel.size.x), 16, COL_BOOST)
			l_y += 24.0
		else:
			draw_string(font, Vector2(lpanel.position.x, l_y), "Endstand %d:%d (Keine Punkte)" % [score_p, score_r], HORIZONTAL_ALIGNMENT_CENTER, int(lpanel.size.x), 20, COL_TEXT)
			l_y += 28.0

		var lb_w: float = clampf(lpanel.size.x * 0.72, 240.0, 390.0)
		var lb_h: float = 42.0
		var lb_gap: float = 12.0
		var lb_x: float = center_x - lb_w * 0.5
		var l_cur: float = maxf(l_y + 10.0, lpanel.end.y - (lb_h * 2.0 + lb_gap + 18.0))
		_btn_next_round = Rect2(lb_x, l_cur, lb_w, lb_h)
		l_cur += lb_h + lb_gap
		_btn_main_menu = Rect2(lb_x, l_cur, lb_w, lb_h)
		var l_label := "Neu suchen" if _left_random else _tr("PONG_BACK", "Zurück")
		_draw_menu_button(_btn_next_round, l_label, COL_PLAYER, 19)
		_draw_menu_button(_btn_main_menu, _tr("PONG_EXIT", "Beenden"), COL_AI, 19)
	elif waiting_for_peer:
		draw_rect(court_rect, Color(0.02, 0.03, 0.06, 0.78))
		if not _room_code.is_empty():
			draw_string(font, Vector2(court_rect.position.x, s.y * 0.22), "RAUMCODE", HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 22, COL_TEXT)
			draw_string(font, Vector2(court_rect.position.x, s.y * 0.36), _room_code, HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 64, COL_ACCENT)
			var code_hint := "Warte auf Freund..." if game_mode == GameMode.ONLINE_HOST else "Trete Raum bei..."
			draw_string(font, Vector2(court_rect.position.x, s.y * 0.43), code_hint, HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 22, COL_TEXT)
		else:
			draw_string(font, Vector2(court_rect.position.x, s.y * 0.34), _tr("PONG_WAITING_OPPONENT", "Warte auf Gegner..."), HORIZONTAL_ALIGNMENT_CENTER, int(court_rect.size.x), 34, COL_ACCENT)
		_draw_connection_progress(s, center_x)
		var back_w: float = clampf(court_rect.size.x * 0.52, 210.0, 340.0)
		var back_h: float = 48.0
		_btn_wait_back = Rect2(center_x - back_w * 0.5, s.y * 0.62, back_w, back_h)
		_draw_menu_button(_btn_wait_back, _tr("PONG_BACK", "Zurück"), COL_CENTER_LINE, 21)
	elif game_over:
		draw_rect(court_rect, Color(0.02, 0.03, 0.06, 0.84))
		var panel_w := minf(560.0, court_rect.size.x * 0.86)
		var panel_h := minf(court_rect.size.y * 0.86, s.y * 0.84)
		var panel := Rect2(Vector2(center_x - panel_w * 0.5, center_y - panel_h * 0.5), Vector2(panel_w, panel_h))
		draw_rect(panel, Color(0.06, 0.08, 0.15, 0.92), true)
		draw_rect(panel, COL_BORDER, false, 2.0)

		var won: bool = _did_i_win()
		var offer_revive: bool = _can_offer_revive()
		var title: String = _tr("PONG_YOU_WON", "GEWONNEN!") if won else _tr("PONG_DEFEAT", "NIEDERLAGE")
		var title_col: Color = COL_PLAYER if won else COL_AI
		var pop_scale: float = clampf(_win_anim_clock / 0.28, 0.0, 1.0)
		var pulse_amt: float = sin(_win_anim_clock * 7.5) * 4.0 if won else 0.0
		var title_size: int = int(lerpf(22.0, 38.0 + pulse_amt * 0.45, pop_scale)) if won else 38
		var title_y: float = panel.position.y + 38.0 + (sin(_win_anim_clock * 5.0) * 3.0 if won else 0.0)
		_btn_next_round = Rect2()
		_btn_main_menu = Rect2()

		if won:
			var glow_alpha := 0.14 + 0.08 * sin(_win_anim_clock * 7.5)
			draw_rect(Rect2(panel.position.x + 18.0, title_y - 32.0, panel.size.x - 36.0, 42.0), Color(COL_PLAYER.r, COL_PLAYER.g, COL_PLAYER.b, glow_alpha))

		draw_string(font, Vector2(panel.position.x + pulse_amt * 0.5, title_y), title, HORIZONTAL_ALIGNMENT_CENTER, int(panel.size.x), title_size, title_col)
		var round_line: String = _get_round_score_line()
		if round_line.is_empty():
			round_line = _tr_fmt("PONG_FINAL_SCORE", [score_p, score_r, _total_run_points], "Endstand %d:%d | Punkte: %d")
		var info_y: float = title_y + 28.0
		draw_string(font, Vector2(panel.position.x, info_y), round_line, HORIZONTAL_ALIGNMENT_CENTER, int(panel.size.x), 20, COL_TEXT)
		info_y += 22.0

		var rec_txt := _get_record_status_text()
		if not rec_txt.is_empty():
			draw_string(font, Vector2(panel.position.x, info_y), rec_txt, HORIZONTAL_ALIGNMENT_CENTER, int(panel.size.x), 18, COL_POWER)
			info_y += 20.0

		var sync_txt := _get_sync_hint_text()
		if not sync_txt.is_empty():
			draw_string(font, Vector2(panel.position.x, info_y), sync_txt, HORIZONTAL_ALIGNMENT_CENTER, int(panel.size.x), 16, COL_BOOST)
			info_y += 20.0

		if game_mode == GameMode.VS_BOT:
			var locked_text := _tr_fmt("PONG_DIFF_LOCKED", [_difficulty_label(_get_active_difficulty_index())], "Schwierigkeit: %s")
			draw_string(font, Vector2(panel.position.x, info_y + 2.0), locked_text, HORIZONTAL_ALIGNMENT_CENTER, int(panel.size.x), 16, COL_ACCENT)
			info_y += 18.0

		var btn_w: float = clampf(panel.size.x * 0.72, 240.0, 390.0)
		var btn_h: float = 38.0 if offer_revive else 42.0
		var btn_gap: float = 10.0 if offer_revive else 12.0
		var btn_x: float = center_x - btn_w * 0.5
		var btn_count: int = 3 if offer_revive else 2
		var cur_y := maxf(info_y + 8.0, panel.end.y - (btn_h * float(btn_count) + btn_gap * float(btn_count - 1) + 14.0))

		if offer_revive:
			_btn_revive = Rect2(btn_x, cur_y, btn_w, btn_h)
			cur_y += btn_h + btn_gap
			var ads := _get_ads_manager()
			var rem: int = int(ads.call("get_remaining_revives")) if (ads != null and ads.has_method("get_remaining_revives")) else 3
			var rev_label: String = _tr("PONG_REVIVE_LOADING", "Werbung wird geladen...") if _revive_loading else (_tr("PONG_REVIVE_BTN", "Werbung & weiter (%d/3)") % rem)
			_draw_menu_button(_btn_revive, rev_label, COL_BOOST, 18, true)

		_btn_next_round = Rect2(btn_x, cur_y, btn_w, btn_h)
		cur_y += btn_h + btn_gap
		_btn_main_menu = Rect2(btn_x, cur_y, btn_w, btn_h)
		var next_label := _tr("PONG_WAIT_HOST", "Warte auf Host...") if game_mode == GameMode.ONLINE_CLIENT else _tr("PONG_NEXT_ROUND", "Nächste Runde")
		_draw_menu_button(_btn_next_round, next_label, COL_PLAYER, 19)
		_draw_menu_button(_btn_main_menu, _tr("PONG_EXIT", "Beenden"), COL_AI, 19)
	else:
		# Kurzbanner ("Gegner gefunden!") beim Matchstart im Zufallsspiel
		if _is_random_match and _conn_found_active:
			_draw_connection_progress(s, center_x)

	# 16:9-Querformat-Sperre, falls nicht im Querformat (16:9)
	if not _is_aspect_16_9_allowed():
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.06, 0.92))
		var box_w: float = maxf(s.x - 40.0, 120.0)
		var t_size: int = clampi(int(s.y * 0.042), 22, 38)
		var m_size: int = clampi(int(s.y * 0.028), 16, 24)
		var y_msg: float = s.y * 0.42
		draw_string(font, Vector2(20.0, y_msg), _tr("PONG_LANDSCAPE_ONLY_TITLE", "NUR IM QUERFORMAT"), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), t_size, COL_ACCENT)
		y_msg += t_size + 14.0
		draw_string(font, Vector2(20.0, y_msg), _tr("PONG_ROTATE_LANDSCAPE", "Bitte Gerät ins Querformat drehen."), HORIZONTAL_ALIGNMENT_CENTER, int(box_w), m_size, COL_TEXT)

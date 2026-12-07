extends Node

const SAVE_PATH := "user://highscore.cfg"
const SESSION_PATH := "user://auth_session.cfg"
const DIFF_KEYS := ["leicht", "normal", "schwer"]
const SUPABASE_URL := "https://ovjvhsetmbragwyrvvfo.supabase.co"
const SUPABASE_API_KEY := "sb_publishable_ItuA6NqWbe9E7lImJl3xZQ_y2trBTbJ"

signal leaderboard_updated(game_key: String, diff_idx: int, entries: Array)
signal sync_status_changed(status_text: String)
signal auth_status_changed(logged_in: bool)

@export var supabase_url: String = SUPABASE_URL
@export var supabase_api_key: String = SUPABASE_API_KEY

var player_name: String = "Player"
var player_id: String = ""
var auth_token: String = ""
var is_logged_in: bool = false

var best_scores: Dictionary = {}
var pending_sync: Dictionary = {}
var global_leaderboards: Dictionary = {}

var _last_status_key: String = ""
var _last_status_fallback: String = ""
var _last_status_args: Array = []

var _http_upload: HTTPRequest
var _http_fetch: HTTPRequest
var _upload_queue: Array[Dictionary] = []
var _uploading_item: Dictionary = {}
var _fetching_game_key: String = "default"
var _fetching_diff_idx: int = 1
var _fetch_retried_without_auth: bool = false


func _ready() -> void:
	_connect_overlay_language()
	_load_local()

	_http_upload = HTTPRequest.new()
	add_child(_http_upload)
	_http_upload.request_completed.connect(_on_upload_completed)

	_http_fetch = HTTPRequest.new()
	add_child(_http_fetch)
	_http_fetch.request_completed.connect(_on_fetch_completed)

	if is_logged_in:
		sync_pending_scores()


func _t(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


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


func _format_status(key: String, fallback: String, args: Array = []) -> String:
	_last_status_key = key
	_last_status_fallback = fallback
	_last_status_args = args.duplicate()
	var tpl := _t(key, fallback)
	return tpl if args.is_empty() else (tpl % args)


func _emit_status(key: String, fallback: String, args: Array = []) -> void:
	sync_status_changed.emit(_format_status(key, fallback, args))


func refresh_translations() -> void:
	if not _last_status_key.is_empty():
		var tpl := _t(_last_status_key, _last_status_fallback)
		var txt := tpl if _last_status_args.is_empty() else (tpl % _last_status_args)
		sync_status_changed.emit(txt)


func _is_http_busy(http: HTTPRequest) -> bool:
	if http == null or not is_instance_valid(http):
		return true
	return http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED


func _norm_game(game_key: String) -> String:
	var g: String = game_key.strip_edges().to_lower()
	return g if not g.is_empty() else "default"


func diff_idx_to_key(diff_idx: int) -> String:
	return DIFF_KEYS[clampi(diff_idx, 0, DIFF_KEYS.size() - 1)]


func _ensure_game_slot(game_key: String) -> String:
	var g: String = _norm_game(game_key)
	if not best_scores.has(g) or not (best_scores[g] is Dictionary):
		best_scores[g] = {"leicht": 0, "normal": 0, "schwer": 0}
	if not pending_sync.has(g) or not (pending_sync[g] is Dictionary):
		pending_sync[g] = {"leicht": false, "normal": false, "schwer": false}
	if not global_leaderboards.has(g) or not (global_leaderboards[g] is Dictionary):
		global_leaderboards[g] = {"leicht": [], "normal": [], "schwer": []}
	return g


func get_local_best(diff_idx: int, game_key: String = "default") -> int:
	var g: String = _ensure_game_slot(game_key)
	var d: String = diff_idx_to_key(diff_idx)
	var scores_dict: Dictionary = best_scores[g]
	return int(scores_dict.get(d, 0))


func has_pending_sync(diff_idx: int, game_key: String = "default") -> bool:
	var g: String = _ensure_game_slot(game_key)
	var d: String = diff_idx_to_key(diff_idx)
	var pending_dict: Dictionary = pending_sync[g]
	return bool(pending_dict.get(d, false))


func get_cached_leaderboard(diff_idx: int, game_key: String = "default") -> Array:
	var g: String = _ensure_game_slot(game_key)
	var d: String = diff_idx_to_key(diff_idx)
	var boards_dict: Dictionary = global_leaderboards[g]
	var cached: Variant = boards_dict.get(d, [])
	return cached if cached is Array else []


func _clear_session_file() -> void:
	var auth_cfg := ConfigFile.new()
	auth_cfg.set_value("session", "username", "")
	auth_cfg.set_value("session", "user_id", "")
	auth_cfg.set_value("session", "token", "")
	auth_cfg.save(SESSION_PATH)


func _load_local() -> void:
	best_scores.clear()
	pending_sync.clear()
	global_leaderboards.clear()
	player_name = "Player"
	player_id = ""
	auth_token = ""
	is_logged_in = false

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		player_name = str(cfg.get_value("profile", "name", "Player"))
		var saved_id: String = str(cfg.get_value("profile", "id", "")).strip_edges()
		if not saved_id.begins_with("p_"):
			player_id = saved_id

		for section: String in cfg.get_sections():
			if section.begins_with("scores:"):
				var g: String = _ensure_game_slot(section.trim_prefix("scores:"))
				var scores_dict: Dictionary = best_scores[g]
				for d: String in DIFF_KEYS:
					scores_dict[d] = int(cfg.get_value(section, d, 0))
				best_scores[g] = scores_dict
			elif section.begins_with("pending:"):
				var g: String = _ensure_game_slot(section.trim_prefix("pending:"))
				var pending_dict: Dictionary = pending_sync[g]
				for d: String in DIFF_KEYS:
					pending_dict[d] = bool(cfg.get_value(section, d, false))
				pending_sync[g] = pending_dict

	var auth_cfg := ConfigFile.new()
	if auth_cfg.load(SESSION_PATH) == OK:
		var s_name: String = str(auth_cfg.get_value("session", "username", "")).strip_edges()
		var s_id: String = str(auth_cfg.get_value("session", "user_id", "")).strip_edges()
		var s_token: String = str(auth_cfg.get_value("session", "token", "")).strip_edges()
		if not s_name.is_empty():
			player_name = s_name
		if not s_id.is_empty():
			player_id = s_id
		if not s_token.is_empty():
			auth_token = s_token
		is_logged_in = not auth_token.is_empty() and not player_id.is_empty()

	_ensure_game_slot("default")


func _save_local() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "name", player_name)
	cfg.set_value("profile", "id", player_id)

	for g_var: Variant in best_scores.keys():
		var g: String = str(g_var)
		var sec_scores: String = "scores:%s" % g
		var sec_pending: String = "pending:%s" % g
		var scores_dict: Dictionary = best_scores[g] if best_scores[g] is Dictionary else {}
		var pending_dict: Dictionary = pending_sync[g] if pending_sync[g] is Dictionary else {}
		for d: String in DIFF_KEYS:
			cfg.set_value(sec_scores, d, int(scores_dict.get(d, 0)))
			cfg.set_value(sec_pending, d, bool(pending_dict.get(d, false)))

	cfg.save(SAVE_PATH)


func _is_token_expired_error(response_code: int, resp_text: String) -> bool:
	if response_code == 401:
		return true
	return resp_text.find("JWT expired") != -1 or resp_text.find("PGRST303") != -1


func _handle_expired_session(status_key: String = "HM_SESSION_EXPIRED_LOGIN", status_fallback: String = "Sitzung abgelaufen – bitte neu anmelden") -> void:
	var was_logged_in: bool = is_logged_in or not auth_token.is_empty()
	auth_token = ""
	is_logged_in = false
	_upload_queue.clear()
	_uploading_item = {}
	_clear_session_file()
	_save_local()
	if was_logged_in:
		auth_status_changed.emit(false)
	_emit_status(status_key, status_fallback)


func submit_run_score(score: int, diff_idx: int, game_key: String = "default") -> bool:
	var g: String = _ensure_game_slot(game_key)
	var d: String = diff_idx_to_key(diff_idx)
	var clean_score: int = maxi(0, score)
	var scores_dict: Dictionary = best_scores[g]
	if clean_score > int(scores_dict.get(d, 0)):
		scores_dict[d] = clean_score
		best_scores[g] = scores_dict
		var pending_dict: Dictionary = pending_sync[g]
		pending_dict[d] = true
		pending_sync[g] = pending_dict
		_save_local()
		if is_logged_in:
			_emit_status("HM_NEW_RECORD_SYNCING", "Neuer Rekord – wird synchronisiert...")
			sync_pending_scores()
		else:
			_emit_status("HM_SAVED_OFFLINE", "Offline gespeichert – wartet auf Login")
		return true
	return false


func on_online_login(new_player_name: String = "", new_player_id: String = "", new_token: String = "") -> void:
	if not new_player_name.strip_edges().is_empty():
		player_name = new_player_name.strip_edges()
	if not new_player_id.strip_edges().is_empty():
		player_id = new_player_id.strip_edges()
	if not new_token.strip_edges().is_empty():
		auth_token = new_token.strip_edges()
	is_logged_in = not auth_token.is_empty() and not player_id.is_empty()
	_fetch_retried_without_auth = false
	_save_local()
	auth_status_changed.emit(is_logged_in)
	if is_logged_in:
		sync_pending_scores()


func on_online_logout() -> void:
	auth_token = ""
	player_id = ""
	is_logged_in = false
	_upload_queue.clear()
	_uploading_item = {}
	_fetch_retried_without_auth = false
	_clear_session_file()
	_save_local()
	auth_status_changed.emit(false)
	_emit_status("HM_LOGGED_OUT_LOCAL", "Abgemeldet – lokale Rekorde aktiv")


func sync_pending_scores() -> void:
	if not is_logged_in or auth_token.is_empty() or player_id.is_empty():
		return
	if not _uploading_item.is_empty() or _is_http_busy(_http_upload):
		return

	_upload_queue.clear()
	for g_var: Variant in pending_sync.keys():
		var g: String = str(g_var)
		var pending_dict: Dictionary = pending_sync[g] if pending_sync[g] is Dictionary else {}
		var scores_dict: Dictionary = best_scores[g] if best_scores[g] is Dictionary else {}
		for i: int in range(DIFF_KEYS.size()):
			var d: String = DIFF_KEYS[i]
			if bool(pending_dict.get(d, false)):
				_upload_queue.append({
					"game_key": g,
					"diff_idx": i,
					"diff_key": d,
					"score": int(scores_dict.get(d, 0))
				})
	if _upload_queue.is_empty():
		_emit_status("HM_SYNCED", "Synchronisiert")
		return
	_emit_status("HM_UPLOADING", "Lade Highscores hoch...")
	_process_next_upload()


func _build_headers(upsert: bool = false, ignore_auth_token: bool = false) -> PackedStringArray:
	var key: String = supabase_api_key.strip_edges()
	var token: String = "" if ignore_auth_token else auth_token.strip_edges()
	var bearer: String = token if not token.is_empty() else key
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: %s" % key,
		"Authorization: Bearer %s" % bearer
	])
	if upsert:
		headers.append("Prefer: resolution=merge-duplicates,return=representation")
	return headers


func _process_next_upload() -> void:
	if not _uploading_item.is_empty() or _is_http_busy(_http_upload):
		return
	if _upload_queue.is_empty():
		_uploading_item = {}
		_emit_status("HM_SYNCED", "Synchronisiert")
		return
	if not is_logged_in or auth_token.is_empty() or player_id.is_empty():
		_upload_queue.clear()
		_uploading_item = {}
		return

	var next_item: Dictionary = _upload_queue.pop_front()
	var body: String = JSON.stringify({
		"user_id": player_id,
		"game": str(next_item.get("game_key", "default")),
		"difficulty": str(next_item.get("diff_key", "normal")),
		"score": int(next_item.get("score", 0))
	})
	var base: String = supabase_url.trim_suffix("/")
	var url: String = "%s/rest/v1/highscores?on_conflict=user_id,game,difficulty" % base

	_uploading_item = next_item
	var err: Error = _http_upload.request(url, _build_headers(true), HTTPClient.METHOD_POST, body)
	if err != OK:
		push_warning("[HighscoreManager] Upload-Request fehlgeschlagen | err=%d | url=%s" % [err, url])
		_uploading_item = {}
		_upload_queue.clear()
		_emit_status("HM_UPLOAD_FAILED_LOCAL", "Upload fehlgeschlagen (lokal gespeichert)")


func _on_upload_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var resp_text: String = body.get_string_from_utf8()
	var completed_item: Dictionary = _uploading_item.duplicate()
	_uploading_item = {}

	if result == HTTPRequest.RESULT_SUCCESS and response_code in [200, 201]:
		var g: String = str(completed_item.get("game_key", "default"))
		var d: String = str(completed_item.get("diff_key", ""))
		var idx: int = int(completed_item.get("diff_idx", 1))
		if not d.is_empty():
			_ensure_game_slot(g)
			var pending_dict: Dictionary = pending_sync[g]
			pending_dict[d] = false
			pending_sync[g] = pending_dict
			_save_local()
			if not _is_http_busy(_http_fetch):
				fetch_global_leaderboard(idx, g)
		if not _upload_queue.is_empty():
			call_deferred("_process_next_upload")
		else:
			_emit_status("HM_SYNCED", "Synchronisiert")
	elif result == HTTPRequest.RESULT_SUCCESS and _is_token_expired_error(response_code, resp_text):
		push_warning("[HighscoreManager] Upload wegen abgelaufenem JWT abgelehnt (401) – Session wird zurückgesetzt")
		_handle_expired_session("HM_SESSION_EXPIRED_LOCAL", "Sitzung abgelaufen – lokal gespeichert")
	else:
		push_warning("[HighscoreManager] Upload fehlgeschlagen | result=%d | code=%d | body=%s" % [result, response_code, resp_text])
		_upload_queue.clear()
		_emit_status("HM_SYNC_FAILED_CODE", "Sync fehlgeschlagen (%d) – bleibt ausstehend", [response_code])


func fetch_global_leaderboard(diff_idx: int, game_key: String = "default", force_unauth: bool = false) -> void:
	var clean_game: String = _ensure_game_slot(game_key)
	var clean_diff: int = clampi(diff_idx, 0, DIFF_KEYS.size() - 1)
	var d: String = diff_idx_to_key(clean_diff)

	if _is_http_busy(_http_fetch):
		var boards_busy: Dictionary = global_leaderboards[clean_game]
		var list_busy: Array = boards_busy.get(d, []) if boards_busy.get(d, []) is Array else []
		leaderboard_updated.emit(clean_game, clean_diff, list_busy)
		return

	_fetching_game_key = clean_game
	_fetching_diff_idx = clean_diff
	var base: String = supabase_url.trim_suffix("/")
	var q_game: String = _fetching_game_key.uri_encode()
	var url: String = "%s/rest/v1/highscores?select=score,user_id,game,profiles(username)&game=eq.%s&difficulty=eq.%s&order=score.desc&limit=1000" % [base, q_game, d]
	var headers: PackedStringArray = _build_headers(false, force_unauth)
	var err: Error = _http_fetch.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		push_warning("[HighscoreManager] Fetch-Request fehlgeschlagen | err=%d | url=%s" % [err, url])
		var boards_dict: Dictionary = global_leaderboards[_fetching_game_key]
		var fallback_list: Array = boards_dict.get(d, []) if boards_dict.get(d, []) is Array else []
		leaderboard_updated.emit(_fetching_game_key, _fetching_diff_idx, fallback_list)


func _on_fetch_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var resp_text: String = body.get_string_from_utf8()
	var g: String = _ensure_game_slot(_fetching_game_key)
	var d: String = diff_idx_to_key(_fetching_diff_idx)
	var game_boards: Dictionary = global_leaderboards[g]
	var fallback_list: Array = game_boards.get(d, []) if game_boards.get(d, []) is Array else []

	if result == HTTPRequest.RESULT_SUCCESS and _is_token_expired_error(response_code, resp_text):
		push_warning("[HighscoreManager] Fetch wegen abgelaufenem JWT abgelehnt (401) – Session wird zurückgesetzt")
		_handle_expired_session()
		if not _fetch_retried_without_auth:
			_fetch_retried_without_auth = true
			call_deferred("fetch_global_leaderboard", _fetching_diff_idx, g, true)
			return

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		push_warning("[HighscoreManager] Fetch fehlgeschlagen | result=%d | code=%d | body=%s" % [result, response_code, resp_text])
		leaderboard_updated.emit(g, _fetching_diff_idx, fallback_list)
		return

	_fetch_retried_without_auth = false
	var parsed: Variant = JSON.parse_string(resp_text)
	if parsed is Array:
		var default_player := _t("HM_DEFAULT_PLAYER", "Spieler")
		var entries: Array = []
		for row: Variant in parsed:
			if row is Dictionary:
				var uname: String = default_player
				var prof: Variant = row.get("profiles", null)
				if prof is Dictionary:
					uname = str(prof.get("username", default_player))
				entries.append({
					"username": uname,
					"player_name": uname,
					"score": int(row.get("score", 0)),
					"user_id": str(row.get("user_id", "")),
					"game": str(row.get("game", g))
				})
		game_boards[d] = entries
		global_leaderboards[g] = game_boards
		leaderboard_updated.emit(g, _fetching_diff_idx, entries)

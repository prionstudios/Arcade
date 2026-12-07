extends Control

signal login_succeeded(username: String, user_id: String)
signal logged_out()
signal closed()

const SESSION_PATH := "user://auth_session.cfg"
const PERSISTENT_MUSIC_NODE_NAME := "_PersistentMenuMusicPlayer"
const MAIN_MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const MIN_USERNAME_LEN := 3
const MAX_USERNAME_LEN := 20
const MIN_PASSWORD_LEN := 6
const MIN_REASON_LEN := 5

const SUPABASE_URL := "https://ovjvhsetmbragwyrvvfo.supabase.co"
const SUPABASE_API_KEY := "sb_publishable_ItuA6NqWbe9E7lImJl3xZQ_y2trBTbJ"

@export var supabase_url: String = SUPABASE_URL
@export var supabase_api_key: String = SUPABASE_API_KEY
@export var start_hidden_as_popup: bool = false

var is_register_mode := false
var is_submitting := false
var is_sending_delete_request := false
var current_username := ""
var current_user_id := ""
var current_email := ""
var current_token := ""

var _pending_flow := ""
var _pending_username := ""
var _pending_username_norm := ""
var _pending_email := ""
var _pending_password := ""
var _pending_user_id := ""
var _pending_token := ""

var _last_status_key := ""
var _last_status_fallback := ""
var _last_status_args: Array = []
var _last_status_is_error := false

var _panel: PanelContainer
var _title_lbl: Label
var _session_info_lbl: Label
var _tab_login_btn: Button
var _tab_register_btn: Button
var _login_email_input: LineEdit
var _username_input: LineEdit
var _email_input: LineEdit
var _password_input: LineEdit
var _status_lbl: Label
var _submit_btn: Button
var _logout_btn: Button
var _delete_account_btn: Button
var _delete_box: VBoxContainer
var _delete_hint_lbl: Label
var _delete_reason_input: TextEdit
var _delete_submit_btn: Button
var _delete_cancel_btn: Button
var _cancel_btn: Button

var _http: HTTPRequest
var _delete_http: HTTPRequest
var _klick_spieler: AudioStreamPlayer
var _klick_stream: AudioStreamWAV


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS

	_erstelle_audio()

	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_auth_request_completed)

	_delete_http = HTTPRequest.new()
	add_child(_delete_http)
	_delete_http.request_completed.connect(_on_delete_request_completed)

	_connect_highscore_manager_signals()
	_connect_overlay_language()

	_build_ui()
	_set_mode(is_register_mode)

	restore_saved_session()
	refresh_translations()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_account_ui):
		vp.size_changed.connect(_layout_account_ui)
	_layout_account_ui()

	visible = not start_hidden_as_popup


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


func _refresh_static_texts() -> void:
	if _title_lbl != null:
		_title_lbl.text = _t("AUTH_TITLE_REGISTER", "ACCOUNT REGISTRIEREN") if is_register_mode else _t("AUTH_TITLE_LOGIN", "SPIELER-LOGIN")
	if _tab_login_btn != null:
		_tab_login_btn.text = _t("AUTH_TAB_LOGIN", "Anmelden")
	if _tab_register_btn != null:
		_tab_register_btn.text = _t("AUTH_TAB_REGISTER", "Registrieren")
	if _login_email_input != null:
		_login_email_input.placeholder_text = _t("AUTH_PLACEHOLDER_EMAIL", "E-Mail-Adresse")
	if _username_input != null:
		_username_input.placeholder_text = _t("AUTH_PLACEHOLDER_USERNAME", "Benutzername (eindeutig)")
	if _email_input != null:
		_email_input.placeholder_text = _t("AUTH_PLACEHOLDER_EMAIL", "E-Mail-Adresse")
	if _password_input != null:
		_password_input.placeholder_text = _t("AUTH_PLACEHOLDER_PASSWORD", "Passwort")
	if _submit_btn != null:
		_submit_btn.text = _t("AUTH_BTN_REGISTER", "Registrieren") if is_register_mode else _t("AUTH_BTN_LOGIN", "Anmelden")
	if _logout_btn != null:
		_logout_btn.text = _t("AUTH_BTN_LOGOUT", "Abmelden")
	if _delete_account_btn != null:
		_delete_account_btn.text = _t("AUTH_BTN_DELETE_ACCOUNT", "Account löschen")
	if _delete_hint_lbl != null:
		var hint_key := "AUTH_DELETE_HINT_OPEN" if (_delete_box != null and _delete_box.visible) else "AUTH_DELETE_HINT_DEFAULT"
		var hint_fb := "Bitte schreibe mindestens ein bis zwei Sätze als Begründung (min. %d Zeichen), warum du deinen Account löschen möchtest." if (_delete_box != null and _delete_box.visible) else "Bitte begründe deinen Löschwunsch ausführlich (mindestens ein bis zwei Sätze, min. %d Zeichen)."
		_delete_hint_lbl.text = _t(hint_key, hint_fb) % MIN_REASON_LEN
	if _delete_reason_input != null:
		_delete_reason_input.placeholder_text = _t("AUTH_DELETE_REASON_PLACEHOLDER", "Schreibe hier mindestens ein bis zwei Sätze zur Begründung...")
	if _delete_submit_btn != null:
		_delete_submit_btn.text = _t("AUTH_BTN_DELETE_SUBMIT", "Löschantrag absenden")
	if _delete_cancel_btn != null:
		_delete_cancel_btn.text = _t("AUTH_BTN_DELETE_CANCEL", "Löschen abbrechen")
	if _cancel_btn != null:
		_cancel_btn.text = _t("AUTH_BTN_BACK", "Zurück")


func refresh_translations() -> void:
	_refresh_static_texts()
	_refresh_session_ui()
	if not _last_status_key.is_empty() and _status_lbl != null:
		var tpl := _t(_last_status_key, _last_status_fallback)
		_status_lbl.text = tpl if _last_status_args.is_empty() else (tpl % _last_status_args)


func _layout_account_ui() -> void:
	if not is_inside_tree() or not is_instance_valid(_panel):
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	var portrait: bool = vp.y > vp.x
	if portrait:
		var pw: float = clampf(vp.x * 0.88, 300.0, 560.0)
		_panel.custom_minimum_size = Vector2(pw, 0)
		if _cancel_btn != null:
			_cancel_btn.custom_minimum_size = Vector2(0, 48)
			_cancel_btn.add_theme_font_size_override("font_size", 19)
	else:
		_panel.custom_minimum_size = Vector2(390, 0)
		if _cancel_btn != null:
			_cancel_btn.custom_minimum_size = Vector2(0, 42)
			_cancel_btn.add_theme_font_size_override("font_size", 16)


func _connect_highscore_manager_signals() -> void:
	if not has_node("/root/HighscoreManager"):
		return
	var hm := get_node("/root/HighscoreManager")
	if hm.has_signal("auth_status_changed") and not hm.auth_status_changed.is_connected(_on_hm_auth_status_changed):
		hm.auth_status_changed.connect(_on_hm_auth_status_changed)


func _on_hm_auth_status_changed(logged_in: bool) -> void:
	if not logged_in and not current_token.is_empty():
		current_token = ""
		current_email = ""
		_reset_delete_flow()
		clear_saved_session()
		_refresh_session_ui()
		_set_status("AUTH_ERR_SESSION_EXPIRED", "Sitzung abgelaufen – bitte neu anmelden.", [], true)


func is_logged_in() -> bool:
	return not current_username.strip_edges().is_empty() and not current_token.strip_edges().is_empty()


func open_dialog(start_register: bool = false) -> void:
	_spiele_klick()
	_set_mode(start_register)
	_refresh_session_ui()
	_clear_status()
	_layout_account_ui()
	visible = true
	move_to_front()

	if is_logged_in():
		if _logout_btn != null:
			_logout_btn.grab_focus()
	elif is_register_mode and _username_input != null:
		_username_input.grab_focus()
	elif _login_email_input != null:
		_login_email_input.grab_focus()


func close_dialog() -> void:
	_spiele_klick()
	closed.emit()

	if get_parent() == get_tree().current_scene or get_parent() == get_tree().root:
		_preserve_persistent_music_for_scene_change()
		var overlay := _get_overlay()
		if overlay != null and overlay.has_method("quit_to_menu"):
			overlay.call("quit_to_menu")
		elif ResourceLoader.exists(MAIN_MENU_SCENE):
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		else:
			visible = false
	else:
		visible = false


func restore_saved_session() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return false

	var saved_username := str(cfg.get_value("session", "username", "")).strip_edges()
	var saved_user_id := str(cfg.get_value("session", "user_id", "")).strip_edges()
	var saved_email := str(cfg.get_value("session", "email", "")).strip_edges().to_lower()
	var saved_token := str(cfg.get_value("session", "token", "")).strip_edges()

	if saved_username.is_empty() or saved_token.is_empty():
		return false

	current_username = saved_username
	current_user_id = saved_user_id
	current_email = saved_email
	current_token = saved_token

	_apply_login_to_highscore_manager(current_username, current_user_id, current_token)
	_refresh_session_ui()
	login_succeeded.emit(current_username, current_user_id)
	return true


func save_session(username: String, user_id: String, token: String, email: String = "") -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "username", username.strip_edges())
	cfg.set_value("session", "user_id", user_id.strip_edges())
	cfg.set_value("session", "email", email.strip_edges().to_lower())
	cfg.set_value("session", "token", token.strip_edges())
	cfg.save(SESSION_PATH)


func clear_saved_session() -> void:
	var dir := DirAccess.open("user://")
	var file_name := SESSION_PATH.get_file()
	if dir != null and dir.file_exists(file_name):
		dir.remove(file_name)


func logout() -> void:
	_spiele_klick()
	current_username = ""
	current_user_id = ""
	current_email = ""
	current_token = ""
	_reset_pending_flow()
	_reset_delete_flow()
	clear_saved_session()
	_clear_login_on_highscore_manager()
	_refresh_session_ui()
	_set_status("AUTH_MSG_LOGGED_OUT", "Du wurdest abgemeldet. Neue Punkte werden lokal gespeichert.", [], false)
	logged_out.emit()


func _set_mode(register: bool) -> void:
	is_register_mode = register
	_reset_delete_flow()
	_clear_status()
	_refresh_static_texts()

	if _login_email_input != null:
		_login_email_input.visible = not is_register_mode
	if _username_input != null:
		_username_input.visible = is_register_mode
	if _email_input != null:
		_email_input.visible = is_register_mode


func _refresh_session_ui() -> void:
	var logged := is_logged_in()

	if _session_info_lbl != null:
		if logged:
			_session_info_lbl.text = _t("AUTH_SESSION_ACTIVE", "Aktiver Account: %s (angemeldet)") % current_username
			_session_info_lbl.modulate = Color(0.45, 1.0, 0.72)
		else:
			_session_info_lbl.text = _t("AUTH_SESSION_GUEST", "Nicht angemeldet (Offline-/Gast-Modus)")
			_session_info_lbl.modulate = Color(0.85, 0.88, 0.95)

	if _logout_btn != null:
		_logout_btn.visible = logged

	if _delete_account_btn != null:
		_delete_account_btn.visible = logged and not _delete_box.visible if _delete_box != null else logged

	if not logged and _delete_box != null:
		_delete_box.visible = false


func _clear_status() -> void:
	_last_status_key = ""
	_last_status_fallback = ""
	_last_status_args.clear()
	_last_status_is_error = false
	if _status_lbl != null:
		_status_lbl.text = ""


func _set_status(key: String, fallback: String, args: Array = [], is_error: bool = false) -> void:
	_last_status_key = key
	_last_status_fallback = fallback
	_last_status_args = args.duplicate()
	_last_status_is_error = is_error
	if _status_lbl == null:
		return
	var tpl := _t(key, fallback)
	_status_lbl.text = tpl if args.is_empty() else (tpl % args)
	_status_lbl.modulate = Color(1.0, 0.42, 0.42) if is_error else Color(0.45, 1.0, 0.72)


func _set_raw_status(msg: String, is_error: bool = false) -> void:
	_last_status_key = ""
	_last_status_fallback = ""
	_last_status_args.clear()
	_last_status_is_error = is_error
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.modulate = Color(1.0, 0.42, 0.42) if is_error else Color(0.45, 1.0, 0.72)


func _is_valid_username(raw_name: String) -> bool:
	var cleaned := raw_name.strip_edges()
	if cleaned.length() < MIN_USERNAME_LEN or cleaned.length() > MAX_USERNAME_LEN:
		return false
	var regex := RegEx.new()
	regex.compile("^[A-Za-z0-9_\\-]+$")
	return regex.search(cleaned) != null


func _is_valid_email(raw_email: String) -> bool:
	var cleaned := raw_email.strip_edges()
	return cleaned.contains("@") and cleaned.contains(".") and cleaned.length() >= 5


func _base_url() -> String:
	return supabase_url.trim_suffix("/")


func _rest_headers(bearer_token: String = "", extra_headers: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var key := supabase_api_key.strip_edges()
	var token := bearer_token.strip_edges() if not bearer_token.strip_edges().is_empty() else key
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: %s" % key,
		"Authorization: Bearer %s" % token
	])
	for h: String in extra_headers:
		headers.append(h)
	return headers


func _reset_pending_flow() -> void:
	_pending_flow = ""
	_pending_username = ""
	_pending_username_norm = ""
	_pending_email = ""
	_pending_password = ""
	_pending_user_id = ""
	_pending_token = ""


func _reset_delete_flow() -> void:
	is_sending_delete_request = false

	if _delete_box != null:
		_delete_box.visible = false
	if _delete_reason_input != null:
		_delete_reason_input.text = ""
		_delete_reason_input.editable = true
	if _delete_hint_lbl != null:
		_delete_hint_lbl.text = _t("AUTH_DELETE_HINT_DEFAULT", "Bitte begründe deinen Löschwunsch ausführlich (mindestens ein bis zwei Sätze, min. %d Zeichen).") % MIN_REASON_LEN
	if _delete_submit_btn != null:
		_delete_submit_btn.disabled = false
		_delete_submit_btn.text = _t("AUTH_BTN_DELETE_SUBMIT", "Löschantrag absenden")
	if _delete_cancel_btn != null:
		_delete_cancel_btn.disabled = false
	if _delete_account_btn != null:
		_delete_account_btn.disabled = false
		_delete_account_btn.visible = is_logged_in()


func _finish_submitting(key: String = "", fallback: String = "", args: Array = [], is_error: bool = false) -> void:
	is_submitting = false
	if _submit_btn != null:
		_submit_btn.disabled = false
	if not key.is_empty() or not fallback.is_empty():
		_set_status(key, fallback, args, is_error)


func _finish_submitting_raw(msg: String, is_error: bool = false) -> void:
	is_submitting = false
	if _submit_btn != null:
		_submit_btn.disabled = false
	if not msg.is_empty():
		_set_raw_status(msg, is_error)


func _is_http_busy(req: HTTPRequest) -> bool:
	if req == null or not is_instance_valid(req):
		return true
	return req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED


func _on_submit_pressed() -> void:
	_spiele_klick()
	if is_submitting or is_sending_delete_request or _is_http_busy(_http):
		return

	var password := _password_input.text
	if password.length() < MIN_PASSWORD_LEN:
		_set_status("AUTH_ERR_PASSWORD_LEN", "Passwort muss mindestens %d Zeichen lang sein.", [MIN_PASSWORD_LEN], true)
		return

	_reset_pending_flow()
	is_submitting = true
	if _submit_btn != null:
		_submit_btn.disabled = true

	if is_register_mode:
		var username := _username_input.text.strip_edges()
		var email := _email_input.text.strip_edges().to_lower()

		if not _is_valid_username(username):
			_finish_submitting("AUTH_ERR_USERNAME_FORMAT", "Benutzername: %d–%d Zeichen (nur A–Z, 0–9, _, -).", [MIN_USERNAME_LEN, MAX_USERNAME_LEN], true)
			return
		if not _is_valid_email(email):
			_finish_submitting("AUTH_ERR_EMAIL_INVALID", "Bitte eine gültige E-Mail-Adresse eingeben.", [], true)
			return

		_pending_flow = "reg_check_unique"
		_pending_username = username
		_pending_username_norm = username.to_lower()
		_pending_email = email
		_pending_password = password
		_set_status("AUTH_STATUS_CHECKING_UNIQUE", "Prüfe Benutzername & E-Mail...")

		var q_user := _pending_username_norm.uri_encode()
		var q_email := _pending_email.uri_encode()
		var url := "%s/rest/v1/profiles?select=id,username,email&or=(username_normalized.eq.%s,email.eq.%s)&limit=1" % [_base_url(), q_user, q_email]
		var err := _http.request(url, _rest_headers(), HTTPClient.METHOD_GET)
		if err != OK:
			_reset_pending_flow()
			_finish_submitting("AUTH_ERR_NETWORK_CODE", "Netzwerkfehler beim Senden (%d).", [err], true)
	else:
		var email := _login_email_input.text.strip_edges().to_lower()
		if email.is_empty():
			_finish_submitting("AUTH_ERR_EMAIL_EMPTY", "Bitte E-Mail-Adresse eingeben.", [], true)
			return
		if not _is_valid_email(email):
			_finish_submitting("AUTH_ERR_EMAIL_INVALID", "Bitte eine gültige E-Mail-Adresse eingeben.", [], true)
			return

		_pending_flow = "login_password"
		_pending_email = email
		_pending_password = password
		_set_status("AUTH_STATUS_CONNECTING", "Verbinde mit Server...")
		_request_password_login(_pending_email, _pending_password)


func _request_password_login(email: String, password: String) -> void:
	var url := "%s/auth/v1/token?grant_type=password" % _base_url()
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: %s" % supabase_api_key.strip_edges()
	])
	var body := JSON.stringify({
		"email": email,
		"password": password
	})
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_reset_pending_flow()
		_finish_submitting("AUTH_ERR_NETWORK_CODE", "Netzwerkfehler beim Senden (%d).", [err], true)


func _request_signup(username: String, email: String, password: String) -> void:
	var url := "%s/auth/v1/signup" % _base_url()
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: %s" % supabase_api_key.strip_edges()
	])
	var body := JSON.stringify({
		"email": email,
		"password": password,
		"data": {
			"username": username
		}
	})
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_reset_pending_flow()
		_finish_submitting("AUTH_ERR_NETWORK_CODE", "Netzwerkfehler beim Senden (%d).", [err], true)


func _request_upsert_profile(user_id: String, username: String, email: String, token: String) -> void:
	var url := "%s/rest/v1/profiles?on_conflict=id" % _base_url()
	var headers := _rest_headers(token, PackedStringArray(["Prefer: resolution=merge-duplicates,return=representation"]))
	var body := JSON.stringify({
		"id": user_id,
		"username": username,
		"username_normalized": username.to_lower(),
		"email": email
	})
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_reset_pending_flow()
		_finish_submitting("AUTH_ERR_PROFILE_SAVE_CODE", "Profil konnte nicht gespeichert werden (%d).", [err], true)


func _request_fetch_profile_by_id(user_id: String, token: String) -> void:
	var q_id := user_id.uri_encode()
	var url := "%s/rest/v1/profiles?select=id,username,email&id=eq.%s&limit=1" % [_base_url(), q_id]
	var err := _http.request(url, _rest_headers(token), HTTPClient.METHOD_GET)
	if err != OK:
		_reset_pending_flow()
		_finish_submitting("AUTH_ERR_PROFILE_LOAD_CODE", "Profil konnte nicht geladen werden (%d).", [err], true)


func _on_auth_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_reset_pending_flow()
		_finish_submitting("AUTH_ERR_NO_CONNECTION_LOCAL", "Keine Serververbindung. Lokales Spielen bleibt aktiv.", [], true)
		return

	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	var rows: Array = parsed if parsed is Array else []

	match _pending_flow:
		"reg_check_unique":
			if response_code < 200 or response_code >= 300:
				var detail := str(data.get("message", data.get("msg", "")))
				_reset_pending_flow()
				var base_msg := _t("AUTH_ERR_CHECK_FAILED_CODE", "Prüfung fehlgeschlagen (%d)") % response_code
				_finish_submitting_raw(base_msg + (": " + detail if not detail.is_empty() else "."), true)
				return
			if not rows.is_empty():
				_reset_pending_flow()
				_finish_submitting("AUTH_ERR_USER_OR_EMAIL_TAKEN", "Benutzername oder E-Mail ist bereits vergeben.", [], true)
				return
			_pending_flow = "reg_signup"
			_set_status("AUTH_STATUS_CREATING_ACCOUNT", "Erstelle Account...")
			_request_signup(_pending_username, _pending_email, _pending_password)

		"reg_signup":
			if response_code < 200 or response_code >= 300:
				var err_msg := str(data.get("msg", data.get("message", _t("AUTH_ERR_SIGNUP_FAILED", "Registrierung fehlgeschlagen."))))
				_reset_pending_flow()
				_finish_submitting_raw(err_msg, true)
				return

			var token := str(data.get("access_token", "")).strip_edges()
			var user_obj: Dictionary = data.get("user", {}) if data.get("user") is Dictionary else {}
			var uid := str(user_obj.get("id", data.get("id", ""))).strip_edges()
			var signup_email := str(user_obj.get("email", _pending_email)).strip_edges().to_lower()
			if not signup_email.is_empty():
				_pending_email = signup_email

			if token.is_empty() or uid.is_empty():
				_reset_pending_flow()
				_finish_submitting("AUTH_MSG_CONFIRM_EMAIL", "Account erstellt! Bitte E-Mail bestätigen und dann anmelden.", [], false)
				return

			_pending_flow = "reg_save_profile"
			_pending_user_id = uid
			_pending_token = token
			_request_upsert_profile(uid, _pending_username, _pending_email, token)

		"reg_save_profile":
			if response_code < 200 or response_code >= 300:
				_reset_pending_flow()
				_finish_submitting("AUTH_ERR_USER_OR_EMAIL_TAKEN", "Benutzername oder E-Mail bereits vergeben.", [], true)
				return
			_complete_login_success(_pending_username, _pending_user_id, _pending_token, _pending_email)

		"login_password":
			if response_code < 200 or response_code >= 300:
				var err_msg := str(data.get("error_description", data.get("msg", _t("AUTH_ERR_LOGIN_FAILED", "Anmeldung fehlgeschlagen."))))
				_reset_pending_flow()
				_finish_submitting_raw(err_msg, true)
				return

			var token := str(data.get("access_token", "")).strip_edges()
			var user_obj: Dictionary = data.get("user", {}) if data.get("user") is Dictionary else {}
			var uid := str(user_obj.get("id", "")).strip_edges()
			var auth_email := str(user_obj.get("email", _pending_email)).strip_edges().to_lower()
			var meta: Dictionary = user_obj.get("user_metadata", {}) if user_obj.get("user_metadata") is Dictionary else {}
			var meta_name := str(meta.get("username", "")).strip_edges()

			if token.is_empty() or uid.is_empty():
				_reset_pending_flow()
				_finish_submitting("AUTH_ERR_INVALID_SERVER_RESPONSE", "Ungültige Login-Antwort vom Server.", [], true)
				return

			_pending_token = token
			_pending_user_id = uid
			if not auth_email.is_empty():
				_pending_email = auth_email
			if not meta_name.is_empty():
				_pending_username = meta_name

			_pending_flow = "login_fetch_profile"
			_request_fetch_profile_by_id(uid, token)

		"login_fetch_profile":
			var final_name := _pending_username.strip_edges()
			var final_email := _pending_email.strip_edges().to_lower()
			if response_code >= 200 and response_code < 300 and not rows.is_empty():
				var row: Dictionary = rows[0] if rows[0] is Dictionary else {}
				var db_name := str(row.get("username", "")).strip_edges()
				var db_email := str(row.get("email", "")).strip_edges().to_lower()
				if not db_name.is_empty():
					final_name = db_name
				if not db_email.is_empty():
					final_email = db_email
			if final_name.is_empty() and not final_email.is_empty():
				final_name = final_email.get_slice("@", 0)
			_complete_login_success(final_name, _pending_user_id, _pending_token, final_email)

		_:
			_reset_pending_flow()
			_finish_submitting("AUTH_ERR_UNKNOWN_FLOW", "Unbekannter Vorgang.", [], true)


func _complete_login_success(username: String, user_id: String, token: String, email: String = "") -> void:
	var clean_name := username.strip_edges()
	var clean_email := email.strip_edges().to_lower()
	if clean_email.is_empty() and not _pending_email.is_empty():
		clean_email = _pending_email.strip_edges().to_lower()
	if clean_name.is_empty() and not clean_email.is_empty():
		clean_name = clean_email.get_slice("@", 0)

	_reset_pending_flow()
	current_username = clean_name
	current_user_id = user_id
	current_email = clean_email
	current_token = token

	_finish_submitting()

	save_session(current_username, current_user_id, current_token, current_email)
	_apply_login_to_highscore_manager(current_username, current_user_id, current_token)
	_refresh_session_ui()

	_password_input.text = ""
	_set_status("AUTH_MSG_LOGIN_SUCCESS", "Erfolgreich angemeldet als %s!", [current_username], false)
	login_succeeded.emit(current_username, current_user_id)
	close_dialog()


func _on_delete_account_pressed() -> void:
	_spiele_klick()
	if not is_logged_in() or is_submitting or is_sending_delete_request:
		return

	_clear_status()
	if _delete_box != null:
		_delete_box.visible = true
	if _delete_account_btn != null:
		_delete_account_btn.visible = false
	if _delete_hint_lbl != null:
		_delete_hint_lbl.text = _t("AUTH_DELETE_HINT_OPEN", "Bitte schreibe mindestens ein bis zwei Sätze als Begründung (min. %d Zeichen), warum du deinen Account löschen möchtest.") % MIN_REASON_LEN
	if _delete_reason_input != null:
		_delete_reason_input.text = ""
		_delete_reason_input.editable = true
		_delete_reason_input.grab_focus()


func _on_delete_cancel_pressed() -> void:
	_spiele_klick()
	if is_sending_delete_request:
		return
	_reset_delete_flow()
	_clear_status()


func _on_submit_delete_request_pressed() -> void:
	_spiele_klick()
	if not is_logged_in() or is_sending_delete_request or _is_http_busy(_delete_http):
		return

	var reason := _delete_reason_input.text.strip_edges() if _delete_reason_input != null else ""
	if reason.length() < MIN_REASON_LEN:
		_set_status("AUTH_ERR_DELETE_REASON_LEN", "Bitte schreibe mindestens ein bis zwei Sätze als Begründung (mindestens %d Zeichen).", [MIN_REASON_LEN], true)
		return

	var email_to_use := current_email.strip_edges().to_lower()
	if email_to_use.is_empty():
		email_to_use = current_username.strip_edges()

	is_sending_delete_request = true
	_set_delete_buttons_disabled(true)
	_set_status("AUTH_STATUS_SENDING_DELETE", "Löschantrag mit Begründung wird gesendet...")

	var url := "%s/rest/v1/account_deletion_requests" % _base_url()
	var headers := _rest_headers(current_token, PackedStringArray(["Prefer: return=minimal"]))
	var payload := JSON.stringify({
		"user_id": current_user_id,
		"email": email_to_use,
		"reason": reason,
		"status": "pending"
	})

	var err := _delete_http.request(url, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		is_sending_delete_request = false
		_set_delete_buttons_disabled(false)
		_set_status("AUTH_ERR_DELETE_NETWORK_CODE", "Netzwerkfehler beim Senden des Löschantrags (%d).", [err], true)


func _set_delete_buttons_disabled(disabled: bool) -> void:
	if _delete_submit_btn != null:
		_delete_submit_btn.disabled = disabled
	if _delete_cancel_btn != null:
		_delete_cancel_btn.disabled = disabled
	if _delete_reason_input != null:
		_delete_reason_input.editable = not disabled
	if _logout_btn != null:
		_logout_btn.disabled = disabled
	if _submit_btn != null:
		_submit_btn.disabled = disabled


func _on_delete_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	is_sending_delete_request = false
	_set_delete_buttons_disabled(false)

	if result != HTTPRequest.RESULT_SUCCESS:
		_set_status("AUTH_ERR_DELETE_NO_CONNECTION", "Keine Serververbindung beim Senden des Löschantrags.", [], true)
		return

	if response_code >= 200 and response_code < 300:
		if _delete_reason_input != null:
			_delete_reason_input.text = ""
		if _delete_box != null:
			_delete_box.visible = false
		if _delete_account_btn != null and is_logged_in():
			_delete_account_btn.visible = true
		_set_status("AUTH_MSG_DELETE_SENT", "Dein Löschantrag inklusive Begründung wurde gesendet und wird geprüft.", [], false)
	else:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		var data: Dictionary = parsed if parsed is Dictionary else {}
		var err_msg := str(data.get("message", data.get("msg", ""))).strip_edges()
		if not err_msg.is_empty():
			_set_raw_status(err_msg, true)
		else:
			_set_status("AUTH_ERR_DELETE_FAILED_CODE", "Löschantrag fehlgeschlagen (%d).", [response_code], true)


func _apply_login_to_highscore_manager(username: String, user_id: String, token: String) -> void:
	if not has_node("/root/HighscoreManager"):
		return
	var hm := get_node("/root/HighscoreManager")
	if hm.has_method("on_online_login"):
		hm.call("on_online_login", username, user_id, token)


func _clear_login_on_highscore_manager() -> void:
	if not has_node("/root/HighscoreManager"):
		return
	var hm := get_node("/root/HighscoreManager")
	if hm.has_method("on_online_logout"):
		hm.call("on_online_logout")
	else:
		if "auth_token" in hm:
			hm.set("auth_token", "")
		if "is_logged_in" in hm:
			hm.set("is_logged_in", false)


func _preserve_persistent_music_for_scene_change() -> void:
	var player := get_tree().root.find_child(PERSISTENT_MUSIC_NODE_NAME, false, false)
	if player != null and player.get_parent() != get_tree().root:
		var old_parent := player.get_parent()
		if old_parent != null:
			old_parent.remove_child(player)
		get_tree().root.add_child(player)


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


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


func _spiele_klick() -> void:
	var s_vol := _sfx_vol_0_100()
	if not is_inside_tree() or s_vol <= 0 or not is_instance_valid(_klick_spieler):
		return
	_klick_spieler.volume_db = _vol_zu_db(s_vol, 0.45)
	if _klick_spieler.stream == null and _klick_stream != null:
		_klick_spieler.stream = _klick_stream
	_klick_spieler.stop()
	_klick_spieler.play()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(390, 0)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_title_lbl)

	_session_info_lbl = Label.new()
	_session_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_session_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_session_info_lbl)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 10)
	vbox.add_child(tabs_row)

	_tab_login_btn = Button.new()
	_tab_login_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_login_btn.pressed.connect(_set_mode.bind(false))
	tabs_row.add_child(_tab_login_btn)

	_tab_register_btn = Button.new()
	_tab_register_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_register_btn.pressed.connect(_set_mode.bind(true))
	tabs_row.add_child(_tab_register_btn)

	_login_email_input = LineEdit.new()
	_login_email_input.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_login_email_input)

	_username_input = LineEdit.new()
	_username_input.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_username_input)

	_email_input = LineEdit.new()
	_email_input.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_email_input)

	_password_input = LineEdit.new()
	_password_input.secret = true
	_password_input.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_password_input)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_lbl)

	_submit_btn = Button.new()
	_submit_btn.custom_minimum_size = Vector2(0, 48)
	_submit_btn.pressed.connect(_on_submit_pressed)
	vbox.add_child(_submit_btn)

	_logout_btn = Button.new()
	_logout_btn.custom_minimum_size = Vector2(0, 42)
	_logout_btn.visible = false
	_logout_btn.pressed.connect(logout)
	vbox.add_child(_logout_btn)

	_delete_account_btn = Button.new()
	_delete_account_btn.custom_minimum_size = Vector2(0, 42)
	_delete_account_btn.visible = false
	_delete_account_btn.modulate = Color(1.0, 0.55, 0.55)
	_delete_account_btn.pressed.connect(_on_delete_account_pressed)
	vbox.add_child(_delete_account_btn)

	_delete_box = VBoxContainer.new()
	_delete_box.add_theme_constant_override("separation", 8)
	_delete_box.visible = false
	vbox.add_child(_delete_box)

	_delete_hint_lbl = Label.new()
	_delete_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delete_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_delete_box.add_child(_delete_hint_lbl)

	_delete_reason_input = TextEdit.new()
	_delete_reason_input.custom_minimum_size = Vector2(0, 110)
	_delete_reason_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_delete_box.add_child(_delete_reason_input)

	_delete_submit_btn = Button.new()
	_delete_submit_btn.custom_minimum_size = Vector2(0, 44)
	_delete_submit_btn.modulate = Color(1.0, 0.42, 0.42)
	_delete_submit_btn.pressed.connect(_on_submit_delete_request_pressed)
	_delete_box.add_child(_delete_submit_btn)

	_delete_cancel_btn = Button.new()
	_delete_cancel_btn.custom_minimum_size = Vector2(0, 38)
	_delete_cancel_btn.pressed.connect(_on_delete_cancel_pressed)
	_delete_box.add_child(_delete_cancel_btn)

	_cancel_btn = Button.new()
	_cancel_btn.custom_minimum_size = Vector2(0, 42)
	_cancel_btn.pressed.connect(close_dialog)
	vbox.add_child(_cancel_btn)

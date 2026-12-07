extends Node2D

@onready var tank = $Tank

const GAME_KEY := "tank_arena"
const MAX_HP_BONUS := 5
const FLACHLAND_SZENE_PFAD := ""

const COL_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_GRID := Color(0.24, 0.88, 0.98, 0.09)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.65)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_HIT := Color(1.0, 0.26, 0.45, 1.0)
const COL_HEAL := Color(0.22, 0.92, 0.58, 1.0)
const COL_SHIELD := Color(0.28, 0.78, 1.0, 1.0)
const COL_OBSTACLE := Color(0.14, 0.20, 0.30, 0.95)
const COL_OBSTACLE_CORE := Color(0.09, 0.13, 0.20, 0.90)
const HINDERNIS_HOEHE: float = 0.55

const ARENEN := [
	{
		"name_key": "ARENA_DESERT",
		"name": "Wüste",
		"bg": Color(0.22, 0.15, 0.07, 1.0),
		"grid": Color(0.98, 0.76, 0.36, 0.11),
		"border": Color(0.96, 0.68, 0.24, 0.72),
		"obstacle": Color(0.45, 0.29, 0.13, 0.96),
		"obstacle_core": Color(0.32, 0.20, 0.09, 0.92),
	},
	{
		"name_key": "ARENA_SNOW",
		"name": "Schneefeld",
		"bg": Color(0.12, 0.18, 0.25, 1.0),
		"grid": Color(0.72, 0.92, 1.0, 0.14),
		"border": Color(0.62, 0.88, 1.0, 0.75),
		"obstacle": Color(0.30, 0.44, 0.58, 0.95),
		"obstacle_core": Color(0.20, 0.31, 0.43, 0.90),
	},
	{
		"name_key": "ARENA_CYBER",
		"name": "Cyber-Grid",
		"bg": Color(0.05, 0.06, 0.10, 1.0),
		"grid": Color(0.24, 0.88, 0.98, 0.09),
		"border": Color(0.24, 0.88, 0.98, 0.65),
		"obstacle": Color(0.14, 0.20, 0.30, 0.95),
		"obstacle_core": Color(0.09, 0.13, 0.20, 0.90),
	},
	{
		"name_key": "ARENA_VOLCANO",
		"name": "Vulkan",
		"bg": Color(0.11, 0.05, 0.06, 1.0),
		"grid": Color(1.0, 0.38, 0.18, 0.10),
		"border": Color(1.0, 0.36, 0.18, 0.70),
		"obstacle": Color(0.26, 0.11, 0.11, 0.96),
		"obstacle_core": Color(0.17, 0.07, 0.07, 0.92),
	},
	{
		"name_key": "ARENA_OUTER_RING",
		"name": "Außenring",
		"bg": Color(0.06, 0.11, 0.12, 1.0),
		"grid": Color(0.28, 0.95, 0.72, 0.10),
		"border": Color(0.28, 0.95, 0.72, 0.68),
		"obstacle": Color(0.14, 0.26, 0.24, 0.95),
		"obstacle_core": Color(0.09, 0.18, 0.17, 0.90),
	},
]

const MODUS_KEYS := [
	"spielmodus", "modus", "game_mode", "mode", "gegner_typ", "opponent_type",
	"multiplayer_mode", "ist_freund_modus", "is_friend_mode", "ist_gegen_freund",
	"gegen_freund", "freund_modus", "friend_mode", "zwei_spieler", "two_player",
	"lokal_zwei_spieler", "local_two_player", "p2_aktiv", "spieler_2_aktiv", "lokal_freund",
]

var ui := CanvasLayer.new()
var hud_panel := PanelContainer.new()
var feuer_knopf := _MetallKnopf.new()
var ult_knopf := _MetallKnopf.new()
var ult_balken := ProgressBar.new()
var info := Label.new()
var wellen_banner: Label = null
var game_over_label: Label = null
var revive_knopf: Button = null
var _revive_laedt: bool = false

var freund_modus: bool = false
var _modus_manuell_gesetzt: bool = false
var _freund_gespawnt: bool = false
var _flachland_instanz: Node = null

# Bewegungs-Joystick unten links
var stick_finger: int = -1
var stick_mitte := Vector2.ZERO
var stick_radius: float = 78.0
var stick_vektor := Vector2.ZERO
const STICK_TOTZONE: float = 0.20
const STICK_KURVE: float = 1.35
const ARENA_MAX_SPIELER_TEMPO: float = 75.0

# Unabhängiges Zielen
var aim_finger: int = -1
var aim_anker := Vector2.ZERO
var aim_zieht: bool = false

# Direktes Zielen & Dauerfeuer auf FEUER & ULT
var feuer_finger: int = -1
var feuer_anker := Vector2.ZERO
var feuer_zieht: bool = false
var feuer_halte_cooldown: float = 0.0

var ult_finger: int = -1
var ult_anker := Vector2.ZERO
var ult_zieht: bool = false
var ult_scharf: bool = false

var ziel_aktiv_finger: int = -1
var ziel_richtung := Vector2.UP
var ziel_bogen_hoehe: float = 0.0
var ziel_fixiert: bool = false

# Ult lädt sich ausschließlich durch Gegner-Treffer auf
var arena_ult_ladung: float = 0.0
var arena_ult_max: float = 100.0
const ULT_LADUNG_PRO_TREFFER: float = 12.5

var arena_index: int = 0
var stufe: int = 1
var welle: int = 1
var kills_in_welle: int = 0
var kills_fuer_naechste_welle: int = 5
var wellen_banner_timer: float = 0.0
var kill_streak: int = 0
var schild_timer: float = 0.0

var gegner_liste: Array = []
var hindernisse: Array[Rect2] = []
var pickups: Array[Dictionary] = []
var pickup_timer: float = 4.5
var respawn_zeit: float = 0.2
var abfrage_zeit: float = 0.0
var vorbei: bool = false

var hintergrund_node: _ArenaHintergrund
var effekte_node: _ArenaEffekte
var steuerung_node: _SteuerungOverlay
var zeit_anim: float = 0.0
var shake_timer: float = 0.0
var shake_staerke: float = 0.0
var effekte: Array[Dictionary] = []

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _sfx_cache: Dictionary = {}

const G_TEMPO = [78.0, 106.0, 136.0]
const G_DREH = [1.8, 2.5, 3.3]
const G_PAUSE = [3.6, 2.8, 2.1]
const G_STREUUNG = [0.24, 0.13, 0.06]
const G_LEBEN = [2, 3, 4]
const G_KUGEL = [255.0, 315.0, 380.0]
const G_ANZAHL = [1, 2, 3]
const STUFEN = ["Leicht", "Normal", "Schwer"]
const STUFEN_KEYS = ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]

func _ready():
	randomize()
	freund_modus = _erkenne_freund_modus()
	_setup_audio()
	_connect_overlay_audio()
	_connect_overlay_language()

	hintergrund_node = _ArenaHintergrund.new()
	hintergrund_node.arena = self
	hintergrund_node.z_index = -100
	add_child(hintergrund_node)

	effekte_node = _ArenaEffekte.new()
	effekte_node.arena = self
	effekte_node.z_index = 50
	add_child(effekte_node)

	add_child(ui)
	var gr: Vector2 = get_viewport_rect().size
	arena_index = randi() % ARENEN.size()
	_setup_joystick_links(gr)
	_erstelle_hindernisse(gr)
	_setup_hud_panel()

	feuer_knopf.position = Vector2(gr.x - 185, gr.y - 185)
	feuer_knopf.size = Vector2(150, 150)
	feuer_knopf.label_text = _t("TANK_BTN_FIRE", "FEUER")
	feuer_knopf.basis_farbe = Color("#a82822")
	feuer_knopf.akzent_farbe = Color("#ff6b57")
	feuer_knopf.rund_modus = true
	feuer_knopf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(feuer_knopf)

	ult_knopf.position = Vector2(gr.x - 325, gr.y - 155)
	ult_knopf.size = Vector2(118, 118)
	ult_knopf.label_text = _t("TANK_BTN_ULT", "ULT")
	ult_knopf.basis_farbe = Color("#5b258a")
	ult_knopf.akzent_farbe = Color("#c07cff")
	ult_knopf.rund_modus = true
	ult_knopf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(ult_knopf)

	steuerung_node = _SteuerungOverlay.new()
	steuerung_node.arena = self
	steuerung_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steuerung_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(steuerung_node)

	if is_instance_valid(tank):
		if not tank.is_in_group("panzer"):
			tank.add_to_group("panzer")
		if "team" in tank:
			tank.team = 0
		if "max_leben" in tank:
			tank.max_leben = maxi(5, int(tank.max_leben))
		if "leben" in tank:
			tank.leben = 5
		if "ult_max" in tank and float(tank.ult_max) > 0.0:
			arena_ult_max = float(tank.ult_max)
		arena_ult_ladung = 0.0
		_sync_ult_to_tank()
		if "fahr_finger" in tank:
			tank.fahr_finger = -1
		if "ziel" in tank:
			tank.ziel = tank.global_position
		ziel_richtung = Vector2.UP.rotated(tank.rotation)
		if tank.has_signal("gestorben") and not tank.gestorben.is_connected(_game_over):
			tank.gestorben.connect(_game_over)
		if tank.has_signal("getroffen") and not tank.getroffen.is_connected(_on_tank_getroffen):
			tank.getroffen.connect(_on_tank_getroffen)

	if is_instance_valid(ult_balken):
		ult_balken.max_value = arena_ult_max
		ult_balken.value = arena_ult_ladung

	var s: Variant = _finde_stufe(get_tree().root)
	if s == null:
		print("Schwierigkeit nicht gefunden - Normal")
	else:
		stufe = int(s)
		print("Schwierigkeit gefunden: ", _stufe_name(stufe))

	_spawn_pickup(gr)
	if freund_modus:
		_gegner_spawnen()
		_freund_gespawnt = true
	else:
		_fuellen_auf_wellen_anzahl()
		_zeige_wellen_banner(1)

	_flachland_mit_modus_versorgen()
	_sync_music()
	refresh_translations()


func _ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func _kann_revive_anbieten() -> bool:
	if not vorbei:
		return false
	var ads: Node = _ads_manager()
	if ads == null or not ads.has_method("can_show_revive_ad"):
		return false
	return bool(ads.call("can_show_revive_ad", true))


func _aktualisiere_revive_button() -> void:
	if not _kann_revive_anbieten():
		if is_instance_valid(revive_knopf):
			revive_knopf.queue_free()
			revive_knopf = null
		return

	var gr: Vector2 = get_viewport_rect().size
	if not is_instance_valid(revive_knopf):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(300, 48)
		btn.size = Vector2(300, 48)
		btn.position = Vector2((gr.x - 300.0) * 0.5, gr.y * 0.5 + 32.0)
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_starte_revive_werbung)
		revive_knopf = btn
		ui.add_child(revive_knopf)

	var ads: Node = _ads_manager()
	var rem: int = int(ads.call("get_remaining_revives")) if (ads != null and ads.has_method("get_remaining_revives")) else 3
	revive_knopf.text = _t("REVIVE_LOADING", "Werbung lädt...") if _revive_laedt else (_format_template(_t("REVIVE_BTN", "Revive (%d)"), "Revive (%d)", [rem]))
	revive_knopf.disabled = _revive_laedt


func _starte_revive_werbung() -> void:
	if _revive_laedt or not _kann_revive_anbieten():
		return
	var ads: Node = _ads_manager()
	if ads == null or not ads.has_method("request_revive_ad"):
		return

	_revive_laedt = true
	_aktualisiere_revive_button()

	ads.call("request_revive_ad", true)
	var rewarded: bool = false
	if ads.has_signal("rewarded_finished"):
		rewarded = bool(await ads.rewarded_finished)

	_revive_laedt = false
	if rewarded and vorbei:
		on_revive()
	else:
		_aktualisiere_revive_button()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false

	vorbei = false
	_revive_laedt = false
	stick_finger = -1
	stick_vektor = Vector2.ZERO
	aim_finger = -1
	aim_zieht = false
	feuer_finger = -1
	feuer_zieht = false
	feuer_halte_cooldown = 0.0
	ult_finger = -1
	ult_zieht = false
	ult_scharf = false
	feuer_knopf.gedrueckt = false
	ult_knopf.gedrueckt = false

	if is_instance_valid(game_over_label):
		game_over_label.queue_free()
		game_over_label = null
	if is_instance_valid(revive_knopf):
		revive_knopf.queue_free()
		revive_knopf = null

	if is_instance_valid(tank):
		var max_hp: int = int(tank.max_leben) if "max_leben" in tank else MAX_HP_BONUS
		if "leben" in tank:
			tank.leben = mini(max_hp, 5)
		if "fahr_finger" in tank:
			tank.fahr_finger = -1
		if "ziel" in tank:
			tank.ziel = tank.global_position
		tank.global_position = _schiebe_aus_hindernissen(tank.global_position, 22.0)
		tank.visible = true
		tank.set_physics_process(true)
		spawn_effekt(tank.global_position, COL_HEAL, 0.35, 22.0)

	schild_timer = maxf(schild_timer, 1.5)
	respawn_zeit = maxf(respawn_zeit, 0.35)
	for g in gegner_liste:
		if is_instance_valid(g):
			g.set_physics_process(true)

	_play_sfx("ult", 1.02, 1.14)
	_sync_music()
	_aktualisiere_hud_texte()


func _sync_ult_to_tank() -> void:
	arena_ult_ladung = clampf(arena_ult_ladung, 0.0, arena_ult_max)
	if is_instance_valid(tank) and "ult_ladung" in tank:
		tank.ult_ladung = arena_ult_ladung
	if is_instance_valid(ult_balken):
		ult_balken.max_value = arena_ult_max
		ult_balken.value = arena_ult_ladung


func _add_arena_ult(amount: float) -> void:
	if amount <= 0.0:
		return
	arena_ult_ladung = clampf(arena_ult_ladung + amount, 0.0, arena_ult_max)
	_sync_ult_to_tank()


# ===================== MODUS: GEGEN BOT VS. GEGEN FREUND (LOKAL 2P) + FLACHLAND =====================
func _sammle_flachland_nodes(n: Node, out: Array[Node]) -> void:
	if n == null or n == self:
		return
	if "local_two_player" in n or "zwei_spieler" in n or "gegen_freund" in n or "freund_modus" in n or n.has_method("setze_modus") or n.has_method("set_two_player"):
		out.append(n)
	for c in n.get_children():
		_sammle_flachland_nodes(c, out)


func _flachland_mit_modus_versorgen() -> void:
	var targets: Array[Node] = []
	var p: Node = get_parent()
	while p != null:
		if p != self and ("local_two_player" in p or "zwei_spieler" in p or "gegen_freund" in p or "freund_modus" in p or p.has_method("setze_modus") or p.has_method("set_two_player")):
			targets.append(p)
		p = p.get_parent()
	if get_tree() != null and get_tree().root != null:
		_sammle_flachland_nodes(get_tree().root, targets)

	if targets.is_empty() and not FLACHLAND_SZENE_PFAD.is_empty() and ResourceLoader.exists(FLACHLAND_SZENE_PFAD):
		if not is_instance_valid(_flachland_instanz):
			var packed := ResourceLoader.load(FLACHLAND_SZENE_PFAD)
			if packed is PackedScene:
				_flachland_instanz = (packed as PackedScene).instantiate()
				add_child(_flachland_instanz)
		if is_instance_valid(_flachland_instanz):
			targets.append(_flachland_instanz)

	for t in targets:
		if not is_instance_valid(t):
			continue
		if t.has_method("setze_modus"):
			t.call("setze_modus", freund_modus)
		if t.has_method("set_two_player"):
			t.call("set_two_player", freund_modus)
		if "local_two_player" in t:
			t.set("local_two_player", freund_modus)
		if "zwei_spieler" in t:
			t.set("zwei_spieler", freund_modus)
		if "gegen_freund" in t:
			t.set("gegen_freund", freund_modus)
		if "freund_modus" in t:
			t.set("freund_modus", freund_modus)
		if "ist_freund_modus" in t:
			t.set("ist_freund_modus", freund_modus)


func setze_modus(gegen_freund: bool) -> void:
	_modus_manuell_gesetzt = true
	if freund_modus == gegen_freund and not gegner_liste.is_empty():
		_flachland_mit_modus_versorgen()
		return
	freund_modus = gegen_freund
	_freund_gespawnt = false
	for g in gegner_liste:
		if is_instance_valid(g):
			g.queue_free()
	gegner_liste.clear()
	if freund_modus and is_instance_valid(wellen_banner):
		wellen_banner.queue_free()
		wellen_banner = null
		wellen_banner_timer = 0.0
	respawn_zeit = 0.2
	if freund_modus:
		_gegner_spawnen()
		_freund_gespawnt = true
	else:
		_fuellen_auf_wellen_anzahl()
		_zeige_wellen_banner(welle)
	_flachland_mit_modus_versorgen()
	_aktualisiere_hud_texte()
	print("[MAIN] Modus -> ", "LOKAL 2P (FREUND)" if freund_modus else "BOT")


func set_two_player(enabled: bool) -> void:
	setze_modus(enabled)


func _lese_modus_aus_node(n: Node) -> Variant:
	if n == null or n == self:
		return null
	for k in MODUS_KEYS:
		if k in n:
			var parsed: Variant = _deute_modus_wert(n.get(k))
			if parsed != null:
				return parsed
	return null


func _erkenne_freund_modus() -> bool:
	var p: Node = get_parent()
	while p != null:
		var v: Variant = _lese_modus_aus_node(p)
		if v != null:
			return bool(v)
		p = p.get_parent()

	var baum: Variant = _suche_modus_in_baum(get_tree().root, 0)
	if baum != null:
		return bool(baum)

	return freund_modus


func _suche_modus_in_baum(n: Node, tiefe: int) -> Variant:
	if n == null or n == self:
		return null
	var v: Variant = _lese_modus_aus_node(n)
	if v != null:
		return v
	if tiefe < 5:
		for c in n.get_children():
			var sub: Variant = _suche_modus_in_baum(c, tiefe + 1)
			if sub != null:
				return sub
	return null


func _deute_modus_wert(v: Variant) -> Variant:
	if v == null:
		return null
	if v is bool:
		return v
	if v is int or v is float:
		if int(v) == 1:
			return false
		if int(v) == 2:
			return true
		return null
	if v is String:
		var t: String = str(v).strip_edges().to_lower()
		if t.is_empty():
			return null
		for freund_wort in ["freund", "friend", "lokal", "local", "multiplayer", "2p", "two", "spieler 2", "spieler2", "p2", "pvp", "co-op", "coop"]:
			if t.find(freund_wort) != -1 and t.find("bot") == -1:
				return true
		for bot_wort in ["bot", "ai", "ki", "single", "1p", "solo", "gegner"]:
			if t.find(bot_wort) != -1:
				return false
	return null


func _setup_hud_panel():
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.04, 0.06, 0.11, 0.80)
	panel_sb.border_color = COL_BORDER
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(8)
	panel_sb.content_margin_left = 12
	panel_sb.content_margin_right = 12
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 10

	hud_panel.position = Vector2(16, 16)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_theme_stylebox_override("panel", panel_sb)
	ui.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(vbox)

	ult_balken.custom_minimum_size = Vector2(310, 20)
	ult_balken.max_value = arena_ult_max
	ult_balken.show_percentage = false
	ult_balken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_ult_balken()
	vbox.add_child(ult_balken)

	info.add_theme_font_size_override("font_size", 19)
	info.add_theme_color_override("font_color", COL_TEXT)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(info)


func _zeige_wellen_banner(nr: int):
	if freund_modus:
		return
	welle = nr
	wellen_banner_timer = 1.8
	if is_instance_valid(wellen_banner):
		wellen_banner.queue_free()
	var gr: Vector2 = get_viewport_rect().size
	var lbl := Label.new()
	lbl.text = _format_template(_t("TANK_WAVE_BANNER", "WELLE %d"), "WELLE %d", [nr])
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", COL_ACCENT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size = Vector2(gr.x, 54)
	lbl.position = Vector2(0, gr.y * 0.16)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wellen_banner = lbl
	ui.add_child(lbl)


# ===================== ÜBERSETZUNG & GAMEOVERLAY =====================
func _t(key: String, fallback: String) -> String:
	var out: String = tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _get_placeholder_types(text: String) -> Array[String]:
	var types: Array[String] = []
	var i: int = 0
	while i < text.length() - 1:
		if text[i] == "%":
			if text[i + 1] == "%":
				i += 2
				continue
			types.append(text.substr(i + 1, 1))
			i += 2
			continue
		i += 1
	return types


func _format_template(tpl: String, fallback_tpl: String, args: Array) -> String:
	var candidate: String = tpl
	var p_types: Array[String] = _get_placeholder_types(candidate)
	var valid: bool = not candidate.is_empty() and p_types.size() == args.size()
	if valid:
		for idx in range(args.size()):
			var spec: String = p_types[idx]
			var val: Variant = args[idx]
			var is_num: bool = val is int or val is float
			if spec == "d" and not (val is int):
				valid = false
				break
			if spec == "f" and not is_num:
				valid = false
				break
			if spec == "s" and is_num:
				valid = false
				break
	if not valid:
		candidate = fallback_tpl
	return candidate % args


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _record_overlay_score(val: int) -> void:
	if val <= 0:
		return
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_method("record_score"):
		overlay.call("record_score", val, -1, GAME_KEY)


func _connect_overlay_language() -> void:
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_overlay_language_changed):
			overlay.language_changed.connect(_on_overlay_language_changed)


func _on_overlay_language_changed(_locale_code: String) -> void:
	refresh_translations()


func _arena_name(daten: Dictionary) -> String:
	var nkey: String = str(daten.get("name_key", ""))
	var nfb: String = str(daten.get("name", "Arena"))
	return _t(nkey, nfb) if not nkey.is_empty() else nfb


func _stufe_name(idx: int) -> String:
	var c: int = clampi(idx, 0, STUFEN.size() - 1)
	return _t(STUFEN_KEYS[c], STUFEN[c])


func _aktualisiere_hud_texte():
	var ult_bereit: bool = arena_ult_ladung >= arena_ult_max
	ult_knopf.hervorgehoben = ult_bereit or ult_scharf or ult_zieht
	ult_knopf.label_text = _t("TANK_BTN_ULT_ARMED", "ULT!") if ult_scharf else _t("TANK_BTN_ULT", "ULT")
	ult_knopf.modulate = Color(1, 1, 1, 1.0 if (ult_bereit or ult_scharf or ult_zieht) else 0.65)
	ult_knopf.queue_redraw()

	feuer_knopf.label_text = _t("TANK_BTN_FIRE", "FEUER")
	feuer_knopf.queue_redraw()

	var arena_name: String = _arena_name(_aktuelle_arena_daten())
	var modus_text: String = _t("TANK_MODE_ULT_CLICK", "ULT KLICK") if ult_scharf else _t("TANK_MODE_FLAT", "FLACH")
	var schild_text: String = ("  |  " + _format_template(_t("TANK_SHIELD_TAG", "SCHILD %.1fs"), "SCHILD %.1fs", [schild_timer])) if schild_timer > 0.0 else ""
	var streak_text: String = ("  |  %dx" % kill_streak) if kill_streak >= 2 else ""
	var gegner_label: String = _t("TANK_VS_FRIEND", "LOKAL 2P") if freund_modus else _format_template(_t("TANK_WAVE_SHORT", "Welle %d"), "Welle %d", [welle])
	var fallback_tpl: String = "Leben %d  •  Punkte %d  •  %s  •  %s (%s) [%s]%s%s"
	var hud_tpl: String = _t("TANK_HUD_INFO_EXT", fallback_tpl)
	var hp_val: int = maxi(int(tank.leben), 0) if (is_instance_valid(tank) and "leben" in tank) else 5
	var pts_val: int = int(tank.punkte) if (is_instance_valid(tank) and "punkte" in tank) else 0
	info.text = _format_template(hud_tpl, fallback_tpl, [hp_val, pts_val, gegner_label, arena_name, _stufe_name(stufe), modus_text, streak_text, schild_text])

	if is_instance_valid(game_over_label):
		game_over_label.text = _t("TANK_GAME_OVER", "GAME OVER\nPause-Menü → Spiel neustarten")
	_aktualisiere_revive_button()


func refresh_translations():
	_aktualisiere_hud_texte()
	if steuerung_node != null:
		steuerung_node.queue_redraw()
	if hintergrund_node != null:
		hintergrund_node.queue_redraw()


# ===================== AUDIO & GAMEOVERLAY =====================
func _connect_overlay_audio() -> void:
	var overlay: Node = _get_overlay()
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
	var overlay: Node = _get_overlay()
	if overlay != null:
		if "sound" in overlay and not bool(overlay.sound):
			return 0
		if "music_volume" in overlay:
			return clampi(int(overlay.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var overlay: Node = _get_overlay()
	if overlay != null:
		if "sound" in overlay and not bool(overlay.sound):
			return 0
		if "sfx_volume" in overlay:
			return clampi(int(overlay.sfx_volume), 0, 100)
	return 80


func _vol_to_db(vol: int, base_scale: float) -> float:
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_method("volume_to_db"):
		return float(overlay.volume_to_db(vol, base_scale))
	var clamped: int = clampi(vol, 0, 100)
	if clamped <= 0 or base_scale <= 0.0:
		return -80.0
	var linear: float = (float(clamped) / 100.0) * base_scale
	return linear_to_db(maxf(linear, 0.0001))


func _apply_volumes() -> void:
	var m_vol: int = _music_vol_0_100()
	var s_vol: int = _sfx_vol_0_100()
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

	for n in ["shoot", "ult", "hit", "boom"]:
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
	var mix_rate: int = 22050
	var dur: float = 0.14
	var f0: float = 340.0
	var f1: float = 110.0
	var amp: float = 0.28
	var wave: String = "tri"
	match n:
		"shoot":
			dur = 0.09; f0 = 420.0; f1 = 135.0; wave = "tri"; amp = 0.26
		"ult":
			dur = 0.26; f0 = 260.0; f1 = 840.0; wave = "sine"; amp = 0.34
		"hit":
			dur = 0.14; f0 = 587.33; f1 = 880.0; wave = "sine"; amp = 0.30
		"boom":
			dur = 0.24; f0 = 160.0; f1 = 48.0; wave = "tri"; amp = 0.35

	var samples: int = maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase: float = 0.0

	for i in samples:
		var prog: float = float(i) / float(samples)
		var freq: float = lerpf(f0, f1, prog)
		if n == "hit":
			freq = 587.33 if prog < 0.45 else 880.0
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


func _build_music_loop() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var bpm: float = 120.0
	var beat_dur: float = 60.0 / bpm
	var beats: int = 16
	var total_dur: float = beat_dur * float(beats)
	var samples: int = maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_notes := [110.0, 110.0, 130.81, 146.83, 164.81, 146.83, 130.81, 110.0]
	var arp_notes := [440.0, 523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 493.88]

	var p_bass: float = 0.0
	var p_arp: float = 0.0
	var p_pad1: float = 0.0
	var p_pad2: float = 0.0

	for i in samples:
		var t: float = float(i) / float(mix_rate)
		var beat_pos: float = t / beat_dur
		var step_idx: int = int(beat_pos * 2.0) % 8
		var step_frac: float = fposmod(beat_pos * 2.0, 1.0)

		p_bass += TAU * float(bass_notes[step_idx]) / float(mix_rate)
		p_arp += TAU * float(arp_notes[step_idx]) / float(mix_rate)
		p_pad1 += TAU * 220.0 / float(mix_rate)
		p_pad2 += TAU * 329.63 / float(mix_rate)

		var env_step: float = 1.0 - step_frac * 0.72
		var pad: float = (sin(p_pad1) * 0.65 + sin(p_pad2) * 0.45) * 0.065
		var bass: float = sin(p_bass) * env_step * 0.12
		var arp: float = sin(p_arp) * env_step * 0.075

		var mix: float = clampf(pad + bass + arp, -0.85, 0.85)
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


# ===================== ARENA, PICKUPS & SPIELLOGIK =====================
func _aktuelle_arena_daten() -> Dictionary:
	return ARENEN[clampi(arena_index, 0, ARENEN.size() - 1)]

func _setup_joystick_links(gr: Vector2):
	var faktor: float = clampf(gr.x / 800.0, 0.9, 1.2)
	stick_radius = 78.0 * faktor
	stick_mitte = Vector2(stick_radius + 36.0, gr.y - stick_radius - 36.0)

func _erstelle_hindernisse(gr: Vector2):
	hindernisse.clear()
	var cx: float = gr.x * 0.5
	var cy: float = gr.y * 0.5
	var versatz_x: float = randf_range(-28.0, 28.0)
	var versatz_y: float = randf_range(-22.0, 22.0)
	var kandidaten: Array[Rect2] = []

	match arena_index:
		0:
			kandidaten = [
				Rect2(cx - 85.0 + versatz_x, cy - 95.0, 120.0, 44.0),
				Rect2(cx - 25.0 - versatz_x, cy + 55.0, 110.0, 46.0),
				Rect2(gr.x * 0.22, cy - 30.0 + versatz_y, 58.0, 58.0),
				Rect2(gr.x * 0.76, cy + 12.0 - versatz_y, 64.0, 48.0),
				Rect2(cx + 145.0, cy - 85.0, 52.0, 52.0),
			]
		1:
			kandidaten = [
				Rect2(cx - 120.0, cy - 60.0 + versatz_y, 76.0, 54.0),
				Rect2(cx + 42.0, cy - 20.0 - versatz_y, 82.0, 52.0),
				Rect2(cx - 45.0 + versatz_x, cy + 88.0, 104.0, 42.0),
				Rect2(gr.x * 0.28, gr.y * 0.26, 54.0, 54.0),
				Rect2(gr.x * 0.70, gr.y * 0.72, 54.0, 54.0),
			]
		2:
			kandidaten = [
				Rect2(cx - 65.0 + versatz_x, cy - 115.0, 130.0, 48.0),
				Rect2(cx - 65.0 - versatz_x, cy + 67.0, 130.0, 48.0),
				Rect2(cx - 215.0, cy - 28.0 + versatz_y, 56.0, 56.0),
				Rect2(cx + 159.0, cy - 28.0 - versatz_y, 56.0, 56.0),
			]
		3:
			kandidaten = [
				Rect2(cx - 42.0 + versatz_x, cy - 42.0 + versatz_y, 84.0, 84.0),
				Rect2(gr.x * 0.20, gr.y * 0.30, 62.0, 46.0),
				Rect2(gr.x * 0.78, gr.y * 0.28, 56.0, 56.0),
				Rect2(gr.x * 0.24, gr.y * 0.74, 56.0, 56.0),
				Rect2(gr.x * 0.75, gr.y * 0.72, 66.0, 44.0),
			]
		_:
			kandidaten = [
				Rect2(gr.x * 0.18, cy - 75.0 + versatz_y, 64.0, 48.0),
				Rect2(gr.x * 0.18, cy + 35.0 - versatz_y, 64.0, 48.0),
				Rect2(gr.x * 0.78, cy - 65.0 - versatz_y, 64.0, 48.0),
				Rect2(gr.x * 0.78, cy + 45.0 + versatz_y, 64.0, 48.0),
				Rect2(cx - 40.0 + versatz_x, cy - 24.0, 80.0, 48.0),
			]

	var spieler_pos: Vector2 = tank.global_position if is_instance_valid(tank) else Vector2(gr.x * 0.35, gr.y * 0.6)
	for r in kandidaten:
		if r.position.x < 40.0 or r.end.x > gr.x - 40.0 or r.position.y < 40.0 or r.end.y > gr.y - 40.0:
			continue
		if r.grow(36.0).has_point(spieler_pos):
			continue
		hindernisse.append(r)

func _schiebe_aus_hindernissen(pos: Vector2, radius: float = 20.0) -> Vector2:
	var korrigiert: Vector2 = pos
	for r in hindernisse:
		var naechster := Vector2(
			clampf(korrigiert.x, r.position.x, r.end.x),
			clampf(korrigiert.y, r.position.y, r.end.y)
		)
		var diff: Vector2 = korrigiert - naechster
		var dist: float = diff.length()
		if dist < radius:
			if dist > 0.001:
				korrigiert = naechster + diff.normalized() * radius
			else:
				var d_links: float = absf(korrigiert.x - r.position.x)
				var d_rechts: float = absf(korrigiert.x - r.end.x)
				var d_oben: float = absf(korrigiert.y - r.position.y)
				var d_unten: float = absf(korrigiert.y - r.end.y)
				var min_d: float = minf(minf(d_links, d_rechts), minf(d_oben, d_unten))
				if min_d == d_links:
					korrigiert.x = r.position.x - radius
				elif min_d == d_rechts:
					korrigiert.x = r.end.x + radius
				elif min_d == d_oben:
					korrigiert.y = r.position.y - radius
				else:
					korrigiert.y = r.end.y + radius
	return korrigiert

func _bogen_hoehe_bei_fortschritt(fortschritt: float, bogen_staerke: float) -> float:
	if bogen_staerke <= 0.02:
		return 0.0
	var parabel: float = 4.0 * fortschritt * (1.0 - fortschritt)
	return clampf(parabel * bogen_staerke * 1.15, 0.0, 1.0)

func _kugel_trifft_hindernis(pos: Vector2, bogen_staerke: float = 0.0, fortschritt: float = 0.5) -> bool:
	var aktuelle_hoehe: float = _bogen_hoehe_bei_fortschritt(fortschritt, bogen_staerke)
	for r in hindernisse:
		if r.has_point(pos):
			if aktuelle_hoehe < HINDERNIS_HOEHE:
				return true
	return false

func _bot_darf_jetzt_schiessen(bot) -> bool:
	if freund_modus or ("ist_freund_spieler" in bot and bot.ist_freund_spieler):
		return false
	if bot.cooldown > 0.0:
		return false
	var aktive_bot_schuesse: int = 0
	for c in get_children():
		if c is Kugel and c.team != 0:
			aktive_bot_schuesse += 1
	return aktive_bot_schuesse < 3

func _style_ult_balken():
	var bg_box := StyleBoxFlat.new()
	bg_box.bg_color = Color(0.08, 0.10, 0.17, 0.92)
	bg_box.border_color = COL_BORDER
	bg_box.set_border_width_all(2)
	bg_box.set_corner_radius_all(4)

	var fill_box := StyleBoxFlat.new()
	fill_box.bg_color = Color(0.62, 0.24, 0.92, 1.0)
	fill_box.set_corner_radius_all(3)

	ult_balken.add_theme_stylebox_override("background", bg_box)
	ult_balken.add_theme_stylebox_override("fill", fill_box)

func starte_screen_shake(dauer: float = 0.18, staerke: float = 7.0):
	shake_timer = maxf(shake_timer, dauer)
	shake_staerke = maxf(shake_staerke, staerke)

func spawn_effekt(pos: Vector2, farbe: Color = COL_ACCENT, dauer: float = 0.26, radius: float = 10.0):
	effekte.append({
		"pos": pos,
		"farbe": farbe,
		"timer": dauer,
		"max_timer": dauer,
		"radius": radius
	})
	if effekte_node != null:
		effekte_node.queue_redraw()

func _spawn_pickup(gr: Vector2):
	if pickups.size() >= 3:
		return
	var typen := ["heal", "ult", "shield"]
	var typ: String = str(typen[randi() % typen.size()])
	var pos := Vector2(randf_range(80.0, gr.x - 80.0), randf_range(80.0, gr.y - 80.0))
	pos = _schiebe_aus_hindernissen(pos, 26.0)
	pickups.append({
		"typ": typ,
		"pos": pos,
		"zeit": 13.0,
		"puls": randf() * TAU
	})

func _update_pickups(delta: float, gr: Vector2):
	pickup_timer -= delta
	if pickup_timer <= 0.0 and not vorbei:
		pickup_timer = randf_range(6.5, 9.5)
		_spawn_pickup(gr)

	var rest: Array[Dictionary] = []
	for p in pickups:
		var z: float = float(p.get("zeit", 0.0)) - delta
		if z <= 0.0:
			continue
		p["zeit"] = z
		p["puls"] = float(p.get("puls", 0.0)) + delta * 5.0
		var ppos: Vector2 = p.get("pos", Vector2.ZERO)
		if not vorbei and is_instance_valid(tank) and tank.global_position.distance_to(ppos) < 30.0:
			var typ: String = str(p.get("typ", "ult"))
			if typ == "heal":
				if "leben" in tank:
					tank.leben = mini(int(tank.leben) + 1, MAX_HP_BONUS)
				spawn_effekt(ppos, COL_HEAL, 0.30, 18.0)
			elif typ == "ult":
				_add_arena_ult(35.0)
				_play_sfx("ult", 1.04, 1.16)
				spawn_effekt(ppos, Color("#c07cff"), 0.30, 18.0)
			else:
				schild_timer = maxf(schild_timer, 3.5)
				spawn_effekt(ppos, COL_SHIELD, 0.32, 20.0)
			_play_sfx("hit", 1.02, 1.15)
		else:
			rest.append(p)
	pickups = rest

func _on_tank_getroffen(staerke: float = 6.0):
	if schild_timer > 0.0:
		if is_instance_valid(tank) and "leben" in tank:
			tank.leben = mini(MAX_HP_BONUS, int(tank.leben) + 1)
		if is_instance_valid(tank):
			spawn_effekt(tank.global_position, COL_SHIELD, 0.24, 15.0)
		_play_sfx("hit", 1.12, 1.22)
		return
	kill_streak = 0
	starte_screen_shake(0.20, maxf(6.5, staerke))
	_play_sfx("hit", 0.94, 1.04)
	if is_instance_valid(tank):
		spawn_effekt(tank.global_position, COL_HIT, 0.30, 14.0)

func schaden_an_spieler(menge: int = 1) -> void:
	if vorbei or not is_instance_valid(tank):
		return
	var dmg: int = maxi(1, menge)
	if schild_timer > 0.0:
		schild_timer = maxf(schild_timer - 1.0, 0.0)
		spawn_effekt(tank.global_position, COL_SHIELD, 0.24, 15.0)
		_play_sfx("hit", 1.12, 1.22)
		_aktualisiere_hud_texte()
		return
	if "leben" in tank:
		tank.leben = maxi(0, int(tank.leben) - dmg)
		if tank.has_signal("getroffen"):
			tank.getroffen.emit(7.0)
		else:
			_on_tank_getroffen(7.0)
		if int(tank.leben) <= 0:
			if tank.has_signal("gestorben"):
				tank.gestorben.emit()
			else:
				_game_over()
	else:
		_on_tank_getroffen(7.0)
	_aktualisiere_hud_texte()

func _berechne_durchfahr_ziel() -> Vector2:
	if not is_instance_valid(tank):
		return Vector2.ZERO
	if stick_finger == -1 or stick_vektor.length() <= 0.04:
		return tank.global_position
	var richtung: Vector2 = stick_vektor.normalized()
	var gr: Vector2 = get_viewport_rect().size
	var fernziel: Vector2 = tank.global_position + richtung * 2000.0
	return fernziel.clamp(Vector2(34.0, 34.0), gr - Vector2(34.0, 34.0))

func _aktualisiere_joystick(bildschirm_pos: Vector2):
	var delta_pos: Vector2 = bildschirm_pos - stick_mitte
	if delta_pos.length() > stick_radius:
		delta_pos = delta_pos.normalized() * stick_radius
	var roh_vektor: Vector2 = delta_pos / stick_radius
	var laenge: float = roh_vektor.length()
	if laenge <= STICK_TOTZONE:
		stick_vektor = Vector2.ZERO
	else:
		var skaliert: float = clampf((laenge - STICK_TOTZONE) / (1.0 - STICK_TOTZONE), 0.0, 1.0)
		var gedampft: float = pow(skaliert, STICK_KURVE)
		stick_vektor = roh_vektor.normalized() * gedampft

	if is_instance_valid(tank):
		if "fahr_finger" in tank:
			tank.fahr_finger = stick_finger if stick_vektor.length() > 0.04 else -1
		if "ziel" in tank:
			tank.ziel = _berechne_durchfahr_ziel()
		if stick_vektor.length() > 0.04:
			var dir_norm: Vector2 = stick_vektor.normalized()
			if not ziel_fixiert and aim_finger == -1:
				ziel_richtung = dir_norm
			if not ("fahr_finger" in tank):
				tank.rotation = dir_norm.angle() + PI * 0.5
	if steuerung_node != null:
		steuerung_node.queue_redraw()

func _aktualisiere_zielen_frei(anker: Vector2, aktuell: Vector2) -> void:
	if not is_instance_valid(tank):
		return
	var zug: Vector2 = aktuell - anker
	var dir := Vector2.ZERO
	if zug.length() >= 8.0:
		dir = zug.normalized()
	else:
		var zum_finger: Vector2 = aktuell - tank.global_position
		if zum_finger.length() > 6.0:
			dir = zum_finger.normalized()
	if dir.length_squared() > 0.001:
		ziel_richtung = dir
		ziel_bogen_hoehe = 0.0
		ziel_fixiert = true
	if steuerung_node != null:
		steuerung_node.queue_redraw()

func _aktualisiere_ziel_vom_knopf(anker: Vector2, aktuell: Vector2, _max_dist: float = 95.0):
	var delta: Vector2 = aktuell - anker
	if delta.length() > 10.0:
		ziel_richtung = delta.normalized()
		ziel_bogen_hoehe = 0.0
		ziel_fixiert = true
	if steuerung_node != null:
		steuerung_node.queue_redraw()

func _reset_ziel_nach_schuss():
	ziel_bogen_hoehe = 0.0
	if steuerung_node != null:
		steuerung_node.queue_redraw()

func _loese_feuer_aus():
	if vorbei or not is_instance_valid(tank):
		return
	feuer_halte_cooldown = 0.24
	kugel_abfeuern(tank, tank.global_position, ziel_richtung, 410.0, 0)
	_reset_ziel_nach_schuss()

func _loese_ult_aus():
	if vorbei or not is_instance_valid(tank):
		return
	if arena_ult_ladung < arena_ult_max:
		return
	_play_sfx("ult", 0.96, 1.05)
	var basis_winkel: float = ziel_richtung.angle()
	var schuss_dir: Vector2 = ziel_richtung.normalized() if ziel_richtung.length_squared() > 0.001 else Vector2.UP
	for versatz in [-0.26, -0.13, 0.0, 0.13, 0.26]:
		var r: Vector2 = Vector2.RIGHT.rotated(basis_winkel + float(versatz))
		var k := Kugel.new()
		k.besitzer = tank
		k.richtung = r
		k.tempo = 540.0
		k.team = 0
		k.schaden = 2
		k.treffer_radius = 36.0
		k.ist_ult = true
		k.bogen_staerke = 0.0
		add_child(k)
		k.global_position = tank.global_position + r * 45.0
	spawn_effekt(tank.global_position + schuss_dir * 32.0, Color("#c07cff"), 0.32, 24.0)
	starte_screen_shake(0.18, 6.5)
	arena_ult_ladung = 0.0
	_sync_ult_to_tank()
	ult_scharf = false
	_reset_ziel_nach_schuss()

func _unhandled_input(event):
	if vorbei:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if feuer_finger == -1 and feuer_knopf.get_global_rect().has_point(event.position):
				feuer_finger = event.index
				feuer_anker = event.position
				feuer_zieht = false
				feuer_halte_cooldown = 0.0
				feuer_knopf.gedrueckt = true
				feuer_knopf.queue_redraw()
				_loese_feuer_aus()
				if steuerung_node != null:
					steuerung_node.queue_redraw()
			elif ult_finger == -1 and ult_knopf.get_global_rect().has_point(event.position):
				if arena_ult_ladung >= arena_ult_max:
					ult_knopf.gedrueckt = true
					ult_knopf.queue_redraw()
					_loese_ult_aus()
					ult_knopf.gedrueckt = false
					ult_knopf.queue_redraw()
				else:
					ult_finger = event.index
					ult_anker = event.position
					ult_zieht = false
					ult_knopf.gedrueckt = true
					ult_knopf.queue_redraw()
					if steuerung_node != null:
						steuerung_node.queue_redraw()
			elif stick_finger == -1 and event.position.distance_to(stick_mitte) <= stick_radius * 1.45:
				stick_finger = event.index
				_aktualisiere_joystick(event.position)
			elif aim_finger == -1 and not hud_panel.get_global_rect().grow(6.0).has_point(event.position):
				aim_finger = event.index
				aim_anker = event.position
				aim_zieht = false
				_aktualisiere_zielen_frei(aim_anker, event.position)
		else:
			if event.index == feuer_finger:
				if feuer_zieht:
					_aktualisiere_ziel_vom_knopf(feuer_anker, event.position)
				feuer_finger = -1
				feuer_zieht = false
				feuer_halte_cooldown = 0.0
				feuer_knopf.gedrueckt = false
				feuer_knopf.queue_redraw()
				if steuerung_node != null:
					steuerung_node.queue_redraw()
			elif event.index == ult_finger:
				if ult_zieht:
					_aktualisiere_ziel_vom_knopf(ult_anker, event.position)
				if arena_ult_ladung >= arena_ult_max:
					_loese_ult_aus()
				ult_scharf = arena_ult_ladung >= arena_ult_max
				ult_finger = -1
				ult_zieht = false
				ult_knopf.gedrueckt = false
				ult_knopf.queue_redraw()
				if steuerung_node != null:
					steuerung_node.queue_redraw()
			elif event.index == aim_finger:
				if aim_zieht:
					_aktualisiere_zielen_frei(aim_anker, event.position)
				aim_finger = -1
				aim_zieht = false
				if steuerung_node != null:
					steuerung_node.queue_redraw()
			elif event.index == stick_finger:
				stick_finger = -1
				stick_vektor = Vector2.ZERO
				if is_instance_valid(tank):
					if "fahr_finger" in tank:
						tank.fahr_finger = -1
					if "ziel" in tank:
						tank.ziel = tank.global_position
				if steuerung_node != null:
					steuerung_node.queue_redraw()

	elif event is InputEventScreenDrag:
		if event.index == feuer_finger:
			feuer_zieht = true
			_aktualisiere_ziel_vom_knopf(feuer_anker, event.position)
		elif event.index == ult_finger:
			ult_zieht = true
			_aktualisiere_ziel_vom_knopf(ult_anker, event.position)
		elif event.index == aim_finger:
			aim_zieht = true
			_aktualisiere_zielen_frei(aim_anker, event.position)
		elif event.index == stick_finger:
			_aktualisiere_joystick(event.position)

func _process(delta):
	zeit_anim += delta
	ziel_bogen_hoehe = 0.0
	var gr: Vector2 = get_viewport_rect().size

	if feuer_halte_cooldown > 0.0:
		feuer_halte_cooldown = maxf(feuer_halte_cooldown - delta, 0.0)
	if not vorbei and feuer_finger != -1 and feuer_halte_cooldown <= 0.0:
		_loese_feuer_aus()

	if schild_timer > 0.0:
		schild_timer = maxf(schild_timer - delta, 0.0)

	if wellen_banner_timer > 0.0:
		wellen_banner_timer = maxf(wellen_banner_timer - delta, 0.0)
		if is_instance_valid(wellen_banner):
			wellen_banner.modulate.a = clampf(wellen_banner_timer / 0.45, 0.0, 1.0)
			if wellen_banner_timer <= 0.0:
				wellen_banner.queue_free()
				wellen_banner = null

	if shake_timer > 0.0:
		shake_timer = maxf(shake_timer - delta, 0.0)
		position = Vector2(
			randf_range(-shake_staerke, shake_staerke),
			randf_range(-shake_staerke, shake_staerke)
		)
	else:
		position = Vector2.ZERO

	if is_instance_valid(tank) and not vorbei:
		if stick_vektor.length() > 0.04:
			var move_dir: Vector2 = stick_vektor.normalized()
			if not ("fahr_finger" in tank):
				var roh_tempo: float = float(tank.tempo) if "tempo" in tank else ARENA_MAX_SPIELER_TEMPO
				var tempo_tank: float = minf(roh_tempo, ARENA_MAX_SPIELER_TEMPO)
				tank.global_position += move_dir * tempo_tank * stick_vektor.length() * delta
				tank.rotation = move_dir.angle() + PI * 0.5
			elif "ziel" in tank:
				tank.ziel = _berechne_durchfahr_ziel()
		tank.global_position = tank.global_position.clamp(Vector2(30.0, 30.0), gr - Vector2(30.0, 30.0))
		tank.global_position = _schiebe_aus_hindernissen(tank.global_position, 22.0)
		if not ziel_fixiert and aim_finger == -1 and feuer_finger == -1 and ult_finger == -1:
			if stick_vektor.length() > 0.04:
				ziel_richtung = stick_vektor.normalized()
			elif not ("fahr_finger" in tank):
				ziel_richtung = Vector2.UP.rotated(tank.rotation)

	_update_pickups(delta, gr)

	if not effekte.is_empty():
		var aktive: Array[Dictionary] = []
		for eff in effekte:
			var t: float = float(eff.get("timer", 0.0)) - delta
			if t > 0.0:
				eff["timer"] = t
				aktive.append(eff)
		effekte = aktive
		if effekte_node != null:
			effekte_node.queue_redraw()

	if hintergrund_node != null:
		hintergrund_node.queue_redraw()
	if steuerung_node != null:
		steuerung_node.queue_redraw()

	abfrage_zeit -= delta
	if abfrage_zeit <= 0.0:
		abfrage_zeit = 0.25
		if not _modus_manuell_gesetzt:
			var erkannter_freund: bool = _erkenne_freund_modus()
			if erkannter_freund != freund_modus:
				setze_modus(erkannter_freund)
		var s: Variant = _finde_stufe(get_tree().root)
		if s != null and int(s) != stufe:
			_stufe_anwenden(int(s))

	gegner_liste = gegner_liste.filter(func(g): return is_instance_valid(g))
	respawn_zeit -= delta
	if not vorbei and respawn_zeit <= 0.0:
		if freund_modus:
			if gegner_liste.is_empty():
				_gegner_spawnen()
				_freund_gespawnt = true
		else:
			var soll_bots: int = _soll_bot_anzahl_fuer_welle()
			if gegner_liste.size() < soll_bots:
				_gegner_spawnen()
				respawn_zeit = 0.25

	if is_instance_valid(ult_balken):
		ult_balken.max_value = arena_ult_max
		ult_balken.value = arena_ult_ladung
	_aktualisiere_hud_texte()

func _soll_bot_anzahl_fuer_welle() -> int:
	if freund_modus:
		return 1
	var s_idx: int = clampi(stufe, 0, G_ANZAHL.size() - 1)
	var basis: int = int(G_ANZAHL[s_idx])
	var extra_welle: int = maxi(0, welle - 1)
	return mini(basis + extra_welle, 5)

func _fuellen_auf_wellen_anzahl() -> void:
	if freund_modus:
		return
	gegner_liste = gegner_liste.filter(func(g): return is_instance_valid(g))
	var soll: int = _soll_bot_anzahl_fuer_welle()
	while gegner_liste.size() < soll:
		_gegner_spawnen()

func _finde_stufe(n: Node, tiefe: int = 0) -> Variant:
	for schluessel in ["schwierigkeit", "difficulty"]:
		if schluessel in n:
			return _stufe_aus(n.get(schluessel))
	if tiefe < 2:
		for c in n.get_children():
			var r: Variant = _finde_stufe(c, tiefe + 1)
			if r != null:
				return r
	return null

func _stufe_aus(w: Variant) -> int:
	if w is String:
		var t: String = str(w).to_lower()
		if t.begins_with("l") or t.begins_with("e"):
			return 0
		if t.begins_with("s") or t.begins_with("h"):
			return 2
		return 1
	return clampi(int(w), 0, 2)

func _stufe_anwenden(s: int):
	var vorher_anzahl: int = int(G_ANZAHL[clampi(stufe, 0, G_ANZAHL.size() - 1)])
	stufe = clampi(s, 0, G_ANZAHL.size() - 1)
	var neu_anzahl: int = int(G_ANZAHL[stufe])
	print("Schwierigkeit: ", _stufe_name(stufe))
	gegner_liste = gegner_liste.filter(func(g): return is_instance_valid(g))
	for g in gegner_liste:
		_gegner_werte(g)
	if not freund_modus and neu_anzahl > vorher_anzahl:
		_fuellen_auf_wellen_anzahl()

func _gegner_werte(g):
	if freund_modus or ("ist_freund_spieler" in g and g.ist_freund_spieler):
		g.ist_freund_spieler = true
		g.typ = "friend"
		g.tempo = 165.0
		g.drehung = 3.4
		g.schuss_pause = 0.42
		g.streuung = 0.0
		g.kugel_tempo = 390.0
		return
	var typ: String = str(g.typ) if "typ" in g else "normal"
	var wellen_tempo: float = 1.0 + float(welle - 1) * 0.04
	g.tempo = float(G_TEMPO[stufe]) * wellen_tempo * (1.35 if typ == "flanker" else (0.75 if typ == "heavy" else 1.0))
	g.drehung = float(G_DREH[stufe]) * (1.25 if typ == "flanker" else (0.85 if typ == "heavy" else 1.0))
	g.schuss_pause = maxf(1.2, float(G_PAUSE[stufe]) * (1.15 if typ == "heavy" else 1.0))
	g.streuung = float(G_STREUUNG[stufe])
	g.kugel_tempo = float(G_KUGEL[stufe]) * (1.12 if typ == "heavy" else 1.0)

func _gegner_spawnen():
	var g := Gegner.new()
	var gr: Vector2 = get_viewport_rect().size
	if freund_modus:
		g.typ = "friend"
		g.ist_freund_spieler = true
		g.farbe_koerper = Color("#24598c")
		g.farbe_turm = Color("#57a8f5")
		g.leben = 4
		g.max_leben = 4
		_gegner_werte(g)
		g.cooldown = 0.0
		g.ziel = null
		var freund_pos := Vector2(gr.x * 0.72, gr.y * 0.45)
		g.position = _schiebe_aus_hindernissen(freund_pos, 24.0)
		add_child(g)
		gegner_liste.append(g)
		spawn_effekt(g.position, COL_SHIELD, 0.28, 12.0)
		return

	var roll: float = randf()
	if welle >= 2 and roll < 0.28:
		g.typ = "flanker"
		g.farbe_koerper = Color("#c26a28")
		g.farbe_turm = Color("#f09446")
		g.leben = maxi(1, int(G_LEBEN[stufe]) - 1)
	elif welle >= 2 and roll > 0.74:
		g.typ = "heavy"
		g.farbe_koerper = Color("#7a2258")
		g.farbe_turm = Color("#b8428c")
		g.leben = int(G_LEBEN[stufe]) + 2
	else:
		g.typ = "normal"
		g.leben = int(G_LEBEN[stufe]) + (1 if welle >= 4 else 0)

	g.max_leben = g.leben
	_gegner_werte(g)
	g.cooldown = randf_range(0.8, g.schuss_pause * 0.75)
	g.ziel = tank
	var slot_idx: int = gegner_liste.size()
	var x_span: float = maxf(120.0, gr.x - 160.0)
	var x_pos: float = 80.0 + fmod(float(slot_idx) * 190.0 + randf_range(-35.0, 35.0), x_span)
	var y_pos: float = 55.0 if slot_idx % 2 == 0 else minf(120.0, gr.y * 0.24)
	g.position = _schiebe_aus_hindernissen(Vector2(x_pos, y_pos), 24.0)
	add_child(g)
	gegner_liste.append(g)
	spawn_effekt(g.position, COL_BORDER, 0.28, 12.0)

func gegner_besiegt(g):
	gegner_liste.erase(g)
	_play_sfx("boom", 0.94, 1.06)
	if is_instance_valid(g):
		spawn_effekt(g.global_position, COL_ACCENT, 0.38, 22.0)
	starte_screen_shake(0.16, 5.5)

	if freund_modus or ("ist_freund_spieler" in g and g.ist_freund_spieler):
		_freund_gespawnt = false
		respawn_zeit = 1.2
		return

	kill_streak += 1
	kills_in_welle += 1
	var streak_bonus: int = mini((kill_streak - 1) * 15, 75)
	var typ_bonus: int = 25 if ("typ" in g and g.typ == "heavy") else 0
	if is_instance_valid(tank):
		if "punkte" in tank:
			tank.punkte += 50 + streak_bonus + typ_bonus
			_record_overlay_score(int(tank.punkte))
		_add_arena_ult(20.0)

	if kills_in_welle >= kills_fuer_naechste_welle:
		kills_in_welle = 0
		kills_fuer_naechste_welle += 2
		_zeige_wellen_banner(welle + 1)
		_fuellen_auf_wellen_anzahl()
		_spawn_pickup(get_viewport_rect().size)
	else:
		respawn_zeit = 0.6

func kugel_abfeuern(von, pos: Vector2, richtung: Vector2, tempo: float, team: int):
	var k := Kugel.new()
	k.besitzer = von
	k.tempo = tempo
	k.team = team
	k.schaden = 1
	if von != null and is_instance_valid(von) and "wandbruch_aktiv" in von:
		k.durchschlaegt_hindernisse = bool(von.wandbruch_aktiv)
	if team == 0 and von == tank:
		k.richtung = ziel_richtung.normalized() if ziel_richtung.length_squared() > 0.001 else richtung.normalized()
		k.bogen_staerke = 0.0
		_reset_ziel_nach_schuss()
	else:
		k.richtung = richtung.normalized()
		k.bogen_staerke = 0.0
	add_child(k)
	var muendung: Vector2 = pos + k.richtung * 45.0
	k.global_position = muendung
	spawn_effekt(muendung, Color("#ffd24a") if team == 0 else Color("#ff6a4a"), 0.14, 5.0)
	if team == 0:
		_play_sfx("shoot", 0.95, 1.05)
		starte_screen_shake(0.06, 2.2)

func _game_over():
	vorbei = true
	_revive_laedt = false
	schild_timer = 0.0
	kill_streak = 0
	feuer_finger = -1
	feuer_halte_cooldown = 0.0
	feuer_knopf.gedrueckt = false
	ult_knopf.gedrueckt = false
	if is_instance_valid(tank):
		if "punkte" in tank:
			_record_overlay_score(int(tank.punkte))
		tank.visible = false
		tank.set_physics_process(false)
	for g in gegner_liste:
		if is_instance_valid(g):
			g.set_physics_process(false)
	if is_instance_valid(game_over_label):
		game_over_label.queue_free()
		game_over_label = null
	var l := Label.new()
	l.text = _t("TANK_GAME_OVER", "GAME OVER\nPause-Menü → Spiel neustarten")
	l.add_theme_font_size_override("font_size", 36)
	l.add_theme_color_override("font_color", COL_ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = get_viewport_rect().size
	l.position = Vector2(0, -60)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_over_label = l
	ui.add_child(l)
	_aktualisiere_revive_button()
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.has_method("open_game_over_menu"):
		overlay.call("open_game_over_menu")

class _MetallKnopf extends Control:
	var label_text: String = "FEUER"
	var basis_farbe := Color("#a82822")
	var akzent_farbe := Color("#ff6b57")
	var gedrueckt: bool = false
	var hervorgehoben: bool = false
	var rund_modus: bool = true

	func _draw():
		var w: float = size.x
		var h: float = size.y
		if w <= 4.0 or h <= 4.0:
			return
		var mitte := Vector2(w * 0.5, h * 0.5)
		var radius: float = minf(w, h) * 0.5 - 3.0
		var versatz := Vector2(0.0, 2.5 if gedrueckt else 0.0)

		var metall_dunkel := Color(0.18, 0.21, 0.27, 0.98)
		var metall_hell := Color(0.56, 0.62, 0.72, 0.98)
		var kern_col: Color = basis_farbe.darkened(0.18) if gedrueckt else basis_farbe
		if hervorgehoben:
			kern_col = kern_col.lightened(0.12)

		if rund_modus:
			draw_circle(mitte + Vector2(0.0, 3.0), radius + 2.0, Color(0.02, 0.03, 0.05, 0.75))
			draw_circle(mitte + versatz, radius, metall_dunkel)
			draw_arc(mitte + versatz, radius, 0.0, TAU, 36, metall_hell, 3.5)
			draw_arc(mitte + versatz, radius - 6.0, 0.0, TAU, 36, akzent_farbe if hervorgehoben else Color(0.24, 0.88, 0.98, 0.45), 2.0)

			draw_circle(mitte + versatz, radius - 10.0, kern_col)
			draw_arc(mitte + versatz, radius - 13.0, PI * 1.15, PI * 1.85, 24, Color(1.0, 1.0, 1.0, 0.28), 3.0)

			for n in range(6):
				var winkel: float = float(n) * (TAU / 6.0) + PI / 6.0
				var n_pos: Vector2 = mitte + versatz + Vector2(cos(winkel), sin(winkel)) * (radius - 3.0)
				draw_circle(n_pos, 2.2, metall_hell)
		else:
			var r := Rect2(Vector2.ZERO, size).grow(-2.0)
			draw_rect(r, metall_dunkel, true)
			draw_rect(r, metall_hell, false, 2.5)

		var font: Font = ThemeDB.fallback_font
		var fsize: int = int(clampf(minf(w, h) * 0.22, 13.0, 26.0))
		draw_string(
			font,
			mitte + versatz + Vector2(-w * 0.44, fsize * 0.35),
			label_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			int(w * 0.88),
			fsize,
			COL_ACCENT if hervorgehoben else COL_TEXT
		)

class _SteuerungOverlay extends Control:
	var arena = null

	func _draw():
		if arena == null or arena.vorbei:
			return

		var a_daten: Dictionary = arena._aktuelle_arena_daten()
		var a_border: Color = a_daten.get("border", COL_BORDER)
		var a_grid: Color = a_daten.get("grid", COL_GRID)

		var c: Vector2 = arena.stick_mitte
		var rad: float = arena.stick_radius
		draw_circle(c + Vector2(0.0, 3.0), rad + 4.0, Color(0.02, 0.03, 0.05, 0.65))
		draw_circle(c, rad, Color(0.11, 0.14, 0.21, 0.82))
		draw_arc(c, rad, 0.0, TAU, 36, Color(0.56, 0.62, 0.72, 0.85), 3.0)
		draw_arc(c, rad * 0.58, 0.0, TAU, 28, a_grid, 1.5)

		var knob_pos: Vector2 = c + (arena.stick_vektor as Vector2) * rad * 0.72
		draw_circle(knob_pos + Vector2(0.0, 2.0), 25.0, Color(0.02, 0.03, 0.05, 0.75))
		draw_circle(knob_pos, 23.0, Color(0.24, 0.30, 0.40, 0.96))
		draw_arc(knob_pos, 23.0, 0.0, TAU, 24, a_border, 2.2)
		draw_circle(knob_pos, 7.5, COL_ACCENT)

		if is_instance_valid(arena.tank) and float(arena.schild_timer) > 0.0:
			var tpos: Vector2 = arena.tank.global_position
			var puls: float = 34.0 + sin(float(arena.zeit_anim) * 10.0) * 2.5
			draw_circle(tpos, puls, Color(COL_SHIELD.r, COL_SHIELD.g, COL_SHIELD.b, 0.14))
			draw_arc(tpos, puls, 0.0, TAU, 32, Color(COL_SHIELD.r, COL_SHIELD.g, COL_SHIELD.b, 0.88), 2.5)

		if is_instance_valid(arena.tank):
			var start_pos: Vector2 = arena.tank.global_position
			var dir: Vector2 = (arena.ziel_richtung as Vector2).normalized()
			if dir.length_squared() < 0.001:
				dir = Vector2.UP
			var reichweite: float = 340.0
			var punkte_anzahl: int = 16

			for i in range(1, punkte_anzahl + 1):
				var f: float = float(i) / float(punkte_anzahl)
				var p_pos: Vector2 = start_pos + dir * (reichweite * f)
				var blockiert: bool = arena._kugel_trifft_hindernis(p_pos, 0.0, f)
				var p_col: Color = COL_HIT if blockiert else (Color("#c07cff") if (arena.ult_zieht or arena.ult_scharf) else COL_ACCENT)
				var p_rad: float = lerpf(5.0, 2.2, f)
				draw_circle(p_pos, p_rad, Color(p_col.r, p_col.g, p_col.b, lerpf(0.92, 0.35, f)))
				if blockiert:
					draw_circle(p_pos, 7.5, Color(COL_HIT.r, COL_HIT.g, COL_HIT.b, 0.45))
					break

class _ArenaHintergrund extends Node2D:
	var arena = null

	func _draw():
		if arena == null:
			return
		var vp: Vector2 = get_viewport_rect().size
		var t: float = float(arena.zeit_anim)
		var a_idx: int = int(arena.arena_index)
		var a_daten: Dictionary = arena._aktuelle_arena_daten()
		var a_bg: Color = a_daten.get("bg", COL_BG)
		var a_grid: Color = a_daten.get("grid", COL_GRID)
		var a_border: Color = a_daten.get("border", COL_BORDER)
		var a_obs: Color = a_daten.get("obstacle", COL_OBSTACLE)
		var a_obs_core: Color = a_daten.get("obstacle_core", COL_OBSTACLE_CORE)

		draw_rect(Rect2(Vector2(-200.0, -200.0), vp + Vector2(400.0, 400.0)), a_bg)

		match a_idx:
			0:
				for d in range(4):
					var y_base: float = vp.y * (0.22 + float(d) * 0.20)
					var pts := PackedVector2Array()
					for s in range(17):
						var sx: float = vp.x * (float(s) / 16.0)
						var sy: float = y_base + sin(sx * 0.012 + t * 0.5 + float(d)) * 14.0
						pts.append(Vector2(sx, sy))
					draw_polyline(pts, Color(0.98, 0.78, 0.38, 0.09), 2.0)
			1:
				for f_i in range(28):
					var fx: float = fmod(float(f_i) * 97.0 + sin(t + float(f_i)) * 18.0, vp.x)
					var fy: float = fmod(float(f_i) * 53.0 + t * 28.0, vp.y)
					draw_circle(Vector2(fx, fy), 2.2 if f_i % 2 == 0 else 1.5, Color(0.92, 0.98, 1.0, 0.34))
			2:
				var step_c: float = 128.0
				var cx_i: float = step_c
				while cx_i < vp.x:
					var cy_i: float = step_c
					while cy_i < vp.y:
						var pulse: float = 0.22 + 0.18 * sin(t * 3.0 + (cx_i + cy_i) * 0.01)
						draw_circle(Vector2(cx_i, cy_i), 2.5, Color(a_border.r, a_border.g, a_border.b, pulse))
						cy_i += step_c
					cx_i += step_c
			3:
				for v_i in range(22):
					var vx: float = fmod(float(v_i) * 127.0 + cos(t * 1.4 + float(v_i)) * 16.0, vp.x)
					var vy: float = vp.y - fmod(float(v_i) * 61.0 + t * 34.0, vp.y)
					draw_circle(Vector2(vx, vy), 2.0, Color(1.0, 0.45, 0.16, 0.32))
			_:
				var center_a: Vector2 = vp * 0.5
				for ring_i in range(1, 4):
					draw_arc(center_a, float(ring_i) * 95.0, 0.0, TAU, 48, Color(a_border.r, a_border.g, a_border.b, 0.08), 1.5)

		for i in range(32):
			var sx: float = fmod(float(i) * 113.0 + t * 4.5, vp.x)
			var sy: float = fmod(float(i) * 71.0 + t * 2.0, vp.y)
			var alpha: float = 0.18 + 0.14 * sin(t * 2.4 + float(i))
			draw_circle(
				Vector2(sx, sy),
				1.5 if i % 2 == 0 else 2.2,
				Color(0.92, 0.96, 1.0, alpha)
			)

		var raster: float = 64.0
		var gx: float = raster
		while gx < vp.x:
			draw_line(Vector2(gx, 0.0), Vector2(gx, vp.y), a_grid, 1.0)
			gx += raster

		var gy: float = raster
		while gy < vp.y:
			draw_line(Vector2(0.0, gy), Vector2(vp.x, gy), a_grid, 1.0)
			gy += raster

		for p in arena.pickups:
			var ppos: Vector2 = p.get("pos", Vector2.ZERO)
			var ptyp: String = str(p.get("typ", "ult"))
			var puls: float = float(p.get("puls", 0.0))
			var pcol: Color = COL_HEAL if ptyp == "heal" else (Color("#c07cff") if ptyp == "ult" else COL_SHIELD)
			var badge: String = "+HP" if ptyp == "heal" else ("ULT" if ptyp == "ult" else "SHD")
			var rad: float = 16.0 + sin(puls) * 2.0
			draw_circle(ppos, rad + 6.0, Color(pcol.r, pcol.g, pcol.b, 0.18))
			draw_circle(ppos, rad, Color(0.07, 0.09, 0.14, 0.92))
			draw_arc(ppos, rad, 0.0, TAU, 24, pcol, 2.2)
			draw_string(ThemeDB.fallback_font, ppos + Vector2(-20, 4), badge, HORIZONTAL_ALIGNMENT_CENTER, 40, 11, pcol)

		for r in arena.hindernisse:
			draw_rect(r, a_obs, true)
			var kern: Rect2 = r.grow(-6.0)
			if kern.size.x > 4.0 and kern.size.y > 4.0:
				draw_rect(kern, a_obs_core, true)
			draw_rect(r, a_border, false, 2.0)

		var rand_rect := Rect2(Vector2(24.0, 24.0), vp - Vector2(48.0, 48.0))
		draw_rect(rand_rect, a_border, false, 2.0)

		for ecke in [
			rand_rect.position,
			Vector2(rand_rect.end.x, rand_rect.position.y),
			Vector2(rand_rect.position.x, rand_rect.end.y),
			rand_rect.end
		]:
			draw_circle(ecke, 4.0 + 1.2 * sin(t * 5.0), COL_ACCENT)
			draw_circle(ecke, 12.0, Color(a_border.r, a_border.g, a_border.b, 0.12))

class _ArenaEffekte extends Node2D:
	var arena = null

	func _draw():
		if arena == null:
			return
		for eff in arena.effekte:
			var t: float = float(eff.get("timer", 0.0))
			var max_t: float = maxf(float(eff.get("max_timer", 0.26)), 0.01)
			var fortschritt: float = 1.0 - (t / max_t)
			var pos: Vector2 = eff.get("pos", Vector2.ZERO)
			var col: Color = eff.get("farbe", COL_ACCENT)
			var rad: float = float(eff.get("radius", 10.0)) + fortschritt * 28.0
			var alpha: float = (1.0 - fortschritt) * 0.88

			draw_arc(pos, rad, 0.0, TAU, 28, Color(col.r, col.g, col.b, alpha), 2.5)
			draw_circle(pos, maxf(2.0, (1.0 - fortschritt) * 9.0), Color(col.r, col.g, col.b, alpha * 0.65))

class Kugel extends Node2D:
	var richtung: Vector2 = Vector2.UP
	var tempo: float = 400.0
	var leben: float = 2.5
	var max_leben: float = 2.5
	var schaden: int = 1
	var treffer_radius: float = 30.0
	var ist_ult: bool = false
	var bogen_staerke: float = 0.0
	var durchschlaegt_hindernisse: bool = false
	var besitzer = null
	var team: int = 0

	func _process(delta):
		position += richtung * tempo * delta
		leben -= delta
		if leben <= 0.0:
			queue_free()
			return
		var fortschritt: float = clampf(1.0 - (leben / max_leben), 0.0, 1.0)
		var wurzel: Node = get_parent()
		if wurzel != null and wurzel.has_method("_kugel_trifft_hindernis") and not durchschlaegt_hindernisse and wurzel._kugel_trifft_hindernis(global_position, 0.0, fortschritt):
			if wurzel.has_method("spawn_effekt"):
				wurzel.spawn_effekt(global_position, Color("#94a3b8"), 0.16, 7.0)
			queue_free()
			return

		if team != 0 and wurzel != null and ("tank" in wurzel) and is_instance_valid(wurzel.tank) and wurzel.tank.visible:
			var sp_node: Node2D = wurzel.tank as Node2D
			if sp_node.global_position.distance_to(global_position) < treffer_radius:
				if wurzel.has_method("schaden_an_spieler"):
					wurzel.schaden_an_spieler(maxi(1, schaden))
				if wurzel.has_method("spawn_effekt"):
					wurzel.spawn_effekt(global_position, Color("#ff4766"), 0.26, 12.0)
				queue_free()
				return

		for p in get_tree().get_nodes_in_group("panzer"):
			if not is_instance_valid(p) or p == besitzer:
				continue
			if "team" in p and int(p.team) == team:
				continue
			if p.global_position.distance_to(global_position) < treffer_radius:
				var treffer_pos: Vector2 = global_position
				var dmg: int = schaden
				if ist_ult and "max_leben" in p:
					dmg = maxi(dmg, int(ceil(float(maxi(1, int(p.max_leben))) * 0.5)))
				if p.has_method("treffer_mit_schaden"):
					p.treffer_mit_schaden(dmg)
				elif p.has_method("treffer"):
					for _i in range(dmg):
						if is_instance_valid(p):
							p.treffer()
				elif p.has_method("take_damage"):
					p.take_damage(dmg, besitzer)
				if team == 0 and not ist_ult and wurzel != null and wurzel.has_method("_add_arena_ult"):
					wurzel._add_arena_ult(wurzel.ULT_LADUNG_PRO_TREFFER)
				if p.team == 0 and wurzel != null and wurzel.has_method("starte_screen_shake"):
					wurzel.starte_screen_shake(0.20, 7.0)
				if wurzel != null and wurzel.has_method("spawn_effekt"):
					wurzel.spawn_effekt(
						treffer_pos,
						Color("#c07cff") if ist_ult else (Color("#ff4766") if p.team == 0 else Color("#ffd24a")),
						0.32 if ist_ult else 0.26,
						18.0 if ist_ult else 12.0
					)
				if besitzer != null and is_instance_valid(besitzer) and besitzer.has_method("treffer_gelandet"):
					besitzer.treffer_gelandet()
				queue_free()
				return

	func _draw():
		var col: Color = Color("#c07cff") if ist_ult else (Color("#ffd24a") if team == 0 else Color("#ff6a4a"))
		var schweif: Vector2 = -richtung.normalized() * (22.0 if ist_ult else 14.0)
		draw_line(Vector2.ZERO, schweif, Color(col.r, col.g, col.b, 0.55), 4.5 if ist_ult else 3.2)
		draw_circle(Vector2.ZERO, 13.5 if ist_ult else 9.5, Color(col.r, col.g, col.b, 0.30))
		draw_circle(Vector2.ZERO, 7.5 if ist_ult else 5.2, col)

class Gegner extends CharacterBody2D:
	var team: int = 1
	var typ: String = "normal"
	var ist_freund_spieler: bool = false
	var leben: int = 3
	var max_leben: int = 3
	var tempo: float = 106.0
	var drehung: float = 2.5
	var schuss_pause: float = 2.8
	var streuung: float = 0.13
	var kugel_tempo: float = 315.0
	var cooldown: float = 1.4
	var ziel = null
	var farbe_ketten := Color("#3a1f1f")
	var farbe_koerper := Color("#a83232")
	var farbe_turm := Color("#d4574a")
	var _blitz_timer: float = 0.0
	var _anvisier_timer: float = 0.0
	var _ketten_phase: float = 0.0
	var _ausweich_dir: float = 1.0
	var _ausweich_timer: float = 0.0
	var _letzte_pos: Vector2 = Vector2.ZERO
	const ANVISIER_DAUER: float = 1.15

	func _ready():
		add_to_group("panzer")
		_ausweich_dir = -1.0 if randf() < 0.5 else 1.0
		_letzte_pos = global_position

	func _finde_spieler_ziel() -> Node2D:
		if ziel != null and is_instance_valid(ziel) and ("visible" not in ziel or ziel.visible):
			return ziel
		var arena_node: Node = get_parent()
		if arena_node != null and "tank" in arena_node and is_instance_valid(arena_node.tank) and arena_node.tank.visible:
			ziel = arena_node.tank
			return ziel
		for p in get_tree().get_nodes_in_group("panzer"):
			if is_instance_valid(p) and ("team" in p and int(p.team) == 0) and ("visible" not in p or p.visible):
				ziel = p
				return ziel
		return null

	func _draw():
		var sc: float = 1.15 if typ == "heavy" else (0.92 if typ == "flanker" else 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))

		draw_rect(Rect2(-24, -30, 9, 60), farbe_ketten)
		draw_rect(Rect2(15, -30, 9, 60), farbe_ketten)
		var versatz_y: float = fposmod(_ketten_phase, 12.0) - 6.0
		for ky in [-20.0, -8.0, 4.0, 16.0]:
			var seg_y: float = float(ky) + versatz_y * 0.35
			draw_line(Vector2(-23, seg_y), Vector2(-16, seg_y), Color(0.85, 0.88, 0.94, 0.28), 1.5)
			draw_line(Vector2(16, seg_y), Vector2(23, seg_y), Color(0.85, 0.88, 0.94, 0.28), 1.5)

		draw_rect(Rect2(-16, -26, 32, 52), farbe_koerper)
		draw_rect(Rect2(-16, -26, 32, 52), farbe_turm.lightened(0.15), false, 1.5)
		draw_circle(Vector2.ZERO, 12, farbe_turm)
		draw_rect(Rect2(-4, -43, 8, 34), Color("#333333"))
		draw_line(Vector2(0, -14), Vector2(0, -42), Color("#ffd24a"), 2.0)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if leben < maxi(1, max_leben):
			var hp_w: float = 38.0
			var hp_h: float = 5.0
			var hp_pos := Vector2(-hp_w * 0.5, -66.0)
			var ratio: float = clampf(float(leben) / float(maxi(1, max_leben)), 0.0, 1.0)
			draw_rect(Rect2(hp_pos, Vector2(hp_w, hp_h)), Color(0.05, 0.07, 0.11, 0.88), true)
			draw_rect(Rect2(hp_pos, Vector2(hp_w * ratio, hp_h)), Color("#ff4766"), true)

		if not ist_freund_spieler and _anvisier_timer > 0.02:
			var fortschritt: float = clampf(_anvisier_timer / ANVISIER_DAUER, 0.0, 1.0)
			var warn_col: Color = Color(1.0, 0.28, 0.35, 0.92) if fortschritt > 0.78 else Color(1.0, 0.72, 0.20, 0.85)

			draw_arc(Vector2.ZERO, 28.0, -PI * 0.5, -PI * 0.5 + TAU * fortschritt, 28, warn_col, 2.6)

			var visier_laenge: float = 95.0
			var linie_ende := Vector2(0.0, -visier_laenge)
			draw_line(Vector2(0.0, -44.0), linie_ende, Color(warn_col.r, warn_col.g, warn_col.b, 0.45), 1.5)
			var marker_pos := Vector2(0.0, lerpf(-46.0, -visier_laenge, fortschritt))
			draw_circle(marker_pos, 4.0 + fortschritt * 2.5, warn_col)

			var balken_w: float = 44.0
			var balken_h: float = 6.0
			var balken_pos := Vector2(-balken_w * 0.5, -56.0)
			draw_rect(Rect2(balken_pos, Vector2(balken_w, balken_h)), Color(0.06, 0.08, 0.12, 0.85), true)
			draw_rect(Rect2(balken_pos, Vector2(balken_w * fortschritt, balken_h)), warn_col, true)
			draw_rect(Rect2(balken_pos, Vector2(balken_w, balken_h)), Color(0.95, 0.97, 1.0, 0.45), false, 1.0)

		if _blitz_timer > 0.0:
			var alpha: float = clampf(_blitz_timer / 0.12, 0.0, 0.65)
			draw_circle(Vector2.ZERO, 20.0, Color(1.0, 0.82, 0.25, alpha))

	func _physics_process(delta):
		cooldown = maxf(cooldown - delta, 0.0)
		if _blitz_timer > 0.0:
			_blitz_timer = maxf(_blitz_timer - delta, 0.0)
			queue_redraw()
		if _ausweich_timer > 0.0:
			_ausweich_timer = maxf(_ausweich_timer - delta, 0.0)

		var arena_node: Node = get_parent()
		var ist_2p: bool = ist_freund_spieler or (arena_node != null and "freund_modus" in arena_node and bool(arena_node.freund_modus))

		if ist_2p:
			_anvisier_timer = 0.0
			var eingabe := Vector2(
				Input.get_axis("ui_left", "ui_right"),
				Input.get_axis("ui_up", "ui_down")
			)
			if eingabe.length_squared() < 0.01:
				if Input.is_key_pressed(KEY_A):
					eingabe.x -= 1.0
				if Input.is_key_pressed(KEY_D):
					eingabe.x += 1.0
				if Input.is_key_pressed(KEY_W):
					eingabe.y -= 1.0
				if Input.is_key_pressed(KEY_S):
					eingabe.y += 1.0

			if eingabe.length_squared() > 0.01:
				eingabe = eingabe.normalized()
				var soll_w: float = eingabe.angle() + PI / 2
				var diff_w: float = wrapf(soll_w - rotation, -PI, PI)
				rotation += clampf(diff_w, -drehung * 2.0 * delta, drehung * 2.0 * delta)
				velocity = eingabe * tempo
				_ketten_phase += velocity.length() * delta * 0.25
			else:
				velocity = Vector2.ZERO

			var schuss_taste: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_F)
			if schuss_taste and cooldown <= 0.0 and arena_node != null:
				cooldown = schuss_pause
				var schuss_dir: Vector2 = Vector2.UP.rotated(rotation)
				arena_node.kugel_abfeuern(self, global_position, schuss_dir, kugel_tempo, team)

			move_and_slide()
			global_position = global_position.clamp(Vector2(30, 30), get_viewport_rect().size - Vector2(30, 30))
			if arena_node != null and arena_node.has_method("_schiebe_aus_hindernissen"):
				global_position = arena_node._schiebe_aus_hindernissen(global_position, 22.0)
			queue_redraw()
			return

		var ziel_node: Node2D = _finde_spieler_ziel()
		if ziel_node == null:
			velocity = Vector2.ZERO
			return

		var zum_ziel: Vector2 = ziel_node.global_position - global_position
		var dist: float = zum_ziel.length()
		var richtung_ziel: Vector2 = zum_ziel.normalized() if dist > 0.001 else Vector2.DOWN

		var soll_winkel: float = richtung_ziel.angle() + PI / 2
		var diff_winkel: float = wrapf(soll_winkel - rotation, -PI, PI)
		var dreh_tempo: float = drehung * (1.35 if _anvisier_timer > 0.0 else 1.0)
		rotation += clampf(diff_winkel, -dreh_tempo * delta, dreh_tempo * delta)

		var darf_schiessen: bool = cooldown <= 0.0 and dist < 560.0
		if arena_node != null and arena_node.has_method("_bot_darf_jetzt_schiessen"):
			darf_schiessen = arena_node._bot_darf_jetzt_schiessen(self) and dist < 560.0

		var will_aufladen: bool = darf_schiessen and (absf(diff_winkel) < 0.45 or _anvisier_timer > 0.02)

		if will_aufladen:
			velocity = Vector2.ZERO
			_anvisier_timer += delta
			queue_redraw()
			if _anvisier_timer >= ANVISIER_DAUER and absf(diff_winkel) < 0.35:
				_anvisier_timer = 0.0
				cooldown = schuss_pause + randf_range(0.2, 0.55)
				var winkel: float = randf_range(-streuung, streuung)
				var schuss_dir: Vector2 = richtung_ziel.rotated(winkel)
				if arena_node != null:
					arena_node.kugel_abfeuern(self, global_position, schuss_dir, kugel_tempo, team)
		else:
			_anvisier_timer = maxf(_anvisier_timer - delta * 1.5, 0.0)
			var fahr_dir: Vector2 = richtung_ziel
			if _ausweich_timer > 0.0:
				fahr_dir = richtung_ziel.rotated(_ausweich_dir * 1.15)
			elif dist < 130.0:
				fahr_dir = -richtung_ziel
			elif dist < 240.0:
				fahr_dir = richtung_ziel.rotated(_ausweich_dir * PI * 0.5)

			velocity = fahr_dir.normalized() * tempo
			_ketten_phase += velocity.length() * delta * 0.25

		move_and_slide()
		global_position = global_position.clamp(Vector2(30, 30), get_viewport_rect().size - Vector2(30, 30))
		if arena_node != null and arena_node.has_method("_schiebe_aus_hindernissen"):
			global_position = arena_node._schiebe_aus_hindernissen(global_position, 22.0)

		if not will_aufladen and global_position.distance_to(_letzte_pos) < 0.6 and _ausweich_timer <= 0.0:
			_ausweich_dir *= -1.0
			_ausweich_timer = 0.85
		_letzte_pos = global_position
		queue_redraw()

	func treffer_mit_schaden(menge: int):
		leben -= maxi(1, menge)
		_blitz_timer = 0.12
		queue_redraw()
		if leben <= 0:
			var p: Node = get_parent()
			if p != null and p.has_method("gegner_besiegt"):
				p.gegner_besiegt(self)
			queue_free()

	func treffer():
		treffer_mit_schaden(1)

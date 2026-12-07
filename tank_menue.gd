extends Control

const SPIEL_SCENE := "res://Hauptordner/Einzelne Games/TankBattle/TankBattle.tscn"
const FLACH_SCENE := "res://Hauptordner/Einzelne Games/TankBattle/flachland.tscn"
const ZURUECK_SCENE := "res://Hauptordner/main_menu.tscn"

const COL_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_PANEL := Color(0.09, 0.11, 0.18, 0.96)
const COL_CARD_INNER := Color(0.06, 0.07, 0.12, 0.95)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.65)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_MUTED := Color(0.66, 0.72, 0.84, 1.0)
const COL_BTN := Color(0.13, 0.16, 0.25, 1.0)
const COL_BTN_HOVER := Color(0.18, 0.23, 0.35, 1.0)

const BASIS_GROESSE := Vector2(1280.0, 720.0)

var _layout_root: Control
var _sperr_overlay: Control
var _sperr_titel: Label
var _sperr_hinweis: Label
var title_lbl: Label
var titel_eigen: Label
var vorschau_eigen: Vorschau
var vorschau_gegner: Vorschau
var vorschau_spielart: SpielartVorschau
var name_eigen: Label
var name_gegner: Label
var stats_eigen: Label
var stats_gegner: Label
var titel_gegner: Label
var modus_knopf: Button
var ansicht_knopf: Button
var start_knopf: Button
var zurueck_knopf: Button
var hinweis: Label
var _hinweis_pfad: String = ""


func _ready() -> void:
	if OS.get_name() in ["Android", "iOS"]:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hg := ColorRect.new()
	hg.name = "VollflaechenHintergrund"
	hg.color = COL_BG
	hg.set_anchors_preset(Control.PRESET_FULL_RECT)
	hg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hg)

	_layout_root = Control.new()
	_layout_root.name = "LayoutRoot"
	_layout_root.size = BASIS_GROESSE
	_layout_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout_root)

	var gr := BASIS_GROESSE

	var top_bar := ColorRect.new()
	top_bar.color = Color(0.24, 0.88, 0.98, 0.14)
	top_bar.position = Vector2(gr.x * 0.5 - 240, 22)
	top_bar.size = Vector2(480, 56)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(top_bar)

	title_lbl = _label("", Vector2(0, 20), Vector2(gr.x, 60), 44)
	title_lbl.add_theme_color_override("font_color", COL_ACCENT)

	_spalte(gr.x * 0.27, 0)
	_spalte(gr.x * 0.73, 1)

	modus_knopf = _knopf("", Vector2(gr.x / 2 - 340, 442), Vector2(310, 66), 24)
	ansicht_knopf = _knopf("", Vector2(gr.x / 2 + 30, 442), Vector2(310, 66), 24)
	modus_knopf.pressed.connect(_modus_wechseln)
	ansicht_knopf.pressed.connect(_ansicht_wechseln)

	vorschau_spielart = SpielartVorschau.new()
	vorschau_spielart.position = Vector2(gr.x / 2 - 340, 514)
	vorschau_spielart.size = Vector2(680, 52)
	vorschau_spielart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(vorschau_spielart)

	start_knopf = _knopf("", Vector2(gr.x / 2 - 150, 574), Vector2(300, 64), 34)
	start_knopf.add_theme_color_override("font_color", COL_ACCENT)
	start_knopf.pressed.connect(_start)

	zurueck_knopf = _knopf("", Vector2(20, gr.y - 80), Vector2(160, 60), 24)
	zurueck_knopf.pressed.connect(func(): _gehe_zu(ZURUECK_SCENE))

	hinweis = _label("", Vector2(0, gr.y - 34), Vector2(gr.x, 30), 20)
	hinweis.add_theme_color_override("font_color", COL_ACCENT)

	_erstelle_sperr_overlay()
	_verbinde_sprache()

	if not resized.is_connected(_layout_anpassen):
		resized.connect(_layout_anpassen)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_anpassen):
		vp.size_changed.connect(_layout_anpassen)

	refresh_translations()
	_layout_anpassen()
	await get_tree().process_frame
	if is_inside_tree():
		_layout_anpassen()


func _get_overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _safe_tr(key: String, fallback: String) -> String:
	var out := tr(key)
	if out.is_empty() or out == key:
		return fallback
	return out


func _verbinde_sprache() -> void:
	var overlay := _get_overlay()
	if overlay != null and overlay.has_signal("language_changed"):
		if not overlay.language_changed.is_connected(_on_language_changed):
			overlay.language_changed.connect(_on_language_changed)


func _on_language_changed(_locale_code: String) -> void:
	refresh_translations()


func refresh_translations() -> void:
	if title_lbl != null:
		title_lbl.text = _safe_tr("TANK_TITLE", "TANK BATTLE")
	if titel_eigen != null:
		titel_eigen.text = _safe_tr("TANK_MY_TANK", "DEIN PANZER")
	if start_knopf != null:
		start_knopf.text = _safe_tr("BTN_START", "START")
	if zurueck_knopf != null:
		zurueck_knopf.text = _safe_tr("BTN_BACK", "ZURÜCK")
	if _sperr_titel != null:
		_sperr_titel.text = _safe_tr("LANDSCAPE_ONLY_TITLE", "NUR IM QUERFORMAT")
	if _sperr_hinweis != null:
		_sperr_hinweis.text = _safe_tr("LANDSCAPE_ONLY_HINT", "Bitte Gerät ins Querformat drehen.")
	if hinweis != null:
		hinweis.text = (_safe_tr("SCENE_MISSING", "Szene nicht gefunden: %s") % _hinweis_pfad) if not _hinweis_pfad.is_empty() else ""

	_aktualisieren()
	if is_inside_tree():
		_layout_anpassen()


func _erstelle_sperr_overlay() -> void:
	_sperr_overlay = Control.new()
	_sperr_overlay.name = "FormatSperreOverlay"
	_sperr_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sperr_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_sperr_overlay.hide()
	add_child(_sperr_overlay)

	var abdunkelung := ColorRect.new()
	abdunkelung.color = Color(0.02, 0.03, 0.06, 0.88)
	abdunkelung.set_anchors_preset(Control.PRESET_FULL_RECT)
	abdunkelung.mouse_filter = Control.MOUSE_FILTER_STOP
	_sperr_overlay.add_child(abdunkelung)

	_sperr_titel = Label.new()
	_sperr_titel.text = ""
	_sperr_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sperr_titel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sperr_titel.add_theme_font_size_override("font_size", 32)
	_sperr_titel.add_theme_color_override("font_color", COL_ACCENT)
	_sperr_titel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sperr_overlay.add_child(_sperr_titel)

	_sperr_hinweis = Label.new()
	_sperr_hinweis.text = ""
	_sperr_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sperr_hinweis.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sperr_hinweis.add_theme_font_size_override("font_size", 20)
	_sperr_hinweis.add_theme_color_override("font_color", COL_TEXT)
	_sperr_hinweis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sperr_overlay.add_child(_sperr_hinweis)


func _ist_querformat_erlaubt() -> bool:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return false
	return vp.x > vp.y


func _aktualisiere_sperr_overlay(vp: Vector2) -> void:
	if _sperr_overlay == null:
		return
	var erlaubt := _ist_querformat_erlaubt()
	_sperr_overlay.visible = not erlaubt
	if erlaubt:
		return
	var box_w := maxf(vp.x - 40.0, 160.0)
	var titel_groesse := clampi(int(vp.y * 0.055), 22, 34)
	var hinweis_groesse := clampi(int(vp.y * 0.035), 16, 22)
	var y_mitte := vp.y * 0.44

	_sperr_titel.add_theme_font_size_override("font_size", titel_groesse)
	_sperr_titel.position = Vector2(20.0, y_mitte)
	_sperr_titel.size = Vector2(box_w, float(titel_groesse) + 12.0)

	_sperr_hinweis.add_theme_font_size_override("font_size", hinweis_groesse)
	_sperr_hinweis.position = Vector2(20.0, y_mitte + float(titel_groesse) + 18.0)
	_sperr_hinweis.size = Vector2(box_w, float(hinweis_groesse) + 10.0)


func _layout_anpassen() -> void:
	if not is_inside_tree() or _layout_root == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var faktor := minf(vp.x / BASIS_GROESSE.x, vp.y / BASIS_GROESSE.y)
	_layout_root.scale = Vector2(faktor, faktor)
	var skaliert := BASIS_GROESSE * faktor
	_layout_root.position = (vp - skaliert) * 0.5
	_aktualisiere_sperr_overlay(vp)


func _spalte(cx: float, s: int) -> void:
	var p := ColorRect.new()
	p.color = COL_PANEL
	p.position = Vector2(cx - 200, 92)
	p.size = Vector2(400, 334)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(p)

	var frame := ReferenceRect.new()
	frame.position = p.position
	frame.size = p.size
	frame.border_color = COL_BORDER
	frame.border_width = 2.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(frame)

	var v_bg := ColorRect.new()
	v_bg.color = COL_CARD_INNER
	v_bg.position = Vector2(cx - 80, 146)
	v_bg.size = Vector2(160, 160)
	v_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(v_bg)

	var t := _label("", Vector2(cx - 200, 102), Vector2(400, 36), 26)
	t.add_theme_color_override("font_color", COL_BORDER)

	var v := Vorschau.new()
	v.position = Vector2(cx - 80, 146)
	v.size = Vector2(160, 160)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(v)

	var links := _knopf("<", Vector2(cx - 190, 186), Vector2(70, 90), 40)
	var rechts := _knopf(">", Vector2(cx + 120, 186), Vector2(70, 90), 40)
	links.pressed.connect(func(): _wechsel(s, -1))
	rechts.pressed.connect(func(): _wechsel(s, 1))

	var n := _label("", Vector2(cx - 200, 312), Vector2(400, 36), 28)
	n.add_theme_color_override("font_color", COL_TEXT)

	var st := _label("", Vector2(cx - 200, 352), Vector2(400, 60), 20)
	st.add_theme_color_override("font_color", COL_MUTED)

	if s == 0:
		titel_eigen = t
		vorschau_eigen = v
		name_eigen = n
		stats_eigen = st
	else:
		vorschau_gegner = v
		name_gegner = n
		stats_gegner = st
		titel_gegner = t


func _label(text: String, pos: Vector2, groesse: Vector2, schrift: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = groesse
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", schrift)
	l.add_theme_color_override("font_color", COL_TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(l)
	return l


func _knopf(text: String, pos: Vector2, groesse: Vector2, schrift: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = groesse
	b.add_theme_font_size_override("font_size", schrift)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", COL_ACCENT)

	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = COL_BTN
	style_normal.border_color = COL_BORDER
	style_normal.set_border_width_all(2)
	style_normal.set_corner_radius_all(8)

	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = COL_BTN_HOVER
	style_hover.border_color = COL_ACCENT
	style_hover.set_border_width_all(2)
	style_hover.set_corner_radius_all(8)

	b.add_theme_stylebox_override("normal", style_normal)
	b.add_theme_stylebox_override("hover", style_hover)
	b.add_theme_stylebox_override("pressed", style_hover)
	_layout_root.add_child(b)
	return b


func _wechsel(spalte: int, schritt: int) -> void:
	if not _ist_querformat_erlaubt():
		return
	var n: int = TBConfig.panzer_liste.size()
	if n <= 0:
		return
	if spalte == 0:
		TBConfig.eigener_index = (TBConfig.eigener_index + schritt + n) % n
	else:
		TBConfig.gegner_index = (TBConfig.gegner_index + schritt + n) % n
	_aktualisieren()


func _modus_wechseln() -> void:
	if not _ist_querformat_erlaubt():
		return
	TBConfig.modus = "freund" if TBConfig.modus == "bot" else "bot"
	_aktualisieren()


func _ansicht_wechseln() -> void:
	if not _ist_querformat_erlaubt():
		return
	TBConfig.ansicht = "flach" if TBConfig.ansicht == "frei" else "frei"
	_aktualisieren()


func _stats(d: Dictionary) -> String:
	return _safe_tr("TANK_STATS", "HP %d | Tempo %d | Schaden %d") % [d["leben"], int(d["tempo"]), d["schaden"]]


func _aktualisieren() -> void:
	var e: Dictionary = TBConfig.eigener()
	var g: Dictionary = TBConfig.gegner()
	if e.is_empty() or g.is_empty():
		return
	if vorschau_eigen != null:
		vorschau_eigen.daten = e
		vorschau_eigen.queue_redraw()
	if vorschau_gegner != null:
		vorschau_gegner.daten = g
		vorschau_gegner.queue_redraw()
	if name_eigen != null:
		name_eigen.text = tr(str(e["name"]))
	if name_gegner != null:
		name_gegner.text = tr(str(g["name"]))
	if stats_eigen != null:
		stats_eigen.text = _stats(e)
	if TBConfig.modus == "freund":
		TBConfig.ansicht = "flach"
		if ansicht_knopf != null:
			ansicht_knopf.disabled = true
		if titel_gegner != null:
			titel_gegner.text = _safe_tr("TANK_P2", "SPIELER 2")
		if stats_gegner != null:
			stats_gegner.text = _stats(g)
		if modus_knopf != null:
			modus_knopf.text = _safe_tr("TANK_MODE_FRIEND", "MODUS: FREUND")
	else:
		if ansicht_knopf != null:
			ansicht_knopf.disabled = false
		if titel_gegner != null:
			titel_gegner.text = _safe_tr("TANK_ENEMY_APPEARANCE", "GEGNER")
		if stats_gegner != null:
			stats_gegner.text = _safe_tr("TANK_ENEMY_DIFF_HINT", "Schwierigkeit über Overlay")
		if modus_knopf != null:
			modus_knopf.text = _safe_tr("TANK_MODE_BOT", "MODUS: BOT")
	if ansicht_knopf != null:
		if TBConfig.ansicht == "frei":
			ansicht_knopf.text = _safe_tr("TANK_VIEW_FREE", "ANSICHT: ARENA")
		else:
			ansicht_knopf.text = _safe_tr("TANK_VIEW_FLAT", "ANSICHT: FLACHLAND")
	if vorschau_spielart != null:
		vorschau_spielart.ansicht = TBConfig.ansicht
		vorschau_spielart.queue_redraw()


func _start() -> void:
	if not _ist_querformat_erlaubt():
		return
	if TBConfig.modus == "freund":
		TBConfig.ansicht = "flach"
	if TBConfig.ansicht == "flach":
		_gehe_zu(FLACH_SCENE)
	else:
		_gehe_zu(SPIEL_SCENE)


func _gehe_zu(pfad: String) -> void:
	if pfad == ZURUECK_SCENE:
		if OS.get_name() in ["Android", "iOS"]:
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
		var overlay := _get_overlay()
		if overlay != null and overlay.has_method("quit_to_menu"):
			overlay.call("quit_to_menu")
			return
	if not ResourceLoader.exists(pfad):
		_hinweis_pfad = pfad
		if hinweis != null:
			hinweis.text = _safe_tr("SCENE_MISSING", "Szene nicht gefunden: %s") % _hinweis_pfad
		return
	_hinweis_pfad = ""
	get_tree().change_scene_to_file(pfad)


class Vorschau extends Control:
	var daten: Dictionary = {}

	func _draw() -> void:
		if daten.is_empty():
			return
		draw_set_transform(size / 2.0 + Vector2(0, 20), 0.0, Vector2(2.0, 2.0))
		TBConfig.zeichne(self, daten)


class SpielartVorschau extends Control:
	var ansicht: String = "frei"

	func _tr_fallback(key: String, fallback: String) -> String:
		var out := tr(key)
		return fallback if out.is_empty() or out == key else out

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.12, 0.95))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.88, 0.98, 0.45), false, 1.5)

		if ansicht == "frei":
			var gx := 28.0
			while gx < w - 16.0:
				draw_line(Vector2(gx, 6.0), Vector2(gx, h - 6.0), Color(0.24, 0.88, 0.98, 0.14), 1.0)
				gx += 32.0
			draw_line(Vector2(16.0, h * 0.5), Vector2(w - 16.0, h * 0.5), Color(0.24, 0.88, 0.98, 0.22), 1.0)
			draw_circle(Vector2(w * 0.24, h * 0.5), 6.0, Color(0.25, 1.0, 0.58, 0.95))
			draw_circle(Vector2(w * 0.76, h * 0.5), 6.0, Color(1.0, 0.26, 0.45, 0.95))
			draw_rect(Rect2(w * 0.48, 14.0, 14.0, 10.0), Color(0.16, 0.22, 0.34, 0.95))
			draw_rect(Rect2(w * 0.48, 14.0, 14.0, 10.0), Color(1.0, 0.82, 0.25, 0.75), false, 1.2)
			draw_string(ThemeDB.fallback_font, Vector2(18.0, h * 0.5 + 5.0), _tr_fallback("TANK_PREVIEW_FREE", "Arena"), HORIZONTAL_ALIGNMENT_LEFT, int(w * 0.42), 14, Color(0.85, 0.92, 1.0, 0.9))
		else:
			var pts := PackedVector2Array()
			for x in range(14, int(w) - 14, 16):
				var y := h - 10.0 - maxf(0.0, sin(float(x) * 0.04) * 16.0)
				pts.append(Vector2(float(x), y))
			for i in range(pts.size() - 1):
				draw_line(pts[i], pts[i + 1], Color(1.0, 0.82, 0.25, 0.85), 2.0)
			draw_string(ThemeDB.fallback_font, Vector2(18.0, h * 0.5 + 5.0), _tr_fallback("TANK_PREVIEW_FLAT", "Flachland"), HORIZONTAL_ALIGNMENT_LEFT, int(w * 0.45), 14, Color(0.85, 0.92, 1.0, 0.9))

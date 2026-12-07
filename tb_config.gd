class_name TBConfig
extends RefCounted

static var eigener_index: int = 0
static var gegner_index: int = 4
static var modus: String = "bot"
static var ansicht: String = "frei"
static var schwierigkeit: String = "normal"

const MAX_SCHUSSARTEN := 15

const SCHUSSARTEN_KATALOG: Array[String] = [
	"panzerbrechend",
	"splitter",
	"rakete",
	"brand",
	"emp",
	"streuschuss",
	"scharfschuetze",
	"plasma",
	"kryo",
	"bohrkopf",
	"napalm",
	"schockwelle",
	"lenkrakete",
	"kettenblitz",
	"megabombe",
]

static var aktuelle_welle: int = 1
static var aktive_schussart: String = "standard"
static var spezial_munition: Dictionary = {}
static var aktive_boni: Dictionary = {
	"extra_schaden": 0,
	"schild_ladung": 0,
	"schnellere_nachladung": 0.0,
}

static var panzer_liste: Array[Dictionary] = [
	{
		"name": "Jäger",
		"ketten": Color(0.14, 0.16, 0.20, 1.0),
		"koerper": Color(0.22, 0.56, 0.30, 1.0),
		"turm": Color(0.38, 0.76, 0.42, 1.0),
		"breite": 16.0,
		"rohr": 34.0,
		"leben": 5,
		"tempo": 180.0,
		"schaden": 1,
	},
	{
		"name": "Brecher",
		"ketten": Color(0.12, 0.16, 0.24, 1.0),
		"koerper": Color(0.23, 0.45, 0.72, 1.0),
		"turm": Color(0.42, 0.66, 0.92, 1.0),
		"breite": 20.0,
		"rohr": 30.0,
		"leben": 8,
		"tempo": 120.0,
		"schaden": 1,
	},
	{
		"name": "Blitz",
		"ketten": Color(0.20, 0.17, 0.11, 1.0),
		"koerper": Color(0.88, 0.66, 0.14, 1.0),
		"turm": Color(0.98, 0.82, 0.34, 1.0),
		"breite": 13.0,
		"rohr": 34.0,
		"leben": 4,
		"tempo": 240.0,
		"schaden": 1,
	},
	{
		"name": "Haubitze",
		"ketten": Color(0.17, 0.12, 0.22, 1.0),
		"koerper": Color(0.56, 0.25, 0.70, 1.0),
		"turm": Color(0.75, 0.46, 0.88, 1.0),
		"breite": 17.0,
		"rohr": 46.0,
		"leben": 4,
		"tempo": 150.0,
		"schaden": 2,
	},
	{
		"name": "Rotkopf",
		"ketten": Color(0.22, 0.12, 0.13, 1.0),
		"koerper": Color(0.72, 0.20, 0.22, 1.0),
		"turm": Color(0.90, 0.36, 0.32, 1.0),
		"breite": 16.0,
		"rohr": 34.0,
		"leben": 5,
		"tempo": 170.0,
		"schaden": 1,
	},
]

const COL_OUTLINE := Color(0.03, 0.04, 0.07, 0.92)
const COL_HIGHLIGHT := Color(1.0, 1.0, 1.0, 0.24)
const COL_BARREL := Color(0.20, 0.23, 0.29, 1.0)
const COL_MUZZLE := Color(0.96, 0.98, 1.0, 0.85)


static func _sicherer_index(idx: int) -> int:
	if panzer_liste.is_empty():
		return 0
	return clampi(idx, 0, panzer_liste.size() - 1)


static func eigener() -> Dictionary:
	if panzer_liste.is_empty():
		return {}
	eigener_index = _sicherer_index(eigener_index)
	return panzer_liste[eigener_index]


static func gegner() -> Dictionary:
	if panzer_liste.is_empty():
		return {}
	gegner_index = _sicherer_index(gegner_index)
	return panzer_liste[gegner_index]


# --- Nur Freie Arena ---
static func ist_joystick_zone(bildschirm_pos: Vector2, bildschirm_groesse: Vector2) -> bool:
	if bildschirm_groesse.x <= 0.0 or bildschirm_groesse.y <= 0.0:
		return false
	return bildschirm_pos.x <= bildschirm_groesse.x * 0.42 and bildschirm_pos.y >= bildschirm_groesse.y * 0.35


static func freie_arena_fahrt(eingabe_richtung: Vector2, aktuelles_tempo: Vector2, basis_tempo: float, beschleunigung: float, delta: float) -> Vector2:
	var dir := eingabe_richtung
	if dir.length() > 1.0:
		dir = dir.normalized()
	elif dir.length() < 0.08:
		dir = Vector2.ZERO
	var eff_tempo := basis_tempo if basis_tempo > 10.0 else float(eigener().get("tempo", 210.0))
	var eff_beschleunigung := beschleunigung if beschleunigung > 50.0 else 1600.0
	if dir != Vector2.ZERO:
		return aktuelles_tempo.move_toward(dir * eff_tempo, eff_beschleunigung * delta)
	return aktuelles_tempo.move_toward(Vector2.ZERO, eff_beschleunigung * 1.4 * delta)


static func freie_arena_winkel(vel: Vector2, aktueller_winkel: float, dreh_tempo: float, delta: float) -> float:
	if vel.length_squared() <= 16.0:
		return aktueller_winkel
	var ziel_winkel := vel.angle() + PI * 0.5
	var schritt := minf(1.0, maxf(1.0, dreh_tempo) * 3.2 * delta)
	return lerp_angle(aktueller_winkel, ziel_winkel, schritt)


static func freie_arena_start_leben() -> int:
	var cfg := eigener()
	if cfg.is_empty():
		return 5
	return maxi(5, int(cfg.get("leben", 5)))


static func freie_arena_ult_ladung(aktuelle_ladung: float, delta: float, pro_sekunde: float = 15.0) -> float:
	return clampf(aktuelle_ladung + maxf(0.0, pro_sekunde) * maxf(0.0, delta), 0.0, 100.0)


static func freie_arena_bot_anzahl(welle: int, diff: String = "") -> int:
	var w := maxi(1, welle)
	var d := (diff if diff != "" else schwierigkeit).strip_edges().to_lower()
	var start_bots := 2
	match d:
		"leicht", "easy":
			start_bots = 1
		"normal", "medium":
			start_bots = 2
		"schwer", "hard":
			start_bots = 3
		_:
			start_bots = 2
	var extra_wellen_bots := int((w - 1) / 2)
	return clampi(start_bots + extra_wellen_bots, 1, 6)
# --- Ende Freie Arena ---


static func fahrtrichtung_winkel(vel: Vector2, aktueller_winkel: float, dreh_tempo: float, delta: float) -> float:
	if vel.length_squared() <= 16.0:
		return aktueller_winkel
	var ziel_winkel := vel.angle()
	var schritt := minf(1.0, maxf(1.0, dreh_tempo) * 2.6 * delta)
	return lerp_angle(aktueller_winkel, ziel_winkel, schritt)


static func im_bildschirm_halten(pos: Vector2, groesse: Vector2, viewport_groesse: Vector2, rand: float = 20.0) -> Vector2:
	if viewport_groesse.x <= 0.0 or viewport_groesse.y <= 0.0:
		return pos
	var min_x := rand
	var max_x := maxf(min_x, viewport_groesse.x - groesse.x - rand)
	var min_y := rand
	var max_y := maxf(min_y, viewport_groesse.y - groesse.y - rand)
	return Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))


static func neue_runde_starten() -> void:
	aktuelle_welle = 1
	aktive_schussart = "standard"
	spezial_munition.clear()
	aktive_boni = {
		"extra_schaden": 0,
		"schild_ladung": 0,
		"schnellere_nachladung": 0.0,
	}


static func anzahl_schussarten_im_inventar() -> int:
	return spezial_munition.size()


static func hat_platz_fuer_schussart(typ: String) -> bool:
	if typ == "" or typ == "standard":
		return true
	if spezial_munition.has(typ):
		return true
	return spezial_munition.size() < MAX_SCHUSSARTEN


static func munition_aufsammeln(typ: String, menge: int = 1) -> bool:
	if menge <= 0 or typ == "" or typ == "standard":
		return false
	if not hat_platz_fuer_schussart(typ):
		return false
	spezial_munition[typ] = int(spezial_munition.get(typ, 0)) + menge
	if aktive_schussart == "standard":
		aktive_schussart = typ
	return true


static func munition_verbrauchen(typ: String, menge: int = 1, slot_bei_null_freigeben: bool = true) -> bool:
	if typ == "standard":
		return true
	var aktuell := int(spezial_munition.get(typ, 0))
	if aktuell < menge:
		return false
	var rest := aktuell - menge
	if rest <= 0 and slot_bei_null_freigeben:
		spezial_munition.erase(typ)
		if aktive_schussart == typ:
			aktive_schussart = spezial_munition.keys()[0] if not spezial_munition.is_empty() else "standard"
	else:
		spezial_munition[typ] = rest
	return true


static func schussart_wechseln(schritt: int = 1) -> String:
	var verfuegbar: Array[String] = ["standard"]
	for k in spezial_munition.keys():
		if int(spezial_munition[k]) > 0:
			verfuegbar.append(String(k))
	var idx := verfuegbar.find(aktive_schussart)
	if idx == -1:
		idx = 0
	else:
		idx = (idx + schritt + verfuegbar.size()) % verfuegbar.size()
	aktive_schussart = verfuegbar[idx]
	return aktive_schussart


static func bonus_auswahlen(bonus_id: String) -> void:
	match bonus_id:
		"munition_paket":
			munition_aufsammeln("panzerbrechend", 2)
			munition_aufsammeln("splitter", 2)
			munition_aufsammeln("rakete", 1)
		"reparatur_schild":
			aktive_boni["schild_ladung"] = int(aktive_boni.get("schild_ladung", 0)) + 2
		"feuerkraft":
			aktive_boni["extra_schaden"] = int(aktive_boni.get("extra_schaden", 0)) + 1
			aktive_boni["schnellere_nachladung"] = minf(0.35, float(aktive_boni.get("schnellere_nachladung", 0.0)) + 0.08)


static func naechste_welle_vorbereiten(bonus_id: String = "") -> Dictionary:
	if bonus_id != "":
		bonus_auswahlen(bonus_id)
	aktuelle_welle += 1
	return welle_konfiguration(aktuelle_welle)


static func welle_konfiguration(welle: int) -> Dictionary:
	var w := maxi(1, welle)
	var basis: Dictionary = gegner()

	var gegner_anzahl := freie_arena_bot_anzahl(w, schwierigkeit)

	var motto := "Standard-Angriff"
	var hp_mult := 1.0 + (w - 1) * 0.22
	var dmg_mult := 1.0 + (w - 1) * 0.14
	var spd_mult := minf(1.50, 1.0 + (w - 1) * 0.05)

	var ki_stufe := 1
	if w >= 4:
		ki_stufe = 3
	elif w >= 2:
		ki_stufe = 2

	var freigeschaltete_typen := mini(SCHUSSARTEN_KATALOG.size(), 2 + w)
	var moegliche_drohnen_munition: Array[String] = []
	for i in range(freigeschaltete_typen):
		moegliche_drohnen_munition.append(SCHUSSARTEN_KATALOG[i])

	var drohne_intervall := maxf(7.5, 15.0 - float(w) * 0.9)
	var drohne_max_aktiv := 1 if w < 4 else 2

	if w % 5 == 0:
		motto = "Stahlwall & Flanke"
		ki_stufe = 3
		hp_mult *= 1.35
		dmg_mult *= 1.15
		drohne_intervall = maxf(6.5, drohne_intervall * 0.85)
	elif w % 3 == 0:
		motto = "Schnelle Flanke"
		ki_stufe = maxi(ki_stufe, 2)
		hp_mult *= 0.85
		spd_mult *= 1.25

	var rollen: Array[String] = ["flankierer"]
	if gegner_anzahl >= 2:
		if motto == "Stahlwall & Flanke":
			rollen = ["schwerer_anker", "flankierer"]
		elif motto == "Schnelle Flanke":
			rollen = ["vorstoss", "flankierer"]
		else:
			rollen = ["schuetze", "flankierer"]

	var bonus_optionen: Array[Dictionary] = [
		{
			"id": "munition_paket",
			"titel": "+Spezialmunition",
			"beschreibung": "Fügt Munition hinzu (bestehendes Inventar bleibt komplett erhalten)",
		},
		{
			"id": "reparatur_schild",
			"titel": "Reaktivschild",
			"beschreibung": "+2 Schildladungen für harte Wellen & 2er-Teams",
		},
		{
			"id": "feuerkraft",
			"titel": "Feuerleitung",
			"beschreibung": "+1 Schaden & schnellere Nachladung",
		},
	]

	return {
		"welle": w,
		"schwierigkeit": schwierigkeit,
		"motto": motto,
		"gegner_anzahl": gegner_anzahl,
		"rollen": rollen,
		"ki_stufe": ki_stufe,
		"vorhalt_faktor": clampf(0.20 + (w - 1) * 0.16, 0.20, 0.95),
		"ausweich_chance": clampf(0.15 + (w - 1) * 0.12, 0.15, 0.80),
		"schuss_cooldown": maxf(0.45, 1.40 - (w - 1) * 0.10),
		"gegner_leben": maxi(1, int(round(float(basis.get("leben", 5)) * hp_mult))),
		"gegner_schaden": maxi(1, int(round(float(basis.get("schaden", 1)) * dmg_mult))),
		"gegner_tempo": float(basis.get("tempo", 160.0)) * spd_mult,
		"versorgungsdrohne": {
			"aktiv": true,
			"intervall": drohne_intervall,
			"max_gleichzeitig": drohne_max_aktiv,
			"reparatur": 2,
			"moegliche_munition": moegliche_drohnen_munition,
		},
		"inventar_limit": MAX_SCHUSSARTEN,
		"inventar_belegt": spezial_munition.size(),
		"munition": spezial_munition.duplicate(true),
		"aktive_schussart": aktive_schussart,
		"boni": aktive_boni.duplicate(true),
		"bonus_auswahl": bonus_optionen,
	}


static func zeichne(c: CanvasItem, d: Dictionary) -> void:
	if d.is_empty() or not is_instance_valid(c) or not c.is_inside_tree():
		return
	var b: float = float(d.get("breite", 16.0))
	var r: float = float(d.get("rohr", 34.0))
	var ketten_col: Color = d.get("ketten", Color(0.15, 0.16, 0.20, 1.0))
	var koerper_col: Color = d.get("koerper", Color(0.25, 0.65, 0.35, 1.0))
	var turm_col: Color = d.get("turm", Color(0.45, 0.85, 0.50, 1.0))

	var barrel_w: float = 9.0 if r >= 42.0 else 7.0
	var barrel_rect := Rect2(-barrel_w * 0.5, -10.0 - r, barrel_w, r)
	c.draw_rect(barrel_rect, COL_BARREL, true)
	c.draw_rect(barrel_rect, COL_OUTLINE, false, 1.5)
	c.draw_rect(Rect2(-barrel_w * 0.5 - 1.0, -10.0 - r, barrel_w + 2.0, 4.0), COL_MUZZLE, true)

	var left_track := Rect2(-b - 8.0, -30.0, 9.0, 60.0)
	var right_track := Rect2(b - 1.0, -30.0, 9.0, 60.0)
	c.draw_rect(left_track, ketten_col, true)
	c.draw_rect(right_track, ketten_col, true)
	c.draw_rect(left_track, COL_OUTLINE, false, 1.5)
	c.draw_rect(right_track, COL_OUTLINE, false, 1.5)

	var step_y: float = -24.0
	while step_y <= 24.0:
		c.draw_rect(Rect2(left_track.position.x + 1.5, step_y, 6.0, 2.0), COL_HIGHLIGHT, true)
		c.draw_rect(Rect2(right_track.position.x + 1.5, step_y, 6.0, 2.0), COL_HIGHLIGHT, true)
		step_y += 8.0

	var hull := Rect2(-b, -26.0, b * 2.0, 52.0)
	c.draw_rect(hull, koerper_col, true)
	c.draw_rect(Rect2(-b + 2.0, -24.0, b * 2.0 - 4.0, 5.0), COL_HIGHLIGHT, true)
	c.draw_rect(hull, COL_OUTLINE, false, 1.8)

	c.draw_circle(Vector2.ZERO, 13.0, COL_OUTLINE)
	c.draw_circle(Vector2.ZERO, 11.5, turm_col)
	c.draw_arc(Vector2.ZERO, 11.5, 0.0, TAU, 24, COL_HIGHLIGHT, 1.2)
	c.draw_circle(Vector2(0.0, 2.0), 4.5, koerper_col.darkened(0.25))

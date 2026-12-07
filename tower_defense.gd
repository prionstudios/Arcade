extends Node2D

const MAIN_MENU_PATH := "res://Hauptordner/main_menu.tscn"
const SPIEL_SCHLUESSEL := "kernverteidigung"
const SPIEL_GROESSE := Vector2(1100.0, 720.0)
const MAX_TURM_LEVEL := 5

const WELLEN_OPTIONEN := [10, 20, 30, 0]
const SCHWIERIGKEIT_KEYS := ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD"]

const COL_SPACE_BG := Color(0.05, 0.06, 0.10, 1.0)
const COL_PANEL := Color(0.08, 0.10, 0.17, 0.96)
const COL_MAP_BG := Color(0.06, 0.08, 0.14, 1.0)
const COL_BORDER := Color(0.24, 0.88, 0.98, 0.65)
const COL_BORDER_SOFT := Color(0.24, 0.88, 0.98, 0.28)
const COL_ACCENT := Color(1.0, 0.82, 0.25, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_MUTED := Color(0.66, 0.73, 0.85, 1.0)

var zustand: String = "start"

var auswahl_schwierigkeit: int = 1
var auswahl_wellen: int = 1
var auswahl_auto: bool = true

var schwierigkeit: int = 1
var wellen_ziel: int = 20
var auto_wellen: bool = true

var gegner_hp_mult: float = 1.0
var gegner_tempo_mult: float = 1.0
var belohnung_mult: float = 1.0

var geld: int = 230
var leben: int = 20
var max_leben: int = 20
var welle: int = 0
var besiegt: int = 0

var gewonnen: bool = false
var welle_aktiv: bool = false
var tempo: float = 1.0

var _revive_laedt: bool = false
var _score_uebermittelt: bool = false
var _final_score_wert: int = 0
var _rekord_status_key: String = ""
var _rekord_status_args: Array = []
var _sync_hinweis_key: String = ""
var _sync_hinweis_args: Array = []

var spawn_rest: int = 0
var spawn_gesamt: int = 0
var spawn_index: int = 0
var spawn_timer: float = 0.0
var spawn_abstand: float = 0.8
var wellen_pause: float = -1.0

var impuls_cooldown: float = 0.0
var reparatur_cooldown: float = 0.0

var animation_zeit: float = 0.0
var hinweis_key: String = ""
var hinweis_args: Array = []
var hinweis_timer: float = 0.0

var bau_typ: int = 0
var ausgewaehlter_turm: int = -1

var weg := PackedVector2Array()
var weg_laengen: Array[float] = []
var weg_gesamt: float = 0.0

var bauplaetze: Array[Vector2] = []
var tuerme: Array[Dictionary] = []
var gegner: Array[Dictionary] = []
var effekte: Array[Dictionary] = []
var turm_typen: Array[Dictionary] = []

var bau_knoepfe: Array[Rect2] = []
var schwierigkeit_knoepfe: Array[Rect2] = []
var wellen_knoepfe: Array[Rect2] = []

var _musik_spieler: AudioStreamPlayer
var _musik_stream: AudioStreamWAV
var _sfx_spieler: AudioStreamPlayer
var _schuss_spieler: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

var r_beenden := Rect2(880.0, 12.0, 200.0, 40.0)

var r_start_auto := Rect2(300.0, 419.0, 500.0, 44.0)
var r_start := Rect2(350.0, 500.0, 400.0, 62.0)

var r_upgrade := Rect2(830.0, 420.0, 250.0, 38.0)
var r_verkaufen := Rect2(830.0, 466.0, 250.0, 34.0)
var r_welle := Rect2(830.0, 512.0, 250.0, 42.0)
var r_tempo := Rect2(830.0, 564.0, 250.0, 38.0)
var r_auto := Rect2(830.0, 612.0, 250.0, 38.0)

var r_impuls := Rect2(20.0, 609.0, 230.0, 43.0)
var r_reparatur := Rect2(270.0, 609.0, 230.0, 43.0)

var r_ende_revive := Rect2(350.0, 376.0, 400.0, 44.0)
var r_ende_neustart := Rect2(350.0, 430.0, 400.0, 46.0)
var r_ende_startmenue := Rect2(350.0, 486.0, 400.0, 46.0)


func _ready() -> void:
	randomize()
	_erstelle_audio()
	_verbinde_overlay_audio()
	_verbinde_overlay_sprache()
	_erstelle_turm_typen()
	_erstelle_karte()
	_erstelle_knoepfe()
	zustand = "start"
	refresh_translations()
	_musik_synchronisieren()


func _ads_manager() -> Node:
	if has_node("/root/AdsManager"):
		return get_node("/root/AdsManager")
	return null


func _kann_revive_anbieten() -> bool:
	if zustand != "ende" or gewonnen:
		return false
	var ads := _ads_manager()
	if ads == null or not ads.has_method("can_show_revive_ad"):
		return false
	return bool(ads.call("can_show_revive_ad", true))


func _starte_revive_werbung() -> void:
	if _revive_laedt or not _kann_revive_anbieten():
		return
	var ads := _ads_manager()
	if ads == null or not ads.has_method("request_revive_ad"):
		return

	_revive_laedt = true
	queue_redraw()

	ads.call("request_revive_ad", true)
	var rewarded := false
	if ads.has_signal("rewarded_finished"):
		rewarded = bool(await ads.rewarded_finished)

	_revive_laedt = false
	if rewarded and zustand == "ende" and not gewonnen:
		on_revive()
	else:
		queue_redraw()


func on_revive() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false

	leben = mini(max_leben, 5)
	gewonnen = false
	welle_aktiv = false
	spawn_rest = 0
	spawn_gesamt = 0
	spawn_timer = 0.0
	wellen_pause = 9.0 if auto_wellen else -1.0
	_revive_laedt = false
	_score_uebermittelt = false
	_final_score_wert = 0
	_setze_rekord_status("")
	_setze_sync_hinweis("")

	# Gegner am Ende des Weges entfernen, damit der Spieler Luft zum Verteidigen hat
	for i in range(gegner.size() - 1, -1, -1):
		if float(gegner[i]["dist"]) >= weg_gesamt * 0.75:
			gegner.remove_at(i)

	zustand = "spiel"
	_effekt_kreis(Vector2(783.0, 480.0), Color("#85f2a3"), 95.0, 0.75)
	_spiele_sfx("reparatur")
	_musik_synchronisieren()
	_meldung("TD_MSG_CORE_REPAIRED", [], 3.5)
	queue_redraw()


func _verbinde_overlay_sprache() -> void:
	var ov := _overlay()
	if ov != null and ov.has_signal("language_changed"):
		if not ov.language_changed.is_connected(_on_overlay_sprache_geaendert):
			ov.language_changed.connect(_on_overlay_sprache_geaendert)


func _on_overlay_sprache_geaendert(_locale_code: String) -> void:
	refresh_translations()


func refresh_translations() -> void:
	queue_redraw()


func _formatiere_key(key: String, args: Array = []) -> String:
	if key.is_empty():
		return ""
	var basis := tr(key)
	if basis.is_empty():
		basis = key
	if args.is_empty():
		return basis
	return basis % args


func _schwierigkeit_name(idx: int) -> String:
	var clamped := clampi(idx, 0, SCHWIERIGKEIT_KEYS.size() - 1)
	return tr(SCHWIERIGKEIT_KEYS[clamped])


func _turm_name(typ_idx: int) -> String:
	var typ: Dictionary = turm_typen[clampi(typ_idx, 0, turm_typen.size() - 1)]
	return tr(String(typ["name_key"]))


func _turm_text(typ_idx: int) -> String:
	var typ: Dictionary = turm_typen[clampi(typ_idx, 0, turm_typen.size() - 1)]
	return tr(String(typ["text_key"]))


func _overlay() -> Node:
	if has_node("/root/GameOverlay"):
		return get_node("/root/GameOverlay")
	return null


func _highscore_manager() -> Node:
	if has_node("/root/HighscoreManager"):
		return get_node("/root/HighscoreManager")
	return get_tree().root.find_child("HighscoreManager", true, false)


func _schwierigkeit_index() -> int:
	var ov := _overlay()
	if ov != null and "difficulty" in ov:
		return clampi(int(ov.difficulty), 0, 2)
	return clampi(schwierigkeit, 0, 2)


func _berechne_runden_score() -> int:
	var basis := besiegt * 15 + welle * 60 + maxi(0, leben) * 20 + maxi(0, geld)
	if gewonnen:
		basis += 250 + wellen_ziel * 10
	return maxi(0, basis)


func _setze_rekord_status(key: String, args: Array = []) -> void:
	_rekord_status_key = key
	_rekord_status_args = args.duplicate()


func _setze_sync_hinweis(key: String, args: Array = []) -> void:
	_sync_hinweis_key = key
	_sync_hinweis_args = args.duplicate()


func _uebermittle_runden_highscore() -> void:
	if _score_uebermittelt:
		return
	_score_uebermittelt = true

	var final_score := _berechne_runden_score()
	_final_score_wert = final_score
	var diff_idx := _schwierigkeit_index()

	var ov := _overlay()
	if ov != null and ov.has_method("record_score"):
		ov.call("record_score", final_score, diff_idx, SPIEL_SCHLUESSEL)

	var hm := _highscore_manager()
	if hm == null:
		_setze_rekord_status("TD_HM_MISSING")
		_setze_sync_hinweis("TD_HM_HINT")
		return

	var alter_rekord := int(hm.call("get_local_best", diff_idx, SPIEL_SCHLUESSEL)) if hm.has_method("get_local_best") else 0
	var ist_neuer_rekord := false
	if hm.has_method("submit_run_score"):
		ist_neuer_rekord = bool(hm.call("submit_run_score", final_score, diff_idx, SPIEL_SCHLUESSEL))

	var neuer_rekord := int(hm.call("get_local_best", diff_idx, SPIEL_SCHLUESSEL)) if hm.has_method("get_local_best") else maxi(alter_rekord, final_score)
	var eingeloggt := bool(hm.get("is_logged_in")) if "is_logged_in" in hm else false

	if ist_neuer_rekord:
		_setze_rekord_status("TD_NEW_RECORD", [neuer_rekord, alter_rekord])
	else:
		_setze_rekord_status("TD_RECORD_KEPT", [neuer_rekord, neuer_rekord])

	_setze_sync_hinweis("TD_SYNC_ONLINE" if eingeloggt else "TD_SYNC_LOCAL")


func _verbinde_overlay_audio() -> void:
	var ov := _overlay()
	if ov == null:
		return
	if ov.has_signal("music_volume_changed") and not ov.music_volume_changed.is_connected(_on_overlay_audio_geaendert):
		ov.music_volume_changed.connect(_on_overlay_audio_geaendert)
	if ov.has_signal("sfx_volume_changed") and not ov.sfx_volume_changed.is_connected(_on_overlay_audio_geaendert):
		ov.sfx_volume_changed.connect(_on_overlay_audio_geaendert)
	if ov.has_signal("sound_changed") and not ov.sound_changed.is_connected(_on_overlay_sound_geaendert):
		ov.sound_changed.connect(_on_overlay_sound_geaendert)
	_lautstaerken_anwenden()


func _on_overlay_audio_geaendert(_vol: int) -> void:
	_lautstaerken_anwenden()
	_musik_synchronisieren()


func _on_overlay_sound_geaendert(_aktiv: bool) -> void:
	_lautstaerken_anwenden()
	_musik_synchronisieren()


func _musik_vol_0_100() -> int:
	var ov := _overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "music_volume" in ov:
			return clampi(int(ov.music_volume), 0, 100)
	return 80


func _sfx_vol_0_100() -> int:
	var ov := _overlay()
	if ov != null:
		if "sound" in ov and not bool(ov.sound):
			return 0
		if "sfx_volume" in ov:
			return clampi(int(ov.sfx_volume), 0, 100)
	return 80


func _vol_zu_db(vol: int, basis_skala: float) -> float:
	var ov := _overlay()
	if ov != null and ov.has_method("volume_to_db"):
		return float(ov.volume_to_db(vol, basis_skala))
	var g := clampi(vol, 0, 100)
	if g <= 0 or basis_skala <= 0.0:
		return -80.0
	return linear_to_db(maxf((float(g) / 100.0) * basis_skala, 0.0001))


func _lautstaerken_anwenden() -> void:
	var m_vol := _musik_vol_0_100()
	var s_vol := _sfx_vol_0_100()

	if is_instance_valid(_musik_spieler):
		if m_vol <= 0:
			_musik_spieler.volume_db = -80.0
			if _musik_spieler.playing:
				_musik_spieler.stop()
		else:
			_musik_spieler.volume_db = _vol_zu_db(m_vol, 0.22)

	if is_instance_valid(_sfx_spieler):
		if s_vol <= 0:
			_sfx_spieler.volume_db = -80.0
			if _sfx_spieler.playing:
				_sfx_spieler.stop()
		else:
			_sfx_spieler.volume_db = _vol_zu_db(s_vol, 0.55)

	if is_instance_valid(_schuss_spieler):
		if s_vol <= 0:
			_schuss_spieler.volume_db = -80.0
			if _schuss_spieler.playing:
				_schuss_spieler.stop()
		else:
			_schuss_spieler.volume_db = _vol_zu_db(s_vol, 0.24)


func _erstelle_audio() -> void:
	_sfx_spieler = AudioStreamPlayer.new()
	add_child(_sfx_spieler)

	_schuss_spieler = AudioStreamPlayer.new()
	add_child(_schuss_spieler)

	var namen := [
		"bauen",
		"upgrade",
		"verkaufen",
		"schuss_0",
		"schuss_1",
		"schuss_2",
		"schuss_3",
		"gegner_tot",
		"welle_start",
		"welle_klar",
		"impuls",
		"reparatur",
		"kern_treffer",
		"sieg",
		"niederlage"
	]
	for n in namen:
		_sfx_cache[n] = _baue_sfx(n)

	_musik_stream = _baue_musik_loop()
	_musik_spieler = AudioStreamPlayer.new()
	_musik_spieler.stream = _musik_stream
	_musik_spieler.finished.connect(_on_musik_beendet)
	add_child(_musik_spieler)
	_lautstaerken_anwenden()


func _on_musik_beendet() -> void:
	if not is_inside_tree() or not is_instance_valid(_musik_spieler):
		return
	if _musik_vol_0_100() <= 0:
		return
	if _musik_spieler.stream == null and _musik_stream != null:
		_musik_spieler.stream = _musik_stream
	if _musik_spieler.stream != null:
		_musik_spieler.play()


func _baue_sfx(n: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.10
	match n:
		"bauen": dur = 0.09
		"upgrade": dur = 0.18
		"verkaufen": dur = 0.11
		"schuss_0": dur = 0.045
		"schuss_1": dur = 0.11
		"schuss_2": dur = 0.085
		"schuss_3": dur = 0.095
		"gegner_tot": dur = 0.12
		"welle_start": dur = 0.16
		"welle_klar": dur = 0.24
		"impuls": dur = 0.25
		"reparatur": dur = 0.20
		"kern_treffer": dur = 0.18
		"sieg": dur = 0.34
		"niederlage": dur = 0.38

	var samples := maxi(1, int(mix_rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase := 0.0

	for i in samples:
		var prog := float(i) / float(samples)
		var env := (1.0 - prog) * minf(1.0, prog * 30.0)
		var raw := 0.0

		match n:
			"bauen":
				phase += TAU * lerpf(320.0, 580.0, prog) / float(mix_rate)
				raw = sin(phase) * 0.26
			"upgrade":
				var f := 440.0 if prog < 0.35 else (554.37 if prog < 0.7 else 659.25)
				phase += TAU * f / float(mix_rate)
				raw = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * 0.30
			"verkaufen":
				phase += TAU * lerpf(540.0, 310.0, prog) / float(mix_rate)
				raw = sin(phase) * 0.22
			"schuss_0":
				phase += TAU * lerpf(980.0, 460.0, prog) / float(mix_rate)
				raw = (absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0) * 0.20
			"schuss_1":
				phase += TAU * lerpf(190.0, 58.0, prog * prog) / float(mix_rate)
				raw = (sin(phase) * 0.75 + (absf((fposmod(phase * 1.5, TAU) / TAU) * 4.0 - 2.0) - 1.0) * 0.25) * 0.34
			"schuss_2":
				phase += TAU * lerpf(620.0, 260.0, prog) / float(mix_rate)
				raw = (sin(phase) * 0.65 + sin(phase * 2.5) * 0.35) * 0.25
			"schuss_3":
				phase += TAU * lerpf(1240.0, 340.0, prog) / float(mix_rate)
				raw = sin(phase) * 0.26
			"gegner_tot":
				phase += TAU * lerpf(240.0, 85.0, prog) / float(mix_rate)
				raw = (absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0) * 0.26
			"welle_start":
				var f := 330.0 if prog < 0.5 else 495.0
				phase += TAU * f / float(mix_rate)
				raw = sin(phase) * 0.28
			"welle_klar":
				var f := 523.25 if prog < 0.33 else (659.25 if prog < 0.66 else 783.99)
				phase += TAU * f / float(mix_rate)
				raw = (sin(phase) * 0.7 + sin(phase * 1.5) * 0.3) * 0.30
			"impuls":
				phase += TAU * lerpf(740.0, 120.0, prog) / float(mix_rate)
				raw = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.4) * 0.36
			"reparatur":
				var f := 493.88 if prog < 0.5 else 739.99
				phase += TAU * f / float(mix_rate)
				raw = sin(phase) * 0.28
			"kern_treffer":
				phase += TAU * lerpf(185.0, 62.0, prog) / float(mix_rate)
				raw = (absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0) * 0.36
			"sieg":
				var f := 523.25 if prog < 0.25 else (659.25 if prog < 0.5 else (783.99 if prog < 0.75 else 1046.5))
				phase += TAU * f / float(mix_rate)
				raw = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * 0.32
			"niederlage":
				phase += TAU * lerpf(290.0, 68.0, prog * prog) / float(mix_rate)
				raw = (absf((fposmod(phase, TAU) / TAU) * 4.0 - 2.0) - 1.0) * 0.34

		var v := clampi(int(raw * env * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _baue_musik_loop() -> AudioStreamWAV:
	var mix_rate := 22050
	var bpm := 112.0
	var beat_dur := 60.0 / bpm
	var beats := 32
	var total_dur := beat_dur * float(beats)
	var samples := maxi(1, int(mix_rate * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)

	var bass_noten := [82.41, 82.41, 98.0, 110.0, 123.47, 110.0, 98.0, 73.42]
	var arp_noten := [329.63, 392.0, 493.88, 659.25, 493.88, 392.0, 440.0, 392.0]
	var akkorde := [
		[164.81, 246.94, 329.63],
		[146.83, 220.0, 293.66],
		[130.81, 196.0, 261.63],
		[123.47, 185.0, 246.94]
	]

	var p_bass := 0.0
	var p_arp := 0.0
	var p_a1 := 0.0
	var p_a2 := 0.0
	var p_a3 := 0.0

	for i in samples:
		var t := float(i) / float(mix_rate)
		var beat_pos := t / beat_dur
		var step := int(beat_pos * 2.0) % 8
		var frac := fposmod(beat_pos * 2.0, 1.0)
		var ak_idx := int(beat_pos / 8.0) % 4
		var ak: Array = akkorde[ak_idx]

		p_bass += TAU * float(bass_noten[step]) / float(mix_rate)
		p_arp += TAU * float(arp_noten[step]) / float(mix_rate)
		p_a1 += TAU * float(ak[0]) / float(mix_rate)
		p_a2 += TAU * float(ak[1]) / float(mix_rate)
		p_a3 += TAU * float(ak[2]) / float(mix_rate)

		var env := 1.0 - frac * 0.72
		var pad := (sin(p_a1) + sin(p_a2) * 0.65 + sin(p_a3) * 0.45) * 0.065
		var bass := sin(p_bass) * env * 0.13
		var arp := sin(p_arp) * env * 0.065

		var mix := clampf(pad + bass + arp, -0.85, 0.85)
		pcm.encode_s16(i * 2, int(mix * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _musik_synchronisieren() -> void:
	_lautstaerken_anwenden()
	if not is_inside_tree() or not is_instance_valid(_musik_spieler):
		return
	if _musik_vol_0_100() <= 0:
		if _musik_spieler.playing:
			_musik_spieler.stop()
		return
	if _musik_spieler.stream == null and _musik_stream != null:
		_musik_spieler.stream = _musik_stream
	if not _musik_spieler.playing:
		_musik_spieler.play()


func _spiele_sfx(n: String) -> void:
	if not is_inside_tree() or _sfx_vol_0_100() <= 0:
		return
	var st: AudioStream = _sfx_cache.get(n, null)
	if st == null:
		return
	if n.begins_with("schuss_"):
		if is_instance_valid(_schuss_spieler):
			_schuss_spieler.stream = st
			_schuss_spieler.play()
		return
	if is_instance_valid(_sfx_spieler):
		_sfx_spieler.stream = st
		_sfx_spieler.play()


func _beenden_zum_hauptmenue() -> void:
	if is_instance_valid(_musik_spieler) and _musik_spieler.playing:
		_musik_spieler.stop()
	get_tree().paused = false
	var ov := _overlay()
	if ov != null:
		if "in_game" in ov:
			ov.in_game = false
		if "busy" in ov:
			ov.busy = false
		if "last_scene" in ov:
			ov.last_scene = null
		if "pause_panel" in ov and ov.pause_panel != null:
			ov.pause_panel.hide()
		if "pause_button" in ov and ov.pause_button != null:
			ov.pause_button.hide()
		if "countdown_label" in ov and ov.countdown_label != null:
			ov.countdown_label.hide()

	call_deferred("_lade_hauptmenue_szene")


func _lade_hauptmenue_szene() -> void:
	var ov := _overlay()
	if ov != null and ov.has_method("quit_to_menu"):
		ov.quit_to_menu()
		return
	var err := get_tree().change_scene_to_file(MAIN_MENU_PATH)
	if err != OK:
		push_error("Fehler beim Laden von %s: %d" % [MAIN_MENU_PATH, err])


func _erstelle_knoepfe() -> void:
	bau_knoepfe.clear()
	schwierigkeit_knoepfe.clear()
	wellen_knoepfe.clear()

	for i in range(4):
		bau_knoepfe.append(
			Rect2(
				830.0,
				110.0 + float(i) * 50.0,
				250.0,
				44.0
			)
		)

	for i in range(3):
		schwierigkeit_knoepfe.append(
			Rect2(
				200.0 + float(i) * 240.0,
				210.0,
				220.0,
				54.0
			)
		)

	for i in range(4):
		wellen_knoepfe.append(
			Rect2(
				160.0 + float(i) * 200.0,
				335.0,
				180.0,
				54.0
			)
		)


func _erstelle_turm_typen() -> void:
	turm_typen = [
		{
			"name_key": "TD_TOWER_RAPID_NAME",
			"preis": 65,
			"schaden": 8.0,
			"reichweite": 145.0,
			"intervall": 0.32,
			"farbe": Color("#f7d154"),
			"text_key": "TD_TOWER_RAPID_DESC"
		},
		{
			"name_key": "TD_TOWER_EXPLOSIVE_NAME",
			"preis": 100,
			"schaden": 27.0,
			"reichweite": 155.0,
			"intervall": 1.25,
			"farbe": Color("#ff9857"),
			"text_key": "TD_TOWER_EXPLOSIVE_DESC"
		},
		{
			"name_key": "TD_TOWER_PULSE_NAME",
			"preis": 80,
			"schaden": 4.0,
			"reichweite": 125.0,
			"intervall": 0.90,
			"farbe": Color("#70dcff"),
			"text_key": "TD_TOWER_PULSE_DESC"
		},
		{
			"name_key": "TD_TOWER_PIERCE_NAME",
			"preis": 125,
			"schaden": 42.0,
			"reichweite": 220.0,
			"intervall": 1.40,
			"farbe": Color("#d99cff"),
			"text_key": "TD_TOWER_PIERCE_DESC"
		}
	]


func _erstelle_karte() -> void:
	weg = PackedVector2Array([
		Vector2(-25.0, 210.0),
		Vector2(160.0, 210.0),
		Vector2(160.0, 420.0),
		Vector2(360.0, 420.0),
		Vector2(360.0, 150.0),
		Vector2(570.0, 150.0),
		Vector2(570.0, 480.0),
		Vector2(790.0, 480.0)
	])

	weg_laengen.clear()
	weg_gesamt = 0.0

	for i in range(weg.size() - 1):
		var laenge := weg[i].distance_to(weg[i + 1])
		weg_laengen.append(laenge)
		weg_gesamt += laenge

	bauplaetze = [
		Vector2(85.0, 140.0),
		Vector2(85.0, 315.0),
		Vector2(235.0, 295.0),
		Vector2(245.0, 490.0),
		Vector2(285.0, 135.0),
		Vector2(435.0, 255.0),
		Vector2(455.0, 85.0),
		Vector2(645.0, 155.0),
		Vector2(645.0, 320.0),
		Vector2(480.0, 430.0),
		Vector2(465.0, 550.0),
		Vector2(700.0, 555.0)
	]


func _starte_partie(aus_startmenue: bool = true) -> void:
	if aus_startmenue:
		schwierigkeit = auswahl_schwierigkeit
		wellen_ziel = int(WELLEN_OPTIONEN[auswahl_wellen])
		auto_wellen = auswahl_auto

	match schwierigkeit:
		0:
			geld = 300
			max_leben = 25
			gegner_hp_mult = 0.78
			gegner_tempo_mult = 0.90
			belohnung_mult = 1.10

		1:
			geld = 230
			max_leben = 20
			gegner_hp_mult = 1.0
			gegner_tempo_mult = 1.0
			belohnung_mult = 1.0

		2:
			geld = 200
			max_leben = 15
			gegner_hp_mult = 1.30
			gegner_tempo_mult = 1.08
			belohnung_mult = 1.0

	leben = max_leben
	welle = 0
	besiegt = 0
	gewonnen = false
	welle_aktiv = false
	tempo = 1.0
	_revive_laedt = false
	_score_uebermittelt = false
	_final_score_wert = 0
	_setze_rekord_status("")
	_setze_sync_hinweis("")

	spawn_rest = 0
	spawn_gesamt = 0
	spawn_index = 0
	spawn_timer = 0.0
	wellen_pause = -1.0

	impuls_cooldown = 0.0
	reparatur_cooldown = 0.0

	bau_typ = 0
	ausgewaehlter_turm = -1

	tuerme.clear()
	gegner.clear()
	effekte.clear()

	zustand = "spiel"
	_musik_synchronisieren()

	_meldung("TD_MSG_BUILD_HINT", [], 6.0)


func _zum_startmenue() -> void:
	zustand = "start"
	welle_aktiv = false
	_revive_laedt = false
	tuerme.clear()
	gegner.clear()
	effekte.clear()
	ausgewaehlter_turm = -1
	hinweis_key = ""
	hinweis_args.clear()
	hinweis_timer = 0.0
	queue_redraw()


func _zeichen_skala() -> float:
	var vp := get_viewport_rect().size

	return maxf(
		0.001,
		minf(
			vp.x / SPIEL_GROESSE.x,
			vp.y / SPIEL_GROESSE.y
		)
	)


func _zeichen_offset() -> Vector2:
	return (
		get_viewport_rect().size
		- SPIEL_GROESSE * _zeichen_skala()
	) * 0.5


func _zu_spiel_position(pos: Vector2) -> Vector2:
	return (pos - _zeichen_offset()) / _zeichen_skala()


func _input(event: InputEvent) -> void:
	if not is_inside_tree() or get_tree().paused:
		return

	var vp := get_viewport()
	if vp == null:
		return

	if event is InputEventMouseButton and event.device == -1:
		vp.set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			var war_beenden := r_beenden.has_point(_zu_spiel_position(event.position))
			_klick(_zu_spiel_position(event.position))
			if war_beenden or not is_inside_tree():
				return
			vp = get_viewport()
			if vp != null:
				vp.set_input_as_handled()

	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var war_beenden := r_beenden.has_point(_zu_spiel_position(event.position))
			_klick(_zu_spiel_position(event.position))
			if war_beenden or not is_inside_tree():
				return
			vp = get_viewport()
			if vp != null:
				vp.set_input_as_handled()

	elif event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				_beenden_zum_hauptmenue()
				return


func _klick(pos: Vector2) -> void:
	if not Rect2(Vector2.ZERO, SPIEL_GROESSE).has_point(pos):
		return

	if r_beenden.has_point(pos):
		_beenden_zum_hauptmenue()
		return

	match zustand:
		"start":
			_klick_startmenue(pos)
		"ende":
			_klick_ende(pos)
		"spiel":
			_klick_spiel(pos)

	queue_redraw()


func _klick_startmenue(pos: Vector2) -> void:
	for i in range(schwierigkeit_knoepfe.size()):
		if schwierigkeit_knoepfe[i].has_point(pos):
			auswahl_schwierigkeit = i
			_spiele_sfx("bauen")
			return

	for i in range(wellen_knoepfe.size()):
		if wellen_knoepfe[i].has_point(pos):
			auswahl_wellen = i
			_spiele_sfx("bauen")
			return

	if r_start_auto.has_point(pos):
		auswahl_auto = not auswahl_auto
		_spiele_sfx("bauen")
		return

	if r_start.has_point(pos):
		_spiele_sfx("welle_start")
		_starte_partie(true)


func _klick_ende(pos: Vector2) -> void:
	if _revive_laedt:
		return
	if _kann_revive_anbieten() and r_ende_revive.has_point(pos):
		_starte_revive_werbung()
		return
	if r_ende_neustart.has_point(pos):
		_spiele_sfx("welle_start")
		_starte_partie(false)
	elif r_ende_startmenue.has_point(pos):
		_spiele_sfx("verkaufen")
		_zum_startmenue()


func _klick_spiel(pos: Vector2) -> void:
	if r_tempo.has_point(pos):
		tempo = 2.0 if tempo == 1.0 else 1.0
		_spiele_sfx("bauen")
		return

	if r_auto.has_point(pos):
		auto_wellen = not auto_wellen
		_spiele_sfx("bauen")

		if not welle_aktiv and welle > 0:
			wellen_pause = 9.0 if auto_wellen else -1.0

		return

	if r_impuls.has_point(pos):
		energieimpuls()
		return

	if r_reparatur.has_point(pos):
		_reparieren()
		return

	for i in range(bau_knoepfe.size()):
		if bau_knoepfe[i].has_point(pos):
			bau_typ = i
			ausgewaehlter_turm = -1
			_spiele_sfx("bauen")

			_meldung("TD_MSG_TOWER_SELECTED", [_turm_name(i)])
			return

	if r_upgrade.has_point(pos):
		_upgrade_turm()
		return

	if r_verkaufen.has_point(pos):
		_verkaufe_turm()
		return

	if r_welle.has_point(pos):
		if not welle_aktiv:
			_starte_welle()
		return

	for i in range(tuerme.size()):
		var turm_pos: Vector2 = tuerme[i]["pos"]

		if pos.distance_to(turm_pos) <= 31.0:
			ausgewaehlter_turm = i
			_spiele_sfx("bauen")
			return

	for i in range(bauplaetze.size()):
		if pos.distance_to(bauplaetze[i]) <= 32.0:
			if _turm_auf_bauplatz(i) == -1:
				_baue_turm(i)
			return

	ausgewaehlter_turm = -1


func _turm_auf_bauplatz(platz: int) -> int:
	for i in range(tuerme.size()):
		if int(tuerme[i]["platz"]) == platz:
			return i

	return -1


func _auswahl_gueltig() -> bool:
	return (
		ausgewaehlter_turm >= 0
		and ausgewaehlter_turm < tuerme.size()
	)


func _baue_turm(platz: int) -> void:
	var typ: Dictionary = turm_typen[bau_typ]
	var preis := int(typ["preis"])

	if geld < preis:
		_meldung("TD_MSG_NO_COINS")
		return

	geld -= preis

	tuerme.append({
		"platz": platz,
		"pos": bauplaetze[platz],
		"typ": bau_typ,
		"level": 1,
		"cooldown": 0.0,
		"winkel": -PI * 0.5,
		"investiert": preis
	})

	ausgewaehlter_turm = tuerme.size() - 1
	_spiele_sfx("bauen")
	_meldung("TD_MSG_TOWER_BUILT", [_turm_name(bau_typ)])


func _upgrade_preis(turm: Dictionary) -> int:
	var typ: Dictionary = turm_typen[int(turm["typ"])]

	return int(
		float(typ["preis"])
		* (0.65 + float(turm["level"]) * 0.40)
	)


func _upgrade_turm() -> void:
	if not _auswahl_gueltig():
		_meldung("TD_MSG_SELECT_TOWER_FIRST")
		return

	var turm: Dictionary = tuerme[ausgewaehlter_turm]

	if int(turm["level"]) >= MAX_TURM_LEVEL:
		_meldung("TD_MSG_MAX_LEVEL")
		return

	var preis := _upgrade_preis(turm)

	if geld < preis:
		_meldung("TD_MSG_NO_COINS_UPGRADE")
		return

	geld -= preis
	turm["level"] = int(turm["level"]) + 1
	turm["investiert"] = int(turm["investiert"]) + preis

	_spiele_sfx("upgrade")
	_meldung("TD_MSG_TOWER_UPGRADED", [int(turm["level"])])


func _verkaufe_turm() -> void:
	if not _auswahl_gueltig():
		_meldung("TD_MSG_SELECT_TOWER_FIRST")
		return

	var turm: Dictionary = tuerme[ausgewaehlter_turm]
	var rueckgabe := int(float(turm["investiert"]) * 0.70)

	geld += rueckgabe
	tuerme.remove_at(ausgewaehlter_turm)
	ausgewaehlter_turm = -1

	_spiele_sfx("verkaufen")
	_meldung("TD_MSG_TOWER_SOLD", [rueckgabe])


func _turm_werte(turm: Dictionary) -> Dictionary:
	var typ: Dictionary = turm_typen[int(turm["typ"])]
	var stufe := float(int(turm["level"]) - 1)

	return {
		"schaden": float(typ["schaden"]) * (1.0 + stufe * 0.65),
		"reichweite": float(typ["reichweite"]) + stufe * 13.0,
		"intervall": float(typ["intervall"]) / (1.0 + stufe * 0.16),
		"radius": 52.0 + stufe * 8.0,
		"slow": maxf(0.25, 0.58 - stufe * 0.07)
	}


func _reparieren() -> void:
	if leben >= max_leben:
		_meldung("TD_MSG_CORE_FULL")
		return

	if reparatur_cooldown > 0.0:
		_meldung("TD_MSG_REPAIR_COOLDOWN")
		return

	if geld < 45:
		_meldung("TD_MSG_REPAIR_COST")
		return

	geld -= 45
	leben = mini(max_leben, leben + 3)
	reparatur_cooldown = 20.0

	_effekt_kreis(
		Vector2(783.0, 480.0),
		Color("#85f2a3"),
		75.0,
		0.60
	)

	_spiele_sfx("reparatur")
	_meldung("TD_MSG_CORE_REPAIRED")


func energieimpuls() -> void:
	if not welle_aktiv or gegner.is_empty():
		_meldung("TD_MSG_PULSE_DURING_WAVE")
		return

	if impuls_cooldown > 0.0:
		_meldung("TD_MSG_PULSE_COOLDOWN")
		return

	if geld < 60:
		_meldung("TD_MSG_PULSE_COST")
		return

	geld -= 60
	impuls_cooldown = 30.0

	var schaden := 45.0 + float(welle) * 7.0

	for g in gegner:
		_schaden_an_gegner(g, schaden, true)

		if float(g["slow_timer"]) <= 0.0:
			g["slow_faktor"] = 0.45
		else:
			g["slow_faktor"] = minf(
				float(g["slow_faktor"]),
				0.45
			)

		g["slow_timer"] = 2.0

	_effekt_kreis(
		Vector2(400.0, 320.0),
		Color("#9ae9ff"),
		530.0,
		0.65
	)

	_entferne_besiegte_gegner()
	_spiele_sfx("impuls")
	_meldung("TD_MSG_PULSE_USED")


func _starte_welle() -> void:
	if welle_aktiv or zustand != "spiel":
		return

	if wellen_ziel > 0 and welle >= wellen_ziel:
		return

	welle += 1
	welle_aktiv = true
	wellen_pause = -1.0

	spawn_gesamt = mini(70, 8 + welle * 2)
	spawn_rest = spawn_gesamt
	spawn_index = 0
	spawn_timer = 0.20
	spawn_abstand = maxf(
		0.30,
		0.95 - float(welle) * 0.025
	)

	_spiele_sfx("welle_start")

	if welle % 5 == 0:
		_meldung("TD_MSG_BOSS_WAVE", [welle], 4.0)
	else:
		_meldung("TD_MSG_WAVE_START", [welle], 3.0)


func _spawn_gegner() -> void:
	var art := "normal"

	if welle % 5 == 0 and spawn_index == spawn_gesamt - 1:
		art = "boss"
	elif welle >= 4 and spawn_index % 8 == 6:
		art = "regenerator"
	elif welle >= 3 and spawn_index % 5 == 3:
		art = "panzer"
	elif welle >= 2 and spawn_index % 3 == 1:
		art = "schnell"

	var faktor := pow(1.13, float(welle - 1))
	var hp := 36.0 * faktor * gegner_hp_mult
	var geschwindigkeit := 48.0
	var belohnung := 8
	var ruestung := 0.0
	var radius := 11.0
	var farbe := Color("#f18c78")
	var basis_schaden := 1
	var regeneration := 0.0

	match art:
		"schnell":
			hp *= 0.65
			geschwindigkeit = 83.0
			belohnung = 9
			radius = 9.0
			farbe = Color("#ffd76e")

		"panzer":
			hp *= 2.30
			geschwindigkeit = 33.0
			belohnung = 15
			ruestung = 0.45
			radius = 15.0
			farbe = Color("#b6a8d9")
			basis_schaden = 2

		"regenerator":
			hp *= 1.40
			geschwindigkeit = 43.0
			belohnung = 13
			radius = 12.0
			farbe = Color("#78dfa6")
			regeneration = hp * 0.025

		"boss":
			hp *= 11.0
			geschwindigkeit = 26.0
			belohnung = 90 + welle * 3
			ruestung = 0.30
			radius = 23.0
			farbe = Color("#ff526d")
			basis_schaden = 5

	geschwindigkeit *= (
		1.0 + minf(float(welle - 1) * 0.009, 0.45)
	) * gegner_tempo_mult

	gegner.append({
		"art": art,
		"dist": 0.0,
		"pos": weg[0],
		"hp": hp,
		"max_hp": hp,
		"tempo": geschwindigkeit,
		"geld": maxi(
			1,
			int(round(float(belohnung) * belohnung_mult))
		),
		"ruestung": ruestung,
		"radius": radius,
		"farbe": farbe,
		"basis_schaden": basis_schaden,
		"regeneration": regeneration,
		"slow_timer": 0.0,
		"slow_faktor": 1.0,
		"treffer": 0.0
	})

	spawn_index += 1
	spawn_rest -= 1


func _weg_position(distanz: float) -> Vector2:
	var rest := maxf(distanz, 0.0)

	for i in range(weg_laengen.size()):
		var laenge := weg_laengen[i]

		if rest <= laenge:
			return weg[i].lerp(
				weg[i + 1],
				rest / maxf(laenge, 0.001)
			)

		rest -= laenge

	return weg[weg.size() - 1]


func _process(delta: float) -> void:
	animation_zeit += delta

	if zustand != "spiel":
		queue_redraw()
		return

	hinweis_timer = maxf(hinweis_timer - delta, 0.0)

	var spiel_delta := minf(delta, 0.10) * tempo

	impuls_cooldown = maxf(
		impuls_cooldown - spiel_delta,
		0.0
	)
	reparatur_cooldown = maxf(
		reparatur_cooldown - spiel_delta,
		0.0
	)

	_update_effekte(spiel_delta)

	if welle_aktiv:
		_update_spawns(spiel_delta)
		_update_gegner(spiel_delta)

		if zustand == "spiel":
			_update_tuerme(spiel_delta)
			_entferne_besiegte_gegner()

			if spawn_rest == 0 and gegner.is_empty():
				_welle_geschafft()

	elif auto_wellen and wellen_pause >= 0.0:
		wellen_pause -= spiel_delta

		if wellen_pause <= 0.0:
			_starte_welle()

	queue_redraw()


func _update_spawns(delta: float) -> void:
	if spawn_rest <= 0:
		return

	spawn_timer -= delta

	while spawn_timer <= 0.0 and spawn_rest > 0:
		_spawn_gegner()
		spawn_timer += spawn_abstand


func _update_gegner(delta: float) -> void:
	for i in range(gegner.size() - 1, -1, -1):
		var g: Dictionary = gegner[i]

		if float(g["hp"]) <= 0.0:
			continue

		g["treffer"] = maxf(
			float(g["treffer"]) - delta,
			0.0
		)

		if float(g["regeneration"]) > 0.0:
			g["hp"] = minf(
				float(g["max_hp"]),
				float(g["hp"]) + float(g["regeneration"]) * delta
			)

		var bewegungs_faktor := 1.0

		if float(g["slow_timer"]) > 0.0:
			g["slow_timer"] = maxf(
				float(g["slow_timer"]) - delta,
				0.0
			)
			bewegungs_faktor = float(g["slow_faktor"])
		else:
			g["slow_faktor"] = 1.0

		g["dist"] = (
			float(g["dist"])
			+ float(g["tempo"]) * bewegungs_faktor * delta
		)

		g["pos"] = _weg_position(float(g["dist"]))

		if float(g["dist"]) >= weg_gesamt:
			leben = maxi(
				0,
				leben - int(g["basis_schaden"])
			)

			_effekt_kreis(
				Vector2(780.0, 480.0),
				Color("#ff6475"),
				45.0,
				0.35
			)

			gegner.remove_at(i)

			if leben <= 0:
				gewonnen = false
				zustand = "ende"
				_uebermittle_runden_highscore()
				_spiele_sfx("niederlage")
				return
			else:
				_spiele_sfx("kern_treffer")


func _finde_ziel(pos: Vector2, reichweite: float) -> int:
	var ziel := -1
	var weitester_fortschritt := -1.0

	for i in range(gegner.size()):
		var g: Dictionary = gegner[i]

		if float(g["hp"]) <= 0.0:
			continue

		var g_pos: Vector2 = g["pos"]

		if pos.distance_to(g_pos) > reichweite:
			continue

		if float(g["dist"]) > weitester_fortschritt:
			weitester_fortschritt = float(g["dist"])
			ziel = i

	return ziel


func _update_tuerme(delta: float) -> void:
	for turm in tuerme:
		turm["cooldown"] = maxf(
			float(turm["cooldown"]) - delta,
			0.0
		)

		var werte := _turm_werte(turm)
		var pos: Vector2 = turm["pos"]

		var ziel_idx := _finde_ziel(
			pos,
			float(werte["reichweite"])
		)

		if ziel_idx == -1:
			continue

		var ziel_pos: Vector2 = gegner[ziel_idx]["pos"]
		turm["winkel"] = (ziel_pos - pos).angle()

		if float(turm["cooldown"]) > 0.0:
			continue

		turm["cooldown"] = float(werte["intervall"])
		_turm_feuert(turm, ziel_idx, werte)


func _turm_feuert(
	turm: Dictionary,
	ziel_idx: int,
	werte: Dictionary
) -> void:
	var typ_idx := int(turm["typ"])
	var typ: Dictionary = turm_typen[typ_idx]
	var pos: Vector2 = turm["pos"]
	var ziel_pos: Vector2 = gegner[ziel_idx]["pos"]
	var farbe: Color = typ["farbe"]
	var schaden := float(werte["schaden"])

	_effekt_linie(pos, ziel_pos, farbe)
	_spiele_sfx("schuss_%d" % typ_idx)

	match typ_idx:
		0:
			_schaden_an_gegner(
				gegner[ziel_idx], schaden, false
			)

		1:
			var radius := float(werte["radius"])
			_effekt_kreis(ziel_pos, farbe, radius, 0.30)

			for g in gegner:
				var g_pos: Vector2 = g["pos"]

				if g_pos.distance_to(ziel_pos) <= radius:
					_schaden_an_gegner(g, schaden, false)

		2:
			var reichweite := float(werte["reichweite"])
			_effekt_kreis(pos, farbe, reichweite, 0.38)

			for g in gegner:
				if float(g["hp"]) <= 0.0:
					continue

				var g_pos: Vector2 = g["pos"]

				if pos.distance_to(g_pos) <= reichweite:
					_schaden_an_gegner(g, schaden, false)

					if float(g["slow_timer"]) <= 0.0:
						g["slow_faktor"] = float(werte["slow"])
					else:
						g["slow_faktor"] = minf(
							float(g["slow_faktor"]),
							float(werte["slow"])
						)

					g["slow_timer"] = 1.50

		3:
			_schaden_an_gegner(
				gegner[ziel_idx], schaden, true
			)


func _schaden_an_gegner(
	g: Dictionary,
	schaden: float,
	ignoriert_ruestung: bool
) -> void:
	if float(g["hp"]) <= 0.0:
		return

	var faktor := 1.0

	if not ignoriert_ruestung:
		faktor -= float(g["ruestung"])

	g["hp"] = float(g["hp"]) - maxf(1.0, schaden * faktor)
	g["treffer"] = 0.10


func _entferne_besiegte_gegner() -> void:
	var hat_abschuss := false
	for i in range(gegner.size() - 1, -1, -1):
		var g: Dictionary = gegner[i]

		if float(g["hp"]) > 0.0:
			continue

		geld += int(g["geld"])
		besiegt += 1
		hat_abschuss = true

		var farbe: Color = g["farbe"]

		_effekt_kreis(
			g["pos"],
			farbe,
			float(g["radius"]) + 14.0,
			0.28
		)

		gegner.remove_at(i)

	if hat_abschuss:
		_spiele_sfx("gegner_tot")


func _welle_geschafft() -> void:
	welle_aktiv = false

	var bonus := 30 + welle * 5
	geld += bonus

	if welle % 5 == 0:
		leben = mini(max_leben, leben + 2)

	if wellen_ziel > 0 and welle >= wellen_ziel:
		gewonnen = true
		zustand = "ende"
		wellen_pause = -1.0
		_uebermittle_runden_highscore()
		_spiele_sfx("sieg")
		return

	wellen_pause = 9.0 if auto_wellen else -1.0
	_spiele_sfx("welle_klar")

	_meldung("TD_MSG_WAVE_CLEARED", [welle, bonus], 4.0)


func _effekt_linie(
	start: Vector2,
	ende: Vector2,
	farbe: Color
) -> void:
	effekte.append({
		"art": "linie",
		"start": start,
		"ende": ende,
		"farbe": farbe,
		"timer": 0.14,
		"dauer": 0.14
	})


func _effekt_kreis(
	pos: Vector2,
	farbe: Color,
	radius: float,
	dauer: float
) -> void:
	effekte.append({
		"art": "kreis",
		"pos": pos,
		"farbe": farbe,
		"radius": radius,
		"timer": dauer,
		"dauer": dauer
	})


func _update_effekte(delta: float) -> void:
	for i in range(effekte.size() - 1, -1, -1):
		effekte[i]["timer"] = float(effekte[i]["timer"]) - delta

		if float(effekte[i]["timer"]) <= 0.0:
			effekte.remove_at(i)


func _meldung(key: String, args: Array = [], dauer: float = 2.5) -> void:
	hinweis_key = key
	hinweis_args = args.duplicate()
	hinweis_timer = dauer
	queue_redraw()


func _text(
	pos: Vector2,
	text: String,
	groesse: int = 20,
	farbe: Color = COL_TEXT,
	breite: float = -1.0
) -> void:
	draw_string(
		ThemeDB.fallback_font,
		pos,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		breite,
		groesse,
		farbe
	)


func _zentrierter_text(
	rect: Rect2,
	text: String,
	groesse: int = 20,
	farbe: Color = COL_TEXT
) -> void:
	draw_string(
		ThemeDB.fallback_font,
		rect.position + Vector2(
			5.0,
			rect.size.y * 0.5 + float(groesse) * 0.35
		),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		maxf(1.0, rect.size.x - 10.0),
		groesse,
		farbe
	)


func _knopf(
	rect: Rect2,
	text: String,
	farbe: Color,
	aktiv: bool = true
) -> void:
	var fuellung := farbe if aktiv else Color(0.11, 0.14, 0.22, 0.92)
	var rand := COL_BORDER if aktiv else COL_BORDER_SOFT
	var schrift := COL_TEXT if aktiv else COL_MUTED

	draw_rect(rect, fuellung)
	draw_rect(rect, rand, false, 1.8)
	_zentrierter_text(rect, text, 18, schrift)


func _zeichne_tiefraum_sterne() -> void:
	for i in range(36):
		var sx := fmod(float(i) * 137.0 + animation_zeit * 4.0, SPIEL_GROESSE.x)
		var sy := fmod(float(i) * 89.0 + animation_zeit * 1.5, SPIEL_GROESSE.y)
		var alpha := 0.20 + 0.18 * sin(animation_zeit * 2.2 + float(i))
		draw_circle(
			Vector2(sx, sy),
			1.4 if i % 2 == 0 else 2.0,
			Color(0.85, 0.92, 1.0, alpha)
		)


func _draw() -> void:
	var vp := get_viewport_rect().size

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(Vector2.ZERO, vp), COL_SPACE_BG)

	var skala := _zeichen_skala()

	draw_set_transform(
		_zeichen_offset(),
		0.0,
		Vector2(skala, skala)
	)

	draw_rect(
		Rect2(Vector2.ZERO, SPIEL_GROESSE),
		COL_SPACE_BG
	)
	_zeichne_tiefraum_sterne()

	if turm_typen.is_empty():
		_knopf(r_beenden, tr("TD_QUIT"), Color(0.55, 0.15, 0.22, 0.95))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	if zustand == "start":
		_zeichne_startmenue()
	else:
		_zeichne_spiel()

		if zustand == "ende":
			_zeichne_ende()

	_knopf(r_beenden, tr("TD_QUIT"), Color(0.55, 0.15, 0.22, 0.95))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _zeichne_startmenue() -> void:
	for i in range(10):
		var x := 60.0 + float(i) * 120.0
		var y := 75.0 + sin(
			animation_zeit * 0.6 + float(i)
		) * 25.0

		draw_circle(
			Vector2(x, y),
			38.0,
			Color(0.24, 0.88, 0.98, 0.06)
		)

	_zentrierter_text(
		Rect2(100.0, 52.0, 900.0, 70.0),
		tr("TD_TITLE"),
		44,
		COL_ACCENT
	)

	_zentrierter_text(
		Rect2(150.0, 120.0, 800.0, 35.0),
		tr("TD_SUBTITLE"),
		22,
		COL_MUTED
	)

	_zentrierter_text(
		Rect2(200.0, 165.0, 700.0, 35.0),
		tr("TD_DIFFICULTY"),
		22,
		COL_TEXT
	)

	for i in range(schwierigkeit_knoepfe.size()):
		var farbe := Color(0.12, 0.16, 0.26, 0.95)

		if auswahl_schwierigkeit == i:
			farbe = Color(0.16, 0.34, 0.44, 0.98)

		_knopf(
			schwierigkeit_knoepfe[i],
			_schwierigkeit_name(i),
			farbe
		)

	_zentrierter_text(
		Rect2(200.0, 287.0, 700.0, 35.0),
		tr("TD_WAVES_COUNT"),
		22,
		COL_TEXT
	)

	for i in range(wellen_knoepfe.size()):
		var anzahl := int(WELLEN_OPTIONEN[i])
		var text := tr("TD_WAVES_N") % anzahl

		if anzahl == 0:
			text = tr("TD_ENDLESS")

		var farbe := Color(0.12, 0.16, 0.26, 0.95)

		if auswahl_wellen == i:
			farbe = Color(0.35, 0.27, 0.11, 0.98)

		_knopf(wellen_knoepfe[i], text, farbe)

	_knopf(
		r_start_auto,
		tr("TD_AUTO_WAVES_ON")
		if auswahl_auto
		else tr("TD_AUTO_WAVES_OFF"),
		Color(0.13, 0.18, 0.29, 0.95)
	)

	_knopf(r_start, tr("TD_START_GAME"), Color(0.14, 0.36, 0.28, 0.98))

	var beschreibung := ""

	match auswahl_schwierigkeit:
		0:
			beschreibung = tr("TD_DESC_EASY")
		1:
			beschreibung = tr("TD_DESC_NORMAL")
		2:
			beschreibung = tr("TD_DESC_HARD")

	_zentrierter_text(
		Rect2(100.0, 583.0, 900.0, 35.0),
		beschreibung,
		19,
		COL_TEXT
	)

	_zentrierter_text(
		Rect2(100.0, 630.0, 900.0, 35.0),
		tr("TD_START_INFO"),
		18,
		COL_MUTED
	)


func _zeichne_spiel() -> void:
	_zeichne_karte()
	_zeichne_reichweite()
	_zeichne_tuerme()
	_zeichne_gegner()
	_zeichne_effekte()
	_zeichne_hud()
	_zeichne_seitenleiste()
	_zeichne_faehigkeiten()

	if hinweis_timer > 0.0 and not hinweis_key.is_empty():
		draw_rect(
			Rect2(16.0, 671.0, 784.0, 34.0),
			COL_PANEL
		)
		draw_rect(
			Rect2(16.0, 671.0, 784.0, 34.0),
			COL_BORDER_SOFT,
			false,
			1.5
		)
		_text(
			Vector2(28.0, 694.0),
			_formatiere_key(hinweis_key, hinweis_args),
			16,
			COL_TEXT,
			758.0
		)


func _zeichne_karte() -> void:
	draw_rect(
		Rect2(0.0, 64.0, 810.0, 531.0),
		COL_MAP_BG
	)

	for x in range(0, 811, 40):
		draw_line(
			Vector2(float(x), 65.0),
			Vector2(float(x), 595.0),
			Color(0.24, 0.88, 0.98, 0.07),
			1.0
		)

	for y in range(78, 596, 40):
		draw_line(
			Vector2(0.0, float(y)),
			Vector2(810.0, float(y)),
			Color(0.24, 0.88, 0.98, 0.07),
			1.0
		)

	draw_polyline(weg, Color(0.03, 0.05, 0.09, 0.95), 46.0, true)
	draw_polyline(weg, Color(0.16, 0.20, 0.30, 1.0), 35.0, true)
	draw_polyline(weg, Color(1.0, 0.82, 0.25, 0.45), 2.0, true)

	draw_colored_polygon(
		PackedVector2Array([
			Vector2(12.0, 194.0),
			Vector2(34.0, 210.0),
			Vector2(12.0, 226.0)
		]),
		COL_ACCENT
	)

	for i in range(bauplaetze.size()):
		if _turm_auf_bauplatz(i) != -1:
			continue

		var pos := bauplaetze[i]

		draw_circle(pos, 25.0, Color(0.10, 0.14, 0.23, 0.92))
		draw_arc(
			pos, 25.0, 0.0, TAU, 32,
			COL_BORDER, 2.0, true
		)
		draw_line(
			pos - Vector2(8.0, 0.0),
			pos + Vector2(8.0, 0.0),
			COL_TEXT,
			2.0
		)
		draw_line(
			pos - Vector2(0.0, 8.0),
			pos + Vector2(0.0, 8.0),
			COL_TEXT,
			2.0
		)

	var kern := Vector2(783.0, 480.0)
	var puls := 0.5 + 0.5 * sin(animation_zeit * 3.0)

	draw_circle(
		kern,
		28.0 + puls * 4.0,
		Color(0.24, 0.88, 0.98, 0.18)
	)
	draw_rect(
		Rect2(
			kern - Vector2(19.0, 24.0),
			Vector2(38.0, 48.0)
		),
		Color(0.12, 0.17, 0.27, 0.98)
	)
	draw_rect(
		Rect2(
			kern - Vector2(19.0, 24.0),
			Vector2(38.0, 48.0)
		),
		COL_BORDER,
		false,
		1.8
	)
	draw_colored_polygon(
		PackedVector2Array([
			kern + Vector2(0.0, -17.0),
			kern + Vector2(11.0, 0.0),
			kern + Vector2(0.0, 17.0),
			kern + Vector2(-11.0, 0.0)
		]),
		Color("#6de4ff")
	)


func _zeichne_reichweite() -> void:
	if not _auswahl_gueltig():
		return

	var turm: Dictionary = tuerme[ausgewaehlter_turm]
	var werte := _turm_werte(turm)
	var pos: Vector2 = turm["pos"]
	var radius := float(werte["reichweite"])

	draw_circle(
		pos,
		radius,
		Color(0.24, 0.88, 0.98, 0.08)
	)
	draw_arc(
		pos, radius, 0.0, TAU, 80,
		COL_BORDER,
		1.5,
		true
	)


func _zeichne_tuerme() -> void:
	for i in range(tuerme.size()):
		var turm: Dictionary = tuerme[i]
		var typ_idx := int(turm["typ"])
		var typ: Dictionary = turm_typen[typ_idx]
		var pos: Vector2 = turm["pos"]
		var farbe: Color = typ["farbe"]
		var winkel := float(turm["winkel"])
		var richtung := Vector2(cos(winkel), sin(winkel))

		draw_circle(
			pos + Vector2(2.0, 5.0),
			24.0,
			Color(0.02, 0.03, 0.06, 0.65)
		)
		draw_circle(pos, 23.0, Color(0.14, 0.18, 0.27, 1.0))
		draw_circle(pos, 17.0, farbe.darkened(0.25))

		match typ_idx:
			0:
				var seitlich := richtung.orthogonal() * 4.0

				draw_line(
					pos + seitlich,
					pos + richtung * 28.0 + seitlich,
					Color("#d5dee4"),
					5.0
				)
				draw_line(
					pos - seitlich,
					pos + richtung * 28.0 - seitlich,
					Color("#d5dee4"),
					5.0
				)

			1:
				draw_line(
					pos,
					pos + richtung * 27.0,
					Color("#d5dee4"),
					12.0
				)

			2:
				draw_arc(
					pos, 13.0, 0.0, TAU, 24,
					Color("#d6f7ff"), 3.0, true
				)
				draw_circle(pos, 5.0, Color.WHITE)

			3:
				draw_line(
					pos,
					pos + richtung * 35.0,
					Color("#e9d6ff"),
					5.0
				)

		if i == ausgewaehlter_turm:
			draw_arc(
				pos, 28.0, 0.0, TAU, 40,
				COL_ACCENT, 2.5, true
			)

		var level := int(turm["level"])

		for stufe in range(level):
			draw_circle(
				pos + Vector2(
					-float(level - 1) * 4.0
					+ float(stufe) * 8.0,
					29.0
				),
				2.5,
				COL_ACCENT
			)


func _zeichne_gegner() -> void:
	for g in gegner:
		var pos: Vector2 = g["pos"]
		var radius := float(g["radius"])
		var farbe: Color = g["farbe"]

		if float(g["treffer"]) > 0.0:
			farbe = Color.WHITE

		draw_circle(
			pos + Vector2(2.0, 4.0),
			radius + 1.0,
			Color(0.0, 0.0, 0.0, 0.35)
		)

		if String(g["art"]) == "schnell":
			draw_colored_polygon(
				PackedVector2Array([
					pos + Vector2(0.0, -radius),
					pos + Vector2(radius, radius),
					pos + Vector2(-radius, radius)
				]),
				farbe
			)
		else:
			draw_rect(
				Rect2(
					pos - Vector2(radius, radius),
					Vector2(radius * 2.0, radius * 2.0)
				),
				farbe
			)

		if float(g["ruestung"]) > 0.0:
			draw_rect(
				Rect2(
					pos - Vector2(radius, radius),
					Vector2(radius * 2.0, radius * 2.0)
				),
				Color("#e1e6ed"),
				false,
				2.0
			)

		draw_circle(
			pos,
			maxf(2.0, radius * 0.25),
			Color(0.08, 0.10, 0.16, 1.0)
		)

		if String(g["art"]) == "regenerator":
			draw_line(
				pos - Vector2(5.0, 0.0),
				pos + Vector2(5.0, 0.0),
				Color.WHITE,
				2.0
			)
			draw_line(
				pos - Vector2(0.0, 5.0),
				pos + Vector2(0.0, 5.0),
				Color.WHITE,
				2.0
			)

		if float(g["slow_timer"]) > 0.0:
			draw_arc(
				pos, radius + 4.0, 0.0, TAU, 24,
				Color("#7be9ff"), 2.0, true
			)

		var breite := maxf(24.0, radius * 2.2)
		var hp_anteil := clampf(
			float(g["hp"]) / float(g["max_hp"]),
			0.0,
			1.0
		)
		var balken_pos := pos + Vector2(
			-breite * 0.5,
			-radius - 10.0
		)

		draw_rect(
			Rect2(balken_pos, Vector2(breite, 4.0)),
			Color(0.12, 0.08, 0.14, 0.95)
		)
		draw_rect(
			Rect2(
				balken_pos,
				Vector2(breite * hp_anteil, 4.0)
			),
			Color("#8be384")
		)

		if String(g["art"]) == "boss":
			_text(
				pos + Vector2(-21.0, -radius - 17.0),
				tr("TD_BOSS"),
				13,
				Color("#ffb6bf")
			)


func _zeichne_effekte() -> void:
	for effekt in effekte:
		var rest := clampf(
			float(effekt["timer"]) / float(effekt["dauer"]),
			0.0,
			1.0
		)

		var farbe: Color = effekt["farbe"]
		farbe.a = rest

		if String(effekt["art"]) == "linie":
			draw_line(
				effekt["start"],
				effekt["ende"],
				farbe,
				3.0,
				true
			)
		else:
			var radius := float(effekt["radius"]) * (
				0.30 + (1.0 - rest) * 0.70
			)

			draw_arc(
				effekt["pos"],
				radius,
				0.0,
				TAU,
				40,
				farbe,
				3.0,
				true
			)


func _zeichne_hud() -> void:
	draw_rect(
		Rect2(0.0, 0.0, 1100.0, 64.0),
		COL_PANEL
	)
	draw_line(
		Vector2(0.0, 64.0),
		Vector2(1100.0, 64.0),
		COL_BORDER,
		2.0
	)

	_text(
		Vector2(18.0, 27.0),
		tr("TD_TITLE"),
		21,
		COL_ACCENT
	)
	_text(
		Vector2(18.0, 50.0),
		_schwierigkeit_name(schwierigkeit),
		14,
		COL_MUTED
	)
	_text(
		Vector2(300.0, 38.0),
		tr("TD_COINS") % geld,
		20,
		COL_ACCENT
	)
	_text(
		Vector2(470.0, 38.0),
		tr("TD_CORE") % [leben, max_leben],
		20,
		Color("#a5edbb")
	)

	var wellen_text := tr("TD_WAVE_CUR") % welle

	if wellen_ziel > 0:
		wellen_text += "/%d" % wellen_ziel
	else:
		wellen_text += " | %s" % tr("TD_ENDLESS")

	_text(Vector2(650.0, 38.0), wellen_text, 20, COL_TEXT)


func _zeichne_seitenleiste() -> void:
	draw_rect(
		Rect2(810.0, 64.0, 290.0, 656.0),
		COL_PANEL
	)
	draw_line(
		Vector2(810.0, 64.0),
		Vector2(810.0, 720.0),
		COL_BORDER,
		2.0
	)

	_text(Vector2(830.0, 94.0), tr("TD_SELECT_TOWER"), 21, COL_ACCENT)

	for i in range(turm_typen.size()):
		var typ: Dictionary = turm_typen[i]
		var farbe: Color = typ["farbe"]
		var rect := bau_knoepfe[i]

		draw_rect(rect, Color(0.12, 0.15, 0.25, 0.96))
		draw_rect(
			Rect2(
				rect.position,
				Vector2(6.0, rect.size.y)
			),
			farbe
		)

		if bau_typ == i:
			draw_rect(rect, farbe, false, 2.0)
		else:
			draw_rect(rect, COL_BORDER_SOFT, false, 1.0)

		_text(
			rect.position + Vector2(15.0, 28.0),
			_turm_name(i),
			18,
			farbe,
			172.0
		)
		_text(
			rect.position + Vector2(191.0, 28.0),
			"%d" % int(typ["preis"]),
			18,
			COL_ACCENT
		)

	if _auswahl_gueltig():
		var turm: Dictionary = tuerme[ausgewaehlter_turm]
		var typ_idx := int(turm["typ"])
		var werte := _turm_werte(turm)
		var level := int(turm["level"])

		_text(
			Vector2(830.0, 337.0),
			tr("TD_TOWER_LEVEL") % [_turm_name(typ_idx), level],
			18,
			COL_TEXT,
			250.0
		)
		_text(
			Vector2(830.0, 362.0),
			tr("TD_DAMAGE") % int(werte["schaden"]),
			16,
			COL_TEXT
		)
		_text(
			Vector2(830.0, 386.0),
			tr("TD_RANGE") % int(werte["reichweite"]),
			16,
			COL_TEXT
		)
		_text(
			Vector2(830.0, 407.0),
			_turm_text(typ_idx),
			12,
			COL_MUTED,
			250.0
		)

		var upgrade_text := tr("TD_MAX_LEVEL")

		if level < MAX_TURM_LEVEL:
			upgrade_text = tr("TD_UPGRADE") % _upgrade_preis(turm)

		_knopf(
			r_upgrade,
			upgrade_text,
			Color(0.14, 0.35, 0.27, 0.96),
			level < MAX_TURM_LEVEL
		)
		_knopf(
			r_verkaufen,
			tr("TD_SELL") % int(float(turm["investiert"]) * 0.70),
			Color(0.38, 0.22, 0.14, 0.96)
		)
	else:
		_text(
			Vector2(830.0, 340.0),
			tr("TD_TAP_SPOT"),
			17,
			COL_TEXT
		)
		_text(
			Vector2(830.0, 372.0),
			_turm_text(bau_typ),
			13,
			COL_MUTED,
			250.0
		)
		_text(
			Vector2(830.0, 399.0),
			tr("TD_TAP_TOWER_INFO"),
			12,
			COL_MUTED,
			250.0
		)

		_knopf(
			r_upgrade,
			tr("TD_SELECT_TOWER_BTN"),
			Color(0.14, 0.35, 0.27, 0.96),
			false
		)
		_knopf(
			r_verkaufen,
			tr("TD_SELL_BTN"),
			Color(0.38, 0.22, 0.14, 0.96),
			false
		)

	var wellen_text := tr("TD_START_WAVE_1")

	if welle_aktiv:
		wellen_text = tr("TD_ENEMIES_LEFT") % (
			gegner.size() + spawn_rest
		)
	elif welle > 0:
		if auto_wellen and wellen_pause >= 0.0:
			wellen_text = tr("TD_NEXT_IN") % maxi(
				0,
				int(ceil(wellen_pause))
			)
		else:
			wellen_text = tr("TD_START_NEXT_WAVE")

	_knopf(
		r_welle,
		wellen_text,
		Color(0.14, 0.33, 0.48, 0.96),
		not welle_aktiv
	)
	_knopf(
		r_tempo,
		tr("TD_SPEED") % int(tempo),
		Color(0.20, 0.18, 0.38, 0.96)
	)
	_knopf(
		r_auto,
		tr("TD_AUTO_SHORT_ON")
		if auto_wellen
		else tr("TD_AUTO_SHORT_OFF"),
		Color(0.13, 0.18, 0.29, 0.96)
	)

	_text(
		Vector2(830.0, 680.0),
		tr("TD_BOSS_EVERY_5"),
		15,
		COL_MUTED
	)
	_text(
		Vector2(830.0, 703.0),
		tr("TD_DEFEATED") % besiegt,
		15,
		COL_MUTED
	)


func _zeichne_faehigkeiten() -> void:
	draw_rect(
		Rect2(0.0, 595.0, 810.0, 70.0),
		COL_PANEL
	)
	draw_line(
		Vector2(0.0, 595.0),
		Vector2(810.0, 595.0),
		COL_BORDER,
		2.0
	)

	var impuls_text := tr("TD_PULSE_COST_BTN") % 60
	var reparatur_text := tr("TD_REPAIR_COST_BTN") % 45

	if impuls_cooldown > 0.0:
		impuls_text = tr("TD_PULSE_CD") % int(
			ceil(impuls_cooldown)
		)

	if reparatur_cooldown > 0.0:
		reparatur_text = tr("TD_REPAIR_CD") % int(
			ceil(reparatur_cooldown)
		)

	_knopf(
		r_impuls,
		impuls_text,
		Color(0.14, 0.31, 0.46, 0.96),
		impuls_cooldown <= 0.0
	)
	_knopf(
		r_reparatur,
		reparatur_text,
		Color(0.14, 0.35, 0.27, 0.96),
		reparatur_cooldown <= 0.0
	)

	_text(
		Vector2(525.0, 628.0),
		tr("TD_PULSE_HINT"),
		15,
		COL_TEXT
	)
	_text(
		Vector2(525.0, 650.0),
		tr("TD_BOSS_BONUS_HINT"),
		12,
		COL_MUTED
	)


func _zeichne_ende() -> void:
	draw_rect(
		Rect2(Vector2.ZERO, SPIEL_GROESSE),
		Color(0.02, 0.03, 0.06, 0.85)
	)

	var fenster := Rect2(280.0, 155.0, 540.0, 405.0)

	draw_rect(fenster, COL_PANEL)
	draw_rect(fenster, COL_BORDER, false, 2.0)

	var titel := tr("TD_CORE_DESTROYED")
	var farbe := Color("#ff6475")

	if gewonnen:
		titel = tr("TD_DEFENSE_WON")
		farbe = Color("#85f2a3")

	_zentrierter_text(
		Rect2(300.0, 164.0, 500.0, 38.0),
		titel,
		26,
		farbe
	)
	var shown_score := _final_score_wert if _score_uebermittelt else _berechne_runden_score()
	_zentrierter_text(
		Rect2(310.0, 204.0, 480.0, 28.0),
		tr("TD_ROUND_SCORE") % shown_score,
		22,
		COL_ACCENT
	)
	if not _rekord_status_key.is_empty():
		_zentrierter_text(
			Rect2(310.0, 234.0, 480.0, 24.0),
			_formatiere_key(_rekord_status_key, _rekord_status_args),
			18,
			COL_TEXT
		)
	if not _sync_hinweis_key.is_empty():
		_zentrierter_text(
			Rect2(310.0, 258.0, 480.0, 22.0),
			_formatiere_key(_sync_hinweis_key, _sync_hinweis_args),
			15,
			COL_BORDER
		)
	_zentrierter_text(
		Rect2(310.0, 284.0, 480.0, 24.0),
		tr("TD_END_SUMMARY") % [
			_schwierigkeit_name(schwierigkeit),
			welle,
			besiegt
		],
		18,
		COL_TEXT
	)
	_zentrierter_text(
		Rect2(310.0, 310.0, 480.0, 22.0),
		tr("TD_END_LIVES") % leben,
		16,
		COL_MUTED
	)

	if _kann_revive_anbieten():
		var ads := _ads_manager()
		var rem: int = int(ads.call("get_remaining_revives")) if (ads != null and ads.has_method("get_remaining_revives")) else 3
		var rev_label: String = tr("REVIVE_LOADING") if _revive_laedt else (tr("REVIVE_BTN") % rem)
		_knopf(
			r_ende_revive,
			rev_label,
			Color(0.08, 0.24, 0.30, 0.98),
			not _revive_laedt
		)

	_knopf(
		r_ende_neustart,
		tr("TD_RESTART_SAME"),
		Color(0.14, 0.33, 0.48, 0.96),
		not _revive_laedt
	)
	_knopf(
		r_ende_startmenue,
		tr("TD_TO_START_MENU"),
		Color(0.15, 0.19, 0.30, 0.96),
		not _revive_laedt
	)

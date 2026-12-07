extends Node

const GEWINN_PFAD := "res://Sound FX Starter Pack Vol. 1/UI & Menus/Achievement.wav"
const ADDON_ORDNER := "res://Sound FX Starter Pack Vol. 1"
const GEWINN_DATEI := "Achievement.wav"
const GEWINN_LAUTSTAERKE_DB := -8.0

var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_player = AudioStreamPlayer.new()
	_player.bus = &"Master"
	_player.volume_db = GEWINN_LAUTSTAERKE_DB
	add_child(_player)

	var pfad := GEWINN_PFAD
	if not ResourceLoader.exists(pfad):
		pfad = _finde_datei(ADDON_ORDNER, GEWINN_DATEI)

	if pfad != "" and ResourceLoader.exists(pfad):
		_player.stream = load(pfad)
	else:
		push_warning("Gewinn-Sound nicht gefunden: " + GEWINN_PFAD)


func spiele_gewinn() -> void:
	if not is_inside_tree() or not is_instance_valid(_player) or _player.stream == null:
		return

	var db := GEWINN_LAUTSTAERKE_DB
	if has_node("/root/GameOverlay"):
		var ov := get_node("/root/GameOverlay")
		if "sound" in ov and not bool(ov.sound):
			return
		if "sfx_volume" in ov:
			var s_vol := clampi(int(ov.sfx_volume), 0, 100)
			if s_vol <= 0:
				return
			if ov.has_method("volume_to_db"):
				db = float(ov.volume_to_db(s_vol, 0.5))

	_player.volume_db = db
	_player.stop()
	_player.play()


func _finde_datei(ordner: String, dateiname: String) -> String:
	var dir := DirAccess.open(ordner)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var eintrag := dir.get_next()
	while eintrag != "":
		if not eintrag.begins_with("."):
			var vollpfad := ordner.path_join(eintrag)
			if dir.current_is_dir():
				var treffer := _finde_datei(vollpfad, dateiname)
				if treffer != "":
					dir.list_dir_end()
					return treffer
			elif eintrag == dateiname:
				dir.list_dir_end()
				return vollpfad
		eintrag = dir.get_next()
	dir.list_dir_end()
	return ""

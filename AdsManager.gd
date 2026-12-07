extends Node

signal interstitial_finished(success: bool)
signal rewarded_finished(rewarded: bool)
signal revive_limit_updated(remaining: int, max_per_hour: int)

const ADMOB_APP_ID: String = "ca-app-pub-7422407266713517~7956428249"
const INTERSTITIAL_AD_UNIT_ID: String = "" # Hier bei Bedarf die echte Interstitial-ID (ca-app-pub-.../...) eintragen
const REWARDED_AD_UNIT_ID: String = "ca-app-pub-7422407266713517/6169024656"

# Offizielle Google-Test-IDs für Entwicklung & Tests (verhindert ungültige Impressionen)
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Für echte Release-APK auf false setzen (während Entwicklung auf true lassen)
const USE_TEST_IDS: bool = true

const MENU_AD_COOLDOWN_SEC: float = 150.0 # 2,5 Minuten = 150 Sekunden
const MAX_REVIVES_PER_HOUR: int = 3
const HOUR_IN_SEC: float = 3600.0

var _last_menu_ad_time_sec: float = -INF
var _revive_timestamps_sec: Array[float] = []
var _is_initialized: bool = false
var _active_interstitial: Object = null
var _active_rewarded: Object = null


func _ready() -> void:
	_init_admob_if_available()


func _init_admob_if_available() -> void:
	if _is_initialized:
		return
	if ClassDB.class_exists("MobileAds"):
		var mobile_ads: Object = ClassDB.instantiate("MobileAds")
		if mobile_ads != null and mobile_ads.has_method("initialize"):
			mobile_ads.call("initialize")
	_is_initialized = true


func _get_effective_interstitial_id() -> String:
	if USE_TEST_IDS:
		return TEST_INTERSTITIAL_ID
	return INTERSTITIAL_AD_UNIT_ID


func _get_effective_rewarded_id() -> String:
	if USE_TEST_IDS:
		return TEST_REWARDED_ID
	return REWARDED_AD_UNIT_ID


func _get_now_sec() -> float:
	# Monotone Zeit in Sekunden (unabhängig von Systemuhr-Änderungen)
	return Time.get_ticks_msec() / 1000.0


func _prune_expired_revives(now: float) -> void:
	var changed: bool = false
	while not _revive_timestamps_sec.is_empty():
		if now - _revive_timestamps_sec[0] >= HOUR_IN_SEC:
			_revive_timestamps_sec.pop_front()
			changed = true
		else:
			break
	if changed:
		revive_limit_updated.emit(get_remaining_revives(), MAX_REVIVES_PER_HOUR)


# --- 1. HAUPTMENÜ-WERBUNG (alle 2,5 Minuten bei Rückkehr ins Hauptmenü) ---

func on_returned_to_main_menu() -> void:
	var now: float = _get_now_sec()
	if now - _last_menu_ad_time_sec >= MENU_AD_COOLDOWN_SEC:
		_last_menu_ad_time_sec = now
		_show_interstitial_ad("main_menu")


func get_menu_ad_remaining_seconds() -> float:
	var elapsed: float = _get_now_sec() - _last_menu_ad_time_sec
	return maxf(0.0, MENU_AD_COOLDOWN_SEC - elapsed)


# --- 2. WIEDERBELEBEN-WERBUNG (max. 3x pro Stunde, nur gegen Bots) ---

func can_show_revive_ad(is_against_bots: bool) -> bool:
	if not is_against_bots:
		return false
	_prune_expired_revives(_get_now_sec())
	return _revive_timestamps_sec.size() < MAX_REVIVES_PER_HOUR


func get_remaining_revives() -> int:
	_prune_expired_revives(_get_now_sec())
	return maxi(0, MAX_REVIVES_PER_HOUR - _revive_timestamps_sec.size())


func request_revive_ad(is_against_bots: bool) -> void:
	if not can_show_revive_ad(is_against_bots):
		rewarded_finished.emit(false)
		return

	_show_rewarded_ad("revive")


# --- INTERNE AD-SDK-ANBINDUNG (Poing Studios AdMob 5.1.0) ---

func _show_interstitial_ad(placement: String) -> void:
	_init_admob_if_available()
	var unit_id: String = _get_effective_interstitial_id()
	print("[AdManager] Interstitial für: ", placement, " | Unit: ", unit_id)

	if unit_id.is_empty():
		interstitial_finished.emit(false)
		return

	if not ClassDB.class_exists("InterstitialAd") or not ClassDB.class_exists("AdRequest"):
		await get_tree().create_timer(0.1).timeout
		interstitial_finished.emit(true)
		return

	var ad_request: Object = ClassDB.instantiate("AdRequest")
	var interstitial: Object = ClassDB.instantiate("InterstitialAd")
	_active_interstitial = interstitial

	if interstitial == null:
		_active_interstitial = null
		interstitial_finished.emit(false)
		return

	if interstitial.has_signal("ad_failed_to_load"):
		interstitial.connect("ad_failed_to_load", func(_err: Variant = null) -> void:
			_active_interstitial = null
			interstitial_finished.emit(false)
		, CONNECT_ONE_SHOT)

	if interstitial.has_signal("ad_dismissed_full_screen_content"):
		interstitial.connect("ad_dismissed_full_screen_content", func() -> void:
			_active_interstitial = null
			interstitial_finished.emit(true)
		, CONNECT_ONE_SHOT)

	if interstitial.has_signal("ad_loaded"):
		interstitial.connect("ad_loaded", func() -> void:
			if interstitial != null and interstitial.has_method("show"):
				interstitial.call("show")
		, CONNECT_ONE_SHOT)

	if interstitial.has_method("load"):
		interstitial.call("load", unit_id, ad_request)
	else:
		_active_interstitial = null
		interstitial_finished.emit(false)


func _show_rewarded_ad(placement: String) -> void:
	_init_admob_if_available()
	var unit_id: String = _get_effective_rewarded_id()
	print("[AdManager] Rewarded für: ", placement, " | Unit: ", unit_id)

	if unit_id.is_empty():
		rewarded_finished.emit(false)
		return

	var user_earned_reward: bool = false

	if not ClassDB.class_exists("RewardedAd") or not ClassDB.class_exists("AdRequest"):
		user_earned_reward = await _mock_rewarded_flow()
	else:
		user_earned_reward = await _run_poing_rewarded_ad(unit_id)

	if user_earned_reward and placement == "revive":
		var now: float = _get_now_sec()
		_prune_expired_revives(now)
		if _revive_timestamps_sec.size() < MAX_REVIVES_PER_HOUR:
			_revive_timestamps_sec.append(now)
			revive_limit_updated.emit(get_remaining_revives(), MAX_REVIVES_PER_HOUR)

	rewarded_finished.emit(user_earned_reward)


func _run_poing_rewarded_ad(unit_id: String) -> bool:
	var ad_request: Object = ClassDB.instantiate("AdRequest")
	var rewarded_ad: Object = ClassDB.instantiate("RewardedAd")
	_active_rewarded = rewarded_ad

	var earned: bool = false
	var done: bool = false

	if rewarded_ad == null:
		_active_rewarded = null
		return false

	if rewarded_ad.has_signal("user_earned_reward"):
		rewarded_ad.connect("user_earned_reward", func(_reward: Variant = null) -> void:
			earned = true
		)

	if rewarded_ad.has_signal("ad_failed_to_load"):
		rewarded_ad.connect("ad_failed_to_load", func(_err: Variant = null) -> void:
			done = true
		, CONNECT_ONE_SHOT)

	if rewarded_ad.has_signal("ad_failed_to_show_full_screen_content"):
		rewarded_ad.connect("ad_failed_to_show_full_screen_content", func(_err: Variant = null) -> void:
			done = true
		, CONNECT_ONE_SHOT)

	if rewarded_ad.has_signal("ad_dismissed_full_screen_content"):
		rewarded_ad.connect("ad_dismissed_full_screen_content", func() -> void:
			done = true
		, CONNECT_ONE_SHOT)

	if rewarded_ad.has_signal("ad_loaded"):
		rewarded_ad.connect("ad_loaded", func() -> void:
			if rewarded_ad != null and rewarded_ad.has_method("show"):
				rewarded_ad.call("show")
		, CONNECT_ONE_SHOT)

	if rewarded_ad.has_method("load"):
		rewarded_ad.call("load", unit_id, ad_request)
	else:
		done = true

	while not done:
		await get_tree().process_frame

	_active_rewarded = null
	return earned


func _mock_rewarded_flow() -> bool:
	await get_tree().create_timer(0.1).timeout
	return true

extends Node

signal interstitial_finished(success: bool)
signal rewarded_finished(rewarded: bool)
signal revive_limit_updated(remaining: int, max_per_hour: int)

const ADMOB_APP_ID: String = "ca-app-pub-7422407266713517~7956428249"
const INTERSTITIAL_AD_UNIT_ID: String = "" # Hier bei Bedarf die echte Interstitial-ID (ca-app-pub-.../...) eintragen
const REWARDED_AD_UNIT_ID: String = "ca-app-pub-7422407266713517/6169024656"

# Offizielle Google-Test-IDs für Entwicklung & Tests
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Für echte Release-APK mit eigenen Units auf false setzen
const USE_TEST_IDS: bool = true

const MENU_AD_COOLDOWN_SEC: float = 150.0 # 2,5 Minuten = 150 Sekunden
const MAX_REVIVES_PER_HOUR: int = 3
const HOUR_IN_SEC: float = 3600.0

var _last_menu_ad_time_sec: float = -INF
var _revive_timestamps_sec: Array[float] = []
var _is_initialized: bool = false
var _active_interstitial = null
var _active_rewarded = null

var _MobileAdsScript = null
var _AdRequestScript = null
var _InterstitialLoaderScript = null
var _InterstitialCallbackScript = null
var _RewardedLoaderScript = null
var _RewardedCallbackScript = null
var _RewardListenerScript = null
var _FullScreenCallbackScript = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_scripts()
	_init_admob_if_available()


func _find_script(file_name: String, fallback_subpath: String):
	var root_path := "res://" + file_name
	if ResourceLoader.exists(root_path):
		return load(root_path)
	var addon_path := "res://addons/admob/" + fallback_subpath
	if ResourceLoader.exists(addon_path):
		return load(addon_path)
	return null


func _load_scripts() -> void:
	_MobileAdsScript = _find_script("MobileAds.gd", "gdscript/src/api/MobileAds.gd")
	_AdRequestScript = _find_script("AdRequest.gd", "gdscript/src/api/AdRequest.gd")
	_InterstitialLoaderScript = _find_script("InterstitialAdLoader.gd", "gdscript/src/api/InterstitialAdLoader.gd")
	_InterstitialCallbackScript = _find_script("InterstitialAdLoadCallback.gd", "gdscript/src/api/InterstitialAdLoadCallback.gd")
	_RewardedLoaderScript = _find_script("RewardedAdLoader.gd", "gdscript/src/api/RewardedAdLoader.gd")
	_RewardedCallbackScript = _find_script("RewardedAdLoadCallback.gd", "gdscript/src/api/RewardedAdLoadCallback.gd")
	_RewardListenerScript = _find_script("OnUserEarnedRewardListener.gd", "gdscript/src/api/OnUserEarnedRewardListener.gd")
	_FullScreenCallbackScript = _find_script("FullScreenContentCallback.gd", "gdscript/src/api/FullScreenContentCallback.gd")


func _init_admob_if_available() -> void:
	if _is_initialized:
		return
	if _MobileAdsScript != null:
		var mobile_ads = _MobileAdsScript.new()
		if mobile_ads != null and mobile_ads.has_method("initialize"):
			mobile_ads.call("initialize")
		print("[AdManager] MobileAds initialisiert.")
	else:
		push_warning("[AdManager] MobileAds.gd nicht gefunden.")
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

	if unit_id.is_empty() or _InterstitialLoaderScript == null or _AdRequestScript == null:
		interstitial_finished.emit(false)
		return

	var loader = _InterstitialLoaderScript.new()
	var request = _AdRequestScript.new()
	var callback = _InterstitialCallbackScript.new() if _InterstitialCallbackScript != null else null

	if callback != null:
		if "on_ad_failed_to_load" in callback:
			callback.on_ad_failed_to_load = func(err) -> void:
				var msg := str(err.message) if err != null and "message" in err else str(err)
				push_warning("[AdManager] Interstitial Fehler: " + msg)
				_active_interstitial = null
				interstitial_finished.emit(false)
		if "on_ad_loaded" in callback:
			callback.on_ad_loaded = func(ad) -> void:
				_active_interstitial = ad
				_attach_interstitial_callbacks(ad)
				if ad != null and ad.has_method("show"):
					ad.call("show")
				else:
					_active_interstitial = null
					interstitial_finished.emit(false)

	if loader.has_method("load"):
		if callback != null:
			loader.call("load", unit_id, request, callback)
		else:
			loader.call("load", unit_id, request)
	else:
		interstitial_finished.emit(false)


func _attach_interstitial_callbacks(ad) -> void:
	if ad == null or _FullScreenCallbackScript == null:
		return
	var cb = _FullScreenCallbackScript.new()
	if "on_ad_dismissed_full_screen_content" in cb:
		cb.on_ad_dismissed_full_screen_content = func() -> void:
			_active_interstitial = null
			interstitial_finished.emit(true)
	if "on_ad_failed_to_show_full_screen_content" in cb:
		cb.on_ad_failed_to_show_full_screen_content = func(_err) -> void:
			_active_interstitial = null
			interstitial_finished.emit(false)
	if "full_screen_content_callback" in ad:
		ad.full_screen_content_callback = cb


func _show_rewarded_ad(placement: String) -> void:
	_init_admob_if_available()
	var unit_id: String = _get_effective_rewarded_id()
	print("[AdManager] Rewarded für: ", placement, " | Unit: ", unit_id)

	if unit_id.is_empty():
		rewarded_finished.emit(false)
		return

	var earned: bool = false
	if _RewardedLoaderScript == null or _AdRequestScript == null:
		push_warning("[AdManager] RewardedAdLoader.gd oder AdRequest.gd fehlt – Mock-Flow aktiv.")
		earned = await _mock_rewarded_flow()
	else:
		earned = await _run_poing_rewarded_ad(unit_id)

	if earned and placement == "revive":
		var now: float = _get_now_sec()
		_prune_expired_revives(now)
		if _revive_timestamps_sec.size() < MAX_REVIVES_PER_HOUR:
			_revive_timestamps_sec.append(now)
			revive_limit_updated.emit(get_remaining_revives(), MAX_REVIVES_PER_HOUR)

	rewarded_finished.emit(earned)


func _run_poing_rewarded_ad(unit_id: String) -> bool:
	var loader = _RewardedLoaderScript.new()
	var request = _AdRequestScript.new()
	var callback = _RewardedCallbackScript.new() if _RewardedCallbackScript != null else null

	var earned: bool = false
	var done: bool = false

	if callback != null:
		if "on_ad_failed_to_load" in callback:
			callback.on_ad_failed_to_load = func(err) -> void:
				var msg := str(err.message) if err != null and "message" in err else str(err)
				push_warning("[AdManager] Rewarded Fehler beim Laden: " + msg)
				done = true
		if "on_ad_loaded" in callback:
			callback.on_ad_loaded = func(ad) -> void:
				_active_rewarded = ad
				if ad == null:
					done = true
					return
				if _FullScreenCallbackScript != null and "full_screen_content_callback" in ad:
					var fs_cb = _FullScreenCallbackScript.new()
					if "on_ad_dismissed_full_screen_content" in fs_cb:
						fs_cb.on_ad_dismissed_full_screen_content = func() -> void:
							done = true
					if "on_ad_failed_to_show_full_screen_content" in fs_cb:
						fs_cb.on_ad_failed_to_show_full_screen_content = func(_err) -> void:
							done = true
					ad.full_screen_content_callback = fs_cb

				var listener = _RewardListenerScript.new() if _RewardListenerScript != null else null
				if listener != null and "on_user_earned_reward" in listener:
					listener.on_user_earned_reward = func(_item) -> void:
						earned = true

				if ad.has_method("show"):
					if listener != null:
						ad.call("show", listener)
					else:
						ad.call("show")
				else:
					done = true

	if loader.has_method("load"):
		if callback != null:
			loader.call("load", unit_id, request, callback)
		else:
			loader.call("load", unit_id, request)
	else:
		done = true

	while not done:
		await get_tree().process_frame

	_active_rewarded = null
	return earned


func _mock_rewarded_flow() -> bool:
	await get_tree().create_timer(0.1).timeout
	return true

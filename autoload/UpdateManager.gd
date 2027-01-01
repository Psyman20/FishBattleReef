extends Node
## Checks remote Google Play release metadata (version.json) and notifies players when a newer version is available.
## Package: com.psygames.fishbattlereef
## Current Release: 1.1.0 (versionCode: 2)

signal update_available(version_info: Dictionary)
signal update_check_completed(has_update: bool)

const CURRENT_VERSION_NAME: String = "1.1.0"
const CURRENT_VERSION_CODE: int = 2
const PACKAGE_NAME: String = "com.psygames.fishbattlereef"
const STORE_MARKET_URI: String = "market://details?id=com.psygames.fishbattlereef"
const STORE_WEB_URL: String = "https://play.google.com/store/apps/details?id=com.psygames.fishbattlereef"

const VERSION_URL_PRIMARY: String = "https://psyman20.github.io/fish-battle-reef/version.json"
const VERSION_URL_FALLBACK: String = "https://raw.githubusercontent.com/Psyman20/Psyman20.github.io/main/fish-battle-reef/version.json"

var is_update_available: bool = false
var is_force_update: bool = false
var latest_version_info: Dictionary = {}
var is_checking: bool = false
var has_checked: bool = false

var _http_request: HTTPRequest = null
var _using_fallback: bool = false


func _ready() -> void:
	_setup_http_node()


func _setup_http_node() -> void:
	if _http_request == null:
		_http_request = HTTPRequest.new()
		_http_request.name = "UpdateCheckHTTP"
		_http_request.timeout = 6.0
		add_child(_http_request)
		_http_request.request_completed.connect(_on_request_completed)


func check_for_updates(force_refresh: bool = false) -> void:
	if is_checking:
		return
	if has_checked and not force_refresh:
		if is_update_available:
			update_available.emit(latest_version_info)
		update_check_completed.emit(is_update_available)
		return

	is_checking = true
	_using_fallback = false
	_make_request(VERSION_URL_PRIMARY)


func _make_request(base_url: String) -> void:
	if _http_request == null:
		_setup_http_node()

	var cache_bust_url: String = "%s?t=%d" % [base_url, int(Time.get_unix_time_from_system())]
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: FishBattleReef-Godot/%s" % CURRENT_VERSION_NAME,
		"Accept: application/json",
		"Cache-Control: no-cache, no-store, must-revalidate",
		"Pragma: no-cache",
	])
	var err: Error = _http_request.request(cache_bust_url, headers)
	if err != OK:
		_on_fetch_failed()


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var json_str: String = body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(json_str)
		if typeof(parsed) == TYPE_DICTIONARY:
			_process_version_data(parsed as Dictionary)
			return
	_on_fetch_failed()


func _on_fetch_failed() -> void:
	if not _using_fallback:
		_using_fallback = true
		_make_request(VERSION_URL_FALLBACK)
	else:
		is_checking = false
		has_checked = true
		update_check_completed.emit(false)


func _process_version_data(data: Dictionary) -> void:
	is_checking = false
	has_checked = true
	latest_version_info = data.duplicate(true)

	var remote_code: int = int(data.get("version_code", 0))
	var min_code: int = int(data.get("min_version_code", 0))
	var remote_version: String = str(data.get("latest_version", "")).strip_edges()
	var force_flag: bool = bool(data.get("force_update", false)) or (min_code > CURRENT_VERSION_CODE)

	var is_newer_semver: bool = _is_newer_semver(remote_version, CURRENT_VERSION_NAME)
	var is_newer_code: bool = remote_code > CURRENT_VERSION_CODE

	var update_needed: bool = false
	if is_newer_semver:
		update_needed = true
	elif is_newer_code and force_flag:
		update_needed = true
	elif is_newer_code and (remote_version.is_empty() or remote_version != CURRENT_VERSION_NAME):
		update_needed = true

	is_update_available = update_needed
	is_force_update = update_needed and force_flag
	latest_version_info["resolved_force_update"] = is_force_update

	if is_update_available:
		update_available.emit(latest_version_info)
	update_check_completed.emit(is_update_available)


func _is_newer_semver(remote: String, local: String) -> bool:
	if remote.is_empty():
		return false
	var r_parts: PackedStringArray = remote.split(".")
	var l_parts: PackedStringArray = local.split(".")
	for i: int in range(maxi(r_parts.size(), l_parts.size())):
		var r_num: int = int(r_parts[i]) if i < r_parts.size() else 0
		var l_num: int = int(l_parts[i]) if i < l_parts.size() else 0
		if r_num > l_num:
			return true
		elif r_num < l_num:
			return false
	return false


func open_store_page() -> void:
	var web_url: String = str(latest_version_info.get("store_url", STORE_WEB_URL))
	if web_url.is_empty():
		web_url = STORE_WEB_URL
	if OS.get_name() == "Android":
		var err: Error = OS.shell_open(STORE_MARKET_URI)
		if err != OK:
			OS.shell_open(web_url)
	else:
		OS.shell_open(web_url)


func simulate_update_available(
	test_version: String = "1.1.0",
	test_notes: String = "• New Rhythm Boss Clash for all 20 bosses!\n• End-of-Fight S/A/B/C Rhythm Grades & bonus rewards!\n• 2 daily refights per boss!",
	force_flag: bool = false
) -> void:
	var test_data: Dictionary = {
		"latest_version": test_version,
		"version_code": CURRENT_VERSION_CODE + 1,
		"min_version_code": (CURRENT_VERSION_CODE + 1) if force_flag else 1,
		"force_update": force_flag,
		"title": "UPDATE AVAILABLE",
		"message": "A new version of Fish Battle Reef is available on Google Play!\nUpdate now to enjoy the latest fish, bosses, and reef upgrades!",
		"release_notes": test_notes,
		"store_url": STORE_WEB_URL,
	}
	_process_version_data(test_data)

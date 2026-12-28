extends Node
## Decoupled rewarded-ad controller with native Android AdMob plugin (FishReefAdMob) and desktop editor mock fallback.

signal rewarded_ad_loaded()
signal rewarded_ad_started(placement: String)
signal rewarded_ad_completed(placement: String, reward_granted: bool)
signal rewarded_ad_failed(placement: String, reason: String)

const ANDROID_ADMOB_APP_ID: String = "ca-app-pub-4818290372464100~1067345985"

@export var mock_ad_duration: float = 1.4
@export var android_rewarded_unit_id: String = "ca-app-pub-4818290372464100/6169986086"

var _is_loaded: bool = false
var _is_showing: bool = false
var _using_native_plugin: bool = false
var _native_plugin: Object = null
var _retry_delay: float = 8.0
var _retry_timer: float = 0.0

var _active_placement: String = ""
var _pending_callback: Callable = Callable()

# Mock overlay UI nodes (used strictly on desktop/editor builds, never on Android)
var _mock_layer: CanvasLayer = null
var _mock_progress: ProgressBar = null
var _mock_status_label: Label = null
var _mock_elapsed: float = 0.0


func _ready() -> void:
	set_process(false)
	_detect_native_ad_plugin()
	load_rewarded_ad()


func _process(delta: float) -> void:
	if _using_native_plugin:
		if _retry_timer > 0.0:
			_retry_timer -= delta
			if _retry_timer <= 0.0:
				set_process(false)
				load_rewarded_ad()
		else:
			set_process(false)
		return

	if not _is_showing:
		set_process(false)
		return
	_mock_elapsed += delta
	var ratio: float = clampf(_mock_elapsed / maxf(0.2, mock_ad_duration), 0.0, 1.0)
	if _mock_progress:
		_mock_progress.value = ratio * 100.0
	if _mock_status_label:
		var remaining: float = maxf(0.0, mock_ad_duration - _mock_elapsed)
		_mock_status_label.text = "Cozy Sponsor Preview... %.1fs" % remaining
	if _mock_elapsed >= mock_ad_duration:
		_finish_ad(true)


func _detect_native_ad_plugin() -> void:
	if OS.get_name() == "Android":
		if Engine.has_singleton("FishReefAdMob"):
			_native_plugin = Engine.get_singleton("FishReefAdMob")
			_using_native_plugin = true
			if not _native_plugin.is_connected("rewarded_loaded", _on_native_rewarded_loaded):
				_native_plugin.connect("rewarded_loaded", _on_native_rewarded_loaded)
			if not _native_plugin.is_connected("rewarded_failed_to_load", _on_native_rewarded_failed):
				_native_plugin.connect("rewarded_failed_to_load", _on_native_rewarded_failed)
			if not _native_plugin.is_connected("rewarded_closed", _on_native_rewarded_closed):
				_native_plugin.connect("rewarded_closed", _on_native_rewarded_closed)
			if _native_plugin.has_method("initialize"):
				_native_plugin.call("initialize", android_rewarded_unit_id)
		elif Engine.has_singleton("PoingGodotAdMob"):
			_native_plugin = Engine.get_singleton("PoingGodotAdMob")
			_using_native_plugin = true
		elif Engine.has_singleton("AdMob"):
			_native_plugin = Engine.get_singleton("AdMob")
			_using_native_plugin = true
	else:
		_using_native_plugin = false


func _on_native_rewarded_loaded() -> void:
	_is_loaded = true
	_retry_delay = 8.0
	_retry_timer = 0.0
	rewarded_ad_loaded.emit()


func _on_native_rewarded_failed(reason: String) -> void:
	_is_loaded = false
	rewarded_ad_failed.emit(_active_placement, reason)
	# Gentle exponential backoff retry so ads recover automatically after brief offline periods
	_retry_timer = _retry_delay
	_retry_delay = minf(32.0, _retry_delay * 2.0)
	set_process(true)


func _on_native_rewarded_closed(reward_granted: bool) -> void:
	_is_loaded = false
	_finish_ad(reward_granted)


func is_rewarded_ad_ready() -> bool:
	if _using_native_plugin and _native_plugin != null and _native_plugin.has_method("is_rewarded_ready"):
		_is_loaded = bool(_native_plugin.call("is_rewarded_ready"))
	return _is_loaded and not _is_showing


func load_rewarded_ad() -> void:
	if _using_native_plugin and _native_plugin != null:
		if _native_plugin.has_method("load_rewarded"):
			_native_plugin.call("load_rewarded", android_rewarded_unit_id)
		return

	if OS.get_name() == "Android":
		# Never mock rewarded ads on real Android builds
		_is_loaded = false
		return

	# Editor / desktop mock fallback is always ready immediately
	_is_loaded = true
	rewarded_ad_loaded.emit()


func show_rewarded_ad(placement: String, on_complete: Callable = Callable()) -> void:
	if _is_showing:
		rewarded_ad_failed.emit(placement, "ad_already_showing")
		return

	_is_showing = true
	_active_placement = placement
	_pending_callback = on_complete
	rewarded_ad_started.emit(placement)

	if _using_native_plugin and _native_plugin != null and _native_plugin.has_method("show_rewarded"):
		var ready_now: bool = bool(_native_plugin.call("is_rewarded_ready")) if _native_plugin.has_method("is_rewarded_ready") else _is_loaded
		if not ready_now:
			load_rewarded_ad()
			rewarded_ad_failed.emit(placement, "ad_not_ready")
			_finish_ad(false)
			return
		_native_plugin.call("show_rewarded")
		return

	if OS.get_name() == "Android":
		# Safety guard: if plugin isn't present on Android, fail gracefully without mock overlay
		rewarded_ad_failed.emit(placement, "ad_plugin_unavailable")
		_finish_ad(false)
		return

	# Desktop / editor mock fallback so developers can test the full 2x reward flow immediately
	_mock_elapsed = 0.0
	set_process(true)
	_show_mock_overlay(placement)


func notify_native_reward_result(reward_granted: bool) -> void:
	## Hook to be called by native Android AdMob signal bridge when integrated.
	if _is_showing:
		_finish_ad(reward_granted)


func _finish_ad(reward_granted: bool) -> void:
	var placement: String = _active_placement
	var cb: Callable = _pending_callback
	_is_showing = false
	_active_placement = ""
	_pending_callback = Callable()
	_hide_mock_overlay()
	if not _using_native_plugin or _retry_timer <= 0.0:
		set_process(false)

	rewarded_ad_completed.emit(placement, reward_granted)
	if cb.is_valid():
		cb.call(reward_granted)

	# Preload next rewarded ad
	if not _using_native_plugin:
		load_rewarded_ad()


func _show_mock_overlay(placement: String) -> void:
	if _mock_layer == null:
		_build_mock_overlay()
	if _mock_progress:
		_mock_progress.value = 0.0
	if _mock_status_label:
		_mock_status_label.text = "Mock Rewarded Ad (%s)..." % placement
	_mock_layer.visible = true


func _hide_mock_overlay() -> void:
	if _mock_layer:
		_mock_layer.visible = false


func _build_mock_overlay() -> void:
	_mock_layer = CanvasLayer.new()
	_mock_layer.layer = 100
	_mock_layer.visible = false
	add_child(_mock_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.1, 0.16, 0.86)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_mock_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 340)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.24, 0.34, 0.98)
	style.border_color = Color(0.54, 0.88, 0.92, 0.9)
	style.set_border_width_all(4)
	style.set_corner_radius_all(28)
	style.set_content_margin_all(36)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 22)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "REWARDED AD PREVIEW"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	vbox.add_child(title)

	_mock_status_label = Label.new()
	_mock_status_label.text = "Cozy Sponsor Preview..."
	_mock_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mock_status_label.add_theme_font_size_override("font_size", 26)
	_mock_status_label.add_theme_color_override("font_color", Color(0.9, 0.97, 1.0, 1.0))
	vbox.add_child(_mock_status_label)

	_mock_progress = ProgressBar.new()
	_mock_progress.custom_minimum_size = Vector2(560, 28)
	_mock_progress.min_value = 0.0
	_mock_progress.max_value = 100.0
	_mock_progress.show_percentage = false
	vbox.add_child(_mock_progress)

	var cancel_btn := Button.new()
	cancel_btn.text = "Close Early (No 2x Bonus)"
	cancel_btn.custom_minimum_size = Vector2(360, 64)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_btn.add_theme_font_size_override("font_size", 24)
	cancel_btn.pressed.connect(func() -> void: _finish_ad(false))
	vbox.add_child(cancel_btn)

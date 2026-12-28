extends Control
## Message-in-a-bottle welcome-back modal offering 1x free collect or 2x rewarded ad collect.

signal claimed(result: Dictionary)

const BOTTLE_ICON_TEX: Texture2D = preload("res://assets/sprites/ui/ui_message_bottle.png")
const WATER_RIPPLE_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_water_ripple.png")

@onready var _backdrop: ColorRect = $Backdrop
@onready var _card: PanelContainer = $CenterContainer/Card
@onready var _bottle_art: Control = $CenterContainer/Card/MarginContainer/VBox/BottleArt
@onready var _away_label: Label = $CenterContainer/Card/MarginContainer/VBox/AwayLabel
@onready var _coins_label: Label = $CenterContainer/Card/MarginContainer/VBox/RewardPanel/RewardHBox/CoinsValue
@onready var _pearls_box: HBoxContainer = $CenterContainer/Card/MarginContainer/VBox/RewardPanel/RewardHBox/PearlsBox
@onready var _pearls_label: Label = $CenterContainer/Card/MarginContainer/VBox/RewardPanel/RewardHBox/PearlsBox/PearlsValue
@onready var _status_label: Label = $CenterContainer/Card/MarginContainer/VBox/StatusLabel
@onready var _double_button: Button = $CenterContainer/Card/MarginContainer/VBox/ButtonsVBox/DoubleAdButton
@onready var _collect_button: Button = $CenterContainer/Card/MarginContainer/VBox/ButtonsVBox/CollectButton

var _report: Dictionary = {}
var _is_busy: bool = false
var _bob_time: float = 0.0


func _ready() -> void:
	visible = false
	set_process(false)
	visibility_changed.connect(func() -> void: set_process(visible))
	_apply_cozy_theme()
	_bottle_art.draw.connect(_on_bottle_art_draw)
	_double_button.pressed.connect(_on_double_pressed)
	_collect_button.pressed.connect(_on_collect_pressed)


func _process(delta: float) -> void:
	if not visible:
		return
	_bob_time += delta
	_bottle_art.queue_redraw()


func show_report(report: Dictionary) -> void:
	if report.is_empty():
		return
	_report = report.duplicate(true)
	_is_busy = false
	_status_label.text = ""
	_status_label.visible = false

	var elapsed: int = int(_report.get("elapsed_seconds", 60))
	var was_capped: bool = bool(_report.get("was_capped", false))
	var fish_count: int = int(_report.get("fish_count", 1))
	var base_coins: int = int(_report.get("coins", 0))
	var base_pearls: int = int(_report.get("pearls", 0))

	var duration_str: String = _format_duration(elapsed)
	var cap_note: String = " (8h max)" if was_capped else ""
	_away_label.text = "While you were away for %s%s,\nyour %d fish gathered drifting reef treasures!" % [
		duration_str, cap_note, fish_count
	]

	var base_c_str: String = GameState.format_coins(base_coins)
	var double_c_str: String = GameState.format_coins(base_coins * 2)
	_coins_label.text = "+%s Coins" % base_c_str
	if base_pearls > 0:
		_pearls_box.visible = true
		_pearls_label.text = "+%d Pearls" % base_pearls
	else:
		_pearls_box.visible = false

	if base_pearls > 0:
		_double_button.text = "2x Collect (+%s Coins, +%d Pearls)  [Ad]" % [double_c_str, base_pearls * 2]
		_collect_button.text = "Collect 1x (+%s Coins, +%d Pearls)" % [base_c_str, base_pearls]
	else:
		_double_button.text = "2x Collect (+%s Coins)  [Watch Ad]" % double_c_str
		_collect_button.text = "Collect 1x (+%s Coins)" % base_c_str

	_set_buttons_disabled(false)
	visible = true

	# Pop-in entrance animation
	_backdrop.modulate.a = 0.0
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.84, 0.84)
	_card.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_backdrop, "modulate:a", 1.0, 0.22)
	tween.tween_property(_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, "modulate:a", 1.0, 0.22)


func _on_collect_pressed() -> void:
	if _is_busy:
		return
	_finalize_claim(1)


func _on_double_pressed() -> void:
	if _is_busy:
		return
	_is_busy = true
	_set_buttons_disabled(true)
	_status_label.text = "Opening rewarded ad..."
	_status_label.visible = true
	AdManager.show_rewarded_ad("offline_welcome_2x", _on_rewarded_ad_finished)


func _on_rewarded_ad_finished(reward_granted: bool) -> void:
	if reward_granted:
		_finalize_claim(2)
	else:
		_is_busy = false
		_set_buttons_disabled(false)
		_status_label.text = "Ad closed early — you can try again or collect 1x!"
		_status_label.visible = true


func _finalize_claim(multiplier: int) -> void:
	_is_busy = true
	_set_buttons_disabled(true)
	var result: Dictionary = GameState.claim_offline_earnings(multiplier)
	claimed.emit(result)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_backdrop, "modulate:a", 0.0, 0.18)
	tween.tween_property(_card, "scale", Vector2(0.9, 0.9), 0.18)
	tween.tween_property(_card, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(func() -> void:
		visible = false
		_is_busy = false
	)


func _set_buttons_disabled(disabled: bool) -> void:
	_double_button.disabled = disabled
	_collect_button.disabled = disabled


func _format_duration(total_seconds: int) -> String:
	var hours: int = int(floor(float(total_seconds) / 3600.0))
	var minutes: int = int(floor(float(total_seconds % 3600) / 60.0))
	if hours > 0 and minutes > 0:
		return "%dh %dm" % [hours, minutes]
	if hours > 0:
		return "%dh" % hours
	return "%dm" % maxi(1, minutes)


func _apply_cozy_theme() -> void:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.97, 0.94, 0.86, 0.98)
	card_style.border_color = Color(0.29, 0.72, 0.76, 1.0)
	card_style.set_border_width_all(6)
	card_style.set_corner_radius_all(34)
	card_style.shadow_color = Color(0.03, 0.12, 0.2, 0.45)
	card_style.shadow_size = 24
	card_style.shadow_offset = Vector2(0, 12)
	_card.add_theme_stylebox_override("panel", card_style)

	var reward_panel := $CenterContainer/Card/MarginContainer/VBox/RewardPanel as PanelContainer
	var reward_style := StyleBoxFlat.new()
	reward_style.bg_color = Color(0.11, 0.34, 0.46, 0.14)
	reward_style.border_color = Color(0.29, 0.72, 0.76, 0.35)
	reward_style.set_border_width_all(2)
	reward_style.set_corner_radius_all(20)
	reward_style.set_content_margin_all(22)
	reward_panel.add_theme_stylebox_override("panel", reward_style)

	# Golden 2x CTA button
	var gold_normal := StyleBoxFlat.new()
	gold_normal.bg_color = Color(0.96, 0.68, 0.18, 1.0)
	gold_normal.border_color = Color(1.0, 0.88, 0.46, 1.0)
	gold_normal.set_border_width_all(3)
	gold_normal.set_corner_radius_all(22)
	gold_normal.shadow_color = Color(0.45, 0.26, 0.02, 0.3)
	gold_normal.shadow_size = 8
	gold_normal.shadow_offset = Vector2(0, 4)

	var gold_pressed := gold_normal.duplicate() as StyleBoxFlat
	gold_pressed.bg_color = Color(0.84, 0.56, 0.12, 1.0)
	_double_button.add_theme_stylebox_override("normal", gold_normal)
	_double_button.add_theme_stylebox_override("hover", gold_normal)
	_double_button.add_theme_stylebox_override("pressed", gold_pressed)

	# Calm seafoam 1x button
	var teal_normal := StyleBoxFlat.new()
	teal_normal.bg_color = Color(0.19, 0.56, 0.66, 1.0)
	teal_normal.border_color = Color(0.45, 0.82, 0.86, 0.9)
	teal_normal.set_border_width_all(3)
	teal_normal.set_corner_radius_all(22)

	var teal_pressed := teal_normal.duplicate() as StyleBoxFlat
	teal_pressed.bg_color = Color(0.14, 0.44, 0.54, 1.0)
	_collect_button.add_theme_stylebox_override("normal", teal_normal)
	_collect_button.add_theme_stylebox_override("hover", teal_normal)
	_collect_button.add_theme_stylebox_override("pressed", teal_pressed)


func _on_bottle_art_draw() -> void:
	## Hand-painted floating Message-in-a-Bottle icon gently bobbing over sunlit ripples.
	var c: Vector2 = _bottle_art.size * 0.5
	var bob_y: float = sin(_bob_time * 2.4) * 5.5
	var tilt: float = sin(_bob_time * 1.7) * 0.06

	# Subtle sunlit turquoise ripple ring & warm treasure aura behind bottle
	if WATER_RIPPLE_TEX != null:
		var rip_w: float = 158.0 + sin(_bob_time * 2.2) * 8.0
		var rip_h: float = 52.0
		_bottle_art.draw_texture_rect(
			WATER_RIPPLE_TEX,
			Rect2(c + Vector2(-rip_w * 0.5, 42.0 - rip_h * 0.5), Vector2(rip_w, rip_h)),
			false,
			Color(0.24, 0.78, 0.84, 0.45)
		)
	else:
		_bottle_art.draw_arc(c + Vector2(0, 44), 62.0, PI * 0.1, PI * 0.9, 24, Color(0.24, 0.72, 0.78, 0.35), 4.0, true)

	_bottle_art.draw_circle(c + Vector2(0, bob_y), 66.0, Color(1.0, 0.90, 0.48, 0.18))

	if BOTTLE_ICON_TEX != null:
		var aspect: float = float(BOTTLE_ICON_TEX.get_width()) / maxf(1.0, float(BOTTLE_ICON_TEX.get_height()))
		var draw_h: float = 162.0
		var draw_w: float = draw_h * aspect
		_bottle_art.draw_set_transform(c + Vector2(0.0, bob_y - 4.0), tilt, Vector2.ONE)
		_bottle_art.draw_texture_rect(BOTTLE_ICON_TEX, Rect2(Vector2(-draw_w * 0.5, -draw_h * 0.5), Vector2(draw_w, draw_h)), false)
		_bottle_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

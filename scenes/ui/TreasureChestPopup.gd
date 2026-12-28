extends Control
## Daily Sunken Treasure Chest modal offering 1x free collect or 2x rewarded ad collect.

signal claimed(result: Dictionary)

const CHEST_ICON_TEX: Texture2D = preload("res://assets/sprites/ui/ui_daily_treasure_chest.png")

@onready var _backdrop: ColorRect = $Backdrop
@onready var _card: PanelContainer = $CenterContainer/Card
@onready var _day_badge: Label = $CenterContainer/Card/MarginContainer/VBox/TopRow/DayBadge
@onready var _close_button: Button = $CenterContainer/Card/MarginContainer/VBox/TopRow/CloseButton
@onready var _chest_art: Control = $CenterContainer/Card/MarginContainer/VBox/ChestArt
@onready var _coins_label: Label = $CenterContainer/Card/MarginContainer/VBox/RewardPanel/RewardHBox/CoinsValue
@onready var _pearls_label: Label = $CenterContainer/Card/MarginContainer/VBox/RewardPanel/RewardHBox/PearlsValue
@onready var _status_label: Label = $CenterContainer/Card/MarginContainer/VBox/StatusLabel
@onready var _double_button: Button = $CenterContainer/Card/MarginContainer/VBox/ButtonsVBox/DoubleAdButton
@onready var _collect_button: Button = $CenterContainer/Card/MarginContainer/VBox/ButtonsVBox/CollectButton

var _preview: Dictionary = {}
var _is_busy: bool = false
var _anim_time: float = 0.0


func _ready() -> void:
	visible = false
	set_process(false)
	visibility_changed.connect(func() -> void: set_process(visible))
	_apply_cozy_theme()
	_chest_art.draw.connect(_on_chest_art_draw)
	_double_button.pressed.connect(_on_double_pressed)
	_collect_button.pressed.connect(_on_collect_pressed)
	_close_button.pressed.connect(_on_close_pressed)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	_chest_art.queue_redraw()


func show_treasure(preview: Dictionary) -> void:
	if preview.is_empty():
		return
	_preview = preview.duplicate(true)
	_is_busy = false
	_status_label.text = ""
	_status_label.visible = false

	var base_coins: int = int(_preview.get("coins", 90))
	var base_pearls: int = int(_preview.get("pearls", 3))
	var open_num: int = int(_preview.get("opened_count", 1))

	var base_c_str: String = GameState.format_coins(base_coins)
	var double_c_str: String = GameState.format_coins(base_coins * 2)
	_day_badge.text = "DAILY REEF BOUNTY  •  CHEST #%d" % open_num
	_coins_label.text = "+%s Coins" % base_c_str
	_pearls_label.text = "+%d Pearls" % base_pearls

	_double_button.text = "2x Collect (+%s Coins, +%d Pearls)  [Watch Ad]" % [double_c_str, base_pearls * 2]
	_collect_button.text = "Collect 1x (+%s Coins, +%d Pearls)" % [base_c_str, base_pearls]

	_set_buttons_disabled(false)
	visible = true

	_backdrop.modulate.a = 0.0
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.84, 0.84)
	_card.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_backdrop, "modulate:a", 1.0, 0.22)
	tween.tween_property(_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, "modulate:a", 1.0, 0.22)


func _on_close_pressed() -> void:
	if _is_busy:
		return
	AudioManager.play_ui_tap()
	_animate_close()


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
	AdManager.show_rewarded_ad("daily_chest_2x", _on_rewarded_ad_finished)


func _on_rewarded_ad_finished(reward_granted: bool) -> void:
	if reward_granted:
		_finalize_claim(2)
	else:
		_is_busy = false
		_set_buttons_disabled(false)
		_status_label.text = "Ad closed early — try again or collect 1x!"
		_status_label.visible = true


func _finalize_claim(multiplier: int) -> void:
	_is_busy = true
	_set_buttons_disabled(true)
	var result: Dictionary = GameState.claim_daily_chest(multiplier)
	if not result.is_empty():
		claimed.emit(result)
	_animate_close()


func _animate_close() -> void:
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
	_close_button.disabled = disabled


func _apply_cozy_theme() -> void:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.97, 0.94, 0.86, 0.98)
	card_style.border_color = Color(0.94, 0.72, 0.22, 1.0)
	card_style.set_border_width_all(6)
	card_style.set_corner_radius_all(34)
	card_style.shadow_color = Color(0.03, 0.12, 0.2, 0.45)
	card_style.shadow_size = 24
	card_style.shadow_offset = Vector2(0, 12)
	_card.add_theme_stylebox_override("panel", card_style)

	var reward_panel := $CenterContainer/Card/MarginContainer/VBox/RewardPanel as PanelContainer
	var reward_style := StyleBoxFlat.new()
	reward_style.bg_color = Color(0.96, 0.78, 0.28, 0.18)
	reward_style.border_color = Color(0.88, 0.66, 0.18, 0.5)
	reward_style.set_border_width_all(2)
	reward_style.set_corner_radius_all(20)
	reward_style.set_content_margin_all(22)
	reward_panel.add_theme_stylebox_override("panel", reward_style)

	# Golden 2x CTA button
	var gold_normal := StyleBoxFlat.new()
	gold_normal.bg_color = Color(0.96, 0.68, 0.18, 1.0)
	gold_normal.border_color = Color(1.0, 0.9, 0.48, 1.0)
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

	# Subtle Later button
	var later_normal := StyleBoxFlat.new()
	later_normal.bg_color = Color(0.24, 0.48, 0.58, 0.9)
	later_normal.border_color = Color(0.56, 0.84, 0.88, 0.85)
	later_normal.set_border_width_all(2)
	later_normal.set_corner_radius_all(18)
	_close_button.add_theme_stylebox_override("normal", later_normal)
	_close_button.add_theme_stylebox_override("hover", later_normal)
	_close_button.add_theme_stylebox_override("pressed", teal_pressed)
	_close_button.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96, 1.0))


func _on_chest_art_draw() -> void:
	## Hand-painted overflowing Daily Treasure Chest framed by pulsing golden rays & rising sparkles.
	var c: Vector2 = _chest_art.size * 0.5 + Vector2(0.0, 4.0)
	var pulse: float = 0.86 + 0.14 * sin(_anim_time * 3.8)
	var bob: float = sin(_anim_time * 2.4) * 4.0

	# Radiant golden treasure glow & soft sunbeams behind the chest
	_chest_art.draw_circle(c + Vector2(0.0, -4.0), 94.0 * pulse, Color(1.0, 0.84, 0.24, 0.20))
	_chest_art.draw_circle(c + Vector2(0.0, -6.0), 66.0 * pulse, Color(1.0, 0.94, 0.52, 0.30))
	for i: int in range(6):
		var a: float = -PI * 0.84 + float(i) * (PI * 0.68 / 5.0) + sin(_anim_time * 1.4 + float(i)) * 0.04
		var ray := PackedVector2Array([
			c + Vector2(-10.0, -4.0),
			c + Vector2(10.0, -4.0),
			c + Vector2(cos(a) * 112.0, sin(a) * 96.0 - 4.0) + Vector2(14.0, 0.0),
			c + Vector2(cos(a) * 112.0, sin(a) * 96.0 - 4.0) + Vector2(-14.0, 0.0),
		])
		_chest_art.draw_colored_polygon(ray, Color(1.0, 0.92, 0.48, 0.16 * pulse))

	# Illustrated hand-painted overflowing treasure chest
	if CHEST_ICON_TEX != null:
		var aspect: float = float(CHEST_ICON_TEX.get_width()) / maxf(1.0, float(CHEST_ICON_TEX.get_height()))
		var draw_h: float = 178.0
		var draw_w: float = draw_h * aspect
		var sc: float = 1.0 + sin(_anim_time * 2.4) * 0.022
		_chest_art.draw_set_transform(c + Vector2(0.0, bob), sin(_anim_time * 1.8) * 0.025, Vector2(sc, sc))
		_chest_art.draw_texture_rect(CHEST_ICON_TEX, Rect2(Vector2(-draw_w * 0.5, -draw_h * 0.5), Vector2(draw_w, draw_h)), false)
		_chest_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Twinkling 4-point sparkles rising above the overflowing coins & pearls
	for i: int in range(6):
		var t: float = fposmod(_anim_time * 0.68 + float(i) * 0.17, 1.0)
		var sx: float = (float(i) - 2.5) * 26.0 + sin(_anim_time * 3.0 + float(i)) * 6.0
		var sy: float = -10.0 - t * 72.0
		var sr: float = (5.5 + float(i % 2) * 3.0) * sin(t * PI)
		if sr > 1.2:
			_draw_sparkle(c + Vector2(sx, sy), sr, Color(1.0, 0.98, 0.72, 0.95 * sin(t * PI)))


func _draw_sparkle(pos: Vector2, r: float, col: Color) -> void:
	_chest_art.draw_line(pos + Vector2(-r, 0.0), pos + Vector2(r, 0.0), col, 2.4, true)
	_chest_art.draw_line(pos + Vector2(0.0, -r), pos + Vector2(0.0, r), col, 2.4, true)
	_chest_art.draw_circle(pos, r * 0.26, Color(1.0, 1.0, 1.0, col.a))

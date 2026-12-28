extends Area2D
## Tappable floating coin or pearl bubble produced by the Giant Pearl Clam.

signal collected(coin_value: int, pearl_value: int, world_pos: Vector2)

@export var rise_speed: float = 64.0
@export var wobble_amplitude: float = 16.0
@export var wobble_speed: float = 2.4
@export var hit_radius: float = 68.0
@export var surface_linger_seconds: float = 10.0

var coin_value: int = 5
var pearl_value: int = 0
var surface_y: float = 230.0

var _is_collected: bool = false
var _origin_x: float = 0.0
var _age: float = 0.0
var _phase: float = 0.0
var _at_surface: bool = false
var _linger_elapsed: float = 0.0
var _visual_radius: float = 34.0
var _land_squish: float = 0.0
var _was_night_glow: bool = false


func _ready() -> void:
	add_to_group("bubble_drops")
	_origin_x = global_position.x
	_phase = randf_range(0.0, TAU)
	rise_speed *= randf_range(0.88, 1.14)
	_visual_radius = 38.0 if pearl_value > 0 else 33.0

	scale = Vector2(0.15, 0.15)
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	queue_redraw()


func setup(p_coin_value: int, p_pearl_value: int, p_surface_y: float) -> void:
	coin_value = p_coin_value
	pearl_value = p_pearl_value
	surface_y = p_surface_y
	_visual_radius = 38.0 if pearl_value > 0 else 33.0
	queue_redraw()


func _process(delta: float) -> void:
	if _is_collected:
		return

	_age += delta
	if not _at_surface:
		position.y -= rise_speed * delta
		position.x = _origin_x + sin(_age * wobble_speed + _phase) * wobble_amplitude
		if position.y <= surface_y:
			position.y = surface_y
			_at_surface = true
	else:
		_linger_elapsed += delta
		position.y = surface_y + sin(_age * 3.4 + _phase) * 5.0
		position.x = _origin_x + sin(_age * 1.4 + _phase) * (wobble_amplitude * 0.65)
		if _linger_elapsed >= surface_linger_seconds:
			# Cozy auto-collect so players never lose earnings
			collect()
			return

	if _land_squish > 0.0:
		_land_squish = maxf(0.0, _land_squish - delta * 5.2)

	var pulse: float = 1.0 + sin(_age * 4.2 + _phase) * 0.045
	var squish: float = sin(_land_squish * PI) * 0.16
	scale = Vector2(pulse + squish, (1.0 / pulse) - squish * 0.85)
	var has_night_glow: bool = GameState.night_glow > 0.04
	if has_night_glow or _was_night_glow:
		_was_night_glow = has_night_glow
		queue_redraw()


func get_visual_radius() -> float:
	return _visual_radius


func is_collected() -> bool:
	return _is_collected


func on_flake_landed() -> void:
	_land_squish = 1.0


func contains_point(world_pos: Vector2) -> bool:
	if _is_collected:
		return false
	return global_position.distance_to(world_pos) <= hit_radius


func collect() -> void:
	if _is_collected:
		return
	_is_collected = true
	remove_from_group("bubble_drops")
	collected.emit(coin_value, pearl_value, global_position)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.55, 1.55), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	var r: float = _visual_radius
	var is_pearl: bool = pearl_value > 0
	var ng: float = GameState.night_glow

	# Extra bioluminescent lantern halo during twilight & night
	if ng > 0.04:
		var pulse_n: float = 1.0 + sin(_age * 3.8 + _phase) * 0.1
		var night_col: Color = Color(0.86, 0.56, 1.0, 0.28 * ng) if is_pearl else Color(1.0, 0.86, 0.36, 0.24 * ng)
		draw_circle(Vector2.ZERO, (r + 20.0) * pulse_n, night_col)
		draw_arc(Vector2.ZERO, (r + 12.0) * pulse_n, 0.0, TAU, 28, Color(night_col.r, night_col.g, night_col.b, 0.42 * ng), 2.2, true)

	# Soft outer aura
	var glow_color: Color = Color(0.95, 0.72, 1.0, 0.24 + ng * 0.18) if is_pearl else Color(1.0, 0.88, 0.45, 0.22 + ng * 0.16)
	draw_circle(Vector2.ZERO, r + 7.0, glow_color)

	# Translucent soap bubble shell
	var shell_fill: Color = Color(0.84, 0.94, 1.0, 0.28) if not is_pearl else Color(0.98, 0.86, 1.0, 0.34)
	draw_circle(Vector2.ZERO, r, shell_fill)

	# Iridescent rim
	var rim_color: Color = Color(0.92, 0.98, 1.0, 0.82) if not is_pearl else Color(1.0, 0.88, 0.98, 0.9)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, rim_color, 3.0, true)

	# Inside treasure (pearl or gold coin)
	if is_pearl:
		draw_circle(Vector2.ZERO, r * 0.56, Color(0.99, 0.93, 0.96, 1.0))
		draw_arc(Vector2.ZERO, r * 0.56, 0.0, TAU, 28, Color(0.85, 0.72, 0.88, 0.85), 2.5, true)
		draw_circle(Vector2(-r * 0.18, -r * 0.18), r * 0.19, Color(1.0, 1.0, 1.0, 0.95))
	else:
		draw_circle(Vector2.ZERO, r * 0.56, Color(0.98, 0.77, 0.2, 1.0))
		draw_circle(Vector2.ZERO, r * 0.44, Color(1.0, 0.87, 0.38, 1.0))
		draw_arc(Vector2.ZERO, r * 0.56, 0.0, TAU, 28, Color(0.82, 0.56, 0.12, 0.9), 2.5, true)
		# Small diamond glint in center of coin
		var d: float = r * 0.2
		var star := PackedVector2Array([
			Vector2(0, -d), Vector2(d * 0.65, 0), Vector2(0, d), Vector2(-d * 0.65, 0)
		])
		draw_colored_polygon(star, Color(1.0, 0.97, 0.78, 0.95))

	# Bubble specular highlight crescent
	draw_arc(Vector2(-r * 0.22, -r * 0.22), r * 0.45, PI * 1.05, PI * 1.48, 12, Color(1.0, 1.0, 1.0, 0.85), 4.0, true)
	draw_circle(Vector2(r * 0.34, r * 0.36), 3.5, Color(1.0, 1.0, 1.0, 0.65))

extends Node2D
## Friendly bioluminescent Glowing Jellyfish that drifts across the tank during a Jellyfish Drift event.
## Tap before it crosses the screen to earn scaled Coins & occasional Pearls — otherwise it drifts away!

signal caught(is_golden: bool, world_pos: Vector2)
signal missed()

var is_golden: bool = false
var _dir_x: float = 1.0
var _speed_x: float = 82.0
var _base_y: float = 640.0
var _exit_x: float = 1200.0
var _phase: float = 0.0
var _age: float = 0.0
var _scale_factor: float = 1.0
var _is_caught: bool = false
var _is_done: bool = false
var _sprite: Sprite2D = null
var _bell_col: Color = Color(0.32, 0.92, 1.0, 1.0)
var _accent_col: Color = Color(0.86, 0.56, 1.0, 1.0)


func setup(start_pos: Vector2, dir_x: float, exit_x: float, speed_x: float, golden: bool) -> void:
	global_position = start_pos
	_base_y = start_pos.y
	_dir_x = 1.0 if dir_x >= 0.0 else -1.0
	_exit_x = exit_x
	_speed_x = maxf(45.0, speed_x)
	is_golden = golden
	_phase = randf_range(0.0, TAU)
	_scale_factor = randf_range(0.92, 1.16)
	z_index = 235
	add_to_group("ocean_jellyfish")

	if is_golden:
		_bell_col = Color(1.0, 0.86, 0.36, 1.0)
		_accent_col = Color(1.0, 0.62, 0.92, 1.0)
	else:
		var palettes: Array = [
			[Color(0.30, 0.92, 1.0, 1.0), Color(0.76, 0.56, 1.0, 1.0)],
			[Color(0.86, 0.54, 1.0, 1.0), Color(0.38, 0.96, 0.92, 1.0)],
			[Color(0.42, 0.98, 0.82, 1.0), Color(0.54, 0.80, 1.0, 1.0)],
		]
		var pal: Array = palettes[randi() % palettes.size()]
		_bell_col = pal[0] as Color
		_accent_col = pal[1] as Color

	var tex_path: String = "res://assets/sprites/events/glowing_jellyfish.png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			_sprite = Sprite2D.new()
			_sprite.texture = tex
			_sprite.centered = true
			var s_fit: float = (96.0 * _scale_factor) / maxf(1.0, float(maxi(tex.get_width(), tex.get_height())))
			_sprite.scale = Vector2(s_fit, s_fit)
			if is_golden:
				_sprite.modulate = Color(1.0, 0.92, 0.56, 1.0)
			add_child(_sprite)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_caught or _is_done:
		return
	_age += delta
	# Pulsing propulsion burst synced with bell contraction
	var pulse_thrust: float = 0.72 + 0.52 * maxf(0.0, sin(_age * 3.1 + _phase))
	global_position.x += _dir_x * _speed_x * pulse_thrust * delta
	global_position.y = _base_y + sin(_age * 1.9 + _phase) * 34.0
	rotation = _dir_x * (0.16 + sin(_age * 3.1 + _phase) * 0.09)

	if _sprite != null:
		var sq: float = sin(_age * 3.1 + _phase) * 0.11
		var base_s: float = absf(_sprite.scale.x)
		_sprite.scale = Vector2(base_s * (1.0 + sq), base_s * (1.0 - sq * 0.8))

	if (_dir_x > 0.0 and global_position.x >= _exit_x) or (_dir_x < 0.0 and global_position.x <= _exit_x):
		_is_done = true
		remove_from_group("ocean_jellyfish")
		missed.emit()
		queue_free()
		return

	queue_redraw()


func contains_point(world_pos: Vector2) -> bool:
	if _is_caught or _is_done:
		return false
	return global_position.distance_to(world_pos) <= 72.0 * _scale_factor


func collect() -> void:
	if _is_caught or _is_done:
		return
	_is_caught = true
	remove_from_group("ocean_jellyfish")
	caught.emit(is_golden, global_position)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.55, 1.55), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)


func dismiss_early() -> void:
	if _is_caught or _is_done:
		return
	_is_done = true
	remove_from_group("ocean_jellyfish")
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _draw() -> void:
	var s: float = _scale_factor
	var ng: float = GameState.night_glow
	var pulse: float = sin(_age * 3.1 + _phase)
	var bell_w: float = (34.0 + pulse * 4.5) * s
	var bell_h: float = (27.0 - pulse * 3.2) * s

	# Soft bioluminescent aura halo (extra dazzling at Sunset/Night & for Golden Pearl Jellies!)
	var halo_a: float = (0.20 + ng * 0.24) * (1.35 if is_golden else 1.0)
	draw_circle(Vector2(0.0, -4.0 * s), 52.0 * s * (1.0 + pulse * 0.07), Color(_bell_col.r, _bell_col.g, _bell_col.b, halo_a))
	draw_arc(Vector2(0.0, -4.0 * s), 44.0 * s, 0.0, TAU, 28, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.24 + ng * 0.30), 2.2, true)

	if _sprite != null:
		return

	# 5 flowing sine-wave ribbon tentacles
	for ti: int in range(5):
		var tx: float = (float(ti) - 2.0) * 10.5 * s
		var t_len: float = (46.0 if ti == 2 else (38.0 if (ti == 1 or ti == 3) else 30.0)) * s
		var pts := PackedVector2Array()
		for seg: int in range(7):
			var frac: float = float(seg) / 6.0
			var wave: float = sin(_age * 5.2 + _phase + float(ti) * 0.9 - frac * 3.8) * (9.5 * frac * s)
			pts.append(Vector2(tx + wave, 4.0 * s + frac * t_len))
		var t_col: Color = _accent_col if (ti % 2 == 1) else _bell_col
		draw_polyline(pts, Color(t_col.r, t_col.g, t_col.b, 0.78), (3.0 if ti == 2 else 2.2) * s, true)

	# Translucent domed umbrella bell
	var bell_pts := PackedVector2Array()
	var steps: int = 16
	for i: int in range(steps + 1):
		var a: float = PI + (PI * float(i) / float(steps))
		bell_pts.append(Vector2(cos(a) * bell_w, sin(a) * bell_h + 4.0 * s))
	# Gently scalloped bottom rim
	for j: int in range(5, -1, -1):
		var frac: float = float(j) / 5.0
		var rx: float = lerpf(-bell_w, bell_w, frac)
		var ry: float = 4.0 * s + (5.0 * s if (j % 2 == 1) else 0.5 * s)
		bell_pts.append(Vector2(rx, ry))

	draw_colored_polygon(bell_pts, Color(_bell_col.r, _bell_col.g, _bell_col.b, 0.68))
	var loop := PackedVector2Array(bell_pts)
	loop.append(bell_pts[0])
	draw_polyline(loop, Color(0.95, 0.99, 1.0, 0.90), 2.4 * s, true)

	# Luminous inner core (or golden pearl orb inside rare Golden Jellies!)
	if is_golden:
		draw_circle(Vector2(0.0, -8.0 * s), 12.0 * s, Color(1.0, 0.96, 0.78, 0.96))
		draw_arc(Vector2(0.0, -8.0 * s), 12.0 * s, 0.0, TAU, 18, Color(0.94, 0.68, 0.14, 0.95), 2.2 * s, true)
		draw_circle(Vector2(-3.5 * s, -11.5 * s), 3.6 * s, Color.WHITE)
	else:
		draw_circle(Vector2(0.0, -9.0 * s), 13.0 * s, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.48))
		draw_circle(Vector2(-10.0 * s, -12.0 * s), 4.0 * s, Color(1.0, 1.0, 1.0, 0.85))
		draw_circle(Vector2(9.0 * s, -10.0 * s), 2.6 * s, Color(1.0, 0.98, 0.82, 0.85))

	# Cute cozy smiling eyes
	draw_circle(Vector2(-7.5 * s, -2.0 * s), 2.8 * s, Color(0.10, 0.14, 0.26, 0.92))
	draw_circle(Vector2(7.5 * s, -2.0 * s), 2.8 * s, Color(0.10, 0.14, 0.26, 0.92))
	draw_circle(Vector2(-8.3 * s, -3.0 * s), 1.0 * s, Color.WHITE)
	draw_circle(Vector2(6.7 * s, -3.0 * s), 1.0 * s, Color.WHITE)

extends Node2D
## Wandering Merchant Sea Turtle that swims across the reef every 15-30 minutes.
## Tap before it crosses off-screen to pause it and browse exclusive flash deals!

signal tapped()
signal departed(was_visited: bool)

const CREATURE_SWIM_SHADER: Shader = preload("res://resources/shaders/creature_swim.gdshader")

var _dir_x: float = 1.0
var _speed_x: float = 46.0
var _base_y: float = 520.0
var _exit_x: float = 1220.0
var _age: float = 0.0
var _paused_for_shop: bool = false
var _was_visited: bool = false
var _departing_fast: bool = false
var _is_done: bool = false
var _sprite: Sprite2D = null
var _sprite_mat: ShaderMaterial = null
var _font: Font = null


func setup(start_pos: Vector2, dir_x: float, exit_x: float, speed_x: float = 46.0) -> void:
	global_position = start_pos
	_base_y = start_pos.y
	_dir_x = 1.0 if dir_x >= 0.0 else -1.0
	_exit_x = exit_x
	_speed_x = maxf(30.0, speed_x)
	_font = ThemeDB.fallback_font
	z_index = 242
	add_to_group("ocean_merchant")

	var tex_path: String = "res://assets/sprites/events/merchant_turtle.png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			_sprite = Sprite2D.new()
			_sprite.texture = tex
			_sprite.centered = true
			_sprite_mat = ShaderMaterial.new()
			_sprite_mat.shader = CREATURE_SWIM_SHADER
			_sprite_mat.set_shader_parameter("anim_mode", 0)
			_sprite_mat.set_shader_parameter("wave_amp", 0.016)
			_sprite.material = _sprite_mat
			var s_fit: float = 224.0 / maxf(1.0, float(tex.get_width()))
			_sprite.scale = Vector2(s_fit * _dir_x, s_fit)
			add_child(_sprite)
	if _sprite_mat != null:
		_sprite_mat.set_shader_parameter("swim_phase", _age * 3.8)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_done:
		return
	_age += delta

	if _paused_for_shop:
		# Hover gently in place while the player browses the Merchant's flash deals
		global_position.y = _base_y + sin(_age * 2.2) * 8.0
		rotation = sin(_age * 1.6) * 0.04
	else:
		var spd: float = _speed_x * (3.8 if _departing_fast else 1.0)
		global_position.x += _dir_x * spd * delta
		global_position.y = _base_y + sin(_age * 1.65) * 20.0
		rotation = sin(_age * 1.65) * 0.06 * _dir_x

		if (_dir_x > 0.0 and global_position.x >= _exit_x) or (_dir_x < 0.0 and global_position.x <= _exit_x):
			_is_done = true
			remove_from_group("ocean_merchant")
			departed.emit(_was_visited)
			queue_free()
			return

	if _sprite_mat != null:
		_sprite_mat.set_shader_parameter("swim_phase", _age * 3.8)
	queue_redraw()


func contains_point(world_pos: Vector2) -> bool:
	if _is_done or _departing_fast:
		return false
	return global_position.distance_to(world_pos) <= 102.0


func on_tapped() -> void:
	if _is_done or _departing_fast:
		return
	_paused_for_shop = true
	_was_visited = true
	tapped.emit()


func resume_and_depart() -> void:
	if _is_done:
		return
	_paused_for_shop = false
	_departing_fast = true


func dismiss_early() -> void:
	if _is_done:
		return
	_is_done = true
	remove_from_group("ocean_merchant")
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _draw() -> void:
	var ng: float = GameState.night_glow
	var pulse: float = 0.85 + 0.15 * sin(_age * 4.2)

	# Warm lantern glow aura behind the Merchant Turtle
	var lantern_pos := Vector2(-66.0 * _dir_x, -28.0) if _sprite != null else Vector2(-38.0 * _dir_x, -26.0)
	draw_circle(lantern_pos, (56.0 + ng * 36.0) * pulse, Color(1.0, 0.86, 0.36, 0.24 + ng * 0.30))

	if _sprite == null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_dir_x, 1.0))
		var flap: float = sin(_age * 4.2) * 16.0
		var skin_col := Color(0.24, 0.64, 0.56, 1.0)
		var skin_dark := Color(0.13, 0.39, 0.36, 1.0)
		var shell_col := Color(0.58, 0.36, 0.18, 1.0)
		var shell_hi := Color(0.84, 0.60, 0.28, 1.0)
		var outline := Color(0.16, 0.12, 0.10, 0.94)

		# Back flipper & tail
		var back_flip := PackedVector2Array([
			Vector2(-48.0, 12.0), Vector2(-76.0, 20.0 - flap * 0.45),
			Vector2(-68.0, 32.0 - flap * 0.35), Vector2(-36.0, 22.0),
		])
		draw_colored_polygon(back_flip, skin_dark)

		# Front paddling flipper (behind body)
		var far_flip := PackedVector2Array([
			Vector2(18.0, 12.0), Vector2(46.0, 32.0 - flap * 0.55),
			Vector2(28.0, 42.0 - flap * 0.45), Vector2(4.0, 22.0),
		])
		draw_colored_polygon(far_flip, skin_dark)

		# Friendly turtle head & cozy smile
		var head := _ellipse(Vector2(66.0, -4.0), 22.0, 16.0, 16)
		draw_colored_polygon(head, skin_col)
		_draw_loop(head, outline, 2.4)
		# Cute merchant bandanna/visor cap
		draw_arc(Vector2(64.0, -10.0), 17.0, PI * 1.1, PI * 1.95, 14, Color(0.82, 0.26, 0.24, 1.0), 6.0, true)
		draw_circle(Vector2(73.0, -6.0), 4.6, Color.WHITE)
		draw_circle(Vector2(74.5, -6.0), 2.5, Color(0.08, 0.12, 0.20, 1.0))
		draw_circle(Vector2(73.6, -7.2), 1.0, Color.WHITE)
		draw_arc(Vector2(74.0, 2.0), 6.5, 0.15, PI * 0.72, 10, outline, 2.0, true)

		# Domed golden-amber shell
		var shell := PackedVector2Array()
		for i: int in range(17):
			var a: float = PI + (PI * float(i) / 16.0)
			shell.append(Vector2(cos(a) * 56.0, sin(a) * 34.0 + 12.0))
		shell.append(Vector2(52.0, 20.0))
		shell.append(Vector2(-52.0, 20.0))
		draw_colored_polygon(shell, shell_col)
		_draw_loop(shell, outline, 3.0)
		# Shell hexagonal scute highlights
		for sx: float in [-24.0, 0.0, 24.0]:
			var scute := _ellipse(Vector2(sx, -2.0), 13.0, 9.0, 8)
			draw_colored_polygon(scute, shell_hi * Color(1, 1, 1, 0.72))

		# Belly plastron rim
		draw_line(Vector2(-50.0, 18.0), Vector2(50.0, 18.0), Color(0.95, 0.86, 0.62, 0.95), 6.0, true)

		# Woven treasure merchant pack strapped to shell
		var pack := Rect2(Vector2(-32.0, -44.0), Vector2(56.0, 30.0))
		draw_rect(pack, Color(0.48, 0.27, 0.13, 1.0), true)
		draw_rect(pack, Color(1.0, 0.82, 0.30, 1.0), false, 3.0)
		# Leather straps over shell
		draw_line(Vector2(-18.0, -14.0), Vector2(-18.0, 18.0), Color(0.32, 0.18, 0.09, 1.0), 4.5, true)
		draw_line(Vector2(14.0, -14.0), Vector2(14.0, 18.0), Color(0.32, 0.18, 0.09, 1.0), 4.5, true)
		# Overflowing gold coins & glowing pearls inside pack
		for cx: float in [-20.0, -8.0, 6.0, 16.0]:
			draw_circle(Vector2(cx, -44.0), 6.5, Color(1.0, 0.84, 0.24, 1.0))
			draw_arc(Vector2(cx, -44.0), 6.5, 0.0, TAU, 10, Color(0.68, 0.42, 0.06, 0.9), 1.6, true)
		draw_circle(Vector2(-2.0, -50.0), 7.5, Color(1.0, 0.94, 0.98, 1.0))
		draw_arc(Vector2(-2.0, -50.0), 7.5, 0.0, TAU, 12, Color(0.84, 0.64, 0.92, 0.92), 1.8, true)

		# Hanging swinging brass lantern on wooden hook at back of pack
		var hook_top := Vector2(-46.0, -46.0)
		draw_line(Vector2(-32.0, -34.0), hook_top, Color(0.36, 0.22, 0.10, 1.0), 3.6, true)
		var swing: float = sin(_age * 3.8) * 5.0
		var lantern_c := hook_top + Vector2(swing, 18.0)
		draw_line(hook_top, lantern_c + Vector2(0.0, -7.0), Color(0.92, 0.74, 0.26, 1.0), 2.2, true)
		draw_circle(lantern_c, 9.5, Color(1.0, 0.94, 0.56, 0.96))
		draw_arc(lantern_c, 9.5, 0.0, TAU, 14, Color(0.56, 0.36, 0.08, 1.0), 2.4, true)

		# Near foreground paddling flipper
		var near_flip := PackedVector2Array([
			Vector2(14.0, 12.0), Vector2(36.0, 38.0 + flap),
			Vector2(12.0, 44.0 + flap * 0.85), Vector2(-6.0, 18.0),
		])
		draw_colored_polygon(near_flip, skin_col)
		_draw_loop(near_flip, outline, 2.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Crisp floating callout label while crossing (before leaving)
	if _font != null and not _departing_fast and not _paused_for_shop:
		var bob_y: float = -76.0 + sin(_age * 4.0) * 5.0
		var pos := Vector2(-110.0, bob_y)
		draw_string(_font, pos + Vector2(2.0, 2.0), "MERCHANT! TAP", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 24, Color(0.05, 0.12, 0.20, 0.88))
		draw_string(_font, pos, "MERCHANT! TAP", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 24, Color(1.0, 0.93, 0.44, 0.98))


func _ellipse(center: Vector2, rx: float, ry: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(segs):
		var a: float = (TAU / float(segs)) * float(i)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_loop(pts: PackedVector2Array, col: Color, w: float) -> void:
	if pts.size() < 3:
		return
	var lp := PackedVector2Array(pts)
	lp.append(pts[0])
	draw_polyline(lp, col, w, true)

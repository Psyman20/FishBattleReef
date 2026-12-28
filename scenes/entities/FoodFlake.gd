extends Node2D
## Sinking edible food flake dropped when the player taps the tank.

@export var sink_speed: float = 58.0
@export var sway_amplitude: float = 18.0
@export var sway_frequency: float = 2.5

const MAX_LIFETIME: float = 22.0

var bottom_y: float = 1520.0
var is_eaten: bool = false

var _origin_x: float = 0.0
var _age: float = 0.0
var _phase: float = 0.0
var _settled: bool = false
var _settled_time: float = 0.0
var _vel: Vector2 = Vector2.ZERO
var _in_updraft: bool = false
var _spin_dir: float = 1.0
var _tank_ref: Node = null
var _riding_bubble: Node2D = null
var _ride_offset_x: float = 0.0
var _flake_poly: PackedVector2Array = PackedVector2Array()
var _inner_flake_poly: PackedVector2Array = PackedVector2Array()
var _flake_color: Color = Color(0.95, 0.72, 0.36, 1.0)


func _ready() -> void:
	add_to_group("food_flakes")
	_origin_x = global_position.x
	_phase = randf_range(0.0, TAU)
	_spin_dir = 1.0 if randf() > 0.5 else -1.0
	sink_speed *= randf_range(0.85, 1.15)
	_tank_ref = get_tree().get_first_node_in_group("tank_controller")
	_build_flake_shape()
	scale = Vector2(0.2, 0.2)
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _build_flake_shape() -> void:
	var palette: Array[Color] = [
		Color(0.95, 0.72, 0.35, 1.0),
		Color(0.89, 0.56, 0.32, 1.0),
		Color(0.76, 0.79, 0.41, 1.0),
	]
	_flake_color = palette[randi() % palette.size()]
	var pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	var count: int = 6
	for i: int in range(count):
		var angle: float = (TAU / float(count)) * float(i)
		var r: float = randf_range(7.5, 12.5)
		var pt := Vector2(cos(angle) * r * 1.15, sin(angle) * r * 0.72)
		pts.append(pt)
		inner_pts.append(pt * 0.84 + Vector2(-1.0, -1.0))
	_flake_poly = pts
	_inner_flake_poly = inner_pts


func _process(delta: float) -> void:
	if is_eaten:
		return

	_age += delta
	if _age >= MAX_LIFETIME:
		queue_free()
		return

	var was_in_updraft: bool = _in_updraft
	_in_updraft = false

	# 1. Check if already riding on top of a floating coin/pearl bubble
	if _riding_bubble != null:
		if not is_instance_valid(_riding_bubble) or (_riding_bubble.has_method("is_collected") and bool(_riding_bubble.call("is_collected"))):
			# Bubble popped! Give the flake a cute little upward hop before resuming sinking
			_riding_bubble = null
			z_index = 0
			_vel = Vector2(randf_range(-34.0, 34.0), -58.0)
			_settled = false
			_settled_time = 0.0
		else:
			_settled = false
			_settled_time = 0.0
			modulate.a = 1.0
			var br: float = float(_riding_bubble.call("get_visual_radius")) if _riding_bubble.has_method("get_visual_radius") else 34.0
			var clamped_ox: float = clampf(_ride_offset_x, -br * 0.55, br * 0.55)
			var dome_y: float = -sqrt(maxf(0.0, br * br - clamped_ox * clamped_ox)) - 4.0
			var perch_pos: Vector2 = _riding_bubble.global_position + Vector2(clamped_ox, dome_y)
			global_position = global_position.lerp(perch_pos, clampf(delta * 24.0, 0.0, 1.0))
			_origin_x = global_position.x - sin(_age * sway_frequency + _phase) * sway_amplitude
			var slope_rot: float = atan2(clamped_ox, maxf(10.0, br)) * 0.55 + sin(_age * 4.2 + _phase) * 0.07
			rotation = lerpf(rotation, slope_rot, clampf(delta * 10.0, 0.0, 1.0))
			_vel = Vector2.ZERO
			if was_in_updraft:
				queue_redraw()
			return

	# 2. Check if sinking onto the top dome of a rising coin/pearl bubble
	if _try_land_on_bubble():
		if was_in_updraft:
			queue_redraw()
		return

	# 3. Interact with Bubble Volcano rising updraft stream!
	var updraft_applied: bool = _apply_volcano_updraft(delta)

	if updraft_applied:
		_settled = false
		_settled_time = 0.0
		modulate.a = 1.0
		position += _vel * delta
		var vp_w: float = get_viewport_rect().size.x
		position.x = clampf(position.x, 72.0, maxf(200.0, vp_w - 72.0))
		_origin_x = position.x - sin(_age * sway_frequency + _phase) * sway_amplitude
	elif not _settled:
		# Smoothly decay any residual fountain velocity from leaving the volcano plume
		if _vel.length_squared() > 4.0:
			_vel.x = move_toward(_vel.x, 0.0, delta * 155.0)
			_vel.y = move_toward(_vel.y, sink_speed, delta * 260.0)
			position += _vel * delta
			var vp_w: float = get_viewport_rect().size.x
			position.x = clampf(position.x, 72.0, maxf(200.0, vp_w - 72.0))
			position.y = maxf(215.0, position.y)
			_origin_x = position.x - sin(_age * sway_frequency + _phase) * sway_amplitude
			rotation = lerpf(rotation, sin(_age * sway_frequency + _phase) * 0.32, clampf(delta * 5.0, 0.0, 1.0))
		else:
			_vel = Vector2.ZERO
			position.y += sink_speed * delta
			position.x = _origin_x + sin(_age * sway_frequency + _phase) * sway_amplitude
			rotation = sin(_age * sway_frequency + _phase) * 0.32

		if position.y >= bottom_y:
			position.y = bottom_y
			_vel = Vector2.ZERO
			_settled = true
	else:
		_settled_time += delta
		modulate.a = clampf(1.0 - (_settled_time / 3.2), 0.0, 1.0)
		if _settled_time >= 3.2:
			queue_free()

	if _in_updraft or was_in_updraft:
		queue_redraw()


func apply_water_wave(wave_pos: Vector2, wave_dir: Vector2, strength: float = 1.0) -> bool:
	## Displaces and swirls this food flake when the player drags finger-ripple currents through the water!
	if is_eaten:
		return false
	const WAVE_RADIUS: float = 175.0
	var to_flake: Vector2 = global_position - wave_pos
	var dist: float = to_flake.length()
	if dist > WAVE_RADIUS:
		return false
	var falloff: float = pow(clampf(1.0 - (dist / WAVE_RADIUS), 0.0, 1.0), 0.75)
	var away_dir: Vector2 = to_flake.normalized() if dist > 2.0 else Vector2(randf_range(-1.0, 1.0), -0.5).normalized()
	var flow_dir: Vector2 = wave_dir.normalized() if wave_dir.length_squared() > 0.001 else away_dir

	# Knock gently off a bubble if caught directly in a wave
	if _riding_bubble != null and falloff > 0.32:
		_riding_bubble = null
		z_index = 0

	# Stir settled flakes gracefully back up off the sand!
	if _settled:
		_settled = false
		_settled_time = 0.0
		modulate.a = 1.0

	var impulse: Vector2 = flow_dir * (235.0 * falloff * strength) + away_dir * (95.0 * falloff * strength) + Vector2(0.0, -34.0 * falloff * strength)
	_vel += impulse
	if _vel.length() > 340.0:
		_vel = _vel.normalized() * 340.0
	rotation += (flow_dir.x * 0.24 + 0.14 * _spin_dir) * falloff
	return true


func _apply_volcano_updraft(delta: float) -> bool:
	if not GameState.has_bubble_volcano():
		return false
	if not is_instance_valid(_tank_ref):
		_tank_ref = get_tree().get_first_node_in_group("tank_controller")
	if _tank_ref == null or not _tank_ref.has_method("get_volcano_updraft_info"):
		return false

	var vinfo: Dictionary = _tank_ref.call("get_volcano_updraft_info")
	if not bool(vinfo.get("active", false)):
		return false

	var base: Vector2 = vinfo["base"] as Vector2
	var top_y: float = float(vinfo.get("top_y", 320.0))
	var surface_cap: float = top_y - 46.0

	if position.y < surface_cap or position.y > base.y + 44.0:
		return false

	var span: float = maxf(160.0, base.y - surface_cap)
	var height_t: float = clampf((base.y - position.y) / span, 0.0, 1.0)
	var plume_center_x: float = base.x + sin(_age * 1.4) * 14.0 * height_t
	var half_w: float = lerpf(48.0, 86.0, height_t)
	var dx: float = position.x - plume_center_x
	if absf(dx) > half_w:
		return false

	_in_updraft = true
	var center_strength: float = clampf(1.0 - absf(dx) / half_w, 0.15, 1.0)
	var target_vy: float = -lerpf(95.0, 225.0, center_strength) + sink_speed * 0.45

	# Gentle bubbling turbulence inside the column; fountain outward near the water surface!
	var target_vx: float = sin(_age * 7.5 + _phase) * 78.0
	if height_t > 0.78:
		var push_dir: float = signf(dx) if absf(dx) > 6.0 else _spin_dir
		target_vx += push_dir * lerpf(90.0, 185.0, (height_t - 0.78) / 0.22)
		target_vy = lerpf(target_vy, -18.0, (height_t - 0.78) / 0.22)

	_vel.x = lerpf(_vel.x, target_vx, clampf(delta * 6.5, 0.0, 1.0))
	_vel.y = lerpf(_vel.y, target_vy, clampf(delta * 7.5, 0.0, 1.0))
	rotation += delta * (4.2 + center_strength * 4.5) * _spin_dir
	return true


func _try_land_on_bubble() -> bool:
	var bubbles: Array[Node] = get_tree().get_nodes_in_group("bubble_drops")
	for node: Node in bubbles:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_collected") and bool(node.call("is_collected")):
			continue
		var b: Node2D = node as Node2D
		var br: float = float(b.call("get_visual_radius")) if b.has_method("get_visual_radius") else 34.0
		var diff: Vector2 = global_position - b.global_position
		if absf(diff.x) <= br * 0.92 and diff.y >= -(br + 16.0) and diff.y <= br * 0.28:
			_riding_bubble = b
			z_index = 250
			_ride_offset_x = clampf(diff.x, -br * 0.52, br * 0.52)
			_settled = false
			_settled_time = 0.0
			modulate.a = 1.0
			_vel = Vector2.ZERO
			if b.has_method("on_flake_landed"):
				b.call("on_flake_landed")
			return true
	return false


func get_riding_bubble() -> Node2D:
	if is_instance_valid(_riding_bubble) and (not _riding_bubble.has_method("is_collected") or not bool(_riding_bubble.call("is_collected"))):
		return _riding_bubble
	return null


func consume() -> void:
	if is_eaten:
		return
	is_eaten = true
	_riding_bubble = null
	remove_from_group("food_flakes")
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.4, 1.4), 0.1)
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	if _flake_poly.size() < 3:
		return
	# Subtle shadow & precomputed warm flake body
	draw_colored_polygon(_flake_poly, _flake_color.darkened(0.28))
	draw_colored_polygon(_inner_flake_poly, _flake_color)
	# Highlight speck
	draw_circle(Vector2(-2.5, -2.0), 2.4, _flake_color.lightened(0.45))

	# Tiny shimmering air bubble clinging to the flake while riding the volcano updraft
	if _in_updraft:
		var b_pos := Vector2(6.0, -5.5)
		draw_circle(b_pos, 4.2, Color(0.76, 0.98, 1.0, 0.42))
		draw_arc(b_pos, 4.2, 0.0, TAU, 12, Color(0.95, 1.0, 1.0, 0.88), 1.4, true)

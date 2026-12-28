extends Node2D
## Interactive animated boss projectile / arena hazard (Ink Orbs, Magma Meteors, Voltaic Spheres,
## Spinning Saw-Discs, Falling Reef Boulders, Cosmic Storm Orbs).
## Players can TAP hazards mid-flight to shatter or deflect them before they strike their fish!

signal shattered(world_pos: Vector2, deflected_damage: int)
signal impacted(world_pos: Vector2)

const VFX_METEOR: Texture2D = preload("res://assets/sprites/vfx/vfx_meteor_orb.png")
const VFX_SAW_DISC: Texture2D = preload("res://assets/sprites/vfx/vfx_saw_disc.png")
const VFX_VORTEX: Texture2D = preload("res://assets/sprites/vfx/vfx_vortex_swirl.png")
const VFX_SHOCKWAVE: Texture2D = preload("res://assets/sprites/vfx/vfx_shockwave_ring.png")

var hazard_kind: String = "ink_orb" # "ink_orb", "acid_orb", "voltaic_orb", "magma_meteor", "saw_disc", "boulder", "solar_orb", "storm_orb"
var damage: int = 12
var _velocity: Vector2 = Vector2.ZERO
var _gravity: float = 0.0
var _target_fish: Node2D = null
var _homing_strength: float = 0.0
var _age: float = 0.0
var _max_lifetime: float = 4.6
var _radius: float = 34.0
var _hit_radius: float = 76.0
var _floor_y: float = 1600.0
var _deflect_boss: Node2D = null
var _deflect_dmg: int = 0
var _is_done: bool = false
var _is_deflected: bool = false
var _spin: float = 0.0
var _trail_color: Color = Color(1.0, 0.56, 0.18, 1.0)
var _trail_pts: Array[Vector2] = []
var _trail_accum: float = 0.0


func setup(kind: String, start_pos: Vector2, init_vel: Vector2, dmg: int, floor_y: float, target_fish: Node2D = null, boss_ref: Node2D = null, deflect_dmg: int = 0) -> void:
	hazard_kind = kind
	global_position = start_pos
	_velocity = init_vel
	damage = maxi(2, dmg)
	_floor_y = floor_y
	_target_fish = target_fish
	_deflect_boss = boss_ref
	_deflect_dmg = deflect_dmg
	z_index = 245
	add_to_group("boss_hazards")

	match hazard_kind:
		"magma_meteor":
			_gravity = 420.0
			_radius = 30.0
			_hit_radius = 80.0
		"boulder":
			_gravity = 260.0
			_radius = 36.0
			_hit_radius = 84.0
		"saw_disc":
			_radius = 34.0
			_hit_radius = 82.0
			_homing_strength = 1.1
		"voltaic_orb", "solar_orb", "storm_orb":
			_radius = 30.0
			_hit_radius = 80.0
			_homing_strength = 2.4
		_:
			# ink_orb, acid_orb
			_radius = 30.0
			_hit_radius = 80.0
			_homing_strength = 1.8

	match hazard_kind:
		"ink_orb":
			_trail_color = Color(0.68, 0.28, 1.0, 1.0)
		"acid_orb":
			_trail_color = Color(0.32, 0.98, 0.42, 1.0)
		"voltaic_orb":
			_trail_color = Color(0.76, 0.46, 1.0, 1.0)
		"storm_orb":
			_trail_color = Color(0.38, 0.96, 1.0, 1.0)
		"saw_disc":
			_trail_color = Color(0.32, 0.96, 0.96, 1.0)
		"boulder":
			_trail_color = Color(0.72, 0.66, 0.56, 1.0)
		"solar_orb":
			_trail_color = Color(1.0, 0.88, 0.32, 1.0)
		_:
			_trail_color = Color(1.0, 0.56, 0.18, 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_done:
		return
	_age += delta
	_spin += delta * (14.0 if hazard_kind == "saw_disc" else 5.5)

	if _is_deflected:
		if not is_instance_valid(_deflect_boss) or not bool(_deflect_boss.call("is_alive")):
			_finish_fade()
			return
		var b_center: Vector2 = _deflect_boss.call("get_combat_center") if _deflect_boss.has_method("get_combat_center") else _deflect_boss.global_position
		var to_b: Vector2 = b_center - global_position
		if to_b.length() <= 64.0:
			if _deflect_dmg > 0 and _deflect_boss.has_method("take_raw_damage"):
				_deflect_boss.call("take_raw_damage", _deflect_dmg)
			_finish_fade()
			return
		global_position += to_b.normalized() * 880.0 * delta
		queue_redraw()
		return

	if _age >= _max_lifetime:
		_finish_fade()
		return

	if _gravity > 0.0:
		_velocity.y += _gravity * delta
	elif _homing_strength > 0.0 and is_instance_valid(_target_fish) and bool(_target_fish.call("is_alive")):
		var desired_dir: Vector2 = (_target_fish.global_position - global_position).normalized()
		var spd: float = maxf(135.0, _velocity.length())
		_velocity = _velocity.lerp(desired_dir * spd, clampf(delta * _homing_strength, 0.0, 1.0))

	global_position += _velocity * delta
	_trail_accum += delta
	if _trail_accum >= 0.032:
		_trail_accum = 0.0
		_trail_pts.append(global_position)
		if _trail_pts.size() > 7:
			_trail_pts.pop_front()

	# Arming grace window (0.48s) so hazards visibly launch outward from the boss
	# before hitting melee fish swarming the boss — giving players a fair tap window!
	if _age >= 0.48:
		var fish_list: Array[Node] = get_tree().get_nodes_in_group("reef_fish")
		for node: Node in fish_list:
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			if node.has_method("is_alive") and not bool(node.call("is_alive")):
				continue
			var f: Node2D = node as Node2D
			if global_position.distance_to(f.global_position) <= _radius + 30.0:
				_explode_on_fish(fish_list)
				return

	# Explode or fade on seafloor / out of bounds
	if global_position.y >= _floor_y + 24.0 or (_age >= 0.6 and (global_position.x < -220.0 or global_position.x > 1340.0)):
		_finish_fade()
		return

	queue_redraw()


func contains_point(world_pos: Vector2) -> bool:
	if _is_done or _is_deflected:
		return false
	return global_position.distance_to(world_pos) <= _hit_radius


func tap_shatter() -> bool:
	if _is_done or _is_deflected:
		return false
	remove_from_group("boss_hazards")
	if _deflect_dmg > 0 and is_instance_valid(_deflect_boss) and bool(_deflect_boss.call("is_alive")):
		_is_deflected = true
		if hazard_kind == "saw_disc":
			_trail_color = Color(1.0, 0.90, 0.34, 1.0)
		shattered.emit(global_position, _deflect_dmg)
		queue_redraw()
		return true
	_is_done = true
	shattered.emit(global_position, 0)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.5, 1.5), 0.14)
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(queue_free)
	return true


func dismiss() -> void:
	if _is_done:
		return
	_is_done = true
	remove_from_group("boss_hazards")
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(queue_free)


func _explode_on_fish(fish_list: Array[Node]) -> void:
	_is_done = true
	remove_from_group("boss_hazards")
	var splash_r: float = _radius + 78.0
	for node: Node in fish_list:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var f: Node2D = node as Node2D
		if global_position.distance_to(f.global_position) <= splash_r and f.has_method("take_boss_damage"):
			f.call("take_boss_damage", damage, global_position)
	impacted.emit(global_position)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.85, 1.85), 0.18)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)


func _finish_fade() -> void:
	_is_done = true
	remove_from_group("boss_hazards")
	queue_free()


func _draw_hazard_tex(tex: Texture2D, center: Vector2, sz: float, rot: float, tint: Color, double_glow: bool = true) -> void:
	if tex == null or tint.a <= 0.01:
		return
	draw_set_transform(center, rot, Vector2.ONE)
	if double_glow:
		var gs: float = sz * 1.24
		draw_texture_rect(tex, Rect2(Vector2(-gs * 0.5, -gs * 0.5), Vector2(gs, gs)), false, Color(tint.r, tint.g, tint.b, tint.a * 0.36))
	draw_texture_rect(tex, Rect2(Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz)), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	var pulse: float = 0.90 + 0.10 * sin(_age * 14.0)
	var r: float = _radius * pulse
	var d_sz: float = r * 2.55

	# Glowing motion-echo trail behind every flying hazard!
	for ti: int in range(_trail_pts.size()):
		var frac: float = float(ti + 1) / float(_trail_pts.size() + 1)
		var lpos: Vector2 = _trail_pts[ti] - global_position
		draw_circle(lpos, r * 0.68 * frac, Color(_trail_color.r, _trail_color.g, _trail_color.b, frac * 0.36))

	# Subtle pulsing TAP-TARGET warning ring so players immediately know hazards are tappable!
	if not _is_deflected:
		draw_arc(Vector2.ZERO, r + 13.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.42, 0.72), 2.8, true)

	match hazard_kind:
		"saw_disc":
			var disc_tint: Color = Color(1.0, 0.92, 0.44, 1.0) if _is_deflected else Color(0.92, 1.0, 1.0, 1.0)
			_draw_hazard_tex(VFX_SAW_DISC, Vector2.ZERO, d_sz * 1.15, _spin, disc_tint, true)
		"magma_meteor":
			_draw_hazard_tex(VFX_METEOR, Vector2.ZERO, d_sz * 1.12, _spin * 0.75, Color(1.0, 0.96, 0.92, 1.0), true)
		"boulder":
			_draw_hazard_tex(VFX_METEOR, Vector2.ZERO, d_sz * 1.10, _spin * 0.45, Color(0.66, 0.64, 0.60, 1.0), false)
		"solar_orb":
			_draw_hazard_tex(VFX_VORTEX, Vector2.ZERO, d_sz * 1.25, -_spin * 1.2, Color(1.0, 0.84, 0.28, 0.85), false)
			_draw_hazard_tex(VFX_METEOR, Vector2.ZERO, d_sz * 0.95, _spin, Color(1.0, 0.98, 0.78, 1.0), true)
		"voltaic_orb", "storm_orb":
			var v_tint: Color = Color(0.56, 0.96, 1.0, 1.0) if hazard_kind == "storm_orb" else Color(0.84, 0.62, 1.0, 1.0)
			_draw_hazard_tex(VFX_VORTEX, Vector2.ZERO, d_sz * 1.18, _spin * 1.3, v_tint, true)
			_draw_hazard_tex(VFX_SHOCKWAVE, Vector2.ZERO, d_sz * 0.88, -_spin * 1.6, Color(0.88, 0.98, 1.0, 0.95), false)
		"acid_orb":
			_draw_hazard_tex(VFX_VORTEX, Vector2.ZERO, d_sz * 1.15, _spin, Color(0.36, 1.0, 0.46, 0.95), true)
			_draw_hazard_tex(VFX_SHOCKWAVE, Vector2.ZERO, d_sz * 0.78, -_spin * 1.2, Color(0.76, 1.0, 0.42, 0.92), false)
		_:
			# ink_orb
			_draw_hazard_tex(VFX_VORTEX, Vector2.ZERO, d_sz * 1.18, _spin, Color(0.74, 0.34, 1.0, 0.95), true)
			draw_circle(Vector2.ZERO, r * 0.52, Color(0.14, 0.04, 0.24, 0.92))
			_draw_hazard_tex(VFX_SHOCKWAVE, Vector2.ZERO, d_sz * 0.74, -_spin * 1.3, Color(0.86, 0.48, 1.0, 0.88), false)

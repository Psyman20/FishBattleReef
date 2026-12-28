extends Node2D
## Boss enemy controller supporting all 20 reef bosses through the endless Primordial Ocean Sovereign.

signal hp_changed(current_hp: int, max_hp: int)
signal damage_taken(amount: int, world_pos: Vector2)
signal defeated(world_pos: Vector2, reward_coins: int, reward_pearls: int, boss_name: String, boss_id: String)
signal retreated()
signal telegraph_started(special_name: String)
signal telegraph_ended()
signal parried(counter_damage: int, world_pos: Vector2)
signal special_unleashed(special_name: String, world_pos: Vector2)
signal aoe_cleave_hit(origin: Vector2, radius: float, hit_count: int)
signal enraged(world_pos: Vector2)
signal stunned(world_pos: Vector2)
signal venom_ticked(amount: int, world_pos: Vector2)
signal armor_broken(world_pos: Vector2)
signal hazard_spawn_requested(kind: String, start_pos: Vector2, init_vel: Vector2, dmg: int, target_fish: Node2D, deflect_dmg: int)

const STRIKE_RANGE: float = 275.0
const AOE_CLEAVE_RADIUS: float = 195.0
const ENRAGED_AOE_CLEAVE_RADIUS: float = 235.0
const SPECIAL_AOE_RADIUS: float = 275.0
const PARRY_TAP_RADIUS: float = 152.0
const TELEGRAPH_DURATION: float = 1.45
const CREATURE_SWIM_SHADER: Shader = preload("res://resources/shaders/creature_swim.gdshader")
const VFX_CLAW_SLASH: Texture2D = preload("res://assets/sprites/vfx/vfx_claw_slash.png")
const VFX_SHOCKWAVE: Texture2D = preload("res://assets/sprites/vfx/vfx_shockwave_ring.png")
const VFX_TIDAL_WAVE: Texture2D = preload("res://assets/sprites/vfx/vfx_tidal_wave.png")
const VFX_LIGHTNING: Texture2D = preload("res://assets/sprites/vfx/vfx_lightning_bolt.png")
const VFX_TENTACLE: Texture2D = preload("res://assets/sprites/vfx/vfx_tentacle_strike.png")
const VFX_VORTEX: Texture2D = preload("res://assets/sprites/vfx/vfx_vortex_swirl.png")
const VFX_SAW_DISC: Texture2D = preload("res://assets/sprites/vfx/vfx_saw_disc.png")
const VFX_DANGER_RING: Texture2D = preload("res://assets/sprites/vfx/vfx_boss_danger_ring.png")
const VFX_PARRY_RETICLE: Texture2D = preload("res://assets/sprites/vfx/vfx_parry_reticle.png")
const SYMMETRICAL_BOSS_STYLES: Array[String] = ["crab", "magma_lobster", "squid", "kraken", "jellyfish", "abyssal_hydra", "chronos_octopus"]

var boss_id: String = "boss_crab"
var boss_style: String = "crab" # "crab", "shark", "squid", "spearfish", "kraken"
var movement_mode: String = "floor" # "floor", "swim", "float", "dart", "loom"
var boss_name: String = "Giant Reef Crab"
var boss_level: int = 1
var max_hp: int = 240
var current_hp: int = 240
var atk: int = 14
var def: int = 3
var attack_interval: float = 1.55
var reward_coins: int = 220
var reward_pearls: int = 3

var _floor_y: float = 1560.0
var _left_bound: float = 140.0
var _right_bound: float = 940.0
var _top_bound: float = 340.0
var _home_y: float = 1520.0
var _patrol_speed: float = 92.0
var _patrol_dir: float = -1.0
var _facing_x: float = -1.0
var _visual_flip_x: float = -1.0
var _velocity: Vector2 = Vector2.ZERO

var _state: String = "entering" # "entering", "fighting", "retreating", "dead"
var _time: float = 0.0
var _anim_phase: float = 0.0
var _attack_timer: float = 1.2
var _hit_flash: float = 0.0
var _attack_anim: float = 0.0
var _attack_side: float = 1.0
var _retreat_delay: float = 0.0
var _stun_timer: float = 0.0
var _stun_immunity: float = 0.0
var _attacks_until_special: int = 2
var _telegraph_time_left: float = 0.0
var _current_telegraph_duration: float = TELEGRAPH_DURATION
var _telegraph_special_name: String = ""
var _venom_dps: int = 0
var _venom_duration: float = 0.0
var _venom_tick_accum: float = 0.0
var _armor_break_timer: float = 0.0
var _enraged: bool = false
var _aoe_wave_progress: float = 0.0
var _aoe_wave_radius: float = AOE_CLEAVE_RADIUS
var _aoe_wave_is_special: bool = false
var _boss_sprite: Sprite2D = null
var _boss_sprite_mat: ShaderMaterial = null
var _boss_sprite_base_scale: float = 0.52
var _floor_shadow_poly: PackedVector2Array = PackedVector2Array()
var _attack_vfx: Array[Dictionary] = []
var _dash_timer: float = 0.0
var _dash_vel: Vector2 = Vector2.ZERO
var _crystal_shield_hp: int = 0
var _crystal_shield_max: int = 1
var _recoil_offset: Vector2 = Vector2.ZERO
var _recoil_squash: float = 0.0
var _windup_timer: float = 0.0
var _windup_target: Node2D = null
var _default_font: Font = null


func _ready() -> void:
	add_to_group("boss_enemies")
	z_index = 180
	_default_font = ThemeDB.fallback_font
	_floor_shadow_poly = _ellipse_points(Vector2(0.0, 44.0), 104.0, 20.0, 20)


func configure(config: Dictionary, floor_y: float, left_x: float, right_x: float, top_y: float = 340.0) -> void:
	boss_id = str(config.get("id", "boss_crab"))
	boss_style = str(config.get("style", "crab"))
	movement_mode = str(config.get("movement", "floor"))
	boss_name = str(config.get("display_name", "Giant Reef Crab"))
	boss_level = maxi(1, int(config.get("level", 1)))
	max_hp = maxi(40, int(config.get("max_hp", 240)))
	current_hp = max_hp
	atk = maxi(4, int(config.get("atk", 14)))
	def = maxi(0, int(config.get("def", 3)))
	attack_interval = maxf(0.45, float(config.get("attack_interval", 1.02)))
	reward_coins = maxi(50, int(config.get("reward_coins", 220)))
	reward_pearls = maxi(1, int(config.get("reward_pearls", 3)))

	_floor_y = floor_y
	_left_bound = left_x
	_right_bound = right_x
	_top_bound = top_y
	_compute_home_metrics()

	global_position = Vector2(right_x + 210.0, _home_y)
	_facing_x = -1.0
	_visual_flip_x = -1.0
	_attack_timer = attack_interval * 0.50
	_stun_timer = 0.0
	_stun_immunity = 0.0
	_attacks_until_special = 2
	_telegraph_time_left = 0.0
	_current_telegraph_duration = TELEGRAPH_DURATION
	_telegraph_special_name = _get_special_attack_name()
	_venom_dps = 0
	_venom_duration = 0.0
	_venom_tick_accum = 0.0
	_armor_break_timer = 0.0
	_enraged = false
	_aoe_wave_progress = 0.0
	_attack_vfx.clear()
	_dash_timer = 0.0
	_dash_vel = Vector2.ZERO
	_crystal_shield_hp = 0
	_recoil_offset = Vector2.ZERO
	_recoil_squash = 0.0
	_windup_timer = 0.0
	_windup_target = null
	_state = "entering"
	_setup_boss_sprite()
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _setup_boss_sprite() -> void:
	var path: String = "res://assets/sprites/bosses/boss_%s.png" % boss_style
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			if _boss_sprite == null:
				_boss_sprite = Sprite2D.new()
				_boss_sprite.show_behind_parent = true
				_boss_sprite.centered = true
				_boss_sprite_mat = ShaderMaterial.new()
				_boss_sprite_mat.shader = CREATURE_SWIM_SHADER
				_boss_sprite.material = _boss_sprite_mat
				add_child(_boss_sprite)
			_boss_sprite.texture = tex
			var tw: float = maxf(1.0, float(tex.get_width()))
			var th: float = maxf(1.0, float(tex.get_height()))
			var is_sym: bool = boss_style in SYMMETRICAL_BOSS_STYLES
			if movement_mode == "floor":
				_boss_sprite_base_scale = 278.0 / tw
			elif is_sym:
				_boss_sprite_base_scale = 286.0 / maxf(tw, th)
			else:
				_boss_sprite_base_scale = 315.0 / maxf(tw, th * 1.15)
			_boss_sprite_mat.set_shader_parameter("anim_mode", 1 if is_sym else 0)
			_boss_sprite_mat.set_shader_parameter("flash_color", Color(1.0, 0.96, 0.92, 1.0))
			_sync_boss_sprite()
			return
	if _boss_sprite != null:
		_boss_sprite.queue_free()
		_boss_sprite = null
		_boss_sprite_mat = null


func _sync_boss_sprite() -> void:
	if _boss_sprite == null:
		return
	var lunge_s: float = sin(_attack_anim * PI) * 0.18
	var windup_comp: float = (1.0 - clampf(_windup_timer / 0.24, 0.0, 1.0)) * 0.11 if _windup_timer > 0.0 else 0.0
	var sq: float = _recoil_squash
	var rage_s: float = 1.06 if _enraged else 1.0
	var sx: float = _boss_sprite_base_scale * rage_s * (1.0 + lunge_s - windup_comp + sq * 0.85)
	var sy: float = _boss_sprite_base_scale * rage_s * (1.0 - lunge_s * 0.42 + windup_comp * 0.85 - sq * 0.72)
	var is_sym: bool = boss_style in SYMMETRICAL_BOSS_STYLES
	if movement_mode == "floor":
		_boss_sprite.position = _recoil_offset + Vector2(sin(_attack_anim * PI) * _attack_side * 22.0, -48.0 - lunge_s * 42.0 + windup_comp * 26.0)
		_boss_sprite.scale = Vector2(sx, sy)
	elif is_sym:
		_boss_sprite.position = _recoil_offset + Vector2(sin(_attack_anim * PI) * _attack_side * 18.0, -10.0 + windup_comp * 18.0)
		_boss_sprite.scale = Vector2(sx, sy)
	else:
		var fx: float = _visual_flip_x if absf(_visual_flip_x) > 0.14 else (1.0 if _visual_flip_x >= 0.0 else -1.0)
		_boss_sprite.position = _recoil_offset + Vector2(-windup_comp * 28.0 * fx, 0.0)
		_boss_sprite.scale = Vector2(sx * fx, sy)
	if _boss_sprite_mat != null:
		var rage_pulse: float = (0.55 + 0.45 * sin(_time * 10.5)) if _enraged else 0.0
		_boss_sprite_mat.set_shader_parameter("swim_phase", _anim_phase)
		_boss_sprite_mat.set_shader_parameter("wave_amp", 0.036 if _enraged else 0.026)
		_boss_sprite_mat.set_shader_parameter("hit_flash", _hit_flash)
		_boss_sprite_mat.set_shader_parameter("enraged_glow", rage_pulse)


func _get_special_attack_name() -> String:
	match boss_style:
		"shark":
			return "Feeding Frenzy Chomp"
		"squid":
			return "Abyssal Ink Burst"
		"spearfish":
			return "Lightning Spear Charge"
		"kraken":
			return "Tidal Tentacle Crush"
		"moray":
			return "Ambush Snap"
		"hammerhead":
			return "Tidal Ram"
		"jellyfish":
			return "Voltaic Pulse"
		"magma_lobster":
			return "Magma Eruption"
		"orca":
			return "Abyssal Breach"
		"nautilus":
			return "Prism Shell Nova"
		"sawshark":
			return "Riptide Cleave"
		"sea_turtle":
			return "Tectonic Shell Slam"
		"phoenix_ray":
			return "Sunflare Tempest"
		"leviathan":
			return "Maelstrom Roar"
		"frost_narwhal":
			return "Glacial Aurora Lance"
		"celestial_whale":
			return "Supernova Tidal Rift"
		"abyssal_hydra":
			return "Tri-Headed Venom Deluge"
		"chronos_octopus":
			return "Chronos Rift Singularity"
		"primordial_sovereign":
			return "Primordial Cataclysm"
		_:
			return "Mega Pincer Slam"


func is_telegraphing() -> bool:
	return is_alive() and _telegraph_time_left > 0.0


func contains_parry_point(world_pos: Vector2) -> bool:
	if not is_telegraphing():
		return false
	return get_combat_center().distance_to(world_pos) <= PARRY_TAP_RADIUS


func try_parry(world_pos: Vector2) -> bool:
	if not contains_parry_point(world_pos):
		return false
	_telegraph_time_left = 0.0
	telegraph_ended.emit()
	_stun_timer = 1.6
	_stun_immunity = 3.2
	_attacks_until_special = 3
	_attack_timer = _get_effective_attack_interval()
	_hit_flash = 1.0
	_recoil_offset = Vector2(0.0, -18.0)
	_recoil_squash = 0.24
	_windup_timer = 0.0
	_crystal_shield_hp = 0 # Perfect Parry shatters Nautilus Crystal Shield immediately!

	var counter_pct: float = 0.10 if GameState.has_relic("golden_parry") else 0.06
	var counter_min: int = 24 if GameState.has_relic("golden_parry") else 18
	var counter_dmg: int = maxi(counter_min, int(round(float(max_hp) * counter_pct)))
	current_hp = maxi(0, current_hp - counter_dmg)
	hp_changed.emit(current_hp, max_hp)
	_check_enrage()
	parried.emit(counter_dmg, get_combat_center())
	if current_hp <= 0:
		_die()
	return true


func apply_rush_stagger(duration: float) -> void:
	## Called by the player's synchronized Reef Rush Ultimate (always interrupts & staggers).
	if not is_alive():
		return
	_stun_timer = maxf(_stun_timer, duration)
	_crystal_shield_hp = 0
	_hit_flash = 1.0
	if _telegraph_time_left > 0.0:
		_telegraph_time_left = 0.0
		telegraph_ended.emit()


func apply_stun(duration: float) -> bool:
	## Called by Royal Blue Tang's Tail Whip (respects stun immunity to avoid permastun).
	if not is_alive() or _stun_immunity > 0.0:
		return false
	var eff_dur: float = duration * (0.75 if _enraged else 1.0)
	_stun_timer = maxf(_stun_timer, eff_dur)
	_stun_immunity = eff_dur + 3.2
	if _telegraph_time_left > 0.0:
		_telegraph_time_left = 0.0
		telegraph_ended.emit()
	stunned.emit(get_combat_center() + Vector2(0.0, -56.0))
	return true


func apply_venom(tick_dmg: int) -> void:
	if not is_alive() or tick_dmg <= 0:
		return
	var max_cap: int = maxi(tick_dmg * 4, int(round(float(max_hp) * 0.035)))
	_venom_dps = mini(max_cap, _venom_dps + tick_dmg)
	_venom_duration = 4.5


func apply_armor_break(duration: float) -> void:
	if not is_alive():
		return
	var was_broken: bool = _armor_break_timer > 0.0
	_armor_break_timer = maxf(_armor_break_timer, duration)
	if not was_broken:
		armor_broken.emit(get_combat_center() + Vector2(0.0, -64.0))


func apply_shock_delay(extra_sec: float) -> void:
	if not is_alive() or _telegraph_time_left > 0.0:
		return
	_attack_timer = minf(attack_interval * 1.8, _attack_timer + extra_sec)
	_hit_flash = maxf(_hit_flash, 0.85)


func take_raw_damage(amount: int) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var dmg: int = maxi(1, amount)
	current_hp = maxi(0, current_hp - dmg)
	_hit_flash = maxf(_hit_flash, 0.65)
	_recoil_squash = maxf(_recoil_squash, 0.18)
	_recoil_offset += Vector2(randf_range(-10.0, 10.0), -14.0)
	if _recoil_offset.length() > 34.0:
		_recoil_offset = _recoil_offset.normalized() * 34.0
	hp_changed.emit(current_hp, max_hp)
	_check_enrage()
	if current_hp <= 0:
		_die()
	return dmg


func _get_effective_attack_interval() -> float:
	return maxf(0.38, attack_interval * (0.78 if _enraged else 1.0))


func _get_effective_atk() -> int:
	return int(round(float(atk) * (1.18 if _enraged else 1.0)))


func is_enraged() -> bool:
	return _enraged


func _check_enrage() -> void:
	if _enraged or not is_alive() or current_hp <= 0:
		return
	if float(current_hp) <= float(max_hp) * 0.5:
		_enraged = true
		_attack_timer = minf(_attack_timer, _get_effective_attack_interval() * 0.5)
		enraged.emit(get_combat_center())


func _compute_home_metrics() -> void:
	var span_y: float = maxf(260.0, _floor_y - _top_bound)
	match movement_mode:
		"swim":
			_home_y = _top_bound + span_y * 0.48
			_patrol_speed = 135.0
		"float":
			_home_y = _top_bound + span_y * 0.46
			_patrol_speed = 96.0
		"dart":
			_home_y = _top_bound + span_y * 0.42
			_patrol_speed = 178.0
		"loom":
			_home_y = _top_bound + span_y * 0.58
			_patrol_speed = 84.0
		"ambush":
			_home_y = _top_bound + span_y * 0.72
			_patrol_speed = 128.0
		"charge":
			_home_y = _top_bound + span_y * 0.46
			_patrol_speed = 162.0
		"pulse":
			_home_y = _top_bound + span_y * 0.40
			_patrol_speed = 88.0
		_:
			_home_y = _floor_y - 38.0
			_patrol_speed = 92.0


func update_bounds(floor_y: float, left_x: float, right_x: float, top_y: float = 340.0) -> void:
	_floor_y = floor_y
	_left_bound = left_x
	_right_bound = right_x
	_top_bound = top_y
	_compute_home_metrics()
	if _state == "fighting":
		global_position.x = clampf(global_position.x, _left_bound, _right_bound)
		if movement_mode == "floor":
			global_position.y = _home_y
		else:
			global_position.y = clampf(global_position.y, _top_bound + 90.0, _floor_y - 120.0)


func is_alive() -> bool:
	return _state != "dead" and _state != "retreating" and _state != "fled" and current_hp > 0


func flee_battle() -> void:
	## Immediately ends combat when the player taps Flee Fight and swims/fades the boss away safely.
	if _state == "dead" or _state == "fled":
		return
	if _telegraph_time_left > 0.0:
		_telegraph_time_left = 0.0
		telegraph_ended.emit()
	_state = "fled"
	remove_from_group("boss_enemies")
	_facing_x = 1.0
	_visual_flip_x = 1.0
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:x", position.x + 280.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	tween.chain().tween_callback(queue_free)


func is_floor_boss() -> bool:
	return movement_mode == "floor"


func get_combat_center() -> Vector2:
	match boss_style:
		"crab", "magma_lobster":
			return global_position + Vector2(0.0, -24.0)
		"kraken", "leviathan", "jellyfish", "celestial_whale", "abyssal_hydra", "chronos_octopus", "primordial_sovereign":
			return global_position + Vector2(0.0, -10.0)
		_:
			return global_position


func _process(delta: float) -> void:
	_time += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	if _recoil_squash > 0.0:
		_recoil_squash = maxf(0.0, _recoil_squash - delta * 2.2)
	if _recoil_offset.length_squared() > 0.25:
		_recoil_offset = _recoil_offset.lerp(Vector2.ZERO, clampf(delta * 14.0, 0.0, 1.0))
	else:
		_recoil_offset = Vector2.ZERO
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta * 3.8)
	if _aoe_wave_progress > 0.0:
		_aoe_wave_progress = maxf(0.0, _aoe_wave_progress - delta * (2.2 if _aoe_wave_is_special else 3.2))

	# Tick custom animated attack VFX queue (capped cleanly for 60fps mobile stability)
	while _attack_vfx.size() > 18:
		_attack_vfx.pop_front()
	for i: int in range(_attack_vfx.size() - 1, -1, -1):
		var fx: Dictionary = _attack_vfx[i]
		var rem: float = float(fx.get("time", 0.0)) - delta
		if rem <= 0.0:
			_attack_vfx.remove_at(i)
		else:
			fx["time"] = rem

	# High-speed dash-charge animation for Shark, Spearfish, Hammerhead & Orca specials
	if _dash_timer > 0.0 and is_alive():
		_dash_timer = maxf(0.0, _dash_timer - delta)
		global_position += _dash_vel * delta
		global_position.x = clampf(global_position.x, _left_bound + 10.0, _right_bound - 10.0)
		global_position.y = clampf(global_position.y, _top_bound + 90.0, _floor_y - 120.0)
		_dash_vel = _dash_vel.lerp(Vector2.ZERO, clampf(delta * 4.5, 0.0, 1.0))

	match _state:
		"entering":
			var target_x: float = (_left_bound + _right_bound) * 0.5
			global_position.x = move_toward(global_position.x, target_x, 240.0 * delta)
			global_position.y = _home_y + sin(_anim_phase) * (-6.0 if movement_mode == "floor" else 10.0)
			_anim_phase += delta * 10.0
			if absf(global_position.x - target_x) <= 5.0:
				_state = "fighting"
				_attack_anim = 1.0
		"fighting":
			_process_fighting(delta)
		"retreating":
			_facing_x = 1.0
			_visual_flip_x = lerpf(_visual_flip_x, 1.0, clampf(delta * 8.0, 0.0, 1.0))
			global_position.x += 270.0 * delta
			global_position.y += sin(_anim_phase) * 20.0 * delta
			_anim_phase += delta * 11.0
			if global_position.x > _right_bound + 260.0:
				retreated.emit()
				queue_free()
				return
		"dead", "fled":
			pass

	if _boss_sprite != null:
		_sync_boss_sprite()
	queue_redraw()


func _process_fighting(delta: float) -> void:
	var living_fish: Array[Node2D] = _get_living_fish()
	if living_fish.is_empty():
		if _telegraph_time_left > 0.0:
			_telegraph_time_left = 0.0
			telegraph_ended.emit()
		_retreat_delay += delta
		if _retreat_delay >= 0.9:
			_state = "retreating"
			remove_from_group("boss_enemies")
		return

	_retreat_delay = 0.0
	if _stun_immunity > 0.0:
		_stun_immunity = maxf(0.0, _stun_immunity - delta)
	if _armor_break_timer > 0.0:
		_armor_break_timer = maxf(0.0, _armor_break_timer - delta)

	# Process Lionfish Venom DoT (ignores boss DEF!)
	if _venom_duration > 0.0 and _venom_dps > 0:
		_venom_duration = maxf(0.0, _venom_duration - delta)
		_venom_tick_accum += delta
		if _venom_tick_accum >= 1.0:
			_venom_tick_accum -= 1.0
			var v_dmg: int = take_raw_damage(_venom_dps)
			if v_dmg > 0:
				venom_ticked.emit(v_dmg, get_combat_center() + Vector2(randf_range(-34.0, 34.0), -34.0))
			if not is_alive():
				return
		if _venom_duration <= 0.0:
			_venom_dps = 0

	# Stunned bosses pause movement & attacks with swirling stun stars
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_windup_timer = 0.0
		_anim_phase += delta * 2.0
		return

	# Crisp 0.24s attack wind-up anticipation before snapping forward into AoE cleave!
	if _windup_timer > 0.0:
		_windup_timer -= delta
		_anim_phase += delta * 12.0
		if _windup_timer <= 0.0:
			var tgt: Node2D = _windup_target if (is_instance_valid(_windup_target) and _windup_target.has_method("is_alive") and bool(_windup_target.call("is_alive"))) else _find_priority_target_fish(living_fish)
			_windup_target = null
			if tgt != null:
				_perform_attack(tgt, living_fish)
			_attack_timer = _get_effective_attack_interval()
		return

	# Telegraphing special attack: hold steady & charge up while player can tap to Parry!
	if _telegraph_time_left > 0.0:
		_telegraph_time_left -= delta
		_anim_phase += delta * 16.0
		if _telegraph_time_left <= 0.0:
			_telegraph_time_left = 0.0
			telegraph_ended.emit()
			_unleash_special_attack(living_fish)
			_attacks_until_special = 2
			_attack_timer = _get_effective_attack_interval()
		return

	var target_fish: Node2D = _find_priority_target_fish(living_fish)

	if movement_mode == "floor":
		if target_fish != null:
			var dx: float = target_fish.global_position.x - global_position.x
			if absf(dx) > 48.0:
				_patrol_dir = signf(dx)
				global_position.x += _patrol_dir * _patrol_speed * delta
				_anim_phase += delta * 8.5
			else:
				_anim_phase += delta * 3.0
		global_position.x = clampf(global_position.x, _left_bound, _right_bound)
		global_position.y = _home_y + absf(sin(_anim_phase)) * -4.0
	else:
		# Swimming / floating / lunging / looming bosses move in 2D water space
		var desired := Vector2.ZERO
		if target_fish != null:
			var to_f: Vector2 = target_fish.global_position - global_position
			var dist_f: float = to_f.length()
			if dist_f > 110.0:
				desired = to_f.normalized() * _patrol_speed
			else:
				desired = Vector2(signf(to_f.x) * _patrol_speed * 0.25, sin(_time * 2.4) * 32.0)
			if absf(to_f.x) > 16.0:
				_facing_x = 1.0 if to_f.x >= 0.0 else -1.0
		else:
			desired = Vector2(_patrol_dir * _patrol_speed * 0.7, sin(_time * 2.0) * 28.0)
			_facing_x = _patrol_dir

		if movement_mode == "float" or movement_mode == "pulse":
			# Jet-propulsion / umbrella pulse bob
			desired.y += sin(_time * (3.6 if movement_mode == "pulse" else 3.2)) * 58.0
		elif movement_mode == "loom":
			desired.y += sin(_time * 1.9) * 30.0
		elif movement_mode == "ambush":
			desired.y += sin(_time * 2.6) * 26.0

		_velocity = _velocity.lerp(desired, clampf(delta * 3.4, 0.0, 1.0))
		global_position += _velocity * delta
		global_position.x = clampf(global_position.x, _left_bound + 20.0, _right_bound - 20.0)
		global_position.y = clampf(global_position.y, _top_bound + 95.0, _floor_y - 135.0)
		_visual_flip_x = lerpf(_visual_flip_x, _facing_x, clampf(delta * 7.5, 0.0, 1.0))
		_anim_phase += delta * (7.2 if (movement_mode == "dart" or movement_mode == "charge") else 5.8)

	# Periodic AoE cleave attack or telegraphed Full-Arena AoE Special Attack
	_attack_timer -= delta
	if _attack_timer <= 0.0 and target_fish != null:
		var dist: float = get_combat_center().distance_to(target_fish.global_position)
		if dist <= STRIKE_RANGE:
			if _attacks_until_special <= 0:
				var extra_parry: float = (0.35 if _squad_has_manta(living_fish) else 0.0) \
					+ (0.35 if GameState.has_relic("golden_parry") else 0.0) \
					+ (0.20 if GameState.has_lighthouse() else 0.0)
				_current_telegraph_duration = TELEGRAPH_DURATION + extra_parry
				_telegraph_time_left = _current_telegraph_duration
				telegraph_started.emit(_telegraph_special_name)
			else:
				_attacks_until_special -= 1
				_windup_target = target_fish
				_windup_timer = 0.24
				_attack_side = -1.0 if target_fish.global_position.x < global_position.x else 1.0
		else:
			_attack_timer = 0.16


func _squad_has_manta(living_fish: Array[Node2D]) -> bool:
	for f: Node2D in living_fish:
		if f.has_method("has_manta_tempo") and bool(f.call("has_manta_tempo")):
			return true
	return false


func _squad_has_fortress_ward(living_fish: Array[Node2D]) -> bool:
	for f: Node2D in living_fish:
		if f.has_method("has_fortress_ward") and bool(f.call("has_fortress_ward")):
			return true
	return false


func _unleash_special_attack(living_fish: Array[Node2D]) -> void:
	## Unique signature animated Special Ability per boss!
	_attack_anim = 1.0
	var center: Vector2 = get_combat_center()
	var ward_mult: float = 0.70 if _squad_has_fortress_ward(living_fish) else 1.0
	var base_special_atk: int = int(round(float(_get_effective_atk()) * 1.75 * ward_mult))
	var hazard_dmg: int = maxi(4, int(round(float(_get_effective_atk()) * 1.25 * ward_mult)))

	_aoe_wave_progress = 1.0
	_aoe_wave_radius = SPECIAL_AOE_RADIUS
	_aoe_wave_is_special = true

	var immediate_mult: float = 1.0
	var extra_count: int = 1 if _enraged else 0

	match boss_style:
		"crab":
			# Twin seafloor sand-shockwaves racing left & right
			_attack_vfx.append({"kind": "sand_wave", "time": 0.78, "dur": 0.78, "origin": global_position})
		"shark":
			# High-speed horizontal crimson chomp charge across the tank!
			var d_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
			_facing_x = d_dir
			_dash_timer = 0.48
			_dash_vel = Vector2(d_dir * 980.0, 0.0)
			_attack_vfx.append({"kind": "dash_streak", "time": 0.65, "dur": 0.65, "dir": d_dir, "color": Color(1.0, 0.28, 0.24, 1.0)})
		"squid":
			# Launches 3-4 tappable glowing Abyssal Ink Orbs!
			immediate_mult = 0.62
			_spawn_hazard_volley("ink_orb", 3 + extra_count, hazard_dmg, living_fish, 0)
			_attack_vfx.append({"kind": "toxic_cloud", "time": 0.72, "dur": 0.72, "color": Color(0.46, 0.14, 0.74, 1.0)})
		"spearfish":
			# Blazing lightning spear laser + high-speed piercing dash!
			var s_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
			_facing_x = s_dir
			_dash_timer = 0.42
			_dash_vel = Vector2(s_dir * 1150.0, 0.0)
			_attack_vfx.append({"kind": "spear_beam", "time": 0.65, "dur": 0.65, "dir": s_dir})
		"kraken":
			# 3 colossal tentacles erupting straight up from the seafloor!
			var cols: Array[float] = [lerpf(_left_bound, _right_bound, 0.22), lerpf(_left_bound, _right_bound, 0.50), lerpf(_left_bound, _right_bound, 0.78)]
			_attack_vfx.append({"kind": "kraken_pillars", "time": 0.92, "dur": 0.92, "xs": cols})
		"moray":
			# Toxic emerald venom burst + 2-3 tappable Acid Orbs
			immediate_mult = 0.68
			_attack_vfx.append({"kind": "toxic_cloud", "time": 0.85, "dur": 0.85, "color": Color(0.24, 0.92, 0.36, 1.0)})
			_spawn_hazard_volley("acid_orb", 2 + extra_count, hazard_dmg, living_fish, 0)
		"hammerhead":
			# Armored steel ram charge across the arena
			var h_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
			_facing_x = h_dir
			_dash_timer = 0.46
			_dash_vel = Vector2(h_dir * 920.0, 0.0)
			_attack_vfx.append({"kind": "dash_streak", "time": 0.68, "dur": 0.68, "dir": h_dir, "color": Color(0.46, 0.88, 1.0, 1.0)})
		"jellyfish":
			# Electric chain burst + 3-4 tappable Voltaic Orbs!
			immediate_mult = 0.62
			_spawn_hazard_volley("voltaic_orb", 3 + extra_count, hazard_dmg, living_fish, 0)
			_spawn_chain_lightning_vfx(center, living_fish)
		"magma_lobster":
			# Lobs 4-5 arcing molten Magma Meteors you can tap mid-air!
			immediate_mult = 0.58
			_spawn_arcing_meteors("magma_meteor", 4 + extra_count, hazard_dmg)
			_attack_vfx.append({"kind": "sand_wave", "time": 0.82, "dur": 0.82, "origin": global_position, "color": Color(1.0, 0.44, 0.12, 1.0)})
		"orca":
			# Massive sweeping white-foam Tidal Wave Breach!
			var o_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
			_facing_x = o_dir
			_dash_timer = 0.48
			_dash_vel = Vector2(o_dir * 860.0, -160.0)
			_attack_vfx.append({"kind": "tidal_wave", "time": 0.95, "dur": 0.95, "dir": o_dir})
		"nautilus":
			# 6 rotating prismatic crystal laser beams + shimmering Crystal Barrier!
			_crystal_shield_max = maxi(40, int(round(float(max_hp) * 0.14)))
			_crystal_shield_hp = _crystal_shield_max
			_attack_vfx.append({"kind": "prism_nova", "time": 0.92, "dur": 0.92})
		"sawshark":
			# Launches 3 spinning ghostly Saw-Discs — TAP to DEFLECT them back at the boss!
			immediate_mult = 0.56
			var deflect_val: int = maxi(20, int(round(float(max_hp) * 0.045)))
			_spawn_hazard_volley("saw_disc", 3 + extra_count, hazard_dmg, living_fish, deflect_val)
		"sea_turtle":
			# Tectonic quake + 4 falling Reef Boulders from the surface!
			immediate_mult = 0.60
			_spawn_falling_boulders(4 + extra_count, hazard_dmg)
			_attack_vfx.append({"kind": "sand_wave", "time": 0.88, "dur": 0.88, "origin": Vector2((_left_bound + _right_bound) * 0.5, _floor_y), "color": Color(0.86, 0.72, 0.34, 1.0)})
		"phoenix_ray":
			# Blazing Sunflare Ray Nova + 3-4 homing Solar Fire Orbs!
			immediate_mult = 0.64
			_attack_vfx.append({"kind": "prism_nova", "time": 0.88, "dur": 0.88, "color": Color(1.0, 0.62, 0.16, 1.0)})
			_spawn_hazard_volley("solar_orb", 3 + extra_count, hazard_dmg, living_fish, 0)
		"leviathan":
			# Swirling Cosmic Maelstrom Vortex + Chain Lightning + 4-5 Cosmic Storm Orbs!
			immediate_mult = 0.65
			_attack_vfx.append({"kind": "vortex", "time": 1.15, "dur": 1.15})
			_spawn_chain_lightning_vfx(center, living_fish)
			_spawn_hazard_volley("storm_orb", 4 + extra_count, hazard_dmg, living_fish, 0)
		"frost_narwhal":
			# Arctic Aurora Lance Charge + Glacial Crystal Shield + 3-4 Deflectable Frost Discs!
			immediate_mult = 0.62
			var f_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
			_facing_x = f_dir
			_dash_timer = 0.44
			_dash_vel = Vector2(f_dir * 1080.0, 0.0)
			_crystal_shield_max = maxi(50, int(round(float(max_hp) * 0.12)))
			_crystal_shield_hp = _crystal_shield_max
			_attack_vfx.append({"kind": "spear_beam", "time": 0.72, "dur": 0.72, "dir": f_dir})
			var f_deflect: int = maxi(28, int(round(float(max_hp) * 0.045)))
			_spawn_hazard_volley("saw_disc", 3 + extra_count, hazard_dmg, living_fish, f_deflect)
		"celestial_whale":
			# Supernova Cosmic Vortex + Prism Nova + Homing Storm Orbs + Arcing Starfall Meteors!
			immediate_mult = 0.64
			_attack_vfx.append({"kind": "vortex", "time": 1.20, "dur": 1.20})
			_attack_vfx.append({"kind": "prism_nova", "time": 0.96, "dur": 0.96, "color": Color(0.56, 0.88, 1.0, 1.0)})
			_spawn_chain_lightning_vfx(center, living_fish)
			_spawn_hazard_volley("storm_orb", 3 + extra_count, hazard_dmg, living_fish, 0)
			_spawn_arcing_meteors("magma_meteor", 2 + extra_count, hazard_dmg)
		"abyssal_hydra":
			# Tri-Headed Venom Cloud + 3 Seafloor Abyssal Pillars + Homing Acid & Ink Volley!
			immediate_mult = 0.62
			var h_cols: Array[float] = [lerpf(_left_bound, _right_bound, 0.22), lerpf(_left_bound, _right_bound, 0.50), lerpf(_left_bound, _right_bound, 0.78)]
			_attack_vfx.append({"kind": "kraken_pillars", "time": 0.92, "dur": 0.92, "xs": h_cols})
			_attack_vfx.append({"kind": "toxic_cloud", "time": 0.88, "dur": 0.88, "color": Color(0.20, 0.96, 0.48, 1.0)})
			_spawn_hazard_volley("acid_orb", 3 + extra_count, hazard_dmg, living_fish, 0)
			_spawn_hazard_volley("ink_orb", 2, hazard_dmg, living_fish, 0)
		"chronos_octopus":
			# Chronos Astrolabe Barrier + Time Vortex + Deflectable Clockwork Saw-Discs & Voltaic Orbs!
			immediate_mult = 0.60
			_crystal_shield_max = maxi(60, int(round(float(max_hp) * 0.14)))
			_crystal_shield_hp = _crystal_shield_max
			_attack_vfx.append({"kind": "vortex", "time": 1.12, "dur": 1.12})
			_attack_vfx.append({"kind": "prism_nova", "time": 0.92, "dur": 0.92, "color": Color(0.84, 0.62, 1.0, 1.0)})
			var c_deflect: int = maxi(35, int(round(float(max_hp) * 0.045)))
			_spawn_hazard_volley("saw_disc", 3 + extra_count, hazard_dmg, living_fish, c_deflect)
			_spawn_hazard_volley("voltaic_orb", 2, hazard_dmg, living_fish, 0)
		"primordial_sovereign":
			# Supreme Cataclysm: Golden Vortex + Sunburst Prism Nova + Chain Lightning + Deflectable Discs + Solar & Meteor Rain!
			immediate_mult = 0.62
			_attack_vfx.append({"kind": "vortex", "time": 1.25, "dur": 1.25})
			_attack_vfx.append({"kind": "prism_nova", "time": 1.02, "dur": 1.02, "color": Color(1.0, 0.84, 0.30, 1.0)})
			_spawn_chain_lightning_vfx(center, living_fish)
			var p_deflect: int = maxi(45, int(round(float(max_hp) * 0.045)))
			_spawn_hazard_volley("saw_disc", 2 + extra_count, hazard_dmg, living_fish, p_deflect)
			_spawn_hazard_volley("solar_orb", 3, hazard_dmg, living_fish, 0)
			_spawn_arcing_meteors("magma_meteor", 2 + extra_count, hazard_dmg)

	var special_atk: int = maxi(3, int(round(float(base_special_atk) * immediate_mult)))
	for fish: Node2D in living_fish:
		if not is_instance_valid(fish):
			continue
		if center.distance_to(fish.global_position) <= SPECIAL_AOE_RADIUS:
			if fish.has_method("take_boss_damage"):
				fish.call("take_boss_damage", special_atk, center)

	special_unleashed.emit(_telegraph_special_name, center)


func _spawn_hazard_volley(kind: String, count: int, dmg: int, living_fish: Array[Node2D], deflect_dmg: int) -> void:
	var origin: Vector2 = get_combat_center()
	for i: int in range(count):
		var target: Node2D = living_fish[i % living_fish.size()] if not living_fish.is_empty() else null
		var spread_a: float = -PI * 0.85 + (PI * 0.70) * (float(i) / maxf(1.0, float(count - 1))) if count > 1 else -PI * 0.5
		if movement_mode != "floor":
			spread_a = (TAU / float(maxi(1, count))) * float(i) + randf_range(-0.25, 0.25)
		var init_vel := Vector2(cos(spread_a), sin(spread_a)) * randf_range(165.0, 225.0)
		hazard_spawn_requested.emit(kind, origin, init_vel, dmg, target, deflect_dmg)


func _spawn_arcing_meteors(kind: String, count: int, dmg: int) -> void:
	var origin: Vector2 = get_combat_center() + Vector2(0.0, -34.0)
	for i: int in range(count):
		var frac: float = (float(i) / maxf(1.0, float(count - 1))) - 0.5 if count > 1 else 0.0
		var vx: float = frac * 520.0 + randf_range(-65.0, 65.0)
		var vy: float = randf_range(-640.0, -500.0)
		hazard_spawn_requested.emit(kind, origin, Vector2(vx, vy), dmg, null, 0)


func _spawn_falling_boulders(count: int, dmg: int) -> void:
	for i: int in range(count):
		var frac: float = (float(i) + 0.5) / float(maxi(1, count))
		var bx: float = lerpf(_left_bound + 30.0, _right_bound - 30.0, frac) + randf_range(-42.0, 42.0)
		var start_p := Vector2(bx, _top_bound - 20.0 - float(i % 2) * 70.0)
		hazard_spawn_requested.emit("boulder", start_p, Vector2(randf_range(-28.0, 28.0), randf_range(95.0, 155.0)), dmg, null, 0)


func _spawn_chain_lightning_vfx(center: Vector2, targets: Array[Node2D]) -> void:
	var pts_world: Array[Vector2] = []
	for f: Node2D in targets:
		if is_instance_valid(f) and pts_world.size() < 4:
			pts_world.append(f.global_position)
	if not pts_world.is_empty():
		_attack_vfx.append({"kind": "lightning_chain", "time": 0.48, "dur": 0.48, "from": center, "targets": pts_world})


func _spawn_normal_attack_vfx(center: Vector2, impact_pos: Vector2, hit_positions: Array[Vector2]) -> void:
	match boss_style:
		"crab", "magma_lobster":
			var col: Color = Color(1.0, 0.48, 0.14, 1.0) if boss_style == "magma_lobster" else Color(1.0, 0.34, 0.24, 1.0)
			_attack_vfx.append({"kind": "claw_snap", "time": 0.42, "dur": 0.42, "target": impact_pos, "color": col})
		"shark", "moray", "orca":
			var col: Color = Color(0.32, 0.96, 0.42, 1.0) if boss_style == "moray" else (Color(0.54, 0.92, 1.0, 1.0) if boss_style == "orca" else Color(1.0, 0.96, 0.92, 1.0))
			_attack_vfx.append({"kind": "jaw_bite", "time": 0.44, "dur": 0.44, "target": impact_pos, "color": col})
		"squid", "kraken", "abyssal_hydra":
			var col: Color = Color(0.24, 0.96, 0.56, 1.0) if boss_style == "abyssal_hydra" else (Color(0.78, 0.34, 0.96, 1.0) if boss_style == "squid" else Color(0.92, 0.24, 0.56, 1.0))
			_attack_vfx.append({"kind": "tentacle_whip", "time": 0.48, "dur": 0.48, "from": center, "target": impact_pos, "color": col})
		"spearfish", "sawshark", "frost_narwhal":
			var col: Color = Color(0.56, 0.94, 1.0, 1.0) if boss_style == "frost_narwhal" else (Color(0.30, 0.96, 0.92, 1.0) if boss_style == "sawshark" else Color(1.0, 0.92, 0.34, 1.0))
			_attack_vfx.append({"kind": "spear_slash", "time": 0.40, "dur": 0.40, "from": center, "target": impact_pos, "color": col, "is_saw": boss_style == "sawshark"})
		"jellyfish", "leviathan", "celestial_whale", "primordial_sovereign":
			_attack_vfx.append({"kind": "lightning_chain", "time": 0.44, "dur": 0.44, "from": center, "targets": hit_positions})
		"nautilus", "chronos_octopus":
			_attack_vfx.append({"kind": "crystal_shards", "time": 0.46, "dur": 0.46, "from": center, "target": impact_pos})
		"phoenix_ray":
			_attack_vfx.append({"kind": "flame_sweep", "time": 0.48, "dur": 0.48, "target": impact_pos})
		_:
			# hammerhead, sea_turtle
			_attack_vfx.append({"kind": "seismic_ring", "time": 0.46, "dur": 0.46, "target": impact_pos})


func _perform_attack(primary_fish: Node2D, living_fish: Array[Node2D]) -> void:
	## Fast AoE Cleave strike with signature animated VFX per boss!
	_attack_anim = 1.0
	_attack_side = -1.0 if primary_fish.global_position.x < global_position.x else 1.0
	if movement_mode == "dart" or movement_mode == "swim" or movement_mode == "charge":
		var lunge_dir: Vector2 = (primary_fish.global_position - global_position).normalized()
		_velocity += lunge_dir * (210.0 if movement_mode == "dart" else 135.0)

	var center: Vector2 = get_combat_center()
	var impact_pos: Vector2 = primary_fish.global_position
	var eff_atk: int = _get_effective_atk()
	var splash_atk: int = maxi(2, int(round(float(eff_atk) * 0.60)))
	var cleave_r: float = ENRAGED_AOE_CLEAVE_RADIUS if _enraged else AOE_CLEAVE_RADIUS

	var hit_positions: Array[Vector2] = []
	var hit_count: int = 0
	if is_instance_valid(primary_fish) and primary_fish.has_method("take_boss_damage"):
		hit_positions.append(primary_fish.global_position)
		primary_fish.call("take_boss_damage", eff_atk, center)
		hit_count += 1

	for fish: Node2D in living_fish:
		if fish == primary_fish or not is_instance_valid(fish):
			continue
		if fish.has_method("is_alive") and not bool(fish.call("is_alive")):
			continue
		var d_impact: float = fish.global_position.distance_to(impact_pos)
		var d_center: float = fish.global_position.distance_to(center)
		if d_impact <= cleave_r or d_center <= cleave_r:
			hit_positions.append(fish.global_position)
			if fish.has_method("take_boss_damage"):
				fish.call("take_boss_damage", splash_atk, center)
			hit_count += 1

	_spawn_normal_attack_vfx(center, impact_pos, hit_positions)
	_aoe_wave_progress = 1.0
	_aoe_wave_radius = cleave_r
	_aoe_wave_is_special = false
	aoe_cleave_hit.emit(center.lerp(impact_pos, 0.35), cleave_r, hit_count)


func take_damage(raw_atk: int, _hit_from: Vector2) -> int:
	if not is_alive():
		return 0
	var eff_def: int = int(floor(float(def) * 0.75)) if _armor_break_timer > 0.0 else def
	var dmg: int = maxi(1, raw_atk - eff_def)
	if _crystal_shield_hp > 0:
		var absorbed: int = mini(_crystal_shield_hp, maxi(1, int(round(float(dmg) * 0.55))))
		_crystal_shield_hp -= absorbed
		dmg = maxi(1, dmg - absorbed)
	current_hp = maxi(0, current_hp - dmg)
	_hit_flash = 1.0
	var away_hit: Vector2 = (get_combat_center() - _hit_from).normalized()
	if away_hit.length_squared() < 0.01:
		away_hit = Vector2(0.0, -1.0)
	_recoil_offset = (_recoil_offset + away_hit * 14.0).limit_length(28.0)
	_recoil_squash = maxf(_recoil_squash, 0.14)

	var hit_pos: Vector2 = get_combat_center() + Vector2(randf_range(-46.0, 46.0), randf_range(-36.0, 16.0))
	damage_taken.emit(dmg, hit_pos)
	hp_changed.emit(current_hp, max_hp)
	_check_enrage()

	if current_hp <= 0:
		_die()
	return dmg


func _die() -> void:
	if _state == "dead":
		return
	if _telegraph_time_left > 0.0:
		_telegraph_time_left = 0.0
		telegraph_ended.emit()
	_state = "dead"
	remove_from_group("boss_enemies")
	defeated.emit(get_combat_center(), reward_coins, reward_pearls, boss_name, boss_id)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 65.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation", 0.35, 0.45)
	tween.tween_property(self, "modulate:a", 0.0, 0.52)
	tween.chain().tween_callback(queue_free)


func _get_living_fish() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for node: Node in get_tree().get_nodes_in_group("reef_fish"):
		if node is Node2D and node.has_method("is_alive") and bool(node.call("is_alive")):
			result.append(node as Node2D)
	return result


func _find_priority_target_fish(candidates: Array[Node2D]) -> Node2D:
	## Prioritizes Calico Koi with Guardian Taunt if any are within reach, otherwise nearest fish.
	var best_taunt: Node2D = null
	var best_taunt_dist: float = STRIKE_RANGE * 1.25
	var best_any: Node2D = null
	var best_any_dist: float = 99999.0
	var center: Vector2 = get_combat_center()
	for f: Node2D in candidates:
		var d: float = center.distance_to(f.global_position)
		if d < best_any_dist:
			best_any_dist = d
			best_any = f
		if f.has_method("has_guardian_taunt") and bool(f.call("has_guardian_taunt")) and d < best_taunt_dist:
			best_taunt_dist = d
			best_taunt = f
	return best_taunt if best_taunt != null else best_any


func _draw() -> void:
	var flash_t: float = _hit_flash * 0.65
	var bar_y: float = -138.0
	var center_local: Vector2 = get_combat_center() - global_position

	# Enraged crimson pulsing aura behind the boss below 50% HP
	if is_alive() and _enraged:
		var rage_pulse: float = 0.65 + 0.35 * sin(_time * 10.5)
		draw_circle(center_local, 108.0 + rage_pulse * 16.0, Color(1.0, 0.16, 0.12, 0.12 * rage_pulse))
		draw_arc(center_local, 98.0 + rage_pulse * 12.0, 0.0, TAU, 36, Color(1.0, 0.30, 0.18, 0.55 * rage_pulse), 4.0, true)

	# Expanding AoE Cleave / Special Shockwave ring drawn around boss (painted VFX!)
	if _aoe_wave_progress > 0.0:
		var t_wave: float = 1.0 - _aoe_wave_progress
		var wave_r: float = lerpf(64.0, _aoe_wave_radius, t_wave)
		var wave_a: float = clampf(_aoe_wave_progress * (0.95 if _aoe_wave_is_special else 0.78), 0.0, 1.0)
		var wave_col: Color = Color(1.0, 0.34, 0.22, wave_a) if _aoe_wave_is_special else Color(1.0, 0.72, 0.34, wave_a)
		_draw_vfx_tex(VFX_SHOCKWAVE, center_local, Vector2(wave_r * 2.15, wave_r * 2.15), t_wave * 1.4, wave_col, true)

	if _boss_sprite != null:
		var spr_h: float = float(_boss_sprite.texture.get_height()) * _boss_sprite_base_scale if _boss_sprite.texture != null else 180.0
		if movement_mode == "floor":
			draw_colored_polygon(_floor_shadow_poly, Color(0.06, 0.14, 0.2, 0.34))
			bar_y = -48.0 - spr_h * 0.5 - 22.0
		else:
			bar_y = _boss_sprite.position.y - spr_h * 0.5 - 24.0
	else:
		_draw_fallback_boss(flash_t)
		bar_y = -124.0

	# Overhead Boss HP Bar
	if is_alive():
		var bar_w: float = 166.0
		var bar_h: float = 14.0
		var bar_pos := Vector2(-bar_w * 0.5, bar_y)
		var hp_ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var border_col: Color = Color(1.0, 0.32, 0.18, 0.96) if _enraged else Color(0.06, 0.14, 0.22, 0.88)
		draw_rect(Rect2(bar_pos - Vector2(3, 3), Vector2(bar_w + 6, bar_h + 6)), border_col, true)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.24, 0.1, 0.12, 0.95), true)
		var fill_col: Color = Color(1.0, 0.18, 0.12, 1.0) if _enraged else Color(0.96, 0.28, 0.24, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), fill_col, true)

		# Subtle status dots beside HP bar (Venom purple & Armor Break gold)
		if _venom_duration > 0.0:
			draw_circle(bar_pos + Vector2(-14.0, bar_h * 0.5), 6.5, Color(0.76, 0.26, 0.96, 0.95))
			draw_arc(bar_pos + Vector2(-14.0, bar_h * 0.5), 6.5, 0.0, TAU, 12, Color(0.42, 0.98, 0.52, 0.95), 2.0, true)
		if _armor_break_timer > 0.0:
			draw_circle(bar_pos + Vector2(bar_w + 14.0, bar_h * 0.5), 6.5, Color(1.0, 0.82, 0.26, 0.95))

		# Orbiting stun stars when stunned by Royal Blue Tang or a Parry
		if _stun_timer > 0.0:
			for i: int in range(3):
				var a: float = _time * 4.8 + float(i) * (TAU / 3.0)
				var sp := Vector2(cos(a) * 44.0, bar_y - 24.0 + sin(a) * 11.0)
				var r: float = 8.0
				draw_colored_polygon(PackedVector2Array([
					sp + Vector2(0, -r), sp + Vector2(r * 0.4, 0), sp + Vector2(0, r), sp + Vector2(-r * 0.4, 0)
				]), Color(0.54, 0.96, 1.0, 0.96))

		# Interactive Telegraphed Special Attack Danger Zone & Clear "TAP NOW!" Parry Reticle
		if _telegraph_time_left > 0.0:
			var t_rem: float = clampf(_telegraph_time_left / maxf(0.1, _current_telegraph_duration), 0.0, 1.0)
			var center_off: Vector2 = get_combat_center() - global_position
			var parry_r: float = 96.0
			var pulse: float = 0.86 + 0.14 * sin(_time * 16.0)
			var urgent: bool = t_rem < 0.35

			# 1. Compact Crimson AoE Danger Zone Ring (275px radius — clean melee footprint, leaves plenty of open water)
			var danger_r: float = SPECIAL_AOE_RADIUS
			draw_circle(center_off, danger_r * 0.96, Color(0.92, 0.12, 0.10, 0.055 + 0.045 * (1.0 - t_rem)))
			var danger_sz: float = danger_r * 2.04
			_draw_vfx_tex(VFX_DANGER_RING, center_off, Vector2(danger_sz, danger_sz), _time * 0.28, Color(1.0, 0.90, 0.86, (0.64 + 0.24 * (1.0 - t_rem)) * pulse), false)

			# 2. Bright Pulsing Golden Parry Target Reticle + Draining Countdown Arc (Tap ANYTIME before arc runs out!)
			var glow_col: Color = Color(1.0, 0.78, 0.18, 0.22 * pulse) if not urgent else Color(1.0, 0.42, 0.14, 0.28 * pulse)
			draw_circle(center_off, parry_r * 0.92, glow_col)
			var parry_sz: float = parry_r * (2.12 + 0.10 * sin(_time * 16.0))
			_draw_vfx_tex(VFX_PARRY_RETICLE, center_off, Vector2(parry_sz, parry_sz), _time * 0.75, Color(1.0, 0.98, 0.72, 0.98), false)

			# Crisp radial countdown gauge around the reticle showing exact remaining tap window
			var arc_r: float = parry_r * 0.78
			draw_arc(center_off, arc_r, 0.0, TAU, 36, Color(0.12, 0.06, 0.02, 0.45), 9.0, true)
			var arc_col: Color = Color(1.0, 0.94, 0.36, 0.98) if not urgent else Color(1.0, 0.48, 0.16, 1.0)
			draw_arc(center_off, arc_r, -PI * 0.5, -PI * 0.5 + TAU * t_rem, 36, arc_col, 7.0, true)

			# Unmistakable high-contrast "TAP NOW!" callout pill right on the boss
			var pill_w: float = 152.0
			var pill_h: float = 42.0
			var pill_pos := center_off + Vector2(-pill_w * 0.5, -pill_h * 0.5)
			var pill_bg: Color = Color(0.18, 0.07, 0.02, 0.88)
			var pill_border: Color = Color(1.0, 0.90, 0.34, 0.98) if not urgent else Color(1.0, 0.48, 0.22, 1.0)
			draw_rect(Rect2(pill_pos - Vector2(3.0, 3.0), Vector2(pill_w + 6.0, pill_h + 6.0)), pill_border, true)
			draw_rect(Rect2(pill_pos, Vector2(pill_w, pill_h)), pill_bg, true)
			var font: Font = _default_font if _default_font != null else ThemeDB.fallback_font
			if font != null:
				var label_txt: String = "TAP NOW!"
				draw_string(font, center_off + Vector2(-pill_w * 0.5 + 2.0, 11.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 26, Color(0.0, 0.0, 0.0, 0.75))
				draw_string(font, center_off + Vector2(-pill_w * 0.5, 9.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 26, Color(1.0, 0.96, 0.52, 1.0))

			# Boss-specific telegraph cue (charge lane for chargers, sleek danger rings on seafloor for Kraken)
			if boss_style in ["shark", "spearfish", "hammerhead", "orca", "frost_narwhal"]:
				var aim_dir: float = 1.0 if global_position.x < (_left_bound + _right_bound) * 0.5 else -1.0
				draw_line(center_off, center_off + Vector2(aim_dir * 520.0, 0.0), Color(1.0, 0.38, 0.24, 0.36 * pulse), 8.0, true)
			elif boss_style in ["kraken", "abyssal_hydra"]:
				for k_f: float in [0.22, 0.50, 0.78]:
					var kx: float = lerpf(_left_bound, _right_bound, k_f) - global_position.x
					var ky: float = _floor_y - global_position.y
					var ksz: float = 88.0 * pulse
					_draw_vfx_tex(VFX_DANGER_RING, Vector2(kx, ky), Vector2(ksz, ksz), _time * 1.0, Color(1.0, 0.42, 0.74, 0.82), false)

		# Subtle compact golden glint cue during 0.24s attack wind-up anticipation!
		if _windup_timer > 0.0 and _telegraph_time_left <= 0.0:
			var w_t: float = 1.0 - clampf(_windup_timer / 0.24, 0.0, 1.0)
			var glint_sz: float = lerpf(130.0, 52.0, w_t)
			_draw_vfx_tex(VFX_PARRY_RETICLE, center_local, Vector2(glint_sz, glint_sz), w_t * 1.4, Color(1.0, 0.86, 0.42, 0.74 * (1.0 - w_t * 0.3)), false)

		# Shimmering Prismatic Crystal Shield on Crystalline Nautilus
		if _crystal_shield_hp > 0:
			var sh_r: float = 132.0 + sin(_time * 6.0) * 4.0
			var hex := _ellipse_points(center_local, sh_r, sh_r * 0.92, 6)
			draw_colored_polygon(hex, Color(0.36, 0.94, 1.0, 0.16))
			_draw_loop(hex, Color(0.76, 0.98, 1.0, 0.92), 4.5)

	# Draw active boss signature animated attack VFX!
	_draw_attack_vfx()


func _draw_vfx_tex(tex: Texture2D, center: Vector2, sz: Vector2, rot: float, tint: Color, double_glow: bool = false) -> void:
	if tex == null or tint.a <= 0.01:
		return
	draw_set_transform(center, rot, Vector2.ONE)
	if double_glow:
		var glow_sz: Vector2 = sz * 1.18
		draw_texture_rect(tex, Rect2(-glow_sz * 0.5, glow_sz), false, Color(tint.r, tint.g, tint.b, tint.a * 0.38))
	draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_vfx_beam(tex: Texture2D, p0: Vector2, p1: Vector2, thickness: float, tint: Color, double_glow: bool = true) -> void:
	if tex == null or tint.a <= 0.01:
		return
	var diff: Vector2 = p1 - p0
	var length: float = maxf(24.0, diff.length())
	var mid: Vector2 = (p0 + p1) * 0.5
	_draw_vfx_tex(tex, mid, Vector2(length, thickness), diff.angle(), tint, double_glow)


func _draw_attack_vfx() -> void:
	for fx: Dictionary in _attack_vfx:
		var kind: String = str(fx.get("kind", ""))
		var dur: float = maxf(0.1, float(fx.get("dur", 0.5)))
		var rem: float = clampf(float(fx.get("time", 0.0)), 0.0, dur)
		var prog: float = 1.0 - (rem / dur) # 0 -> 1
		var punch: float = lerpf(0.55, 1.15, clampf(prog * 2.4, 0.0, 1.0)) if prog < 0.42 else lerpf(1.15, 0.96, (prog - 0.42) / 0.58)
		var alpha: float = clampf(sin(clampf(rem / dur, 0.0, 1.0) * PI * 0.92) * 1.25, 0.0, 1.0)
		match kind:
			"claw_snap":
				var tgt: Vector2 = (fx["target"] as Vector2) - global_position
				var col: Color = fx.get("color", Color(1.0, 0.44, 0.24, 1.0)) as Color
				var spread: float = lerpf(44.0, 4.0, clampf(prog * 1.8, 0.0, 1.0))
				var c_tint := Color(col.r, col.g, col.b, alpha)
				_draw_vfx_tex(VFX_CLAW_SLASH, tgt + Vector2(0.0, -spread), Vector2(185.0, 102.0) * punch, 0.22 + prog * 0.28, c_tint, true)
				_draw_vfx_tex(VFX_CLAW_SLASH, tgt + Vector2(0.0, spread), Vector2(185.0, -102.0) * punch, -0.22 - prog * 0.28, c_tint, true)
				if prog > 0.22:
					var bp: float = (prog - 0.22) / 0.78
					_draw_vfx_tex(VFX_SHOCKWAVE, tgt, Vector2.ONE * lerpf(60.0, 175.0, bp), bp * 1.8, Color(1.0, 0.88, 0.46, alpha * (1.0 - bp * 0.5)), false)
			"jaw_bite":
				var tgt: Vector2 = (fx["target"] as Vector2) - global_position
				var col: Color = fx.get("color", Color(1.0, 0.92, 0.84, 1.0)) as Color
				var gap: float = lerpf(54.0, 2.0, clampf(prog * 2.0, 0.0, 1.0))
				var c_tint := Color(col.r, col.g, col.b, alpha)
				_draw_vfx_tex(VFX_CLAW_SLASH, tgt + Vector2(0.0, -gap), Vector2(205.0, 110.0) * punch, 0.05, c_tint, true)
				_draw_vfx_tex(VFX_CLAW_SLASH, tgt + Vector2(0.0, gap), Vector2(205.0, -110.0) * punch, -0.05, c_tint, true)
				if prog > 0.28:
					var bp: float = (prog - 0.28) / 0.72
					_draw_vfx_tex(VFX_SHOCKWAVE, tgt, Vector2.ONE * lerpf(68.0, 195.0, bp), -bp * 2.2, Color(col.r, col.g, col.b, alpha), true)
			"tentacle_whip":
				var from_l: Vector2 = (fx["from"] as Vector2) - global_position
				var tgt_l: Vector2 = (fx["target"] as Vector2) - global_position
				var col: Color = fx.get("color", Color(0.95, 0.54, 1.0, 1.0)) as Color
				var reach: float = clampf(prog * 2.2, 0.2, 1.0)
				var tip_l: Vector2 = from_l.lerp(tgt_l, reach)
				var diff: Vector2 = tip_l - from_l
				var whip_len: float = maxf(68.0, diff.length())
				var mid: Vector2 = (from_l + tip_l) * 0.5
				var rot: float = diff.angle() + PI * 0.5
				_draw_vfx_tex(VFX_TENTACLE, mid, Vector2(118.0, whip_len * 1.18), rot + sin(prog * 14.0) * 0.14, Color(col.r, col.g, col.b, alpha), true)
				if prog > 0.30:
					_draw_vfx_tex(VFX_SHOCKWAVE, tgt_l, Vector2.ONE * lerpf(56.0, 165.0, prog), prog * 2.5, Color(col.r, col.g, col.b, alpha * 0.88), false)
			"spear_slash":
				var from_l: Vector2 = (fx["from"] as Vector2) - global_position
				var tgt_l: Vector2 = (fx["target"] as Vector2) - global_position
				var col: Color = fx.get("color", Color(1.0, 0.92, 0.34, 1.0)) as Color
				var dir_v: Vector2 = (tgt_l - from_l).normalized()
				var tip: Vector2 = tgt_l + dir_v * 72.0
				_draw_vfx_beam(VFX_LIGHTNING, from_l, tip, 72.0 * punch, Color(col.r, col.g, col.b, alpha), true)
				if bool(fx.get("is_saw", false)):
					_draw_vfx_tex(VFX_SAW_DISC, tgt_l, Vector2.ONE * (142.0 * punch), prog * 11.0, Color(0.75, 1.0, 1.0, alpha), true)
				else:
					_draw_vfx_tex(VFX_CLAW_SLASH, tgt_l, Vector2(215.0, 112.0) * punch, dir_v.angle(), Color(col.r, col.g, col.b, alpha), true)
			"lightning_chain":
				var prev_l: Vector2 = (fx["from"] as Vector2) - global_position
				for w_pt: Vector2 in (fx["targets"] as Array):
					var cur_l: Vector2 = w_pt - global_position
					var thick: float = 68.0 + sin(_time * 45.0) * 12.0
					_draw_vfx_beam(VFX_LIGHTNING, prev_l, cur_l, thick, Color(0.68, 0.98, 1.0, alpha), true)
					_draw_vfx_tex(VFX_SHOCKWAVE, cur_l, Vector2.ONE * (105.0 * punch), _time * 6.0, Color(0.55, 0.96, 1.0, alpha * 0.9), false)
					prev_l = cur_l
			"crystal_shards":
				var from_l: Vector2 = (fx["from"] as Vector2) - global_position
				var base_a: float = ((fx["target"] as Vector2) - (fx["from"] as Vector2)).angle()
				_draw_vfx_tex(VFX_VORTEX, from_l, Vector2.ONE * (135.0 * punch), prog * 5.0, Color(0.72, 0.96, 1.0, alpha * 0.8), false)
				for k: int in range(-2, 3):
					var a: float = base_a + float(k) * 0.24
					var d_v := Vector2(cos(a), sin(a))
					var p0: Vector2 = from_l + d_v * (42.0 + prog * 155.0)
					_draw_vfx_tex(VFX_CLAW_SLASH, p0, Vector2(118.0, 56.0), a, Color(0.64, 0.96, 1.0, alpha), true)
			"flame_sweep":
				var tgt: Vector2 = (fx["target"] as Vector2) - global_position
				var sweep_a: float = lerpf(-0.95, 0.95, prog)
				_draw_vfx_tex(VFX_CLAW_SLASH, tgt, Vector2(250.0, 145.0) * punch, sweep_a, Color(1.0, 0.62, 0.18, alpha), true)
				_draw_vfx_tex(VFX_SHOCKWAVE, tgt, Vector2.ONE * lerpf(90.0, 225.0, prog), prog * 2.6, Color(1.0, 0.84, 0.34, alpha * 0.9), true)
			"seismic_ring":
				var tgt: Vector2 = (fx["target"] as Vector2) - global_position
				var rad: float = lerpf(85.0, 290.0, prog)
				_draw_vfx_tex(VFX_SHOCKWAVE, tgt, Vector2.ONE * rad, prog * 1.9, Color(1.0, 0.88, 0.48, alpha), true)
				_draw_vfx_tex(VFX_SHOCKWAVE, tgt, Vector2.ONE * (rad * 0.68), -prog * 2.6, Color(1.0, 0.68, 0.28, alpha * 0.8), false)
			"sand_wave":
				var org: Vector2 = (fx["origin"] as Vector2) - global_position
				var col: Color = fx.get("color", Color(1.0, 0.74, 0.36, 1.0)) as Color
				var spread_x: float = prog * 560.0
				for s_dir: float in [-1.0, 1.0]:
					var wp := Vector2(org.x + s_dir * spread_x, org.y - 44.0)
					_draw_vfx_tex(VFX_TIDAL_WAVE, wp, Vector2(210.0 * s_dir, 148.0) * punch, 0.0, Color(col.r, col.g, col.b, alpha), true)
			"dash_streak", "spear_beam":
				var dir_x: float = float(fx.get("dir", 1.0))
				var col: Color = fx.get("color", Color(0.45, 0.96, 1.0, 1.0)) as Color
				var c_l: Vector2 = get_combat_center() - global_position
				var p_start: Vector2 = c_l + Vector2(-dir_x * 460.0, 0.0)
				var p_end: Vector2 = c_l + Vector2(dir_x * 340.0, 0.0)
				_draw_vfx_beam(VFX_LIGHTNING, p_start, p_end, 112.0 * punch, Color(col.r, col.g, col.b, alpha), true)
				_draw_vfx_tex(VFX_CLAW_SLASH, c_l + Vector2(dir_x * 60.0, -32.0), Vector2(360.0 * dir_x, 125.0), 0.0, Color(col.r, col.g, col.b, alpha * 0.9), true)
				_draw_vfx_tex(VFX_CLAW_SLASH, c_l + Vector2(dir_x * 60.0, 32.0), Vector2(360.0 * dir_x, -125.0), 0.0, Color(col.r, col.g, col.b, alpha * 0.9), true)
			"kraken_pillars":
				var h_max: float = (_floor_y - _top_bound) * 0.72
				var rise: float = sin(prog * PI)
				for wx_v: Variant in (fx["xs"] as Array):
					var lx: float = float(wx_v) - global_position.x
					var base_y: float = _floor_y - global_position.y + 18.0
					var cur_h: float = maxf(64.0, h_max * rise)
					var cur_w: float = clampf(cur_h * 0.58, 120.0, 240.0)
					var sway: float = sin(_time * 10.0 + lx * 0.02) * 0.08
					_draw_vfx_tex(VFX_TENTACLE, Vector2(lx, base_y - cur_h * 0.48), Vector2(cur_w, cur_h), sway, Color(1.0, 0.92, 0.98, alpha), true)
					_draw_vfx_tex(VFX_SHOCKWAVE, Vector2(lx, base_y - 16.0), Vector2(180.0, 74.0) * (0.6 + rise * 0.5), 0.0, Color(0.96, 0.46, 0.84, alpha * 0.85), false)
			"tidal_wave":
				var dir_x: float = float(fx.get("dir", 1.0))
				var wave_x: float = lerpf(-dir_x * 480.0, dir_x * 520.0, prog)
				var mid_y: float = ((_top_bound + _floor_y) * 0.5) - global_position.y + 40.0
				_draw_vfx_tex(VFX_TIDAL_WAVE, Vector2(wave_x, mid_y), Vector2(540.0 * dir_x, 420.0), 0.0, Color(0.94, 0.99, 1.0, alpha), true)
				_draw_vfx_tex(VFX_SHOCKWAVE, Vector2(wave_x - dir_x * 60.0, mid_y + 120.0), Vector2(360.0, 140.0), 0.0, Color(0.46, 0.96, 1.0, alpha * 0.72), false)
			"prism_nova":
				var col: Color = fx.get("color", Color(0.55, 0.96, 1.0, 1.0)) as Color
				var c_l: Vector2 = get_combat_center() - global_position
				_draw_vfx_tex(VFX_VORTEX, c_l, Vector2.ONE * lerpf(160.0, 340.0, prog), prog * 4.5, Color(col.r, col.g, col.b, alpha * 0.95), true)
				for i: int in range(6):
					var a: float = prog * 1.4 + float(i) * (TAU / 6.0)
					var tip: Vector2 = c_l + Vector2(cos(a), sin(a)) * 680.0
					_draw_vfx_beam(VFX_LIGHTNING, c_l, tip, 72.0, Color(col.r, col.g, col.b, alpha * 0.92), true)
			"toxic_cloud":
				var col: Color = fx.get("color", Color(0.32, 0.96, 0.42, 1.0)) as Color
				var c_l: Vector2 = get_combat_center() - global_position
				var sz_v: float = lerpf(160.0, 560.0, prog)
				_draw_vfx_tex(VFX_VORTEX, c_l, Vector2.ONE * sz_v, prog * 3.8, Color(col.r, col.g, col.b, alpha * 0.88), true)
				_draw_vfx_tex(VFX_SHOCKWAVE, c_l, Vector2.ONE * (sz_v * 0.95), -prog * 2.2, Color(col.r, col.g, col.b, alpha * 0.82), false)
			"vortex":
				var c_l: Vector2 = get_combat_center() - global_position
				var sz_v: float = lerpf(240.0, 620.0, prog)
				_draw_vfx_tex(VFX_VORTEX, c_l, Vector2.ONE * sz_v, _time * 4.8, Color(0.76, 0.92, 1.0, alpha * 0.95), true)
				_draw_vfx_tex(VFX_VORTEX, c_l, Vector2.ONE * (sz_v * 0.72), -_time * 6.5, Color(0.86, 0.56, 1.0, alpha * 0.86), true)
				_draw_vfx_tex(VFX_SHOCKWAVE, c_l, Vector2.ONE * (sz_v * 1.05), _time * 2.5, Color(0.54, 0.96, 1.0, alpha * 0.78), false)


func _draw_fallback_boss(flash_t: float) -> void:
	var body_col: Color = Color(0.84, 0.24, 0.20, 1.0).lerp(Color.WHITE, flash_t)
	var body := _ellipse_points(Vector2(0.0, -32.0), 84.0, 56.0, 24)
	draw_colored_polygon(body, body_col)
	_draw_loop(body, body_col.darkened(0.42), 3.0)


func _draw_loop(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 3:
		return
	var loop := PackedVector2Array(pts)
	loop.append(pts[0])
	draw_polyline(loop, color, width, true)


func _ellipse_points(center: Vector2, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(segments):
		var a: float = (TAU / float(segments)) * float(i)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

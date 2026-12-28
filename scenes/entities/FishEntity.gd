extends Node2D
## Individual fish entity with steering AI, schooling, food chasing, growth stages, and procedural art.

signal ate_food(fish_uid: String, new_stage: int, grew_up: bool)
signal took_damage(amount: int, world_pos: Vector2)
signal died(fish_uid: String, fish_name: String, world_pos: Vector2)
signal revived_by_phoenix(fish_name: String, world_pos: Vector2)
signal shiny_downed(fish_name: String, world_pos: Vector2)
signal shiny_revived(fish_name: String, world_pos: Vector2)
signal ally_healed(amount: int, world_pos: Vector2, healer_pos: Vector2)
signal bubble_shielded(world_pos: Vector2)
signal critical_hit(amount: int, world_pos: Vector2)
signal thorns_reflected(amount: int, world_pos: Vector2)
signal dodged(world_pos: Vector2)
signal rally_dodged(world_pos: Vector2)
signal petted(world_pos: Vector2, bond_xp_gained: int, leveled_up: bool, new_level: int, bonus_coins: int)
signal combat_vfx_requested(kind: String, from_pos: Vector2, to_pos: Vector2, color: Color)

const STAGE_SCALES: Array[float] = [0.68, 0.92, 1.18]
const FOOD_DETECT_RADIUS: float = 560.0
const FOOD_EAT_RADIUS: float = 38.0
const SCHOOL_RADIUS: float = 240.0
const SEPARATION_FACTOR: float = 1.48
const MIN_OVERLAP_FACTOR: float = 0.95
const BOSS_STRIKE_RANGE: float = 190.0
const SHINY_REVIVE_DURATION: float = 4.5
const CREATURE_SWIM_SHADER: Shader = preload("res://resources/shaders/creature_swim.gdshader")
const MASTERED_CROWN_TEX: Texture2D = preload("res://assets/sprites/relics/relic_crown.png")
const CROWN_HEAD_OFFSETS: Dictionary = {
	"guppy": Vector2(38.0, -20.0),
	"neon_tetra": Vector2(36.0, -18.0),
	"clownfish": Vector2(37.0, -22.0),
	"blue_tang": Vector2(38.0, -22.0),
	"koi": Vector2(39.0, -16.0),
	"angelfish": Vector2(35.0, -20.0),
	"pufferfish": Vector2(35.0, -27.0),
	"seahorse": Vector2(12.0, -39.0),
	"lionfish": Vector2(37.0, -21.0),
	"moorish_idol": Vector2(32.0, -23.0),
	"mandarin_dragonet": Vector2(37.0, -18.0),
	"manta_ray": Vector2(34.0, -15.0),
	"electric_eel": Vector2(50.0, -16.0),
	"sunfish": Vector2(29.0, -20.0),
	"anglerfish": Vector2(29.0, -23.0),
	"sea_dragon": Vector2(51.0, -34.0),
	"betta": Vector2(42.0, -14.0),
	"oarfish": Vector2(53.0, -14.0),
	"axolotl": Vector2(54.0, -14.0),
	"arowana": Vector2(47.0, -14.0),
}
const THOUGHT_DURATION: float = 3.2
const THOUGHT_GLOBAL_COOLDOWN_MSEC: int = 15000
const SOCIAL_PAIR_STAGGER_MSEC: int = 4500
const AMBIENT_ACTIVITY_STAGGER_MSEC: int = 2200
const INTERACTION_THOUGHT_GAP_MSEC: int = 3500

static var _last_global_thought_msec: int = -20000
static var _last_social_pair_msec: int = -15000
static var _last_ambient_activity_msec: int = -15000

var fish_uid: String = ""
var species: FishSpecies = null
var growth_stage: int = 0
var xp: int = 0
var hunger: float = 0.75
var nickname: String = "Pebble"
var is_shiny: bool = false
var color_variant: String = "classic"
var is_locked: bool = false
var train_hp: int = 0
var train_atk: int = 0
var train_def: int = 0
var charm_id: String = ""
var quirk_id: String = "daredevil"
var bond_xp: int = 0
var swim_bounds: Rect2 = Rect2(70, 260, 940, 1200)

var max_hp: int = 35
var current_hp: int = 35
var atk: int = 7
var def: int = 2
var attack_cooldown: float = 1.25

var _velocity: Vector2 = Vector2(90.0, 0.0)
var _wander_target: Vector2 = Vector2(540.0, 800.0)
var _wander_timer: float = 0.0
var _swim_phase: float = 0.0
var _facing_x: float = 1.0
var _visual_flip_x: float = 1.0
var _happy_bounce: float = 0.0
var _growth_ring_alpha: float = 0.0
var _hunger_sync_timer: float = 0.0
var _custom_sprite: Sprite2D = null
var _custom_sprite_mat: ShaderMaterial = null
var _custom_sprite_base_scale: float = 0.26
var _crown_head_offset: Vector2 = Vector2(36.0, -20.0)
var _individual_tint: Color = Color.WHITE
var _attack_timer: float = 0.5
var _hit_flash: float = 0.0
var _in_combat: bool = false
var _is_dead: bool = false
var _is_reviving: bool = false
var _revive_timer: float = 0.0
var _is_selected: bool = false
var _regen_accum: float = 0.0
var _food_heal_boost_timer: float = 0.0
var _attack_strike_count: int = 0
var _radiant_heal_timer: float = 2.0
var _frenzy_active: bool = false
var _heal_pulse_alpha: float = 0.0
var _bubble_shield_active: bool = false
var _surge_buff_timer: float = 0.0
var _charm_regen_timer: float = 2.0
var _rally_target: Vector2 = Vector2.ZERO
var _rally_timer: float = 0.0
var _rally_evade_timer: float = 0.0
var _rush_active: bool = false
var _rush_center: Vector2 = Vector2.ZERO
var _rush_phase_timer: float = 0.0
var _rush_angle: float = 0.0
var _rush_impacted: bool = false
var _finger_chase_target: Vector2 = Vector2.ZERO
var _finger_chase_timer: float = 0.0
var _pet_visual_cd: float = 0.0
var _pet_xp_cd: float = 0.0
var _pet_heart_alpha: float = 0.0
var _cached_quirk_speed_mult: float = 1.0
var _cached_quirk_crit: float = 0.0
var _cached_quirk_dodge: float = 0.0
var _cached_charm_regen: float = 0.0
var _cached_charm_crit: float = 0.0
var _cached_charm_dodge: float = 0.0
var _cached_charm_thorns: float = 0.0
var _cached_charm_venom: float = 0.0
var _cached_charm_stun: float = 0.0
var _cached_charm_armor_break: bool = false

# Cozy idle activity & animation state
var _idle_state: String = "wander" # "wander", "inspect_decor", "pop_bubble", "playful_twirl", "rest_hover", "ride_volcano", "play_chaser", "play_runner", "greet_partner", "sync_dance", "surface_skim"
var _idle_decision_timer: float = 7.0
var _idle_activity_timer: float = 0.0
var _inspect_target_pos: Vector2 = Vector2.ZERO
var _inspect_look_pos: Vector2 = Vector2.ZERO
var _inspect_decor_id: String = ""
var _inspect_decor_style: String = ""
var _inspect_arrived: bool = false
var _target_bubble: Node2D = null
var _twirl_center: Vector2 = Vector2.ZERO
var _twirl_angle: float = 0.0
var _twirl_dir: float = 1.0
var _volcano_base: Vector2 = Vector2.ZERO
var _volcano_top_y: float = 340.0
var _volcano_riding: bool = false
var _play_partner: Node2D = null
var _partner_spot: Vector2 = Vector2.ZERO
var _partner_arrived: bool = false
var _chase_tag_cooldown: float = 0.0
var _chase_escape_target: Vector2 = Vector2.ZERO
var _dance_center: Vector2 = Vector2.ZERO
var _dance_angle: float = 0.0
var _dance_dir: float = 1.0
var _skim_phase: int = 0
var _skim_dir: float = 1.0
var _skim_splash_timer: float = 0.0
var _play_trail_timer: float = 0.0

var _breath_phase: float = 0.0
var _blink_timer: float = 3.5
var _blink_duration: float = 0.0
var _emote_type: String = "" # "", "curious", "happy", "heart", "music"
var _emote_timer: float = 0.0
var _thought_text: String = ""
var _thought_timer: float = 0.0
var _thought_cooldown: float = 24.0
var _default_font: Font = null
var _tank_ref: Node = null
var _micro_bubbles: Array[Dictionary] = []
var _exhale_timer: float = 2.4
var _food_burst_alpha: float = 0.0
var _burst_bubble_timer: float = 0.0
var _had_overlay_draw: bool = true


func _ready() -> void:
	add_to_group("reef_fish")
	_default_font = ThemeDB.fallback_font
	_tank_ref = get_tree().get_first_node_in_group("tank_controller")
	_swim_phase = randf_range(0.0, TAU)
	_breath_phase = randf_range(0.0, TAU)
	_idle_decision_timer = randf_range(5.0, 11.5)
	_blink_timer = randf_range(2.5, 6.0)
	_exhale_timer = randf_range(1.8, 5.0)
	_thought_cooldown = randf_range(16.0, 38.0)
	_facing_x = 1.0 if randf() > 0.5 else -1.0
	_visual_flip_x = _facing_x
	_velocity = Vector2(_facing_x * 80.0, randf_range(-18.0, 18.0))
	_pick_new_wander_target()


func configure(fish_record: Dictionary, p_species: FishSpecies, bounds: Rect2) -> void:
	fish_uid = str(fish_record.get("uid", ""))
	species = p_species
	growth_stage = clampi(int(fish_record.get("stage", 0)), 0, 2)
	xp = maxi(0, int(fish_record.get("xp", 0)))
	hunger = clampf(float(fish_record.get("hunger", 0.72)), 0.0, 1.0)
	nickname = str(fish_record.get("name", "Pebble"))
	is_shiny = bool(fish_record.get("is_shiny", false))
	is_locked = bool(fish_record.get("locked", false))
	train_hp = clampi(int(fish_record.get("train_hp", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	train_atk = clampi(int(fish_record.get("train_atk", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	train_def = clampi(int(fish_record.get("train_def", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	var rec_var: String = str(fish_record.get("color_variant", "rainbow" if is_shiny else "classic"))
	if is_shiny:
		color_variant = rec_var if (is_shiny_mastered() and GameState.is_valid_color_variant(rec_var)) else "rainbow"
	else:
		color_variant = rec_var if (GameState.is_valid_color_variant(rec_var) and rec_var != "rainbow") else "classic"
	charm_id = str(fish_record.get("charm_id", ""))
	quirk_id = str(fish_record.get("quirk", "daredevil"))
	bond_xp = clampi(int(fish_record.get("bond_xp", 0)), 0, GameState.MAX_BOND_XP)
	swim_bounds = bounds
	_compute_individual_tint()
	_recalculate_combat_stats(false)
	_facing_x = 1.0 if (fish_uid.hash() % 2 == 0) else -1.0
	_visual_flip_x = _facing_x
	_velocity = Vector2(_facing_x * (species.swim_speed * 0.75 if species else 80.0), randf_range(-24.0, 24.0))
	_pick_new_wander_target()
	_setup_optional_texture()
	queue_redraw()


func _recalculate_combat_stats(keep_hp_bonus: bool) -> void:
	var old_max: int = max_hp
	var stats: Dictionary = GameState.get_fish_combat_stats(
		species.id if species else "guppy",
		growth_stage,
		is_shiny,
		train_hp,
		train_atk,
		train_def,
		charm_id,
		quirk_id,
		bond_xp
	)
	max_hp = int(stats.get("max_hp", 35))
	atk = int(stats.get("atk", 7))
	def = int(stats.get("def", 2))
	attack_cooldown = float(stats.get("attack_cooldown", 1.25))
	if keep_hp_bonus:
		current_hp = mini(max_hp, current_hp + maxi(0, max_hp - old_max))
	else:
		current_hp = max_hp
	# Cache O(1) quirk & charm combat traits to avoid repeated dictionary lookups in _process()
	var q_data: Dictionary = GameState.get_fish_quirk(quirk_id) if quirk_id != "" else {}
	_cached_quirk_speed_mult = float(q_data.get("speed_mult", 1.0))
	_cached_quirk_crit = float(q_data.get("crit_bonus", 0.0))
	_cached_quirk_dodge = float(q_data.get("dodge_bonus", 0.0))
	var c_data: Dictionary = GameState.get_charm(charm_id) if charm_id != "" else {}
	_cached_charm_regen = float(c_data.get("regen", 0.0))
	_cached_charm_crit = float(c_data.get("crit", 0.0))
	_cached_charm_dodge = float(c_data.get("dodge", 0.0))
	_cached_charm_thorns = float(c_data.get("thorns", 0.0))
	_cached_charm_venom = float(c_data.get("venom", 0.0))
	_cached_charm_stun = float(c_data.get("stun", 0.0))
	_cached_charm_armor_break = bool(c_data.get("armor_break", false))


func apply_training_update(record: Dictionary) -> void:
	if _is_dead:
		return
	train_hp = clampi(int(record.get("train_hp", train_hp)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	train_atk = clampi(int(record.get("train_atk", train_atk)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	train_def = clampi(int(record.get("train_def", train_def)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
	_recalculate_combat_stats(true)
	current_hp = max_hp
	_growth_ring_alpha = 1.0
	_happy_bounce = 1.0
	queue_redraw()


func apply_profile_update(record: Dictionary) -> void:
	if _is_dead:
		return
	nickname = str(record.get("name", nickname))
	is_locked = bool(record.get("locked", is_locked))
	_happy_bounce = maxf(_happy_bounce, 0.45)
	queue_redraw()


func apply_charm_update(new_charm_id: String) -> void:
	if _is_dead:
		return
	charm_id = new_charm_id
	_recalculate_combat_stats(true)
	current_hp = mini(max_hp, current_hp)
	_growth_ring_alpha = 0.85
	_happy_bounce = maxf(_happy_bounce, 0.65)
	queue_redraw()


func is_shiny_mastered() -> bool:
	return is_shiny \
		and train_hp >= GameState.MAX_SHINY_TRAIN_LEVEL \
		and train_atk >= GameState.MAX_SHINY_TRAIN_LEVEL \
		and train_def >= GameState.MAX_SHINY_TRAIN_LEVEL


func refresh_relic_stats() -> void:
	if _is_dead:
		return
	_recalculate_combat_stats(true)
	_growth_ring_alpha = 0.85
	queue_redraw()


func is_alive() -> bool:
	return not _is_dead and not _is_reviving and current_hp > 0


func has_guardian_taunt() -> bool:
	return species != null and (species.id == "koi" or species.id == "sunfish") and is_alive()


func has_fortress_ward() -> bool:
	return species != null and species.id == "sunfish" and is_alive()


func has_manta_tempo() -> bool:
	return species != null and species.id == "manta_ray" and is_alive()


func apply_bubble_shield() -> bool:
	if _is_dead or _bubble_shield_active:
		return false
	_bubble_shield_active = true
	_happy_bounce = maxf(_happy_bounce, 0.5)
	bubble_shielded.emit(global_position)
	queue_redraw()
	return true


func apply_reef_surge(duration: float) -> void:
	if _is_dead or _is_reviving:
		return
	_surge_buff_timer = maxf(_surge_buff_timer, duration)
	_attack_timer = minf(_attack_timer, 0.15)
	_growth_ring_alpha = maxf(_growth_ring_alpha, 0.85)
	_happy_bounce = maxf(_happy_bounce, 0.7)
	queue_redraw()


func command_rally(target_pos: Vector2, duration: float = 2.1, spread_angle: float = 0.0, spread_radius: float = 38.0) -> void:
	## Player tapped safe water during a boss fight: sprint into formation with a brief Evasive Dash window!
	if _is_dead or _is_reviving or _rush_active:
		return
	var offset := Vector2(cos(spread_angle), sin(spread_angle)) * spread_radius
	var clamped := Vector2(
		clampf(target_pos.x + offset.x, swim_bounds.position.x + 28.0, swim_bounds.end.x - 28.0),
		clampf(target_pos.y + offset.y, swim_bounds.position.y + 24.0, swim_bounds.end.y + 60.0)
	)
	_rally_target = clamped
	_rally_timer = maxf(0.4, duration)
	_rally_evade_timer = 0.65
	var to_t: Vector2 = _rally_target - global_position
	if to_t.length_squared() > 4.0:
		_velocity = to_t.normalized() * maxf(species.swim_speed * 2.5, 340.0)
		_facing_x = 1.0 if to_t.x >= 0.0 else -1.0
	_happy_bounce = 0.65
	_spawn_burst_bubble()


func clear_rally() -> void:
	_rally_timer = 0.0
	_rally_evade_timer = 0.0


func start_reef_rush(boss_center: Vector2, slot_index: int, total_fish: int) -> void:
	## Enter the synchronized swirling Reef Rush Ultimate around the active boss!
	if _is_dead or _is_reviving:
		return
	clear_rally()
	_rush_active = true
	_rush_center = boss_center
	_rush_phase_timer = 0.0
	_rush_impacted = false
	_rush_angle = (TAU / float(maxi(1, total_fish))) * float(slot_index)
	_happy_bounce = 0.85
	_spawn_burst_bubble()


func update_reef_rush_center(boss_center: Vector2) -> void:
	if _rush_active:
		_rush_center = boss_center


func trigger_reef_rush_impact(boss_center: Vector2) -> void:
	## Synchronized inward slam impact -> explosive starburst recoil + morale heal + Surge haste!
	if not _rush_active:
		return
	_rush_impacted = true
	var out_dir := Vector2(cos(_rush_angle), sin(_rush_angle))
	if out_dir.length_squared() < 0.01:
		out_dir = Vector2(0.0, -1.0)
	global_position = boss_center + out_dir * 38.0
	_velocity = out_dir * 480.0
	_facing_x = 1.0 if out_dir.x >= 0.0 else -1.0
	_happy_bounce = 1.0
	apply_reef_surge(3.0)
	var morale_heal: int = maxi(6, int(round(float(max_hp) * 0.12)))
	receive_ally_heal(morale_heal)
	_spawn_burst_bubble()


func end_reef_rush() -> void:
	_rush_active = false
	_rush_impacted = false
	_rush_phase_timer = 0.0


func is_rallying() -> bool:
	return _rally_timer > 0.0


func is_in_reef_rush() -> bool:
	return _rush_active


func refresh_bond_from_record(record: Dictionary) -> void:
	if _is_dead:
		return
	var new_bond: int = clampi(int(record.get("bond_xp", bond_xp)), 0, GameState.MAX_BOND_XP)
	if new_bond != bond_xp:
		bond_xp = new_bond
		_recalculate_combat_stats(true)


func react_to_finger_ripple(world_pos: Vector2) -> void:
	## Playfully chase or surf along the player's finger ripples in cozy idle mode!
	if _is_dead or _is_reviving or _in_combat:
		return
	_finger_chase_target = Vector2(
		clampf(world_pos.x, swim_bounds.position.x + 28.0, swim_bounds.end.x - 28.0),
		clampf(world_pos.y, swim_bounds.position.y + 24.0, swim_bounds.end.y + 42.0)
	)
	_finger_chase_timer = 1.65 if quirk_id in ["daredevil", "lucky", "volcano_surfer"] else 1.25
	if _idle_state == "rest_hover":
		_idle_state = "wander"


func on_petted(_world_pos: Vector2) -> bool:
	## Cozy petting reaction when player rubs a finger over this fish!
	if _is_dead or _is_reviving or _in_combat or _pet_visual_cd > 0.0:
		return false
	_pet_visual_cd = 0.65
	_pet_heart_alpha = 1.0
	_happy_bounce = 1.0
	_emote_type = "heart"
	_emote_timer = 1.6
	_spawn_micro_bubble()
	_spawn_micro_bubble()
	var gained_xp: int = 0
	var leveled_up: bool = false
	var new_lvl: int = GameState.get_bond_level(bond_xp)
	var bonus_coins: int = 0
	if _pet_xp_cd <= 0.0:
		_pet_xp_cd = 25.0
		var res: Dictionary = GameState.add_fish_bond_xp(fish_uid, 3)
		if not res.is_empty():
			gained_xp = 3
			bond_xp = int(res.get("bond_xp", bond_xp))
			leveled_up = bool(res.get("leveled_up", false))
			new_lvl = int(res.get("new_level", new_lvl))
			if leveled_up:
				_recalculate_combat_stats(true)
				_growth_ring_alpha = 1.0
		if quirk_id == "lucky" and randf() < 0.35 and species != null:
			bonus_coins = maxi(5, int(round(float(species.cost_coins) * 0.04)))
			GameState.add_coins(bonus_coins)
	petted.emit(global_position + Vector2(0.0, -32.0), gained_xp, leveled_up, new_lvl, bonus_coins)
	queue_redraw()
	return true


func trigger_flurry_strike(boss: Node2D) -> void:
	if _is_dead or species == null or not is_instance_valid(boss):
		return
	var flurry_atk: int = int(round(float(atk) * 1.5))
	if boss.has_method("take_damage"):
		boss.call("take_damage", flurry_atk, global_position)
	_happy_bounce = 1.0
	_growth_ring_alpha = 0.75
	queue_redraw()


func receive_ally_heal(amount: int) -> int:
	if _is_dead or amount <= 0 or current_hp >= max_hp:
		return 0
	var before: int = current_hp
	current_hp = mini(max_hp, current_hp + amount)
	var actual: int = current_hp - before
	if actual > 0:
		_heal_pulse_alpha = 1.0
		_happy_bounce = maxf(_happy_bounce, 0.45)
		queue_redraw()
	return actual


func contains_point(world_pos: Vector2) -> bool:
	if _is_dead:
		return false
	var hit_r: float = maxf(40.0, get_personal_radius() * 1.0)
	return global_position.distance_to(world_pos) <= hit_r


func set_selected(selected: bool) -> void:
	_is_selected = selected
	queue_redraw()


func get_inspect_snapshot() -> Dictionary:
	return {
		"uid": fish_uid,
		"name": nickname,
		"species_id": species.id if species else "guppy",
		"is_shiny": is_shiny,
		"color_variant": color_variant,
		"is_locked": is_locked,
		"train_hp": train_hp,
		"train_atk": train_atk,
		"train_def": train_def,
		"charm_id": charm_id,
		"quirk": quirk_id,
		"bond_xp": bond_xp,
		"is_mastered": is_shiny_mastered(),
		"stage": growth_stage,
		"xp": xp,
		"hunger": hunger,
		"current_hp": current_hp,
		"max_hp": max_hp,
		"atk": atk,
		"def": def,
		"attack_cooldown": attack_cooldown,
	}


func release_to_ocean() -> void:
	## Plays a cheerful swim-upward fade-out when released back to the ocean.
	if _is_dead:
		return
	_cancel_idle_activity()
	_is_dead = true
	_is_selected = false
	_in_combat = false
	remove_from_group("reef_fish")
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 160.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "scale", Vector2(1.18, 1.18), 0.35)
	tween.tween_property(self, "modulate:a", 0.0, 0.55)
	tween.chain().tween_callback(queue_free)


func _compute_individual_tint() -> void:
	# Subtle per-fish warmth/brightness variation; Rainbow fish stay crisp so prismatic hues pop!
	if is_shiny:
		_individual_tint = Color(1.04, 1.04, 1.04, 1.0)
		return
	var h: int = absi(fish_uid.hash())
	var shift_r: float = lerpf(0.92, 1.06, float(h % 100) / 99.0)
	var shift_g: float = lerpf(0.93, 1.05, float(int(floor(float(h) / 100.0)) % 100) / 99.0)
	var shift_b: float = lerpf(0.92, 1.06, float(int(floor(float(h) / 10000.0)) % 100) / 99.0)
	_individual_tint = Color(shift_r, shift_g, shift_b, 1.0)


func get_personal_radius() -> float:
	return 46.0 * _get_total_scale()


func update_bounds(bounds: Rect2) -> void:
	swim_bounds = bounds


func _setup_optional_texture() -> void:
	if species and species.custom_texture != null:
		if _custom_sprite == null:
			_custom_sprite = Sprite2D.new()
			_custom_sprite.show_behind_parent = true
			_custom_sprite.centered = true
			_custom_sprite_mat = ShaderMaterial.new()
			_custom_sprite_mat.shader = CREATURE_SWIM_SHADER
			_custom_sprite_mat.set_shader_parameter("anim_mode", 0)
			_custom_sprite.material = _custom_sprite_mat
			add_child(_custom_sprite)
		_custom_sprite.texture = species.custom_texture
		var tex_w: float = maxf(1.0, float(species.custom_texture.get_width()))
		var tex_h: float = maxf(1.0, float(species.custom_texture.get_height()))
		var target_span: float = 132.0 if species.id in ["electric_eel", "sea_dragon", "oarfish", "axolotl", "arowana"] else 108.0
		_custom_sprite_base_scale = target_span / maxf(tex_w, tex_h * 1.12)
		_crown_head_offset = CROWN_HEAD_OFFSETS.get(species.id, Vector2(36.0, -20.0)) as Vector2
		_apply_color_variant_to_material()
		_sync_custom_sprite()
	elif _custom_sprite != null:
		_custom_sprite.queue_free()
		_custom_sprite = null
		_custom_sprite_mat = null


func apply_color_variant_update(new_variant_id: String) -> void:
	if not is_shiny_mastered() or not GameState.is_valid_color_variant(new_variant_id):
		return
	color_variant = new_variant_id
	_apply_color_variant_to_material()
	_growth_ring_alpha = 1.0
	_happy_bounce = 0.85
	queue_redraw()


func _apply_color_variant_to_material() -> void:
	if _custom_sprite_mat == null:
		return
	var use_rb: bool = (color_variant == "rainbow") or (is_shiny and not is_shiny_mastered())
	var active_var: String = "rainbow" if use_rb else color_variant
	var v: Dictionary = GameState.get_fish_color_variant(active_var)
	_custom_sprite_mat.set_shader_parameter("rainbow_mode", 1.0 if use_rb else 0.0)
	_custom_sprite_mat.set_shader_parameter("hue_shift", float(v.get("hue_shift", 0.0)))
	_custom_sprite_mat.set_shader_parameter("sat_mult", float(v.get("sat_mult", 1.0)))
	_custom_sprite_mat.set_shader_parameter("val_mult", float(v.get("val_mult", 1.0)))
	_custom_sprite_mat.set_shader_parameter("accent_tint", v.get("accent", Vector3.ONE))


func _sync_custom_sprite() -> void:
	if _custom_sprite == null or species == null:
		return
	var s: float = _get_total_scale()
	var fx: float = _visual_flip_x
	if absf(fx) < 0.14:
		fx = 0.14 * (1.0 if fx >= 0.0 else -1.0)
	var breathe_y: float = sin(_breath_phase) * 2.4 * s
	var breathe_scale: float = 1.0 + sin(_breath_phase * 1.2) * 0.028
	var puff_mult: float = 1.18 if (_in_combat and species.id == "pufferfish") else 1.0
	var sp_scale: float = _custom_sprite_base_scale * s * puff_mult
	_custom_sprite.position = Vector2(0.0, breathe_y)
	_custom_sprite.scale = Vector2(sp_scale * fx * breathe_scale, sp_scale / breathe_scale)
	if _custom_sprite_mat != null:
		var is_zooming: bool = _in_combat or _food_burst_alpha > 0.2 or _idle_state in ["play_chaser", "play_runner", "surface_skim"]
		var amp: float = 0.018 if (_idle_state in ["rest_hover", "greet_partner"] or species.id == "seahorse") else (0.044 if is_zooming else 0.032)
		_custom_sprite_mat.set_shader_parameter("swim_phase", _swim_phase)
		_custom_sprite_mat.set_shader_parameter("wave_amp", amp)
		_custom_sprite_mat.set_shader_parameter("hit_flash", _hit_flash)
		_custom_sprite_mat.set_shader_parameter("tint_color", _individual_tint)


func _process(delta: float) -> void:
	if species == null or _is_dead:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 4.5)
	if _heal_pulse_alpha > 0.0:
		_heal_pulse_alpha = maxf(0.0, _heal_pulse_alpha - delta * 1.9)
	if _surge_buff_timer > 0.0:
		_surge_buff_timer = maxf(0.0, _surge_buff_timer - delta)
	if _food_heal_boost_timer > 0.0:
		_food_heal_boost_timer = maxf(0.0, _food_heal_boost_timer - delta)

	# Mastered Shiny Revival Bubble state: protected & revives automatically!
	if _is_reviving:
		_breath_phase += delta * 3.0
		_revive_timer -= delta
		global_position.y = clampf(global_position.y - 18.0 * delta, swim_bounds.position.y + 45.0, swim_bounds.end.y - 60.0)
		global_position.x = clampf(global_position.x + sin(_breath_phase * 2.0) * 14.0 * delta, swim_bounds.position.x + 30.0, swim_bounds.end.x - 30.0)
		var active_b: Node2D = _find_active_boss()
		if _revive_timer <= 0.0 or active_b == null:
			_complete_shiny_revive()
		_sync_custom_sprite()
		queue_redraw()
		return

	# Gentle hunger decay over time
	hunger = maxf(0.15, hunger - delta * 0.008)
	_hunger_sync_timer += delta
	if _hunger_sync_timer >= 8.0:
		_hunger_sync_timer = 0.0
		GameState.update_fish_hunger(fish_uid, hunger)

	if _pet_visual_cd > 0.0:
		_pet_visual_cd = maxf(0.0, _pet_visual_cd - delta)
	if _pet_xp_cd > 0.0:
		_pet_xp_cd = maxf(0.0, _pet_xp_cd - delta)
	if _pet_heart_alpha > 0.0:
		_pet_heart_alpha = maxf(0.0, _pet_heart_alpha - delta * 1.4)
	if _finger_chase_timer > 0.0:
		_finger_chase_timer = maxf(0.0, _finger_chase_timer - delta)

	# Steering AI: Boss combat takes priority, otherwise food chasing or cozy wandering
	var peers: Array[Node] = get_tree().get_nodes_in_group("reef_fish")
	var active_boss: Node2D = _find_active_boss()
	_in_combat = active_boss != null
	var chasing_food: Node2D = null if _in_combat else _find_nearest_food()
	var desired_dir: Vector2 = Vector2.ZERO
	var target_speed: float = species.swim_speed
	var turn_mult: float = 1.0
	var is_small_food_burst: bool = false

	# Peaceful out-of-combat recovery (boosted 3x right after eating food!)
	if not _in_combat and current_hp < max_hp:
		var regen_rate: float = 0.18 if _food_heal_boost_timer > 0.0 else 0.06
		_regen_accum += delta * float(max_hp) * regen_rate
		if _regen_accum >= 1.0:
			var heal: int = int(floor(_regen_accum))
			_regen_accum -= float(heal)
			current_hp = mini(max_hp, current_hp + heal)

	if active_boss != null:
		_cancel_idle_activity()
		# Species role synergy & support aura ticks
		if species.id == "guppy":
			_frenzy_active = _count_living_species("guppy", peers) >= 3
		elif species.id == "neon_tetra":
			_frenzy_active = _count_living_species("neon_tetra", peers) >= 3
		else:
			_frenzy_active = false

		if species.id == "angelfish":
			_radiant_heal_timer -= delta
			if _radiant_heal_timer <= 0.0:
				_radiant_heal_timer = 2.8
				_trigger_radiant_party_heal(peers)
		elif species.id == "axolotl":
			_radiant_heal_timer -= delta
			if _radiant_heal_timer <= 0.0:
				_radiant_heal_timer = 2.4
				_trigger_crystal_rebirth_heal(peers)

		# Tectonic Shell Ward Reef Charm: periodic battle self-heal (uses O(1) cached value)
		if _cached_charm_regen > 0.0 and current_hp < max_hp:
			_charm_regen_timer -= delta
			if _charm_regen_timer <= 0.0:
				_charm_regen_timer = 2.0
				var heal_amt: int = maxi(4, int(round(float(max_hp) * _cached_charm_regen)))
				var actual: int = receive_ally_heal(heal_amt)
				if actual > 0:
					ally_healed.emit(actual, global_position, global_position)

		var boss_center: Vector2 = active_boss.call("get_combat_center") if active_boss.has_method("get_combat_center") else active_boss.global_position
		var is_floor: bool = bool(active_boss.call("is_floor_boss")) if active_boss.has_method("is_floor_boss") else true

		if _rally_timer > 0.0:
			_rally_timer = maxf(0.0, _rally_timer - delta)
		if _rally_evade_timer > 0.0:
			_rally_evade_timer = maxf(0.0, _rally_evade_timer - delta)

		if _rush_active:
			_rush_phase_timer += delta
			if not _rush_impacted:
				# High-speed tightening spiral orbit converging onto the boss!
				var spiral_t: float = clampf(_rush_phase_timer / 1.25, 0.0, 1.0)
				_rush_angle += delta * (7.2 + spiral_t * 6.8)
				var orbit_r: float = lerpf(285.0, 52.0, spiral_t * spiral_t)
				var orbit_target: Vector2 = _rush_center + Vector2(cos(_rush_angle), sin(_rush_angle) * 0.78) * orbit_r
				var prev_pos: Vector2 = global_position
				global_position = global_position.lerp(orbit_target, clampf(delta * 11.5, 0.0, 1.0))
				var move_v: Vector2 = (global_position - prev_pos) / maxf(0.001, delta)
				if absf(move_v.x) > 12.0:
					_facing_x = 1.0 if move_v.x >= 0.0 else -1.0
				_visual_flip_x = lerpf(_visual_flip_x, _facing_x, clampf(delta * 14.0, 0.0, 1.0))
				_swim_phase += delta * 24.0
				_burst_bubble_timer -= delta
				if _burst_bubble_timer <= 0.0:
					_burst_bubble_timer = 0.06
					_spawn_burst_bubble()
			else:
				# Dramatic starburst outward recoil right after impact
				_velocity = _velocity.lerp(Vector2.ZERO, clampf(delta * 3.8, 0.0, 1.0))
				global_position += _velocity * delta
				global_position.x = clampf(global_position.x, swim_bounds.position.x + 14.0, swim_bounds.end.x - 14.0)
				global_position.y = clampf(global_position.y, swim_bounds.position.y + 12.0, swim_bounds.end.y + 72.0)
				_visual_flip_x = lerpf(_visual_flip_x, _facing_x, clampf(delta * 10.0, 0.0, 1.0))
				_swim_phase += delta * 18.0
			_sync_custom_sprite()
			queue_redraw()
			return

		if _rally_timer > 0.0:
			# Active Rally Dodge: sprint rapidly to the player's safe Rally Beacon and hold formation!
			var to_rally: Vector2 = _rally_target - global_position
			var dist_rally: float = to_rally.length()
			if dist_rally > 48.0:
				desired_dir = to_rally.normalized()
				target_speed = maxf(species.swim_speed * 2.45, 325.0)
				turn_mult = 2.65
				is_small_food_burst = true
			else:
				var orbit_dir := Vector2(-to_rally.y, to_rally.x).normalized()
				desired_dir = (orbit_dir * 0.65 + (boss_center - global_position).normalized() * 0.35).normalized()
				target_speed = species.swim_speed * 0.72
				turn_mult = 1.8
		else:
			var slot_pos: Vector2 = _get_boss_attack_slot(boss_center, is_floor)
			var to_slot: Vector2 = slot_pos - global_position
			var dist_to_boss: float = global_position.distance_to(boss_center)

			if to_slot.length() > 18.0:
				desired_dir = to_slot.normalized()
				target_speed = species.swim_speed * 1.42
			else:
				# Circle slightly around strike slot while facing boss
				desired_dir = (boss_center - global_position).normalized() * 0.35
				target_speed = species.swim_speed * 0.55

			_attack_timer -= delta
			if dist_to_boss <= BOSS_STRIKE_RANGE and _attack_timer <= 0.0:
				_attack_boss(active_boss, boss_center, peers)
				var cd_mult: float = 1.0
				if species.id == "guppy" and _frenzy_active:
					cd_mult *= 0.85
				if species.id == "mandarin_dragonet" and GameState.night_glow >= 0.2:
					cd_mult *= 0.80
				if quirk_id == "night_owl" and GameState.night_glow >= 0.2:
					cd_mult *= 0.85
				if _count_living_species("manta_ray", peers) >= 1:
					cd_mult *= 0.85
				if _surge_buff_timer > 0.0:
					cd_mult *= 0.74
				_attack_timer = attack_cooldown * cd_mult * randf_range(0.9, 1.12)
	elif chasing_food != null:
		clear_rally()
		end_reef_rush()
		_frenzy_active = false
		_bubble_shield_active = false
		_attack_strike_count = 0
		_radiant_heal_timer = 2.0
		_cancel_idle_activity()
		var to_food: Vector2 = chasing_food.global_position - global_position
		var dist: float = to_food.length()
		var eat_reach: float = maxf(FOOD_EAT_RADIUS, get_personal_radius() * 0.95)
		if dist <= eat_reach:
			_eat_food_flake(chasing_food)
		else:
			desired_dir = to_food.normalized()
			if growth_stage == 0:
				# Fry get a big zippy burst of speed so they can dart past adults and steal food to grow!
				target_speed = maxf(species.swim_speed * 2.45, 270.0)
				turn_mult = 2.2
				is_small_food_burst = true
			elif growth_stage == 1:
				# Juveniles also get an energetic dash to compete with adults
				target_speed = maxf(species.swim_speed * 1.92, 220.0)
				turn_mult = 1.6
				is_small_food_burst = true
			elif current_hp < max_hp:
				# Injured adults eagerly swim to food to recover HP after boss fights
				target_speed = maxf(species.swim_speed * 1.65, 195.0)
				turn_mult = 1.45
			else:
				# Adults cruise more leisurely when growing youngsters are racing for food
				var yield_mult: float = 0.92 if _has_growing_fish_in_tank(peers) else 1.18
				target_speed = species.swim_speed * yield_mult
	else:
		clear_rally()
		end_reef_rush()
		_frenzy_active = false
		_bubble_shield_active = false
		_attack_strike_count = 0
		_radiant_heal_timer = 2.0

		var idle_steering: Dictionary = _process_idle_behavior(delta, peers)
		desired_dir = idle_steering["dir"] as Vector2
		target_speed = float(idle_steering["speed"])
		if _finger_chase_timer > 0.0:
			var to_finger: Vector2 = _finger_chase_target - global_position
			var f_dist: float = to_finger.length()
			if f_dist > 36.0:
				desired_dir = to_finger.normalized()
				target_speed = species.swim_speed * (1.55 if quirk_id == "daredevil" else 1.35)
				turn_mult = 2.0
			else:
				var swirl := Vector2(-to_finger.y, to_finger.x).normalized()
				desired_dir = swirl
				target_speed = species.swim_speed * 0.95
				turn_mult = 1.8
		elif _idle_state in ["play_chaser", "play_runner", "sync_dance", "surface_skim"]:
			turn_mult = 1.65

	# Update small-fish speed burst visual & trailing bubbles
	var burst_target: float = (1.0 if growth_stage == 0 else 0.72) if is_small_food_burst else 0.0
	_food_burst_alpha = move_toward(_food_burst_alpha, burst_target, delta * (7.0 if is_small_food_burst else 4.2))
	if is_small_food_burst:
		_burst_bubble_timer -= delta
		if _burst_bubble_timer <= 0.0:
			_burst_bubble_timer = 0.09 if growth_stage == 0 else 0.13
			_spawn_burst_bubble()

	# Always-on personal-space separation so fish never merge into one silhouette
	var sep_force: Vector2 = _compute_separation_force(peers)
	var food_sep: float = 0.22 if growth_stage == 0 else (0.42 if growth_stage == 1 else 0.95)
	var is_social_pair: bool = _idle_state in ["play_chaser", "play_runner", "greet_partner", "sync_dance"]
	var sep_weight: float = 1.1 if _in_combat else (food_sep if chasing_food != null else (0.65 if is_social_pair else 1.85))
	if sep_force.length_squared() > 0.001:
		desired_dir = (desired_dir + sep_force * sep_weight).normalized()

	# Allow dipping down to the sandy floor when chasing grounded food, fighting bosses, inspecting decor, or approaching volcano
	var extra_depth: float = 148.0 if (_idle_state == "inspect_decor" or (_idle_state == "ride_volcano" and not _volcano_riding)) else (95.0 if _in_combat else (72.0 if chasing_food != null else 0.0))
	var extra_top: float = 28.0 if _idle_state == "surface_skim" else 0.0

	# Soft boundary repulsion so fish stay gracefully inside the glass tank (relaxed when diving for food or skimming surface)
	var wall_force: Vector2 = _compute_boundary_force(extra_depth)
	var wall_weight: float = 0.45 if (chasing_food != null or _idle_state == "surface_skim") else 1.65
	if wall_force.length_squared() > 0.01:
		desired_dir = (desired_dir + wall_force * wall_weight).normalized()

	var quirk_spd: float = _cached_quirk_speed_mult
	if chasing_food != null and quirk_id == "glutton":
		quirk_spd *= 1.18
	var desired_vel: Vector2 = desired_dir * (target_speed * quirk_spd)
	_velocity = _velocity.lerp(desired_vel, clampf(species.turn_rate * turn_mult * delta, 0.0, 1.0))
	global_position += _velocity * delta
	_resolve_direct_overlap(delta, peers)

	# Hard safety clamp inside swim_bounds
	var max_y_clamp: float = swim_bounds.end.y + extra_depth
	global_position.x = clampf(global_position.x, swim_bounds.position.x, swim_bounds.end.x)
	global_position.y = clampf(global_position.y, swim_bounds.position.y - extra_top, max_y_clamp)
	z_index = int(clampf(global_position.y * 0.1, 0.0, 200.0))

	# Smooth horizontal turn & gentle body pitch
	if _idle_state == "inspect_decor" and _inspect_arrived:
		_facing_x = 1.0 if _inspect_look_pos.x >= global_position.x else -1.0
	elif _idle_state == "greet_partner" and _partner_arrived and is_instance_valid(_play_partner):
		_facing_x = 1.0 if _play_partner.global_position.x >= global_position.x else -1.0
	elif absf(_velocity.x) > 10.0:
		_facing_x = 1.0 if _velocity.x >= 0.0 else -1.0
	_visual_flip_x = lerpf(_visual_flip_x, _facing_x, clampf(delta * 10.0, 0.0, 1.0))

	var target_pitch: float
	if _idle_state == "ride_volcano" and _volcano_riding:
		# Joyful upward nose-tilt while surfing the Bubble Volcano updraft!
		target_pitch = -0.34 + sin(_breath_phase * 2.8) * 0.1
	elif _idle_state == "inspect_decor" and _inspect_arrived:
		# Intrigued gentle downward nose-tilt toward the seafloor decor
		target_pitch = 0.22 + sin(_breath_phase * 1.6) * 0.06
	elif _idle_state == "rest_hover":
		target_pitch = sin(_breath_phase * 1.1) * 0.08
	else:
		target_pitch = clampf(_velocity.y / maxf(45.0, species.swim_speed * 2.4), -0.3, 0.3)
	rotation = lerpf(rotation, target_pitch * signf(_visual_flip_x if absf(_visual_flip_x) > 0.1 else 1.0), clampf(delta * 7.0, 0.0, 1.0))

	# Tail & ambient idle animation phases
	var speed_ratio: float = clampf(_velocity.length() / maxf(1.0, species.swim_speed), 0.35, 2.55)
	_swim_phase += delta * (5.6 + speed_ratio * 5.2)
	_breath_phase += delta * 2.6
	_update_idle_cosmetics(delta)

	# Decay celebratory squash/glow timers
	if _happy_bounce > 0.0:
		_happy_bounce = maxf(0.0, _happy_bounce - delta * 3.0)
	if _growth_ring_alpha > 0.0:
		_growth_ring_alpha = maxf(0.0, _growth_ring_alpha - delta * 1.1)

	# Update illustrated sprite + swim-wave shader uniforms
	if _custom_sprite != null:
		_sync_custom_sprite()
		var has_overlays: bool = _has_active_overlays()
		if has_overlays or _had_overlay_draw:
			_had_overlay_draw = has_overlays
			queue_redraw()
	else:
		queue_redraw()


func _has_active_overlays() -> bool:
	return not _micro_bubbles.is_empty() \
		or _food_burst_alpha > 0.06 \
		or GameState.night_glow > 0.04 \
		or is_shiny_mastered() \
		or _is_selected \
		or _growth_ring_alpha > 0.01 \
		or _heal_pulse_alpha > 0.01 \
		or _pet_heart_alpha > 0.01 \
		or _rally_evade_timer > 0.0 \
		or _rush_active \
		or _in_combat \
		or _bubble_shield_active \
		or _surge_buff_timer > 0.0 \
		or _is_reviving \
		or (_emote_timer > 0.0 and _emote_type != "") \
		or (_thought_timer > 0.0 and _thought_text != "") \
		or current_hp < max_hp


func _cancel_idle_activity() -> void:
	_release_play_partner()
	if _idle_state != "wander":
		_idle_state = "wander"
		_inspect_arrived = false
		_inspect_decor_id = ""
		_inspect_decor_style = ""
		_volcano_riding = false
		_partner_arrived = false
		_target_bubble = null
		_emote_type = ""
		_emote_timer = 0.0


func _release_play_partner() -> void:
	var partner: Node2D = _play_partner
	_play_partner = null
	_partner_arrived = false
	if is_instance_valid(partner) and partner.has_method("on_partner_cancelled"):
		partner.call("on_partner_cancelled", self)


func on_partner_cancelled(partner: Node2D) -> void:
	if _play_partner == partner:
		_play_partner = null
		_partner_arrived = false
		if _idle_state in ["play_chaser", "play_runner", "greet_partner", "sync_dance"]:
			_idle_state = "wander"
			_pick_new_wander_target()


func is_free_for_social_idle() -> bool:
	return not _is_dead and not _is_reviving and not _in_combat and _idle_state == "wander" and _play_partner == null


func join_play_chase(partner: Node2D, as_chaser: bool, duration: float) -> void:
	_play_partner = partner
	_idle_state = "play_chaser" if as_chaser else "play_runner"
	_idle_activity_timer = duration
	_chase_tag_cooldown = 1.15
	_play_trail_timer = 0.14
	_pick_chase_escape_target(partner.global_position if is_instance_valid(partner) else global_position)
	_happy_bounce = maxf(_happy_bounce, 0.55)
	_emote_type = "happy"
	_emote_timer = 1.2


func swap_chase_role(now_chaser: bool) -> void:
	if _play_partner == null:
		return
	_idle_state = "play_chaser" if now_chaser else "play_runner"
	_chase_tag_cooldown = 1.35
	_happy_bounce = 0.95
	_emote_type = "happy"
	_emote_timer = 1.1
	_spawn_micro_bubble()
	if not now_chaser and is_instance_valid(_play_partner):
		_pick_chase_escape_target(_play_partner.global_position)


func join_greet_partner(partner: Node2D, meet_spot: Vector2, look_spot: Vector2, duration: float) -> void:
	_play_partner = partner
	_partner_spot = meet_spot
	_inspect_look_pos = look_spot
	_partner_arrived = false
	_idle_state = "greet_partner"
	_idle_activity_timer = duration


func join_sync_dance(partner: Node2D, center: Vector2, start_angle: float, spin_dir: float, duration: float) -> void:
	_play_partner = partner
	_dance_center = center
	_dance_angle = start_angle
	_dance_dir = spin_dir
	_idle_state = "sync_dance"
	_idle_activity_timer = duration
	_emote_type = "music"
	_emote_timer = minf(duration, 2.8)
	_happy_bounce = maxf(_happy_bounce, 0.55)


func _process_idle_behavior(delta: float, peers: Array[Node]) -> Dictionary:
	match _idle_state:
		"play_chaser":
			return _step_play_chaser(delta)
		"play_runner":
			return _step_play_runner(delta)
		"greet_partner":
			return _step_greet_partner(delta)
		"sync_dance":
			return _step_sync_dance(delta)
		"surface_skim":
			return _step_surface_skim(delta)
		"ride_volcano":
			return _step_ride_volcano(delta)
		"inspect_decor":
			return _step_inspect_decor(delta)
		"pop_bubble":
			return _step_pop_bubble(delta)
		"playful_twirl":
			return _step_playful_twirl(delta)
		"rest_hover":
			return _step_rest_hover(delta)
		_:
			return _step_wander(delta, peers)


func _step_wander(delta: float, peers: Array[Node]) -> Dictionary:
	_wander_timer -= delta
	if _wander_timer <= 0.0 or global_position.distance_squared_to(_wander_target) < 3025.0:
		_pick_new_wander_target()

	_idle_decision_timer -= delta
	if _idle_decision_timer <= 0.0:
		_idle_decision_timer = randf_range(5.0, 10.5)
		_choose_cozy_idle_activity(peers)

	var wander_vec: Vector2 = (_wander_target - global_position).normalized()
	var school_vec: Vector2 = _compute_schooling_force(peers)
	var dir: Vector2 = (wander_vec * 0.85 + school_vec * species.schooling_weight).normalized()
	var spd: float = species.swim_speed * lerpf(0.86, 1.06, hunger)
	return {"dir": dir, "speed": spd}


func _count_active_social_fish(peers: Array[Node]) -> int:
	var count: int = 0
	for node: Node in peers:
		if not is_instance_valid(node):
			continue
		var st: String = str(node.get("_idle_state"))
		if st in ["play_chaser", "play_runner", "greet_partner", "sync_dance"]:
			count += 1
	return count


func _count_active_decor_fish(peers: Array[Node]) -> int:
	var count: int = 0
	for node: Node in peers:
		if not is_instance_valid(node):
			continue
		var st: String = str(node.get("_idle_state"))
		if st in ["inspect_decor", "ride_volcano"]:
			count += 1
	return count


func _find_social_partner(peers: Array[Node], max_dist: float = 520.0) -> Node2D:
	var candidates: Array[Node2D] = []
	for node: Node in peers:
		if node == self or not (node is Node2D) or not is_instance_valid(node):
			continue
		if not node.has_method("is_free_for_social_idle") or not bool(node.call("is_free_for_social_idle")):
			continue
		var other: Node2D = node as Node2D
		var d: float = global_position.distance_to(other.global_position)
		if d >= 70.0 and d <= max_dist:
			candidates.append(other)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


func _choose_cozy_idle_activity(peers: Array[Node] = []) -> void:
	# Allow multiple natural interactions at once across the reef (up to 2 social pairs + multiple decor/solo fish),
	# with gentle per-lane staggers so activities start organically instead of all on the same frame.
	var now: int = Time.get_ticks_msec()
	var can_start_social: bool = _count_active_social_fish(peers) < 4 and (now - _last_social_pair_msec >= SOCIAL_PAIR_STAGGER_MSEC)
	var can_start_ambient: bool = (now - _last_ambient_activity_msec >= AMBIENT_ACTIVITY_STAGGER_MSEC)
	if not can_start_social and not can_start_ambient:
		if randf() < 0.25:
			_idle_state = "rest_hover"
			_idle_activity_timer = randf_range(2.0, 3.4)
		return

	var roll: float = randf()

	# 0. Swim down to inspect a placed decor item (high priority so fish actively enjoy your reef!)
	if can_start_ambient and _count_active_decor_fish(peers) < 4 and roll < 0.28:
		var decor_pt: Dictionary = _pick_decor_to_inspect(peers)
		if not decor_pt.is_empty():
			_last_ambient_activity_msec = now
			var d_pos: Vector2 = decor_pt["pos"] as Vector2
			var side: float = -1.0 if global_position.x < d_pos.x else 1.0
			_inspect_decor_id = str(decor_pt.get("id", ""))
			_inspect_decor_style = str(decor_pt.get("style", ""))
			_inspect_look_pos = d_pos
			_inspect_target_pos = Vector2(
				clampf(d_pos.x + side * randf_range(54.0, 88.0), swim_bounds.position.x + 24.0, swim_bounds.end.x - 24.0),
				clampf(d_pos.y - randf_range(18.0, 48.0), swim_bounds.position.y + 80.0, swim_bounds.end.y + 132.0)
			)
			_inspect_arrived = false
			_idle_state = "inspect_decor"
			_idle_activity_timer = randf_range(2.6, 4.2)
			return

	# 1. Joyfully ride the Bubble Volcano updraft if owned!
	if can_start_ambient and GameState.has_bubble_volcano() and _count_active_decor_fish(peers) < 4 and roll < 0.42:
		var tank: Node = _get_tank_ref()
		if tank != null and tank.has_method("get_volcano_updraft_info"):
			var vinfo: Dictionary = tank.call("get_volcano_updraft_info")
			if bool(vinfo.get("active", false)):
				_last_ambient_activity_msec = now
				_volcano_base = vinfo["base"] as Vector2
				_volcano_top_y = float(vinfo.get("top_y", swim_bounds.position.y + 80.0))
				_volcano_riding = false
				_idle_state = "ride_volcano"
				_idle_activity_timer = 7.5
				return

	# 2. Playful 2-fish Chase / Tag around the tank!
	if can_start_social and roll < 0.58:
		var partner: Node2D = _find_social_partner(peers, 560.0)
		if partner != null:
			var dur: float = randf_range(4.8, 6.8)
			_last_social_pair_msec = now
			join_play_chase(partner, true, dur)
			partner.call("join_play_chase", self, false, dur)
			return

	# 3. Friendly Nose-Boop Greeting with heart emote!
	if can_start_social and roll < 0.69:
		var partner: Node2D = _find_social_partner(peers, 440.0)
		if partner != null:
			var mid: Vector2 = (global_position + partner.global_position) * 0.5
			mid.x = clampf(mid.x, swim_bounds.position.x + 110.0, swim_bounds.end.x - 110.0)
			mid.y = clampf(mid.y, swim_bounds.position.y + 80.0, swim_bounds.end.y - 80.0)
			var side_a: float = -1.0 if global_position.x <= partner.global_position.x else 1.0
			var gap: float = maxf(54.0, (get_personal_radius() + float(partner.call("get_personal_radius"))) * 0.72)
			var spot_a := mid + Vector2(side_a * gap * 0.5, 0.0)
			var spot_b := mid + Vector2(-side_a * gap * 0.5, 0.0)
			var dur: float = randf_range(2.2, 3.0)
			_last_social_pair_msec = now
			join_greet_partner(partner, spot_a, spot_b, dur)
			partner.call("join_greet_partner", self, spot_b, spot_a, dur)
			return

	# 4. Synchronized 2-fish Reef Dance orbit!
	if can_start_social and roll < 0.78:
		var partner: Node2D = _find_social_partner(peers, 460.0)
		if partner != null:
			var center: Vector2 = (global_position + partner.global_position) * 0.5
			center.x = clampf(center.x, swim_bounds.position.x + 140.0, swim_bounds.end.x - 140.0)
			center.y = clampf(center.y, swim_bounds.position.y + 130.0, swim_bounds.end.y - 130.0)
			var start_a: float = (global_position - center).angle()
			var spin: float = 1.0 if randf() > 0.5 else -1.0
			var dur: float = randf_range(3.8, 5.0)
			_last_social_pair_msec = now
			join_sync_dance(partner, center, start_a, spin, dur)
			partner.call("join_sync_dance", self, center, start_a + PI, spin, dur)
			return

	# 5. Playful Surface Splash / Skim along the water line!
	if can_start_ambient and roll < 0.85:
		_last_ambient_activity_msec = now
		_idle_state = "surface_skim"
		_skim_phase = 0
		_skim_dir = 1.0 if global_position.x < swim_bounds.get_center().x else -1.0
		_skim_splash_timer = 0.0
		_idle_activity_timer = randf_range(4.2, 5.5)
		return

	# 6. Playfully chase and pop a floating bubble if one is nearby
	if can_start_ambient and roll < 0.92:
		var b: Node2D = _find_playful_bubble()
		if b != null:
			_last_ambient_activity_msec = now
			_idle_state = "pop_bubble"
			_target_bubble = b
			_idle_activity_timer = 6.5
			return

	# 7. Playful mid-water swooping loop with trailing micro-bubbles
	if can_start_ambient and roll < 0.97:
		_last_ambient_activity_msec = now
		_idle_state = "playful_twirl"
		_twirl_dir = 1.0 if randf() > 0.5 else -1.0
		_twirl_angle = atan2(_velocity.y, _velocity.x)
		_twirl_center = global_position + Vector2(0.0, -52.0 * _twirl_dir)
		_idle_activity_timer = randf_range(1.6, 2.3)
		_spawn_micro_bubble()
		return

	# 8. Calm hovering rest with gentle fin fanning & blinks
	_idle_state = "rest_hover"
	_idle_activity_timer = randf_range(2.2, 3.6)


func _pick_chase_escape_target(chaser_pos: Vector2) -> void:
	var best_pt: Vector2 = Vector2(
		randf_range(swim_bounds.position.x + 70.0, swim_bounds.end.x - 70.0),
		randf_range(swim_bounds.position.y + 65.0, swim_bounds.end.y - 75.0)
	)
	for _i: int in range(3):
		var cand := Vector2(
			randf_range(swim_bounds.position.x + 70.0, swim_bounds.end.x - 70.0),
			randf_range(swim_bounds.position.y + 65.0, swim_bounds.end.y - 75.0)
		)
		if cand.distance_squared_to(chaser_pos) > best_pt.distance_squared_to(chaser_pos):
			best_pt = cand
	_chase_escape_target = best_pt


func _step_play_chaser(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	_chase_tag_cooldown = maxf(0.0, _chase_tag_cooldown - delta)
	_play_trail_timer -= delta
	if _play_trail_timer <= 0.0:
		_play_trail_timer = 0.24
		_spawn_burst_bubble()

	if _idle_activity_timer <= 0.0 or not is_instance_valid(_play_partner) or not bool(_play_partner.call("is_alive")):
		_cancel_idle_activity()
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	var to_runner: Vector2 = _play_partner.global_position - global_position
	var dist: float = to_runner.length()
	var tag_dist: float = maxf(68.0, get_personal_radius() * 1.45)
	if dist <= tag_dist and _chase_tag_cooldown <= 0.0:
		# Tag! Swap chaser & runner roles with a playful water ripple!
		var mid: Vector2 = (global_position + _play_partner.global_position) * 0.5
		var tank: Node = _get_tank_ref()
		if tank != null and tank.has_method("spawn_fish_play_ripple"):
			tank.call("spawn_fish_play_ripple", mid, Color(0.74, 0.96, 1.0, 0.72))
		_play_partner.call("swap_chase_role", true)
		swap_chase_role(false)
		return {"dir": (-to_runner).normalized() if dist > 1.0 else Vector2.RIGHT, "speed": species.swim_speed * 1.48}

	var dir: Vector2 = to_runner.normalized() if dist > 1.0 else Vector2(_facing_x, 0.0)
	return {"dir": dir, "speed": maxf(species.swim_speed * 1.54, 175.0)}


func _step_play_runner(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	_chase_tag_cooldown = maxf(0.0, _chase_tag_cooldown - delta)
	_play_trail_timer -= delta
	if _play_trail_timer <= 0.0:
		_play_trail_timer = 0.20
		_spawn_burst_bubble()

	if _idle_activity_timer <= 0.0 or not is_instance_valid(_play_partner) or not bool(_play_partner.call("is_alive")):
		_cancel_idle_activity()
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	if global_position.distance_squared_to(_chase_escape_target) < 4900.0 or _chase_escape_target.distance_to(_play_partner.global_position) < 160.0:
		_pick_chase_escape_target(_play_partner.global_position)

	var away: Vector2 = (global_position - _play_partner.global_position).normalized()
	var to_wp: Vector2 = (_chase_escape_target - global_position).normalized()
	var zig: Vector2 = Vector2(-to_wp.y, to_wp.x) * sin(_breath_phase * 2.6) * 0.35
	var dir: Vector2 = (to_wp * 0.72 + away * 0.45 + zig).normalized()
	return {"dir": dir, "speed": maxf(species.swim_speed * 1.44, 165.0)}


func _step_greet_partner(delta: float) -> Dictionary:
	if not is_instance_valid(_play_partner) or not bool(_play_partner.call("is_alive")):
		_cancel_idle_activity()
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	if not _partner_arrived:
		var to_spot: Vector2 = _partner_spot - global_position
		if to_spot.length() <= 28.0:
			_partner_arrived = true
			_emote_type = "heart"
			_emote_timer = _idle_activity_timer
			_happy_bounce = 0.75
			_spawn_micro_bubble()
		else:
			return {"dir": to_spot.normalized(), "speed": species.swim_speed * 1.05}

	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0:
		_happy_bounce = 0.65
		_cancel_idle_activity()
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed * 0.9}

	var nod := Vector2(sin(_breath_phase * 1.8) * 8.0, cos(_breath_phase * 2.2) * 10.0)
	var drift: Vector2 = (_partner_spot + nod) - global_position
	var dir: Vector2 = drift.normalized() if drift.length() > 2.0 else Vector2.ZERO
	return {"dir": dir, "speed": minf(34.0, drift.length() * 1.8)}


func _step_sync_dance(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0 or not is_instance_valid(_play_partner) or not bool(_play_partner.call("is_alive")):
		_happy_bounce = 0.7
		_cancel_idle_activity()
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	_dance_angle += delta * 2.55 * _dance_dir
	if randf() < delta * 2.6:
		_spawn_micro_bubble()
	var orbit_r: float = 82.0 + sin(_breath_phase * 2.0) * 14.0
	var target_pt := _dance_center + Vector2(cos(_dance_angle) * orbit_r, sin(_dance_angle) * orbit_r * 0.68)
	var to_pt: Vector2 = target_pt - global_position
	var dir: Vector2 = to_pt.normalized() if to_pt.length() > 4.0 else Vector2(-sin(_dance_angle) * _dance_dir, cos(_dance_angle) * _dance_dir)
	return {"dir": dir, "speed": maxf(species.swim_speed * 1.32, 150.0)}


func _step_surface_skim(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	var surface_y: float = swim_bounds.position.y - 18.0
	if _idle_activity_timer <= 0.0:
		_idle_state = "wander"
		_pick_new_wander_target()
		return {"dir": Vector2(_skim_dir * 0.6, 0.8).normalized(), "speed": species.swim_speed}

	if _skim_phase == 0:
		# Rise playfully to the shimmering water surface
		var climb_pt := Vector2(clampf(global_position.x + _skim_dir * 90.0, swim_bounds.position.x + 80.0, swim_bounds.end.x - 80.0), surface_y)
		var to_top: Vector2 = climb_pt - global_position
		if global_position.y <= swim_bounds.position.y + 8.0:
			_skim_phase = 1
			_skim_splash_timer = 0.0
			_happy_bounce = 0.85
			_emote_type = "happy"
			_emote_timer = 1.4
		else:
			return {"dir": to_top.normalized(), "speed": maxf(species.swim_speed * 1.38, 160.0)}

	if _skim_phase == 1:
		# Skim briskly across the water line, creating frothy splash ripples!
		_skim_splash_timer -= delta
		if _skim_splash_timer <= 0.0:
			_skim_splash_timer = 0.36
			_spawn_burst_bubble()
			var tank: Node = _get_tank_ref()
			if tank != null and tank.has_method("spawn_fish_play_ripple"):
				tank.call("spawn_fish_play_ripple", Vector2(global_position.x, swim_bounds.position.y - 16.0), Color(0.88, 0.98, 1.0, 0.78))
		if (_skim_dir > 0.0 and global_position.x >= swim_bounds.end.x - 120.0) \
				or (_skim_dir < 0.0 and global_position.x <= swim_bounds.position.x + 120.0) \
				or _idle_activity_timer < 1.1:
			_skim_phase = 2
		return {"dir": Vector2(_skim_dir, clampf((surface_y - global_position.y) * 0.04, -0.35, 0.35)).normalized(), "speed": maxf(species.swim_speed * 1.48, 170.0)}

	# Phase 2: Graceful dive back down into mid-tank
	if global_position.y >= swim_bounds.position.y + 160.0:
		_idle_state = "wander"
		_pick_new_wander_target()
	return {"dir": Vector2(_skim_dir * 0.55, 0.84).normalized(), "speed": species.swim_speed * 1.15}


func _step_ride_volcano(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0 or not GameState.has_bubble_volcano():
		_volcano_riding = false
		_idle_state = "wander"
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	if not _volcano_riding:
		var entry_pt := _volcano_base + Vector2(sin(_breath_phase) * 18.0, -24.0)
		var to_entry: Vector2 = entry_pt - global_position
		if to_entry.length() <= 54.0:
			_volcano_riding = true
			_emote_type = "happy"
			_emote_timer = 2.6
			_happy_bounce = 0.85
			_try_show_thought("Love the volcano!", 12000, false)
			_spawn_micro_bubble()
			_spawn_micro_bubble()
		else:
			return {"dir": to_entry.normalized(), "speed": species.swim_speed * 1.15}

	# Surfing upward inside the joyful Bubble Volcano current!
	if randf() < delta * 4.5:
		_spawn_micro_bubble()
	var wave_x: float = _volcano_base.x + sin(_time_phase_for_volcano()) * 46.0
	var climb_target := Vector2(wave_x, _volcano_top_y)
	var to_top: Vector2 = climb_target - global_position
	if global_position.y <= _volcano_top_y + 42.0:
		_volcano_riding = false
		_happy_bounce = 1.0
		_emote_type = "happy"
		_emote_timer = 1.2
		_idle_state = "wander"
		_pick_new_wander_target()
		var exit_x: float = -1.0 if global_position.x > swim_bounds.get_center().x else 1.0
		return {"dir": Vector2(exit_x, 0.15).normalized(), "speed": species.swim_speed * 1.18}
	return {"dir": to_top.normalized(), "speed": maxf(species.swim_speed * 1.55, 195.0)}


func _time_phase_for_volcano() -> float:
	return _breath_phase * 2.1 + float(absi(fish_uid.hash()) % 100) * 0.06


func _step_inspect_decor(delta: float) -> Dictionary:
	var to_spot: Vector2 = _inspect_target_pos - global_position
	var dist: float = to_spot.length()
	if not _inspect_arrived:
		if dist <= 38.0:
			_inspect_arrived = true
			_emote_type = "heart" if _inspect_decor_style == "breeding_nest" else "curious"
			_emote_timer = _idle_activity_timer
			_spawn_micro_bubble()
		else:
			return {"dir": to_spot.normalized(), "speed": species.swim_speed * 0.98}

	# Hover gently beside the decor while bobbing and looking at it
	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0:
		_idle_state = "wander"
		_inspect_arrived = false
		_happy_bounce = 0.55
		_pick_new_wander_target()
		return {"dir": Vector2(0.0, -1.0), "speed": species.swim_speed * 0.8}

	var hover_offset := Vector2(sin(_breath_phase * 1.1) * 14.0, cos(_breath_phase * 1.4) * 10.0)
	var drift: Vector2 = (_inspect_target_pos + hover_offset) - global_position
	var dir: Vector2 = drift.normalized() if drift.length() > 2.0 else Vector2.ZERO
	return {"dir": dir, "speed": minf(36.0, drift.length() * 1.6)}


func _step_pop_bubble(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0 \
			or not is_instance_valid(_target_bubble) \
			or bool(_target_bubble.get("_is_collected")):
		_target_bubble = null
		_idle_state = "wander"
		_pick_new_wander_target()
		return {"dir": (_wander_target - global_position).normalized(), "speed": species.swim_speed}

	var to_bubble: Vector2 = _target_bubble.global_position - global_position
	var dist: float = to_bubble.length()
	if dist <= 46.0:
		var pop_pos: Vector2 = _target_bubble.global_position
		if _target_bubble.has_method("collect"):
			_target_bubble.call("collect")
		var tank: Node = _get_tank_ref()
		if tank != null and tank.has_method("spawn_fish_play_ripple"):
			tank.call("spawn_fish_play_ripple", pop_pos, Color(1.0, 0.94, 0.58, 0.78))
		_happy_bounce = 1.0
		_emote_type = "happy"
		_emote_timer = 1.15
		_spawn_micro_bubble()
		_spawn_micro_bubble()
		_target_bubble = null
		_idle_state = "wander"
		_pick_new_wander_target()
		return {"dir": Vector2(-to_bubble.x, -absf(to_bubble.y) * 0.5).normalized(), "speed": species.swim_speed * 0.9}

	return {"dir": to_bubble.normalized(), "speed": species.swim_speed * 1.24}


func _step_playful_twirl(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	_twirl_angle += delta * 3.4 * _twirl_dir
	if randf() < delta * 3.2:
		_spawn_micro_bubble()
	if _idle_activity_timer <= 0.0:
		_idle_state = "wander"
		_emote_type = "happy"
		_emote_timer = 0.85
		_pick_new_wander_target()
	var dir := Vector2(cos(_twirl_angle), sin(_twirl_angle))
	return {"dir": dir, "speed": species.swim_speed * 1.28}


func _step_rest_hover(delta: float) -> Dictionary:
	_idle_activity_timer -= delta
	if _idle_activity_timer <= 0.0:
		_idle_state = "wander"
		_pick_new_wander_target()
	var bob_dir := Vector2(_facing_x * 0.35, sin(_breath_phase * 1.3) * 0.65).normalized()
	return {"dir": bob_dir, "speed": species.swim_speed * 0.22}


func _find_playful_bubble() -> Node2D:
	var best: Node2D = null
	var best_dist: float = 540.0
	for node: Node in get_tree().get_nodes_in_group("bubble_drops"):
		if not (node is Node2D):
			continue
		if bool(node.get("_is_collected")):
			continue
		var d: float = global_position.distance_to((node as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = node as Node2D
	return best


func _get_tank_ref() -> Node:
	if not is_instance_valid(_tank_ref):
		var tree: SceneTree = get_tree()
		_tank_ref = tree.get_first_node_in_group("tank_controller") if tree else null
	return _tank_ref


func _pick_decor_to_inspect(peers: Array[Node] = []) -> Dictionary:
	var tank: Node = _get_tank_ref()
	if tank == null or not tank.has_method("get_decor_inspection_points"):
		return {}
	var pts: Array = tank.call("get_decor_inspection_points")
	if pts.is_empty():
		return {}
	# Prefer decors nobody else is currently inspecting so fish spread naturally across your reef!
	var busy_ids: Dictionary = {}
	for node: Node in peers:
		if node != self and is_instance_valid(node) and str(node.get("_idle_state")) == "inspect_decor":
			var did: String = str(node.get("_inspect_decor_id"))
			if did != "":
				busy_ids[did] = true
	var free_pts: Array[Dictionary] = []
	for p: Variant in pts:
		if p is Dictionary and not busy_ids.has(str((p as Dictionary).get("id", ""))):
			free_pts.append(p as Dictionary)
	if not free_pts.is_empty():
		return free_pts[randi() % free_pts.size()]
	return pts[randi() % pts.size()] as Dictionary


func _spawn_micro_bubble() -> void:
	var s: float = _get_total_scale()
	_micro_bubbles.append({
		"offset": Vector2(22.0 * signf(_facing_x) * s + randf_range(-4.0, 4.0), -6.0 * s),
		"vy": randf_range(-34.0, -52.0),
		"vx": randf_range(-8.0, 8.0),
		"r": randf_range(2.2, 4.2) * clampf(s, 0.75, 1.25),
		"alpha": 0.78,
	})


func _spawn_burst_bubble() -> void:
	var s: float = _get_total_scale()
	var back_x: float = -signf(_facing_x if absf(_facing_x) > 0.1 else 1.0)
	_micro_bubbles.append({
		"offset": Vector2(back_x * 28.0 * s + randf_range(-5.0, 5.0), randf_range(-9.0, 9.0) * s),
		"vy": randf_range(-24.0, -40.0),
		"vx": back_x * randf_range(26.0, 48.0),
		"r": randf_range(2.4, 4.6) * clampf(s, 0.65, 1.1),
		"alpha": 0.86,
	})


func _has_growing_fish_in_tank(peers: Array[Node]) -> bool:
	for node: Node in peers:
		if node == self or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		if int(node.get("growth_stage")) < 2:
			return true
	return false


func _update_idle_cosmetics(delta: float) -> void:
	# Natural eyelid blink timer
	if _blink_duration > 0.0:
		_blink_duration = maxf(0.0, _blink_duration - delta)
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_duration = 0.14
			_blink_timer = randf_range(3.0, 6.8)

	# Occasional gentle exhale micro-bubble while calm
	if not _in_combat:
		_exhale_timer -= delta
		if _exhale_timer <= 0.0:
			_exhale_timer = randf_range(3.5, 7.2)
			_spawn_micro_bubble()

	# Emote timer decay
	if _emote_timer > 0.0:
		_emote_timer = maxf(0.0, _emote_timer - delta)
		if _emote_timer <= 0.0:
			_emote_type = ""

	# Occasional cozy thought bubbles ("Hungry!", "Love the volcano!", "Ready to fight!", etc.)
	if _in_combat or _is_reviving:
		_thought_timer = 0.0
		_thought_text = ""
	elif _thought_timer > 0.0:
		_thought_timer = maxf(0.0, _thought_timer - delta)
		if _thought_timer <= 0.0:
			_thought_text = ""
	else:
		_thought_cooldown -= delta
		if _thought_cooldown <= 0.0:
			_thought_cooldown = randf_range(26.0, 48.0)
			_try_show_thought(_pick_thought_text(), THOUGHT_GLOBAL_COOLDOWN_MSEC, true)

	# Update tiny decorative rising air bubbles
	for i: int in range(_micro_bubbles.size() - 1, -1, -1):
		var mb: Dictionary = _micro_bubbles[i]
		var off: Vector2 = mb["offset"] as Vector2
		off += Vector2(float(mb["vx"]) * delta, float(mb["vy"]) * delta)
		mb["offset"] = off
		mb["alpha"] = float(mb["alpha"]) - delta * 0.65
		if float(mb["alpha"]) <= 0.0:
			_micro_bubbles.remove_at(i)


func _find_nearest_food() -> Node2D:
	var best: Node2D = null
	var stage_range_mult: float = 1.60 if growth_stage == 0 else (1.32 if growth_stage == 1 else (1.25 if hunger < 0.5 else 0.90))
	if current_hp < max_hp:
		stage_range_mult = maxf(stage_range_mult, 1.55)
	var max_dist: float = FOOD_DETECT_RADIUS * stage_range_mult
	var best_dist_sq: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group("food_flakes"):
		if not (node is Node2D):
			continue
		if node.get("is_eaten"):
			continue
		var d_sq: float = global_position.distance_squared_to((node as Node2D).global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = node as Node2D
	return best


func _eat_food_flake(flake: Node2D) -> void:
	var flake_pos: Vector2 = flake.global_position
	var bubble_to_pop: Node2D = null
	if flake.has_method("get_riding_bubble"):
		bubble_to_pop = flake.call("get_riding_bubble") as Node2D

	if flake.has_method("consume"):
		flake.call("consume")

	# If the flake was riding on (or right against) a coin/pearl bubble, pop that bubble too!
	if bubble_to_pop == null:
		for node: Node in get_tree().get_nodes_in_group("bubble_drops"):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			if node.has_method("is_collected") and bool(node.call("is_collected")):
				continue
			var b: Node2D = node as Node2D
			var br: float = float(b.call("get_visual_radius")) if b.has_method("get_visual_radius") else 34.0
			if b.global_position.distance_to(flake_pos) <= br + 24.0:
				bubble_to_pop = b
				break

	if is_instance_valid(bubble_to_pop) and bubble_to_pop.has_method("collect"):
		var b_pos: Vector2 = bubble_to_pop.global_position
		bubble_to_pop.call("collect")
		var tank: Node = _get_tank_ref()
		if tank != null and tank.has_method("spawn_fish_play_ripple"):
			tank.call("spawn_fish_play_ripple", b_pos, Color(1.0, 0.92, 0.56, 0.82))

	var old_stage: int = growth_stage
	var updated: Dictionary = GameState.record_fish_fed(fish_uid)
	if not updated.is_empty():
		growth_stage = clampi(int(updated.get("stage", growth_stage)), 0, 2)
		xp = int(updated.get("xp", xp + 1))
		hunger = float(updated.get("hunger", 1.0))
		var new_bond: int = clampi(int(updated.get("bond_xp", bond_xp)), 0, GameState.MAX_BOND_XP)
		var bond_lvl_up: bool = GameState.get_bond_level(new_bond) > GameState.get_bond_level(bond_xp)
		bond_xp = new_bond
		if bond_lvl_up:
			_recalculate_combat_stats(true)
	else:
		hunger = clampf(hunger + 0.35, 0.0, 1.0)

	_happy_bounce = 1.0

	# Eating food while injured (e.g. after a boss fight) heals a healthy chunk & triples regen briefly!
	if current_hp < max_hp:
		var food_heal: int = maxi(8, int(round(float(max_hp) * 0.22)))
		var actual_heal: int = receive_ally_heal(food_heal)
		_food_heal_boost_timer = 3.5
		if actual_heal > 0:
			ally_healed.emit(actual_heal, global_position, global_position)

	var grew_up: bool = growth_stage > old_stage
	if grew_up:
		_growth_ring_alpha = 1.0
		_recalculate_combat_stats(true)
		if growth_stage >= 2:
			_try_show_thought("Ready to fight!", 12000, false)
	ate_food.emit(fish_uid, growth_stage, grew_up)


func _try_show_thought(text: String, min_global_gap_msec: int = THOUGHT_GLOBAL_COOLDOWN_MSEC, respect_interaction_gap: bool = true) -> bool:
	if text == "" or _in_combat or _is_dead or _is_reviving:
		return false
	var now: int = Time.get_ticks_msec()
	if now - _last_global_thought_msec < min_global_gap_msec:
		return false
	if respect_interaction_gap and (now - _last_social_pair_msec < INTERACTION_THOUGHT_GAP_MSEC):
		return false
	_last_global_thought_msec = now
	_thought_text = text
	_thought_timer = THOUGHT_DURATION
	queue_redraw()
	return true


func _pick_thought_text() -> String:
	var pool: Array[String] = []
	if _idle_state in ["play_chaser", "play_runner"]:
		pool.append("Catch me!" if _idle_state == "play_runner" else "Tag, you're it!")
		pool.append("Zoomies!")
	elif _idle_state == "greet_partner":
		pool.append("Besties!")
	elif _idle_state == "sync_dance":
		pool.append("Let's dance!")
	elif _idle_state == "surface_skim":
		pool.append("Splash!")
	if hunger < 0.45:
		pool.append("Hungry!")
		pool.append("Hungry!")
		pool.append("Snack time?")
	if _idle_state == "ride_volcano" or GameState.has_bubble_volcano():
		pool.append("Love the volcano!")
		if _idle_state == "ride_volcano":
			pool.append("Love the volcano!")
			pool.append("Wheee bubbles!")
	if growth_stage >= 2 or charm_id != "" or is_shiny_mastered():
		pool.append("Ready to fight!")
		pool.append("Ready to fight!")
		pool.append("Feeling strong!")
	if _idle_state == "inspect_decor":
		pool.append("So cozy!")
		pool.append("Nice reef!")
	if is_shiny:
		pool.append("Rainbow!")
		pool.append("Sparkly!")
	if GameState.night_glow >= 0.45:
		pool.append("So glowy!")
		pool.append("Starry reef!")
	if growth_stage == 0:
		pool.append("Wanna grow!")
		pool.append("Zoomies!")
	if pool.is_empty():
		pool.append("Blub blub!")
		pool.append("So cozy!")
		pool.append("Pop bubbles!")
	return pool[randi() % pool.size()]


func _find_active_boss() -> Node2D:
	for node: Node in get_tree().get_nodes_in_group("boss_enemies"):
		if node is Node2D and node.has_method("is_alive") and bool(node.call("is_alive")):
			return node as Node2D
	return null


func _get_boss_attack_slot(boss_center: Vector2, is_floor_boss: bool) -> Vector2:
	# Floor bosses are surrounded from above; swimming bosses are surrounded in a full 360° ring
	var raw_h: int = absi(fish_uid.hash())
	var h: float = float(raw_h % 1000) / 999.0
	var angle: float = lerpf(-PI * 0.88, -PI * 0.12, h) if is_floor_boss else (h * TAU)
	var radius: float = 135.0 + float(int(floor(float(raw_h) / 7.0)) % 48)
	return boss_center + Vector2(cos(angle) * radius, sin(angle) * radius)


func _count_living_species(species_id: String, peers: Array[Node] = []) -> int:
	var list: Array[Node] = peers if not peers.is_empty() else get_tree().get_nodes_in_group("reef_fish")
	var count: int = 0
	for node: Node in list:
		if not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var other_sp: FishSpecies = node.get("species") as FishSpecies
		if other_sp != null and other_sp.id == species_id:
			count += 1
	return count


func _find_most_injured_ally(peers: Array[Node] = []) -> Node2D:
	var list: Array[Node] = peers if not peers.is_empty() else get_tree().get_nodes_in_group("reef_fish")
	var best: Node2D = null
	var lowest_ratio: float = 0.999
	for node: Node in list:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var hp_cur: int = int(node.get("current_hp"))
		var hp_max: int = maxi(1, int(node.get("max_hp")))
		if hp_cur >= hp_max:
			continue
		var ratio: float = float(hp_cur) / float(hp_max)
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			best = node as Node2D
	return best


func _trigger_radiant_party_heal(peers: Array[Node] = []) -> void:
	var list: Array[Node] = peers if not peers.is_empty() else get_tree().get_nodes_in_group("reef_fish")
	var heal_amt: int = 14 if growth_stage >= 2 else 8
	var healed_any: bool = false
	for node: Node in list:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		if node.has_method("receive_ally_heal"):
			var actual: int = int(node.call("receive_ally_heal", heal_amt))
			if actual > 0:
				healed_any = true
				ally_healed.emit(actual, (node as Node2D).global_position, global_position)
	if healed_any:
		_heal_pulse_alpha = 1.0
		_happy_bounce = maxf(_happy_bounce, 0.55)


func _trigger_crystal_rebirth_heal(peers: Array[Node] = []) -> void:
	## Crystal Axolotl: pulses an 8% Max HP healing wave to every living ally every 2.4s!
	var list: Array[Node] = peers if not peers.is_empty() else get_tree().get_nodes_in_group("reef_fish")
	var healed_any: bool = false
	for node: Node in list:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		if node.has_method("receive_ally_heal"):
			var ally_max: int = maxi(25, int(node.get("max_hp")))
			var heal_amt: int = maxi(12, int(round(float(ally_max) * 0.08)))
			var actual: int = int(node.call("receive_ally_heal", heal_amt))
			if actual > 0:
				healed_any = true
				ally_healed.emit(actual, (node as Node2D).global_position, global_position)
	if healed_any:
		_heal_pulse_alpha = 1.0
		_happy_bounce = maxf(_happy_bounce, 0.65)


func _find_unshielded_lowest_hp_ally(peers: Array[Node] = []) -> Node2D:
	var list: Array[Node] = peers if not peers.is_empty() else get_tree().get_nodes_in_group("reef_fish")
	var best: Node2D = null
	var lowest_ratio: float = 2.0
	for node: Node in list:
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		if bool(node.get("_bubble_shield_active")):
			continue
		var hp_cur: int = int(node.get("current_hp"))
		var hp_max: int = maxi(1, int(node.get("max_hp")))
		var ratio: float = float(hp_cur) / float(hp_max)
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			best = node as Node2D
	return best


func _attack_boss(boss: Node2D, boss_center: Vector2, peers: Array[Node] = []) -> void:
	_attack_strike_count += 1
	var effective_atk: int = atk
	if species != null and species.id == "neon_tetra" and _frenzy_active:
		effective_atk = int(round(float(effective_atk) * 1.25))
	if species != null and species.id == "mandarin_dragonet" and GameState.night_glow >= 0.2:
		effective_atk = int(round(float(effective_atk) * 1.35))
	if quirk_id == "night_owl" and GameState.night_glow >= 0.2:
		effective_atk = int(round(float(effective_atk) * 1.20))
	if _count_living_species("angelfish", peers) >= 1:
		effective_atk = int(round(float(effective_atk) * 1.15))
	if _count_living_species("arowana", peers) >= 1:
		effective_atk = int(round(float(effective_atk) * 1.25))
		var b_max: int = maxi(1, int(boss.get("max_hp")))
		var b_cur: int = int(boss.get("current_hp"))
		if float(b_cur) <= float(b_max) * 0.25:
			effective_atk = int(round(float(effective_atk) * 1.50))
	if _surge_buff_timer > 0.0:
		effective_atk = int(round(float(effective_atk) * 1.20))

	# Electric Eel Chain Shock: every 3rd hit deals 1.8x lightning burst & delays boss attack
	var is_chain_shock: bool = species != null and species.id == "electric_eel" and _attack_strike_count % 3 == 0
	if is_chain_shock:
		effective_atk = int(round(float(effective_atk) * 1.8))
		if boss.has_method("apply_shock_delay"):
			boss.call("apply_shock_delay", 0.65)

	# Astral Oarfish Astral Tide: every 3rd hit calls down a 2.2x Astral Meteor & heals all living allies for 5% Max HP!
	var is_astral_meteor: bool = species != null and species.id == "oarfish" and _attack_strike_count % 3 == 0
	if is_astral_meteor:
		effective_atk = int(round(float(effective_atk) * 2.2))

	# Lantern Anglerfish Hypnotic Lure (+20%) + equipped Reef Charm + Quirk Crit Chance
	var crit_chance: float = (0.20 if _count_living_species("anglerfish", peers) >= 1 else 0.0) + _cached_charm_crit + _cached_quirk_crit
	var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
	if is_crit:
		effective_atk *= 2

	var dealt: int = 0
	if boss.has_method("take_damage"):
		dealt = int(boss.call("take_damage", effective_atk, global_position))
	if dealt > 0:
		var sp_id: String = species.id if species != null else "guppy"
		if is_chain_shock or sp_id == "electric_eel":
			combat_vfx_requested.emit("lightning_bolt", global_position, boss_center, Color(0.42, 0.96, 1.0, 1.0))
		elif sp_id == "lionfish":
			combat_vfx_requested.emit("venom_dart", global_position, boss_center, Color(0.84, 0.36, 1.0, 1.0))
		elif sp_id in ["anglerfish", "sea_dragon", "mandarin_dragonet", "butterflyfish", "angelfish", "betta", "oarfish", "axolotl", "arowana"]:
			var orb_col: Color
			if sp_id == "arowana":
				orb_col = Color(1.0, 0.86, 0.24, 1.0)
			elif sp_id == "axolotl":
				orb_col = Color(1.0, 0.54, 0.82, 1.0)
			elif sp_id == "oarfish":
				orb_col = Color(1.0, 0.42, 0.56, 1.0) if is_astral_meteor else Color(0.78, 0.94, 1.0, 1.0)
			elif sp_id == "betta":
				orb_col = Color(1.0, 0.36, 0.58, 1.0)
			elif sp_id in ["anglerfish", "angelfish"]:
				orb_col = Color(1.0, 0.92, 0.42, 1.0)
			elif sp_id == "sea_dragon":
				orb_col = Color(0.46, 0.96, 1.0, 1.0)
			else:
				orb_col = Color(1.0, 0.56, 0.88, 1.0)
			combat_vfx_requested.emit("energy_orb", global_position, boss_center, orb_col)
		else:
			var slash_col: Color = Color(1.0, 0.92, 0.34, 1.0) if is_crit else Color(0.68, 0.98, 1.0, 1.0)
			combat_vfx_requested.emit("water_slash", global_position, boss_center, slash_col)
	if is_astral_meteor and dealt > 0:
		for node: Node in peers:
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			if node.has_method("is_alive") and not bool(node.call("is_alive")):
				continue
			if node.has_method("receive_ally_heal"):
				var ally_max: int = maxi(20, int(node.get("max_hp")))
				var a_heal: int = maxi(10, int(round(float(ally_max) * 0.05)))
				var actual_h: int = int(node.call("receive_ally_heal", a_heal))
				if actual_h > 0:
					ally_healed.emit(actual_h, (node as Node2D).global_position, global_position)
	if is_crit and dealt > 0:
		critical_hit.emit(dealt, boss_center + Vector2(randf_range(-38.0, 38.0), -52.0))

	# Equipped Reef Charm on-hit effects (Venom DoT, Stun, Armor Break)
	if _cached_charm_venom > 0.0 and boss.has_method("apply_venom"):
		boss.call("apply_venom", maxi(4, int(round(float(atk) * _cached_charm_venom))))
	if _cached_charm_stun > 0.0 and randf() < _cached_charm_stun and boss.has_method("apply_stun"):
		boss.call("apply_stun", 0.9)
	if _cached_charm_armor_break and boss.has_method("apply_armor_break"):
		boss.call("apply_armor_break", 4.0)

	if species != null:
		match species.id:
			"clownfish":
				if _attack_strike_count % 2 == 0:
					var injured: Node2D = _find_most_injured_ally(peers)
					if injured != null and injured.has_method("receive_ally_heal"):
						var heal_amt: int = 10 if growth_stage >= 2 else 6
						var actual: int = int(injured.call("receive_ally_heal", heal_amt))
						if actual > 0:
							ally_healed.emit(actual, injured.global_position, global_position)
			"blue_tang":
				if randf() < 0.28 and boss.has_method("apply_stun"):
					boss.call("apply_stun", 1.5)
			"seahorse":
				if _attack_strike_count % 3 == 0:
					var ally: Node2D = _find_unshielded_lowest_hp_ally(peers)
					if ally != null and ally.has_method("apply_bubble_shield"):
						ally.call("apply_bubble_shield")
						combat_vfx_requested.emit("shield_arc", global_position, ally.global_position, Color(0.52, 0.96, 1.0, 1.0))
			"lionfish":
				if boss.has_method("apply_venom"):
					var venom_tick: int = maxi(6, int(round(float(atk) * 0.34)))
					boss.call("apply_venom", venom_tick)
			"moorish_idol":
				if boss.has_method("apply_armor_break"):
					boss.call("apply_armor_break", 4.0)

	_happy_bounce = 0.85
	# Crisp melee lunge kick toward boss then snappy spring rebound for tactile hit weight
	var to_b: Vector2 = (boss_center - global_position).normalized()
	global_position += to_b * 18.0
	_velocity = -to_b * (species.swim_speed * 1.12)
	_facing_x = 1.0 if boss_center.x >= global_position.x else -1.0


func take_boss_damage(raw_atk: int, from_pos: Vector2) -> void:
	if _is_dead or _is_reviving or _rush_active:
		return
	# Active Rally Dodge Evasive Dash i-frame window!
	if _rally_evade_timer > 0.0:
		var ev_r: Vector2 = (global_position - from_pos).normalized()
		if ev_r.length_squared() < 0.01:
			ev_r = Vector2(0.0, -1.0)
		_velocity = ev_r * 310.0
		_happy_bounce = 0.75
		rally_dodged.emit(global_position + Vector2(0.0, -30.0))
		return
	# Imperial Crown Betta Aura: +15% Squad Dodge & +20% Squad DEF!
	var has_betta_aura: bool = _count_living_species("betta") >= 1
	var dodge_chance: float = _cached_charm_dodge + _cached_quirk_dodge + (0.15 if has_betta_aura else 0.0)
	if dodge_chance > 0.0 and randf() < dodge_chance:
		var ev_dir: Vector2 = (global_position - from_pos).normalized()
		if ev_dir.length_squared() < 0.01:
			ev_dir = Vector2(0.0, -1.0)
		_velocity = ev_dir * 260.0
		_happy_bounce = 0.65
		dodged.emit(global_position + Vector2(0.0, -28.0))
		return
	var eff_def: int = int(round(float(def) * 1.20)) if has_betta_aura else def
	var dmg: int = maxi(1, raw_atk - eff_def)
	if _bubble_shield_active:
		_bubble_shield_active = false
		dmg = maxi(1, int(round(float(dmg) * 0.5)))
	current_hp = maxi(0, current_hp - dmg)
	_hit_flash = 1.0
	var knock_dir: Vector2 = (global_position - from_pos).normalized()
	if knock_dir.length_squared() < 0.01:
		knock_dir = Vector2(0.0, -1.0)
	_velocity = knock_dir * 210.0
	took_damage.emit(dmg, global_position + Vector2(0.0, -24.0))

	# Spiky Pufferfish (35%) & Magma Core Amulet Reef Charm Thorns Counter
	var thorns_pct: float = (0.35 if (species != null and species.id == "pufferfish") else 0.0) + _cached_charm_thorns
	if thorns_pct > 0.0:
		var boss: Node2D = _find_active_boss()
		if boss != null and boss.has_method("take_raw_damage"):
			var reflect_dmg: int = maxi(3, int(round(float(dmg) * thorns_pct)))
			boss.call("take_raw_damage", reflect_dmg)
			thorns_reflected.emit(reflect_dmg, global_position + Vector2(0.0, -44.0))

	if current_hp <= 0:
		# Fully trained Mastered Shiny fish can NEVER be lost in boss fights — they revive automatically!
		if is_shiny_mastered():
			_start_shiny_revive()
			return
		var tank: Node = _get_tank_ref()
		if tank != null and tank.has_method("try_consume_phoenix_revive") and bool(tank.call("try_consume_phoenix_revive")):
			current_hp = maxi(1, int(round(float(max_hp) * 0.6)))
			_growth_ring_alpha = 1.0
			_happy_bounce = 1.0
			revived_by_phoenix.emit(nickname, global_position)
			return
		_die_in_battle()


func _start_shiny_revive() -> void:
	if _is_reviving or _is_dead:
		return
	_is_reviving = true
	_in_combat = false
	_bubble_shield_active = false
	_revive_timer = SHINY_REVIVE_DURATION
	current_hp = 0
	remove_from_group("reef_fish")
	shiny_downed.emit(nickname, global_position)
	queue_redraw()


func _complete_shiny_revive() -> void:
	if not _is_reviving or _is_dead:
		return
	_is_reviving = false
	_revive_timer = 0.0
	current_hp = max_hp
	_growth_ring_alpha = 1.0
	_happy_bounce = 1.0
	_hit_flash = 0.0
	if not is_in_group("reef_fish"):
		add_to_group("reef_fish")
	shiny_revived.emit(nickname, global_position)
	queue_redraw()


func _die_in_battle() -> void:
	if _is_dead:
		return
	_is_dead = true
	_in_combat = false
	remove_from_group("reef_fish")
	GameState.remove_fish(fish_uid)
	died.emit(fish_uid, nickname, global_position)

	# Flip upside down and drift away permanently
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "rotation", PI, 0.35)
	tween.tween_property(self, "position:y", position.y - 75.0, 0.75)
	tween.tween_property(self, "modulate:a", 0.0, 0.75)
	tween.chain().tween_callback(queue_free)


func _compute_separation_force(peers: Array[Node]) -> Vector2:
	var my_r: float = get_personal_radius()
	var sep_sum: Vector2 = Vector2.ZERO

	for node: Node in peers:
		if node == self or not (node is Node2D):
			continue
		var other_r: float = float(node.call("get_personal_radius")) if node.has_method("get_personal_radius") else 42.0
		var comfort_dist: float = (my_r + other_r) * SEPARATION_FACTOR
		var diff: Vector2 = global_position - (node as Node2D).global_position
		var dist_sq: float = diff.length_squared()
		if dist_sq < 1.0:
			var angle: float = float((get_instance_id() - node.get_instance_id()) % 360) * 0.0174533
			sep_sum += Vector2(cos(angle), sin(angle)) * 2.5
		elif dist_sq < comfort_dist * comfort_dist:
			var dist: float = sqrt(dist_sq)
			var strength: float = pow((comfort_dist - dist) / comfort_dist, 1.3) * 2.4
			sep_sum += (diff / dist) * strength

	return sep_sum


func _resolve_direct_overlap(delta: float, peers: Array[Node]) -> void:
	## Smoothly pushes overlapping fish apart so two fish never stack on the exact same pixel.
	var my_r: float = get_personal_radius()
	var push: Vector2 = Vector2.ZERO

	for node: Node in peers:
		if node == self or not (node is Node2D):
			continue
		var other_r: float = float(node.call("get_personal_radius")) if node.has_method("get_personal_radius") else 42.0
		var min_dist: float = (my_r + other_r) * MIN_OVERLAP_FACTOR
		var diff: Vector2 = global_position - (node as Node2D).global_position
		var dist_sq: float = diff.length_squared()
		if dist_sq < min_dist * min_dist:
			var dist: float = sqrt(dist_sq)
			var dir: Vector2
			if dist < 0.5:
				var angle: float = float((get_instance_id() - node.get_instance_id()) % 360) * 0.0174533
				dir = Vector2(cos(angle), sin(angle))
			else:
				dir = diff / dist
			push += dir * (min_dist - dist) * 0.5

	if push.length_squared() > 0.01:
		global_position += push * clampf(delta * 10.0, 0.15, 0.65)


func _compute_schooling_force(peers: Array[Node]) -> Vector2:
	if species == null or species.schooling_weight <= 0.01:
		return Vector2.ZERO
	var my_r: float = get_personal_radius()
	var cohesion_sum: Vector2 = Vector2.ZERO
	var align_sum: Vector2 = Vector2.ZERO
	var cohesion_count: int = 0
	var align_count: int = 0
	var school_r_sq: float = SCHOOL_RADIUS * SCHOOL_RADIUS

	for node: Node in peers:
		if node == self or not (node is Node2D):
			continue
		var other_species: FishSpecies = node.get("species") as FishSpecies
		if other_species == null or other_species.id != species.id:
			continue
		var other_pos: Vector2 = (node as Node2D).global_position
		var dist_sq: float = global_position.distance_squared_to(other_pos)
		if dist_sq >= school_r_sq:
			continue
		var other_r: float = float(node.call("get_personal_radius")) if node.has_method("get_personal_radius") else 42.0
		var comfort_dist: float = (my_r + other_r) * SEPARATION_FACTOR
		var coh_min: float = comfort_dist * 1.15
		if dist_sq > coh_min * coh_min:
			cohesion_sum += other_pos
			cohesion_count += 1
		var align_min: float = comfort_dist * 0.9
		if dist_sq > align_min * align_min:
			var other_vel: Variant = node.get("_velocity")
			if other_vel is Vector2:
				align_sum += other_vel
				align_count += 1

	var force: Vector2 = Vector2.ZERO
	if cohesion_count > 0:
		var center: Vector2 = cohesion_sum / float(cohesion_count)
		force += (center - global_position).normalized() * 0.65
	if align_count > 0 and align_sum.length_squared() > 1.0:
		force += align_sum.normalized() * 0.55
	return force


func _compute_boundary_force(extra_depth: float = 0.0) -> Vector2:
	var margin_x: float = 95.0
	var margin_y: float = 85.0
	var bottom_limit: float = swim_bounds.end.y + extra_depth
	var force: Vector2 = Vector2.ZERO

	if global_position.x < swim_bounds.position.x + margin_x:
		force.x += (swim_bounds.position.x + margin_x - global_position.x) / margin_x
	elif global_position.x > swim_bounds.end.x - margin_x:
		force.x -= (global_position.x - (swim_bounds.end.x - margin_x)) / margin_x

	if global_position.y < swim_bounds.position.y + margin_y:
		force.y += (swim_bounds.position.y + margin_y - global_position.y) / margin_y
	elif global_position.y > bottom_limit - margin_y:
		force.y -= (global_position.y - (bottom_limit - margin_y)) / margin_y

	return force


func _pick_new_wander_target() -> void:
	var min_y: float = swim_bounds.position.y + swim_bounds.size.y * (species.preferred_depth_min if species else 0.2)
	var max_y: float = swim_bounds.position.y + swim_bounds.size.y * (species.preferred_depth_max if species else 0.75)
	var best_candidate: Vector2 = Vector2(
		randf_range(swim_bounds.position.x + 60.0, swim_bounds.end.x - 60.0),
		randf_range(min_y, max_y)
	)
	var best_clearance: float = -1.0
	var tree: SceneTree = get_tree()
	var peers: Array[Node] = tree.get_nodes_in_group("reef_fish") if tree else []

	for _attempt: int in range(6):
		var candidate := Vector2(
			randf_range(swim_bounds.position.x + 60.0, swim_bounds.end.x - 60.0),
			randf_range(min_y, max_y)
		)
		var nearest: float = 99999.0
		for peer: Node in peers:
			if peer == self or not (peer is Node2D):
				continue
			nearest = minf(nearest, candidate.distance_to((peer as Node2D).global_position))
		if nearest > best_clearance:
			best_clearance = nearest
			best_candidate = candidate
			if best_clearance >= 220.0:
				break

	_wander_target = best_candidate
	_wander_timer = randf_range(2.2, 5.4)


func _get_crown_head_offset() -> Vector2:
	return _crown_head_offset


func _get_total_scale() -> float:
	var base: float = species.base_scale if species else 1.0
	var stage_s: float = STAGE_SCALES[clampi(growth_stage, 0, STAGE_SCALES.size() - 1)]
	var bounce_s: float = 1.0 + sin(_happy_bounce * PI) * 0.22
	return base * stage_s * bounce_s


func _draw() -> void:
	if species == null:
		return

	var s: float = _get_total_scale()
	var fx: float = _visual_flip_x
	if absf(fx) < 0.14:
		fx = 0.14 * (1.0 if fx >= 0.0 else -1.0)
	var wag: float = sin(_swim_phase) * (6.0 if _idle_state == "rest_hover" else 9.0) * s
	var breathe_y: float = sin(_breath_phase) * 2.4 * s
	var breathe_scale: float = 1.0 + sin(_breath_phase * 1.2) * 0.028

	# Tiny decorative exhaled micro-bubbles
	for mb: Dictionary in _micro_bubbles:
		var mb_pos: Vector2 = mb["offset"] as Vector2
		var mb_r: float = float(mb["r"])
		var mb_a: float = clampf(float(mb["alpha"]), 0.0, 1.0)
		draw_circle(mb_pos, mb_r, Color(0.86, 0.98, 1.0, mb_a * 0.35))
		draw_arc(mb_pos, mb_r, 0.0, TAU, 12, Color(0.95, 1.0, 1.0, mb_a * 0.8), 1.4, true)

	# Zippy slipstream streaks when Fry/Juveniles burst to steal food from adults
	if _food_burst_alpha > 0.06 and not _is_dead:
		var back_dir: float = -signf(fx)
		var stream_col := Color(0.82, 0.98, 1.0, 0.65 * _food_burst_alpha)
		for row_i: int in range(3):
			var y_off: float = (float(row_i) - 1.0) * 11.0 * s
			var len_s: float = (26.0 if row_i == 1 else 18.0) * s * (0.75 + 0.25 * sin(_swim_phase + float(row_i)))
			var start_p := Vector2(back_dir * (30.0 + float(row_i % 2) * 6.0) * s, y_off)
			var end_p := start_p + Vector2(back_dir * len_s, 0.0)
			draw_line(start_p, end_p, stream_col, (2.6 if row_i == 1 else 1.8) * clampf(s, 0.7, 1.15), true)

	# Bioluminescent night glow aura behind body (especially radiant on Neon Tetras, Angelfish, & Shiny fish!)
	var ng: float = GameState.night_glow
	if ng > 0.04 and not _is_dead:
		var pulse_n: float = 1.0 + sin(_breath_phase * 1.9) * 0.08
		match species.id:
			"neon_tetra":
				draw_circle(Vector2.ZERO, 38.0 * s * pulse_n, Color(0.18, 0.96, 1.0, 0.28 * ng))
				draw_circle(Vector2.ZERO, 24.0 * s * pulse_n, Color(0.55, 1.0, 1.0, 0.24 * ng))
			"angelfish", "sea_dragon":
				draw_circle(Vector2.ZERO, 46.0 * s * pulse_n, Color(1.0, 0.9, 0.44, 0.25 * ng))
			"betta":
				draw_circle(Vector2.ZERO, 44.0 * s * pulse_n, Color(1.0, 0.36, 0.64, 0.26 * ng))
			"oarfish":
				draw_circle(Vector2.ZERO, 48.0 * s * pulse_n, Color(0.84, 0.94, 1.0, 0.28 * ng))
			"axolotl":
				draw_circle(Vector2.ZERO, 44.0 * s * pulse_n, Color(1.0, 0.58, 0.86, 0.28 * ng))
			"arowana":
				draw_circle(Vector2.ZERO, 50.0 * s * pulse_n, Color(1.0, 0.86, 0.30, 0.30 * ng))
			"blue_tang", "manta_ray", "electric_eel":
				draw_circle(Vector2.ZERO, 40.0 * s * pulse_n, Color(0.24, 0.84, 1.0, 0.26 * ng))
			"lionfish":
				draw_circle(Vector2.ZERO, 42.0 * s * pulse_n, Color(0.98, 0.34, 0.68, 0.24 * ng))
			"mandarin_dragonet":
				draw_circle(Vector2.ZERO, 40.0 * s * pulse_n, Color(0.24, 0.98, 0.82, 0.3 * ng))
			"anglerfish":
				draw_circle(Vector2(28.0 * fx * s, -22.0 * s), 34.0 * s * pulse_n, Color(1.0, 0.96, 0.56, 0.34 * ng))
			"seahorse":
				draw_circle(Vector2.ZERO, 34.0 * s * pulse_n, Color(0.58, 0.96, 1.0, 0.22 * ng))
			"pufferfish":
				draw_circle(Vector2.ZERO, 36.0 * s * pulse_n, Color(1.0, 0.82, 0.34, 0.22 * ng))
			"sunfish":
				draw_circle(Vector2.ZERO, 48.0 * s * pulse_n, Color(0.82, 0.92, 1.0, 0.2 * ng))
			"clownfish":
				draw_circle(Vector2.ZERO, 34.0 * s * pulse_n, Color(1.0, 0.66, 0.34, 0.18 * ng))
			"koi", "moorish_idol":
				draw_circle(Vector2.ZERO, 40.0 * s * pulse_n, Color(1.0, 0.92, 0.68, 0.2 * ng))
			_:
				draw_circle(Vector2.ZERO, 32.0 * s * pulse_n, Color(1.0, 0.76, 0.38, 0.18 * ng))

	# Selection halo ring when inspected
	if _is_selected and not _is_dead:
		var halo_r: float = (42.0 + sin(_breath_phase * 2.4) * 4.0) * s
		draw_circle(Vector2.ZERO, halo_r, Color(0.55, 0.96, 1.0, 0.14))
		draw_arc(Vector2.ZERO, halo_r, 0.0, TAU, 36, Color(1.0, 0.94, 0.56, 0.9), 3.6, true)

	# Growth celebration shimmer ring
	if _growth_ring_alpha > 0.01:
		var ring_r: float = (42.0 + (1.0 - _growth_ring_alpha) * 48.0) * s
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(1.0, 0.95, 0.55, _growth_ring_alpha * 0.85), 5.0, true)

	# Ally heal pulse ring
	if _heal_pulse_alpha > 0.01 and not _is_dead:
		var heal_r: float = (30.0 + (1.0 - _heal_pulse_alpha) * 34.0) * s
		draw_arc(Vector2.ZERO, heal_r, 0.0, TAU, 28, Color(0.42, 0.98, 0.64, _heal_pulse_alpha * 0.85), 3.6, true)

	# Cozy pink petting affection ring
	if _pet_heart_alpha > 0.01 and not _is_dead:
		var pet_r: float = (28.0 + (1.0 - _pet_heart_alpha) * 38.0) * s
		draw_arc(Vector2.ZERO, pet_r, 0.0, TAU, 28, Color(1.0, 0.56, 0.78, _pet_heart_alpha * 0.90), 4.0, true)

	# Active role combat aura cues
	if _in_combat and not _is_dead:
		if has_guardian_taunt():
			# Calico Koi: Golden Guardian Taunt shield aura
			var shield_r: float = (40.0 + sin(_breath_phase * 2.6) * 3.0) * s
			draw_circle(Vector2.ZERO, shield_r, Color(1.0, 0.84, 0.34, 0.12))
			draw_arc(Vector2.ZERO, shield_r, 0.0, TAU, 32, Color(1.0, 0.86, 0.38, 0.52), 2.8, true)
		elif species.id == "angelfish":
			# Golden Angelfish: Luminous Radiant Aura
			var rad_r: float = (46.0 + sin(_breath_phase * 2.2) * 5.0) * s
			draw_circle(Vector2.ZERO, rad_r, Color(1.0, 0.95, 0.58, 0.11))
			draw_arc(Vector2.ZERO, rad_r, 0.0, TAU, 32, Color(1.0, 0.96, 0.64, 0.44), 2.2, true)
		elif _frenzy_active:
			# Sunset Guppy Swarm / Neon Tetra Schooling Frenzy surge
			var frenzy_col: Color = Color(0.32, 0.96, 1.0, 0.48) if species.id == "neon_tetra" else Color(1.0, 0.72, 0.32, 0.46)
			var frenzy_r: float = (32.0 + sin(_breath_phase * 3.6) * 2.5) * s
			draw_arc(Vector2.ZERO, frenzy_r, 0.0, TAU, 24, frenzy_col, 2.2, true)

	# Active Seahorse Bubble Shield dome
	if _bubble_shield_active and not _is_dead:
		var bs_r: float = (40.0 + sin(_breath_phase * 3.0) * 2.5) * s
		draw_circle(Vector2.ZERO, bs_r, Color(0.52, 0.95, 1.0, 0.18))
		draw_arc(Vector2.ZERO, bs_r, 0.0, TAU, 32, Color(0.75, 0.98, 1.0, 0.88), 3.0, true)

	# Active Reef Surge golden battle frenzy ring
	if _surge_buff_timer > 0.0 and not _is_dead and not _is_reviving:
		var sg_r: float = (36.0 + sin(_breath_phase * 5.2) * 3.5) * s
		draw_arc(Vector2.ZERO, sg_r, 0.0, TAU, 28, Color(1.0, 0.78, 0.22, 0.88), 3.4, true)
		draw_arc(Vector2.ZERO, sg_r + 6.0 * s, _swim_phase * 0.5, _swim_phase * 0.5 + PI * 1.2, 20, Color(1.0, 0.52, 0.18, 0.72), 2.4, true)

	# Active Rally Dodge evasive aqua ring
	if _rally_evade_timer > 0.0 and not _is_dead and not _is_reviving:
		var rd_r: float = (34.0 + (0.65 - _rally_evade_timer) * 26.0) * s
		var rd_a: float = clampf(_rally_evade_timer / 0.65, 0.0, 1.0)
		draw_arc(Vector2.ZERO, rd_r, 0.0, TAU, 28, Color(0.32, 0.98, 1.0, 0.92 * rd_a), 3.8, true)

	# Synchronized Reef Rush blazing golden-aqua vortex aura
	if _rush_active and not _is_dead and not _is_reviving:
		var rr_r: float = (42.0 + sin(_breath_phase * 8.0) * 5.0) * s
		draw_circle(Vector2.ZERO, rr_r, Color(0.34, 0.96, 1.0, 0.22))
		draw_arc(Vector2.ZERO, rr_r, _swim_phase * 0.4, _swim_phase * 0.4 + PI * 1.45, 24, Color(1.0, 0.92, 0.34, 0.96), 4.6, true)
		draw_arc(Vector2.ZERO, rr_r + 7.0 * s, -_swim_phase * 0.55, -_swim_phase * 0.55 + PI * 1.2, 22, Color(0.36, 0.96, 1.0, 0.86), 3.2, true)

	if _custom_sprite == null:
		draw_set_transform(Vector2(0.0, breathe_y), 0.0, Vector2(fx * breathe_scale, 1.0 / breathe_scale))
		_draw_fallback_fish(s, wag)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Illustrated golden relic_crown perched jauntily above the head of 3/3/3 Mastered Rainbow fish
	if is_shiny and not _is_dead and is_shiny_mastered() and not _is_reviving:
		if MASTERED_CROWN_TEX != null:
			var head_off: Vector2 = _get_crown_head_offset()
			var crown_pos := Vector2(head_off.x * fx * s, head_off.y * s + breathe_y + sin(_breath_phase * 2.6) * 1.6)
			var crown_rot: float = 0.14 * fx
			var aspect: float = float(MASTERED_CROWN_TEX.get_width()) / maxf(1.0, float(MASTERED_CROWN_TEX.get_height()))
			var draw_h: float = 18.0 * s
			var draw_w: float = draw_h * aspect
			draw_set_transform(crown_pos, crown_rot, Vector2.ONE)
			draw_texture_rect(MASTERED_CROWN_TEX, Rect2(Vector2(-draw_w * 0.5, -draw_h * 0.5), Vector2(draw_w, draw_h)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Mastered Shiny Starlight Revival Bubble while regenerating
	if _is_reviving and not _is_dead:
		var rev_r: float = (44.0 + sin(_breath_phase * 3.4) * 3.0) * s
		var prog: float = clampf(1.0 - (_revive_timer / SHINY_REVIVE_DURATION), 0.0, 1.0)
		draw_circle(Vector2.ZERO, rev_r, Color(1.0, 0.90, 0.42, 0.26))
		draw_arc(Vector2.ZERO, rev_r, 0.0, TAU, 36, Color(1.0, 0.94, 0.64, 0.42), 3.0, true)
		draw_arc(Vector2.ZERO, rev_r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 36, Color(1.0, 0.92, 0.32, 0.98), 5.0, true)

	# Cozy idle reaction emote (hidden while a thought bubble is up so they never overlap)
	if not _is_dead and not _is_reviving and not _in_combat and _thought_timer <= 0.0 and _emote_timer > 0.0 and _emote_type != "":
		_draw_idle_emote(s)

	# Occasional tiny cozy thought bubble ("Hungry!", "Love the volcano!", "Ready to fight!")
	if not _is_dead and not _is_reviving and not _in_combat and _thought_timer > 0.0 and _thought_text != "":
		_draw_thought_bubble(s)

	# Compact combat HP bar shown during boss battles or while healing
	if not _is_dead and not _is_reviving and (_in_combat or current_hp < max_hp):
		var bar_w: float = 54.0 * clampf(s, 0.85, 1.35)
		var bar_h: float = 7.0
		var bar_pos := Vector2(-bar_w * 0.5, -28.0 * s - 12.0)
		var ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var fill_col: Color = Color(0.28, 0.88, 0.44, 0.96) if ratio > 0.5 else (Color(0.98, 0.74, 0.2, 0.96) if ratio > 0.25 else Color(0.96, 0.28, 0.26, 0.98))
		draw_rect(Rect2(bar_pos - Vector2(2, 2), Vector2(bar_w + 4, bar_h + 4)), Color(0.05, 0.12, 0.2, 0.82), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.2, 0.12, 0.15, 0.9), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col, true)


func _draw_fallback_fish(s: float, wag: float) -> void:
	var body_col: Color = (species.body_color * _individual_tint).clamp().lerp(Color(1.0, 0.3, 0.3, 1.0), _hit_flash * 0.65)
	var fin_col: Color = (species.fin_color * _individual_tint).clamp().lerp(Color(1.0, 0.4, 0.4, 1.0), _hit_flash * 0.55)

	# Sweeping translucent fan tail
	var tail := PackedVector2Array([
		Vector2(-18.0 * s, 0.0),
		Vector2(-46.0 * s, -22.0 * s + wag * 0.9),
		Vector2(-52.0 * s, wag * 1.1),
		Vector2(-46.0 * s, 22.0 * s + wag * 0.9),
	])
	draw_colored_polygon(tail, fin_col)

	# Flowing dorsal fin
	var dorsal := PackedVector2Array([
		Vector2(-10.0 * s, -12.0 * s),
		Vector2(-24.0 * s, -26.0 * s + wag * 0.35),
		Vector2(6.0 * s, -14.0 * s),
	])
	draw_colored_polygon(dorsal, fin_col.lightened(0.08))

	# Plump cozy body with soft silhouette outline
	var body := _ellipse_points(Vector2(2.0 * s, 0.0), 26.0 * s, 16.0 * s, 20)
	draw_colored_polygon(body, body_col)
	_draw_closed_outline(body, body_col.darkened(0.45), 2.2 * s)

	# Warm belly highlight
	var belly := _ellipse_points(Vector2(5.0 * s, 4.5 * s), 16.0 * s, 8.0 * s, 14)
	draw_colored_polygon(belly, species.accent_color * Color(1, 1, 1, 0.55))

	# Delicate pectoral fin
	var pec := PackedVector2Array([
		Vector2(4.0 * s, 4.0 * s),
		Vector2(-7.0 * s, 16.0 * s - wag * 0.25),
		Vector2(-11.0 * s, 6.0 * s),
	])
	draw_colored_polygon(pec, fin_col * Color(1, 1, 1, 0.85))

	_draw_cute_eye(Vector2(15.0 * s, -3.5 * s), s)
	_draw_adult_shimmer(s)


func _draw_closed_outline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 3:
		return
	var loop := PackedVector2Array(pts)
	loop.append(pts[0])
	draw_polyline(loop, color, width, true)


func _draw_cute_eye(pos: Vector2, s: float) -> void:
	var eye_scale: float = 1.18 if growth_stage == 0 else 1.0
	if _blink_duration > 0.0:
		# Cozy closed blink arc
		draw_arc(pos + Vector2(0.0, 1.0 * s), 4.2 * s * eye_scale, PI * 1.1, PI * 1.9, 10, Color(0.1, 0.14, 0.22, 0.95), 2.2 * s, true)
	else:
		draw_circle(pos, 5.2 * s * eye_scale, Color(1.0, 1.0, 1.0, 0.96))
		draw_circle(pos + Vector2(1.2 * s, 0.0), 3.1 * s * eye_scale, Color(0.08, 0.12, 0.2, 1.0))
		draw_circle(pos + Vector2(0.2 * s, -1.6 * s), 1.35 * s * eye_scale, Color(1.0, 1.0, 1.0, 1.0))
	# Rosy cozy cheek blush
	draw_circle(pos + Vector2(-2.8 * s, 5.2 * s), 3.0 * s, Color(1.0, 0.56, 0.62, 0.35))


func _draw_idle_emote(s: float) -> void:
	var alpha: float = clampf(_emote_timer * 1.4, 0.0, 1.0)
	var bob: float = sin(_breath_phase * 2.2) * 3.5
	var pos := Vector2(12.0 * signf(_facing_x) * s, -32.0 * s + bob)
	if _emote_type == "curious":
		# Soft thought bubble with cute golden "?" curl
		draw_circle(pos, 11.0, Color(0.98, 0.96, 0.88, alpha * 0.88))
		draw_arc(pos, 11.0, 0.0, TAU, 18, Color(0.32, 0.72, 0.78, alpha * 0.8), 2.0, true)
		draw_arc(pos + Vector2(0.0, -2.0), 3.8, PI * 0.95, TAU + 0.4, 12, Color(0.16, 0.42, 0.52, alpha), 2.3, true)
		draw_circle(pos + Vector2(0.0, 4.8), 1.6, Color(0.16, 0.42, 0.52, alpha))
	elif _emote_type == "happy":
		# Playful twin golden joy sparkles
		for offset_v: Vector2 in [Vector2(0.0, 0.0), Vector2(11.0, -8.0)]:
			var p: Vector2 = pos + offset_v
			var r: float = 5.5 if offset_v == Vector2.ZERO else 3.6
			var star := PackedVector2Array([
				p + Vector2(0.0, -r),
				p + Vector2(r * 0.5, 0.0),
				p + Vector2(0.0, r),
				p + Vector2(-r * 0.5, 0.0),
			])
			draw_colored_polygon(star, Color(1.0, 0.93, 0.44, alpha * 0.95))
	elif _emote_type == "heart":
		# Cozy rosy coral heart shared during a friendly nose-boop greeting
		var hcol := Color(1.0, 0.46, 0.62, alpha * 0.96)
		draw_circle(pos + Vector2(-3.8, -2.5), 4.4, hcol)
		draw_circle(pos + Vector2(3.8, -2.5), 4.4, hcol)
		draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-7.8, -1.0),
			pos + Vector2(7.8, -1.0),
			pos + Vector2(0.0, 7.6),
		]), hcol)
	elif _emote_type == "music":
		# Cheerful musical note bobbing above synchronized reef dancers
		var mcol := Color(0.56, 0.96, 1.0, alpha * 0.96)
		draw_circle(pos + Vector2(-3.0, 4.0), 4.0, mcol)
		draw_line(pos + Vector2(0.5, 4.0), pos + Vector2(0.5, -9.0), mcol, 2.6, true)
		draw_line(pos + Vector2(0.5, -9.0), pos + Vector2(8.0, -6.5), mcol, 3.0, true)


func _draw_thought_bubble(s: float) -> void:
	if _default_font == null or _thought_text == "":
		return
	var elapsed: float = THOUGHT_DURATION - _thought_timer
	var alpha: float = clampf(minf(elapsed / 0.22, _thought_timer / 0.55), 0.0, 1.0)
	if alpha <= 0.02:
		return

	# Undo fish body pitch rotation so text is always crisp & upright
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)
	var font_sz: int = 18
	var txt_size: Vector2 = _default_font.get_string_size(_thought_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
	var pad_x: float = 14.0
	var pill_w: float = maxf(64.0, txt_size.x + pad_x * 2.0)
	var pill_h: float = 32.0
	var bob: float = sin(_breath_phase * 2.0) * 3.0
	var dir_x: float = 1.0 if _facing_x >= 0.0 else -1.0
	var bx: float = dir_x * 16.0 * s
	var by: float = -48.0 * s - 22.0 + bob

	# Keep bubble cleanly inside tank walls
	var min_bx: float = (swim_bounds.position.x + pill_w * 0.5 + 8.0) - global_position.x
	var max_bx: float = (swim_bounds.end.x - pill_w * 0.5 - 8.0) - global_position.x
	bx = clampf(bx, min_bx, max_bx)

	var fill_col := Color(0.99, 0.98, 0.93, 0.94 * alpha)
	var edge_col := Color(0.28, 0.68, 0.76, 0.88 * alpha)
	var txt_col := Color(0.11, 0.28, 0.38, alpha)

	# Two tiny rising thought-trail dots between the fish and the bubble
	draw_circle(Vector2(bx * 0.35, by + pill_h * 0.5 + 15.0), 3.0, fill_col)
	draw_arc(Vector2(bx * 0.35, by + pill_h * 0.5 + 15.0), 3.0, 0.0, TAU, 10, edge_col, 1.4, true)
	draw_circle(Vector2(bx * 0.65, by + pill_h * 0.5 + 7.5), 4.6, fill_col)
	draw_arc(Vector2(bx * 0.65, by + pill_h * 0.5 + 7.5), 4.6, 0.0, TAU, 12, edge_col, 1.6, true)

	# Rounded pill cloud body
	var r: float = pill_h * 0.5
	var inner_half_w: float = maxf(2.0, pill_w * 0.5 - r)
	var pill := PackedVector2Array()
	for i: int in range(9):
		var a: float = -PI * 0.5 + (PI * float(i) / 8.0)
		pill.append(Vector2(bx + inner_half_w + cos(a) * r, by + sin(a) * r))
	for i: int in range(9):
		var a: float = PI * 0.5 + (PI * float(i) / 8.0)
		pill.append(Vector2(bx - inner_half_w + cos(a) * r, by + sin(a) * r))
	draw_colored_polygon(pill, fill_col)
	_draw_closed_outline(pill, edge_col, 2.0)

	# Centered cozy thought text
	var baseline_y: float = by + 6.5
	draw_string(_default_font, Vector2(bx - pill_w * 0.5, baseline_y), _thought_text, HORIZONTAL_ALIGNMENT_CENTER, pill_w, font_sz, txt_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_adult_shimmer(s: float) -> void:
	if growth_stage < 2:
		return
	# Subtle golden crown glint for fully grown Adults
	var glint_alpha: float = 0.55 + 0.35 * sin(_swim_phase * 0.6)
	var pos := Vector2(12.0 * s, -17.0 * s)
	var r: float = 4.2 * s
	var star := PackedVector2Array([
		pos + Vector2(0, -r),
		pos + Vector2(r * 0.55, 0),
		pos + Vector2(0, r),
		pos + Vector2(-r * 0.55, 0),
	])
	draw_colored_polygon(star, Color(1.0, 0.94, 0.52, glint_alpha))


func _ellipse_points(center: Vector2, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(segments):
		var a: float = (TAU / float(segments)) * float(i)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

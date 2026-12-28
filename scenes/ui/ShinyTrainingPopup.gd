extends Control
## Interactive Shiny Fish Training Dojo featuring 3 stat-specific mobile minigames:
## - HP  ("Vitality Bubbles"): Pop rising heart bubbles while dodging underwater sea mines.
## - ATK ("Reef Frenzy"):      Feeding-frenzy survival! Drag your fish to eat smaller fish & grow while dodging bigger predators.
## - DEF ("Tidal Guard"):      Tap to raise your shell shield right as reef bolts enter the guard ring.

signal training_completed(fish_uid: String, stat_key: String, updated_record: Dictionary)
signal popup_closed()

const HP_SEA_MINE_TEX_PATH: String = "res://assets/sprites/vfx/vfx_hp_sea_mine.png"
const DEF_REEF_BOLT_TEX_PATH: String = "res://assets/sprites/vfx/vfx_def_reef_bolt.png"

@onready var _card: PanelContainer = $CenterContainer/Card
@onready var _title_label: Label = $CenterContainer/Card/Margin/VBox/HeaderRow/TitleVBox/TitleLabel
@onready var _subtitle_label: Label = $CenterContainer/Card/Margin/VBox/HeaderRow/TitleVBox/SubtitleLabel
@onready var _close_btn: Button = $CenterContainer/Card/Margin/VBox/HeaderRow/CloseButton
@onready var _score_label: Label = $CenterContainer/Card/Margin/VBox/StatsRow/ScoreLabel
@onready var _lives_label: Label = $CenterContainer/Card/Margin/VBox/StatsRow/LivesLabel
@onready var _timer_label: Label = $CenterContainer/Card/Margin/VBox/StatsRow/TimerLabel
@onready var _progress_bar: ProgressBar = $CenterContainer/Card/Margin/VBox/ProgressBar
@onready var _arena_frame: PanelContainer = $CenterContainer/Card/Margin/VBox/ArenaFrame
@onready var _arena: Control = $CenterContainer/Card/Margin/VBox/ArenaFrame/ArenaCanvas
@onready var _info_label: Label = $CenterContainer/Card/Margin/VBox/InfoLabel
@onready var _primary_btn: Button = $CenterContainer/Card/Margin/VBox/ActionRow/PrimaryButton

const FRENZY_PREY_COLORS: Array[Color] = [
	Color(0.28, 0.90, 0.72, 1.0),
	Color(0.36, 0.82, 1.0, 1.0),
	Color(1.0, 0.82, 0.30, 1.0),
	Color(0.56, 0.94, 0.44, 1.0),
]
const FRENZY_PRED_COLORS: Array[Color] = [
	Color(0.92, 0.26, 0.24, 1.0),
	Color(0.84, 0.22, 0.48, 1.0),
	Color(0.94, 0.42, 0.16, 1.0),
]

var _fish_uid: String = ""
var _fish_species_id: String = "guppy"
var _fish_name: String = "Rainbow"
var _fish_tex: Texture2D = null
var _guppy_tex: Texture2D = null
var _sea_mine_tex: Texture2D = null
var _reef_bolt_tex: Texture2D = null
var _frenzy_other_textures: Array[Texture2D] = []
var _stat_key: String = "hp" # "hp", "atk", or "def"
var _current_level: int = 0
var _state: String = "idle" # "idle", "ready", "playing", "won", "lost"

var _time: float = 0.0
var _time_left: float = 15.0
var _score: int = 0
var _goal: int = 10
var _lives: int = 3
var _spawn_timer: float = 0.0
var _miss_flash: float = 0.0
var _shield_flash: float = 0.0
var _shield_cooldown: float = 0.0
var _last_touch_msec: int = -1000
var _default_font: Font = null

# Minigame entity pools (drawn directly on _arena)
var _bubbles: Array[Dictionary] = []   # HP minigame: heart bubbles & urchin mines
var _frenzy_fish: Array[Dictionary] = [] # ATK minigame ("Reef Frenzy"): swimming prey & predator fish
var _bolts: Array[Dictionary] = []     # DEF minigame: incoming reef bolts
var _fx_rings: Array[Dictionary] = []
var _fx_texts: Array[Dictionary] = []
var _bg_motes: Array[Dictionary] = []

# Reef Frenzy (ATK) player fish state
var _frenzy_player_pos: Vector2 = Vector2(418.0, 305.0)
var _frenzy_target_pos: Vector2 = Vector2(418.0, 305.0)
var _frenzy_player_vel: Vector2 = Vector2.ZERO
var _frenzy_player_facing: float = 1.0
var _frenzy_player_radius: float = 22.0
var _frenzy_invuln: float = 0.0
var _frenzy_bite_pop: float = 0.0
var _frenzy_pointer_active: bool = false


func _ready() -> void:
	visible = false
	_default_font = ThemeDB.fallback_font
	if ResourceLoader.exists(HP_SEA_MINE_TEX_PATH):
		_sea_mine_tex = load(HP_SEA_MINE_TEX_PATH) as Texture2D
	if ResourceLoader.exists(DEF_REEF_BOLT_TEX_PATH):
		_reef_bolt_tex = load(DEF_REEF_BOLT_TEX_PATH) as Texture2D
	set_process(false)
	visibility_changed.connect(func() -> void: set_process(visible))
	_apply_styles()
	_close_btn.pressed.connect(_on_close_pressed)
	_primary_btn.pressed.connect(_on_primary_pressed)
	_arena.draw.connect(_draw_arena)
	_arena.gui_input.connect(_on_arena_gui_input)
	_init_bg_motes()


func _init_bg_motes() -> void:
	_bg_motes.clear()
	for _i: int in range(18):
		_bg_motes.append({
			"nx": randf(),
			"ny": randf(),
			"r": randf_range(3.0, 9.0),
			"spd": randf_range(0.03, 0.08),
			"phase": randf_range(0.0, TAU),
		})


func open_training(fish_uid: String, stat_key: String) -> void:
	var rec: Dictionary = GameState.get_fish_record(fish_uid)
	if rec.is_empty() or not bool(rec.get("is_shiny", false)):
		return
	_fish_uid = fish_uid
	_fish_species_id = str(rec.get("species_id", "guppy"))
	_fish_name = str(rec.get("name", "Rainbow"))
	var sp: FishSpecies = GameState.get_species(_fish_species_id)
	_fish_tex = sp.custom_texture if sp != null else null
	var guppy_sp: FishSpecies = GameState.get_species("guppy")
	_guppy_tex = guppy_sp.custom_texture if (guppy_sp != null and guppy_sp.custom_texture != null) else load("res://assets/sprites/fish/guppy.png") as Texture2D
	_frenzy_other_textures.clear()
	for sid: String in GameState.species_order:
		if sid == _fish_species_id:
			continue
		var other_sp: FishSpecies = GameState.get_species(sid)
		if other_sp != null and other_sp.custom_texture != null:
			_frenzy_other_textures.append(other_sp.custom_texture)
	_stat_key = stat_key
	_current_level = _get_stat_level_from_record(rec, stat_key)
	_prepare_ready_state()
	visible = true
	AudioManager.play_ui_tap()


func _get_stat_level_from_record(rec: Dictionary, stat_key: String) -> int:
	match stat_key:
		"hp":
			return clampi(int(rec.get("train_hp", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
		"atk":
			return clampi(int(rec.get("train_atk", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
		"def":
			return clampi(int(rec.get("train_def", 0)), 0, GameState.MAX_SHINY_TRAIN_LEVEL)
		_:
			return 0


func _prepare_ready_state() -> void:
	_state = "ready"
	_bubbles.clear()
	_frenzy_fish.clear()
	_bolts.clear()
	_fx_rings.clear()
	_fx_texts.clear()
	_score = 0
	_lives = 3
	_miss_flash = 0.0
	_shield_flash = 0.0
	_shield_cooldown = 0.0
	_frenzy_invuln = 0.0
	_frenzy_bite_pop = 0.0
	_frenzy_pointer_active = false
	var arena_sz: Vector2 = _arena.size if _arena.size.x >= 100.0 else Vector2(836.0, 610.0)
	_frenzy_player_pos = arena_sz * 0.5
	_frenzy_target_pos = _frenzy_player_pos
	_frenzy_player_vel = Vector2.ZERO
	_frenzy_player_facing = 1.0
	_frenzy_player_radius = 22.0

	var next_lv: int = mini(GameState.MAX_SHINY_TRAIN_LEVEL, _current_level + 1)
	var next_bonus_pct: int = GameState.get_shiny_train_bonus_percent(next_lv)

	match _stat_key:
		"hp":
			_goal = 10 + _current_level * 3
			_time_left = 15.0
			_title_label.text = "★ %s — Vitality Bubbles (HP)" % _fish_name
			_subtitle_label.text = "HP Training • Lv.%d → Lv.%d (+%d%% HP)" % [_current_level, next_lv, next_bonus_pct]
			_info_label.text = "Tap glowing Heart Bubbles (+1) before time runs out! Avoid underwater Sea Mines!"
			_style_progress_bar(Color(0.22, 0.78, 0.48, 1.0))
			_style_pill_button(_primary_btn, Color(0.18, 0.66, 0.42, 1.0), Color(0.99, 1.0, 0.98, 1.0))
		"atk":
			_goal = 10 + _current_level * 3
			_time_left = 24.0 - float(_current_level) * 1.0
			_title_label.text = "★ %s — Reef Frenzy (ATK)" % _fish_name
			_subtitle_label.text = "ATK Training • Lv.%d → Lv.%d (+%d%% ATK)" % [_current_level, next_lv, next_bonus_pct]
			_info_label.text = "Drag to swim! Eat smaller fish (green glow) to GROW bigger — dodge red predators until you outgrow them!"
			_style_progress_bar(Color(0.94, 0.36, 0.24, 1.0))
			_style_pill_button(_primary_btn, Color(0.86, 0.32, 0.22, 1.0), Color(1.0, 0.98, 0.96, 1.0))
		"def":
			_goal = 6 + _current_level * 3
			_time_left = 22.0
			_title_label.text = "★ %s — Tidal Guard (DEF)" % _fish_name
			_subtitle_label.text = "DEF Training • Lv.%d → Lv.%d (+%d%% DEF)" % [_current_level, next_lv, next_bonus_pct]
			_info_label.text = "Tap anywhere inside the arena right as incoming Reef Bolts enter the blue Guard Ring!"
			_style_progress_bar(Color(0.24, 0.62, 0.94, 1.0))
			_style_pill_button(_primary_btn, Color(0.2, 0.52, 0.84, 1.0), Color(0.98, 0.99, 1.0, 1.0))

	_primary_btn.visible = true
	_primary_btn.disabled = false
	_primary_btn.text = "Start Training!"
	_refresh_hud_labels()
	_arena.queue_redraw()


func _start_minigame() -> void:
	_state = "playing"
	_score = 0
	_lives = 3
	_miss_flash = 0.0
	_shield_flash = 0.0
	_shield_cooldown = 0.0
	_bubbles.clear()
	_frenzy_fish.clear()
	_bolts.clear()
	_fx_rings.clear()
	_fx_texts.clear()
	_spawn_timer = 0.25

	match _stat_key:
		"hp":
			_goal = 10 + _current_level * 3
			_time_left = 15.0
			_spawn_hp_wave(2)
		"atk":
			_goal = 10 + _current_level * 3
			_time_left = 24.0 - float(_current_level) * 1.0
			var sz: Vector2 = _arena.size if _arena.size.x >= 100.0 else Vector2(836.0, 610.0)
			_frenzy_player_pos = sz * 0.5
			_frenzy_target_pos = _frenzy_player_pos
			_frenzy_player_vel = Vector2.ZERO
			_frenzy_player_facing = 1.0
			_frenzy_player_radius = 22.0
			_frenzy_invuln = 0.8
			_frenzy_bite_pop = 0.0
			_frenzy_pointer_active = false
			_spawn_timer = 0.22
			# Seed 3 starter edible minnows & 1 visible predator so action begins immediately
			for _k: int in range(3):
				_spawn_frenzy_fish(true)
			_spawn_frenzy_fish(false)
		"def":
			_goal = 6 + _current_level * 3
			_time_left = 22.0
			_spawn_def_bolt()

	_primary_btn.visible = false
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_light()
	_refresh_hud_labels()
	_arena.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for m: Dictionary in _bg_motes:
		m["ny"] = fposmod(float(m["ny"]) - float(m["spd"]) * delta, 1.0)

	if _miss_flash > 0.0:
		_miss_flash = maxf(0.0, _miss_flash - delta * 2.8)
	if _shield_flash > 0.0:
		_shield_flash = maxf(0.0, _shield_flash - delta * 3.6)
	if _shield_cooldown > 0.0:
		_shield_cooldown = maxf(0.0, _shield_cooldown - delta)

	_update_fx(delta)

	if _state == "playing":
		_time_left = maxf(0.0, _time_left - delta)
		match _stat_key:
			"hp":
				_process_hp_minigame(delta)
			"atk":
				_process_atk_minigame(delta)
			"def":
				_process_def_minigame(delta)
		_refresh_hud_labels()
		if _state == "playing" and _time_left <= 0.0:
			_finish_minigame(false, "Time's up! You reached %d / %d — try again!" % [_score, _goal])

	_arena.queue_redraw()


func _update_fx(delta: float) -> void:
	for i: int in range(_fx_rings.size() - 1, -1, -1):
		var r: Dictionary = _fx_rings[i]
		r["t"] = float(r["t"]) + delta
		if float(r["t"]) >= float(r["dur"]):
			_fx_rings.remove_at(i)
	for i: int in range(_fx_texts.size() - 1, -1, -1):
		var ft: Dictionary = _fx_texts[i]
		ft["t"] = float(ft["t"]) + delta
		var p: Vector2 = ft["pos"]
		p.y -= 62.0 * delta
		ft["pos"] = p
		if float(ft["t"]) >= float(ft["dur"]):
			_fx_texts.remove_at(i)


func _spawn_ring(pos: Vector2, col: Color, max_r: float = 82.0, dur: float = 0.36) -> void:
	_fx_rings.append({"pos": pos, "col": col, "max_r": max_r, "t": 0.0, "dur": dur})


func _spawn_text(pos: Vector2, text: String, col: Color) -> void:
	_fx_texts.append({"pos": pos, "text": text, "col": col, "t": 0.0, "dur": 0.72})


# ==============================================================================
# MINIGAME 1 — HP: VITALITY BUBBLES
# ==============================================================================
func _process_hp_minigame(delta: float) -> void:
	_spawn_timer -= delta
	var spawn_gap: float = maxf(0.36, 0.64 - float(_current_level) * 0.05)
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_gap
		_spawn_hp_wave(2 if _bubbles.size() < 4 else 1)

	var sz: Vector2 = _arena.size
	for i: int in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		var pos: Vector2 = b["pos"]
		pos.y -= float(b["spd"]) * delta
		pos.x += sin(_time * 3.2 + float(b["phase"])) * float(b["wobble"]) * delta
		pos.x = clampf(pos.x, 56.0, maxf(60.0, sz.x - 56.0))
		b["pos"] = pos
		if pos.y < -64.0:
			_bubbles.remove_at(i)


func _spawn_hp_wave(count: int) -> void:
	var sz: Vector2 = _arena.size
	if sz.x < 100.0:
		sz = Vector2(836.0, 610.0)
	for _i: int in range(count):
		var urchin_chance: float = clampf(0.24 + float(_current_level) * 0.04, 0.24, 0.42)
		var is_urchin: bool = randf() < urchin_chance
		# Keep at least 1 heart bubble visible if only urchins exist
		var has_heart: bool = false
		for existing: Dictionary in _bubbles:
			if not bool(existing.get("is_urchin", false)):
				has_heart = true
				break
		if not has_heart:
			is_urchin = false
		var r: float = randf_range(34.0, 40.0) if is_urchin else randf_range(44.0, 52.0)
		var spd: float = randf_range(125.0, 178.0) + float(_current_level) * 16.0
		_bubbles.append({
			"pos": Vector2(randf_range(76.0, sz.x - 76.0), sz.y + randf_range(24.0, 90.0)),
			"r": r,
			"spd": spd,
			"wobble": randf_range(24.0, 56.0),
			"phase": randf_range(0.0, TAU),
			"is_urchin": is_urchin,
		})


func _handle_hp_tap(local_pos: Vector2) -> void:
	# Check heart bubbles first (generous mobile hitbox) so overlapping bubbles feel fair
	var hit_idx: int = -1
	var hit_is_urchin: bool = false
	for i: int in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		var is_urchin: bool = bool(b.get("is_urchin", false))
		var hit_r: float = float(b["r"]) + (6.0 if is_urchin else 22.0)
		if local_pos.distance_to(b["pos"] as Vector2) <= hit_r:
			if not is_urchin:
				hit_idx = i
				hit_is_urchin = false
				break
			elif hit_idx == -1:
				hit_idx = i
				hit_is_urchin = true

	if hit_idx == -1:
		return

	var picked: Dictionary = _bubbles[hit_idx]
	var p: Vector2 = picked["pos"]
	_bubbles.remove_at(hit_idx)

	if hit_is_urchin:
		_lives -= 1
		_miss_flash = 1.0
		_spawn_ring(p, Color(1.0, 0.24, 0.28, 0.95), 94.0)
		_spawn_text(p + Vector2(0, -16), "BOOM!", Color(1.0, 0.36, 0.34, 1.0))
		AudioManager.play_boss_pinch()
		AudioManager.play_haptic_heavy()
		if _lives <= 0:
			_finish_minigame(false, "Hit 3 Underwater Sea Mines! Dodge the iron mines and tap Heart Bubbles!")
	else:
		_score += 1
		_spawn_ring(p, Color(0.36, 0.98, 0.64, 0.92), 86.0)
		_spawn_text(p + Vector2(0, -18), "+1 ♥", Color(0.45, 1.0, 0.68, 1.0))
		AudioManager.play_bubble_pop(false)
		AudioManager.play_haptic_light()
		if _score >= _goal:
			_finish_minigame(true, "")


# ==============================================================================
# MINIGAME 2 — ATK: REEF FRENZY (FEEDING FRENZY — EAT SMALLER, DODGE BIGGER!)
# ==============================================================================
func _process_atk_minigame(delta: float) -> void:
	var sz: Vector2 = _arena.size
	if sz.x < 100.0:
		sz = Vector2(836.0, 610.0)

	if _frenzy_invuln > 0.0:
		_frenzy_invuln = maxf(0.0, _frenzy_invuln - delta)
	if _frenzy_bite_pop > 0.0:
		_frenzy_bite_pop = maxf(0.0, _frenzy_bite_pop - delta * 4.5)

	# Smooth agile steering toward finger/pointer target
	var to_target: Vector2 = _frenzy_target_pos - _frenzy_player_pos
	var dist_t: float = to_target.length()
	var max_spd: float = 540.0 - (_frenzy_player_radius - 22.0) * 2.2
	var desired_vel: Vector2 = to_target.normalized() * minf(max_spd, dist_t * 9.5) if dist_t > 4.0 else Vector2.ZERO
	_frenzy_player_vel = _frenzy_player_vel.lerp(desired_vel, clampf(delta * 13.0, 0.0, 1.0))
	_frenzy_player_pos += _frenzy_player_vel * delta
	var margin: float = _frenzy_player_radius + 10.0
	_frenzy_player_pos.x = clampf(_frenzy_player_pos.x, margin, maxf(margin + 10.0, sz.x - margin))
	_frenzy_player_pos.y = clampf(_frenzy_player_pos.y, margin, maxf(margin + 10.0, sz.y - margin))
	if absf(_frenzy_player_vel.x) > 14.0:
		_frenzy_player_facing = 1.0 if _frenzy_player_vel.x > 0.0 else -1.0

	# Spawn wave of prey & predator fish across the arena
	_spawn_timer -= delta
	var max_fish: int = 8 + _current_level * 2
	if _spawn_timer <= 0.0 and _frenzy_fish.size() < max_fish:
		var edible_count: int = 0
		for ef: Dictionary in _frenzy_fish:
			if float(ef["r"]) < _frenzy_player_radius * 0.95:
				edible_count += 1
		var force_edible: bool = edible_count < 3
		_spawn_frenzy_fish(force_edible or randf() < (0.62 - float(_current_level) * 0.05))
		_spawn_timer = maxf(0.32, 0.56 - float(_current_level) * 0.07)

	# Update swimming fish & check bite/predator collisions
	for i: int in range(_frenzy_fish.size() - 1, -1, -1):
		var f: Dictionary = _frenzy_fish[i]
		var fpos: Vector2 = f["pos"] as Vector2
		var spd: float = float(f["spd"])
		var dir_x: float = float(f["dir"])
		fpos.x += dir_x * spd * delta
		fpos.y += sin(_time * float(f["bob_freq"]) + float(f["phase"])) * float(f["bob_amp"]) * delta
		fpos.y = clampf(fpos.y, 44.0, maxf(60.0, sz.y - 44.0))
		f["pos"] = fpos

		# Despawn cleanly once past far edge
		var fr: float = float(f["r"])
		if (dir_x > 0.0 and fpos.x > sz.x + fr + 70.0) or (dir_x < 0.0 and fpos.x < -fr - 70.0):
			_frenzy_fish.remove_at(i)
			continue

		# Collision check with player fish
		var dist: float = _frenzy_player_pos.distance_to(fpos)
		var is_smaller: bool = fr < _frenzy_player_radius * 0.96
		var eat_dist: float = (_frenzy_player_radius + fr) * (0.94 if is_smaller else 0.72)
		if dist <= eat_dist:
			if is_smaller:
				# CHOMP! Eat smaller fish and grow larger!
				var was_apex: bool = bool(f.get("was_predator", false))
				var pts: int = 2 if was_apex else 1
				_frenzy_fish.remove_at(i)
				_score += pts
				_frenzy_bite_pop = 1.0
				var old_r: float = _frenzy_player_radius
				_frenzy_player_radius = minf(58.0, _frenzy_player_radius + (3.2 if was_apex else 2.25))
				var leveled_size: bool = int(old_r / 8.0) < int(_frenzy_player_radius / 8.0)
				if was_apex:
					_spawn_ring(fpos, Color(1.0, 0.90, 0.28, 0.98), 110.0, 0.42)
					_spawn_text(fpos + Vector2(0, -24), "APEX CHOMP +2!", Color(1.0, 0.94, 0.36, 1.0))
					AudioManager.play_parry_success()
					AudioManager.play_haptic_medium()
				elif leveled_size:
					_spawn_ring(_frenzy_player_pos, Color(0.42, 1.0, 0.86, 0.95), _frenzy_player_radius * 2.2, 0.40)
					_spawn_text(_frenzy_player_pos + Vector2(0, -34), "★ GROW! ★", Color(0.54, 1.0, 0.82, 1.0))
					AudioManager.play_fish_grow()
					AudioManager.play_haptic_medium()
				else:
					_spawn_ring(fpos, Color(0.46, 0.98, 0.68, 0.92), 74.0, 0.30)
					_spawn_text(fpos + Vector2(0, -18), "CHOMP! +1", Color(0.62, 1.0, 0.74, 1.0))
					AudioManager.play_fish_chomp()
					AudioManager.play_haptic_light()
				if _score >= _goal:
					_finish_minigame(true, "")
					return
			elif _frenzy_invuln <= 0.0:
				# Chased/bitten by a bigger predator!
				_lives -= 1
				_miss_flash = 1.0
				_frenzy_invuln = 1.2
				var push: Vector2 = (_frenzy_player_pos - fpos).normalized()
				if push.length_squared() < 0.01:
					push = Vector2(-dir_x, -0.4).normalized()
				_frenzy_player_vel = push * 380.0
				_spawn_ring(_frenzy_player_pos, Color(1.0, 0.24, 0.24, 0.96), 106.0, 0.40)
				_spawn_text(_frenzy_player_pos + Vector2(0, -28), "TOO BIG! -1 ♥", Color(1.0, 0.38, 0.34, 1.0))
				AudioManager.play_boss_pinch()
				AudioManager.play_haptic_heavy()
				if _lives <= 0:
					_finish_minigame(false, "Eaten by bigger predators! Eat smaller green-glow fish first to grow!")
					return


func _spawn_frenzy_fish(make_edible: bool) -> void:
	var sz: Vector2 = _arena.size
	if sz.x < 100.0:
		sz = Vector2(836.0, 610.0)
	var from_left: bool = randf() < 0.5
	var dir_x: float = 1.0 if from_left else -1.0
	var r: float
	var was_pred: bool = false
	if make_edible:
		r = clampf(_frenzy_player_radius * randf_range(0.50, 0.84), 12.0, 44.0)
	else:
		# Predator starts bigger than player, but capped at 60 so huge players can eventually turn the tables!
		var min_pred: float = minf(56.0, _frenzy_player_radius * 1.18)
		var max_pred: float = minf(64.0, _frenzy_player_radius * 1.62 + 4.0)
		r = randf_range(min_pred, maxf(min_pred + 2.0, max_pred))
		was_pred = true

	var start_x: float = (-r - 36.0) if from_left else (sz.x + r + 36.0)
	var start_y: float = randf_range(64.0, maxf(80.0, sz.y - 64.0))
	# Fair spawn: avoid spawning a predator right in front of the player at the edge
	if not make_edible and absf(start_y - _frenzy_player_pos.y) < 110.0:
		start_y = clampf(_frenzy_player_pos.y + (160.0 if _frenzy_player_pos.y < sz.y * 0.5 else -160.0), 64.0, sz.y - 64.0)

	var base_spd: float = randf_range(115.0, 195.0) if make_edible else randf_range(128.0, 215.0)
	base_spd += float(_current_level) * 20.0
	var picked_tex: Texture2D = null
	if not _frenzy_other_textures.is_empty():
		picked_tex = _frenzy_other_textures[randi() % _frenzy_other_textures.size()]
	_frenzy_fish.append({
		"pos": Vector2(start_x, start_y),
		"r": r,
		"dir": dir_x,
		"spd": base_spd,
		"bob_amp": randf_range(18.0, 48.0),
		"bob_freq": randf_range(2.2, 4.2),
		"phase": randf_range(0.0, TAU),
		"color": FRENZY_PREY_COLORS[randi() % FRENZY_PREY_COLORS.size()] if make_edible else FRENZY_PRED_COLORS[randi() % FRENZY_PRED_COLORS.size()],
		"tex": picked_tex,
		"was_predator": was_pred,
	})


# ==============================================================================
# MINIGAME 3 — DEF: TIDAL GUARD
# ==============================================================================
func _process_def_minigame(delta: float) -> void:
	var center: Vector2 = _arena.size * 0.5
	_spawn_timer -= delta
	var spawn_gap: float = maxf(0.74, 1.24 - float(_current_level) * 0.10)
	if _spawn_timer <= 0.0:
		_spawn_def_bolt()
		_spawn_timer = spawn_gap

	for i: int in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var pos: Vector2 = b["pos"]
		var dir: Vector2 = b["dir"]
		pos += dir * float(b["spd"]) * delta
		b["pos"] = pos
		if pos.distance_to(center) <= 52.0:
			_bolts.remove_at(i)
			_lives -= 1
			_miss_flash = 1.0
			_spawn_ring(center, Color(1.0, 0.24, 0.24, 0.95), 115.0)
			_spawn_text(center + Vector2(0, -34), "GUARD BROKEN!", Color(1.0, 0.36, 0.32, 1.0))
			AudioManager.play_boss_pinch()
			AudioManager.play_haptic_heavy()
			if _lives <= 0:
				_finish_minigame(false, "Your barrier broke 3 times! Tap right as bolts cross the glowing blue ring!")
				return


func _spawn_def_bolt() -> void:
	var sz: Vector2 = _arena.size
	if sz.x < 100.0:
		sz = Vector2(836.0, 610.0)
	var center: Vector2 = sz * 0.5
	var angle: float = randf_range(0.0, TAU)
	var dist: float = minf(sz.x, sz.y) * 0.48 + 38.0
	var start_pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * dist
	var dir: Vector2 = (center - start_pos).normalized()
	var spd: float = 215.0 + float(_current_level) * 26.0 + randf_range(-16.0, 22.0)
	_bolts.append({
		"pos": start_pos,
		"dir": dir,
		"spd": spd,
		"r": 21.0,
	})


func _handle_def_tap(_local_pos: Vector2) -> void:
	if _shield_cooldown > 0.0:
		return
	var center: Vector2 = _arena.size * 0.5
	var blocked_any: bool = false
	for i: int in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var p: Vector2 = b["pos"]
		var d: float = p.distance_to(center)
		# Guard ring is centered at r=128 (generous mobile block zone: 60..192)
		if d >= 56.0 and d <= 196.0:
			_bolts.remove_at(i)
			blocked_any = true
			_score += 1
			var is_perfect: bool = absf(d - 128.0) <= 32.0
			_spawn_ring(p, Color(0.54, 0.96, 1.0, 0.96), 84.0)
			_spawn_text(p + Vector2(0, -18), "PERFECT!" if is_perfect else "BLOCKED!", Color(0.58, 0.98, 1.0, 1.0))

	if blocked_any:
		_shield_flash = 1.0
		_spawn_ring(center, Color(0.45, 0.92, 1.0, 0.92), 162.0, 0.35)
		AudioManager.play_parry_success()
		AudioManager.play_haptic_medium()
		if _score >= _goal:
			_finish_minigame(true, "")
	else:
		_shield_cooldown = 0.28
		_spawn_text(center + Vector2(0, -78), "WAIT FOR RING!", Color(1.0, 0.84, 0.42, 0.92))
		AudioManager.play_ui_tap()
		AudioManager.play_haptic_light()


# ==============================================================================
# COMPLETION & INPUT
# ==============================================================================
func _finish_minigame(won: bool, fail_msg: String) -> void:
	if _state != "playing":
		return
	_bubbles.clear()
	_frenzy_fish.clear()
	_bolts.clear()
	_frenzy_pointer_active = false

	if won:
		_state = "won"
		var updated: Dictionary = GameState.increment_shiny_training(_fish_uid, _stat_key, 1)
		_current_level = _get_stat_level_from_record(updated, _stat_key)
		var is_mastered: bool = GameState.is_shiny_mastered(updated)
		AudioManager.play_shiny_hatch()
		AudioManager.play_haptic_celebrate()
		_spawn_ring(_arena.size * 0.5, Color(1.0, 0.92, 0.36, 0.96), 260.0, 0.65)

		if is_mastered:
			_info_label.text = "★ %s IS FULLY MASTERED! All stats DOUBLED (2×) & Immortal Revive unlocked!" % _fish_name
			_primary_btn.text = "Awesome!"
			_style_pill_button(_primary_btn, Color(0.9, 0.66, 0.14, 1.0), Color(0.18, 0.11, 0.02, 1.0))
		elif _current_level >= GameState.MAX_SHINY_TRAIN_LEVEL:
			_info_label.text = "★ %s Training MAXED (Lv.%d/%d — 2× %s)! Train the other stats for Immortal Revive!" % [_stat_key.to_upper(), GameState.MAX_SHINY_TRAIN_LEVEL, GameState.MAX_SHINY_TRAIN_LEVEL, _stat_key.to_upper()]
			_primary_btn.text = "Awesome!"
			_style_pill_button(_primary_btn, Color(0.18, 0.66, 0.42, 1.0), Color(0.99, 1.0, 0.98, 1.0))
		else:
			_info_label.text = "★ Success! %s is now Lv.%d/%d (+%d%% %s)!" % [_stat_key.to_upper(), _current_level, GameState.MAX_SHINY_TRAIN_LEVEL, GameState.get_shiny_train_bonus_percent(_current_level), _stat_key.to_upper()]
			_primary_btn.text = "Train Again (Lv.%d → Lv.%d)" % [_current_level, _current_level + 1]
			_style_pill_button(_primary_btn, Color(0.18, 0.66, 0.42, 1.0), Color(0.99, 1.0, 0.98, 1.0))

		_primary_btn.visible = true
		training_completed.emit(_fish_uid, _stat_key, updated)
	else:
		_state = "lost"
		AudioManager.play_fish_die()
		_info_label.text = fail_msg
		_primary_btn.text = "Try Again!"
		_style_pill_button(_primary_btn, Color(0.84, 0.44, 0.16, 1.0), Color(1.0, 0.98, 0.94, 1.0))
		_primary_btn.visible = true

	_refresh_hud_labels()
	_arena.queue_redraw()


func _on_arena_gui_input(event: InputEvent) -> void:
	if _state != "playing":
		return
	if _stat_key == "atk":
		# Smooth drag / touch-and-hold / mouse-drag steering for Reef Frenzy!
		if event is InputEventScreenTouch:
			if event.pressed:
				_frenzy_pointer_active = true
				_frenzy_target_pos = event.position
			else:
				_frenzy_pointer_active = false
			_arena.accept_event()
			return
		elif event is InputEventScreenDrag:
			_frenzy_pointer_active = true
			_frenzy_target_pos = event.position
			_arena.accept_event()
			return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_frenzy_pointer_active = event.pressed
			if event.pressed:
				_frenzy_target_pos = event.position
			_arena.accept_event()
			return
		elif event is InputEventMouseMotion and (_frenzy_pointer_active or (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
			_frenzy_target_pos = event.position
			_arena.accept_event()
			return
		return

	var tap_pos: Vector2 = Vector2.ZERO
	var is_tap: bool = false
	var now: int = Time.get_ticks_msec()
	if event is InputEventScreenTouch and event.pressed:
		_last_touch_msec = now
		tap_pos = event.position
		is_tap = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if now - _last_touch_msec < 80:
			return
		tap_pos = event.position
		is_tap = true

	if not is_tap:
		return

	match _stat_key:
		"hp":
			_handle_hp_tap(tap_pos)
		"def":
			_handle_def_tap(tap_pos)
	_arena.accept_event()


func _on_primary_pressed() -> void:
	if _state == "ready" or _state == "lost":
		_start_minigame()
	elif _state == "won":
		if _current_level < GameState.MAX_SHINY_TRAIN_LEVEL:
			_prepare_ready_state()
			_start_minigame()
		else:
			_on_close_pressed()


func _on_close_pressed() -> void:
	AudioManager.play_ui_tap()
	_state = "idle"
	visible = false
	popup_closed.emit()


func _refresh_hud_labels() -> void:
	var verb: String = "Hearts" if _stat_key == "hp" else ("Eaten" if _stat_key == "atk" else "Blocks")
	_score_label.text = "%s: %d / %d" % [verb, mini(_score, _goal), _goal]
	var hearts_str: String = ""
	for i: int in range(3):
		hearts_str += "♥" if i < _lives else "♡"
	_lives_label.text = hearts_str
	_lives_label.add_theme_color_override("font_color", Color(0.86, 0.22, 0.24, 1.0))
	_timer_label.text = "%.1fs" % _time_left
	_progress_bar.max_value = float(maxi(1, _goal))
	_progress_bar.value = float(clampi(_score, 0, _goal))


# ==============================================================================
# ARENA RENDERING
# ==============================================================================
func _draw_arena() -> void:
	var sz: Vector2 = _arena.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return

	# Deep aquatic training lagoon gradient
	var top_col: Color = Color(0.05, 0.22, 0.36, 1.0)
	var bot_col: Color = Color(0.03, 0.12, 0.24, 1.0)
	if _stat_key == "hp":
		top_col = Color(0.05, 0.27, 0.34, 1.0)
	elif _stat_key == "atk":
		top_col = Color(0.22, 0.12, 0.24, 1.0)
	elif _stat_key == "def":
		top_col = Color(0.05, 0.19, 0.38, 1.0)

	var steps: int = 12
	for i: int in range(steps):
		var t: float = float(i) / float(steps)
		var y0: float = sz.y * t
		var h: float = sz.y / float(steps) + 1.0
		_arena.draw_rect(Rect2(0.0, y0, sz.x, h), top_col.lerp(bot_col, t), true)

	# Soft sunbeams
	for i: int in range(3):
		var rx: float = sz.x * (0.22 + float(i) * 0.28) + sin(_time * 0.8 + float(i)) * 18.0
		var beam := PackedVector2Array([
			Vector2(rx - 32.0, 0.0),
			Vector2(rx + 32.0, 0.0),
			Vector2(rx + 84.0, sz.y),
			Vector2(rx - 84.0, sz.y),
		])
		_arena.draw_colored_polygon(beam, Color(0.55, 0.92, 1.0, 0.04))

	# Drifting ambient water bubbles
	for m: Dictionary in _bg_motes:
		var mp := Vector2(float(m["nx"]) * sz.x + sin(_time * 1.6 + float(m["phase"])) * 10.0, float(m["ny"]) * sz.y)
		_arena.draw_circle(mp, float(m["r"]), Color(0.72, 0.96, 1.0, 0.10))

	# Draw active minigame elements
	match _stat_key:
		"hp":
			_draw_hp_arena(sz)
		"atk":
			_draw_atk_arena(sz)
		"def":
			_draw_def_arena(sz)

	# Expanding hit rings
	for r: Dictionary in _fx_rings:
		var prog: float = clampf(float(r["t"]) / maxf(0.05, float(r["dur"])), 0.0, 1.0)
		var rad: float = lerpf(16.0, float(r["max_r"]), prog)
		var col: Color = r["col"]
		col.a *= (1.0 - prog)
		_arena.draw_arc(r["pos"] as Vector2, rad, 0.0, TAU, 32, col, 4.5, true)

	# Floating feedback callouts
	var font: Font = _default_font if _default_font != null else ThemeDB.fallback_font
	for ft: Dictionary in _fx_texts:
		var prog: float = clampf(float(ft["t"]) / maxf(0.05, float(ft["dur"])), 0.0, 1.0)
		var col: Color = ft["col"]
		col.a *= (1.0 - prog)
		var txt: String = str(ft["text"])
		var p: Vector2 = ft["pos"]
		_arena.draw_string(font, p + Vector2(-42.0, 2.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 26, Color(0.02, 0.06, 0.1, col.a * 0.7))
		_arena.draw_string(font, p + Vector2(-44.0, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 26, col)

	# Damage / miss flash tint
	if _miss_flash > 0.01:
		_arena.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.18, 0.18, _miss_flash * 0.28), true)

	# Ready / Result center badge overlay
	if _state != "playing":
		var badge_pos: Vector2 = sz * 0.5
		_arena.draw_circle(badge_pos, 118.0, Color(0.04, 0.14, 0.24, 0.72))
		var ring_col: Color = Color(1.0, 0.86, 0.32, 0.95) if _state == "won" else (Color(1.0, 0.42, 0.32, 0.92) if _state == "lost" else Color(0.54, 0.94, 1.0, 0.85))
		_arena.draw_arc(badge_pos, 118.0, 0.0, TAU, 44, ring_col, 5.0, true)
		var big_txt: String = "READY!"
		if _state == "won":
			big_txt = "★ CLEAR!"
		elif _state == "lost":
			big_txt = "TRY AGAIN"
		_arena.draw_string(font, badge_pos + Vector2(-95.0, 10.0), big_txt, HORIZONTAL_ALIGNMENT_CENTER, 190.0, 36, ring_col)


func _draw_hp_arena(_sz: Vector2) -> void:
	for b: Dictionary in _bubbles:
		var p: Vector2 = b["pos"]
		var r: float = float(b["r"])
		if bool(b.get("is_urchin", false)):
			# Underwater Naval Sea Mine
			var phase: float = float(b.get("phase", 0.0))
			var danger_pulse: float = 0.78 + 0.22 * sin(_time * 8.0 + phase)
			_arena.draw_circle(p, r * 1.12, Color(1.0, 0.18, 0.16, 0.18 * danger_pulse))
			_arena.draw_arc(p, r * 1.08, 0.0, TAU, 24, Color(1.0, 0.30, 0.22, 0.65 * danger_pulse), 2.4, true)
			if _sea_mine_tex != null:
				var m_sz: float = r * 2.46
				var m_rot: float = sin(_time * 2.0 + phase) * 0.22
				_arena.draw_set_transform(p, m_rot, Vector2.ONE)
				_arena.draw_texture_rect(_sea_mine_tex, Rect2(-m_sz * 0.5, -m_sz * 0.5, m_sz, m_sz), false, Color.WHITE)
				_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				for s_i: int in range(10):
					var ang: float = _time * 1.8 + float(s_i) * (TAU / 10.0)
					var tip: Vector2 = p + Vector2(cos(ang), sin(ang)) * (r + 13.0)
					_arena.draw_line(p, tip, Color(0.68, 0.22, 0.76, 0.95), 4.5, true)
				_arena.draw_circle(p, r * 0.76, Color(0.28, 0.08, 0.34, 0.98))
				_arena.draw_arc(p, r * 0.76, 0.0, TAU, 24, Color(0.95, 0.3, 0.55, 0.9), 3.0, true)
				_arena.draw_circle(p + Vector2(-7.0, -4.0), 4.0, Color(1.0, 0.4, 0.4, 1.0))
				_arena.draw_circle(p + Vector2(7.0, -4.0), 4.0, Color(1.0, 0.4, 0.4, 1.0))
		else:
			# Glossy Vitality Heart Bubble
			_arena.draw_circle(p, r, Color(0.28, 0.92, 0.64, 0.30))
			_arena.draw_arc(p, r, 0.0, TAU, 32, Color(0.62, 1.0, 0.84, 0.94), 3.8, true)
			_arena.draw_circle(p + Vector2(-r * 0.32, -r * 0.32), r * 0.20, Color(1.0, 1.0, 1.0, 0.62))
			# Stylized coral heart inside bubble
			var hr: float = r * 0.34
			var hcol := Color(1.0, 0.42, 0.56, 0.96)
			_arena.draw_circle(p + Vector2(-hr * 0.52, -hr * 0.18), hr * 0.56, hcol)
			_arena.draw_circle(p + Vector2(hr * 0.52, -hr * 0.18), hr * 0.56, hcol)
			_arena.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-hr * 1.02, -hr * 0.05),
				p + Vector2(hr * 1.02, -hr * 0.05),
				p + Vector2(0.0, hr * 1.08),
			]), hcol)


func _draw_frenzy_fish_silhouette(pos: Vector2, r: float, dir_x: float, col: Color, is_predator: bool, phase: float) -> void:
	var wag: float = sin(_time * 11.0 + phase) * (r * 0.22)
	var body_len: float = r * 1.32
	var body_h: float = r * 0.84
	# Subtle readability halo: bright mint-gold for EDIBLE prey, crisp crimson danger ring for BIGGER predators
	if is_predator:
		_arena.draw_circle(pos, r * 1.15, Color(1.0, 0.16, 0.14, 0.16))
		_arena.draw_arc(pos, r * 1.12, 0.0, TAU, 28, Color(1.0, 0.30, 0.24, 0.82), 3.0, true)
	else:
		_arena.draw_circle(pos, r * 1.14, Color(0.36, 1.0, 0.64, 0.14))
		_arena.draw_arc(pos, r * 1.10, 0.0, TAU, 24, Color(0.56, 1.0, 0.72, 0.72), 2.4, true)

	# Tail fin
	var tail := PackedVector2Array([
		pos + Vector2(-dir_x * body_len * 0.78, 0.0),
		pos + Vector2(-dir_x * (body_len * 1.48), -body_h * 0.78 + wag),
		pos + Vector2(-dir_x * (body_len * 1.24), wag * 0.4),
		pos + Vector2(-dir_x * (body_len * 1.48), body_h * 0.78 + wag),
	])
	_arena.draw_colored_polygon(tail, col.darkened(0.18))

	# Dorsal fin (sharper shark-fin silhouette for bigger predators!)
	var dorsal := PackedVector2Array([
		pos + Vector2(dir_x * body_len * 0.18, -body_h * 0.76),
		pos + Vector2(-dir_x * body_len * (0.34 if is_predator else 0.18), -body_h * (1.42 if is_predator else 1.18)),
		pos + Vector2(-dir_x * body_len * 0.50, -body_h * 0.56),
	])
	_arena.draw_colored_polygon(dorsal, col.lightened(0.12) if not is_predator else col.darkened(0.24))

	# Streamlined oval fish body
	var body := PackedVector2Array([
		pos + Vector2(dir_x * body_len, 0.0),
		pos + Vector2(dir_x * body_len * 0.45, -body_h * 0.88),
		pos + Vector2(-dir_x * body_len * 0.42, -body_h * 0.76),
		pos + Vector2(-dir_x * body_len * 0.92, 0.0),
		pos + Vector2(-dir_x * body_len * 0.42, body_h * 0.76),
		pos + Vector2(dir_x * body_len * 0.45, body_h * 0.88),
	])
	_arena.draw_colored_polygon(body, col)
	# Crisp dark outline
	var outline := body.duplicate()
	outline.append(body[0])
	_arena.draw_polyline(outline, Color(0.06, 0.12, 0.18, 0.72), 2.4, true)

	# Glossy eye (fierce angry brow on bigger predators!)
	var eye_pos := pos + Vector2(dir_x * body_len * 0.44, -body_h * 0.22)
	var eye_r: float = maxf(3.2, r * 0.20)
	_arena.draw_circle(eye_pos, eye_r, Color(1.0, 0.96, 0.62, 1.0) if is_predator else Color.WHITE)
	_arena.draw_circle(eye_pos + Vector2(dir_x * eye_r * 0.25, 0.0), eye_r * 0.54, Color(0.10, 0.08, 0.12, 1.0))
	if is_predator:
		_arena.draw_line(eye_pos + Vector2(-dir_x * eye_r, -eye_r * 1.15), eye_pos + Vector2(dir_x * eye_r * 1.1, -eye_r * 0.35), Color(0.18, 0.02, 0.02, 0.95), 3.0, true)


func _draw_frenzy_fish_sprite(pos: Vector2, r: float, dir_x: float, tex: Texture2D, is_predator: bool, phase: float) -> void:
	# Crisp readability halo: mint-gold for EDIBLE prey, crimson danger ring for BIGGER predators
	if is_predator:
		var danger_pulse: float = 0.78 + 0.22 * sin(_time * 7.0 + phase)
		_arena.draw_circle(pos, r * 1.18, Color(1.0, 0.16, 0.14, 0.20))
		_arena.draw_arc(pos, r * 1.15, 0.0, TAU, 30, Color(1.0, 0.28, 0.22, 0.88 * danger_pulse), 3.4, true)
	else:
		_arena.draw_circle(pos, r * 1.16, Color(0.36, 1.0, 0.64, 0.16))
		_arena.draw_arc(pos, r * 1.12, 0.0, TAU, 26, Color(0.56, 1.0, 0.72, 0.78), 2.6, true)

	var asp: float = float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var scale_base: float = r * 2.38
	var draw_w: float = scale_base * sqrt(clampf(asp, 0.65, 1.85))
	var draw_h: float = draw_w / maxf(0.45, asp)
	var wobble_rot: float = sin(_time * 6.5 + phase) * 0.075 * dir_x
	var tint: Color = Color(1.0, 0.86, 0.84, 1.0) if is_predator else Color.WHITE
	_arena.draw_set_transform(pos, wobble_rot, Vector2(dir_x, 1.0))
	_arena.draw_texture_rect(tex, Rect2(-draw_w * 0.5, -draw_h * 0.5, draw_w, draw_h), false, tint)
	_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_atk_arena(_sz: Vector2) -> void:
	# 1. Draw all swimming prey & predator fish using real sprites of other available species
	for f: Dictionary in _frenzy_fish:
		var fr: float = float(f["r"])
		var is_pred: bool = fr >= _frenzy_player_radius * 0.96
		var ftex: Texture2D = f.get("tex", null) as Texture2D
		if ftex != null:
			_draw_frenzy_fish_sprite(f["pos"] as Vector2, fr, float(f["dir"]), ftex, is_pred, float(f["phase"]))
		else:
			_draw_frenzy_fish_silhouette(f["pos"] as Vector2, fr, float(f["dir"]), f["color"] as Color, is_pred, float(f["phase"]))

	# 2. Subtle steering guide dot when dragging
	if _frenzy_pointer_active and _state == "playing":
		_arena.draw_arc(_frenzy_target_pos, 18.0, 0.0, TAU, 20, Color(1.0, 0.94, 0.56, 0.42), 2.5, true)

	# 3. Draw Player's Rainbow Fish (blinking cleanly during brief invulnerability)
	var blink_hide: bool = _frenzy_invuln > 0.0 and int(_time * 18.0) % 2 == 0
	if not blink_hide:
		var pr: float = _frenzy_player_radius * (1.0 + _frenzy_bite_pop * 0.24)
		var rb_col: Color = Color.from_hsv(fposmod(_time * 0.38, 1.0), 0.78, 1.0, 1.0)
		_arena.draw_circle(_frenzy_player_pos, pr * 1.24, Color(rb_col.r, rb_col.g, rb_col.b, 0.24))
		_arena.draw_arc(_frenzy_player_pos, pr * 1.12, 0.0, TAU, 32, Color(1.0, 0.96, 0.62, 0.92), 3.2, true)
		if _fish_tex != null:
			var asp: float = float(_fish_tex.get_width()) / maxf(1.0, float(_fish_tex.get_height()))
			var scale_base: float = pr * 2.42
			var draw_w: float = scale_base * sqrt(clampf(asp, 0.65, 1.85))
			var draw_h: float = draw_w / maxf(0.45, asp)
			var tilt: float = clampf(_frenzy_player_vel.y * 0.00075, -0.32, 0.32) * _frenzy_player_facing
			_arena.draw_set_transform(_frenzy_player_pos, tilt, Vector2(_frenzy_player_facing, 1.0))
			_arena.draw_texture_rect(_fish_tex, Rect2(-draw_w * 0.5, -draw_h * 0.5, draw_w, draw_h), false, rb_col.lerp(Color.WHITE, 0.48))
			_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_draw_frenzy_fish_silhouette(_frenzy_player_pos, pr, _frenzy_player_facing, rb_col, false, 0.0)


func _draw_def_arena(sz: Vector2) -> void:
	var c: Vector2 = sz * 0.5
	var guard_r: float = 128.0
	var pulse: float = 0.72 + 0.28 * sin(_time * 4.0)

	# Translucent sweet-spot Guard Ring band
	_arena.draw_circle(c, guard_r + 36.0, Color(0.24, 0.72, 1.0, 0.09))
	_arena.draw_arc(c, guard_r, 0.0, TAU, 48, Color(0.42, 0.9, 1.0, 0.78 * pulse), 6.0, true)
	_arena.draw_arc(c, guard_r + 42.0, 0.0, TAU, 48, Color(0.42, 0.9, 1.0, 0.26), 2.5, true)
	_arena.draw_arc(c, guard_r - 42.0, 0.0, TAU, 40, Color(0.42, 0.9, 1.0, 0.26), 2.5, true)

	# Active Shell Barrier flash when blocking
	if _shield_flash > 0.01:
		_arena.draw_circle(c, guard_r + 20.0, Color(0.54, 0.98, 1.0, _shield_flash * 0.35))
		_arena.draw_arc(c, guard_r + 12.0, 0.0, TAU, 48, Color(0.86, 1.0, 1.0, _shield_flash), 9.0, true)

	# Protected Guppy in the center of the Tidal Guard ring
	_arena.draw_circle(c, 50.0, Color(1.0, 0.86, 0.32, 0.22))
	_arena.draw_arc(c, 50.0, 0.0, TAU, 32, Color(1.0, 0.88, 0.38, 0.92), 3.2, true)
	if _guppy_tex != null:
		var g_asp: float = float(_guppy_tex.get_width()) / maxf(1.0, float(_guppy_tex.get_height()))
		var g_w: float = 86.0
		var g_h: float = g_w / maxf(0.45, g_asp)
		var g_bob: float = sin(_time * 3.2) * 3.0
		var g_rot: float = sin(_time * 2.4) * 0.06
		_arena.draw_set_transform(c + Vector2(0.0, g_bob), g_rot, Vector2.ONE)
		_arena.draw_texture_rect(_guppy_tex, Rect2(-g_w * 0.5, -g_h * 0.5, g_w, g_h), false, Color.WHITE)
		_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var body := PackedVector2Array([
			c + Vector2(26.0, 0.0),
			c + Vector2(4.0, -17.0),
			c + Vector2(-18.0, -10.0),
			c + Vector2(-34.0, -18.0),
			c + Vector2(-28.0, 0.0),
			c + Vector2(-34.0, 18.0),
			c + Vector2(-18.0, 10.0),
			c + Vector2(4.0, 17.0),
		])
		_arena.draw_colored_polygon(body, Color(1.0, 0.88, 0.36, 0.98))
		_arena.draw_circle(c + Vector2(12.0, -4.0), 4.0, Color(0.12, 0.16, 0.22, 1.0))

	# Incoming Reef Bolts (hand-painted directional energy dart sprites!)
	for b: Dictionary in _bolts:
		var p: Vector2 = b["pos"]
		var dir: Vector2 = b["dir"]
		var d: float = p.distance_to(c)
		var in_zone: bool = d >= 56.0 and d <= 196.0
		var col: Color = Color(1.0, 0.92, 0.32, 1.0) if in_zone else Color(1.0, 0.36, 0.24, 0.96)
		if _reef_bolt_tex != null:
			var b_asp: float = float(_reef_bolt_tex.get_width()) / maxf(1.0, float(_reef_bolt_tex.get_height()))
			var b_w: float = 168.0 if in_zone else 146.0
			var b_h: float = b_w / maxf(0.45, b_asp)
			var halo_col: Color = Color(1.0, 0.94, 0.42, 0.36) if in_zone else Color(1.0, 0.32, 0.18, 0.22)
			_arena.draw_circle(p, 26.0 if in_zone else 20.0, halo_col)
			var tint: Color = Color(1.0, 1.0, 0.82, 1.0) if in_zone else Color(1.0, 0.80, 0.72, 1.0)
			_arena.draw_set_transform(p, dir.angle(), Vector2.ONE)
			# Anchor glowing spearhead tip at p so it strikes right onto the Guard Ring
			_arena.draw_texture_rect(_reef_bolt_tex, Rect2(-b_w * 0.84, -b_h * 0.5, b_w, b_h), false, tint)
			_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_arena.draw_line(p - dir * 34.0, p, Color(col.r, col.g, col.b, 0.42), 11.0, true)
			_arena.draw_circle(p, float(b["r"]), col)
			_arena.draw_circle(p, float(b["r"]) * 0.45, Color(1.0, 0.98, 0.88, 0.95))


# ==============================================================================
# CARD & BUTTON STYLING
# ==============================================================================
func _apply_styles() -> void:
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.97, 0.96, 0.91, 0.99)
	card_sb.border_color = Color(0.92, 0.72, 0.24, 0.96)
	card_sb.set_border_width_all(4)
	card_sb.set_corner_radius_all(34)
	card_sb.shadow_color = Color(0.02, 0.08, 0.14, 0.42)
	card_sb.shadow_size = 20
	card_sb.shadow_offset = Vector2(0, 8)
	_card.add_theme_stylebox_override("panel", card_sb)

	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.04, 0.16, 0.28, 1.0)
	frame_sb.border_color = Color(0.42, 0.78, 0.88, 0.9)
	frame_sb.set_border_width_all(3)
	frame_sb.set_corner_radius_all(22)
	frame_sb.set_content_margin_all(4)
	_arena_frame.add_theme_stylebox_override("panel", frame_sb)

	_style_pill_button(_close_btn, Color(0.22, 0.52, 0.62, 1.0), Color(0.98, 0.99, 1.0, 1.0))


func _style_progress_bar(fill_col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.82, 0.88, 0.9, 1.0)
	bg.set_corner_radius_all(12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(12)
	_progress_bar.add_theme_stylebox_override("background", bg)
	_progress_bar.add_theme_stylebox_override("fill", fill)


func _style_pill_button(btn: Button, bg: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_corner_radius_all(20)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.28)
	normal.set_border_width_all(2)
	normal.set_content_margin_all(10)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)

extends Node2D
## AA Rhythmic Boss Combat Controller ("Tidal Rhythm Clash").
## Gives every one of the 20 reef bosses a unique, thematic musical pattern of Taps, Rapid Double-Taps,
## and Directional Swipes (Left / Right / Up / Down) with crystal-clear visual cues, approaching timing rings,
## top pattern preview strip, glowing beat-path ribbons, and instant swipe/tap gesture recognition.

signal beat_judged(grade: String, world_pos: Vector2, is_swipe: bool, swipe_dir: Vector2, streak: int)
signal pattern_completed(perfect_count: int, great_count: int, miss_count: int, total_beats: int, world_center: Vector2)
signal rhythm_phase_ended()

const SWIPE_THRESHOLD_PX: float = 52.0
const DOUBLE_TAP_FOLLOWUP_WINDOW: float = 0.56
const BASE_PERFECT_WINDOW: float = 0.165
const BASE_GREAT_WINDOW: float = 0.34
const LATE_MISS_CUTOFF: float = -0.27
const TARGET_RADIUS: float = 68.0
const TAP_HIT_RADIUS: float = 185.0

const VFX_PARRY_RETICLE: Texture2D = preload("res://assets/sprites/vfx/vfx_parry_reticle.png")
const VFX_SHOCKWAVE: Texture2D = preload("res://assets/sprites/vfx/vfx_shockwave_ring.png")
const VFX_WATER_STREAM: Texture2D = preload("res://assets/sprites/vfx/vfx_water_stream.png")

var _tex_tap_orb: Texture2D = null
var _tex_double_orb: Texture2D = null
var _tex_swipe_arrow: Texture2D = null
var _tex_perfect_burst: Texture2D = null
var _default_font: Font = null
var _audio: Node = null

var _active: bool = false
var _boss_style: String = "crab"
var _pattern_title: String = ""
var _accent_color: Color = Color(1.0, 0.84, 0.28, 1.0)
var _is_enraged: bool = false
var _elapsed: float = 0.0
var _beat_sec: float = 0.62
var _approach_dur: float = 1.05
var _window_bonus: float = 0.0
var _arena_rect: Rect2 = Rect2(150.0, 410.0, 780.0, 820.0)
var _viewport_size: Vector2 = Vector2(1080.0, 1920.0)

var _beats: Array[Dictionary] = []
var _perfect_count: int = 0
var _great_count: int = 0
var _miss_count: int = 0
var _streak: int = 0
var _completion_delay: float = -1.0
var _banner_alpha: float = 0.0
var _miss_flash_alpha: float = 0.0
var _time: float = 0.0

# Gesture tracking state
var _touch_active: bool = false
var _touch_start: Vector2 = Vector2.ZERO
var _touch_cur: Vector2 = Vector2.ZERO
var _swipe_consumed: bool = false
var _slash_trails: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _callouts: Array[Dictionary] = []


func _ready() -> void:
	z_index = 260
	_default_font = ThemeDB.fallback_font
	_audio = get_node_or_null("/root/AudioManager")
	_load_rhythm_textures()


func _load_rhythm_textures() -> void:
	_tex_tap_orb = _safe_load_tex("res://assets/sprites/vfx/rhythm_tap_orb.png")
	_tex_double_orb = _safe_load_tex("res://assets/sprites/vfx/rhythm_double_orb.png")
	_tex_swipe_arrow = _safe_load_tex("res://assets/sprites/vfx/rhythm_swipe_arrow.png")
	_tex_perfect_burst = _safe_load_tex("res://assets/sprites/vfx/rhythm_perfect_burst.png")


func _safe_load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func reload_textures_if_needed() -> void:
	if _tex_tap_orb == null or _tex_double_orb == null or _tex_swipe_arrow == null or _tex_perfect_burst == null:
		_load_rhythm_textures()


func is_active() -> bool:
	return _active


func get_streak() -> int:
	return _streak


func reset_streak() -> void:
	_streak = 0


func update_layout(viewport_size: Vector2, water_top_y: float, sand_floor_y: float) -> void:
	_viewport_size = viewport_size
	var left_m: float = clampf(viewport_size.x * 0.145, 110.0, 170.0)
	var top_y: float = maxf(water_top_y + 185.0, 395.0)
	var bot_y: float = minf(sand_floor_y - 255.0, viewport_size.y - 470.0)
	if bot_y <= top_y + 220.0:
		bot_y = top_y + 220.0
	_arena_rect = Rect2(left_m, top_y, maxf(320.0, viewport_size.x - left_m * 2.0), bot_y - top_y)


func start_pattern(boss_style: String, enraged: bool, window_bonus_sec: float = 0.0) -> Dictionary:
	reload_textures_if_needed()
	_boss_style = boss_style
	_is_enraged = enraged
	_window_bonus = clampf(window_bonus_sec, 0.0, 0.14)
	_elapsed = 0.0
	_perfect_count = 0
	_great_count = 0
	_miss_count = 0
	_completion_delay = -1.0
	_touch_active = false
	_swipe_consumed = false
	_beats.clear()

	var def: Dictionary = get_boss_pattern_def(boss_style, enraged)
	_pattern_title = str(def.get("title", "TIDAL CLASH"))
	_accent_color = def.get("accent", Color(1.0, 0.84, 0.28, 1.0)) as Color
	var bpm: float = float(def.get("bpm", 104.0)) * (1.11 if enraged else 1.0)
	_beat_sec = 60.0 / clampf(bpm, 84.0, 152.0)
	_approach_dur = clampf(_beat_sec * 1.85, 0.88, 1.24)

	var steps: Array = def.get("steps", [])
	var cursor_time: float = _approach_dur + 0.16 # Generous visual lead-in on Beat #1
	for i: int in range(steps.size()):
		var st: Dictionary = steps[i]
		var kind: String = str(st.get("kind", "tap"))
		var norm: Vector2 = st.get("pos", Vector2(0.5, 0.5)) as Vector2
		var world_p := Vector2(
			_arena_rect.position.x + clampf(norm.x, 0.06, 0.94) * _arena_rect.size.x,
			_arena_rect.position.y + clampf(norm.y, 0.08, 0.92) * _arena_rect.size.y
		)
		var gap_beats: float = float(st.get("gap", 1.18))
		if i > 0:
			var prev_kind: String = str((steps[i - 1] as Dictionary).get("kind", "tap"))
			if prev_kind == "double":
				gap_beats = maxf(gap_beats, 1.55)
			cursor_time += _beat_sec * gap_beats
		_beats.append({
			"idx": i,
			"kind": kind,
			"pos": world_p,
			"hit_time": cursor_time,
			"status": "pending", # "pending", "double_wait", "perfect", "great", "miss"
			"taps_needed": 2 if kind == "double" else 1,
			"taps_done": 0,
			"followup_deadline": 0.0,
			"cued": false,
			"early_flash": 0.0,
		})

	_active = true
	_banner_alpha = 0.0
	queue_redraw()
	return {
		"title": _pattern_title,
		"summary": build_pattern_summary(steps),
		"total_beats": _beats.size(),
		"bpm": bpm,
	}


func cancel_pattern() -> void:
	_active = false
	_touch_active = false
	_swipe_consumed = false
	_beats.clear()
	_completion_delay = -1.0
	queue_redraw()


func build_pattern_summary(steps: Array) -> String:
	var parts: PackedStringArray = []
	for st_v: Variant in steps:
		var k: String = str((st_v as Dictionary).get("kind", "tap"))
		parts.append(_kind_short_icon(k))
	return " ".join(parts)


static func _kind_short_icon(kind: String) -> String:
	match kind:
		"double":
			return "2×"
		"swipe_left":
			return "←"
		"swipe_right":
			return "→"
		"swipe_up":
			return "↑"
		"swipe_down":
			return "↓"
		_:
			return "●"


static func _kind_label(kind: String, taps_left: int = 2) -> String:
	match kind:
		"double":
			return "2× TAP!" if taps_left >= 2 else "AGAIN!"
		"swipe_left":
			return "SWIPE ←"
		"swipe_right":
			return "SWIPE →"
		"swipe_up":
			return "SWIPE ↑"
		"swipe_down":
			return "SWIPE ↓"
		_:
			return "TAP!"


static func _kind_dir_vec(kind: String) -> Vector2:
	match kind:
		"swipe_left":
			return Vector2.LEFT
		"swipe_right":
			return Vector2.RIGHT
		"swipe_up":
			return Vector2.UP
		"swipe_down":
			return Vector2.DOWN
		_:
			return Vector2.ZERO


static func _is_swipe_kind(kind: String) -> bool:
	return kind.begins_with("swipe_")


func _process(delta: float) -> void:
	_time += delta
	if _miss_flash_alpha > 0.0:
		_miss_flash_alpha = maxf(0.0, _miss_flash_alpha - delta * 2.8)

	# Decay visual feedback FX even right after a pattern ends
	for bi: int in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[bi]
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			_bursts.remove_at(bi)
	for ci: int in range(_callouts.size() - 1, -1, -1):
		var c: Dictionary = _callouts[ci]
		c["life"] = float(c["life"]) - delta
		c["pos"] = (c["pos"] as Vector2) + Vector2(0.0, -58.0 * delta)
		if float(c["life"]) <= 0.0:
			_callouts.remove_at(ci)
	for ti: int in range(_slash_trails.size() - 1, -1, -1):
		var tr: Dictionary = _slash_trails[ti]
		tr["life"] = float(tr["life"]) - delta
		if float(tr["life"]) <= 0.0:
			_slash_trails.remove_at(ti)

	if not _active:
		if _banner_alpha > 0.0:
			_banner_alpha = maxf(0.0, _banner_alpha - delta * 5.0)
			queue_redraw()
		elif not _bursts.is_empty() or not _callouts.is_empty() or not _slash_trails.is_empty() or _miss_flash_alpha > 0.0:
			queue_redraw()
		return

	_banner_alpha = minf(1.0, _banner_alpha + delta * 6.5)
	_elapsed += delta

	# Trigger subtle metronome cue when each beat enters its approach window, and auto-miss expired beats
	var unresolved_count: int = 0
	for beat: Dictionary in _beats:
		var st: String = str(beat["status"])
		if float(beat["early_flash"]) > 0.0:
			beat["early_flash"] = maxf(0.0, float(beat["early_flash"]) - delta * 3.5)
		if st == "pending":
			unresolved_count += 1
			var hit_t: float = float(beat["hit_time"])
			var rem: float = hit_t - _elapsed
			if not bool(beat["cued"]) and rem <= _approach_dur:
				beat["cued"] = true
				if _audio != null:
					_audio.call("play_rhythm_beat_cue", int(beat["idx"]))
			if rem < LATE_MISS_CUTOFF - _window_bonus * 0.5:
				_resolve_beat(beat, "miss", "MISS!", Vector2.ZERO)
				unresolved_count -= 1
		elif st == "double_wait":
			unresolved_count += 1
			if _elapsed > float(beat["followup_deadline"]):
				_resolve_beat(beat, "miss", "TOO SLOW!", Vector2.ZERO)
				unresolved_count -= 1

	if unresolved_count <= 0:
		if _completion_delay < 0.0:
			_completion_delay = 0.28
		else:
			_completion_delay -= delta
			if _completion_delay <= 0.0:
				_finish_pattern()
				return

	queue_redraw()


func _finish_pattern() -> void:
	var total: int = _beats.size()
	var center := Vector2(_arena_rect.position.x + _arena_rect.size.x * 0.5, _arena_rect.position.y + _arena_rect.size.y * 0.45)
	_active = false
	_touch_active = false
	_swipe_consumed = false
	pattern_completed.emit(_perfect_count, _great_count, _miss_count, total, center)
	rhythm_phase_ended.emit()
	queue_redraw()


func handle_input_event(event: InputEvent) -> bool:
	## Returns true if the input event was consumed by the active Boss Rhythm Phase.
	if not _active:
		return false

	# Keep bottom HUD buttons (Tidal Heal, Reef Surge, Reef Rush, Flee Fight) tappable!
	var bottom_hud_cutoff: float = _viewport_size.y - 315.0
	var top_hud_cutoff: float = 160.0

	if event is InputEventScreenTouch:
		var se: InputEventScreenTouch = event as InputEventScreenTouch
		if se.pressed:
			if se.position.y > bottom_hud_cutoff or se.position.y < top_hud_cutoff:
				return false
			return _on_pointer_down(se.position)
		else:
			if _touch_active:
				_on_pointer_up(se.position)
				return true
			return false
	elif event is InputEventMouseButton:
		var me: InputEventMouseButton = event as InputEventMouseButton
		if me.button_index != MOUSE_BUTTON_LEFT:
			return false
		if me.pressed:
			if me.position.y > bottom_hud_cutoff or me.position.y < top_hud_cutoff:
				return false
			return _on_pointer_down(me.position)
		else:
			if _touch_active:
				_on_pointer_up(me.position)
				return true
			return false
	elif event is InputEventScreenDrag:
		if _touch_active:
			_on_pointer_drag((event as InputEventScreenDrag).position)
			return true
		return false
	elif event is InputEventMouseMotion:
		if _touch_active and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_on_pointer_drag((event as InputEventMouseMotion).position)
			return true
		return false
	return false


func _get_active_beat() -> Dictionary:
	for beat: Dictionary in _beats:
		var st: String = str(beat["status"])
		if st == "double_wait" or st == "pending":
			return beat
	return {}


func _on_pointer_down(pos: Vector2) -> bool:
	_touch_active = true
	_touch_start = pos
	_touch_cur = pos
	_swipe_consumed = false

	var beat: Dictionary = _get_active_beat()
	if beat.is_empty():
		return true

	var kind: String = str(beat["kind"])
	if _is_swipe_kind(kind):
		# Wait for drag motion to recognize directional swipe cleanly
		return true

	# TAP or 2x TAP beat!
	var st: String = str(beat["status"])
	var bpos: Vector2 = beat["pos"] as Vector2
	var perf_w: float = BASE_PERFECT_WINDOW + _window_bonus * 0.75
	var great_w: float = BASE_GREAT_WINDOW + _window_bonus

	if st == "double_wait":
		# 2nd tap of a 2x TAP!
		var dist_2: float = pos.distance_to(bpos)
		if dist_2 <= TAP_HIT_RADIUS * 1.45 or _arena_rect.grow(90.0).has_point(pos):
			beat["taps_done"] = 2
			var rem_follow: float = float(beat["followup_deadline"]) - _elapsed
			var grade2: String = "perfect" if rem_follow >= DOUBLE_TAP_FOLLOWUP_WINDOW * 0.35 else "great"
			_resolve_beat(beat, grade2, "PERFECT 2×!" if grade2 == "perfect" else "GREAT 2×!", Vector2.ZERO)
		return true

	var rem: float = float(beat["hit_time"]) - _elapsed
	var abs_rem: float = absf(rem)
	if rem > great_w:
		# Gently flash WAIT... instead of punishing eager early taps!
		if pos.distance_to(bpos) <= TAP_HIT_RADIUS:
			beat["early_flash"] = 1.0
		return true

	# Allow tapping directly on the orb OR anywhere inside the active arena when inside the hit window
	if pos.distance_to(bpos) > TAP_HIT_RADIUS * 1.35 and abs_rem > great_w:
		return true

	var grade: String = "perfect" if abs_rem <= perf_w else "great"
	if kind == "double":
		beat["taps_done"] = 1
		beat["status"] = "double_wait"
		beat["followup_deadline"] = _elapsed + DOUBLE_TAP_FOLLOWUP_WINDOW + _window_bonus
		if _audio != null:
			_audio.call("play_rhythm_hit", grade == "perfect", _streak, false)
		_spawn_burst(bpos, Color(1.0, 0.56, 0.94, 1.0), 115.0, false)
		_spawn_callout(bpos + Vector2(0.0, -56.0), "1 / 2!", Color(1.0, 0.82, 0.98, 1.0), 34)
		return true
	_resolve_beat(beat, grade, "PERFECT!" if grade == "perfect" else "GREAT!", Vector2.ZERO)
	return true


func _on_pointer_drag(pos: Vector2) -> void:
	_touch_cur = pos
	if _swipe_consumed:
		return
	var delta_v: Vector2 = pos - _touch_start
	if delta_v.length() < SWIPE_THRESHOLD_PX:
		return

	var beat: Dictionary = _get_active_beat()
	if beat.is_empty():
		return
	var kind: String = str(beat["kind"])
	if not _is_swipe_kind(kind):
		return

	var rem: float = float(beat["hit_time"]) - _elapsed
	var perf_w: float = BASE_PERFECT_WINDOW + _window_bonus * 0.80
	var great_w: float = BASE_GREAT_WINDOW + _window_bonus + 0.05 # Extra +50ms arcade forgiveness for swipes!

	if rem > great_w:
		beat["early_flash"] = 1.0
		_swipe_consumed = true
		return

	_swipe_consumed = true
	var swipe_dir: Vector2 = delta_v.normalized()
	var req_dir: Vector2 = _kind_dir_vec(kind)
	var dot_val: float = swipe_dir.dot(req_dir)
	var trail_col: Color = Color(0.45, 0.98, 1.0, 1.0) if dot_val >= 0.64 else Color(1.0, 0.34, 0.28, 1.0)
	_slash_trails.append({
		"from": _touch_start,
		"to": pos,
		"color": trail_col,
		"life": 0.32,
		"max_life": 0.32,
	})

	if dot_val < 0.64:
		# Swiped the wrong direction (> ~50 degrees off)
		_resolve_beat(beat, "wrong_dir", "WRONG WAY!", swipe_dir)
		return

	var abs_rem: float = absf(rem)
	if abs_rem <= perf_w:
		_resolve_beat(beat, "perfect", "PERFECT!", swipe_dir)
	else:
		_resolve_beat(beat, "great", "GREAT!", swipe_dir)


func _on_pointer_up(_pos: Vector2) -> void:
	_touch_active = false
	_swipe_consumed = false


func _resolve_beat(beat: Dictionary, grade: String, callout_text: String, swipe_dir: Vector2) -> void:
	var bpos: Vector2 = beat["pos"] as Vector2
	var is_swipe: bool = _is_swipe_kind(str(beat["kind"]))
	if grade == "perfect":
		beat["status"] = "perfect"
		_perfect_count += 1
		_streak += 1
		if _audio != null:
			_audio.call("play_rhythm_hit", true, _streak - 1, is_swipe)
		_spawn_burst(bpos, Color(1.0, 0.92, 0.32, 1.0), 175.0, true)
		_spawn_callout(bpos + Vector2(0.0, -54.0), callout_text, Color(1.0, 0.95, 0.38, 1.0), 42)
	elif grade == "great":
		beat["status"] = "great"
		_great_count += 1
		_streak += 1
		if _audio != null:
			_audio.call("play_rhythm_hit", false, _streak - 1, is_swipe)
		_spawn_burst(bpos, Color(0.42, 0.98, 1.0, 1.0), 140.0, false)
		_spawn_callout(bpos + Vector2(0.0, -50.0), callout_text, Color(0.54, 0.98, 1.0, 1.0), 36)
	else:
		beat["status"] = "miss"
		_miss_count += 1
		_streak = 0
		_miss_flash_alpha = 0.42
		if _audio != null:
			_audio.call("play_rhythm_miss")
		_spawn_burst(bpos, Color(1.0, 0.24, 0.18, 1.0), 150.0, false)
		_spawn_callout(bpos + Vector2(0.0, -50.0), callout_text, Color(1.0, 0.32, 0.26, 1.0), 38)
	beat_judged.emit(grade, bpos, is_swipe, swipe_dir, _streak)


func _spawn_burst(pos: Vector2, col: Color, max_r: float, is_perfect: bool) -> void:
	_bursts.append({
		"pos": pos,
		"color": col,
		"max_r": max_r,
		"is_perfect": is_perfect,
		"life": 0.38 if is_perfect else 0.28,
		"max_life": 0.38 if is_perfect else 0.28,
	})


func _spawn_callout(pos: Vector2, text: String, col: Color, font_size: int) -> void:
	_callouts.append({
		"pos": pos,
		"text": text,
		"color": col,
		"size": font_size,
		"life": 0.72,
		"max_life": 0.72,
	})


func _draw() -> void:
	var font: Font = _default_font if _default_font != null else ThemeDB.fallback_font

	# 1. Subtle Theater Focus Overlay & Red Miss Vignette Flash
	if _banner_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, _viewport_size), Color(0.02, 0.08, 0.15, 0.22 * _banner_alpha), true)
	if _miss_flash_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, _viewport_size), Color(0.95, 0.12, 0.10, _miss_flash_alpha), true)

	# 2. Top Pattern Sequence Preview Strip (centered right below Boss HP Banner)
	if _banner_alpha > 0.01 and not _beats.is_empty():
		_draw_pattern_strip(font)

	# 3. Active & Upcoming Beat Prompts + Connecting Guide Ribbon
	if _active and not _beats.is_empty():
		_draw_beat_connectors()
		# Draw in reverse order so the earliest active beat always sits crisp on top!
		for i: int in range(_beats.size() - 1, -1, -1):
			_draw_beat_prompt(_beats[i], font)

	# 4. Live Finger Swipe Trail (while dragging) + Post-Swipe Glowing Slash Ribbons
	if _touch_active and _touch_cur.distance_to(_touch_start) >= 12.0:
		_draw_swipe_ribbon(_touch_start, _touch_cur, Color(1.0, 0.94, 0.44, 0.85), 1.0)
	for tr: Dictionary in _slash_trails:
		var a: float = clampf(float(tr["life"]) / maxf(0.05, float(tr["max_life"])), 0.0, 1.0)
		var col: Color = tr["color"] as Color
		col.a *= a
		_draw_swipe_ribbon(tr["from"] as Vector2, tr["to"] as Vector2, col, a)

	# 5. Hit Starbursts
	for b: Dictionary in _bursts:
		var prog: float = 1.0 - clampf(float(b["life"]) / maxf(0.05, float(b["max_life"])), 0.0, 1.0)
		var a: float = 1.0 - prog
		var col: Color = b["color"] as Color
		col.a *= a
		var rad: float = lerpf(52.0, float(b["max_r"]), prog)
		var bp: Vector2 = b["pos"] as Vector2
		if bool(b["is_perfect"]) and _tex_perfect_burst != null:
			_draw_tex_centered(_tex_perfect_burst, bp, Vector2.ONE * (rad * 2.15), prog * 1.4, col)
		else:
			_draw_tex_centered(VFX_SHOCKWAVE, bp, Vector2.ONE * (rad * 2.0), prog * 1.8, col)

	# 6. Crisp Judgment Callouts ("PERFECT!", "GREAT!", "MISS!", "WRONG WAY!")
	if font != null:
		for c: Dictionary in _callouts:
			var a: float = clampf(float(c["life"]) / maxf(0.05, float(c["max_life"])) * 1.45, 0.0, 1.0)
			var cp: Vector2 = c["pos"] as Vector2
			var col: Color = c["color"] as Color
			var sz: int = int(c["size"])
			var txt: String = str(c["text"])
			draw_string(font, cp + Vector2(-170.0 + 3.0, 3.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 340.0, sz, Color(0.0, 0.0, 0.0, 0.85 * a))
			draw_string(font, cp + Vector2(-170.0, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 340.0, sz, Color(col.r, col.g, col.b, a))


func _draw_pattern_strip(font: Font) -> void:
	var strip_y: float = 286.0
	var count: int = _beats.size()
	var pill_w: float = 64.0
	var gap: float = 12.0
	var row_w: float = float(count) * pill_w + float(maxi(0, count - 1)) * gap
	var panel_w: float = maxf(460.0, row_w + 68.0)
	var panel_h: float = 104.0
	var panel_x: float = (_viewport_size.x - panel_w) * 0.5
	var a: float = _banner_alpha

	# Sleek dark ocean translucent ribbon card
	draw_rect(Rect2(panel_x - 3.0, strip_y - 3.0, panel_w + 6.0, panel_h + 6.0), Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.90 * a), true)
	draw_rect(Rect2(panel_x, strip_y, panel_w, panel_h), Color(0.05, 0.13, 0.22, 0.90 * a), true)

	if font != null:
		var streak_txt: String = ("  •  ★ %d STREAK!" % _streak) if _streak >= 2 else "  •  MATCH THE RHYTHM!"
		var header_txt: String = "♪ %s%s" % [_pattern_title, streak_txt]
		draw_string(font, Vector2(panel_x + 2.0, strip_y + 30.0), header_txt, HORIZONTAL_ALIGNMENT_CENTER, panel_w, 22, Color(0.0, 0.0, 0.0, 0.75 * a))
		draw_string(font, Vector2(panel_x, strip_y + 28.0), header_txt, HORIZONTAL_ALIGNMENT_CENTER, panel_w, 22, Color(1.0, 0.95, 0.66, a))

	var active_beat: Dictionary = _get_active_beat()
	var active_idx: int = int(active_beat.get("idx", -1)) if not active_beat.is_empty() else -1
	var start_x: float = (_viewport_size.x - row_w) * 0.5
	var pill_y: float = strip_y + 42.0
	var pill_h: float = 48.0

	for i: int in range(count):
		var beat: Dictionary = _beats[i]
		var st: String = str(beat["status"])
		var is_cur: bool = (i == active_idx)
		var px: float = start_x + float(i) * (pill_w + gap)
		var bg: Color
		var border: Color
		var glyph: String = _kind_short_icon(str(beat["kind"]))
		var glyph_col: Color = Color(1.0, 0.98, 0.92, a)

		if st == "perfect":
			bg = Color(0.18, 0.54, 0.24, 0.94 * a)
			border = Color(1.0, 0.92, 0.34, a)
			glyph = "✓"
			glyph_col = Color(1.0, 0.98, 0.68, a)
		elif st == "great":
			bg = Color(0.10, 0.48, 0.54, 0.92 * a)
			border = Color(0.46, 0.98, 1.0, a)
			glyph = "✓"
			glyph_col = Color(0.84, 1.0, 1.0, a)
		elif st == "miss":
			bg = Color(0.58, 0.12, 0.14, 0.94 * a)
			border = Color(1.0, 0.36, 0.30, a)
			glyph = "✗"
			glyph_col = Color(1.0, 0.78, 0.76, a)
		elif is_cur:
			var p: float = 0.85 + 0.15 * sin(_time * 16.0)
			bg = Color(0.24, 0.22, 0.08, 0.96 * a)
			border = Color(1.0, 0.92, 0.32, p * a)
			glyph_col = Color(1.0, 0.96, 0.46, a)
		else:
			bg = Color(0.10, 0.22, 0.34, 0.82 * a)
			border = Color(0.45, 0.78, 0.92, 0.58 * a)
			glyph_col = Color(0.82, 0.95, 1.0, 0.82 * a)

		var pad_b: float = 3.5 if is_cur else 2.0
		draw_rect(Rect2(px - pad_b, pill_y - pad_b, pill_w + pad_b * 2.0, pill_h + pad_b * 2.0), border, true)
		draw_rect(Rect2(px, pill_y, pill_w, pill_h), bg, true)
		if font != null:
			draw_string(font, Vector2(px, pill_y + 34.0), glyph, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 28, glyph_col)


func _draw_beat_connectors() -> void:
	# Draw a glowing guide path from the active beat to the very next pending beat
	var active_idx: int = -1
	for i: int in range(_beats.size()):
		var st: String = str(_beats[i]["status"])
		if st == "pending" or st == "double_wait":
			active_idx = i
			break
	if active_idx < 0 or active_idx + 1 >= _beats.size():
		return
	var p0: Vector2 = _beats[active_idx]["pos"] as Vector2
	var p1: Vector2 = _beats[active_idx + 1]["pos"] as Vector2
	var diff: Vector2 = p1 - p0
	var dist: float = diff.length()
	if dist < 24.0:
		return
	var dir_v: Vector2 = diff / dist
	var start_p: Vector2 = p0 + dir_v * 68.0
	var end_p: Vector2 = p1 - dir_v * 68.0
	if start_p.distance_to(end_p) <= 12.0:
		return

	# Dotted luminous guide trail + moving bead so player's eyes track next beat naturally
	var steps: int = maxi(4, int(start_p.distance_to(end_p) / 26.0))
	for s_i: int in range(steps + 1):
		var t: float = float(s_i) / float(steps)
		var pt: Vector2 = start_p.lerp(end_p, t)
		var pulse: float = 0.55 + 0.45 * sin(_time * 10.0 - t * 6.0)
		draw_circle(pt, 4.5 + pulse * 2.0, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.42 * pulse))
	var runner_t: float = fposmod(_time * 1.45, 1.0)
	var runner_p: Vector2 = start_p.lerp(end_p, runner_t)
	draw_circle(runner_p, 8.5, Color(1.0, 0.98, 0.72, 0.85))


func _draw_beat_prompt(beat: Dictionary, font: Font) -> void:
	var st: String = str(beat["status"])
	if st == "perfect" or st == "great" or st == "miss":
		return

	var pos: Vector2 = beat["pos"] as Vector2
	var kind: String = str(beat["kind"])
	var idx: int = int(beat["idx"])
	var hit_t: float = float(beat["hit_time"])
	var rem: float = hit_t - _elapsed

	# Show active beats plus a subtle preview of the next beat up to 1.8x approach early
	if st == "pending" and rem > _approach_dur * 1.65:
		return

	var is_preview: bool = (st == "pending" and rem > _approach_dur)
	var alpha: float = 0.36 if is_preview else clampf(1.0 - maxf(0.0, (rem - _approach_dur * 0.85) / (_approach_dur * 0.25)), 0.45, 1.0)
	var great_w: float = BASE_GREAT_WINDOW + _window_bonus
	var perf_w: float = BASE_PERFECT_WINDOW + _window_bonus * 0.75
	var in_hit_zone: bool = (st == "double_wait") or (absf(rem) <= great_w)
	var in_perfect_zone: bool = (st == "double_wait") or (absf(rem) <= perf_w)
	var pulse: float = (1.08 + 0.08 * sin(_time * 22.0)) if in_hit_zone else 1.0
	var base_scale: float = (0.76 if is_preview else 1.0) * pulse

	# 1. Soft dark backing halo so prompt pops sharply against colorful fish & boss art
	draw_circle(pos, TARGET_RADIUS * 1.12 * base_scale, Color(0.03, 0.08, 0.15, 0.62 * alpha))

	# 2. Target Hit Zone Ring (turns blazing emerald/gold when it's time to strike!)
	var ring_col: Color
	if in_perfect_zone:
		ring_col = Color(1.0, 0.96, 0.34, 0.98 * alpha)
	elif in_hit_zone:
		ring_col = Color(0.36, 1.0, 0.72, 0.95 * alpha)
	else:
		ring_col = Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.72 * alpha)
	draw_arc(pos, TARGET_RADIUS * base_scale, 0.0, TAU, 40, ring_col, 7.0 if in_hit_zone else 4.5, true)

	# 3. Center Hand-Painted Prompt Sprite (Tap Orb / 2x Orb / Directional Swipe Arrow)
	var sprite_sz: float = TARGET_RADIUS * 1.88 * base_scale
	if _is_swipe_kind(kind):
		var dir_v: Vector2 = _kind_dir_vec(kind)
		var rot: float = dir_v.angle()
		# Animated directional motion bar behind the arrow so direction is 100% unmistakable!
		var slide_t: float = fposmod(_time * 2.6, 1.0)
		var bar_start: Vector2 = pos - dir_v * (TARGET_RADIUS * 0.65)
		var bar_end: Vector2 = pos + dir_v * (TARGET_RADIUS * 0.85)
		draw_line(bar_start, bar_end, Color(0.45, 0.98, 1.0, 0.35 * alpha), 14.0 * base_scale, true)
		var ghost_p: Vector2 = bar_start.lerp(bar_end, slide_t)
		if _tex_swipe_arrow != null:
			_draw_tex_centered(_tex_swipe_arrow, ghost_p, Vector2.ONE * (sprite_sz * 0.62), rot, Color(0.48, 0.98, 1.0, (1.0 - slide_t) * 0.65 * alpha))
			var main_tint: Color = Color(1.0, 1.0, 0.85, alpha) if in_hit_zone else Color(1.0, 1.0, 1.0, alpha)
			_draw_tex_centered(_tex_swipe_arrow, pos + dir_v * (sin(_time * 12.0) * 6.0 * base_scale), Vector2.ONE * sprite_sz, rot, main_tint)
		else:
			_draw_fallback_arrow(pos, rot, TARGET_RADIUS * 0.72 * base_scale, ring_col)
	elif kind == "double":
		if _tex_double_orb != null:
			_draw_tex_centered(_tex_double_orb, pos, Vector2.ONE * sprite_sz, sin(_time * 5.0) * 0.08, Color(1.0, 1.0, 1.0, alpha))
		else:
			draw_circle(pos, TARGET_RADIUS * 0.72 * base_scale, Color(0.92, 0.32, 0.88, alpha))
			draw_arc(pos, TARGET_RADIUS * 0.52 * base_scale, 0.0, TAU, 28, Color(1.0, 0.92, 0.42, alpha), 4.0, true)
	else:
		if _tex_tap_orb != null:
			_draw_tex_centered(_tex_tap_orb, pos, Vector2.ONE * sprite_sz, _time * 0.35, Color(1.0, 1.0, 1.0, alpha))
		else:
			draw_circle(pos, TARGET_RADIUS * 0.70 * base_scale, Color(0.24, 0.86, 0.96, alpha))
			draw_arc(pos, TARGET_RADIUS * 0.45 * base_scale, 0.0, TAU, 24, Color(1.0, 0.94, 0.48, alpha), 4.0, true)

	# 4. Shrinking Approach Timing Ring (the unmistakable rhythm timing cue!)
	if not is_preview:
		if st == "double_wait":
			var rem_f: float = clampf((float(beat["followup_deadline"]) - _elapsed) / DOUBLE_TAP_FOLLOWUP_WINDOW, 0.0, 1.0)
			draw_arc(pos, TARGET_RADIUS * 1.18, -PI * 0.5, -PI * 0.5 + TAU * rem_f, 36, Color(1.0, 0.52, 0.95, 0.98), 8.0, true)
		else:
			var t_norm: float = clampf(rem / maxf(0.1, _approach_dur), 0.0, 1.0)
			var approach_r: float = lerpf(TARGET_RADIUS, TARGET_RADIUS * 2.48, t_norm)
			var app_col: Color
			if in_perfect_zone:
				app_col = Color(1.0, 0.96, 0.36, 1.0)
			elif in_hit_zone:
				app_col = Color(0.38, 1.0, 0.76, 0.96)
			else:
				app_col = Color(1.0, 0.96, 0.86, clampf(1.15 - t_norm * 0.65, 0.35, 0.95))
			# Paint sleek outer timing reticle + crisp concentric ring
			if VFX_PARRY_RETICLE != null:
				_draw_tex_centered(VFX_PARRY_RETICLE, pos, Vector2.ONE * (approach_r * 2.08), _time * 0.9, Color(app_col.r, app_col.g, app_col.b, app_col.a * 0.68))
			draw_arc(pos, approach_r, 0.0, TAU, 44, app_col, 7.5 if in_hit_zone else 5.5, true)

	# 5. Sequence Order Badge (#1, #2, #3...) in top-left of prompt + Crisp Action Label below
	if font != null:
		var badge_p: Vector2 = pos + Vector2(-TARGET_RADIUS * 0.82 * base_scale, -TARGET_RADIUS * 0.82 * base_scale)
		draw_circle(badge_p, 21.0 * base_scale, Color(0.08, 0.16, 0.28, 0.95 * alpha))
		draw_arc(badge_p, 21.0 * base_scale, 0.0, TAU, 20, ring_col, 3.0, true)
		var num_s: String = str(idx + 1)
		draw_string(font, badge_p + Vector2(-20.0, 9.0 * base_scale), num_s, HORIZONTAL_ALIGNMENT_CENTER, 40.0, int(24.0 * base_scale), Color(1.0, 0.98, 0.84, alpha))

		if not is_preview:
			var taps_left: int = int(beat["taps_needed"]) - int(beat["taps_done"])
			var lbl: String = "WAIT..." if float(beat["early_flash"]) > 0.05 else _kind_label(kind, taps_left)
			var lbl_y: float = pos.y + TARGET_RADIUS * base_scale + 34.0
			var pill_w: float = 148.0
			var pill_h: float = 36.0
			draw_rect(Rect2(pos.x - pill_w * 0.5 - 2.0, lbl_y - 26.0 - 2.0, pill_w + 4.0, pill_h + 4.0), Color(ring_col.r, ring_col.g, ring_col.b, 0.92 * alpha), true)
			draw_rect(Rect2(pos.x - pill_w * 0.5, lbl_y - 26.0, pill_w, pill_h), Color(0.06, 0.12, 0.22, 0.90 * alpha), true)
			var lbl_col: Color = Color(1.0, 0.96, 0.44, alpha) if in_hit_zone else Color(0.92, 0.98, 1.0, alpha)
			draw_string(font, Vector2(pos.x - pill_w * 0.5, lbl_y + 1.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 23, lbl_col)


func _draw_swipe_ribbon(p0: Vector2, p1: Vector2, col: Color, alpha: float) -> void:
	var seg: Vector2 = p1 - p0
	var length: float = seg.length()
	if length < 8.0:
		return
	var mid: Vector2 = (p0 + p1) * 0.5
	var ang: float = seg.angle()
	if VFX_WATER_STREAM != null:
		draw_set_transform(mid, ang, Vector2.ONE)
		draw_texture_rect(VFX_WATER_STREAM, Rect2(-length * 0.58, -32.0, length * 1.16, 64.0), false, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.92 * alpha), 7.0 * alpha, true)
	draw_circle(p1, 14.0 * alpha, col)


func _draw_tex_centered(tex: Texture2D, center: Vector2, sz: Vector2, rot: float, tint: Color) -> void:
	if tex == null or tint.a <= 0.01:
		return
	draw_set_transform(center, rot, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fallback_arrow(center: Vector2, rot: float, r: float, col: Color) -> void:
	draw_set_transform(center, rot, Vector2.ONE)
	var pts := PackedVector2Array([
		Vector2(-r * 0.7, -r * 0.32),
		Vector2(0.0, -r * 0.32),
		Vector2(0.0, -r * 0.72),
		Vector2(r * 0.85, 0.0),
		Vector2(0.0, r * 0.72),
		Vector2(0.0, r * 0.32),
		Vector2(-r * 0.7, r * 0.32),
	])
	draw_colored_polygon(pts, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func get_boss_pattern_def(boss_style: String, enraged: bool) -> Dictionary:
	## Unique rhythmic signature for ALL 20 Reef Bosses!
	## Each boss has distinct BPM, theme color, choreography, and an Enraged Encore beat below 50% HP.
	var title: String = "PINCER BEAT"
	var bpm: float = 96.0
	var accent: Color = Color(1.0, 0.62, 0.24, 1.0)
	var steps: Array[Dictionary] = []

	match boss_style:
		"crab":
			# #1 Giant Reef Crab: Left claw, right claw, downward pincer slam!
			title = "PINCER BEAT"
			bpm = 94.0
			accent = Color(1.0, 0.46, 0.26, 1.0)
			steps = [
				{"kind": "tap", "pos": Vector2(0.26, 0.56), "gap": 1.25},
				{"kind": "tap", "pos": Vector2(0.74, 0.56), "gap": 1.25},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.42), "gap": 1.25},
			]
			if enraged:
				steps.append({"kind": "tap", "pos": Vector2(0.50, 0.64), "gap": 1.15})

		"shark":
			# #2 Reef Shark: Sweep right, bite center, snap back left!
			title = "JAWS SNAP"
			bpm = 102.0
			accent = Color(1.0, 0.30, 0.28, 1.0)
			steps = [
				{"kind": "swipe_right", "pos": Vector2(0.28, 0.46), "gap": 1.20},
				{"kind": "tap", "pos": Vector2(0.50, 0.56), "gap": 1.15},
				{"kind": "swipe_left", "pos": Vector2(0.72, 0.46), "gap": 1.20},
			]
			if enraged:
				steps.append({"kind": "swipe_right", "pos": Vector2(0.50, 0.38), "gap": 1.15})

		"squid":
			# #3 Abyssal Squid: Ink pulse, upward jet, twin ink bursts!
			title = "INK PULSE"
			bpm = 100.0
			accent = Color(0.76, 0.42, 1.0, 1.0)
			steps = [
				{"kind": "tap", "pos": Vector2(0.50, 0.62), "gap": 1.20},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.38), "gap": 1.20},
				{"kind": "tap", "pos": Vector2(0.28, 0.48), "gap": 1.15},
				{"kind": "tap", "pos": Vector2(0.72, 0.48), "gap": 1.10},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.54), "gap": 1.15})

		"spearfish":
			# #4 Lightning Spearfish: Blazing zigzag lightning thrusts!
			title = "THUNDER THRUST"
			bpm = 114.0
			accent = Color(1.0, 0.92, 0.30, 1.0)
			steps = [
				{"kind": "swipe_right", "pos": Vector2(0.24, 0.36), "gap": 1.15},
				{"kind": "swipe_left", "pos": Vector2(0.76, 0.52), "gap": 1.15},
				{"kind": "swipe_right", "pos": Vector2(0.26, 0.68), "gap": 1.15},
			]
			if enraged:
				steps.append({"kind": "tap", "pos": Vector2(0.50, 0.48), "gap": 1.10})

		"kraken":
			# #5 Deep Kraken: Rising seafloor tentacles + crushing slam!
			title = "TENTACLE DRUM"
			bpm = 104.0
			accent = Color(0.96, 0.32, 0.66, 1.0)
			steps = [
				{"kind": "swipe_up", "pos": Vector2(0.24, 0.66), "gap": 1.20},
				{"kind": "swipe_up", "pos": Vector2(0.76, 0.66), "gap": 1.15},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.30), "gap": 1.20},
				{"kind": "tap", "pos": Vector2(0.50, 0.64), "gap": 1.15},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.28, 0.42), "gap": 1.15})

		"moray":
			# #6 Venomous Moray: Coiling ambush snaps left & right!
			title = "FANG STRIKE"
			bpm = 110.0
			accent = Color(0.30, 0.96, 0.44, 1.0)
			steps = [
				{"kind": "swipe_left", "pos": Vector2(0.72, 0.42), "gap": 1.18},
				{"kind": "tap", "pos": Vector2(0.30, 0.46), "gap": 1.10},
				{"kind": "swipe_right", "pos": Vector2(0.28, 0.64), "gap": 1.18},
				{"kind": "tap", "pos": Vector2(0.70, 0.62), "gap": 1.10},
			]
			if enraged:
				steps.append({"kind": "swipe_left", "pos": Vector2(0.50, 0.52), "gap": 1.15})

		"hammerhead":
			# #7 Hammerhead Titan: Armored steel ram + downward crush!
			title = "STEEL RAM"
			bpm = 108.0
			accent = Color(0.46, 0.88, 1.0, 1.0)
			steps = [
				{"kind": "tap", "pos": Vector2(0.26, 0.48), "gap": 1.18},
				{"kind": "swipe_right", "pos": Vector2(0.48, 0.42), "gap": 1.18},
				{"kind": "swipe_down", "pos": Vector2(0.74, 0.52), "gap": 1.18},
				{"kind": "tap", "pos": Vector2(0.50, 0.66), "gap": 1.12},
			]
			if enraged:
				steps.append({"kind": "swipe_left", "pos": Vector2(0.50, 0.46), "gap": 1.12})

		"jellyfish":
			# #8 Voltaic Jellyfish: Electric pulse cadence!
			title = "ARC CADENCE"
			bpm = 112.0
			accent = Color(0.74, 0.56, 1.0, 1.0)
			steps = [
				{"kind": "tap", "pos": Vector2(0.30, 0.40), "gap": 1.12},
				{"kind": "tap", "pos": Vector2(0.70, 0.40), "gap": 1.08},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.60), "gap": 1.18},
				{"kind": "tap", "pos": Vector2(0.50, 0.34), "gap": 1.10},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.54), "gap": 1.15},
			]
			if enraged:
				steps.append({"kind": "tap", "pos": Vector2(0.50, 0.48), "gap": 1.08})

		"magma_lobster":
			# #9 Magma Lobster: Volcanic ground hammers & upward eruption!
			title = "VOLCANIC HAMMER"
			bpm = 108.0
			accent = Color(1.0, 0.48, 0.14, 1.0)
			steps = [
				{"kind": "swipe_down", "pos": Vector2(0.30, 0.46), "gap": 1.20},
				{"kind": "tap", "pos": Vector2(0.50, 0.64), "gap": 1.12},
				{"kind": "swipe_down", "pos": Vector2(0.70, 0.46), "gap": 1.20},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.56), "gap": 1.18},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.42), "gap": 1.15})

		"orca":
			# #10 Abyssal Orca: Breach skyward, soar across, crash down!
			title = "TIDAL BREACH"
			bpm = 114.0
			accent = Color(0.42, 0.94, 1.0, 1.0)
			steps = [
				{"kind": "swipe_up", "pos": Vector2(0.24, 0.66), "gap": 1.18},
				{"kind": "swipe_right", "pos": Vector2(0.50, 0.34), "gap": 1.18},
				{"kind": "swipe_down", "pos": Vector2(0.76, 0.58), "gap": 1.18},
				{"kind": "tap", "pos": Vector2(0.50, 0.64), "gap": 1.12},
			]
			if enraged:
				steps.append({"kind": "swipe_left", "pos": Vector2(0.50, 0.46), "gap": 1.15})

		"nautilus":
			# #11 Crystalline Nautilus: Clockwise 4-point Prism Spiral!
			title = "PRISM WALTZ"
			bpm = 116.0
			accent = Color(0.54, 0.96, 1.0, 1.0)
			steps = [
				{"kind": "swipe_right", "pos": Vector2(0.50, 0.30), "gap": 1.16},
				{"kind": "swipe_down", "pos": Vector2(0.76, 0.52), "gap": 1.16},
				{"kind": "swipe_left", "pos": Vector2(0.50, 0.72), "gap": 1.16},
				{"kind": "swipe_up", "pos": Vector2(0.24, 0.52), "gap": 1.16},
			]
			if enraged:
				steps.append({"kind": "tap", "pos": Vector2(0.50, 0.50), "gap": 1.10})

		"sawshark":
			# #12 Spectral Sawshark: Relentless back-and-forth sawblade!
			title = "RIPTIDE SAW"
			bpm = 120.0
			accent = Color(0.30, 0.98, 0.90, 1.0)
			steps = [
				{"kind": "swipe_left", "pos": Vector2(0.72, 0.38), "gap": 1.15},
				{"kind": "swipe_right", "pos": Vector2(0.28, 0.50), "gap": 1.12},
				{"kind": "tap", "pos": Vector2(0.50, 0.50), "gap": 1.08},
				{"kind": "swipe_left", "pos": Vector2(0.72, 0.64), "gap": 1.12},
				{"kind": "swipe_right", "pos": Vector2(0.28, 0.64), "gap": 1.12},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.44), "gap": 1.12})

		"sea_turtle":
			# #13 Ancient Sea Turtle: Heavy double-tap shell quakes!
			title = "TECTONIC QUAKE"
			bpm = 98.0
			accent = Color(0.94, 0.78, 0.32, 1.0)
			steps = [
				{"kind": "double", "pos": Vector2(0.30, 0.52), "gap": 1.25},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.42), "gap": 1.55},
				{"kind": "double", "pos": Vector2(0.70, 0.52), "gap": 1.25},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.64), "gap": 1.55},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.48), "gap": 1.20})

		"phoenix_ray":
			# #14 Solar Phoenix Ray: Radiant flaming wingbeats!
			title = "SUNFLARE WINGS"
			bpm = 122.0
			accent = Color(1.0, 0.66, 0.16, 1.0)
			steps = [
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.64), "gap": 1.15},
				{"kind": "swipe_left", "pos": Vector2(0.26, 0.44), "gap": 1.14},
				{"kind": "swipe_right", "pos": Vector2(0.74, 0.44), "gap": 1.14},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.34), "gap": 1.14},
				{"kind": "tap", "pos": Vector2(0.50, 0.54), "gap": 1.10},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.44), "gap": 1.12})

		"leviathan":
			# #15 Abyssal Leviathan: Full Maelstrom spiral + twin-tap roar!
			title = "MAELSTROM SYMPHONY"
			bpm = 122.0
			accent = Color(0.58, 0.86, 1.0, 1.0)
			steps = [
				{"kind": "swipe_right", "pos": Vector2(0.50, 0.30), "gap": 1.14},
				{"kind": "swipe_down", "pos": Vector2(0.76, 0.50), "gap": 1.14},
				{"kind": "swipe_left", "pos": Vector2(0.50, 0.70), "gap": 1.14},
				{"kind": "swipe_up", "pos": Vector2(0.24, 0.50), "gap": 1.14},
				{"kind": "double", "pos": Vector2(0.50, 0.50), "gap": 1.20},
			]
			if enraged:
				steps.append({"kind": "swipe_down", "pos": Vector2(0.50, 0.44), "gap": 1.55})

		"frost_narwhal":
			# #16 Glacial Narwhal: Piercing frost aurora thrusts!
			title = "AURORA LANCE"
			bpm = 124.0
			accent = Color(0.62, 0.96, 1.0, 1.0)
			steps = [
				{"kind": "swipe_right", "pos": Vector2(0.24, 0.42), "gap": 1.14},
				{"kind": "tap", "pos": Vector2(0.50, 0.42), "gap": 1.08},
				{"kind": "swipe_left", "pos": Vector2(0.76, 0.56), "gap": 1.14},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.66), "gap": 1.14},
				{"kind": "swipe_right", "pos": Vector2(0.30, 0.34), "gap": 1.14},
			]
			if enraged:
				steps.append({"kind": "tap", "pos": Vector2(0.72, 0.36), "gap": 1.08})

		"celestial_whale":
			# #17 Astral Reef Titan: Cosmic gravity waves + double-pulse!
			title = "SUPERNOVA PULSE"
			bpm = 116.0
			accent = Color(0.72, 0.76, 1.0, 1.0)
			steps = [
				{"kind": "double", "pos": Vector2(0.50, 0.50), "gap": 1.20},
				{"kind": "swipe_up", "pos": Vector2(0.30, 0.60), "gap": 1.55},
				{"kind": "swipe_down", "pos": Vector2(0.70, 0.40), "gap": 1.16},
				{"kind": "swipe_right", "pos": Vector2(0.28, 0.48), "gap": 1.16},
				{"kind": "double", "pos": Vector2(0.72, 0.52), "gap": 1.18},
			]
			if enraged:
				steps.append({"kind": "swipe_up", "pos": Vector2(0.50, 0.46), "gap": 1.55})

		"abyssal_hydra":
			# #18 Abyssal Reef Hydra: Three-headed fan barrage!
			title = "TRI-HEAD BARRAGE"
			bpm = 126.0
			accent = Color(0.28, 0.98, 0.56, 1.0)
			steps = [
				{"kind": "swipe_left", "pos": Vector2(0.24, 0.46), "gap": 1.14},
				{"kind": "swipe_up", "pos": Vector2(0.50, 0.34), "gap": 1.12},
				{"kind": "swipe_right", "pos": Vector2(0.76, 0.46), "gap": 1.12},
				{"kind": "tap", "pos": Vector2(0.32, 0.64), "gap": 1.08},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.52), "gap": 1.14},
				{"kind": "tap", "pos": Vector2(0.68, 0.64), "gap": 1.08},
			]
			if enraged:
				steps.append({"kind": "swipe_left", "pos": Vector2(0.50, 0.46), "gap": 1.12})

		"chronos_octopus":
			# #19 Chronos Star Octopus: Tick-tock clockwork syncopation!
			title = "CLOCKWORK TEMPO"
			bpm = 128.0
			accent = Color(0.88, 0.64, 1.0, 1.0)
			steps = [
				{"kind": "tap", "pos": Vector2(0.50, 0.32), "gap": 1.10},
				{"kind": "swipe_right", "pos": Vector2(0.74, 0.44), "gap": 1.12},
				{"kind": "tap", "pos": Vector2(0.74, 0.64), "gap": 1.10},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.72), "gap": 1.12},
				{"kind": "tap", "pos": Vector2(0.26, 0.64), "gap": 1.10},
				{"kind": "swipe_left", "pos": Vector2(0.26, 0.44), "gap": 1.12},
			]
			if enraged:
				steps.append({"kind": "swipe_up", "pos": Vector2(0.50, 0.50), "gap": 1.14})

		"primordial_sovereign":
			# #20 Primordial Ocean Sovereign: Grand Elemental Constellation Finale!
			title = "CATACLYSM FINALE"
			bpm = 130.0
			accent = Color(1.0, 0.88, 0.32, 1.0)
			steps = [
				{"kind": "swipe_up", "pos": Vector2(0.24, 0.66), "gap": 1.14},
				{"kind": "swipe_right", "pos": Vector2(0.50, 0.28), "gap": 1.14},
				{"kind": "swipe_down", "pos": Vector2(0.76, 0.52), "gap": 1.14},
				{"kind": "swipe_left", "pos": Vector2(0.50, 0.74), "gap": 1.14},
				{"kind": "double", "pos": Vector2(0.30, 0.44), "gap": 1.18},
				{"kind": "swipe_down", "pos": Vector2(0.70, 0.40), "gap": 1.55},
			]
			if enraged:
				steps.append({"kind": "double", "pos": Vector2(0.50, 0.66), "gap": 1.22})

		_:
			steps = [
				{"kind": "tap", "pos": Vector2(0.32, 0.52), "gap": 1.20},
				{"kind": "tap", "pos": Vector2(0.68, 0.52), "gap": 1.20},
				{"kind": "swipe_down", "pos": Vector2(0.50, 0.44), "gap": 1.20},
			]

	return {
		"title": title,
		"bpm": bpm,
		"accent": accent,
		"steps": steps,
	}

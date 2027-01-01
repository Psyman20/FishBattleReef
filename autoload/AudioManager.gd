extends Node
## Procedural cozy sound-effect synthesizer & polyphonic player for Fish Battle Reef.
## Generates warm 16-bit PCM AudioStreamWAV clips at startup with zero external audio asset dependencies.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12
const MUSIC_POOL_SIZE: int = 10

var sound_enabled: bool = true
var music_enabled: bool = true
var haptics_enabled: bool = true

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _music_players: Array[AudioStreamPlayer] = []
var _next_music_idx: int = 0
var _ambient_player: AudioStreamPlayer = null
var _clips: Dictionary = {} # String -> AudioStreamWAV
var _music_insts: Dictionary = {} # String -> AudioStreamWAV
var _last_played_msec: Dictionary = {} # String -> int
var _last_haptic_msec: int = -1000
var _is_mobile: bool = false
var _game_state: Node = null

var _music_mode: String = "reef" # "reef" or "boss"
var _boss_enraged: bool = false
var _music_paused: bool = false
var _music_step_accum: float = 0.0
var _music_step: int = 0
var _music_bar_cycle: int = 0
var _music_gain: float = 1.0 # 0..1 smooth fade envelope
var _music_fade_target: float = 1.0


func _ready() -> void:
	_is_mobile = OS.get_name() == "Android" or OS.get_name() == "iOS"
	_game_state = get_node_or_null("/root/GameState")
	for _i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	for _j: int in range(MUSIC_POOL_SIZE):
		var mp := AudioStreamPlayer.new()
		mp.bus = "Master"
		add_child(mp)
		_music_players.append(mp)
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = "Master"
	add_child(_ambient_player)
	_generate_all_clips()
	_generate_music_instruments()
	_update_ambient_playback()


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for mp: AudioStreamPlayer in _music_players:
		if is_instance_valid(mp):
			mp.stop()
			mp.stream = null
	if is_instance_valid(_ambient_player):
		_ambient_player.stop()
		_ambient_player.stream = null
	_clips.clear()
	_music_insts.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_music_paused = true
		_stop_all_music_players()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_music_paused = false
		_update_ambient_playback()


func _process(delta: float) -> void:
	if _music_paused or not music_enabled:
		if _ambient_player != null and _ambient_player.playing:
			_ambient_player.stop()
		return

	_update_ambient_playback()

	# Smooth fade-in after mode transition or unmute
	_music_gain = move_toward(_music_gain, _music_fade_target, delta * 2.2)

	# Keep underwater ocean pad gently softer during intense boss battles
	if _ambient_player != null:
		var target_amb_db: float = -22.5 if _music_mode == "boss" else -16.5
		_ambient_player.volume_db = lerpf(-48.0, target_amb_db, _music_gain)

	var night_g: float = 0.0
	if _game_state != null and _game_state.get("night_glow") != null:
		night_g = clampf(float(_game_state.get("night_glow")), 0.0, 1.0)

	var bpm: float
	if _music_mode == "boss":
		bpm = 152.0 if _boss_enraged else 136.0
	else:
		bpm = lerpf(84.0, 75.0, night_g)

	var step_dur: float = 60.0 / bpm / 4.0 # 16th-note grid
	_music_step_accum += delta
	while _music_step_accum >= step_dur:
		_music_step_accum -= step_dur
		if _music_mode == "boss":
			_step_boss_music(_music_step)
			_music_step = (_music_step + 1) % 32
		else:
			_step_reef_music(_music_step, night_g)
			_music_step += 1
			if _music_step >= 64:
				_music_step = 0
				_music_bar_cycle = (_music_bar_cycle + 1) % 4


func set_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	if not sound_enabled:
		for p: AudioStreamPlayer in _players:
			if p.playing:
				p.stop()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if not music_enabled:
		_stop_all_music_players()
	else:
		_music_gain = 0.0
		_music_fade_target = 1.0
		_update_ambient_playback()


func set_music_mode(mode: String) -> void:
	var target: String = "boss" if mode == "boss" else "reef"
	if _music_mode == target:
		return
	_music_mode = target
	if target == "reef":
		_boss_enraged = false
	_music_step = 0
	_music_step_accum = 0.0
	_music_gain = 0.15
	_music_fade_target = 1.0
	for mp: AudioStreamPlayer in _music_players:
		if mp.playing:
			mp.stop()


func set_boss_enraged(enraged: bool) -> void:
	_boss_enraged = enraged


func _stop_all_music_players() -> void:
	for mp: AudioStreamPlayer in _music_players:
		if mp.playing:
			mp.stop()
	if _ambient_player != null and _ambient_player.playing:
		_ambient_player.stop()


func _update_ambient_playback() -> void:
	if _ambient_player == null or _music_paused or not music_enabled:
		return
	var amb: AudioStreamWAV = _music_insts.get("ocean_pad", null) as AudioStreamWAV
	if amb != null and not _ambient_player.playing:
		_ambient_player.stream = amb
		_ambient_player.volume_db = -18.0
		_ambient_player.play()


func set_haptics_enabled(enabled: bool) -> void:
	haptics_enabled = enabled


func vibrate(duration_ms: int, amplitude: float = -1.0, min_gap_ms: int = 55) -> void:
	## Triggers a throttled mobile haptic pulse (safe no-op on desktop).
	if not haptics_enabled or not _is_mobile:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_haptic_msec < min_gap_ms:
		return
	_last_haptic_msec = now
	Input.vibrate_handheld(maxi(8, duration_ms), amplitude)


func play_haptic_light() -> void:
	vibrate(14, 0.30, 60)


func play_haptic_medium() -> void:
	vibrate(26, 0.58, 95)


func play_haptic_heavy() -> void:
	vibrate(46, 0.90, 140)


func play_haptic_celebrate() -> void:
	if not haptics_enabled or not _is_mobile:
		return
	vibrate(24, 0.62, 120)
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.create_timer(0.095).timeout.connect(func() -> void:
			if haptics_enabled and _is_mobile:
				Input.vibrate_handheld(46, 0.95)
		)


func play_water_plop() -> void:
	_play_clip("water_plop", -6.0, 0.08, 0.05)
	play_haptic_light()


func play_fish_chomp() -> void:
	_play_clip("fish_chomp", -8.0, 0.1, 0.05)


func play_bubble_pop(is_pearl: bool = false) -> void:
	if is_pearl:
		_play_clip("pearl_pop", -4.0, 0.04, 0.04)
		play_haptic_medium()
	else:
		_play_clip("coin_pop", -6.0, 0.07, 0.04)
		play_haptic_light()


func play_fish_grow() -> void:
	_play_clip("fish_grow", -4.5, 0.02, 0.15)
	play_haptic_medium()


func play_ui_tap() -> void:
	_play_clip("ui_tap", -9.0, 0.05, 0.03)
	play_haptic_light()


func play_purchase() -> void:
	_play_clip("purchase", -5.0, 0.03, 0.08)
	play_haptic_medium()


func play_clam_open() -> void:
	_play_clip("clam_open", -12.0, 0.04, 0.4)


func play_boss_appear() -> void:
	_play_clip("boss_appear", -3.0, 0.02, 0.3)
	play_haptic_heavy()


func play_fish_hit_boss() -> void:
	_play_clip("fish_hit", -9.0, 0.14, 0.06)


func play_crit_hit() -> void:
	_play_clip("fish_hit", -4.5, 0.06, 0.05)
	_play_clip("stun_hit", -11.0, 0.10, 0.06)
	play_haptic_light()


func play_boss_pinch() -> void:
	_play_clip("boss_pinch", -4.5, 0.07, 0.1)
	vibrate(22, 0.52, 160)


func play_fish_die() -> void:
	_play_clip("fish_die", -5.0, 0.03, 0.12)
	play_haptic_heavy()


func play_boss_victory() -> void:
	_play_clip("boss_victory", -1.5, 0.0, 0.35)
	if haptics_enabled and _is_mobile:
		vibrate(42, 0.88, 50)
		var tree: SceneTree = get_tree()
		if tree != null:
			for pulse: Array in [[0.18, 22, 0.55], [0.42, 42, 0.85], [0.78, 26, 0.65], [1.04, 75, 1.0]]:
				var delay_s: float = float(pulse[0])
				var dur_ms: int = int(pulse[1])
				var amp: float = float(pulse[2])
				tree.create_timer(delay_s).timeout.connect(func() -> void:
					if haptics_enabled and _is_mobile:
						Input.vibrate_handheld(dur_ms, amp)
				)


func play_bottle_collect(is_double: bool = false) -> void:
	if is_double:
		_play_clip("bottle_2x", -3.5, 0.0, 0.15)
		play_haptic_celebrate()
	else:
		_play_clip("bottle_1x", -4.5, 0.0, 0.15)
		play_haptic_medium()


func play_relic_unlock() -> void:
	_play_clip("relic_unlock", -3.5, 0.0, 0.12)
	play_haptic_celebrate()


func play_shiny_hatch() -> void:
	_play_clip("shiny_hatch", -2.5, 0.0, 0.15)
	play_haptic_celebrate()


func play_collection_mastered() -> void:
	_play_clip("collection_mastered", -1.5, 0.0, 0.35)
	if haptics_enabled and _is_mobile:
		vibrate(18, 0.45, 50)
		var tree: SceneTree = get_tree()
		if tree != null:
			for pulse: Array in [[0.125, 18, 0.50], [0.25, 18, 0.55], [0.375, 36, 0.80], [0.91, 68, 1.0]]:
				var delay_s: float = float(pulse[0])
				var dur_ms: int = int(pulse[1])
				var amp: float = float(pulse[2])
				tree.create_timer(delay_s).timeout.connect(func() -> void:
					if haptics_enabled and _is_mobile:
						Input.vibrate_handheld(dur_ms, amp)
				)


func play_firework_pop() -> void:
	_play_clip("firework_pop", -7.0, 0.14, 0.08)
	play_haptic_light()


func play_egg_wobble_buildup(rarity_tier: int = 0) -> void:
	if rarity_tier >= 2:
		_play_clip("egg_wobble_epic", -4.0, 0.0, 0.25)
		if haptics_enabled and _is_mobile:
			vibrate(14, 0.35, 45)
			var tree: SceneTree = get_tree()
			if tree != null:
				for pulse: Array in [[0.24, 18, 0.50], [0.48, 22, 0.68], [0.68, 28, 0.82]]:
					var delay_s: float = float(pulse[0])
					var dur_ms: int = int(pulse[1])
					var amp: float = float(pulse[2])
					tree.create_timer(delay_s).timeout.connect(func() -> void:
						if haptics_enabled and _is_mobile:
							Input.vibrate_handheld(dur_ms, amp)
					)
	else:
		_play_clip("egg_wobble_cozy", -5.5, 0.03, 0.20)
		play_haptic_light()


func play_egg_hatch_reveal(rarity_tier: int = 0) -> void:
	if rarity_tier >= 3:
		_play_clip("hatch_epic", -1.5, 0.0, 0.25)
		if haptics_enabled and _is_mobile:
			vibrate(52, 0.95, 50)
			var tree: SceneTree = get_tree()
			if tree != null:
				for pulse: Array in [[0.14, 24, 0.65], [0.34, 40, 0.85], [0.62, 65, 1.0]]:
					var delay_s: float = float(pulse[0])
					var dur_ms: int = int(pulse[1])
					var amp: float = float(pulse[2])
					tree.create_timer(delay_s).timeout.connect(func() -> void:
						if haptics_enabled and _is_mobile:
							Input.vibrate_handheld(dur_ms, amp)
					)
	elif rarity_tier == 2:
		_play_clip("hatch_rare", -2.0, 0.0, 0.25)
		play_haptic_celebrate()
	else:
		_play_clip("hatch_cozy", -3.5, 0.03, 0.20)
		play_haptic_medium()


func play_boss_telegraph() -> void:
	_play_clip("boss_telegraph", -3.0, 0.0, 0.4)
	play_haptic_medium()


func play_parry_success() -> void:
	_play_clip("parry_success", -2.0, 0.02, 0.15)
	play_haptic_heavy()


func play_stun_hit() -> void:
	_play_clip("stun_hit", -5.5, 0.06, 0.12)
	play_haptic_medium()


func play_ally_heal() -> void:
	_play_clip("ally_heal", -9.0, 0.05, 0.18)


const RHYTHM_SCALE_PITCHES: Array[float] = [1.0, 1.1225, 1.2599, 1.4983, 1.6818, 2.0, 2.2449, 2.5198]


func play_rhythm_beat_cue(step_idx: int = 0) -> void:
	var pitch: float = 1.14 if (step_idx % 2 == 0) else 0.96
	_play_clip_pitched("rhythm_tick", -10.5, pitch, 0.04)


func play_rhythm_hit(is_perfect: bool, combo_idx: int = 0, is_swipe: bool = false) -> void:
	var scale_p: float = RHYTHM_SCALE_PITCHES[clampi(combo_idx, 0, RHYTHM_SCALE_PITCHES.size() - 1)]
	if is_swipe:
		_play_clip_pitched("rhythm_swipe", -3.0 if is_perfect else -5.0, scale_p, 0.03)
	else:
		_play_clip_pitched("rhythm_hit", -2.5 if is_perfect else -5.0, scale_p, 0.03)
	if is_perfect:
		_play_clip_pitched("rhythm_shimmer", -8.0, scale_p, 0.03)
		play_haptic_medium()
	else:
		play_haptic_light()


func play_rhythm_miss() -> void:
	_play_clip("rhythm_miss", -2.0, 0.02, 0.08)
	play_haptic_heavy()


func play_rhythm_break(all_perfect: bool = false) -> void:
	_play_clip("rhythm_break", -1.5 if all_perfect else -2.5, 0.0, 0.15)
	if all_perfect:
		play_haptic_celebrate()
	else:
		play_haptic_heavy()


func _play_clip_pitched(clip_name: String, volume_db: float, pitch_scale_val: float, min_gap_sec: float = 0.03) -> void:
	if not sound_enabled:
		return
	var stream: AudioStreamWAV = _clips.get(clip_name, null) as AudioStreamWAV
	if stream == null or _players.is_empty():
		return
	var now_msec: int = Time.get_ticks_msec()
	var prev_msec: int = int(_last_played_msec.get(clip_name, -99999))
	if float(now_msec - prev_msec) / 1000.0 < min_gap_sec:
		return
	_last_played_msec[clip_name] = now_msec
	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale_val, 0.5, 3.0)
	player.play()


func _play_clip(clip_name: String, volume_db: float = -6.0, pitch_jitter: float = 0.04, min_gap_sec: float = 0.03) -> void:
	if not sound_enabled:
		return
	var stream: AudioStreamWAV = _clips.get(clip_name, null) as AudioStreamWAV
	if stream == null or _players.is_empty():
		return

	var now_msec: int = Time.get_ticks_msec()
	var prev_msec: int = int(_last_played_msec.get(clip_name, -99999))
	if float(now_msec - prev_msec) / 1000.0 < min_gap_sec:
		return
	_last_played_msec[clip_name] = now_msec

	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()


func _generate_all_clips() -> void:
	_clips["water_plop"] = _make_sweep(0.11, 250.0, 560.0, 0.55, 0.006, 16.0)
	_clips["fish_chomp"] = _make_sequence([
		{"f0": 440.0, "f1": 620.0, "dur": 0.045, "amp": 0.42, "wave": "sine"},
		{"f0": 540.0, "f1": 740.0, "dur": 0.05, "amp": 0.36, "wave": "sine"},
	], 0.015)
	_clips["coin_pop"] = _make_layered_coin_pop()
	_clips["pearl_pop"] = _make_chime_arpeggio([1046.5, 1318.5, 1568.0, 2093.0], 0.055, 0.24, 0.36)
	_clips["fish_grow"] = _make_chime_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.26, 0.42)
	_clips["ui_tap"] = _make_sweep(0.045, 680.0, 440.0, 0.38, 0.003, 38.0)
	_clips["purchase"] = _make_chime_arpeggio([783.99, 987.77, 1174.66], 0.055, 0.22, 0.42)
	_clips["clam_open"] = _make_chime_arpeggio([392.0, 493.88, 587.33], 0.09, 0.28, 0.28)
	_clips["boss_appear"] = _make_boss_appear()
	_clips["fish_hit"] = _make_percussive_hit(0.085, 240.0, 90.0, 0.52, 0.22)
	_clips["boss_pinch"] = _make_boss_pinch()
	_clips["fish_die"] = _make_chime_arpeggio([659.25, 523.25, 440.0], 0.11, 0.26, 0.36)
	_clips["boss_victory"] = _make_boss_victory_fanfare()
	_clips["bottle_1x"] = _make_chime_arpeggio([587.33, 739.99, 880.0], 0.065, 0.25, 0.4)
	_clips["bottle_2x"] = _make_chime_arpeggio([587.33, 739.99, 880.0, 1174.66, 1479.98], 0.06, 0.32, 0.44)
	_clips["relic_unlock"] = _make_chime_arpeggio([523.25, 659.25, 987.77, 1318.5], 0.065, 0.3, 0.44)
	_clips["shiny_hatch"] = _make_chime_arpeggio([783.99, 1046.5, 1318.5, 1568.0, 2093.0], 0.055, 0.34, 0.46)
	_clips["collection_mastered"] = _make_collection_mastered_fanfare()
	_clips["firework_pop"] = _make_firework_pop()
	_clips["egg_wobble_cozy"] = _make_egg_wobble_clip(false)
	_clips["egg_wobble_epic"] = _make_egg_wobble_clip(true)
	_clips["hatch_cozy"] = _make_egg_hatch_cozy()
	_clips["hatch_rare"] = _make_egg_hatch_rare()
	_clips["hatch_epic"] = _make_egg_hatch_epic()
	_clips["boss_telegraph"] = _make_sweep(0.32, 220.0, 620.0, 0.48, 0.02, 4.5)
	_clips["parry_success"] = _make_chime_arpeggio([880.0, 1318.5, 1760.0], 0.035, 0.28, 0.48)
	_clips["stun_hit"] = _make_sweep(0.14, 720.0, 320.0, 0.44, 0.005, 16.0)
	_clips["ally_heal"] = _make_chime_arpeggio([659.25, 880.0], 0.05, 0.18, 0.3)
	_clips["rhythm_tick"] = _make_percussive_hit(0.055, 680.0, 320.0, 0.36, 0.12)
	_clips["rhythm_hit"] = _make_chime_arpeggio([523.25, 1046.5], 0.012, 0.19, 0.44)
	_clips["rhythm_swipe"] = _make_sequence([
		{"f0": 380.0, "f1": 960.0, "dur": 0.055, "amp": 0.34, "wave": "sine"},
		{"f0": 523.25, "f1": 783.99, "dur": 0.14, "amp": 0.42, "wave": "sine"},
	], 0.0)
	_clips["rhythm_shimmer"] = _make_chime_arpeggio([1046.5, 1568.0], 0.02, 0.16, 0.30)
	_clips["rhythm_miss"] = _make_rhythm_miss()
	_clips["rhythm_break"] = _make_chime_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.032, 0.34, 0.48)


func _samples_to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var s: float = clampf(samples[i], -0.98, 0.98)
		bytes.encode_s16(i * 2, int(round(s * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _make_sweep(duration: float, start_hz: float, end_hz: float, amp: float, attack_sec: float, decay_rate: float) -> AudioStreamWAV:
	var n: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var progress: float = float(i) / float(maxi(1, n - 1))
		var freq: float = lerpf(start_hz, end_hz, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / maxf(0.001, attack_sec)) * exp(-t * decay_rate)
		var tail_fade: float = clampf((duration - t) / 0.015, 0.0, 1.0)
		buf[i] = sin(phase) * amp * env * tail_fade
	return _samples_to_wav(buf)


func _make_layered_coin_pop() -> AudioStreamWAV:
	var duration: float = 0.24
	var n: int = int(duration * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var pop_phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		# Short bubbly pop scoop (0..60ms)
		if t < 0.06:
			var p: float = t / 0.06
			pop_phase += TAU * lerpf(320.0, 980.0, p) / float(SAMPLE_RATE)
			val += sin(pop_phase) * 0.45 * exp(-t * 28.0)
		# Warm gleaming coin bell chime (25ms..240ms)
		if t >= 0.02:
			var ct: float = t - 0.02
			var env: float = minf(1.0, ct / 0.008) * exp(-ct * 13.0)
			val += (sin(TAU * 987.77 * ct) * 0.34 + sin(TAU * 1479.98 * ct) * 0.16) * env
		buf[i] = val
	return _samples_to_wav(buf)



func _make_chime_arpeggio(freqs: Array, step_sec: float, note_dur: float, amp: float) -> AudioStreamWAV:
	var total_dur: float = step_sec * float(maxi(0, freqs.size() - 1)) + note_dur
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for note_idx: int in range(freqs.size()):
		var freq: float = float(freqs[note_idx])
		var start_sample: int = int(float(note_idx) * step_sec * float(SAMPLE_RATE))
		var note_samples: int = int(note_dur * float(SAMPLE_RATE))
		for j: int in range(note_samples):
			var idx: int = start_sample + j
			if idx >= n:
				break
			var t: float = float(j) / float(SAMPLE_RATE)
			var env: float = minf(1.0, t / 0.01) * exp(-t * (6.5 / maxf(0.12, note_dur)))
			var tail: float = clampf((note_dur - t) / 0.02, 0.0, 1.0)
			# Soft sine + gentle harmonic octave shimmer
			var sample: float = (sin(TAU * freq * t) * 0.78 + sin(TAU * freq * 2.0 * t) * 0.22) * amp * env * tail
			buf[idx] += sample
	return _samples_to_wav(buf)


const TRUMPET_HARM_WEIGHTS: Array[float] = [0.46, 0.36, 0.27, 0.19, 0.13, 0.085, 0.055, 0.032]


func _apply_warm_bus_clip(buf: PackedFloat32Array, drive: float = 1.15, out_gain: float = 0.90) -> void:
	for i: int in range(buf.size()):
		buf[i] = tanh(buf[i] * drive) * out_gain


func _add_trumpet_note(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq: float, amp: float, is_held: bool = false, brightness: float = 1.0) -> void:
	## Synthesizes a warm, expressive brass trumpet note with dynamic formant bloom, attack scoop, and vibrato.
	## Uses Chebyshev harmonic recurrence (1 sin + 1 cos + 0 pow per sample) for fast mobile startup.
	var n: int = buf.size()
	var sr_f: float = float(SAMPLE_RATE)
	var start_s: int = int(start_sec * sr_f)
	var len_s: int = int(dur_sec * sr_f)
	var end_j: int = mini(len_s, n - start_s)
	if end_j <= 0:
		return
	var max_h: int = mini(TRUMPET_HARM_WEIGHTS.size(), int(9400.0 / maxf(40.0, freq)))
	if max_h <= 0:
		return
	var inv_rel: float = 1.0 / (0.14 if is_held else 0.045)
	var inv_sus: float = 1.0 / maxf(0.15, dur_sec)
	var inv_bdec: float = 1.0 / maxf(0.25, dur_sec)
	var tau_over_sr: float = TAU / sr_f
	var phase: float = 0.0

	for j: int in range(maxi(0, -start_s), end_j):
		var idx: int = start_s + j
		var t: float = float(j) / sr_f
		var att: float = minf(1.0, t * 55.5556)
		var rel: float = clampf((dur_sec - t) * inv_rel, 0.0, 1.0)
		var env: float = att * rel * (1.0 - 0.18 * clampf(t * inv_sus, 0.0, 1.0))

		var b_swell: float = clampf(0.28 + 0.72 * minf(1.0, t * 23.8095), 0.28, 1.0)
		var b_decay: float = lerpf(1.0, 0.68, clampf((t - 0.12) * inv_bdec, 0.0, 1.0))
		var bright: float = clampf(b_swell * b_decay * brightness, 0.15, 1.15)
		var b_step: float = sqrt(bright)

		var scoop: float = lerpf(0.986, 1.0, minf(1.0, t * 45.4545))
		var inst_freq: float = freq * scoop
		if is_held and t > 0.16:
			inst_freq *= 1.0 + sin(TAU * 5.6 * t) * (0.0048 * minf(1.0, (t - 0.16) * 4.5455))
		phase += tau_over_sr * inst_freq

		# Chebyshev recurrence: sin(k * phase) = 2 * cos(phase) * sin((k-1)*phase) - sin((k-2)*phase)
		var s_prev2: float = 0.0
		var s_prev1: float = sin(phase)
		var two_c: float = 2.0 * cos(phase)
		var val: float = s_prev1 * TRUMPET_HARM_WEIGHTS[0]
		if max_h >= 2:
			var s_cur: float = two_c * s_prev1
			val += s_cur * TRUMPET_HARM_WEIGHTS[1]
			s_prev2 = s_prev1
			s_prev1 = s_cur
			var b_pow: float = b_step
			for h_idx: int in range(2, max_h):
				s_cur = two_c * s_prev1 - s_prev2
				s_prev2 = s_prev1
				s_prev1 = s_cur
				val += s_cur * TRUMPET_HARM_WEIGHTS[h_idx] * b_pow
				b_pow *= b_step

		buf[idx] += val * amp * env


func _make_collection_mastered_fanfare() -> AudioStreamWAV:
	## Triumphant 2.05s royal brass trumpet celebration fanfare ("ta-ta-ta-TAAA — ta-TAAAAAAAA!!")
	## with 3-part brass harmonies, warm horn bass, and a crisp celebratory cymbal shimmer.
	var total_dur: float = 2.05
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)

	# 1. Lead Trumpet (bright heroic fanfare melody: G4-G4-G4 -> C5/G5 -> D5/G5 -> high C6!)
	_add_trumpet_note(buf, 0.00, 0.115, 523.25, 0.36, false, 1.05) # C5 ("Ta-")
	_add_trumpet_note(buf, 0.125, 0.115, 523.25, 0.38, false, 1.08) # C5 ("ta-")
	_add_trumpet_note(buf, 0.25, 0.115, 523.25, 0.40, false, 1.10) # C5 ("ta-")
	_add_trumpet_note(buf, 0.375, 0.35, 783.99, 0.46, true, 1.12)  # G5 ("TAAA-")
	_add_trumpet_note(buf, 0.74, 0.155, 659.25, 0.40, false, 1.05) # E5 ("ta-")
	_add_trumpet_note(buf, 0.91, 1.08, 1046.50, 0.44, true, 1.12)  # C6 ("TAAAAAAAA!!")
	# Chorus double-tracked 2nd lead trumpet slightly detuned on the grand finale
	_add_trumpet_note(buf, 0.915, 1.06, 1046.50 * 1.003, 0.22, true, 0.96)

	# 2. Harmony Trumpet 2 (rich 3rds & 5ths underneath)
	_add_trumpet_note(buf, 0.00, 0.115, 392.00, 0.26, false, 0.92) # G4
	_add_trumpet_note(buf, 0.125, 0.115, 392.00, 0.27, false, 0.92) # G4
	_add_trumpet_note(buf, 0.25, 0.115, 392.00, 0.28, false, 0.94) # G4
	_add_trumpet_note(buf, 0.375, 0.35, 659.25, 0.34, true, 0.96)  # E5
	_add_trumpet_note(buf, 0.74, 0.155, 587.33, 0.30, false, 0.92) # D5
	_add_trumpet_note(buf, 0.91, 1.08, 783.99, 0.36, true, 1.00)   # G5
	_add_trumpet_note(buf, 0.91, 1.08, 659.25, 0.30, true, 0.92)   # E5

	# 3. Warm French Horn / Trombone brass foundation on downbeats
	_add_trumpet_note(buf, 0.375, 0.35, 261.63, 0.30, true, 0.72)  # C4
	_add_trumpet_note(buf, 0.74, 0.155, 392.00, 0.24, false, 0.74) # G4
	_add_trumpet_note(buf, 0.91, 1.08, 261.63, 0.34, true, 0.74)   # C4
	_add_trumpet_note(buf, 0.91, 1.08, 523.25, 0.28, true, 0.85)   # C5
	_add_trumpet_note(buf, 0.91, 1.04, 130.81, 0.24, true, 0.58)   # C3 bass brass punch

	# 4. Crisp celebratory cymbal crash & timpani thump right on the grand finale (0.91s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var hit_start: int = int(0.91 * float(SAMPLE_RATE))
	var hit_len: int = int(0.95 * float(SAMPLE_RATE))
	var timp_phase: float = 0.0
	var prev_noise: float = 0.0
	for j: int in range(hit_len):
		var idx: int = hit_start + j
		if idx >= n:
			break
		var t: float = float(j) / float(SAMPLE_RATE)
		# High-passed silvery cymbal wash
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var hp_n: float = raw_n - prev_noise * 0.78
		prev_noise = raw_n
		var cym_env: float = minf(1.0, t / 0.008) * exp(-t * 4.2)
		buf[idx] += hp_n * 0.11 * cym_env
		# Warm C3 timpani boom
		if t < 0.35:
			timp_phase += TAU * lerpf(142.0, 130.81, minf(1.0, t / 0.05)) / float(SAMPLE_RATE)
			buf[idx] += sin(timp_phase) * 0.24 * minf(1.0, t / 0.004) * exp(-t * 9.5)

	# 5. Gentle warm brass bus saturation so the full horn chord is punchy and never harsh
	for i: int in range(n):
		buf[i] = tanh(buf[i] * 1.15) * 0.90

	return _samples_to_wav(buf)


func _make_firework_pop() -> AudioStreamWAV:
	## Crisp celebratory firework pop + airy sparkle crackle.
	var duration: float = 0.28
	var n: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9073
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p: float = float(i) / float(maxi(1, n - 1))
		var val: float = 0.0
		if t < 0.07:
			phase += TAU * lerpf(560.0, 170.0, t / 0.07) / float(SAMPLE_RATE)
			val += sin(phase) * 0.44 * exp(-t * 36.0)
		var sparkle_env: float = minf(1.0, t / 0.006) * exp(-t * 14.0)
		val += rng.randf_range(-1.0, 1.0) * 0.24 * sparkle_env
		val += (sin(TAU * 1760.0 * t) * 0.14 + sin(TAU * 2349.3 * t) * 0.10) * exp(-t * 16.0) * (1.0 - p * 0.3)
		buf[i] = val
	return _samples_to_wav(buf)


func _make_egg_wobble_clip(is_rare_plus: bool) -> AudioStreamWAV:
	## Anticipatory eggshell cracks + rising shimmer energy before the hatch shatter!
	var duration: float = 0.88 if is_rare_plus else 0.62
	var n: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 if is_rare_plus else 3319
	var sr_f: float = float(SAMPLE_RATE)

	# Crisp organic shell crack taps accelerating toward reveal
	var crack_times: Array[float] = [0.06, 0.26, 0.48, 0.66, 0.78]
	if not is_rare_plus:
		crack_times = [0.08, 0.30, 0.48]
	for ci: int in range(crack_times.size()):
		var start_s: int = int(crack_times[ci] * sr_f)
		var clen: int = int(0.055 * sr_f)
		var base_f: float = 520.0 + float(ci) * 145.0
		var ph: float = 0.0
		for j: int in range(clen):
			var idx: int = start_s + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			ph += TAU * lerpf(base_f * 1.4, base_f * 0.75, minf(1.0, t / 0.03)) / sr_f
			var env: float = minf(1.0, t / 0.002) * exp(-t * 58.0)
			var snap: float = rng.randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.45
			buf[idx] += (sin(ph) * 0.40 + snap) * env * (0.72 + float(ci) * 0.09)

	# Rising magical energy charge riser for Rare/Epic/Mythic eggs
	if is_rare_plus:
		var ph1: float = 0.0
		var ph2: float = 0.0
		for i: int in range(n):
			var p: float = float(i) / float(maxi(1, n - 1))
			var f1: float = lerpf(220.0, 783.99, p * p)
			var f2: float = f1 * 1.498
			ph1 += TAU * f1 / sr_f
			ph2 += TAU * f2 / sr_f
			var swell: float = pow(p, 1.45) * 0.30
			buf[i] += (sin(ph1) * 0.62 + sin(ph2) * 0.38) * swell

	_apply_warm_bus_clip(buf, 1.10, 0.90)
	return _samples_to_wav(buf)


func _add_shell_burst(buf: PackedFloat32Array, amp: float) -> void:
	## Punchy eggshell shatter pop right at t = 0.0s.
	var n: int = buf.size()
	var sr_f: float = float(SAMPLE_RATE)
	var len_s: int = mini(n, int(0.16 * sr_f))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var ph: float = 0.0
	for i: int in range(len_s):
		var t: float = float(i) / sr_f
		ph += TAU * lerpf(420.0, 120.0, minf(1.0, t / 0.06)) / sr_f
		var pop: float = sin(ph) * exp(-t * 34.0) * 0.58
		var crackle: float = rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.42
		buf[i] += (pop + crackle) * amp


func _make_egg_hatch_cozy() -> AudioStreamWAV:
	## Warm joyful pop + playful rising chime for Common / Uncommon hatches.
	var total_dur: float = 0.85
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	_add_shell_burst(buf, 0.62)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	var sr_f: float = float(SAMPLE_RATE)
	for k: int in range(notes.size()):
		var freq: float = notes[k]
		var start_s: int = int((0.03 + float(k) * 0.065) * sr_f)
		var dur_s: float = 0.42
		var len_s: int = int(dur_s * sr_f)
		for j: int in range(len_s):
			var idx: int = start_s + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			var env: float = minf(1.0, t / 0.008) * exp(-t * 7.2) * clampf((dur_s - t) / 0.03, 0.0, 1.0)
			buf[idx] += (sin(TAU * freq * t) * 0.74 + sin(TAU * freq * 2.0 * t) * 0.26) * 0.34 * env
	return _samples_to_wav(buf)


func _make_egg_hatch_rare() -> AudioStreamWAV:
	## Punchy shell shatter + bright triumphant twin-trumpet Rare skin sting + sparkle chime!
	var total_dur: float = 1.45
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	_add_shell_burst(buf, 0.78)

	# Heroic D-major / G-major bright brass lift ("DA-da-DAAAA!")
	_add_trumpet_note(buf, 0.02, 0.13, 587.33, 0.38, false, 1.04)  # D5
	_add_trumpet_note(buf, 0.15, 0.13, 739.99, 0.40, false, 1.08)  # F#5
	_add_trumpet_note(buf, 0.29, 0.96, 880.00, 0.44, true, 1.10)   # A5
	# Harmony brass
	_add_trumpet_note(buf, 0.02, 0.13, 440.00, 0.26, false, 0.90)  # A4
	_add_trumpet_note(buf, 0.15, 0.13, 587.33, 0.28, false, 0.92)  # D5
	_add_trumpet_note(buf, 0.29, 0.96, 587.33, 0.34, true, 0.94)   # D5
	_add_trumpet_note(buf, 0.29, 0.96, 739.99, 0.28, true, 0.92)   # F#5
	_add_trumpet_note(buf, 0.29, 0.92, 293.66, 0.26, true, 0.72)   # D4 warm horn

	# Sparkling crystal shimmer cascade on reveal
	var sr_f: float = float(SAMPLE_RATE)
	var sparkles: Array[float] = [1174.66, 1479.98, 1760.00, 2349.32]
	for k: int in range(sparkles.size()):
		var f: float = sparkles[k]
		var start_s: int = int((0.28 + float(k) * 0.055) * sr_f)
		var len_s: int = int(0.45 * sr_f)
		for j: int in range(len_s):
			var idx: int = start_s + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			var env: float = minf(1.0, t / 0.006) * exp(-t * 7.8)
			buf[idx] += sin(TAU * f * t) * 0.14 * env

	_apply_warm_bus_clip(buf, 1.15, 0.90)
	return _samples_to_wav(buf)


func _make_egg_hatch_epic() -> AudioStreamWAV:
	## Grand EPIC / MYTHIC reveal: explosive shatter + soaring royal brass horns, timpani, & diamond shimmer!
	var total_dur: float = 1.95
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	_add_shell_burst(buf, 0.92)

	# Soaring heroic F-major -> high F6 epic fanfare ("DAAA! da-da-DAAAAAAAA!!")
	_add_trumpet_note(buf, 0.02, 0.22, 698.46, 0.42, false, 1.08)  # F5
	_add_trumpet_note(buf, 0.25, 0.13, 880.00, 0.42, false, 1.10)  # A5
	_add_trumpet_note(buf, 0.39, 0.13, 1046.50, 0.44, false, 1.12) # C6
	_add_trumpet_note(buf, 0.54, 1.28, 1396.91, 0.42, true, 1.12)  # F6 soaring high trumpet!
	_add_trumpet_note(buf, 0.545, 1.25, 1396.91 * 1.003, 0.20, true, 0.96) # Chorus double

	# Lush brass chord harmony
	_add_trumpet_note(buf, 0.02, 0.22, 523.25, 0.30, false, 0.92)  # C5
	_add_trumpet_note(buf, 0.25, 0.13, 698.46, 0.30, false, 0.94)  # F5
	_add_trumpet_note(buf, 0.39, 0.13, 880.00, 0.32, false, 0.96)  # A5
	_add_trumpet_note(buf, 0.54, 1.28, 1046.50, 0.36, true, 0.98)  # C6
	_add_trumpet_note(buf, 0.54, 1.28, 880.00, 0.32, true, 0.94)   # A5
	_add_trumpet_note(buf, 0.54, 1.28, 698.46, 0.30, true, 0.88)   # F5
	_add_trumpet_note(buf, 0.54, 1.24, 349.23, 0.32, true, 0.72)   # F4 warm horn
	_add_trumpet_note(buf, 0.54, 1.20, 174.61, 0.26, true, 0.58)   # F3 brass bass

	# Timpani boom + shimmering cymbal crash + high crystalline sparkle at 0.54s
	var sr_f: float = float(SAMPLE_RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8842
	var hit_s: int = int(0.54 * sr_f)
	var hit_len: int = int(1.05 * sr_f)
	var timp_ph: float = 0.0
	var prev_n: float = 0.0
	for j: int in range(hit_len):
		var idx: int = hit_s + j
		if idx >= n:
			break
		var t: float = float(j) / sr_f
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var hp_n: float = raw_n - prev_n * 0.78
		prev_n = raw_n
		buf[idx] += hp_n * 0.12 * minf(1.0, t / 0.008) * exp(-t * 4.0)
		if t < 0.38:
			timp_ph += TAU * lerpf(190.0, 174.61, minf(1.0, t / 0.05)) / sr_f
			buf[idx] += sin(timp_ph) * 0.26 * minf(1.0, t / 0.004) * exp(-t * 9.0)

	var gems: Array[float] = [1396.91, 1760.00, 2093.00, 2793.83]
	for k: int in range(gems.size()):
		var f: float = gems[k]
		var s0: int = int((0.56 + float(k) * 0.06) * sr_f)
		var ln: int = int(0.50 * sr_f)
		for j: int in range(ln):
			var idx: int = s0 + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			buf[idx] += sin(TAU * f * t) * 0.13 * minf(1.0, t / 0.005) * exp(-t * 7.0)

	_apply_warm_bus_clip(buf, 1.15, 0.90)
	return _samples_to_wav(buf)


func _make_boss_victory_fanfare() -> AudioStreamWAV:
	## Epic 2.35s orchestral brass, heroic trumpets, timpani booms & victory cymbal crash (G Major)!
	var total_dur: float = 2.35
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var sr_f: float = float(SAMPLE_RATE)

	# 1. Opening timpani slam + rapid heroic trumpet call (D5 - G5 - B5 -> D6!)
	_add_trumpet_note(buf, 0.04, 0.115, 587.33, 0.38, false, 1.05)  # D5
	_add_trumpet_note(buf, 0.165, 0.115, 783.99, 0.40, false, 1.08) # G5
	_add_trumpet_note(buf, 0.29, 0.12, 987.77, 0.42, false, 1.10)   # B5
	_add_trumpet_note(buf, 0.42, 0.34, 1174.66, 0.45, true, 1.12)   # D6 heroic crest!
	_add_trumpet_note(buf, 0.78, 0.125, 1046.50, 0.38, false, 1.06) # C6
	_add_trumpet_note(buf, 0.91, 0.12, 987.77, 0.40, false, 1.08)   # B5
	# Grand victory finale soaring high D6 + G5 chorus!
	_add_trumpet_note(buf, 1.04, 1.24, 1174.66, 0.42, true, 1.12)         # D6 lead
	_add_trumpet_note(buf, 1.045, 1.22, 1174.66 * 1.003, 0.22, true, 0.98) # Chorus double

	# 2. Harmony Brass Section (Trumpet 2 + Warm French Horns + Trombone Bass)
	_add_trumpet_note(buf, 0.04, 0.115, 392.00, 0.26, false, 0.90)  # G4
	_add_trumpet_note(buf, 0.165, 0.115, 493.88, 0.28, false, 0.92) # B4
	_add_trumpet_note(buf, 0.29, 0.12, 587.33, 0.30, false, 0.94)   # D5
	_add_trumpet_note(buf, 0.42, 0.34, 783.99, 0.36, true, 0.96)    # G5
	_add_trumpet_note(buf, 0.42, 0.34, 493.88, 0.28, true, 0.84)    # B4
	_add_trumpet_note(buf, 0.42, 0.34, 196.00, 0.30, true, 0.65)    # G3 horn bass
	_add_trumpet_note(buf, 0.78, 0.125, 659.25, 0.28, false, 0.90)  # E5
	_add_trumpet_note(buf, 0.91, 0.12, 587.33, 0.30, false, 0.92)   # D5

	# Full majestic G-Major triumph chord at 1.04s
	_add_trumpet_note(buf, 1.04, 1.24, 783.99, 0.36, true, 1.00)    # G5
	_add_trumpet_note(buf, 1.04, 1.24, 587.33, 0.30, true, 0.92)    # D5
	_add_trumpet_note(buf, 1.04, 1.24, 493.88, 0.30, true, 0.88)    # B4
	_add_trumpet_note(buf, 1.04, 1.20, 392.00, 0.32, true, 0.78)    # G4
	_add_trumpet_note(buf, 1.04, 1.18, 196.00, 0.30, true, 0.62)    # G3
	_add_trumpet_note(buf, 1.04, 1.14, 98.00, 0.24, true, 0.52)     # G2 deep victory bass

	# 3. Timpani booms (0.00s, 0.42s, 1.04s) + shimmering victory cymbal crash at 1.04s
	var rng := RandomNumberGenerator.new()
	rng.seed = 4096
	for t_hit: Array in [[0.00, 196.0, 0.28], [0.42, 146.83, 0.26], [1.04, 196.0, 0.34]]:
		var hs: int = int(float(t_hit[0]) * sr_f)
		var base_f: float = float(t_hit[1])
		var hamp: float = float(t_hit[2])
		var hlen: int = int(0.40 * sr_f)
		var ph: float = 0.0
		for j: int in range(hlen):
			var idx: int = hs + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			ph += TAU * lerpf(base_f * 1.12, base_f, minf(1.0, t / 0.045)) / sr_f
			buf[idx] += sin(ph) * hamp * minf(1.0, t / 0.004) * exp(-t * 8.5)

	var cym_s: int = int(1.04 * sr_f)
	var cym_len: int = int(1.18 * sr_f)
	var prev_n: float = 0.0
	for j: int in range(cym_len):
		var idx: int = cym_s + j
		if idx >= n:
			break
		var t: float = float(j) / sr_f
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var hp_n: float = raw_n - prev_n * 0.78
		prev_n = raw_n
		buf[idx] += hp_n * 0.14 * minf(1.0, t / 0.008) * exp(-t * 3.4)

	# 4. Golden chime sparkle cascade on the victory hold (1.10s..1.45s)
	var bells: Array[float] = [1567.98, 1975.53, 2349.32, 3135.96]
	for k: int in range(bells.size()):
		var f: float = bells[k]
		var s0: int = int((1.10 + float(k) * 0.065) * sr_f)
		var blen: int = int(0.55 * sr_f)
		for j: int in range(blen):
			var idx: int = s0 + j
			if idx >= n:
				break
			var t: float = float(j) / sr_f
			buf[idx] += sin(TAU * f * t) * 0.11 * minf(1.0, t / 0.005) * exp(-t * 6.5)

	_apply_warm_bus_clip(buf, 1.15, 0.90)
	return _samples_to_wav(buf)


func _make_sequence(notes: Array[Dictionary], gap_sec: float) -> AudioStreamWAV:
	var total_dur: float = 0.0
	for nd: Dictionary in notes:
		total_dur += float(nd.get("dur", 0.05)) + gap_sec
	var n: int = maxi(1, int(total_dur * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var cursor: float = 0.0
	for nd: Dictionary in notes:
		var dur: float = float(nd.get("dur", 0.05))
		var f0: float = float(nd.get("f0", 440.0))
		var f1: float = float(nd.get("f1", f0))
		var amp: float = float(nd.get("amp", 0.4))
		var start_i: int = int(cursor * float(SAMPLE_RATE))
		var len_i: int = int(dur * float(SAMPLE_RATE))
		var phase: float = 0.0
		for j: int in range(len_i):
			var idx: int = start_i + j
			if idx >= n:
				break
			var t: float = float(j) / float(SAMPLE_RATE)
			var freq: float = lerpf(f0, f1, float(j) / float(maxi(1, len_i - 1)))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env: float = minf(1.0, t / 0.005) * exp(-t * 18.0)
			buf[idx] += sin(phase) * amp * env
		cursor += dur + gap_sec
	return _samples_to_wav(buf)


func _make_rhythm_miss() -> AudioStreamWAV:
	## Heavy low-end bass crunch + dissonant tritone snap when missing a boss rhythm beat.
	var duration: float = 0.28
	var n: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph1: float = 0.0
	var ph2: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4099
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p: float = float(i) / float(maxi(1, n - 1))
		var f1: float = lerpf(168.0, 56.0, p)
		var f2: float = lerpf(238.0, 78.0, p)
		ph1 += TAU * f1 / float(SAMPLE_RATE)
		ph2 += TAU * f2 / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.006) * exp(-t * 9.5)
		var buzz: float = clampf(sin(ph1) * 1.65, -0.85, 0.85) * 0.52 + clampf(sin(ph2) * 1.4, -0.75, 0.75) * 0.28
		var grit: float = rng.randf_range(-1.0, 1.0) * 0.22 * exp(-t * 24.0)
		buf[i] = (buzz + grit) * env * 0.88
	return _samples_to_wav(buf)


func _make_percussive_hit(duration: float, start_hz: float, end_hz: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4219
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p: float = float(i) / float(maxi(1, n - 1))
		var freq: float = lerpf(start_hz, end_hz, pow(p, 0.6))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.003) * exp(-t * 32.0)
		var noise: float = rng.randf_range(-1.0, 1.0) * noise_mix * exp(-t * 55.0)
		buf[i] = (sin(phase) * (1.0 - noise_mix) + noise) * amp * env
	return _samples_to_wav(buf)


func _make_boss_pinch() -> AudioStreamWAV:
	# Crisp claw snap followed by solid crunch
	var duration: float = 0.16
	var n: int = int(duration * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(540.0, 110.0, clampf(t / 0.11, 0.0, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.002) * exp(-t * 24.0)
		var snap: float = rng.randf_range(-1.0, 1.0) * 0.45 * exp(-t * 65.0)
		buf[i] = (sin(phase) * 0.55 + snap) * env
	return _samples_to_wav(buf)


func _make_boss_appear() -> AudioStreamWAV:
	# Low ocean rumble + double menacing claw clack-clack
	var duration: float = 0.55
	var n: int = int(duration * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var bass_phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bass_freq: float = lerpf(98.0, 62.0, clampf(t / duration, 0.0, 1.0))
		bass_phase += TAU * bass_freq / float(SAMPLE_RATE)
		var bass_env: float = minf(1.0, t / 0.04) * exp(-t * 3.8)
		var val: float = sin(bass_phase) * 0.44 * bass_env
		# Two claw clacks at 0.18s and 0.34s
		for clack_t: float in [0.18, 0.34]:
			if t >= clack_t and t < clack_t + 0.07:
				var ct: float = t - clack_t
				var c_env: float = exp(-ct * 55.0)
				val += (sin(TAU * 420.0 * ct) * 0.35 + rng.randf_range(-1.0, 1.0) * 0.35) * c_env
		buf[i] = val
	return _samples_to_wav(buf)


# ==============================================================================
# PROCEDURAL UNDERWATER REEF & BOSS BATTLE MUSIC ENGINE
# ==============================================================================
func _play_music_note(inst_name: String, semitone_offset: float, volume_db: float) -> void:
	if not music_enabled or _music_paused or _music_players.is_empty():
		return
	var stream: AudioStreamWAV = _music_insts.get(inst_name, null) as AudioStreamWAV
	if stream == null:
		return
	var mp: AudioStreamPlayer = _music_players[_next_music_idx]
	_next_music_idx = (_next_music_idx + 1) % _music_players.size()
	mp.stream = stream
	mp.pitch_scale = pow(2.0, semitone_offset / 12.0)
	var fade_atten: float = lerpf(-24.0, 0.0, _music_gain)
	mp.volume_db = volume_db + fade_atten
	mp.play()


func _step_reef_music(step: int, night_glow: float) -> void:
	## 64-step (4-bar) cozy tropical lagoon theme: Cmaj7 -> Am7 -> Fmaj7 -> G6
	## Smoothly weaves Kalimba, Water-Harp, soft Bass, and Bioluminescent Night celesta shimmer.
	var bar: int = step / 16
	var sub: int = step % 16

	# Root bass semitones relative to C2: C2(0), A1(-3), F1(-7), G1(-5)
	var bass_roots: Array[float] = [0.0, -3.0, -7.0, -5.0]
	# Chord tones relative to C4 (kalimba)
	var chords: Array = [
		[0.0, 4.0, 7.0, 11.0, 14.0],  # Cmaj9
		[-3.0, 0.0, 4.0, 7.0, 12.0],  # Am7
		[-7.0, -3.0, 0.0, 4.0, 9.0],  # Fmaj7
		[-5.0, -1.0, 2.0, 4.0, 7.0],  # G6
	]
	var chord: Array = chords[bar]

	# Warm sub-bass on beat 1 and soft pickup on beat 3.5
	if sub == 0:
		_play_music_note("bass", bass_roots[bar], -17.5)
	elif sub == 10 and (_music_bar_cycle % 2 == 1):
		_play_music_note("bass", bass_roots[bar] + 7.0, -21.5)

	# Cozy wooden Kalimba melody groove (varied gently across phrases)
	match sub:
		0:
			_play_music_note("kalimba", float(chord[0]), -16.5)
		3:
			_play_music_note("kalimba", float(chord[2]), -18.0)
		6:
			_play_music_note("kalimba", float(chord[3]), -17.5)
		8:
			if _music_bar_cycle % 2 == 0 or bar == 3:
				_play_music_note("kalimba", float(chord[4]), -17.0)
		11:
			_play_music_note("kalimba", float(chord[2]), -19.0)
		14:
			if bar == 1 or bar == 3:
				_play_music_note("kalimba", float(chord[1]), -18.5)

	# Dreamy Water-Harp shimmer ripples (extra crystalline sparkle at Night!)
	if sub == 4:
		_play_music_note("harp", float(chord[2]) - 12.0, -20.0 - (1.0 - night_glow) * 2.0)
	elif sub == 12:
		_play_music_note("harp", float(chord[4]) - 12.0, -19.5)
	elif night_glow > 0.35 and (sub == 7 or sub == 15):
		var star_note: float = float(chord[3 if sub == 7 else 4])
		_play_music_note("harp", star_note, -21.0 + night_glow * 2.5)


func _step_boss_music(step: int) -> void:
	## 32-step (2-bar) driving aquatic Boss Battle theme in D minor (speeds up & intensifies when Enraged!).
	var sub: int = step % 16
	var is_bar2: bool = step >= 16

	# Driving Taiko war-drum rhythm
	if sub == 0 or sub == 6 or sub == 8 or sub == 12:
		_play_music_note("taiko", 0.0 if sub == 0 or sub == 8 else 2.0, -10.5 if sub == 0 else -13.0)
	elif _boss_enraged and (sub == 3 or sub == 14):
		_play_music_note("taiko", 3.0, -14.5)

	# Crisp shaker / rim percussion (double-time when Enraged!)
	if sub == 4 or sub == 12:
		_play_music_note("shaker", 0.0, -15.5)
	elif (sub % 2 == 0) or (_boss_enraged and (sub % 2 == 1)):
		_play_music_note("shaker", 2.0 if _boss_enraged else 0.0, -20.5)

	# Driving D-minor bass ostinato (relative to C2: D2=+2, F2=+5, G2=+7, A2=+9, Bb2=+10, C3=+12)
	var bass_seq: Array[float] = [
		2.0, -99.0, 2.0, -99.0, 5.0, -99.0, 7.0, 5.0,
		2.0, -99.0, 2.0, 5.0, 9.0, -99.0, 7.0, 5.0,
		10.0, -99.0, 10.0, -99.0, 7.0, -99.0, 10.0, 12.0,
		9.0, -99.0, 9.0, 7.0, 5.0, -99.0, 4.0, 2.0,
	]
	var b_note: float = bass_seq[step]
	if b_note > -50.0:
		_play_music_note("bass", b_note, -13.5)

	# Heroic aquatic brass/lead battle motif (relative to C4: D4=+2, E4=+4, F4=+5, G4=+7, A4=+9, Bb4=+10, C5=+12, D5=+14)
	var lead_seq: Array[float] = [
		2.0, -99.0, 5.0, -99.0, 9.0, -99.0, 7.0, -99.0,
		5.0, -99.0, 4.0, -99.0, 2.0, -99.0, 0.0, -99.0,
		10.0, -99.0, 9.0, -99.0, 7.0, -99.0, 5.0, -99.0,
		4.0, -99.0, 5.0, 7.0, 9.0, -99.0, 14.0 if _boss_enraged else 12.0, -99.0,
	]
	var l_note: float = lead_seq[step]
	if l_note > -50.0:
		_play_music_note("boss_lead", l_note, -16.0 if not _boss_enraged else -14.5)
	elif _boss_enraged and (sub == 1 or sub == 9):
		_play_music_note("kalimba", 14.0 if not is_bar2 else 17.0, -18.5)


func _generate_music_instruments() -> void:
	_music_insts["ocean_pad"] = _make_underwater_ocean_pad()
	_music_insts["kalimba"] = _make_kalimba_note(261.63)   # C4
	_music_insts["harp"] = _make_harp_note(523.25)         # C5
	_music_insts["bass"] = _make_warm_bass_note(65.41)     # C2
	_music_insts["taiko"] = _make_taiko_drum()
	_music_insts["shaker"] = _make_shaker_hit()
	_music_insts["boss_lead"] = _make_boss_lead_note(261.63) # C4


func _make_underwater_ocean_pad() -> AudioStreamWAV:
	## Seamless 4.0-second warm underwater lagoon hum + gentle ocean-current swell (16 kHz for fast startup).
	var rate: int = 16000
	var dur: float = 4.0
	var n: int = int(dur * float(rate))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(rate)
		var phase_loop: float = TAU * t / dur
		# Filtered ocean water noise (two-pole smooth low-pass)
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		lp1 += (raw_n - lp1) * 0.045
		lp2 += (lp1 - lp2) * 0.045
		var swell: float = 0.65 + 0.35 * sin(phase_loop)
		# Integer-cycle-locked warm aquatic fifth drone (131 Hz & 196 Hz -> exact integer cycles in 4s!)
		var pad: float = (sin(TAU * 131.0 * t) * 0.16 + sin(TAU * 196.5 * t) * 0.09 + sin(TAU * 262.0 * t) * 0.04) * (0.78 + 0.22 * sin(phase_loop * 2.0))
		buf[i] = lp2 * 0.95 * swell + pad

	# Seamless crossfade across loop seam (first/last 0.15s)
	var xf: int = int(0.15 * float(rate))
	for i: int in range(xf):
		var a: float = float(i) / float(xf)
		var end_idx: int = n - xf + i
		buf[i] = lerpf(buf[end_idx], buf[i], a)

	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i: int in range(n):
		bytes.encode_s16(i * 2, int(round(clampf(buf[i], -0.95, 0.95) * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = bytes
	return wav


func _make_kalimba_note(freq: float) -> AudioStreamWAV:
	var dur: float = 0.52
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.006) * exp(-t * 6.2)
		var click: float = sin(TAU * freq * 5.2 * t) * 0.18 * exp(-t * 140.0)
		var body: float = sin(TAU * freq * t) * 0.78 + sin(TAU * freq * 2.0 * t) * 0.16 + sin(TAU * freq * 3.0 * t) * 0.04
		var tail: float = clampf((dur - t) / 0.03, 0.0, 1.0)
		buf[i] = (body * env + click) * 0.55 * tail
	return _samples_to_wav(buf)


func _make_harp_note(freq: float) -> AudioStreamWAV:
	var dur: float = 0.85
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.014) * exp(-t * 3.6)
		var tone: float = sin(TAU * freq * t) * 0.74 + sin(TAU * freq * 2.0 * t) * 0.21 + sin(TAU * freq * 3.0 * t) * 0.05
		var tail: float = clampf((dur - t) / 0.04, 0.0, 1.0)
		buf[i] = tone * env * 0.45 * tail
	return _samples_to_wav(buf)


func _make_warm_bass_note(freq: float) -> AudioStreamWAV:
	var dur: float = 0.58
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.015) * exp(-t * 4.2)
		var tone: float = sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.22 + sin(TAU * freq * 3.0 * t) * 0.06
		var tail: float = clampf((dur - t) / 0.03, 0.0, 1.0)
		buf[i] = tone * env * 0.62 * tail
	return _samples_to_wav(buf)


func _make_taiko_drum() -> AudioStreamWAV:
	var dur: float = 0.22
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f: float = lerpf(124.0, 48.0, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * f / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.004) * exp(-t * 14.0)
		var slap: float = rng.randf_range(-1.0, 1.0) * 0.28 * exp(-t * 75.0)
		var tail: float = clampf((dur - t) / 0.02, 0.0, 1.0)
		buf[i] = (sin(phase) * 0.76 + slap) * env * 0.78 * tail
	return _samples_to_wav(buf)


func _make_shaker_hit() -> AudioStreamWAV:
	var dur: float = 0.06
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var prev: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var hp: float = raw - prev * 0.75
		prev = raw
		var env: float = minf(1.0, t / 0.003) * exp(-t * 58.0)
		buf[i] = hp * env * 0.36
	return _samples_to_wav(buf)


func _make_boss_lead_note(freq: float) -> AudioStreamWAV:
	var dur: float = 0.30
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.012) * exp(-t * 7.5)
		var bright: float = exp(-t * 14.0)
		var tone: float = sin(TAU * freq * t) * 0.56 \
			+ sin(TAU * freq * 2.0 * t) * (0.26 * (0.5 + 0.5 * bright)) \
			+ sin(TAU * freq * 3.0 * t) * (0.14 * bright) \
			+ sin(TAU * freq * 4.0 * t) * (0.06 * bright)
		var tail: float = clampf((dur - t) / 0.025, 0.0, 1.0)
		buf[i] = tone * env * 0.52 * tail
	return _samples_to_wav(buf)

class_name TouchScrollContainer
extends ScrollContainer
## Mobile-friendly ScrollContainer allowing smooth vertical touch-drag & kinetic fling scrolling
## from anywhere inside its bounds (including over cards, labels, icons, and buttons).

const DRAG_THRESHOLD: float = 16.0
const FLING_FRICTION: float = 6.5
const MIN_FLING_SPEED: float = 28.0
const SCROLLBAR_GUARD_PX: float = 24.0

var _touch_active: bool = false
var _touch_index: int = -1
var _dragging: bool = false
var _start_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _scroll_accum: float = 0.0
var _velocity_y: float = 0.0
var _last_move_msec: int = 0
var _last_drag_end_msec: int = -1000
var _pressed_button: BaseButton = null


func _ready() -> void:
	follow_focus = false
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = int(DRAG_THRESHOLD)
	child_entered_tree.connect(_on_descendant_added)
	call_deferred("apply_touch_filters")


func apply_touch_filters() -> void:
	## Ensures non-interactive children never swallow touch events and buttons pass drags through.
	for child: Node in get_children():
		if child is VScrollBar or child is HScrollBar:
			continue
		_configure_node_filter(child)


func _on_descendant_added(node: Node) -> void:
	if node is VScrollBar or node is HScrollBar:
		return
	call_deferred("_configure_node_filter", node)


func _configure_node_filter(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is BaseButton:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	elif node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_configure_node_filter(child)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_reset_touch_state()
		_velocity_y = 0.0
		return

	if not _dragging and absf(_velocity_y) > MIN_FLING_SPEED:
		var max_scroll: float = _get_max_vertical_scroll()
		_scroll_accum = clampf(_scroll_accum + _velocity_y * delta, 0.0, max_scroll)
		scroll_vertical = int(round(_scroll_accum))
		if _scroll_accum <= 0.0 or _scroll_accum >= max_scroll:
			_velocity_y = 0.0
		else:
			_velocity_y *= exp(-FLING_FRICTION * delta)
	elif not _dragging:
		_velocity_y = 0.0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	# Handle native Android touch events AND desktop mouse events (when emulate_touch_from_mouse
	# is enabled on desktop, Godot emits InputEventScreenTouch/ScreenDrag alongside mouse events).
	if event is InputEventScreenTouch:
		var touch_ev: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_ev.pressed:
			if not _touch_active and _is_pos_in_drag_zone(touch_ev.position):
				_begin_touch(touch_ev.position, touch_ev.index)
		elif _touch_active and touch_ev.index == _touch_index:
			var was_dragging: bool = _dragging
			_end_touch()
			if was_dragging:
				_last_drag_end_msec = Time.get_ticks_msec()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag_ev: InputEventScreenDrag = event as InputEventScreenDrag
		if _touch_active and drag_ev.index == _touch_index:
			_update_touch(drag_ev.position)
			if _dragging:
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not _touch_active and _is_pos_in_drag_zone(mb.position):
					_begin_touch(mb.position, -99)
			elif _touch_active and (_touch_index == -99 or _dragging):
				var was_dragging: bool = _dragging
				if _touch_index == -99:
					_end_touch()
				if was_dragging:
					_last_drag_end_msec = Time.get_ticks_msec()
					get_viewport().set_input_as_handled()
			elif not mb.pressed and Time.get_ticks_msec() - _last_drag_end_msec < 80:
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _touch_active and _touch_index == -99:
			_update_touch(mm.position)
			if _dragging:
				get_viewport().set_input_as_handled()


func _is_pos_in_drag_zone(pos: Vector2) -> bool:
	var rect: Rect2 = get_global_rect()
	if not rect.has_point(pos):
		return false
	# Leave the rightmost scrollbar strip to the native VScrollBar if visible
	var vbar: VScrollBar = get_v_scroll_bar()
	if vbar != null and vbar.visible and pos.x >= rect.end.x - SCROLLBAR_GUARD_PX:
		return false
	return true


func _begin_touch(pos: Vector2, idx: int) -> void:
	_touch_active = true
	_touch_index = idx
	_dragging = false
	_start_pos = pos
	_last_pos = pos
	_scroll_accum = float(scroll_vertical)
	_velocity_y = 0.0
	_last_move_msec = Time.get_ticks_msec()
	_pressed_button = _find_button_at(pos)


func _update_touch(pos: Vector2) -> void:
	var delta_vec: Vector2 = pos - _last_pos
	_last_pos = pos

	if not _dragging:
		var total_vec: Vector2 = pos - _start_pos
		if total_vec.length() >= DRAG_THRESHOLD:
			if absf(total_vec.y) >= absf(total_vec.x) * 0.65:
				_dragging = true
				_cancel_pressed_button()
				# Apply the initial drag distance smoothly from the threshold
				_apply_scroll_delta(-total_vec.y)
				_last_move_msec = Time.get_ticks_msec()
			else:
				# Horizontal gesture: don't hijack
				_reset_touch_state()
		return

	var now_msec: int = Time.get_ticks_msec()
	var dt: float = maxf(0.004, float(now_msec - _last_move_msec) / 1000.0)
	_last_move_msec = now_msec

	_apply_scroll_delta(-delta_vec.y)
	var inst_vel: float = -delta_vec.y / dt
	_velocity_y = lerpf(_velocity_y, clampf(inst_vel, -4200.0, 4200.0), 0.45)


func _end_touch() -> void:
	var now_msec: int = Time.get_ticks_msec()
	# If the finger paused before lifting, don't fling unexpectedly
	if now_msec - _last_move_msec > 90:
		_velocity_y = 0.0
	_reset_touch_state()


func _reset_touch_state() -> void:
	_touch_active = false
	_touch_index = -1
	_dragging = false
	_pressed_button = null


func _apply_scroll_delta(dy: float) -> void:
	var max_scroll: float = _get_max_vertical_scroll()
	_scroll_accum = clampf(_scroll_accum + dy, 0.0, max_scroll)
	scroll_vertical = int(round(_scroll_accum))


func _get_max_vertical_scroll() -> float:
	var content_h: float = 0.0
	for child: Node in get_children():
		if child is VScrollBar or child is HScrollBar:
			continue
		if child is Control:
			var c: Control = child as Control
			content_h = maxf(content_h, maxf(c.size.y, c.get_combined_minimum_size().y))
	return maxf(0.0, content_h - size.y)


func _find_button_at(pos: Vector2) -> BaseButton:
	return _find_button_recursive(self, pos)


func _find_button_recursive(node: Node, pos: Vector2) -> BaseButton:
	for i: int in range(node.get_child_count() - 1, -1, -1):
		var child: Node = node.get_child(i)
		if child is VScrollBar or child is HScrollBar:
			continue
		if child is Control and not (child as Control).visible:
			continue
		var nested: BaseButton = _find_button_recursive(child, pos)
		if nested != null:
			return nested
		if child is BaseButton:
			var btn: BaseButton = child as BaseButton
			if btn.get_global_rect().has_point(pos):
				return btn
	return null


func _cancel_pressed_button() -> void:
	if is_instance_valid(_pressed_button) and not _pressed_button.disabled:
		# Toggling disabled clears BaseButton's internal press state cleanly without firing pressed()
		_pressed_button.disabled = true
		_pressed_button.disabled = false
	_pressed_button = null

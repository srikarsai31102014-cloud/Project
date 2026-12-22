class_name VirtualJoystick
extends Control
## Multi-touch virtual joystick for iOS / Xogot landscape play.
## Tracks its own touch index so the right thumb can swipe-to-look or tap buttons simultaneously.

signal direction_changed(dir: Vector2)

@export var max_radius: float = 68.0
@export var deadzone: float = 0.14
@export var base_color: Color = Color(0.10, 0.12, 0.14, 0.48)
@export var ring_color: Color = Color(0.88, 0.90, 0.92, 0.42)
@export var knob_color: Color = Color(0.95, 0.96, 0.98, 0.82)

var output: Vector2 = Vector2.ZERO
var active_touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _mouse_dragging: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180, 180)
	set_process_input(true)


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, max_radius, base_color)
	draw_arc(center, max_radius, 0.0, TAU, 48, ring_color, 2.5, true)
	draw_arc(center, max_radius * 0.42, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.14), 1.5, true)
	var knob_pos := center + _knob_offset
	draw_circle(knob_pos, 26.0, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(knob_pos, 24.0, knob_color)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if active_touch_index == -1 and _is_point_inside(te.position):
				active_touch_index = te.index
				_update_from_global_pos(te.position)
				get_viewport().set_input_as_handled()
		else:
			if te.index == active_touch_index:
				_release()
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == active_touch_index:
			_update_from_global_pos(de.position)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and active_touch_index == -1 and _is_point_inside(mb.position):
				_mouse_dragging = true
				_update_from_global_pos(mb.position)
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				_release()

	elif event is InputEventMouseMotion and _mouse_dragging:
		_update_from_global_pos((event as InputEventMouseMotion).position)


func _is_point_inside(global_pt: Vector2) -> bool:
	var rect := get_global_rect().grow(18.0)
	return rect.has_point(global_pt)


func _update_from_global_pos(global_pt: Vector2) -> void:
	var center := get_global_rect().get_center()
	var delta := global_pt - center
	var dist := delta.length()
	if dist > max_radius:
		delta = delta.normalized() * max_radius
		dist = max_radius
	_knob_offset = delta

	var norm := delta / max_radius
	if norm.length() < deadzone:
		output = Vector2.ZERO
	else:
		var mag := (norm.length() - deadzone) / (1.0 - deadzone)
		output = norm.normalized() * clampf(mag, 0.0, 1.0)
	direction_changed.emit(output)
	queue_redraw()


func _release() -> void:
	active_touch_index = -1
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	direction_changed.emit(output)
	queue_redraw()


func reset_stick() -> void:
	_mouse_dragging = false
	_release()

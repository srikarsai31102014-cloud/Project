class_name CourierHUD
extends CanvasLayer
## Complete landscape iOS/Xogot HUD: left joystick, swipe-to-look pad, Interact / Ride Bicycle / Kick
## buttons, health bar, objective & clinic distance tracker, damage flash, and Win/Lose/Restart screen.

signal look_swiped(relative: Vector2)
signal interact_pressed
signal ride_bicycle_pressed
signal kick_pressed
signal restart_pressed

var joystick: CourierJoystick
var _interact_btn: Button
var _ride_btn: Button
var _kick_btn: Button
var _restart_top_btn: Button
var _health_bar: ProgressBar
var _health_label: Label
var _objective_label: Label
var _package_badge: Label
var _ride_stats_panel: PanelContainer
var _distance_label: Label
var _speed_label: Label
var _banner_label: Label
var _banner_timer: float = 0.0
var _damage_flash: ColorRect
var _damage_alpha: float = 0.0
var _wake_fade: ColorRect
var _end_overlay: Control
var _end_title: Label
var _end_subtitle: Label
var _end_restart_btn: Button
var _crosshair: Control
var _controls_root: Control

# Multi-touch swipe-to-look state
var _look_touch_index: int = -1
var _last_look_pos: Vector2 = Vector2.ZERO
var _mouse_look_dragging: bool = false
var _kick_highlight: bool = false


func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_state_signals()
	set_process_input(true)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Morning wake-up fade overlay
	_wake_fade = ColorRect.new()
	_wake_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wake_fade.color = Color(0.03, 0.04, 0.05, 0.0)
	_wake_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_wake_fade)

	# Red damage flash vignette
	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.color = Color(0.75, 0.06, 0.06, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage_flash)

	# Subtle first-person center dot
	_crosshair = ColorRect.new()
	_crosshair.size = Vector2(6, 6)
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.72)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -3
	_crosshair.offset_top = -3
	_crosshair.offset_right = 3
	_crosshair.offset_bottom = 3
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	# Top-left HUD card: Health + Objective + Package status
	var top_left := PanelContainer.new()
	top_left.position = Vector2(24, 20)
	top_left.custom_minimum_size = Vector2(360, 0)
	top_left.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.10, 0.12, 0.72), 12))
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 6)
	top_left.add_child(tl_vbox)

	var title_row := HBoxContainer.new()
	tl_vbox.add_child(title_row)

	var game_title := Label.new()
	game_title.text = "LAST COURIER"
	game_title.add_theme_font_size_override("font_size", 15)
	game_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	game_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(game_title)

	_package_badge = Label.new()
	_package_badge.text = "PACKAGE: MISSING"
	_package_badge.add_theme_font_size_override("font_size", 13)
	_package_badge.add_theme_color_override("font_color", Color(0.95, 0.65, 0.40))
	title_row.add_child(_package_badge)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	tl_vbox.add_child(hp_row)

	_health_bar = ProgressBar.new()
	_health_bar.min_value = 0.0
	_health_bar.max_value = GameState.MAX_HEALTH
	_health_bar.value = GameState.health
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(240, 18)
	_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_health_bar.add_theme_stylebox_override("background", _make_panel_style(Color(0.18, 0.18, 0.20, 0.9), 6))
	_health_bar.add_theme_stylebox_override("fill", _make_panel_style(Color(0.80, 0.22, 0.18, 0.95), 6))
	hp_row.add_child(_health_bar)

	_health_label = Label.new()
	_health_label.text = "100 HP"
	_health_label.add_theme_font_size_override("font_size", 14)
	_health_label.add_theme_color_override("font_color", Color.WHITE)
	hp_row.add_child(_health_label)

	_objective_label = Label.new()
	_objective_label.text = "Pick up the medicine package"
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_font_size_override("font_size", 15)
	_objective_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.97))
	tl_vbox.add_child(_objective_label)

	# Top-center riding stats: Clinic distance & Speed
	_ride_stats_panel = PanelContainer.new()
	_ride_stats_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_ride_stats_panel.offset_left = -140
	_ride_stats_panel.offset_right = 140
	_ride_stats_panel.offset_top = 20
	_ride_stats_panel.offset_bottom = 78
	_ride_stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.10, 0.12, 0.72), 12))
	_ride_stats_panel.visible = false
	_ride_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_ride_stats_panel)

	var rs_hbox := HBoxContainer.new()
	rs_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rs_hbox.add_theme_constant_override("separation", 22)
	_ride_stats_panel.add_child(rs_hbox)

	_distance_label = Label.new()
	_distance_label.text = "CLINIC: 200 m"
	_distance_label.add_theme_font_size_override("font_size", 17)
	_distance_label.add_theme_color_override("font_color", Color(0.75, 0.95, 0.80))
	rs_hbox.add_child(_distance_label)

	_speed_label = Label.new()
	_speed_label.text = "0 km/h"
	_speed_label.add_theme_font_size_override("font_size", 17)
	_speed_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	rs_hbox.add_child(_speed_label)

	# Top-right compact Restart button (always reachable)
	_restart_top_btn = _make_action_button("Restart", Color(0.20, 0.24, 0.28, 0.78), 15)
	_restart_top_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_restart_top_btn.offset_left = -124
	_restart_top_btn.offset_right = -24
	_restart_top_btn.offset_top = 20
	_restart_top_btn.offset_bottom = 62
	_restart_top_btn.pressed.connect(func() -> void: restart_pressed.emit())
	root.add_child(_restart_top_btn)

	# Status banner (mid-top)
	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -280
	_banner_label.offset_right = 280
	_banner_label.offset_top = 92
	_banner_label.offset_bottom = 132
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 21)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	_banner_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_banner_label.add_theme_constant_override("shadow_offset_x", 2)
	_banner_label.add_theme_constant_override("shadow_offset_y", 2)
	_banner_label.visible = false
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_label)

	# Gameplay touch controls container
	_controls_root = Control.new()
	_controls_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_controls_root)

	# Left virtual joystick (bottom-left with safe margin for iPhone rounded corners)
	joystick = CourierJoystick.new()
	joystick.name = "LeftJoystick"
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 36
	joystick.offset_top = -216
	joystick.offset_right = 216
	joystick.offset_bottom = -36
	_controls_root.add_child(joystick)

	# Right-side action buttons stack (bottom-right)
	var btn_box := VBoxContainer.new()
	btn_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_box.offset_left = -224
	btn_box.offset_right = -34
	btn_box.offset_top = -244
	btn_box.offset_bottom = -34
	btn_box.alignment = BoxContainer.ALIGNMENT_END
	btn_box.add_theme_constant_override("separation", 14)
	btn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_root.add_child(btn_box)

	_interact_btn = _make_action_button("Interact", Color(0.18, 0.52, 0.42, 0.90), 20)
	_interact_btn.custom_minimum_size = Vector2(186, 66)
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func() -> void: interact_pressed.emit())
	btn_box.add_child(_interact_btn)

	_ride_btn = _make_action_button("Ride Bicycle", Color(0.16, 0.48, 0.68, 0.94), 20)
	_ride_btn.custom_minimum_size = Vector2(186, 70)
	_ride_btn.visible = false
	_ride_btn.pressed.connect(func() -> void: ride_bicycle_pressed.emit())
	btn_box.add_child(_ride_btn)

	_kick_btn = _make_action_button("Kick", Color(0.76, 0.34, 0.14, 0.92), 22)
	_kick_btn.custom_minimum_size = Vector2(186, 78)
	_kick_btn.visible = false
	_kick_btn.pressed.connect(func() -> void: kick_pressed.emit())
	btn_box.add_child(_kick_btn)

	# Subtle swipe hint at bottom center
	var hint := Label.new()
	hint.text = "Left Stick: Move / Steer   |   Drag Screen: Look Around"
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -260
	hint.offset_right = 260
	hint.offset_top = -34
	hint.offset_bottom = -10
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.88, 0.90, 0.92, 0.65))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_root.add_child(hint)

	# Win / Lose End Screen Overlay
	_end_overlay = ColorRect.new()
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.03, 0.04, 0.05, 0.78)
	_end_overlay.visible = false
	root.add_child(_end_overlay)

	var end_card := PanelContainer.new()
	end_card.set_anchors_preset(Control.PRESET_CENTER)
	end_card.offset_left = -250
	end_card.offset_right = 250
	end_card.offset_top = -130
	end_card.offset_bottom = 130
	end_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.12, 0.14, 0.95), 18))
	_end_overlay.add_child(end_card)

	var end_vbox := VBoxContainer.new()
	end_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vbox.add_theme_constant_override("separation", 18)
	end_card.add_child(end_vbox)

	_end_title = Label.new()
	_end_title.text = "DELIVERY COMPLETE"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	end_vbox.add_child(_end_title)

	_end_subtitle = Label.new()
	_end_subtitle.text = "You reached the clinic with the medicine!"
	_end_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_subtitle.add_theme_font_size_override("font_size", 17)
	_end_subtitle.add_theme_color_override("font_color", Color(0.86, 0.90, 0.92))
	end_vbox.add_child(_end_subtitle)

	_end_restart_btn = _make_action_button("Restart", Color(0.20, 0.56, 0.44, 0.96), 22)
	_end_restart_btn.custom_minimum_size = Vector2(220, 62)
	_end_restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_end_restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	end_vbox.add_child(_end_restart_btn)


func _connect_state_signals() -> void:
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.health_changed.connect(_on_health_changed)
	GameState.objective_changed.connect(_on_objective_changed)
	GameState.prompt_changed.connect(_on_prompt_changed)
	GameState.status_banner.connect(_on_status_banner)
	GameState.bike_speed_changed.connect(_on_bike_speed_changed)
	GameState.clinic_distance_changed.connect(_on_clinic_distance_changed)
	GameState.player_damaged.connect(_on_player_damaged)
	GameState.kick_feedback.connect(_on_kick_feedback)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_label.visible = false

	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - delta * 1.8)
		_damage_flash.color = Color(0.78, 0.05, 0.05, _damage_alpha * 0.45)

	if GameState.has_package:
		_package_badge.text = "PACKAGE: SECURED"
		_package_badge.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
	else:
		_package_badge.text = "PACKAGE: MISSING"
		_package_badge.add_theme_color_override("font_color", Color(0.95, 0.65, 0.40))


func _input(event: InputEvent) -> void:
	if _end_overlay.visible:
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if te.index == joystick.active_touch_index:
				return
			if _is_point_on_ui_control(te.position):
				return
			if _look_touch_index == -1:
				_look_touch_index = te.index
				_last_look_pos = te.position
		else:
			if te.index == _look_touch_index:
				_look_touch_index = -1

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _look_touch_index:
			var rel := de.position - _last_look_pos
			_last_look_pos = de.position
			look_swiped.emit(rel)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and not _is_point_on_ui_control(mb.position)):
			if mb.pressed:
				_mouse_look_dragging = true
				_last_look_pos = mb.position
			else:
				_mouse_look_dragging = false

	elif event is InputEventMouseMotion and _mouse_look_dragging:
		var mm := event as InputEventMouseMotion
		look_swiped.emit(mm.relative)


func _is_point_on_ui_control(pt: Vector2) -> bool:
	var checks: Array[Control] = [joystick, _interact_btn, _ride_btn, _kick_btn, _restart_top_btn]
	for ctrl in checks:
		if ctrl and ctrl.is_visible_in_tree() and ctrl.get_global_rect().grow(10.0).has_point(pt):
			return true
	return false


func set_wake_fade(alpha: float) -> void:
	if _wake_fade:
		_wake_fade.color = Color(0.02, 0.03, 0.04, clampf(alpha, 0.0, 1.0))


func set_kick_enemy_in_range(in_range: bool) -> void:
	if _kick_highlight == in_range:
		return
	_kick_highlight = in_range
	if in_range:
		_kick_btn.text = "KICK!"
		_kick_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.92, 0.24, 0.10, 0.98), 16, Color(1.0, 0.85, 0.4, 0.95)))
	else:
		_kick_btn.text = "Kick"
		_kick_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.72, 0.34, 0.14, 0.85), 16))


func get_move_vector() -> Vector2:
	var joy_vec: Vector2 = joystick.output if joystick else Vector2.ZERO
	var kb_vec: Vector2 = Vector2.ZERO
	kb_vec.x = Input.get_axis("move_left", "move_right")
	kb_vec.y = Input.get_axis("move_forward", "move_back")
	if joy_vec.length_squared() > kb_vec.length_squared():
		return joy_vec
	return kb_vec.limit_length(1.0)


func _on_phase_changed(new_phase: int) -> void:
	_crosshair.visible = (new_phase == GameState.Phase.BEDROOM)
	_ride_stats_panel.visible = (new_phase == GameState.Phase.RIDING_BIKE)
	_kick_btn.visible = (new_phase == GameState.Phase.RIDING_BIKE)
	_controls_root.visible = (new_phase != GameState.Phase.VICTORY and new_phase != GameState.Phase.GAME_OVER)
	if new_phase == GameState.Phase.RIDING_BIKE:
		_ride_btn.visible = false
		_interact_btn.visible = false
	elif new_phase == GameState.Phase.VICTORY:
		joystick.reset_stick()
		_end_overlay.visible = true
		_end_title.text = "DELIVERY COMPLETE"
		_end_title.add_theme_color_override("font_color", Color(0.50, 0.96, 0.68))
		_end_subtitle.text = "You delivered the medicine safely to the clinic!\nHealth Remaining: %d / %d" % [int(round(GameState.health)), int(GameState.MAX_HEALTH)]
	elif new_phase == GameState.Phase.GAME_OVER:
		joystick.reset_stick()
		_end_overlay.visible = true
		_end_title.text = "PACKAGE LOST"
		_end_title.add_theme_color_override("font_color", Color(0.98, 0.36, 0.30))
		_end_subtitle.text = "Your health ran out before reaching the clinic.\nWatch for obstacles and kick scavengers away!"
	else:
		_end_overlay.visible = false


func _on_health_changed(current_hp: float, max_hp: float) -> void:
	_health_bar.max_value = max_hp
	_health_bar.value = current_hp
	_health_label.text = "%d HP" % int(ceil(current_hp))


func _on_objective_changed(text: String) -> void:
	_objective_label.text = text


func _on_prompt_changed(action_type: String, label: String, show_prompt: bool) -> void:
	if action_type == "interact":
		_interact_btn.text = label if label != "" else "Interact"
		_interact_btn.visible = show_prompt and GameState.phase != GameState.Phase.RIDING_BIKE
	elif action_type == "ride":
		_ride_btn.text = label if label != "" else "Ride Bicycle"
		_ride_btn.visible = show_prompt and GameState.phase == GameState.Phase.OUTSIDE_ON_FOOT
	elif action_type == "":
		_interact_btn.visible = false
		_ride_btn.visible = false


func _on_status_banner(message: String, duration: float) -> void:
	_banner_label.text = message
	_banner_label.visible = true
	_banner_timer = duration


func _on_bike_speed_changed(speed_kmh: float) -> void:
	_speed_label.text = "%d km/h" % int(round(speed_kmh))


func _on_clinic_distance_changed(distance_m: float) -> void:
	_distance_label.text = "CLINIC: %d m" % int(maxf(0.0, round(distance_m)))


func _on_player_damaged(_amount: float) -> void:
	_damage_alpha = 1.0


func _on_kick_feedback(hit_enemy: bool) -> void:
	if hit_enemy:
		_on_status_banner("Scavenger Kicked Back!", 1.3)


func _make_panel_style(bg: Color, radius: int, border: Color = Color(1, 1, 1, 0.14)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _make_action_button(label_text: String, bg: Color, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, 16))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.12), 16))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.18), 16, Color(1, 1, 1, 0.55)))
	return btn

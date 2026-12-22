class_name CourierPlayer
extends CharacterBody3D
## Player controller handling:
## 1) First-person morning wake-up on bedroom bed & walking indoors
## 2) Interacting with the medicine package & bedroom door
## 3) Smooth First-Person -> Third-Person camera transition when stepping outside
## 4) Mounting the parked bicycle ("Ride Bicycle")
## 5) Bicycle steering, pedaling, obstacle collisions, and kicking scavengers away

signal bike_mounted
signal kick_performed(world_pos: Vector3, side_dir: Vector3, radius: float)

@export var walk_speed: float = 3.6
@export var bike_max_speed: float = 15.8
@export var bike_accel: float = 11.5
@export var bike_brake: float = 16.0
@export var bike_steer_speed: float = 1.95
@export var look_sensitivity: float = 0.0052

var hud: CourierHUD = null
var medicine_node: Node3D = null
var door_node: Node3D = null
var parked_bike_node: Node3D = null
var street_obstacles_water_zones: Array[Vector2] = [Vector2(-46.0, -34.0), Vector2(-112.0, -96.0), Vector2(-170.0, -154.0)]

# Camera & smooth FP -> 3P transition
var camera_rig: Node3D
var camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = 0.0
var _cam_blend: float = 0.0 # 0.0 = First Person, 1.0 = Third Person
var _cam_target_blend: float = 0.0
var _cam_recenter_timer: float = 0.0
var _cam_shake: float = 0.0

# Wake-up animation state
var _wake_timer: float = 0.0
const WAKE_DURATION: float = 1.9
var _bed_eye_pos: Vector3 = Vector3(-1.35, 1.05, 12.15)
var _stand_pos: Vector3 = Vector3(-0.35, 0.28, 11.85)

# Visuals (Grab3D rigged courier + mounted mountain bike + backpack medicine box)
var _visual_root: Node3D
var _courier_model: Node3D
var _animator: CourierAnimator
var _mounted_bike: CourierBikeVisual
var _carried_package: Node3D
var _collision_shape: CollisionShape3D

# Riding & combat state
var bike_speed: float = 0.0
var _bike_heading: float = 0.0 # 0 = facing -Z (down the street toward clinic)
var _steer_smooth: float = 0.0
var _kick_cooldown: float = 0.0
var _hit_invuln: float = 0.0
var _door_opened: bool = false
var _door_open_angle: float = 0.0
var _door_pivot: Node3D = null
var _current_interact_target: String = ""
var _nearby_scavengers: Array[Node3D] = []


func _ready() -> void:
	collision_layer = 2 # Layer 2: Player
	collision_mask = 1 | 4 # World + Scavengers

	_collision_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	_collision_shape.shape = cap
	_collision_shape.position = Vector3(0.0, 0.85, 0.0)
	add_child(_collision_shape)

	_setup_visuals()
	_setup_camera()


func _setup_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Grab3D rigged humanoid courier (CC0)
	_courier_model = CourierAssets.instantiate_model("res://assets/models/characters/courier_hiker.glb")
	if _courier_model:
		_courier_model.name = "CourierRigged"
		# Grab3D characters face +Z; rotate PI around Y so character faces -Z forward
		_courier_model.rotation.y = PI
		_visual_root.add_child(_courier_model)
		CourierAssets.set_shadow_and_lod(_courier_model, true)

		_animator = CourierAnimator.new()
		_animator.name = "CourierAnimator"
		add_child(_animator)
		_animator.bind_model(_courier_model)

	# Medicine package attached to courier's back once picked up
	_carried_package = CourierAssets.instantiate_model("res://assets/models/polyhaven/medical_box/medical_box_2k.gltf")
	if _carried_package:
		_carried_package.name = "CarriedMedicineBox"
		_carried_package.scale = Vector3.ONE * 0.55
		_carried_package.position = Vector3(0.0, 1.24, 0.25)
		_carried_package.rotation = Vector3(0.25, 0.0, 0.0)
		_carried_package.visible = false
		_visual_root.add_child(_carried_package)

	# Mounted Grab3D mountain bike (hidden until player presses Ride Bicycle)
	_mounted_bike = CourierBikeVisual.new()
	_mounted_bike.name = "MountedMountainBike"
	_mounted_bike.setup("res://assets/models/vehicles/mountain_bike.glb", 1.05, 0.36)
	_mounted_bike.visible = false
	_visual_root.add_child(_mounted_bike)


func _setup_camera() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 68.0
	camera.near = 0.08
	camera.far = 260.0
	camera.current = true
	camera_rig.add_child(camera)


func start_morning_wake_up(door_pivot_ref: Node3D) -> void:
	_door_pivot = door_pivot_ref
	_door_opened = false
	_door_open_angle = 0.0
	if _door_pivot:
		_door_pivot.rotation.y = 0.0

	global_position = _stand_pos
	velocity = Vector3.ZERO
	_yaw = 0.38 # Looking slightly toward nightstand/door
	_pitch = 0.22
	_cam_blend = 0.0
	_cam_target_blend = 0.0
	_wake_timer = 0.0
	bike_speed = 0.0
	_bike_heading = 0.0
	_steer_smooth = 0.0
	_kick_cooldown = 0.0
	_hit_invuln = 0.0

	if _mounted_bike:
		_mounted_bike.visible = false
	if _carried_package:
		_carried_package.visible = false
	if _courier_model:
		_courier_model.visible = false # Hidden in first-person
		_courier_model.position = Vector3.ZERO
		_courier_model.rotation.y = PI
	if _animator:
		_animator.mode = CourierAnimator.Mode.IDLE

	_visual_root.rotation = Vector3.ZERO
	GameState.set_phase(GameState.Phase.WAKE_UP)


func set_scavengers_list(list: Array[Node3D]) -> void:
	_nearby_scavengers = list


func on_look_swiped(relative: Vector2) -> void:
	if GameState.phase == GameState.Phase.WAKE_UP or GameState.phase == GameState.Phase.VICTORY or GameState.phase == GameState.Phase.GAME_OVER:
		return
	_yaw -= relative.x * look_sensitivity
	_pitch = clampf(_pitch - relative.y * look_sensitivity, -0.78, 0.85)
	_cam_recenter_timer = 2.2


func on_interact_pressed() -> void:
	if GameState.phase == GameState.Phase.BEDROOM:
		if _current_interact_target == "package" and not GameState.has_package:
			_pick_up_package()
		elif _current_interact_target == "door":
			if GameState.has_package:
				_open_bedroom_door()
			else:
				GameState.status_banner.emit("Grab the medicine package on the nightstand first!", 2.2)
	elif GameState.phase == GameState.Phase.OUTSIDE_ON_FOOT:
		if _current_interact_target == "door" and not _door_opened:
			_open_bedroom_door()


func on_ride_bicycle_pressed() -> void:
	if GameState.phase != GameState.Phase.OUTSIDE_ON_FOOT:
		return
	if parked_bike_node == null or global_position.distance_to(parked_bike_node.global_position) > 4.2:
		return
	_mount_bicycle()


func on_kick_pressed() -> void:
	if GameState.phase != GameState.Phase.RIDING_BIKE:
		return
	if _kick_cooldown > 0.0:
		return
	_kick_cooldown = 0.55

	# Choose kick side toward nearest scavenger (or right leg if none close)
	var kick_side := 1.0
	var nearest_dist := 999.0
	var right_vec := Vector3(cos(_bike_heading), 0.0, -sin(_bike_heading))
	for scav in _nearby_scavengers:
		if not is_instance_valid(scav):
			continue
		var d := global_position.distance_to(scav.global_position)
		if d < nearest_dist:
			nearest_dist = d
			var to_scav := scav.global_position - global_position
			kick_side = 1.0 if to_scav.dot(right_vec) >= 0.0 else -1.0

	if _animator:
		_animator.trigger_kick(kick_side)

	var side_dir := right_vec * kick_side
	kick_performed.emit(global_position, side_dir, 4.1)
	_cam_shake = maxf(_cam_shake, 0.14)


func take_scavenger_hit(damage: float, push_dir: Vector3) -> void:
	if _hit_invuln > 0.0:
		return
	_hit_invuln = 1.0
	_cam_shake = 0.34
	velocity += push_dir * 4.5
	bike_speed = maxf(bike_speed * 0.78, 3.5)
	if _animator:
		_animator.trigger_stagger(1.0)
	GameState.apply_damage(damage)


func _pick_up_package() -> void:
	GameState.mark_package_picked_up()
	if medicine_node:
		medicine_node.visible = false
	if _carried_package:
		_carried_package.visible = true
	GameState.prompt_changed.emit("interact", "", false)


func _open_bedroom_door() -> void:
	if _door_opened:
		return
	_door_opened = true
	# Disable door collider so player walks straight out to the porch
	if door_node:
		for col in door_node.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = true
	GameState.status_banner.emit("Step outside to your bicycle", 2.4)
	GameState.prompt_changed.emit("interact", "", false)


func _mount_bicycle() -> void:
	GameState.is_riding = true
	if parked_bike_node:
		global_position = Vector3(parked_bike_node.global_position.x, 0.02, parked_bike_node.global_position.z)
		parked_bike_node.visible = false
		for col in parked_bike_node.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = true

	_bike_heading = 0.0 # Face straight down the flooded avenue (-Z)
	_yaw = 0.0
	_pitch = -0.14
	bike_speed = 4.5
	_cam_blend = 1.0
	_cam_target_blend = 1.0

	if _mounted_bike:
		_mounted_bike.visible = true
	if _courier_model:
		_courier_model.visible = true
		# Position rigged courier seated cleanly on the mountain bike saddle
		_courier_model.position = Vector3(0.0, 0.20, 0.24)
		_courier_model.rotation.y = PI
	if _carried_package:
		_carried_package.visible = true
		_carried_package.position = Vector3(0.0, 1.38, 0.50)
		_carried_package.rotation = Vector3(0.45, 0.0, 0.0)
	if _animator:
		_animator.mode = CourierAnimator.Mode.BIKE_RIDE

	GameState.set_phase(GameState.Phase.RIDING_BIKE)
	GameState.status_banner.emit("Scavengers spotted! Pedal to the Clinic!", 3.2)
	bike_mounted.emit()


func _physics_process(delta: float) -> void:
	if _kick_cooldown > 0.0:
		_kick_cooldown = maxf(0.0, _kick_cooldown - delta)
	if _hit_invuln > 0.0:
		_hit_invuln = maxf(0.0, _hit_invuln - delta)
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.4)

	# Smoothly swing bedroom door open when unlocked
	if _door_opened and _door_pivot and _door_open_angle < 1.65:
		_door_open_angle = minf(1.65, _door_open_angle + delta * 3.4)
		_door_pivot.rotation.y = _door_open_angle

	# Keyboard shortcuts for testing on desktop / external keyboard in Xogot
	if Input.is_action_just_pressed("interact"):
		if GameState.phase == GameState.Phase.OUTSIDE_ON_FOOT and parked_bike_node and global_position.distance_to(parked_bike_node.global_position) <= 4.0:
			on_ride_bicycle_pressed()
		else:
			on_interact_pressed()
	if Input.is_action_just_pressed("kick"):
		on_kick_pressed()

	match GameState.phase:
		GameState.Phase.WAKE_UP:
			_process_wake_up(delta)
		GameState.Phase.BEDROOM, GameState.Phase.OUTSIDE_ON_FOOT:
			_process_on_foot(delta)
		GameState.Phase.RIDING_BIKE:
			_process_riding_bike(delta)
		GameState.Phase.VICTORY, GameState.Phase.GAME_OVER:
			velocity = velocity.move_toward(Vector3.ZERO, delta * 12.0)
			_update_camera(delta)


func _process_wake_up(delta: float) -> void:
	_wake_timer += delta
	var t := clampf(_wake_timer / WAKE_DURATION, 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	if hud:
		hud.set_wake_fade(clampf(1.0 - t * 1.8, 0.0, 1.0))

	# Smoothly sit up from the bed and stand next to it in FIRST person
	var eye_world := _bed_eye_pos.lerp(_stand_pos + Vector3(0.0, 1.60, 0.0), smooth)
	camera_rig.global_position = eye_world
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	camera_rig.rotation = Vector3(lerpf(0.28, -0.06, smooth), lerpf(0.65, 0.20, smooth), lerpf(-0.18, 0.0, smooth))

	if t >= 1.0:
		if hud:
			hud.set_wake_fade(0.0)
		_yaw = 0.20
		_pitch = -0.06
		GameState.set_phase(GameState.Phase.BEDROOM)
		GameState.status_banner.emit("Morning. Grab the medicine and get out.", 2.8)


func _process_on_foot(delta: float) -> void:
	var move_in: Vector2 = hud.get_move_vector() if hud else Vector2.ZERO
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var wish_dir := (right * move_in.x + forward * (-move_in.y))
	if wish_dir.length() > 1.0:
		wish_dir = wish_dir.normalized()

	var target_vel := wish_dir * walk_speed
	velocity.x = lerpf(velocity.x, target_vel.x, clampf(delta * 10.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, clampf(delta * 10.0, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	# Keep player inside the avenue bounds
	global_position.x = clampf(global_position.x, -8.6, 8.6)
	global_position.z = clampf(global_position.z, -206.0, 13.7)

	# Rotate courier mesh in third-person to face movement direction
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.15:
		var target_rot := atan2(-velocity.x, -velocity.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_rot, clampf(delta * 10.0, 0.0, 1.0))
		if _animator:
			_animator.mode = CourierAnimator.Mode.WALK
			_animator.move_speed = horiz_speed
	else:
		if _animator:
			_animator.mode = CourierAnimator.Mode.IDLE

	# Detect stepping outside the bedroom door -> smooth FP to 3P camera transition!
	if GameState.phase == GameState.Phase.BEDROOM and global_position.z < 8.45:
		_cam_target_blend = 1.0
		GameState.set_phase(GameState.Phase.OUTSIDE_ON_FOOT)
		GameState.status_banner.emit("Outside! Head to your bicycle.", 2.6)
	elif GameState.phase == GameState.Phase.OUTSIDE_ON_FOOT and global_position.z > 9.35:
		_cam_target_blend = 0.0
		GameState.set_phase(GameState.Phase.BEDROOM)

	_update_on_foot_prompts()
	_update_camera(delta)


func _update_on_foot_prompts() -> void:
	_current_interact_target = ""

	if GameState.phase == GameState.Phase.BEDROOM:
		GameState.prompt_changed.emit("ride", "", false)
		if not GameState.has_package and medicine_node and global_position.distance_to(medicine_node.global_position) < 2.6:
			_current_interact_target = "package"
			GameState.prompt_changed.emit("interact", "Pick Up Medicine", true)
			return
		if door_node and not _door_opened and global_position.distance_to(door_node.global_position) < 2.5:
			_current_interact_target = "door"
			if GameState.has_package:
				GameState.prompt_changed.emit("interact", "Open Door", true)
			else:
				GameState.prompt_changed.emit("interact", "Need Medicine", true)
			return
		GameState.prompt_changed.emit("interact", "", false)

	elif GameState.phase == GameState.Phase.OUTSIDE_ON_FOOT:
		GameState.prompt_changed.emit("interact", "", false)
		if parked_bike_node and parked_bike_node.visible and global_position.distance_to(parked_bike_node.global_position) < 3.6:
			GameState.prompt_changed.emit("ride", "Ride Bicycle", true)
		else:
			GameState.prompt_changed.emit("ride", "", false)


func _process_riding_bike(delta: float) -> void:
	var move_in: Vector2 = hud.get_move_vector() if hud else Vector2.ZERO
	var throttle: float = -move_in.y # Pushing joystick UP = pedal forward (+1)
	var steer_in: float = -move_in.x # Pushing joystick LEFT = positive heading delta

	# Standing floodwater slowdown
	var in_water: bool = false
	for wz in street_obstacles_water_zones:
		if global_position.z >= wz.x and global_position.z <= wz.y:
			in_water = true
			break
	if absf(global_position.x) > 4.4:
		in_water = true
	var top_speed: float = bike_max_speed * (0.82 if in_water else 1.0)

	if throttle > 0.08:
		bike_speed = move_toward(bike_speed, top_speed * clampf(throttle, 0.35, 1.0), bike_accel * delta)
	elif throttle < -0.15:
		bike_speed = move_toward(bike_speed, 0.0, bike_brake * delta)
	else:
		# Gentle coasting roll friction
		bike_speed = move_toward(bike_speed, 2.2, 2.8 * delta)

	_steer_smooth = lerpf(_steer_smooth, steer_in, clampf(delta * 8.5, 0.0, 1.0))
	var steer_effectiveness: float = clampf(bike_speed / 5.0, 0.35, 1.0)
	_bike_heading += _steer_smooth * bike_steer_speed * steer_effectiveness * delta
	# Keep rider generally heading down the flooded avenue (still allows weaving & dodging!)
	_bike_heading = clampf(_bike_heading, -1.25, 1.25)

	var forward := Vector3(-sin(_bike_heading), 0.0, -cos(_bike_heading))
	velocity.x = forward.x * bike_speed
	velocity.z = forward.z * bike_speed
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0

	var prev_speed: float = bike_speed
	move_and_slide()

	# Keep bike within street curbs / sidewalks
	if global_position.x < -7.2:
		global_position.x = -7.2
		_bike_heading = minf(_bike_heading, 0.0)
	elif global_position.x > 7.2:
		global_position.x = 7.2
		_bike_heading = maxf(_bike_heading, 0.0)

	# Obstacle impact feedback
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider and collider is Node and (collider as Node).is_in_group("obstacles") and prev_speed > 5.0:
			var normal := col.get_normal()
			if absf(normal.y) < 0.5:
				bike_speed = maxf(2.5, prev_speed * 0.42)
				if _hit_invuln <= 0.0:
					_hit_invuln = 0.9
					_cam_shake = 0.28
					GameState.apply_damage(10.0)
					GameState.status_banner.emit("Watch the wreckage!", 1.2)
				# Slide gently off the obstacle horizontally
				global_position += Vector3(normal.x, 0.0, normal.z).normalized() * 0.18
				break

	# Visual bike banking, wheel spin, crank pedaling & rigged courier animation
	_visual_root.rotation.y = _bike_heading
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, _steer_smooth * 0.22 * steer_effectiveness, clampf(delta * 9.0, 0.0, 1.0))

	if _mounted_bike:
		_mounted_bike.update_motion(bike_speed, _steer_smooth, delta)
	if _animator:
		_animator.mode = CourierAnimator.Mode.BIKE_RIDE
		_animator.pedal_phase = _mounted_bike.get_pedal_phase() if _mounted_bike else 0.0
		_animator.steer_angle = _steer_smooth

	# Check if any scavenger is inside kick range to pulse the Kick button
	var enemy_close: bool = false
	for scav in _nearby_scavengers:
		if is_instance_valid(scav) and global_position.distance_to(scav.global_position) <= 4.1:
			enemy_close = true
			break
	if hud:
		hud.set_kick_enemy_in_range(enemy_close)

	# Auto-recenter third-person camera behind bike when not swiping
	if _cam_recenter_timer > 0.0:
		_cam_recenter_timer -= delta
	else:
		_yaw = lerp_angle(_yaw, _bike_heading, clampf(delta * 3.0, 0.0, 1.0))
		_pitch = lerpf(_pitch, -0.14, clampf(delta * 2.5, 0.0, 1.0))

	# Emit HUD telemetry
	GameState.bike_speed_changed.emit(bike_speed * 3.6)
	var clinic_dist: float = maxf(0.0, global_position.z - GameState.clinic_position.z)
	GameState.clinic_distance_changed.emit(clinic_dist)

	# Check victory arrival at Clinic
	if global_position.z <= GameState.clinic_position.z + 7.5:
		GameState.set_phase(GameState.Phase.VICTORY)

	_update_camera(delta)


func _update_camera(delta: float) -> void:
	_cam_blend = move_toward(_cam_blend, _cam_target_blend, delta * 1.85)
	var smooth_blend: float = _cam_blend * _cam_blend * (3.0 - 2.0 * _cam_blend)

	# Show third-person rigged courier once blend passes 0.25
	if _courier_model:
		_courier_model.visible = (smooth_blend > 0.25) or GameState.is_riding

	var fp_eye: Vector3 = global_position + Vector3(0.0, 1.60, 0.0)
	var is_bike: bool = (GameState.phase == GameState.Phase.RIDING_BIKE)
	var tp_dist: float = 4.35 if is_bike else 3.35
	var tp_height: float = 2.05 if is_bike else 1.72
	var tp_shoulder: float = 0.22 if not is_bike else 0.0

	var rot_basis := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var look_back := rot_basis.z # +Z in camera basis points behind the camera
	var right_dir := rot_basis.x

	var pivot := global_position + Vector3(0.0, tp_height, 0.0) + right_dir * tp_shoulder
	var desired_tp := pivot + look_back * tp_dist

	# Prevent third-person camera from clipping through building walls
	if smooth_blend > 0.05:
		var space := get_world_3d().direct_space_state
		if space:
			var query := PhysicsRayQueryParameters3D.create(pivot, desired_tp, 1)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"]
				desired_tp = hit_pos + (pivot - desired_tp).normalized() * 0.28

	var final_pos := fp_eye.lerp(desired_tp, smooth_blend)
	if _cam_shake > 0.005:
		final_pos += Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			0.0
		) * (_cam_shake * 0.16)

	camera_rig.global_position = final_pos
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

	if smooth_blend < 0.02:
		camera_rig.rotation = Vector3(_pitch, _yaw, 0.0)
	else:
		var fp_look_target := fp_eye - rot_basis.z * 8.0
		var tp_look_target := global_position + Vector3(0.0, 1.32, 0.0) - rot_basis.z * 6.0
		var look_target := fp_look_target.lerp(tp_look_target, smooth_blend)
		if final_pos.distance_squared_to(look_target) > 0.01:
			camera_rig.look_at(look_target, Vector3.UP)

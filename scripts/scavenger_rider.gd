class_name CourierScavenger
extends CharacterBody3D
## Enemy scavenger riding a Grab3D BMX bicycle with rigged humanoid animation, obstacle weaving,
## flanking pursuit, close-range ramming attack, and knockback stagger when kicked by the player.

var target_player: CourierPlayer = null
var flank_side: float = 1.0 # +1 chases player's right flank, -1 chases player's left flank
var base_speed: float = 15.2
var active: bool = false

var _visual_root: Node3D
var _bike: CourierBikeVisual
var _rider_model: Node3D
var _animator: CourierAnimator
var _warning_ring: MeshInstance3D

var _speed: float = 0.0
var _heading: float = 0.0
var _steer_smooth: float = 0.0
var _stun_timer: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _attack_cooldown: float = 1.2
var _attack_windup: float = 0.0


func setup_scavenger(character_glb: String, side: float, frame_color: Color) -> void:
	flank_side = side
	collision_layer = 4 # Layer 3: Scavengers
	collision_mask = 1 # World obstacles

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	_visual_root = Node3D.new()
	_visual_root.name = "ScavengerVisual"
	add_child(_visual_root)

	# Grab3D CC0 BMX bicycle
	_bike = CourierBikeVisual.new()
	_bike.name = "ScavengerBMX"
	_bike.setup("res://assets/models/vehicles/bmx_bike.glb", 1.22, 0.26, frame_color)
	_visual_root.add_child(_bike)

	# Grab3D CC0 rigged humanoid scavenger
	_rider_model = CourierAssets.instantiate_model(character_glb)
	if _rider_model:
		_rider_model.name = "ScavengerRigged"
		_rider_model.rotation.y = PI
		_rider_model.position = Vector3(0.0, 0.16, 0.16)
		_visual_root.add_child(_rider_model)
		CourierAssets.set_shadow_and_lod(_rider_model, true, 95.0)
		GameState.register_distant_detail_node(_rider_model, 95.0)

		_animator = CourierAnimator.new()
		_animator.name = "ScavengerAnimator"
		add_child(_animator)
		_animator.bind_model(_rider_model)
		_animator.mode = CourierAnimator.Mode.BIKE_RIDE

	# Subtle ground threat ring when closing in to strike
	_warning_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.05
	_warning_ring.mesh = torus
	_warning_ring.position = Vector3(0.0, 0.06, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.95, 0.22, 0.12, 0.65)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.25, 0.10)
	ring_mat.emission_energy_multiplier = 1.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warning_ring.material_override = ring_mat
	_warning_ring.visible = false
	add_child(_warning_ring)

	visible = false
	active = false


func activate_chase(spawn_pos: Vector3, player: CourierPlayer) -> void:
	target_player = player
	global_position = spawn_pos
	_heading = 0.0
	_speed = 11.5
	_stun_timer = 0.0
	_knockback_vel = Vector3.ZERO
	_attack_cooldown = 1.6
	_attack_windup = 0.0
	active = true
	visible = true


func deactivate() -> void:
	active = false
	visible = false
	_warning_ring.visible = false


func apply_kick_knockback(kick_dir: Vector3) -> void:
	var push := Vector3(kick_dir.x, 0.0, kick_dir.z)
	if push.length_squared() < 0.01:
		push = Vector3(flank_side, 0.0, 0.2)
	push = push.normalized()
	_knockback_vel = push * 11.5 + Vector3(0.0, 0.0, 4.5) # Shove sideways AND back behind player
	_stun_timer = 1.75
	_attack_windup = 0.0
	_attack_cooldown = 2.2
	_speed = maxf(3.0, _speed * 0.38)
	if _animator:
		_animator.trigger_stagger(1.0 if push.x >= 0.0 else -1.0)


func _physics_process(delta: float) -> void:
	if not active or target_player == null or GameState.phase != GameState.Phase.RIDING_BIKE:
		_warning_ring.visible = false
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, delta * 14.0)
		velocity = _knockback_vel + Vector3(0.0, -4.0 if not is_on_floor() else 0.0, -_speed * 0.45)
		move_and_slide()
		global_position.x = clampf(global_position.x, -7.2, 7.2)
		_visual_root.rotation.z = sin(_stun_timer * 14.0) * 0.34
		_warning_ring.visible = false
		if _bike:
			_bike.update_motion(_speed * 0.5, 0.0, delta)
		if _animator:
			_animator.pedal_phase = _bike.get_pedal_phase() if _bike else 0.0
		return

	var p_pos := target_player.global_position
	var dz := global_position.z - p_pos.z # Positive when scavenger is behind player (+Z is behind)

	# Rubber-banding pursuit so the chase stays thrilling without feeling unfair
	var desired_speed := maxf(target_player.bike_speed + 1.4, base_speed)
	if dz > 16.0:
		desired_speed = maxf(target_player.bike_speed + 5.2, 18.8)
	elif dz < -3.5:
		# Slightly ahead of player: slow down to box them in
		desired_speed = maxf(target_player.bike_speed - 2.0, 8.0)

	_speed = move_toward(_speed, desired_speed, delta * 9.5)

	# Aim for a flanking point beside the player (or pull tight when ready to strike)
	var flank_offset: float = 1.45 if _attack_cooldown <= 0.1 else 2.65
	var target_x: float = clampf(p_pos.x + flank_side * flank_offset, -6.2, 6.2)
	var target_z: float = p_pos.z + (0.4 if dz > 2.5 else -0.6)

	# Raycast ahead to dodge wrecked cars and concrete barriers
	var avoid_x := _compute_obstacle_avoidance()
	var steer_target_x := clampf(target_x + avoid_x, -6.6, 6.6)
	var to_target := Vector3(steer_target_x - global_position.x, 0.0, target_z - global_position.z)
	var desired_heading := clampf(atan2(-to_target.x, -minf(-2.5, to_target.z)), -0.85, 0.85)

	var heading_diff := wrapf(desired_heading - _heading, -PI, PI)
	_steer_smooth = lerpf(_steer_smooth, clampf(heading_diff * 2.2, -1.0, 1.0), clampf(delta * 8.0, 0.0, 1.0))
	_heading = lerp_angle(_heading, desired_heading, clampf(delta * 4.2, 0.0, 1.0))

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	velocity.x = fwd.x * _speed
	velocity.z = fwd.z * _speed
	velocity.y = 0.0 if is_on_floor() else -16.0 * delta

	move_and_slide()
	global_position.x = clampf(global_position.x, -7.2, 7.2)

	# Visual rotation, banking & animation
	_visual_root.rotation.y = _heading
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, _steer_smooth * 0.24, clampf(delta * 8.0, 0.0, 1.0))
	if _bike:
		_bike.update_motion(_speed, _steer_smooth, delta)
	if _animator:
		_animator.mode = CourierAnimator.Mode.BIKE_RIDE
		_animator.pedal_phase = _bike.get_pedal_phase() if _bike else 0.0
		_animator.steer_angle = _steer_smooth

	# Close-range attack logic with fair telegraph warning ring
	var dist_to_player := global_position.distance_to(p_pos)
	if dist_to_player <= 2.45 and _attack_cooldown <= 0.0:
		_attack_windup += delta
		_warning_ring.visible = true
		if _attack_windup >= 0.45:
			_attack_windup = 0.0
			_attack_cooldown = 2.0
			var push_dir := (p_pos - global_position).normalized()
			target_player.take_scavenger_hit(15.0, push_dir)
			_warning_ring.visible = false
	else:
		_attack_windup = maxf(0.0, _attack_windup - delta * 2.0)
		_warning_ring.visible = (dist_to_player <= 3.6 and _attack_cooldown <= 0.35)


func _compute_obstacle_avoidance() -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var origin := global_position + Vector3(0.0, 0.65, 0.0)
	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var query := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 8.5, 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	var hit_x: float = hit["position"].x
	return -3.2 if hit_x >= global_position.x else 3.2

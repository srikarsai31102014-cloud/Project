class_name HumanoidAnimator
extends Node
## Controls Grab3D rigged humanoid GLB characters: walk/run AnimationPlayer clips + procedural
## bicycle riding, pedaling, steering lean, and side-kick bone posing on Skeleton3D.

enum Mode {
	IDLE,
	WALK,
	RUN,
	BIKE_RIDE,
}

var mode: int = Mode.IDLE
var move_speed: float = 0.0
var pedal_phase: float = 0.0
var steer_angle: float = 0.0
var kick_timer: float = 0.0
var kick_direction: float = 1.0 # +1 right leg kick, -1 left leg kick
var stagger_timer: float = 0.0
var stagger_dir: float = 1.0

var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _model_root: Node3D = null
var _bone_idx: Dictionary = {}
var _rest_rotations: Dictionary = {}


func bind_model(model_root: Node3D) -> void:
	_model_root = model_root
	_skeleton = null
	_anim_player = null
	_bone_idx.clear()
	_rest_rotations.clear()

	for child in model_root.find_children("*", "Skeleton3D", true, false):
		_skeleton = child as Skeleton3D
		break
	for child in model_root.find_children("*", "AnimationPlayer", true, false):
		_anim_player = child as AnimationPlayer
		break

	if _anim_player:
		for anim_name in _anim_player.get_animation_list():
			var anim := _anim_player.get_animation(anim_name)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR

	if _skeleton:
		var tracked: Array[String] = [
			"Hips", "Spine", "Spine01", "Spine02", "neck", "Head",
			"LeftUpLeg", "LeftLeg", "LeftFoot",
			"RightUpLeg", "RightLeg", "RightFoot",
			"LeftShoulder", "LeftArm", "LeftForeArm",
			"RightShoulder", "RightArm", "RightForeArm"
		]
		for bname in tracked:
			var idx := _skeleton.find_bone(bname)
			if idx != -1:
				_bone_idx[bname] = idx
				_rest_rotations[bname] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()


func trigger_kick(side: float = 1.0) -> void:
	kick_direction = 1.0 if side >= 0.0 else -1.0
	kick_timer = 0.42


func trigger_stagger(side: float = 1.0) -> void:
	stagger_dir = 1.0 if side >= 0.0 else -1.0
	stagger_timer = 0.55


func _process(delta: float) -> void:
	if kick_timer > 0.0:
		kick_timer = maxf(0.0, kick_timer - delta)
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)

	if _skeleton == null:
		return

	if mode == Mode.BIKE_RIDE:
		if _anim_player and _anim_player.is_playing():
			_anim_player.stop()
		_apply_bike_pose()
	else:
		_apply_locomotion_anim()


func _apply_locomotion_anim() -> void:
	if _anim_player == null:
		return
	if mode == Mode.RUN and _anim_player.has_animation("run"):
		if _anim_player.current_animation != "run":
			_anim_player.play("run", 0.15)
		_anim_player.speed_scale = clampf(move_speed / 4.2, 0.8, 1.5)
	elif mode == Mode.WALK and _anim_player.has_animation("walk"):
		if _anim_player.current_animation != "walk":
			_anim_player.play("walk", 0.15)
		_anim_player.speed_scale = clampf(move_speed / 2.2, 0.65, 1.45)
	else:
		if _anim_player.is_playing():
			_anim_player.stop()
		_skeleton.reset_bone_poses()


func _apply_bike_pose() -> void:
	_skeleton.reset_bone_poses()

	var p_left := sin(pedal_phase)
	var p_right := sin(pedal_phase + PI)
	var lean_z := clampf(steer_angle * 0.25, -0.22, 0.22)
	var recoil := 0.0
	if stagger_timer > 0.0:
		recoil = sin((stagger_timer / 0.55) * PI) * 0.48 * stagger_dir

	# Forward-leaning cyclist posture
	_add_bone_euler("Hips", Vector3(0.24, 0.0, lean_z + recoil * 0.5))
	_add_bone_euler("Spine", Vector3(0.28, 0.0, recoil * 0.35))
	_add_bone_euler("Spine01", Vector3(0.20, 0.0, 0.0))
	_add_bone_euler("Spine02", Vector3(0.14, 0.0, 0.0))
	_add_bone_euler("neck", Vector3(-0.34, 0.0, 0.0))
	_add_bone_euler("Head", Vector3(-0.22, -steer_angle * 0.3, 0.0))

	# Arms reaching forward toward the bicycle handlebars
	_add_bone_euler("LeftArm", Vector3(-0.78, 0.18 + steer_angle * 0.25, -0.18))
	_add_bone_euler("LeftForeArm", Vector3(-0.32, 0.0, 0.0))
	_add_bone_euler("RightArm", Vector3(-0.78, -0.18 + steer_angle * 0.25, 0.18))
	_add_bone_euler("RightForeArm", Vector3(-0.32, 0.0, 0.0))

	# Legs pedaling smoothly in sync with bicycle crank
	var left_hip_x := -0.92 + p_left * 0.38
	var left_knee_x := 1.05 - p_left * 0.48
	var right_hip_x := -0.92 + p_right * 0.38
	var right_knee_x := 1.05 - p_right * 0.48

	var kick_alpha := 0.0
	if kick_timer > 0.0:
		kick_alpha = sin((kick_timer / 0.42) * PI)

	if kick_alpha > 0.01 and kick_direction >= 0.0:
		# Right leg side-kick!
		_add_bone_euler("RightUpLeg", Vector3(-0.35, 0.0, -1.15 * kick_alpha))
		_add_bone_euler("RightLeg", Vector3(0.15, 0.0, 0.0))
		_add_bone_euler("LeftUpLeg", Vector3(left_hip_x, 0.0, 0.08))
		_add_bone_euler("LeftLeg", Vector3(left_knee_x, 0.0, 0.0))
	elif kick_alpha > 0.01 and kick_direction < 0.0:
		# Left leg side-kick!
		_add_bone_euler("LeftUpLeg", Vector3(-0.35, 0.0, 1.15 * kick_alpha))
		_add_bone_euler("LeftLeg", Vector3(0.15, 0.0, 0.0))
		_add_bone_euler("RightUpLeg", Vector3(right_hip_x, 0.0, -0.08))
		_add_bone_euler("RightLeg", Vector3(right_knee_x, 0.0, 0.0))
	else:
		_add_bone_euler("LeftUpLeg", Vector3(left_hip_x, 0.0, 0.12))
		_add_bone_euler("LeftLeg", Vector3(left_knee_x, 0.0, 0.0))
		_add_bone_euler("RightUpLeg", Vector3(right_hip_x, 0.0, -0.12))
		_add_bone_euler("RightLeg", Vector3(right_knee_x, 0.0, 0.0))


func _add_bone_euler(bone_name: String, euler_offset: Vector3) -> void:
	if not _bone_idx.has(bone_name):
		return
	var idx: int = _bone_idx[bone_name]
	var rest_q: Quaternion = _rest_rotations[bone_name]
	var delta_q := Quaternion.from_euler(euler_offset)
	_skeleton.set_bone_pose_rotation(idx, rest_q * delta_q)

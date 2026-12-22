class_name CourierBikeVisual
extends Node3D
## Wraps a Grab3D bicycle GLB (mountain_bike.glb or bmx_bike.glb) and drives wheel spin,
## crank rotation, and front steering rotation smoothly.

var wheel_radius: float = 0.36
var _wheel_front: Node3D = null
var _wheel_rear: Node3D = null
var _crank: Node3D = null
var _steering: Node3D = null
var _model_holder: Node3D = null
var _wheel_angle: float = 0.0
var _crank_angle: float = 0.0
var _base_front_rot: Vector3 = Vector3.ZERO
var _base_steer_rot: Vector3 = Vector3.ZERO


func setup(glb_path: String, model_scale: float = 1.0, radius: float = 0.36, frame_tint: Color = Color.WHITE) -> void:
	wheel_radius = radius * model_scale
	_model_holder = Node3D.new()
	_model_holder.name = "BikeModelHolder"
	# Grab3D bikes face +Z natively; rotate PI around Y so forward aligns with Godot -Z.
	_model_holder.rotation.y = PI
	_model_holder.scale = Vector3.ONE * model_scale
	add_child(_model_holder)

	var bike := CourierAssets.instantiate_model(glb_path)
	if bike == null:
		return
	_model_holder.add_child(bike)

	for child in bike.find_children("*", "Node3D", true, false):
		var lname := child.name.to_lower()
		if lname.contains("wheel_front"):
			_wheel_front = child as Node3D
			_base_front_rot = _wheel_front.rotation
		elif lname.contains("wheel_rear"):
			_wheel_rear = child as Node3D
		elif lname.contains("crank"):
			_crank = child as Node3D
		elif lname.contains("steering"):
			_steering = child as Node3D
			_base_steer_rot = _steering.rotation
		elif frame_tint != Color.WHITE and lname.contains("body") and child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_color = frame_tint
			mat.metallic = 0.55
			mat.roughness = 0.36
			mi.material_override = mat

	CourierAssets.set_shadow_and_lod(bike, true)


func update_motion(forward_speed: float, steer_input: float, delta: float) -> void:
	var roll_delta := (forward_speed * delta) / maxf(wheel_radius, 0.15)
	_wheel_angle += roll_delta
	_crank_angle += roll_delta * 0.65

	# Because model holder is rotated PI around Y, positive +X rotation rolls forward in -Z
	var steer_rad := clampf(-steer_input * 0.42, -0.45, 0.45)
	if _steering:
		_steering.rotation = Vector3(_base_steer_rot.x, _base_steer_rot.y + steer_rad, _base_steer_rot.z)
	if _wheel_front:
		_wheel_front.rotation = Vector3(_wheel_angle, _base_front_rot.y + steer_rad, _base_front_rot.z)
	if _wheel_rear:
		_wheel_rear.rotation.x = _wheel_angle
	if _crank:
		_crank.rotation.x = _crank_angle


func get_pedal_phase() -> float:
	return _crank_angle

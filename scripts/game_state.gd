extends Node
## Global game state, mission flow, health, and adaptive distant-LOD monitor for Last Courier.

enum Phase {
	WAKE_UP,
	BEDROOM,
	OUTSIDE_ON_FOOT,
	RIDING_BIKE,
	VICTORY,
	GAME_OVER,
}

signal phase_changed(new_phase: int)
signal health_changed(current_hp: float, max_hp: float)
signal objective_changed(text: String)
signal prompt_changed(action_type: String, label: String, visible: bool)
signal status_banner(message: String, duration: float)
signal bike_speed_changed(speed_kmh: float)
signal clinic_distance_changed(distance_m: float)
signal player_damaged(amount: float)
signal kick_feedback(hit_enemy: bool)
signal restart_requested

const MAX_HEALTH: float = 100.0

var phase: int = Phase.WAKE_UP
var health: float = MAX_HEALTH
var has_package: bool = false
var is_riding: bool = false
var clinic_position: Vector3 = Vector3(0.0, 0.0, -200.0)

# Adaptive performance monitor: lowers detail of distant objects first if FPS drops on mobile
var _fps_sample_timer: float = 0.0
var _low_fps_streak: int = 0
var _high_fps_streak: int = 0
var distant_detail_level: int = 2 # 2 = High, 1 = Medium, 0 = Low distant detail
var _distant_detail_nodes: Array[Node] = []


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_fps_sample_timer += delta
	if _fps_sample_timer < 1.5:
		return
	_fps_sample_timer = 0.0
	var fps: float = Engine.get_frames_per_second()
	if fps <= 1.0:
		return
	if fps < 38.0:
		_low_fps_streak += 1
		_high_fps_streak = 0
		if _low_fps_streak >= 2 and distant_detail_level > 0:
			_low_fps_streak = 0
			set_distant_detail_level(distant_detail_level - 1)
	elif fps > 54.0:
		_high_fps_streak += 1
		_low_fps_streak = 0
		if _high_fps_streak >= 4 and distant_detail_level < 2:
			_high_fps_streak = 0
			set_distant_detail_level(distant_detail_level + 1)


func reset_run() -> void:
	phase = Phase.WAKE_UP
	health = MAX_HEALTH
	has_package = false
	is_riding = false
	_distant_detail_nodes.clear()
	health_changed.emit(health, MAX_HEALTH)
	phase_changed.emit(phase)
	objective_changed.emit("Get out of bed and pick up the medicine package")
	prompt_changed.emit("", "", false)


func set_phase(new_phase: int) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	phase_changed.emit(phase)
	match phase:
		Phase.WAKE_UP:
			objective_changed.emit("Waking up...")
		Phase.BEDROOM:
			if has_package:
				objective_changed.emit("Walk out the bedroom door to the street")
			else:
				objective_changed.emit("Pick up the medicine package on the nightstand")
		Phase.OUTSIDE_ON_FOOT:
			objective_changed.emit("Walk to your bicycle parked outside and mount it")
		Phase.RIDING_BIKE:
			objective_changed.emit("Reach the Clinic! Kick away scavengers who get close")
		Phase.VICTORY:
			objective_changed.emit("Medicine delivered to the Clinic!")
		Phase.GAME_OVER:
			objective_changed.emit("You lost the medicine package")


func mark_package_picked_up() -> void:
	if has_package:
		return
	has_package = true
	objective_changed.emit("Walk out the door to the flooded street")
	status_banner.emit("Medicine Package Secured", 2.5)


func apply_damage(amount: float) -> void:
	if phase == Phase.VICTORY or phase == Phase.GAME_OVER:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, MAX_HEALTH)
	player_damaged.emit(amount)
	if health <= 0.0:
		set_phase(Phase.GAME_OVER)


func register_distant_detail_node(node: Node, base_range: float = 55.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.set_meta("base_visibility_range", base_range)
	_distant_detail_nodes.append(node)
	_apply_detail_to_node(node)


func set_distant_detail_level(level: int) -> void:
	distant_detail_level = clampi(level, 0, 2)
	var vp: Viewport = get_viewport()
	if vp:
		# Raise mesh_lod_threshold when lagging so distant meshes switch to coarser LOD first
		match distant_detail_level:
			2:
				vp.mesh_lod_threshold = 2.0
			1:
				vp.mesh_lod_threshold = 4.0
			0:
				vp.mesh_lod_threshold = 7.5
	var alive: Array[Node] = []
	for n in _distant_detail_nodes:
		if is_instance_valid(n):
			_apply_detail_to_node(n)
			alive.append(n)
	_distant_detail_nodes = alive


func _apply_detail_to_node(node: Node) -> void:
	var base_range: float = float(node.get_meta("base_visibility_range", 55.0))
	var mult: float = 1.0 if distant_detail_level == 2 else (0.72 if distant_detail_level == 1 else 0.48)
	var target_end: float = base_range * mult
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = target_end
		gi.visibility_range_end_margin = 6.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	else:
		for child in node.find_children("*", "GeometryInstance3D", true, false):
			var gi := child as GeometryInstance3D
			gi.visibility_range_end = target_end
			gi.visibility_range_end_margin = 6.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func request_restart() -> void:
	restart_requested.emit()

extends Node3D
## Main coordinator scene for Last Courier.
## Wires together CourierWorld, CourierPlayer, 2 CourierScavengers, and CourierHUD.

var world: CourierWorld
var player: CourierPlayer
var hud: CourierHUD
var scavengers: Array[CourierScavenger] = []


func _ready() -> void:
	GameState.reset_run()

	world = CourierWorld.new()
	world.name = "World"
	add_child(world)
	world.build_world()

	hud = CourierHUD.new()
	hud.name = "CourierHUD"
	add_child(hud)

	player = CourierPlayer.new()
	player.name = "Player"
	add_child(player)
	player.hud = hud
	player.medicine_node = world.medicine_node
	player.door_node = world.door_node
	player.parked_bike_node = world.parked_bike_node

	# Spawn 2 distinct Grab3D rigged scavengers on BMX bicycles (activated when player rides!)
	var scav_configs: Array[Dictionary] = [
		{"glb": "res://assets/models/characters/scavenger_rogue.glb", "side": -1.0, "color": Color(0.45, 0.16, 0.14)},
		{"glb": "res://assets/models/characters/scavenger_mechanic.glb", "side": 1.0, "color": Color(0.24, 0.30, 0.22)},
	]
	var scav_nodes: Array[Node3D] = []
	for i in range(scav_configs.size()):
		var cfg: Dictionary = scav_configs[i]
		var scav := CourierScavenger.new()
		scav.name = "Scavenger_%d" % (i + 1)
		add_child(scav)
		var glb_path: String = cfg["glb"]
		var flank_side: float = cfg["side"]
		var frame_col: Color = cfg["color"]
		scav.setup_scavenger(glb_path, flank_side, frame_col)
		scavengers.append(scav)
		scav_nodes.append(scav)

	player.set_scavengers_list(scav_nodes)

	# Connect CourierHUD & Player signals
	hud.look_swiped.connect(player.on_look_swiped)
	hud.interact_pressed.connect(player.on_interact_pressed)
	hud.ride_bicycle_pressed.connect(player.on_ride_bicycle_pressed)
	hud.kick_pressed.connect(player.on_kick_pressed)
	hud.restart_pressed.connect(_restart_game)
	GameState.restart_requested.connect(_restart_game)

	player.bike_mounted.connect(_on_player_bike_mounted)
	player.kick_performed.connect(_on_player_kick)

	# Begin morning wake-up sequence in First Person inside the bedroom
	player.start_morning_wake_up(world.door_pivot)


func _on_player_bike_mounted() -> void:
	# Activate the 2 scavengers racing out from behind to steal the medicine package
	var spawn_offsets: Array[Vector3] = [
		Vector3(-2.6, 0.05, 13.5),
		Vector3(2.8, 0.05, 20.0),
	]
	for i in range(scavengers.size()):
		var spawn_pos: Vector3 = player.global_position + spawn_offsets[i]
		spawn_pos.x = clampf(spawn_pos.x, -6.2, 6.2)
		scavengers[i].activate_chase(spawn_pos, player)


func _on_player_kick(kick_origin: Vector3, side_dir: Vector3, kick_radius: float) -> void:
	var hit_any := false
	for scav in scavengers:
		if not scav.active:
			continue
		var dist := kick_origin.distance_to(scav.global_position)
		if dist <= kick_radius:
			var push := (scav.global_position - kick_origin)
			push.y = 0.0
			if push.length_squared() < 0.05:
				push = side_dir
			else:
				push = (push.normalized() + side_dir.normalized() * 0.85).normalized()
			scav.apply_kick_knockback(push)
			hit_any = true
	GameState.kick_feedback.emit(hit_any)


func _restart_game() -> void:
	for scav in scavengers:
		scav.deactivate()
	world.reset_world_interactables()
	GameState.reset_run()
	if hud and hud.joystick:
		hud.joystick.reset_stick()
	player.start_morning_wake_up(world.door_pivot)

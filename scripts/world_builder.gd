class_name CourierWorld
extends Node3D
## Builds the entire Last Courier environment:
## - Misty morning HDRI sky, low morning sun, ReflectionProbes & multi-surface bounce fill lights
## - Cozy weathered bedroom (Poly Haven bed, nightstand, medicine box, wood floor, peeling walls, hinged door)
## - Flooded abandoned brick avenue with wet asphalt shader, standing floodwater, ruined brick buildings,
##   Poly Haven modular facade cornices, rusted Grab3D sedans, road barriers, barrels, lamps, power lines & weeds
## - Parked Grab3D mountain bicycle outside the door
## - Illuminated Clinic finish building at the end of the avenue

var medicine_node: Node3D
var door_node: Node3D
var door_pivot: Node3D
var parked_bike_node: Node3D
var _medicine_ring: MeshInstance3D
var _bike_ring: MeshInstance3D
var _pulse_time: float = 0.0


func build_world() -> void:
	_build_environment_and_lighting()
	_build_bedroom_and_porch()
	_build_flooded_street()
	_build_parked_bicycle()
	_build_ruined_buildings()
	_build_street_props_and_obstacles()
	_build_clinic()
	_build_reflection_probes()


func _process(delta: float) -> void:
	_pulse_time += delta
	var s := 1.0 + sin(_pulse_time * 3.8) * 0.08
	if _medicine_ring and medicine_node and medicine_node.visible:
		_medicine_ring.scale = Vector3(s, 1.0, s)
	if _bike_ring and parked_bike_node and parked_bike_node.visible:
		_bike_ring.scale = Vector3(s, 1.0, s)


func reset_world_interactables() -> void:
	if medicine_node:
		medicine_node.visible = true
	if door_pivot:
		door_pivot.rotation.y = 0.0
	if door_node:
		for col in door_node.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = false
	if parked_bike_node:
		parked_bike_node.visible = true
		for col in parked_bike_node.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = false


func _build_environment_and_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	# Poly Haven 2K CC0 Morning Misty Overcast Pure-Sky HDRI for realistic IBL & wet reflections
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr_path := "res://assets/hdri/kloofendal_misty_morning_puresky_2k.hdr"
	if ResourceLoader.exists(hdr_path):
		sky_mat.panorama = load(hdr_path) as Texture2D
	sky_mat.energy_multiplier = 1.15
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.82
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES Filmic tonemapping + subtle morning mist glow + aerial depth fog
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.72
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.72, 0.75)
	env.fog_light_energy = 0.95
	env.fog_sun_scatter = 0.28
	env.fog_density = 0.0046
	env.fog_aerial_perspective = 0.65

	var we := WorldEnvironment.new()
	we.name = "MorningEnvironment"
	we.environment = env
	add_child(we)

	# Low-angle golden-cool morning sunlight casting long street-canyon shadows
	var sun := DirectionalLight3D.new()
	sun.name = "MorningSun"
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.light_energy = 2.05
	sun.light_indirect_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 135.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.rotation_degrees = Vector3(-29.0, 34.0, 0.0)
	add_child(sun)

	# Multi-surface indirect bounce accents along the street canyon (brick warm bounce + wet road sky bounce)
	var bounce_root := Node3D.new()
	bounce_root.name = "MultiSurfaceBounceLights"
	add_child(bounce_root)

	for z_pos in [-12.0, -52.0, -96.0, -142.0, -182.0]:
		# Warm sunlight bounce reflecting off sunlit red-brick facade across the avenue
		var brick_bounce := OmniLight3D.new()
		brick_bounce.position = Vector3(-5.8, 4.2, z_pos)
		brick_bounce.light_color = Color(0.95, 0.68, 0.50)
		brick_bounce.light_energy = 1.35
		brick_bounce.omni_range = 24.0
		brick_bounce.omni_attenuation = 1.5
		brick_bounce.shadow_enabled = false
		bounce_root.add_child(brick_bounce)

		# Cool morning sky reflection bouncing upward from flooded puddles onto building undersides
		var water_bounce := OmniLight3D.new()
		water_bounce.position = Vector3(3.2, 0.75, z_pos - 16.0)
		water_bounce.light_color = Color(0.68, 0.80, 0.88)
		water_bounce.light_energy = 0.95
		water_bounce.omni_range = 22.0
		water_bounce.omni_attenuation = 1.6
		water_bounce.shadow_enabled = false
		bounce_root.add_child(water_bounce)


func _build_bedroom_and_porch() -> void:
	var room := Node3D.new()
	room.name = "BedroomAndPorch"
	add_child(room)

	var wood_floor_mat := CourierAssets.get_pbr_material("old_wood_floor", Vector3(2.2, 2.2, 1.0), 0.78)
	var wall_mat := CourierAssets.get_pbr_material("peeling_painted_wall", Vector3(2.0, 1.4, 1.0), 0.88, Color(0.88, 0.86, 0.82))
	var brick_ext_mat := CourierAssets.get_pbr_material("red_brick_03", Vector3(2.5, 2.0, 1.0), 0.82, Color(0.82, 0.78, 0.75), true)
	var concrete_mat := CourierAssets.get_pbr_material("cracked_concrete", Vector3(2.0, 2.0, 1.0), 0.65, Color(0.75, 0.76, 0.74), true, true)
	var dark_wood_mat := StandardMaterial3D.new()
	dark_wood_mat.albedo_color = Color(0.24, 0.17, 0.12)
	dark_wood_mat.roughness = 0.72

	# Bedroom floor (elevated at y=0.25 above flooded street)
	_add_box_static(room, "BedroomFloor", Vector3(0.0, 0.125, 11.5), Vector3(5.6, 0.25, 5.2), wood_floor_mat)
	# Bedroom ceiling
	_add_box_static(room, "BedroomCeiling", Vector3(0.0, 3.35, 11.5), Vector3(5.8, 0.25, 5.4), wall_mat)

	# Back wall (Z = 14.0)
	_add_box_static(room, "BackWall", Vector3(0.0, 1.75, 14.0), Vector3(5.6, 3.1, 0.25), wall_mat)
	# Left wall (X = -2.7)
	_add_box_static(room, "LeftWall", Vector3(-2.7, 1.75, 11.5), Vector3(0.25, 3.1, 5.2), wall_mat)

	# Right wall (X = +2.7) with morning window opening letting light stream into the bedroom
	_add_box_static(room, "RightWallLow", Vector3(2.7, 0.72, 11.5), Vector3(0.25, 1.05, 5.2), wall_mat)
	_add_box_static(room, "RightWallHigh", Vector3(2.7, 2.85, 11.5), Vector3(0.25, 0.85, 5.2), wall_mat)
	_add_box_static(room, "RightWallFront", Vector3(2.7, 1.85, 9.7), Vector3(0.25, 1.35, 1.6), wall_mat)
	_add_box_static(room, "RightWallBack", Vector3(2.7, 1.85, 13.3), Vector3(0.25, 1.35, 1.6), wall_mat)
	# Window frame & sill
	_add_box_visual(room, "WindowSill", Vector3(2.65, 1.24, 11.5), Vector3(0.36, 0.08, 2.1), dark_wood_mat)
	_add_box_visual(room, "WindowMullionV", Vector3(2.7, 1.85, 11.5), Vector3(0.08, 1.25, 0.06), dark_wood_mat)
	_add_box_visual(room, "WindowMullionH", Vector3(2.7, 1.85, 11.5), Vector3(0.08, 0.06, 2.0), dark_wood_mat)

	# Front wall (Z = 9.0) with centered doorway opening (X: -0.65..+0.65, Y: 0.25..2.45)
	_add_box_static(room, "FrontWallLeft", Vector3(-1.68, 1.75, 9.0), Vector3(2.05, 3.1, 0.26), wall_mat)
	_add_box_static(room, "FrontWallRight", Vector3(1.68, 1.75, 9.0), Vector3(2.05, 3.1, 0.26), wall_mat)
	_add_box_static(room, "FrontWallHeader", Vector3(0.0, 2.88, 9.0), Vector3(1.35, 0.86, 0.26), wall_mat)
	# Exterior brick facade wrap around the player's safe-house apartment
	_add_box_visual(room, "SafehouseFacadeLeft", Vector3(-4.8, 5.5, 11.5), Vector3(4.2, 11.0, 5.6), brick_ext_mat)
	_add_box_visual(room, "SafehouseFacadeRight", Vector3(4.8, 5.5, 11.5), Vector3(4.2, 11.0, 5.6), brick_ext_mat)
	_add_box_visual(room, "SafehouseUpper", Vector3(0.0, 7.2, 11.5), Vector3(5.9, 7.5, 5.6), brick_ext_mat)

	# Hinged Bedroom Door
	door_pivot = Node3D.new()
	door_pivot.name = "BedroomDoorPivot"
	door_pivot.position = Vector3(-0.62, 0.25, 9.0)
	room.add_child(door_pivot)

	door_node = _add_box_static(door_pivot, "BedroomDoor", Vector3(0.62, 1.08, 0.0), Vector3(1.24, 2.16, 0.09), dark_wood_mat)
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.76, 0.66, 0.42)
	handle_mat.metallic = 0.85
	handle_mat.roughness = 0.28
	_add_box_visual(door_pivot, "DoorHandle", Vector3(1.06, 1.02, 0.08), Vector3(0.14, 0.05, 0.08), handle_mat)

	# Covered porch & smooth walk-down ramp from bedroom doorway to street
	_add_box_static(room, "PorchDeck", Vector3(0.0, 0.12, 7.5), Vector3(6.4, 0.24, 3.1), concrete_mat)
	var ramp := _add_box_static(room, "PorchRamp", Vector3(0.0, 0.06, 5.5), Vector3(5.6, 0.20, 1.4), concrete_mat)
	ramp.rotation_degrees.x = 7.0
	# Porch roof awning
	var iron_mat := CourierAssets.get_pbr_material("corrugated_iron", Vector3(2.0, 1.5, 1.0), 0.65, Color(0.78, 0.72, 0.68), false, true)
	var awning := _add_box_visual(room, "PorchAwning", Vector3(0.0, 3.05, 7.4), Vector3(6.4, 0.12, 3.2), iron_mat)
	awning.rotation_degrees.x = -8.0

	# Poly Haven CC0 Old Bed Frame + cozy mattress & blanket
	var bed := CourierAssets.instantiate_model("res://assets/models/polyhaven/old_bed_frame/old_bed_frame_2k.gltf")
	if bed:
		bed.name = "OldBedFrame"
		bed.position = Vector3(-1.55, 0.25, 12.25)
		bed.scale = Vector3(1.15, 1.0, 1.08)
		room.add_child(bed)
		CourierAssets.set_shadow_and_lod(bed, true)
	# Mattress & olive blanket matching post-apocalyptic vibe
	var mattress_mat := StandardMaterial3D.new()
	mattress_mat.albedo_color = Color(0.76, 0.73, 0.67)
	mattress_mat.roughness = 0.92
	_add_box_static(room, "BedMattress", Vector3(-1.55, 0.62, 12.25), Vector3(1.02, 0.22, 2.04), mattress_mat)
	var blanket_mat := StandardMaterial3D.new()
	blanket_mat.albedo_color = Color(0.28, 0.34, 0.29)
	blanket_mat.roughness = 0.95
	_add_box_visual(room, "BedBlanket", Vector3(-1.55, 0.74, 12.55), Vector3(1.06, 0.08, 1.38), blanket_mat)
	_add_box_visual(room, "BedPillow", Vector3(-1.55, 0.78, 11.45), Vector3(0.68, 0.14, 0.38), mattress_mat)

	# Poly Haven CC0 Painted Wooden Nightstand
	var nightstand := CourierAssets.instantiate_model("res://assets/models/polyhaven/painted_wooden_nightstand/painted_wooden_nightstand_2k.gltf")
	if nightstand:
		nightstand.name = "Nightstand"
		nightstand.position = Vector3(-1.55, 0.28, 10.55)
		nightstand.rotation_degrees.y = 90.0
		nightstand.scale = Vector3.ONE * 1.15
		room.add_child(nightstand)
		CourierAssets.set_shadow_and_lod(nightstand, true)
	_add_box_static(room, "NightstandCollider", Vector3(-1.55, 0.62, 10.55), Vector3(0.62, 0.74, 0.62), null)

	# Poly Haven CC0 Medical Box (the Medicine Package!)
	medicine_node = Node3D.new()
	medicine_node.name = "MedicinePackage"
	medicine_node.position = Vector3(-1.55, 1.03, 10.55)
	room.add_child(medicine_node)

	var med_mesh := CourierAssets.instantiate_model("res://assets/models/polyhaven/medical_box/medical_box_2k.gltf")
	if med_mesh:
		med_mesh.scale = Vector3.ONE * 0.92
		med_mesh.rotation_degrees.y = 22.0
		medicine_node.add_child(med_mesh)
		CourierAssets.set_shadow_and_lod(med_mesh, true)

	_medicine_ring = _make_beacon_ring(Color(0.32, 0.95, 0.62, 0.75), 0.30, 0.36)
	_medicine_ring.position = Vector3(0.0, 0.02, 0.0)
	medicine_node.add_child(_medicine_ring)

	# Bedroom interior morning window bounce lights (multi-surface light bounce off wood floor & walls!)
	var window_sun := SpotLight3D.new()
	window_sun.name = "BedroomMorningBeam"
	window_sun.position = Vector3(3.1, 2.25, 11.5)
	window_sun.look_at_from_position(window_sun.position, Vector3(-1.2, 0.55, 11.2), Vector3.UP)
	window_sun.light_color = Color(1.0, 0.90, 0.74)
	window_sun.light_energy = 4.5
	window_sun.spot_range = 9.0
	window_sun.spot_angle = 48.0
	window_sun.shadow_enabled = false
	room.add_child(window_sun)

	var floor_bounce := OmniLight3D.new()
	floor_bounce.name = "BedroomFloorBounce"
	floor_bounce.position = Vector3(0.2, 1.15, 11.3)
	floor_bounce.light_color = Color(0.92, 0.80, 0.64)
	floor_bounce.light_energy = 1.15
	floor_bounce.omni_range = 7.5
	floor_bounce.shadow_enabled = false
	room.add_child(floor_bounce)

	# Small bedroom crate & clutter for atmosphere
	var crate := CourierAssets.instantiate_model("res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_2k.gltf")
	if crate:
		crate.position = Vector3(1.85, 0.26, 13.05)
		crate.rotation_degrees.y = -24.0
		room.add_child(crate)


func _build_flooded_street() -> void:
	var street := Node3D.new()
	street.name = "FloodedStreet"
	add_child(street)

	# Main wet cracked asphalt road (Z = +12 to Z = -220, length 232 m, width 12.4 m)
	var wet_asphalt_mat := CourierAssets.make_wet_asphalt_material(Vector2(3.0, 58.0))
	var road_body := _add_box_static(street, "WetAsphaltRoad", Vector3(0.0, -0.10, -104.0), Vector3(12.4, 0.20, 232.0), wet_asphalt_mat)
	road_body.collision_layer = 1

	# Cracked concrete sidewalks & raised curbs on both sides
	var sidewalk_mat := CourierAssets.get_pbr_material("cracked_concrete", Vector3(2.2, 46.0, 1.0), 0.72, Color(0.76, 0.77, 0.74), false, true)
	_add_box_static(street, "SidewalkLeft", Vector3(-8.2, 0.04, -104.0), Vector3(4.2, 0.24, 232.0), sidewalk_mat)
	_add_box_static(street, "SidewalkRight", Vector3(8.2, 0.04, -104.0), Vector3(4.2, 0.24, 232.0), sidewalk_mat)

	# Animated urban floodwater along both flooded road gutters AND three flooded crossings!
	var water_mat := CourierAssets.make_flood_water_material()
	# Left & right curb flood channels
	_add_plane_visual(street, "FloodGutterLeft", Vector3(-4.55, 0.025, -104.0), Vector2(3.2, 224.0), water_mat)
	_add_plane_visual(street, "FloodGutterRight", Vector3(4.55, 0.025, -104.0), Vector2(3.2, 224.0), water_mat)
	# Three broad shallow flooded road basins spanning the street
	for z_basin in [-40.0, -104.0, -162.0]:
		_add_plane_visual(street, "FloodBasin_%d" % int(abs(z_basin)), Vector3(0.0, 0.028, z_basin), Vector2(12.2, 16.5), water_mat)

	# Invisible side boundary guardrails so player/scavengers never clip through building gaps
	_add_box_static(street, "StreetWallColLeft", Vector3(-10.1, 2.0, -104.0), Vector3(0.5, 4.0, 232.0), null)
	_add_box_static(street, "StreetWallColRight", Vector3(10.1, 2.0, -104.0), Vector3(0.5, 4.0, 232.0), null)


func _build_parked_bicycle() -> void:
	parked_bike_node = Node3D.new()
	parked_bike_node.name = "ParkedBicycle"
	parked_bike_node.position = Vector3(1.85, 0.0, 4.85)
	parked_bike_node.rotation_degrees.y = 14.0
	add_child(parked_bike_node)

	var bike_vis := CourierBikeVisual.new()
	bike_vis.name = "ParkedBikeVisual"
	bike_vis.setup("res://assets/models/vehicles/mountain_bike.glb", 1.05, 0.36)
	# Lean slightly on kickstand
	bike_vis.rotation_degrees.z = -7.0
	parked_bike_node.add_child(bike_vis)

	# Light collider so player doesn't walk right through the parked bike
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.55, 1.0, 1.65)
	col.shape = box
	col.position = Vector3(0.0, 0.55, 0.0)
	body.add_child(col)
	parked_bike_node.add_child(body)

	_bike_ring = _make_beacon_ring(Color(0.28, 0.78, 0.98, 0.80), 0.92, 1.06)
	_bike_ring.position = Vector3(0.0, 0.04, 0.0)
	parked_bike_node.add_child(_bike_ring)


func _build_ruined_buildings() -> void:
	var city := Node3D.new()
	city.name = "RuinedCityBuildings"
	add_child(city)

	var red_brick := CourierAssets.get_pbr_material("red_brick_03", Vector3(0.32, 0.32, 0.32), 0.84, Color(0.84, 0.78, 0.74), true)
	var moss_brick := CourierAssets.get_pbr_material("brick_moss_001", Vector3(0.36, 0.36, 0.36), 0.76, Color(0.76, 0.78, 0.72), true, true)
	var plaster_brick := CourierAssets.get_pbr_material("rough_plaster_brick", Vector3(0.30, 0.30, 0.30), 0.88, Color(0.82, 0.80, 0.76), true)
	var concrete_trim := CourierAssets.get_pbr_material("cracked_concrete", Vector3(0.4, 0.4, 0.4), 0.78, Color(0.68, 0.69, 0.67), true)
	var iron_board := CourierAssets.get_pbr_material("corrugated_iron", Vector3(1.0, 1.0, 1.0), 0.74, Color(0.62, 0.56, 0.50), true)

	var dark_window_mat := StandardMaterial3D.new()
	dark_window_mat.albedo_color = Color(0.05, 0.06, 0.07)
	dark_window_mat.roughness = 0.32
	dark_window_mat.metallic = 0.12

	var vine_mat := StandardMaterial3D.new()
	vine_mat.albedo_color = Color(0.18, 0.27, 0.14)
	vine_mat.roughness = 0.92

	var wall_mats: Array[StandardMaterial3D] = [red_brick, plaster_brick, red_brick, moss_brick]

	# Place varied 3-to-5 story ruined apartment buildings along both sides of the avenue
	for side in [-1.0, 1.0]:
		var z_cursor: float = 0.0
		var idx: int = 0
		while z_cursor > -196.0:
			var b_len: float = 13.5 + float((idx * 5) % 6) # 13.5..18.5 m long
			var b_depth: float = 11.0
			var stories: int = 3 + ((idx + (1 if side > 0.0 else 0)) % 3) # 3..5 stories
			var b_height: float = float(stories) * 3.45
			var z_center: float = z_cursor - b_len * 0.5
			var x_center: float = side * (10.3 + b_depth * 0.5)
			var face_x: float = side * 10.28

			var b_node := Node3D.new()
			b_node.name = "Building_%s_%d" % ["R" if side > 0.0 else "L", idx]
			city.add_child(b_node)

			# Lower flooded/moss-stained ground floor
			_add_box_visual(b_node, "GroundStory", Vector3(x_center, 1.8, z_center), Vector3(b_depth, 3.6, b_len), moss_brick)
			# Upper brick/plaster stories
			var upper_mat: StandardMaterial3D = wall_mats[(idx + (2 if side > 0.0 else 0)) % wall_mats.size()]
			var upper_h := b_height - 3.6
			_add_box_visual(b_node, "UpperStories", Vector3(x_center, 3.6 + upper_h * 0.5, z_center), Vector3(b_depth, upper_h, b_len), upper_mat)
			# Stone cornice & ground-floor belt course
			_add_box_visual(b_node, "BeltCourse", Vector3(face_x - side * 0.14, 3.65, z_center), Vector3(0.36, 0.28, b_len + 0.1), concrete_trim)
			_add_box_visual(b_node, "RoofCornice", Vector3(face_x - side * 0.18, b_height + 0.14, z_center), Vector3(0.46, 0.36, b_len + 0.18), concrete_trim)

			# Poly Haven modular apartment facade cornice/window accents on foreground buildings
			if idx % 2 == 0:
				var ph_cornice := CourierAssets.get_facade_piece("cornice_standard_standard_01")
				if ph_cornice:
					ph_cornice.position = Vector3(face_x - side * 0.08, 3.5, z_center)
					ph_cornice.rotation_degrees.y = -90.0 if side > 0.0 else 90.0
					ph_cornice.scale = Vector3(b_len * 0.22, 0.9, 0.9)
					b_node.add_child(ph_cornice)
					GameState.register_distant_detail_node(ph_cornice, 75.0)

			# Recessed broken windows & boarded-up storefronts along street-facing facade
			var cols: int = maxi(3, int(b_len / 3.4))
			for s_i in range(stories):
				var wy: float = 1.65 + float(s_i) * 3.35
				for c_i in range(cols):
					var wz: float = z_cursor - (float(c_i) + 0.5) * (b_len / float(cols))
					var w_mat: StandardMaterial3D = iron_board if (s_i == 0 and (c_i + idx) % 2 == 0) else dark_window_mat
					var wh: float = 2.05 if s_i == 0 else 1.75
					var ww: float = 1.45 if s_i == 0 else 1.15
					var win: MeshInstance3D = _add_box_visual(b_node, "Win_%d_%d" % [s_i, c_i], Vector3(face_x - side * 0.06, wy, wz), Vector3(0.16, wh, ww), w_mat)
					GameState.register_distant_detail_node(win, 115.0)
					# Window sill
					var sill: MeshInstance3D = _add_box_visual(b_node, "Sill_%d_%d" % [s_i, c_i], Vector3(face_x - side * 0.14, wy - wh * 0.5 - 0.06, wz), Vector3(0.24, 0.12, ww + 0.22), concrete_trim)
					GameState.register_distant_detail_node(sill, 85.0)

			# Overgrown hanging vines / ivy patches on alternating facades (matching reference image!)
			if idx % 2 == 1:
				var vine: MeshInstance3D = _add_box_visual(b_node, "OvergrownVine", Vector3(face_x - side * 0.12, b_height * 0.42, z_center + 2.2), Vector3(0.18, b_height * 0.58, 2.2), vine_mat)
				GameState.register_distant_detail_node(vine, 85.0)

			z_cursor -= (b_len + 1.8) # Narrow dark side alley gap between apartment blocks
			idx += 1


func _build_street_props_and_obstacles() -> void:
	var props := Node3D.new()
	props.name = "StreetPropsAndObstacles"
	add_child(props)

	# 1. Abandoned rusted Grab3D sedans parked/wrecked along the road (steerable slalom layout!)
	var car_spawns: Array[Dictionary] = [
		{"path": "res://assets/models/vehicles/sedan_1980s.glb", "pos": Vector3(-3.6, 0.0, -14.0), "rot": 172.0, "tint": Color(0.58, 0.42, 0.34)},
		{"path": "res://assets/models/vehicles/sedan_1990s.glb", "pos": Vector3(3.8, 0.0, -28.0), "rot": -166.0, "tint": Color(0.50, 0.46, 0.40)},
		{"path": "res://assets/models/vehicles/sedan_1980s.glb", "pos": Vector3(-1.4, 0.0, -54.0), "rot": 152.0, "tint": Color(0.46, 0.40, 0.36)},
		{"path": "res://assets/models/vehicles/sedan_1990s.glb", "pos": Vector3(3.2, 0.0, -78.0), "rot": -175.0, "tint": Color(0.56, 0.38, 0.30)},
		{"path": "res://assets/models/vehicles/sedan_1980s.glb", "pos": Vector3(-3.4, 0.0, -108.0), "rot": 162.0, "tint": Color(0.44, 0.48, 0.45)},
		{"path": "res://assets/models/vehicles/sedan_1990s.glb", "pos": Vector3(1.6, 0.0, -134.0), "rot": -155.0, "tint": Color(0.54, 0.44, 0.36)},
		{"path": "res://assets/models/vehicles/sedan_1980s.glb", "pos": Vector3(-3.2, 0.0, -160.0), "rot": 178.0, "tint": Color(0.58, 0.40, 0.32)},
		{"path": "res://assets/models/vehicles/sedan_1990s.glb", "pos": Vector3(3.5, 0.0, -178.0), "rot": -168.0, "tint": Color(0.48, 0.45, 0.42)},
	]
	for i in range(car_spawns.size()):
		var cfg: Dictionary = car_spawns[i]
		var car_path: String = cfg["path"]
		var car_pos: Vector3 = cfg["pos"]
		var car_rot: float = cfg["rot"]
		var car_tint: Color = cfg["tint"]
		var car: Node3D = CourierAssets.instantiate_model(car_path)
		if car:
			car.name = "AbandonedCar_%d" % i
			car.position = car_pos
			car.rotation_degrees.y = car_rot
			CourierAssets.apply_rust_weathering(car, car_tint)
			CourierAssets.set_shadow_and_lod(car, true, 125.0)
			props.add_child(car)
			GameState.register_distant_detail_node(car, 125.0)
		var col_body: StaticBody3D = _add_box_static(props, "CarCollider_%d" % i, car_pos + Vector3(0.0, 0.85, 0.0), Vector3(1.9, 1.65, 4.5), null)
		col_body.rotation_degrees.y = car_rot
		col_body.add_to_group("obstacles")

	# 2. Poly Haven Concrete Road Barriers (roadblocks to weave around!)
	var barrier_spawns: Array[Dictionary] = [
		{"pos": Vector3(2.4, 0.0, -40.0), "rot": 14.0},
		{"pos": Vector3(-2.6, 0.0, -68.0), "rot": -12.0},
		{"pos": Vector3(0.4, 0.0, -94.0), "rot": 8.0},
		{"pos": Vector3(-2.0, 0.0, -122.0), "rot": -18.0},
		{"pos": Vector3(2.8, 0.0, -148.0), "rot": 10.0},
		{"pos": Vector3(-0.8, 0.0, -170.0), "rot": -8.0},
	]
	for i in range(barrier_spawns.size()):
		var bcfg: Dictionary = barrier_spawns[i]
		var b_pos: Vector3 = bcfg["pos"]
		var b_rot: float = bcfg["rot"]
		var bar: Node3D = CourierAssets.instantiate_model("res://assets/models/polyhaven/concrete_road_barrier/concrete_road_barrier_2k.gltf")
		if bar:
			bar.name = "RoadBarrier_%d" % i
			bar.position = b_pos
			bar.rotation_degrees.y = b_rot
			bar.scale = Vector3.ONE * 1.15
			CourierAssets.set_shadow_and_lod(bar, true, 110.0)
			props.add_child(bar)
			GameState.register_distant_detail_node(bar, 110.0)
		var bcol: StaticBody3D = _add_box_static(props, "BarrierCol_%d" % i, b_pos + Vector3(0.0, 0.45, 0.0), Vector3(1.8, 0.95, 0.72), null)
		bcol.rotation_degrees.y = b_rot
		bcol.add_to_group("obstacles")

	# 3. Poly Haven Barrels, Crates & Trash Bags scattered along curbs & road shoulders
	var barrel_positions: Array[Vector3] = [
		Vector3(-4.8, 0.0, -22.0), Vector3(4.9, 0.0, -48.0), Vector3(-4.6, 0.0, -84.0),
		Vector3(4.6, 0.0, -116.0), Vector3(-4.7, 0.0, -142.0), Vector3(4.8, 0.0, -166.0),
	]
	for i in range(barrel_positions.size()):
		var bp: Vector3 = barrel_positions[i]
		var barrel := CourierAssets.instantiate_model("res://assets/models/polyhaven/Barrel_01/Barrel_01_2k.gltf")
		if barrel:
			barrel.position = bp
			CourierAssets.set_shadow_and_lod(barrel, true, 85.0)
			props.add_child(barrel)
			GameState.register_distant_detail_node(barrel, 85.0)
		var col := _add_box_static(props, "BarrelCol_%d" % i, bp + Vector3(0.0, 0.45, 0.0), Vector3(0.65, 0.9, 0.65), null)
		col.add_to_group("obstacles")

		var trash := CourierAssets.instantiate_model("res://assets/models/polyhaven/trashbag/trashbag_1k.gltf")
		if trash:
			trash.position = bp + Vector3(0.85 if bp.x < 0.0 else -0.85, 0.0, 0.7)
			trash.rotation_degrees.y = float(i * 47)
			CourierAssets.set_shadow_and_lod(trash, false, 60.0)
			props.add_child(trash)
			GameState.register_distant_detail_node(trash, 60.0)

	# 4. Poly Haven Street Lamps & sagging overhead power lines across the street (like reference photo!)
	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.08, 0.09, 0.10)
	wire_mat.roughness = 0.85
	var z_lamp: float = -6.0
	var lamp_idx: int = 0
	while z_lamp > -192.0:
		for side in [-1.0, 1.0]:
			var lamp := CourierAssets.instantiate_model("res://assets/models/polyhaven/street_lamp_01/street_lamp_01_2k.gltf")
			if lamp:
				lamp.name = "StreetLamp_%d_%s" % [lamp_idx, "R" if side > 0.0 else "L"]
				lamp.position = Vector3(side * 6.55, 0.12, z_lamp)
				lamp.rotation_degrees.y = 180.0 if side > 0.0 else 0.0
				lamp.scale = Vector3.ONE * 1.45
				CourierAssets.set_shadow_and_lod(lamp, true, 120.0)
				props.add_child(lamp)
				GameState.register_distant_detail_node(lamp, 120.0)

		# Overhead power cable sagging between left and right street poles
		_add_power_wire(props, Vector3(-6.4, 5.3, z_lamp), Vector3(6.4, 5.3, z_lamp - 4.0), 0.75, wire_mat)
		z_lamp -= 24.0
		lamp_idx += 1

	# 5. Overgrown Poly Haven weeds along cracked curbs & sidewalks
	var z_weed: float = -4.0
	var w_idx: int = 0
	while z_weed > -192.0:
		for side in [-1.0, 1.0]:
			var weed := CourierAssets.instantiate_model("res://assets/models/polyhaven/weed_plant_02/weed_plant_02_1k.gltf")
			if weed:
				weed.position = Vector3(side * (6.2 + float((w_idx * 3) % 4) * 0.45), 0.15, z_weed)
				weed.scale = Vector3.ONE * (2.6 + float(w_idx % 3) * 0.7)
				weed.rotation_degrees.y = float(w_idx * 53)
				CourierAssets.set_shadow_and_lod(weed, false, 48.0)
				props.add_child(weed)
				GameState.register_distant_detail_node(weed, 48.0)
		z_weed -= 10.5
		w_idx += 1


func _build_clinic() -> void:
	var clinic := Node3D.new()
	clinic.name = "TheClinic"
	clinic.position = GameState.clinic_position
	add_child(clinic)

	var clinic_wall := CourierAssets.get_pbr_material("cracked_concrete", Vector3(0.35, 0.35, 0.35), 0.75, Color(0.86, 0.89, 0.88), true)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.24, 0.32, 0.35)
	trim_mat.roughness = 0.62

	# Main clinic building spanning the end of the avenue
	_add_box_static(clinic, "ClinicMainBody", Vector3(0.0, 5.2, -7.5), Vector3(22.0, 10.4, 11.0), clinic_wall)
	_add_box_visual(clinic, "ClinicCanopy", Vector3(0.0, 4.1, 0.2), Vector3(11.5, 0.45, 4.5), trim_mat)
	# Canopy pillars
	_add_box_static(clinic, "ClinicPillarL", Vector3(-5.2, 2.0, 2.0), Vector3(0.55, 4.0, 0.55), clinic_wall)
	_add_box_static(clinic, "ClinicPillarR", Vector3(5.2, 2.0, 2.0), Vector3(0.55, 4.0, 0.55), clinic_wall)

	# Glowing red medical cross visible from down the flooded street!
	var red_glow := StandardMaterial3D.new()
	red_glow.albedo_color = Color(0.95, 0.14, 0.14)
	red_glow.emission_enabled = true
	red_glow.emission = Color(1.0, 0.18, 0.14)
	red_glow.emission_energy_multiplier = 2.6

	var white_sign := StandardMaterial3D.new()
	white_sign.albedo_color = Color(0.94, 0.96, 0.97)
	white_sign.emission_enabled = true
	white_sign.emission = Color(0.85, 0.92, 0.94)
	white_sign.emission_energy_multiplier = 0.7

	_add_box_visual(clinic, "ClinicSignBoard", Vector3(0.0, 6.6, -1.8), Vector3(6.4, 3.2, 0.35), white_sign)
	_add_box_visual(clinic, "CrossVert", Vector3(0.0, 6.6, -1.55), Vector3(0.75, 2.35, 0.18), red_glow)
	_add_box_visual(clinic, "CrossHoriz", Vector3(0.0, 6.6, -1.55), Vector3(2.35, 0.75, 0.18), red_glow)

	# 3D Clinic Label
	var lbl := Label3D.new()
	lbl.text = "SAFE CLINIC"
	lbl.position = Vector3(0.0, 4.15, 2.52)
	lbl.font_size = 110
	lbl.modulate = Color(0.85, 1.0, 0.90)
	lbl.outline_modulate = Color(0.05, 0.12, 0.08)
	lbl.outline_size = 14
	clinic.add_child(lbl)

	# Safe Arrival Zone glowing pad
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.25, 0.92, 0.56, 0.50)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.30, 0.96, 0.62)
	pad_mat.emission_energy_multiplier = 1.4
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_plane_visual(clinic, "ArrivalZonePad", Vector3(0.0, 0.05, 4.5), Vector2(8.5, 5.5), pad_mat)

	# Warm clinic beacon light welcoming the courier
	var clinic_light := OmniLight3D.new()
	clinic_light.position = Vector3(0.0, 3.6, 3.2)
	clinic_light.light_color = Color(0.85, 1.0, 0.90)
	clinic_light.light_energy = 3.8
	clinic_light.omni_range = 28.0
	clinic_light.shadow_enabled = false
	clinic.add_child(clinic_light)


func _build_reflection_probes() -> void:
	var probes := Node3D.new()
	probes.name = "ReflectionProbes"
	add_child(probes)

	# Bedroom interior ReflectionProbe
	var bed_probe := ReflectionProbe.new()
	bed_probe.name = "BedroomReflectionProbe"
	bed_probe.position = Vector3(0.0, 1.65, 11.5)
	bed_probe.size = Vector3(6.2, 3.6, 5.8)
	bed_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	bed_probe.box_projection = true
	bed_probe.intensity = 1.05
	probes.add_child(bed_probe)

	# Street-canyon ReflectionProbes projecting brick buildings & morning sky onto wet asphalt puddles
	for z_p in [-15.0, -70.0, -130.0, -185.0]:
		var probe := ReflectionProbe.new()
		probe.name = "StreetReflectionProbe_%d" % int(abs(z_p))
		probe.position = Vector3(0.0, 4.5, z_p)
		probe.size = Vector3(24.0, 14.0, 62.0)
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.box_projection = true
		probe.intensity = 1.15
		probes.add_child(probe)


func _add_box_static(parent: Node, node_name: String, pos: Vector3, box_size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	if mat != null:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box_size
		mi.mesh = mesh
		mi.material_override = mat
		body.add_child(mi)
	return body


func _add_box_visual(parent: Node, node_name: String, pos: Vector3, box_size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_plane_visual(parent: Node, node_name: String, pos: Vector3, plane_size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var mesh := PlaneMesh.new()
	mesh.size = plane_size
	mesh.subdivide_width = 6
	mesh.subdivide_depth = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_power_wire(parent: Node, a: Vector3, b: Vector3, sag: float, mat: Material) -> void:
	var segs := 6
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		var mid := (p0 + p1) * 0.5
		var seg_len := p0.distance_to(p1)
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.022
		cyl.bottom_radius = 0.022
		cyl.height = seg_len
		cyl.radial_segments = 4
		mi.mesh = cyl
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.global_position = mid
		var dir := (p1 - p0).normalized()
		if absf(dir.y) < 0.999:
			mi.look_at(p1, Vector3.UP)
			mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		GameState.register_distant_detail_node(mi, 68.0)


func _make_beacon_ring(col: Color, inner_r: float, outer_r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

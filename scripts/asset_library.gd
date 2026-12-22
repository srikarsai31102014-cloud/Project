class_name CourierAssets
extends RefCounted
## Centralized loader & cache for Poly Haven 2K CC0 PBR textures/models and Grab3D CC0 GLB assets.

static var _material_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _facade_meshes: Dictionary = {}
static var _facade_loaded: bool = false


static func clear_cache() -> void:
	_material_cache.clear()
	_scene_cache.clear()
	_facade_meshes.clear()
	_facade_loaded = false


static func load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		push_warning("AssetLibrary: Missing texture " + path)
		return null
	return load(path) as Texture2D


static func get_pbr_material(
	tex_id: String,
	uv_scale: Vector3 = Vector3.ONE,
	roughness_mult: float = 1.0,
	albedo_tint: Color = Color.WHITE,
	triplanar: bool = false,
	wet_boost: bool = false
) -> StandardMaterial3D:
	var key: String = "%s_%s_%.2f_%s_%s_%s" % [tex_id, str(uv_scale), roughness_mult, albedo_tint.to_html(), str(triplanar), str(wet_boost)]
	if _material_cache.has(key):
		return _material_cache[key]

	var mat := StandardMaterial3D.new()
	var base: String = "res://assets/textures/%s/%s" % [tex_id, tex_id]
	var diff: Texture2D = load_texture(base + "_diff_2k.jpg")
	var nor: Texture2D = load_texture(base + "_nor_gl_2k.jpg")
	var rough: Texture2D = load_texture(base + "_rough_2k.jpg")

	if diff:
		mat.albedo_texture = diff
	mat.albedo_color = albedo_tint

	if nor:
		mat.normal_enabled = true
		mat.normal_texture = nor
		mat.normal_scale = 1.15

	if rough:
		mat.roughness_texture = rough
		mat.roughness = clampf(roughness_mult, 0.08, 1.0)
	else:
		mat.roughness = clampf(0.75 * roughness_mult, 0.08, 1.0)

	if wet_boost:
		mat.roughness = clampf(mat.roughness * 0.45, 0.12, 0.55)
		mat.metallic_specular = 0.72

	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_material_cache[key] = mat
	return mat


static func make_wet_asphalt_material(uv_scale: Vector2 = Vector2(3.0, 56.0)) -> ShaderMaterial:
	var shader: Shader = load("res://shaders/wet_asphalt.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_tex", load_texture("res://assets/textures/asphalt_02/asphalt_02_diff_2k.jpg"))
	mat.set_shader_parameter("normal_tex", load_texture("res://assets/textures/asphalt_02/asphalt_02_nor_gl_2k.jpg"))
	mat.set_shader_parameter("rough_tex", load_texture("res://assets/textures/asphalt_02/asphalt_02_rough_2k.jpg"))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("puddle_coverage", 0.58)
	return mat


static func make_flood_water_material() -> ShaderMaterial:
	var shader: Shader = load("res://shaders/flood_water.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func instantiate_model(path: String) -> Node3D:
	if not _scene_cache.has(path):
		if not ResourceLoader.exists(path):
			push_warning("AssetLibrary: Missing model " + path)
			return null
		_scene_cache[path] = load(path)
	var packed: PackedScene = _scene_cache[path] as PackedScene
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	if inst is Node3D:
		return inst as Node3D
	var wrapper := Node3D.new()
	wrapper.add_child(inst)
	return wrapper


static func get_facade_piece(piece_name: String) -> MeshInstance3D:
	if not _facade_loaded:
		_load_facade_kit()
	if not _facade_meshes.has(piece_name):
		return null
	var data: Dictionary = _facade_meshes[piece_name]
	var mi := MeshInstance3D.new()
	mi.mesh = data["mesh"]
	mi.name = piece_name
	return mi


static func _load_facade_kit() -> void:
	_facade_loaded = true
	var path: String = "res://assets/models/polyhaven/modular_urban_apartments_facade/modular_urban_apartments_facade_1k.gltf"
	if not ResourceLoader.exists(path):
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	var root: Node = packed.instantiate()
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi and mi.mesh:
			_facade_meshes[mi.name] = {"mesh": mi.mesh}
	root.free()


static func set_shadow_and_lod(root: Node, cast_shadows: bool = true, visibility_end: float = 0.0) -> void:
	for child in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := child as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if visibility_end > 0.0:
			gi.visibility_range_end = visibility_end
			gi.visibility_range_end_margin = 6.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func apply_rust_weathering(vehicle_root: Node, tint: Color = Color(0.58, 0.44, 0.36)) -> void:
	for child in vehicle_root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.name.to_lower().contains("window"):
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.12, 0.15, 0.16, 0.65)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.22
			glass.metallic = 0.15
			mi.material_override = glass
		elif mi.name.to_lower().contains("body"):
			var rust_mat := get_pbr_material("corrugated_iron", Vector3(2.5, 2.5, 2.5), 0.72, tint, true, true)
			mi.material_override = rust_mat

extends Node
## Autoload. Loads and caches external models, PBR texture sets and audio files.
## Missing assets never crash the game: a warning is written once and a simple
## proxy mesh / silent audio fallback is used until the asset is supplied.

const ASSET_ROOT := "res://assets"
const MODEL_EXTENSIONS := ["glb", "gltf", "scene"]
const TEXTURE_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]
const AUDIO_EXTENSIONS := ["ogg", "wav"]

const FIGURE_HEIGHTS := {
	"pawn": 1.0, "knight": 1.15, "bishop": 1.3,
	"rook": 1.1, "queen": 1.4, "king": 1.55
}

const TEXTURE_COLORS := {
	"cobblestone": Color(0.42, 0.39, 0.35),
	"plaster": Color(0.82, 0.72, 0.56),
	"sandstone": Color(0.76, 0.62, 0.42),
	"sandstone_plaster": Color(0.82, 0.72, 0.56),
	"brick": Color(0.48, 0.25, 0.18),
	"concrete": Color(0.48, 0.5, 0.51),
	"wood": Color(0.38, 0.25, 0.14),
	"darkwood": Color(0.16, 0.1, 0.06),
	"metal": Color(0.38, 0.42, 0.46),
	"roof": Color(0.45, 0.2, 0.13),
	"marble": Color(0.88, 0.87, 0.84),
	"chess_dark_wood": Color(0.12, 0.075, 0.045),
	"chess_marble": Color(0.9, 0.89, 0.86),
	"graffiti_a": Color(0.65, 0.12, 0.1),
	"graffiti_b": Color(0.85, 0.65, 0.1)
}

var _model_cache: Dictionary = {}
var _material_cache: Dictionary = {}
var _audio_cache: Dictionary = {}
var _texture_cache: Dictionary = {}
var _missing: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _warn_once(key: String, message: String) -> void:
	if _missing.has(key):
		return
	_missing[key] = true
	push_warning("AssetManager: " + message)


func _existing_path(candidates: Array) -> String:
	for candidate in candidates:
		var path := str(candidate)
		if ResourceLoader.exists(path):
			return path
	return ""


func _model_candidates(category: String, id: String) -> Array:
	var result: Array = []
	for extension in MODEL_EXTENSIONS:
		result.append("%s/models/%s/%s.%s" % [ASSET_ROOT, category, id, extension])
	return result


func _load_model(category: String, id: String) -> PackedScene:
	var cache_key := "%s/%s" % [category, id]
	if _model_cache.has(cache_key):
		return _model_cache[cache_key]
	var path := _existing_path(_model_candidates(category, id))
	if path.is_empty():
		_warn_once("model_" + cache_key, "missing model res://assets/models/%s/%s.(glb|gltf|scene); using proxy" % [category, id])
		_model_cache[cache_key] = null
		return null
	var resource := ResourceLoader.load(path)
	if resource is PackedScene:
		_model_cache[cache_key] = resource
		return resource
	_warn_once("model_" + cache_key, "cannot load model %s; using proxy" % path)
	_model_cache[cache_key] = null
	return null


func _proxy_mesh(kind: String, color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Proxy_" + kind
	var mi := MeshInstance3D.new()
	match kind:
		"figure":
			var capsule := CapsuleMesh.new()
			capsule.radius = 0.32
			capsule.height = 1.8
			mi.mesh = capsule
		"weapon":
			var box := BoxMesh.new()
			box.size = Vector3(0.12, 0.14, 0.8)
			mi.mesh = box
		"grenade":
			var sphere := SphereMesh.new()
			sphere.radius = 0.09
			sphere.height = 0.18
			mi.mesh = sphere
		"prop":
			var box := BoxMesh.new()
			box.size = Vector3(1.0, 1.0, 1.0)
			mi.mesh = box
		_:
			var box := BoxMesh.new()
			box.size = Vector3(0.5, 0.5, 0.5)
			mi.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	mi.material_override = material
	root.add_child(mi)
	root.set_meta("asset_proxy", true)
	return root


func instantiate_model(category: String, id: String, fallback: String = "prop") -> Node3D:
	var scene := _load_model(category, id)
	if scene == null:
		var color := Color(0.45, 0.45, 0.48)
		if category == "chess":
			color = TEXTURE_COLORS["chess_dark_wood"] if id == "dark" else TEXTURE_COLORS["chess_marble"]
		return _proxy_mesh(fallback, color)
	var instance := scene.instantiate()
	if instance is Node3D:
		return instance as Node3D
	var root := Node3D.new()
	root.add_child(instance)
	return root


func _collect_bounds(node: Node, parent_transform: Transform3D, bounds: AABB, has_bounds: bool) -> Dictionary:
	var result: AABB = bounds
	var has_result: bool = has_bounds
	var local := parent_transform
	if node is Node3D:
		local = parent_transform * (node as Node3D).transform
		if node is MeshInstance3D:
			var mesh_aabb: AABB = (node as MeshInstance3D).get_aabb()
			for corner in 8:
				var point := Vector3(
					mesh_aabb.end.x if corner & 1 else mesh_aabb.position.x,
					mesh_aabb.end.y if corner & 2 else mesh_aabb.position.y,
					mesh_aabb.end.z if corner & 4 else mesh_aabb.position.z
				)
				point = local * point
				if not has_result:
					result = AABB(point, Vector3.ZERO)
					has_result = true
				else:
					result = result.expand(point)
	for child in node.get_children():
		var child_data: Dictionary = _collect_bounds(child, local, result, has_result)
		result = child_data["bounds"]
		has_result = child_data["has"]
	return {"bounds": result, "has": has_result}


func model_bounds(root: Node3D) -> AABB:
	var data: Dictionary = _collect_bounds(root, Transform3D.IDENTITY, AABB(), false)
	if not bool(data["has"]):
		return AABB()
	var result: AABB = data["bounds"]
	return result


func normalize_model(root: Node3D, target_height: float) -> void:
	var bounds := model_bounds(root)
	if bounds.size.y <= 0.001:
		return
	var factor := target_height / bounds.size.y
	root.scale = Vector3.ONE * factor
	root.position.y -= bounds.position.y * factor


func _apply_material_recursive(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child in node.get_children():
		_apply_material_recursive(child, material)


func instantiate_figure(kind: String, team: int) -> Node3D:
	var scene := _load_model("chess", kind)
	var root: Node3D
	if scene == null:
		root = _proxy_mesh("figure", TEXTURE_COLORS["chess_dark_wood"] if team == 0 else TEXTURE_COLORS["chess_marble"])
		normalize_model(root, float(FIGURE_HEIGHTS.get(kind, 1.2)))
	else:
		root = scene.instantiate() as Node3D
		if root == null:
			root = Node3D.new()
			root.add_child(scene.instantiate())
		var material := get_material("chess_dark_wood" if team == 0 else "chess_marble")
		_apply_material_recursive(root, material)
		normalize_model(root, float(FIGURE_HEIGHTS.get(kind, 1.2)))
	if kind == "king":
		_add_king_aura(root, team)
	var socket := Node3D.new()
	socket.name = "WeaponSocket"
	socket.position = Vector3(0.22, 1.0, -0.25)
	root.add_child(socket)
	var gear_id := "vest_t" if team == 0 else "vest_ct"
	var gear := _load_model("gear", gear_id)
	if gear != null:
		var gear_instance := gear.instantiate() as Node3D
		if gear_instance != null:
			root.add_child(gear_instance)
	else:
		_warn_once("gear_" + gear_id, "missing res://assets/models/gear/%s.glb; figure will use its base mesh" % gear_id)
	var helmet := _load_model("gear", "helmet")
	if helmet != null:
		var helmet_instance := helmet.instantiate() as Node3D
		if helmet_instance != null:
			helmet_instance.position = Vector3(0.0, 1.45, 0.0)
			root.add_child(helmet_instance)
	return root


func _add_king_aura(root: Node3D, team: int) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "KingAura"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.54
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.78, 0.2) if team == 0 else Color(0.25, 0.65, 1.0)
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 1.5
	ring.material_override = material
	ring.position.y = 0.035
	root.add_child(ring)


func instantiate_weapon(id: String) -> Node3D:
	var root := instantiate_model("weapons", id, "weapon")
	var muzzle := root.find_child("MuzzlePoint", true, false) as Node3D
	if muzzle == null:
		muzzle = root.find_child("Muzzle", true, false) as Node3D
	if muzzle == null:
		muzzle = Node3D.new()
		muzzle.name = "MuzzlePoint"
		muzzle.position = Vector3(0.0, 0.03, -0.65)
		root.add_child(muzzle)
	root.set_meta("muzzle", muzzle)
	return root


func instantiate_grenade(kind: String) -> Node3D:
	var ids := {"smoke": "smoke", "flash": "flashbang", "he": "he_grenade", "fire": "molotov"}
	return instantiate_model("weapons", ids.get(kind, kind), "grenade")


func instantiate_bomb() -> Node3D:
	var root := instantiate_model("weapons", "c4", "prop")
	if root.find_child("LedLight", true, false) == null:
		var light := OmniLight3D.new()
		light.name = "LedLight"
		light.light_color = Color(1.0, 0.08, 0.04)
		light.light_energy = 1.2
		light.omni_range = 2.0
		light.position = Vector3(0.0, 0.18, 0.0)
		root.add_child(light)
	if root.find_child("LED", true, false) == null:
		var led := MeshInstance3D.new()
		led.name = "LED"
		var sphere := SphereMesh.new()
		sphere.radius = 0.025
		sphere.height = 0.05
		led.mesh = sphere
		var led_material := flat_material(Color(1.0, 0.08, 0.04), 0.0, 0.3)
		led_material.emission_enabled = true
		led_material.emission = Color(1.0, 0.05, 0.02)
		led_material.emission_energy_multiplier = 2.0
		led.material_override = led_material
		led.position = Vector3(0.0, 0.14, 0.0)
		root.add_child(led)
	return root


func instantiate_prop(id: String) -> Node3D:
	return instantiate_model("props", id, "prop")


func _texture_candidates(set_name: String, kind: String) -> Array:
	var aliases: Array = [kind]
	match kind:
		"albedo":
			aliases = ["albedo", "color", "diffuse", "basecolor"]
		"normal":
			aliases = ["normal", "norm", "nl"]
		"roughness":
			aliases = ["roughness", "rough", "orm"]
	var result: Array = []
	for alias in aliases:
		for extension in TEXTURE_EXTENSIONS:
			result.append("%s/textures/%s/%s.%s" % [ASSET_ROOT, set_name, alias, extension])
			result.append("%s/textures/%s_%s.%s" % [ASSET_ROOT, set_name, alias, extension])
	return result


func _load_texture(set_name: String, kind: String) -> Texture2D:
	var key := "%s/%s" % [set_name, kind]
	if _texture_cache.has(key):
		return _texture_cache[key]
	var path := _existing_path(_texture_candidates(set_name, kind))
	if path.is_empty():
		_texture_cache[key] = null
		return null
	var resource := ResourceLoader.load(path)
	if resource is Texture2D:
		_texture_cache[key] = resource
		return resource
	_texture_cache[key] = null
	return null


func get_material(set_name: String, quality: int = 1, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var key := "%s_%d_%s" % [set_name, quality, str(uv_scale)]
	if _material_cache.has(key):
		return _material_cache[key]
	var albedo := _load_texture(set_name, "albedo")
	var normal := _load_texture(set_name, "normal")
	var roughness := _load_texture(set_name, "roughness")
	if albedo == null:
		_warn_once("texture_" + set_name, "missing PBR set res://assets/textures/%s/ (albedo/normal/roughness); using flat color" % set_name)
	var material := StandardMaterial3D.new()
	material.albedo_color = TEXTURE_COLORS.get(set_name, Color(0.6, 0.6, 0.6))
	if albedo != null:
		material.albedo_texture = albedo
		material.albedo_color = Color.WHITE
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
	if roughness != null:
		material.roughness_texture = roughness
	material.uv1_scale = uv_scale
	material.roughness = 0.82
	material.metallic = 0.55 if set_name == "metal" else 0.05
	_material_cache[key] = material
	return material


func flat_material(color: Color, metallic: float = 0.0, roughness: float = 0.75) -> StandardMaterial3D:
	var key := "flat_%s_%f_%f" % [color.to_html(), metallic, roughness]
	if _material_cache.has(key):
		return _material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	_material_cache[key] = material
	return material


func find_audio(category: String, basename: String) -> Array:
	var result: Array = []
	for extension in AUDIO_EXTENSIONS:
		for suffix in ["", "_1", "_2", "_3"]:
			var path := "%s/audio/%s/%s%s.%s" % [ASSET_ROOT, category, basename, suffix, extension]
			if ResourceLoader.exists(path):
				result.append(path)
	return result


func load_audio(path: String) -> AudioStream:
	if _audio_cache.has(path):
		return _audio_cache[path]
	if not ResourceLoader.exists(path):
		_warn_once("audio_" + path, "missing audio " + path + "; playing silence")
		_audio_cache[path] = null
		return null
	var resource := ResourceLoader.load(path)
	if resource is AudioStream:
		_audio_cache[path] = resource
		return resource
	_audio_cache[path] = null
	return null


func audio_variants(category: String, basename: String) -> Array:
	var result: Array = []
	for path in find_audio(category, basename):
		var stream := load_audio(path)
		if stream != null:
			result.append(stream)
	if result.is_empty():
		_warn_once("audio_set_%s_%s" % [category, basename], "no audio in res://assets/audio/%s/%s.(ogg|wav); silence" % [category, basename])
	return result


func missing_assets() -> Array:
	return _missing.keys()

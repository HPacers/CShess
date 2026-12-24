class_name MapBuilder
extends Node3D
## Procedural multi-level CS-style maps. Builds geometry, collision, bomb sites,
## callout areas, spawn points, radar footprints and an AStar3D navigation graph.

const MAP_IDS := ["de_inferno", "de_dust2", "de_mirage", "de_nuke"]
const MAP_NAMES := {
	"de_inferno": "de_inferno — Итальянский городок",
	"de_dust2": "de_dust2 — Пустынный город",
	"de_mirage": "de_mirage — Марокко",
	"de_nuke": "de_nuke — Промышленный комплекс"
}

var map_id := "de_inferno"
var quality := 1
var astar := AStar3D.new()
var sites: Dictionary = {}
var spawns: Dictionary = {"T": [], "CT": []}
var callouts: Array = []
var radar_rects: Array = []
var radar_bounds := Rect2(-30.0, -24.0, 60.0, 48.0)
var nav_nodes: Dictionary = {}
var nav_links: Dictionary = {}
var _nav_ids: Dictionary = {}
var _mats: Dictionary = {}


func build(id: String, tex_quality: int) -> void:
	map_id = id
	quality = tex_quality
	sites.clear()
	spawns = {"T": [], "CT": []}
	callouts.clear()
	radar_rects.clear()
	nav_nodes.clear()
	nav_links.clear()
	_nav_ids.clear()
	_mats.clear()
	astar.clear()
	match id:
		"de_dust2":
			_build_dust2()
		"de_mirage":
			_build_mirage()
		"de_nuke":
			_build_nuke()
		_:
			_build_inferno()
	_finalize_nav()


func _mat(tex: String, uv: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var key := "%s_%s" % [tex, str(uv)]
	if not _mats.has(key):
		_mats[key] = AssetManager.get_material(tex, quality, uv)
	return _mats[key]


func _surface_for(tex: String) -> String:
	match tex:
		"sandstone", "sandstone_plaster":
			return "sand"
		"wood", "darkwood":
			return "wood"
		"metal":
			return "metal"
	return "stone"


func add_box(pos: Vector3, size: Vector3, tex: String, opts: Dictionary = {}) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	if opts.has("rot"):
		body.rotation = opts["rot"]
	var penetrable := bool(opts.get("penetrable", false))
	body.collision_layer = PhysicsHelper.LAYER_PENETRABLE if penetrable else PhysicsHelper.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta("surface", opts.get("surface", _surface_for(tex)))
	body.set_meta("penetrable", penetrable)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var uv: Vector3 = opts.get("uv", Vector3(maxf(size.x, size.z) * 0.5, maxf(size.y, 0.5) * 0.5, 1.0))
	mi.material_override = _mat(tex, uv)
	body.add_child(mi)
	if not bool(opts.get("no_collision", false)):
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
	add_child(body)
	if bool(opts.get("radar", false)):
		radar_rects.append({"pos": Vector2(pos.x, pos.z), "size": Vector2(size.x, size.z)})
	return body


func add_prop(pos: Vector3, size: Vector3, prop_id: String, tex: String = "wood", opts: Dictionary = {}) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = PhysicsHelper.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta("surface", opts.get("surface", _surface_for(tex)))
	body.set_meta("penetrable", false)
	var model := AssetManager.instantiate_prop(prop_id)
	if model.has_meta("asset_proxy"):
		model.scale = size
	else:
		var bounds := AssetManager.model_bounds(model)
		if bounds.size.x > 0.001 and bounds.size.y > 0.001 and bounds.size.z > 0.001:
			var factor := minf(size.x / bounds.size.x, minf(size.y / bounds.size.y, size.z / bounds.size.z))
			model.scale *= factor
			model.position.y -= bounds.position.y * factor
	body.add_child(model)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	if bool(opts.get("radar", false)):
		radar_rects.append({"pos": Vector2(pos.x, pos.z), "size": Vector2(size.x, size.z)})
	return body


func add_cylinder(pos: Vector3, radius: float, height: float, tex: String, opts: Dictionary = {}) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = PhysicsHelper.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta("surface", _surface_for(tex))
	body.set_meta("penetrable", false)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = _mat(tex, Vector3(radius * 2.0, height * 0.5, 1.0))
	body.add_child(mi)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	add_child(body)
	if bool(opts.get("radar", false)):
		radar_rects.append({"pos": Vector2(pos.x, pos.z), "size": Vector2(radius * 2.0, radius * 2.0)})
	return body


func add_arch(pos: Vector3, width: float, height: float, tex: String, along_x: bool = true) -> void:
	var pillar := Vector3(0.6, height, 0.6)
	var offset := Vector3(width * 0.5, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, width * 0.5)
	add_box(pos + offset + Vector3(0.0, height * 0.5, 0.0), pillar, tex, {"radar": true})
	add_box(pos - offset + Vector3(0.0, height * 0.5, 0.0), pillar, tex, {"radar": true})
	var lintel_size := Vector3(width + 0.6, 0.6, 0.7) if along_x else Vector3(0.7, 0.6, width + 0.6)
	add_box(pos + Vector3(0.0, height + 0.3, 0.0), lintel_size, tex)


func add_stairs(base: Vector3, along_x: bool, dir: float, steps: int, step_h: float, step_d: float, width: float, tex: String) -> void:
	for i in steps:
		var h := step_h * (i + 1)
		var offset := step_d * (i + 0.5) * dir
		var pos := base + Vector3(0.0, h * 0.5, 0.0)
		var size := Vector3(step_d, h, width)
		if along_x:
			pos.x += offset
		else:
			pos.z += offset
			size = Vector3(width, h, step_d)
		add_box(pos, size, tex)


func add_ramp(pos: Vector3, size: Vector3, pitch: float, tex: String) -> void:
	var angle := pitch
	if absf(angle) < 0.01:
		var rise := minf(2.4, size.z * 0.45)
		angle = atan2(rise, maxf(size.z, 0.1))
	var slope_length := sqrt(size.z * size.z + pow(size.z * tan(angle), 2.0))
	add_box(pos, Vector3(size.x, size.y, slope_length), tex, {"rot": Vector3(angle, 0.0, 0.0)})


func add_site(id: String, pos: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("site", id)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	area.add_child(shape)
	add_child(area)
	sites[id] = {"pos": pos, "size": size, "area": area}


func add_callout(callout_name: String, pos: Vector3, radius: float = 6.0) -> void:
	var area := Area3D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("callout", callout_name)
	var shape := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = radius
	shape.shape = cs
	area.add_child(shape)
	add_child(area)
	callouts.append({"name": callout_name, "pos": pos, "radius": radius, "area": area})


func add_spawn(team: String, pos: Vector3) -> void:
	spawns[team].append(pos)


func nav(point_name: String, pos: Vector3, links: Array) -> void:
	nav_nodes[point_name] = pos
	nav_links[point_name] = links


func set_radar_bounds(min_xz: Vector2, max_xz: Vector2) -> void:
	radar_bounds = Rect2(min_xz, max_xz - min_xz)


func current_callout(pos: Vector3) -> String:
	var best := ""
	var best_dist := 1e20
	for c in callouts:
		var d: float = pos.distance_squared_to(c["pos"])
		if d < best_dist and d < pow(float(c["radius"]) * 1.6, 2.0):
			best_dist = d
			best = c["name"]
	return best


func site_at(pos: Vector3) -> String:
	for id in sites.keys():
		var s: Dictionary = sites[id]
		var local: Vector3 = pos - (s["pos"] as Vector3)
		var half: Vector3 = (s["size"] as Vector3) * 0.5
		if absf(local.x) <= half.x and absf(local.z) <= half.z and absf(local.y) < 3.0:
			return id
	return ""


func in_spawn_zone(team: int, pos: Vector3, swapped: bool = false) -> bool:
	var key := "T" if team == 0 else "CT"
	if swapped:
		key = "CT" if team == 0 else "T"
	for spawn in spawns.get(key, []):
		if pos.distance_to(spawn) < 5.0:
			return true
	return false


func _finalize_nav() -> void:
	astar.clear()
	var id := 0
	for point_name in nav_nodes.keys():
		_nav_ids[point_name] = id
		astar.add_point(id, nav_nodes[point_name])
		id += 1
	for point_name in nav_links.keys():
		for link in nav_links[point_name]:
			if _nav_ids.has(link):
				var a: int = _nav_ids[point_name]
				var b: int = _nav_ids[link]
				if not astar.are_points_connected(a, b):
					astar.connect_points(a, b, true)


func nearest_nav_point(pos: Vector3) -> int:
	if astar.get_point_count() == 0:
		return -1
	return astar.get_closest_point(pos)


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest_nav_point(from)
	var b := nearest_nav_point(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	var points := astar.get_point_path(a, b)
	if points.size() > 1:
		points.remove_at(0)
	return points


# ------------------------------------------------------------------ de_inferno

func _build_inferno() -> void:
	set_radar_bounds(Vector2(-30.0, -24.0), Vector2(30.0, 24.0))
	add_box(Vector3(0.0, -0.25, 0.0), Vector3(60.0, 0.5, 48.0), "cobblestone", {"uv": Vector3(15.0, 12.0, 1.0)})
	for side in [-1.0, 1.0]:
		add_box(Vector3(side * 29.5, 3.0, 0.0), Vector3(1.0, 6.0, 48.0), "plaster", {"radar": true})
		add_box(Vector3(0.0, 3.0, side * 23.5), Vector3(60.0, 6.0, 1.0), "plaster", {"radar": true})
	# T spawn (south) and CT spawn (north)
	add_box(Vector3(0.0, 1.5, 21.0), Vector3(14.0, 3.0, 0.6), "plaster", {"radar": true})
	for i in 5:
		add_spawn("T", Vector3(-4.0 + i * 2.0, 0.1, 19.0))
		add_spawn("CT", Vector3(-4.0 + i * 2.0, 0.1, -19.0))
	add_box(Vector3(0.0, 1.5, -21.0), Vector3(14.0, 3.0, 0.6), "plaster", {"radar": true})
	# Mid lane with raised balcony
	add_box(Vector3(-4.0, 2.0, 0.0), Vector3(0.6, 4.0, 26.0), "plaster", {"radar": true})
	add_box(Vector3(4.0, 2.0, 6.0), Vector3(0.6, 4.0, 14.0), "plaster", {"radar": true})
	add_box(Vector3(0.0, 2.4, 4.0), Vector3(7.0, 0.4, 6.0), "wood", {"radar": true})
	add_stairs(Vector3(0.0, 0.0, 9.0), false, -1.0, 6, 0.4, 0.6, 3.0, "cobblestone")
	for x in [-2.5, 2.5]:
		add_cylinder(Vector3(x, 1.2, 4.0), 0.25, 2.4, "plaster")
	# Banana walkway (mid -> A), elevated
	add_box(Vector3(9.0, 2.6, -2.0), Vector3(10.0, 0.4, 4.0), "wood", {"radar": true})
	add_box(Vector3(9.0, 3.6, -4.0), Vector3(10.0, 2.0, 0.4), "plaster")
	add_box(Vector3(9.0, 3.6, 0.0), Vector3(10.0, 2.0, 0.4), "plaster")
	add_ramp(Vector3(3.5, 1.3, -2.0), Vector3(4.0, 0.3, 3.0), 0.0, "wood")
	add_stairs(Vector3(4.5, 0.0, -2.0), true, 1.0, 6, 0.43, 0.7, 3.0, "cobblestone")
	# Apartments, 2nd floor with exit towards A
	add_box(Vector3(16.0, 2.6, 8.0), Vector3(10.0, 0.4, 10.0), "wood", {"radar": true})
	for x in [12.0, 20.0]:
		for z in [4.0, 12.0]:
			add_cylinder(Vector3(x, 1.3, z), 0.3, 2.6, "plaster")
	add_box(Vector3(16.0, 4.0, 13.0), Vector3(10.0, 2.8, 0.4), "plaster")
	add_stairs(Vector3(16.0, 0.0, 16.0), false, -1.0, 6, 0.43, 0.7, 3.0, "cobblestone")
	add_ramp(Vector3(21.0, 1.3, 2.0), Vector3(3.0, 0.3, 8.0), 0.0, "wood")
	# Site A with roof and cover
	add_site("A", Vector3(20.0, 0.0, -12.0), Vector3(12.0, 4.0, 12.0))
	add_box(Vector3(20.0, 4.4, -12.0), Vector3(12.0, 0.4, 12.0), "roof", {"radar": true})
	for x in [15.0, 25.0]:
		for z in [-17.0, -7.0]:
			add_cylinder(Vector3(x, 2.2, z), 0.3, 4.4, "plaster")
	add_stairs(Vector3(26.0, 0.0, -4.0), false, -1.0, 10, 0.44, 0.6, 2.5, "cobblestone")
	add_prop(Vector3(17.0, 0.6, -12.0), Vector3(2.0, 1.2, 2.0), "crate", "wood", {"radar": true})
	add_box(Vector3(23.0, 0.6, -9.0), Vector3(2.0, 1.2, 2.0), "wood", {"radar": true})
	add_arch(Vector3(24.0, 0.0, 2.0), 4.0, 3.4, "plaster", false)
	# Site B with stone fountain and raised terrace
	add_site("B", Vector3(-20.0, 0.0, 10.0), Vector3(12.0, 4.0, 12.0))
	add_cylinder(Vector3(-20.0, 0.5, 10.0), 1.6, 1.0, "cobblestone", {"radar": true})
	add_cylinder(Vector3(-20.0, 1.05, 10.0), 1.2, 0.1, "metal")
	add_box(Vector3(-20.0, 1.2, 10.0), Vector3(0.4, 1.4, 0.4), "cobblestone")
	add_box(Vector3(-24.0, 0.75, 14.0), Vector3(8.0, 1.5, 6.0), "cobblestone", {"radar": true})
	add_stairs(Vector3(-16.0, 0.0, 14.0), true, -1.0, 4, 0.38, 0.6, 3.0, "cobblestone")
	add_arch(Vector3(-14.0, 0.0, 6.0), 4.0, 3.6, "plaster", false)
	add_arch(Vector3(-24.0, 0.0, -2.0), 4.0, 3.6, "plaster", true)
	add_prop(Vector3(27.0, 1.7, -12.0), Vector3(0.8, 3.4, 0.8), "column", "plaster", {"radar": true})
	add_prop(Vector3(-20.0, 0.35, 10.0), Vector3(2.4, 0.7, 2.4), "fountain", "cobblestone")
	add_prop(Vector3(14.0, 0.6, 16.0), Vector3(1.2, 1.2, 1.2), "crate", "wood", {"radar": true})
	add_prop(Vector3(-14.0, 0.55, 6.0), Vector3(0.9, 1.1, 0.9), "barrel", "metal")
	# B lane house with tiled roof
	add_box(Vector3(-22.0, 1.75, -10.0), Vector3(10.0, 3.5, 8.0), "plaster", {"radar": true})
	add_box(Vector3(-22.0, 3.7, -10.0), Vector3(11.0, 0.4, 9.0), "roof")
	add_stairs(Vector3(-14.0, 0.0, -10.0), true, -1.0, 8, 0.46, 0.6, 2.5, "cobblestone")
	# Graffiti site markers
	add_box(Vector3(20.0, 1.5, -18.4), Vector3(4.0, 3.0, 0.2), "graffiti_a", {"no_collision": true})
	add_box(Vector3(-20.0, 1.5, 16.4), Vector3(4.0, 3.0, 0.2), "graffiti_b", {"no_collision": true})
	# Callouts
	add_callout("A1 — Плент A", Vector3(20.0, 0.0, -12.0), 8.0)
	add_callout("A2 — Арка", Vector3(24.0, 0.0, 2.0))
	add_callout("A3 — Апартаменты", Vector3(16.0, 2.8, 8.0))
	add_callout("A4 — Крыша А", Vector3(20.0, 4.6, -12.0))
	add_callout("B1 — Плент B", Vector3(-20.0, 0.0, 10.0), 8.0)
	add_callout("B2 — Фонтан", Vector3(-20.0, 0.0, 10.0), 4.0)
	add_callout("B3 — Крыша B", Vector3(-22.0, 3.9, -10.0))
	add_callout("D4 — Мид", Vector3(0.0, 0.0, 0.0), 9.0)
	add_callout("M2 — Банан", Vector3(9.0, 2.8, -2.0))
	add_callout("M3 — Балкон", Vector3(0.0, 2.6, 4.0))
	add_callout("T — Спавн", Vector3(0.0, 0.0, 19.0))
	add_callout("CT — Спавн", Vector3(0.0, 0.0, -19.0))
	# Navigation graph
	nav("t", Vector3(0.0, 0.1, 19.0), ["mid_s", "b_lane"])
	nav("ct", Vector3(0.0, 0.1, -19.0), ["mid_n", "a_lane"])
	nav("mid_s", Vector3(0.0, 0.1, 10.0), ["t", "mid", "balcony"])
	nav("mid", Vector3(0.0, 0.1, 0.0), ["mid_s", "mid_n", "banana"])
	nav("mid_n", Vector3(0.0, 0.1, -10.0), ["mid", "ct", "a_lane"])
	nav("balcony", Vector3(0.0, 2.6, 4.0), ["mid_s"])
	nav("banana", Vector3(9.0, 2.8, -2.0), ["mid", "a_lane"])
	nav("a_lane", Vector3(20.0, 0.1, 6.0), ["mid_n", "banana", "a_site", "apartments"])
	nav("apartments", Vector3(16.0, 2.8, 8.0), ["a_lane"])
	nav("a_site", Vector3(20.0, 0.1, -12.0), ["a_lane", "a_roof", "ct"])
	nav("a_roof", Vector3(20.0, 4.6, -12.0), ["a_site"])
	nav("b_lane", Vector3(-16.0, 0.1, 4.0), ["t", "b_site", "b_roof"])
	nav("b_site", Vector3(-20.0, 0.1, 10.0), ["b_lane"])
	nav("b_roof", Vector3(-22.0, 3.9, -10.0), ["b_lane"])


# ------------------------------------------------------------------- de_dust2

func _build_dust2() -> void:
	set_radar_bounds(Vector2(-30.0, -24.0), Vector2(30.0, 24.0))
	add_box(Vector3(0.0, -0.25, 0.0), Vector3(60.0, 0.5, 48.0), "sandstone", {"uv": Vector3(15.0, 12.0, 1.0)})
	for side in [-1.0, 1.0]:
		add_box(Vector3(side * 29.5, 3.0, 0.0), Vector3(1.0, 6.0, 48.0), "sandstone_plaster", {"radar": true})
		add_box(Vector3(0.0, 3.0, side * 23.5), Vector3(60.0, 6.0, 1.0), "sandstone_plaster", {"radar": true})
	for i in 5:
		add_spawn("T", Vector3(-4.0 + i * 2.0, 0.1, 19.0))
		add_spawn("CT", Vector3(-4.0 + i * 2.0, 0.1, -19.0))
	# Long A corridor (east) with penetrable doors and a pit
	add_box(Vector3(18.0, 2.0, 10.0), Vector3(0.6, 4.0, 16.0), "sandstone_plaster", {"radar": true})
	add_box(Vector3(18.0, 2.0, -10.0), Vector3(0.6, 4.0, 16.0), "sandstone_plaster", {"radar": true})
	add_box(Vector3(22.0, 1.5, 4.0), Vector3(8.0, 3.0, 0.25), "wood", {"penetrable": true, "surface": "wood"})
	add_box(Vector3(22.0, 0.35, 9.0), Vector3(8.0, 0.7, 1.0), "sandstone", {"radar": true})
	add_box(Vector3(22.0, 0.35, 11.0), Vector3(8.0, 0.7, 1.0), "sandstone", {"radar": true})
	add_arch(Vector3(22.0, 0.0, -2.0), 6.0, 3.4, "sandstone_plaster", true)
	# Site A east-north with catwalk (Ziga) above
	add_site("A", Vector3(22.0, 0.0, -12.0), Vector3(12.0, 4.0, 12.0))
	add_box(Vector3(12.0, 3.0, -4.0), Vector3(6.0, 0.4, 12.0), "wood", {"radar": true})
	for z in [-9.0, 1.0]:
		add_cylinder(Vector3(12.0, 1.5, z), 0.25, 3.0, "wood")
	add_stairs(Vector3(6.0, 0.0, 2.0), true, 1.0, 7, 0.43, 0.6, 2.5, "sandstone")
	add_ramp(Vector3(17.0, 1.5, -10.0), Vector3(6.0, 0.3, 3.0), 0.0, "wood")
	add_prop(Vector3(24.0, 0.6, -14.0), Vector3(2.0, 1.2, 2.0), "crate", "sandstone", {"radar": true})
	# Mid with double penetrable doors
	add_box(Vector3(-6.0, 2.0, 6.0), Vector3(0.6, 4.0, 20.0), "sandstone_plaster", {"radar": true})
	add_box(Vector3(6.0, 2.0, 6.0), Vector3(0.6, 4.0, 20.0), "sandstone_plaster", {"radar": true})
	add_box(Vector3(-1.5, 1.5, 0.0), Vector3(2.8, 3.0, 0.25), "wood", {"penetrable": true, "surface": "wood"})
	add_box(Vector3(1.5, 1.5, 0.0), Vector3(2.8, 3.0, 0.25), "wood", {"penetrable": true, "surface": "wood"})
	add_box(Vector3(0.0, 3.4, 0.0), Vector3(6.0, 0.8, 0.6), "sandstone_plaster")
	# Top dark (covered) and bottom dark (lower tunnel) towards B
	add_site("B", Vector3(-20.0, 0.0, -12.0), Vector3(12.0, 4.0, 12.0))
	add_box(Vector3(-20.0, 3.6, -12.0), Vector3(12.0, 0.4, 10.0), "sandstone_plaster", {"radar": true})
	for x in [-25.0, -15.0]:
		add_cylinder(Vector3(x, 1.8, -12.0), 0.3, 3.6, "sandstone_plaster")
	add_stairs(Vector3(-12.0, 0.0, -16.0), true, -1.0, 8, 0.45, 0.6, 2.5, "sandstone")
	add_box(Vector3(-10.0, 2.0, -2.0), Vector3(0.6, 4.0, 12.0), "sandstone_plaster", {"radar": true})
	add_box(Vector3(-10.0, 3.6, -2.0), Vector3(8.0, 0.4, 12.0), "sandstone_plaster")
	add_box(Vector3(-20.0, 0.6, -8.0), Vector3(2.0, 1.2, 2.0), "sandstone", {"radar": true})
	add_arch(Vector3(-14.0, 0.0, 4.0), 4.0, 3.4, "sandstone_plaster", false)
	add_prop(Vector3(26.0, 0.55, -12.0), Vector3(0.9, 1.1, 0.9), "barrel", "metal", {"radar": true})
	add_prop(Vector3(-20.0, 1.8, -12.0), Vector3(0.7, 3.6, 0.7), "column", "sandstone_plaster")
	add_prop(Vector3(-12.0, 0.6, -8.0), Vector3(1.2, 1.2, 1.2), "crate", "wood", {"radar": true})
	add_box(Vector3(22.0, 1.5, -18.4), Vector3(4.0, 3.0, 0.2), "graffiti_a", {"no_collision": true})
	add_box(Vector3(-20.0, 1.5, -17.4), Vector3(4.0, 3.0, 0.2), "graffiti_b", {"no_collision": true})
	# Callouts
	add_callout("A1 — Плент A", Vector3(22.0, 0.0, -12.0), 8.0)
	add_callout("A2 — Длинная А", Vector3(22.0, 0.0, 8.0), 8.0)
	add_callout("A3 — Двери Лонг", Vector3(22.0, 0.0, 4.0), 4.0)
	add_callout("A4 — Яма", Vector3(22.0, 0.0, 10.0), 4.0)
	add_callout("A5 — Катволк", Vector3(12.0, 3.2, -4.0))
	add_callout("B1 — Плент B", Vector3(-20.0, 0.0, -12.0), 8.0)
	add_callout("B2 — Верхняя Тёмка", Vector3(-20.0, 3.8, -12.0))
	add_callout("B3 — Нижняя Тёмка", Vector3(-10.0, 0.0, -2.0))
	add_callout("D4 — Мид", Vector3(0.0, 0.0, 6.0), 8.0)
	add_callout("D5 — Двойные двери", Vector3(0.0, 0.0, 0.0), 4.0)
	add_callout("T — Спавн", Vector3(0.0, 0.0, 19.0))
	add_callout("CT — Спавн", Vector3(0.0, 0.0, -19.0))
	# Navigation graph
	nav("t", Vector3(0.0, 0.1, 19.0), ["mid_s", "long_s"])
	nav("ct", Vector3(0.0, 0.1, -19.0), ["mid_n", "a_site", "b_site"])
	nav("mid_s", Vector3(0.0, 0.1, 12.0), ["t", "mid"])
	nav("mid", Vector3(0.0, 0.1, 4.0), ["mid_s", "mid_n", "catwalk"])
	nav("mid_n", Vector3(0.0, 0.1, -8.0), ["mid", "ct", "bottom_dark"])
	nav("catwalk", Vector3(12.0, 3.2, -4.0), ["mid", "a_site"])
	nav("long_s", Vector3(22.0, 0.1, 14.0), ["t", "long_mid"])
	nav("long_mid", Vector3(22.0, 0.1, 4.0), ["long_s", "long_n"])
	nav("long_n", Vector3(22.0, 0.1, -6.0), ["long_mid", "a_site"])
	nav("a_site", Vector3(22.0, 0.1, -12.0), ["long_n", "catwalk", "ct"])
	nav("bottom_dark", Vector3(-10.0, 0.1, -2.0), ["mid_n", "b_site"])
	nav("b_site", Vector3(-20.0, 0.1, -12.0), ["bottom_dark", "ct", "top_dark"])
	nav("top_dark", Vector3(-20.0, 3.8, -12.0), ["b_site"])


# ------------------------------------------------------------------ de_mirage

func _build_mirage() -> void:
	set_radar_bounds(Vector2(-30.0, -24.0), Vector2(30.0, 24.0))
	add_box(Vector3(0.0, -0.25, 0.0), Vector3(60.0, 0.5, 48.0), "sandstone_plaster", {"uv": Vector3(15.0, 12.0, 1.0)})
	for side in [-1.0, 1.0]:
		add_box(Vector3(side * 29.5, 3.0, 0.0), Vector3(1.0, 6.0, 48.0), "plaster", {"radar": true})
		add_box(Vector3(0.0, 3.0, side * 23.5), Vector3(60.0, 6.0, 1.0), "plaster", {"radar": true})
	for i in 5:
		add_spawn("T", Vector3(-4.0 + i * 2.0, 0.1, 19.0))
		add_spawn("CT", Vector3(-4.0 + i * 2.0, 0.1, -19.0))
	# Site A east with pit and cover
	add_site("A", Vector3(20.0, 0.0, -10.0), Vector3(12.0, 4.0, 12.0))
	add_box(Vector3(20.0, 0.5, -10.0), Vector3(6.0, 1.0, 6.0), "sandstone_plaster", {"radar": true})
	add_stairs(Vector3(20.0, 0.0, -4.0), false, -1.0, 3, 0.34, 0.6, 4.0, "sandstone_plaster")
	add_arch(Vector3(14.0, 0.0, -2.0), 4.0, 3.6, "plaster", false)
	add_prop(Vector3(25.0, 1.0, -14.0), Vector3(2.0, 2.0, 2.0), "crate", "sandstone_plaster", {"radar": true})
	# Palace, 2nd floor with columns, reached through the connector
	add_box(Vector3(8.0, 3.0, 4.0), Vector3(12.0, 0.4, 10.0), "wood", {"radar": true})
	for x in [3.0, 13.0]:
		for z in [0.0, 8.0]:
			add_cylinder(Vector3(x, 1.5, z), 0.35, 3.0, "plaster")
	add_box(Vector3(8.0, 4.2, 9.0), Vector3(12.0, 2.4, 0.4), "plaster")
	add_arch(Vector3(8.0, 3.2, 0.0), 4.0, 2.0, "plaster", true)
	add_stairs(Vector3(0.0, 0.0, 10.0), true, 1.0, 7, 0.43, 0.7, 3.0, "sandstone_plaster")
	add_box(Vector3(0.0, 1.5, 10.0), Vector3(0.5, 3.0, 6.0), "plaster", {"radar": true})
	# Mid with sniper window
	add_box(Vector3(-3.0, 2.0, 4.0), Vector3(0.6, 4.0, 24.0), "plaster", {"radar": true})
	add_box(Vector3(3.0, 2.0, 10.0), Vector3(0.6, 4.0, 12.0), "plaster", {"radar": true})
	add_box(Vector3(-2.0, 2.0, -4.0), Vector3(2.0, 4.0, 0.4), "plaster", {"radar": true})
	add_box(Vector3(2.0, 2.0, -4.0), Vector3(2.0, 4.0, 0.4), "plaster", {"radar": true})
	add_box(Vector3(0.0, 0.75, -4.0), Vector3(2.0, 1.5, 0.4), "plaster")
	add_box(Vector3(0.0, 3.25, -4.0), Vector3(2.0, 1.5, 0.4), "plaster")
	# Short corridor west of mid
	add_box(Vector3(-8.0, 2.0, 8.0), Vector3(0.6, 4.0, 16.0), "plaster", {"radar": true})
	add_box(Vector3(-8.0, 4.2, 8.0), Vector3(8.0, 0.4, 16.0), "plaster")
	# Carpets apartments (west, 2nd floor) with exit to B
	add_box(Vector3(-18.0, 3.0, 6.0), Vector3(10.0, 0.4, 10.0), "wood", {"radar": true})
	for x in [-22.0, -14.0]:
		add_cylinder(Vector3(x, 1.5, 6.0), 0.3, 3.0, "plaster")
	add_stairs(Vector3(-12.0, 0.0, 12.0), true, -1.0, 7, 0.43, 0.7, 3.0, "sandstone_plaster")
	add_ramp(Vector3(-20.0, 1.5, -2.0), Vector3(4.0, 0.3, 10.0), 0.0, "wood")
	# Site B west-north
	add_site("B", Vector3(-20.0, 0.0, -10.0), Vector3(12.0, 4.0, 12.0))
	add_box(Vector3(-20.0, 0.6, -10.0), Vector3(2.0, 1.2, 2.0), "sandstone_plaster", {"radar": true})
	add_arch(Vector3(-14.0, 0.0, -4.0), 4.0, 3.6, "plaster", false)
	add_prop(Vector3(3.0, 1.5, 0.0), Vector3(0.7, 3.0, 0.7), "column", "plaster")
	add_prop(Vector3(-20.0, 0.35, -10.0), Vector3(2.4, 0.7, 2.4), "fountain", "sandstone_plaster")
	add_prop(Vector3(8.0, 3.35, 4.0), Vector3(1.2, 0.7, 1.2), "crate", "wood", {"radar": true})
	add_box(Vector3(20.0, 1.5, -16.4), Vector3(4.0, 3.0, 0.2), "graffiti_a", {"no_collision": true})
	add_box(Vector3(-20.0, 1.5, -16.4), Vector3(4.0, 3.0, 0.2), "graffiti_b", {"no_collision": true})
	# Callouts
	add_callout("A1 — Плент A", Vector3(20.0, 0.0, -10.0), 8.0)
	add_callout("A2 — Яма А", Vector3(20.0, 0.0, -10.0), 5.0)
	add_callout("A3 — Арка", Vector3(14.0, 0.0, -2.0))
	add_callout("B1 — Плент B", Vector3(-20.0, 0.0, -10.0), 8.0)
	add_callout("P2 — Дворец", Vector3(8.0, 3.2, 4.0))
	add_callout("C3 — Коннектор", Vector3(0.0, 0.0, 10.0))
	add_callout("D4 — Мид", Vector3(0.0, 0.0, 4.0), 8.0)
	add_callout("D5 — Снайперское окно", Vector3(0.0, 0.0, -4.0), 4.0)
	add_callout("S2 — Шорт", Vector3(-8.0, 0.0, 8.0))
	add_callout("K2 — Ковры", Vector3(-18.0, 3.2, 6.0))
	add_callout("T — Спавн", Vector3(0.0, 0.0, 19.0))
	add_callout("CT — Спавн", Vector3(0.0, 0.0, -19.0))
	# Navigation graph
	nav("t", Vector3(0.0, 0.1, 19.0), ["mid_s", "short"])
	nav("ct", Vector3(0.0, 0.1, -19.0), ["mid_n", "a_site", "b_site"])
	nav("mid_s", Vector3(0.0, 0.1, 14.0), ["t", "mid", "connector"])
	nav("mid", Vector3(0.0, 0.1, 4.0), ["mid_s", "mid_n"])
	nav("mid_n", Vector3(0.0, 0.1, -10.0), ["mid", "ct", "a_site"])
	nav("connector", Vector3(4.0, 0.1, 10.0), ["mid_s", "palace"])
	nav("palace", Vector3(8.0, 3.2, 4.0), ["connector", "a_site"])
	nav("a_site", Vector3(20.0, 0.1, -10.0), ["mid_n", "palace", "ct"])
	nav("short", Vector3(-8.0, 0.1, 12.0), ["t", "carpets"])
	nav("carpets", Vector3(-18.0, 3.2, 6.0), ["short", "b_site"])
	nav("b_site", Vector3(-20.0, 0.1, -10.0), ["carpets", "ct"])


# -------------------------------------------------------------------- de_nuke

func _build_nuke() -> void:
	set_radar_bounds(Vector2(-30.0, -24.0), Vector2(30.0, 24.0))
	add_box(Vector3(0.0, -0.25, 13.0), Vector3(60.0, 0.5, 22.0), "concrete", {"uv": Vector3(15.0, 6.0, 1.0)})
	add_box(Vector3(0.0, -0.25, -21.0), Vector3(60.0, 0.5, 6.0), "concrete", {"uv": Vector3(15.0, 2.0, 1.0)})
	add_box(Vector3(11.0, -0.25, -8.0), Vector3(38.0, 0.5, 20.0), "concrete", {"uv": Vector3(10.0, 5.0, 1.0)})
	add_box(Vector3(-29.0, -0.25, -8.0), Vector3(2.0, 0.5, 20.0), "concrete", {"uv": Vector3(1.0, 5.0, 1.0)})
	for side in [-1.0, 1.0]:
		add_box(Vector3(side * 29.5, 3.0, 0.0), Vector3(1.0, 6.0, 48.0), "concrete", {"radar": true})
		add_box(Vector3(0.0, 3.0, side * 23.5), Vector3(60.0, 6.0, 1.0), "concrete", {"radar": true})
	for i in 5:
		add_spawn("T", Vector3(-4.0 + i * 2.0, 0.1, 19.0))
		add_spawn("CT", Vector3(-4.0 + i * 2.0, 0.1, -19.0))
	# Outdoor street with containers and booth (south)
	for i in 4:
		var x := -12.0 + i * 8.0
		add_prop(Vector3(x, 1.3, 12.0 + (i % 2) * 3.0), Vector3(6.0, 2.6, 2.6), "container", "metal", {"radar": true})
	add_box(Vector3(6.0, 1.25, 16.0), Vector3(3.0, 2.5, 3.0), "metal", {"radar": true})
	add_box(Vector3(6.0, 2.6, 16.0), Vector3(3.4, 0.2, 3.4), "metal")
	# Main hall walls
	add_box(Vector3(-6.0, 3.0, -4.0), Vector3(0.6, 6.0, 28.0), "concrete", {"radar": true})
	add_box(Vector3(6.0, 3.0, -12.0), Vector3(0.6, 6.0, 12.0), "concrete", {"radar": true})
	# Site A hangar (east) with rafters on the second tier
	add_site("A", Vector3(18.0, 0.0, -8.0), Vector3(14.0, 4.0, 14.0))
	add_box(Vector3(18.0, 6.0, -8.0), Vector3(22.0, 0.4, 20.0), "metal", {"radar": true})
	for x in [8.0, 28.0]:
		for z in [-16.0, 0.0]:
			add_cylinder(Vector3(x, 3.0, z), 0.35, 6.0, "metal")
	add_box(Vector3(13.0, 4.0, -8.0), Vector3(4.0, 0.3, 14.0), "metal", {"radar": true})
	add_box(Vector3(23.0, 4.0, -8.0), Vector3(4.0, 0.3, 14.0), "metal", {"radar": true})
	for x in [13.0, 23.0]:
		add_box(Vector3(x, 4.6, -1.2), Vector3(4.0, 1.2, 0.2), "metal")
	add_ramp(Vector3(8.0, 2.0, 2.0), Vector3(4.0, 0.3, 10.0), -0.38, "metal")
	add_stairs(Vector3(27.0, 0.0, 2.0), false, -1.0, 9, 0.44, 0.6, 2.5, "metal")
	add_box(Vector3(18.0, 0.6, -8.0), Vector3(2.4, 1.2, 2.4), "metal", {"radar": true})
	# Lower level site B (west, -3m) with ramp down
	add_box(Vector3(-18.0, -3.25, -8.0), Vector3(20.0, 0.5, 20.0), "concrete", {"uv": Vector3(5.0, 5.0, 1.0)})
	add_site("B", Vector3(-18.0, -3.0, -8.0), Vector3(14.0, 4.0, 14.0))
	add_box(Vector3(-8.0, -1.5, -10.0), Vector3(0.6, 3.0, 16.0), "concrete", {"radar": true})
	add_box(Vector3(-8.0, -1.5, 1.5), Vector3(0.6, 3.0, 1.0), "concrete", {"radar": true})
	add_box(Vector3(-28.0, -1.5, -8.0), Vector3(0.6, 3.0, 20.0), "concrete", {"radar": true})
	add_stairs(Vector3(-18.0, -3.0, 0.0), true, 1.0, 12, 0.25, 0.8, 3.0, "concrete")
	add_ramp(Vector3(-4.0, -1.5, 0.0), Vector3(4.0, 0.3, 12.0), 0.42, "concrete")
	add_box(Vector3(-18.0, -2.4, -8.0), Vector3(2.4, 1.2, 2.4), "metal", {"radar": true})
	add_box(Vector3(-18.0, 0.2, -16.0), Vector3(20.0, 0.4, 4.0), "concrete")
	# Connector mid with blue/yellow panels
	add_box(Vector3(0.0, 1.5, 2.0), Vector3(10.0, 3.0, 0.6), "metal", {"radar": true})
	add_box(Vector3(0.0, 1.5, 2.4), Vector3(4.0, 1.2, 0.1), "graffiti_b", {"no_collision": true})
	add_arch(Vector3(0.0, 0.0, -6.0), 6.0, 4.0, "concrete", true)
	add_prop(Vector3(27.0, 0.55, -8.0), Vector3(0.9, 1.1, 0.9), "barrel", "metal", {"radar": true})
	add_prop(Vector3(8.0, 3.0, -8.0), Vector3(0.7, 6.0, 0.7), "column", "metal")
	add_prop(Vector3(-18.0, -2.4, -8.0), Vector3(1.4, 1.2, 1.4), "crate", "metal")
	add_box(Vector3(18.0, 1.5, -18.4), Vector3(4.0, 3.0, 0.2), "graffiti_a", {"no_collision": true})
	# Callouts
	add_callout("A1 — Плент A", Vector3(18.0, 0.0, -8.0), 9.0)
	add_callout("A2 — Ангап", Vector3(18.0, 0.0, -8.0), 6.0)
	add_callout("A3 — Рафтерс", Vector3(13.0, 4.2, -8.0))
	add_callout("A4 — Рафтерс 2", Vector3(23.0, 4.2, -8.0))
	add_callout("B1 — Плент B", Vector3(-18.0, -3.0, -8.0), 9.0)
	add_callout("B2 — Нижний ярус", Vector3(-18.0, -3.0, -8.0), 6.0)
	add_callout("R2 — Рампа B", Vector3(-4.0, -1.5, 0.0))
	add_callout("X2 — Улица", Vector3(0.0, 0.0, 14.0), 10.0)
	add_callout("X3 — Будка", Vector3(6.0, 0.0, 16.0), 4.0)
	add_callout("D4 — Мид", Vector3(0.0, 0.0, -2.0), 8.0)
	add_callout("T — Спавн", Vector3(0.0, 0.0, 19.0))
	add_callout("CT — Спавн", Vector3(0.0, 0.0, -19.0))
	# Navigation graph
	nav("t", Vector3(0.0, 0.1, 19.0), ["street", "mid_s"])
	nav("ct", Vector3(0.0, 0.1, -19.0), ["mid_n", "a_site", "b_lower"])
	nav("street", Vector3(0.0, 0.1, 12.0), ["t", "mid_s"])
	nav("mid_s", Vector3(0.0, 0.1, 6.0), ["street", "mid"])
	nav("mid", Vector3(0.0, 0.1, -2.0), ["mid_s", "mid_n", "ramp_b"])
	nav("mid_n", Vector3(0.0, 0.1, -12.0), ["mid", "ct", "a_site"])
	nav("a_site", Vector3(18.0, 0.1, -8.0), ["mid_n", "rafter_w", "ct"])
	nav("rafter_w", Vector3(13.0, 4.2, -8.0), ["a_site", "rafter_e"])
	nav("rafter_e", Vector3(23.0, 4.2, -8.0), ["rafter_w", "a_site"])
	nav("ramp_b", Vector3(-4.0, -1.5, 0.0), ["mid", "b_lower"])
	nav("b_lower", Vector3(-18.0, -2.9, -8.0), ["ramp_b", "ct"])

class_name WeaponSystem
extends Node
## Per-fighter weapon inventory, ballistic firing, recoil/spread, reload and
## first-person viewmodel rendered in an isolated SubViewport (no wall clipping).

const WEAPONS := {
	"knife": {"name": "Нож", "price": 0, "damage": 55, "rpm": 120, "mag": 1, "reserve": 0,
		"spread": 0.0, "penetration": 0, "automatic": false, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_knife", "category": "knife", "slot": 5, "reward": 1500, "range": 2.2,
		"recoil": [Vector2(0.0, 0.0)], "heavy_damage": 110, "speed_mult": 1.18},
	"knife_gold": {"name": "Золотой нож", "price": 0, "damage": 120, "rpm": 120, "mag": 1, "reserve": 0,
		"spread": 0.0, "penetration": 0, "automatic": false, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_knife", "category": "knife", "slot": 5, "reward": 1500, "range": 2.2,
		"recoil": [Vector2(0.0, 0.0)], "heavy_damage": 120, "speed_mult": 1.18},
	"glock": {"name": "Glock-18", "price": 200, "damage": 24, "rpm": 400, "mag": 20, "reserve": 90,
		"spread": 1.6, "penetration": 1, "automatic": true, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_pistol", "category": "pistol", "slot": 1, "reward": 600, "range": 60.0,
		"recoil": [Vector2(0.3, 1.0), Vector2(-0.2, 1.2), Vector2(0.4, 1.4), Vector2(0.1, 1.6)], "teams": [0]},
	"usp": {"name": "USP-S", "price": 200, "damage": 35, "rpm": 336, "mag": 12, "reserve": 60,
		"spread": 1.2, "penetration": 1, "automatic": false, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_silenced", "category": "pistol", "slot": 1, "reward": 600, "range": 60.0,
		"recoil": [Vector2(0.2, 0.8), Vector2(-0.1, 0.9)], "teams": [1]},
	"p250": {"name": "P250", "price": 300, "damage": 28, "rpm": 575, "mag": 13, "reserve": 78,
		"spread": 1.5, "penetration": 1, "automatic": false, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_pistol", "category": "pistol", "slot": 1, "reward": 600, "range": 60.0,
		"recoil": [Vector2(0.3, 1.1), Vector2(0.1, 1.3)]},
	"deagle": {"name": "Desert Eagle", "price": 700, "damage": 63, "rpm": 264, "mag": 7, "reserve": 35,
		"spread": 2.0, "penetration": 2, "automatic": false, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_deagle", "category": "pistol", "slot": 1, "reward": 300, "range": 80.0,
		"recoil": [Vector2(0.8, 2.6), Vector2(-0.6, 3.0), Vector2(0.5, 3.4)]},
	"mp9": {"name": "MP9", "price": 250, "damage": 26, "rpm": 950, "mag": 25, "reserve": 100,
		"spread": 2.2, "penetration": 1, "automatic": true, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_smg", "category": "smg", "slot": 2, "reward": 600, "range": 45.0,
		"recoil": [Vector2(0.2, 0.6), Vector2(-0.3, 0.7), Vector2(0.4, 0.8)], "teams": [0]},
	"mac10": {"name": "MAC-10", "price": 1050, "damage": 29, "rpm": 1050, "mag": 30, "reserve": 100,
		"spread": 2.6, "penetration": 1, "automatic": true, "pellets": 1, "zoom": 0.0,
		"sound": &"shot_smg", "category": "smg", "slot": 2, "reward": 600, "range": 45.0,
		"recoil": [Vector2(0.4, 0.8), Vector2(-0.4, 0.9), Vector2(0.5, 1.0)]},
	"p90": {"name": "P90", "price": 2350, "damage": 26, "rpm": 900, "mag": 50, "reserve": 90,
		"spread": 2.0, "penetration": 2, "automatic": true, "pellets": 1, "zoom": 1.5,
		"sound": &"shot_smg", "category": "smg", "slot": 2, "reward": 300, "range": 60.0,
		"recoil": [Vector2(0.2, 0.5), Vector2(0.3, 0.6), Vector2(-0.2, 0.7)]},
	"nova": {"name": "Nova", "price": 1050, "damage": 20, "rpm": 75, "mag": 7, "reserve": 30,
		"spread": 6.0, "penetration": 0, "automatic": false, "pellets": 8, "zoom": 0.0,
		"sound": &"shot_shotgun", "category": "shotgun", "slot": 2, "reward": 300, "range": 25.0,
		"recoil": [Vector2(0.5, 3.0)]},
	"ak47": {"name": "AK-47", "price": 2700, "damage": 36, "rpm": 600, "mag": 30, "reserve": 90,
		"spread": 1.4, "penetration": 2, "automatic": true, "pellets": 1, "zoom": 1.35,
		"sound": &"shot_ak", "category": "rifle", "slot": 3, "reward": 300, "range": 120.0,
		"recoil": [Vector2(0.5, 1.2), Vector2(-0.4, 1.5), Vector2(0.6, 1.8), Vector2(-0.5, 2.0),
			Vector2(0.7, 2.2), Vector2(-0.6, 2.4), Vector2(0.8, 2.6), Vector2(0.0, 3.0)], "teams": [0]},
	"m4a4": {"name": "M4A4", "price": 3100, "damage": 33, "rpm": 666, "mag": 30, "reserve": 90,
		"spread": 1.2, "penetration": 2, "automatic": true, "pellets": 1, "zoom": 1.35,
		"sound": &"shot_m4", "category": "rifle", "slot": 3, "reward": 300, "range": 120.0,
		"recoil": [Vector2(0.3, 1.0), Vector2(0.4, 1.2), Vector2(-0.3, 1.4), Vector2(0.5, 1.6)]},
	"m4a1s": {"name": "M4A1-S", "price": 2900, "damage": 33, "rpm": 666, "mag": 20, "reserve": 56,
		"spread": 1.0, "penetration": 2, "automatic": true, "pellets": 1, "zoom": 1.35,
		"sound": &"shot_silenced", "category": "rifle", "slot": 3, "reward": 300, "range": 120.0,
		"recoil": [Vector2(0.2, 0.7), Vector2(0.3, 0.8), Vector2(-0.2, 0.9)], "teams": [1]},
	"awp": {"name": "AWP", "price": 4750, "damage": 115, "rpm": 41, "mag": 10, "reserve": 30,
		"spread": 0.2, "penetration": 3, "automatic": false, "pellets": 1, "zoom": 5.0,
		"sound": &"shot_awp", "category": "sniper", "slot": 3, "reward": 100, "range": 200.0,
		"recoil": [Vector2(1.2, 4.0)], "zoom_levels": [2.5, 5.0]}
}

const MODEL_FILES := {
	"glock": "glock18", "usp": "usps", "p250": "p250", "deagle": "deagle",
	"mp9": "mp9", "mac10": "mac10", "p90": "p90", "nova": "nova",
	"ak47": "ak47", "m4a4": "m4a4", "m4a1s": "m4a1s", "awp": "awp",
	"knife": "knife", "knife_gold": "knife"
}

const RELOAD_TIMES := {
	"knife": 0.0, "glock": 2.0, "usp": 2.1, "p250": 2.0, "deagle": 2.2,
	"mp9": 2.2, "mac10": 2.3, "p90": 2.5, "nova": 2.8,
	"ak47": 2.4, "m4a4": 2.6, "m4a1s": 2.5, "awp": 3.1
}

const WORLD_TRANSFORMS := {
	"default": {"position": Vector3(0.0, 0.0, 0.0), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.48},
	"knife": {"position": Vector3(0.0, 0.0, -0.08), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.5},
	"knife_gold": {"position": Vector3(0.0, 0.0, -0.08), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.5},
	"awp": {"position": Vector3(0.0, 0.02, -0.12), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.58},
	"ak47": {"position": Vector3(0.0, 0.02, -0.1), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.55},
	"m4a4": {"position": Vector3(0.0, 0.02, -0.1), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.55},
	"m4a1s": {"position": Vector3(0.0, 0.02, -0.1), "rotation": Vector3(0.0, PI, 0.0), "scale": 0.55}
}

const VIEW_TRANSFORMS := {
	"default": {"offset": Vector3.ZERO, "rotation": Vector3.ZERO},
	"knife": {"offset": Vector3(0.02, -0.03, 0.08), "rotation": Vector3(0.0, -0.15, 0.0)},
	"awp": {"offset": Vector3(0.0, -0.02, -0.08), "rotation": Vector3(0.0, 0.0, 0.0)},
	"glock": {"offset": Vector3(0.0, 0.02, 0.08), "rotation": Vector3(0.0, 0.0, 0.0)},
	"usp": {"offset": Vector3(0.0, 0.02, 0.08), "rotation": Vector3(0.0, 0.0, 0.0)},
	"deagle": {"offset": Vector3(0.0, 0.02, 0.06), "rotation": Vector3(0.0, 0.0, 0.0)}
}

var fighter: PlayerController
var current_id := "knife"
var mag_ammo: Dictionary = {}
var reserve_ammo: Dictionary = {}
var owned: Array[String] = ["knife"]
var next_fire := 0.0
var reloading := false
var reloading_id := ""
var zoom_active := false
var zoom_level := 0
var recoil_shot := 0
var trigger_held := false

var viewmodel_root: Node3D
var viewmodel: Node3D
var viewmodel_viewport: SubViewport
var viewmodel_camera: Camera3D
var world_weapon: Node3D
var _kick := 0.0
var _bob := 0.0
var _inspect_t := 0.0
var _draw_t := 0.0
var _reload_t := 0.0
var _reload_duration := 1.0


func setup(fighter_ref: PlayerController) -> void:
	fighter = fighter_ref
	name = "WeaponSystem"
	if fighter.is_local:
		_setup_viewmodel()
	else:
		_rebuild_world_model()


func _setup_viewmodel() -> void:
	viewmodel_viewport = SubViewport.new()
	viewmodel_viewport.transparent_bg = true
	viewmodel_viewport.size = Vector2i(640, 360)
	viewmodel_viewport.own_world_3d = true
	viewmodel_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewmodel_viewport.msaa_3d = Viewport.MSAA_2X
	viewmodel_viewport.gui_disable_input = true
	fighter.add_child(viewmodel_viewport)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	e.ambient_light_energy = 0.6
	env.environment = e
	viewmodel_viewport.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, -0.6, 0.0)
	light.light_energy = 1.1
	viewmodel_viewport.add_child(light)
	viewmodel_camera = Camera3D.new()
	viewmodel_camera.fov = 55.0
	viewmodel_camera.near = 0.01
	viewmodel_camera.far = 10.0
	viewmodel_viewport.add_child(viewmodel_camera)
	viewmodel_camera.current = true
	viewmodel_root = Node3D.new()
	viewmodel_viewport.add_child(viewmodel_root)
	_rebuild_viewmodel()


func get_viewmodel_viewport() -> SubViewport:
	return viewmodel_viewport


func _rebuild_viewmodel() -> void:
	_rebuild_world_model()
	if viewmodel_root == null:
		return
	for child in viewmodel_root.get_children():
		child.queue_free()
	viewmodel = AssetManager.instantiate_weapon(str(MODEL_FILES.get(current_id, current_id)))
	viewmodel.scale = Vector3.ONE * 0.85
	var left := bool(SettingsManager.get_value("left_handed"))
	var view_transform: Dictionary = VIEW_TRANSFORMS.get(current_id, VIEW_TRANSFORMS["default"])
	var offset: Vector3 = view_transform["offset"]
	var view_rotation: Vector3 = view_transform["rotation"]
	viewmodel_root.position = Vector3(-0.24 if left else 0.24, -0.2, -0.5) + offset
	viewmodel_root.rotation = view_rotation
	viewmodel_root.add_child(viewmodel)
	_draw_t = 0.25


func _rebuild_world_model() -> void:
	if fighter == null or fighter.figure == null:
		return
	if world_weapon != null and is_instance_valid(world_weapon):
		world_weapon.queue_free()
	world_weapon = null
	var socket := fighter.get_weapon_socket()
	if socket == null:
		return
	world_weapon = AssetManager.instantiate_weapon(str(MODEL_FILES.get(current_id, current_id)))
	var world_transform: Dictionary = WORLD_TRANSFORMS.get(current_id, WORLD_TRANSFORMS["default"])
	world_weapon.position = world_transform["position"]
	world_weapon.rotation = world_transform["rotation"]
	world_weapon.scale = Vector3.ONE * float(world_transform["scale"])
	socket.add_child(world_weapon)
	update_world_weapon_visibility()


func update_world_weapon_visibility() -> void:
	if world_weapon != null and is_instance_valid(world_weapon):
		world_weapon.visible = not fighter.is_local or fighter.third_person


func def() -> Dictionary:
	return WEAPONS.get(current_id, WEAPONS["knife"])


func has_weapon(id: String) -> bool:
	return owned.has(id)


func give_weapon(id: String, fill_ammo: bool = true) -> void:
	if not WEAPONS.has(id):
		return
	if not owned.has(id):
		owned.append(id)
	if fill_ammo:
		mag_ammo[id] = int(WEAPONS[id]["mag"])
		reserve_ammo[id] = int(WEAPONS[id]["reserve"])
	elif not mag_ammo.has(id):
		mag_ammo[id] = 0
		reserve_ammo[id] = 0


func remove_weapon(id: String) -> void:
	if id == "knife" or id == "knife_gold":
		return
	owned.erase(id)
	if current_id == id:
		reloading = false
		zoom_active = false
		switch_to("knife")


func ammo_in_mag() -> int:
	return int(mag_ammo.get(current_id, 0))


func reserve() -> int:
	return int(reserve_ammo.get(current_id, 0))


func switch_to(id: String) -> void:
	if not owned.has(id) or id == current_id or reloading:
		return
	current_id = id
	zoom_active = false
	zoom_level = 0
	recoil_shot = 0
	_rebuild_viewmodel()
	if fighter.is_local:
		AudioEngine.play_3d(&"draw", fighter.global_position, -8.0)


func next_weapon(direction: int) -> void:
	var slots: Array = []
	for id in owned:
		slots.append(id)
	if slots.size() <= 1:
		return
	var idx := slots.find(current_id)
	idx = posmod(idx + direction, slots.size())
	switch_to(slots[idx])


func can_fire() -> bool:
	if reloading or not fighter.alive or fighter.game.state != GameEngine.GameState.LIVE:
		return false
	if current_id not in ["knife", "knife_gold"] and ammo_in_mag() <= 0:
		return false
	return fighter.game.time >= next_fire


func try_fire(aim_dir: Vector3) -> void:
	if not can_fire():
		if fighter.is_local and trigger_held and not reloading and ammo_in_mag() == 0 and current_id not in ["knife", "knife_gold"]:
			AudioEngine.play_2d(&"empty", "SFX", -6.0)
			start_reload()
		return
	var d := def()
	var interval := 60.0 / float(d["rpm"])
	next_fire = fighter.game.time + interval
	trigger_held = true
	if current_id not in ["knife", "knife_gold"]:
		mag_ammo[current_id] = ammo_in_mag() - 1
	var origin: Vector3 = fighter.get_aim_origin()
	var muzzle := origin + aim_dir * 0.4
	if not fighter.is_local:
		var muzzle_node: Node3D = null
		if world_weapon != null:
			muzzle_node = world_weapon.get_meta("muzzle", null) as Node3D
		if muzzle_node != null and is_instance_valid(muzzle_node):
			muzzle = muzzle_node.global_position
		else:
			var socket := fighter.get_weapon_socket()
			if socket != null:
				muzzle = socket.global_position
	var spread := float(d["spread"])
	if fighter.crouching:
		spread *= 0.6
	if fighter.velocity.length() > 2.0 or not fighter.is_on_floor():
		spread *= 2.2
	if zoom_active:
		spread *= 0.25
	var dir := aim_dir
	if fighter.is_local:
		dir = _apply_aim_assist(dir)
	var shot_def := d.duplicate()
	if fighter.heavy_attack and current_id in ["knife", "knife_gold"]:
		shot_def["damage"] = int(d.get("heavy_damage", d["damage"]))
	var pellets := int(d["pellets"])
	for i in pellets:
		var shot_dir := _apply_spread(dir, spread)
		fighter.fire_bullet(muzzle, shot_dir, shot_def, origin)
	AudioEngine.play_3d(d["sound"], muzzle, -4.0 if d["sound"] == &"shot_silenced" else 0.0, randf_range(0.94, 1.06))
	fighter.noise(fighter.global_position, 10.0 if d["sound"] == &"shot_silenced" else 45.0)
	var pattern: Array = d["recoil"]
	if pattern.size() > 0:
		var step: Vector2 = pattern[mini(recoil_shot, pattern.size() - 1)]
		fighter.apply_recoil(step)
		recoil_shot += 1
	_kick = 1.0


func _apply_aim_assist(dir: Vector3) -> Vector3:
	var assist := float(SettingsManager.get_value("aim_assist"))
	if assist <= 0.0:
		return dir
	var target := fighter.game.find_aim_target(fighter, dir, 120.0)
	if target == null:
		return dir
	var to_target: Vector3 = (target.get_aim_origin() - fighter.get_aim_origin()).normalized()
	var strength := clampf(assist / 100.0, 0.0, 1.0) * 0.35
	return dir.slerp(to_target, strength).normalized()


func _apply_spread(dir: Vector3, spread_degrees: float) -> Vector3:
	if spread_degrees <= 0.0:
		return dir
	var angle := deg_to_rad(spread_degrees) * sqrt(randf())
	var axis := dir.cross(Vector3.UP)
	if axis.length() < 0.01:
		axis = dir.cross(Vector3.RIGHT)
	axis = axis.normalized()
	var up := axis.cross(dir).normalized()
	return (dir + (axis * cos(randf() * TAU) + up * sin(randf() * TAU)) * tan(angle)).normalized()


func start_reload() -> void:
	if reloading or current_id in ["knife", "knife_gold"]:
		return
	var d := def()
	if ammo_in_mag() >= int(d["mag"]) or reserve() <= 0:
		return
	reloading = true
	reloading_id = current_id
	zoom_active = false
	_reload_duration = float(RELOAD_TIMES.get(current_id, 2.2))
	_reload_t = _reload_duration
	AudioEngine.play_3d(&"reload", fighter.global_position, -4.0)


func _finish_reload() -> void:
	if reloading_id == current_id:
		var need := int(def()["mag"]) - ammo_in_mag()
		var loaded := mini(need, reserve())
		mag_ammo[current_id] = ammo_in_mag() + loaded
		reserve_ammo[current_id] = reserve() - loaded
	else:
		mag_ammo[reloading_id] = int(WEAPONS[reloading_id]["mag"])
		reserve_ammo[reloading_id] = 0
	reloading = false


func toggle_zoom() -> void:
	var d := def()
	if float(d["zoom"]) <= 0.0:
		return
	if not zoom_active:
		zoom_active = true
		zoom_level = 0
	else:
		zoom_level += 1
		var levels: Array = d.get("zoom_levels", [float(d["zoom"])])
		if zoom_level >= levels.size():
			zoom_active = false
			zoom_level = 0
	if zoom_active:
		AudioEngine.play_3d(&"zoom", fighter.global_position, -6.0)


func current_zoom() -> float:
	if not zoom_active:
		return 1.0
	var d := def()
	var levels: Array = d.get("zoom_levels", [float(d["zoom"])])
	return float(levels[clampi(zoom_level, 0, levels.size() - 1)])


func inspect() -> void:
	_inspect_t = 1.6


func drop_current() -> void:
	if current_id == "knife" or current_id == "knife_gold":
		return
	var id := current_id
	fighter.game.spawn_pickup(fighter.global_position + Vector3(0.0, 0.3, 0.0), id, mag_ammo.get(id, 0), reserve_ammo.get(id, 0), fighter)
	remove_weapon(id)


func _process(delta: float) -> void:
	if reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_finish_reload()
	if _kick > 0.0:
		_kick = maxf(_kick - delta * 6.0, 0.0)
	if _inspect_t > 0.0:
		_inspect_t = maxf(_inspect_t - delta, 0.0)
	if _draw_t > 0.0:
		_draw_t = maxf(_draw_t - delta, 0.0)
	if fighter.is_local and fighter.camera != null:
		fighter.camera.fov = float(SettingsManager.get_value("fov")) / current_zoom()
	update_world_weapon_visibility()
	if viewmodel_root == null or not fighter.is_local:
		return
	_bob += delta * (2.0 + fighter.velocity.length() * 1.4)
	var move_amount := clampf(fighter.velocity.length() / 6.0, 0.0, 1.0)
	var left := bool(SettingsManager.get_value("left_handed"))
	var base_x := -0.24 if left else 0.24
	var view_transform: Dictionary = VIEW_TRANSFORMS.get(current_id, VIEW_TRANSFORMS["default"])
	var view_offset: Vector3 = view_transform["offset"]
	var base_position: Vector3 = Vector3(base_x, -0.2, -0.5) + view_offset
	var base_rotation: Vector3 = view_transform["rotation"]
	var bob_pos := Vector3(sin(_bob) * 0.012 * move_amount, absf(cos(_bob)) * 0.012 * move_amount, 0.0)
	var kick_pos := Vector3(0.0, 0.0, _kick * 0.07)
	var reload_pos := Vector3.ZERO
	var reload_rot := Vector3.ZERO
	if reloading:
		var phase := 1.0 - _reload_t / _reload_duration
		reload_pos = Vector3(0.0, -sin(phase * PI) * 0.12, sin(phase * PI) * 0.05)
		reload_rot = Vector3(sin(phase * PI) * 0.5, 0.0, sin(phase * PI) * 0.7)
	var inspect_rot := Vector3.ZERO
	if _inspect_t > 0.0:
		var phase := 1.0 - _inspect_t / 1.6
		inspect_rot = Vector3(sin(phase * PI) * 0.4, sin(phase * PI * 2.0) * 0.8, sin(phase * PI) * 0.3)
	var draw_offset := _draw_t * 0.6
	viewmodel_root.position = base_position + Vector3(0.0, -draw_offset, 0.0) + bob_pos + kick_pos + reload_pos
	viewmodel_root.rotation = base_rotation + reload_rot + inspect_rot + Vector3(_kick * 0.12, 0.0, 0.0)
	viewmodel_root.visible = not zoom_active

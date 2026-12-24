class_name GrenadeSystem
extends Node
## Throwable grenades with bouncing physics and four field effects:
## smoke (blocks bot vision), flashbang, HE explosion and burning molotov.

var game: GameEngine
var active: Array = []
var fields: Array = []


func setup(game_ref: GameEngine) -> void:
	game = game_ref
	name = "GrenadeSystem"


func grenade_count() -> int:
	return active.size() + fields.size()


func throw_grenade(fighter: PlayerController, kind: String) -> void:
	if int(fighter.grenades.get(kind, 0)) <= 0 or not fighter.alive:
		return
	fighter.grenades[kind] = int(fighter.grenades[kind]) - 1
	var body := RigidBody3D.new()
	body.mass = 0.3
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = 0.45
	body.physics_material_override.friction = 0.6
	body.collision_layer = PhysicsHelper.LAYER_WORLD
	body.collision_mask = PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE
	body.continuous_cd = 2
	var model := AssetManager.instantiate_grenade(kind)
	body.add_child(model)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.07
	shape.shape = sphere
	body.add_child(shape)
	var origin: Vector3 = fighter.get_aim_origin()
	var dir: Vector3 = fighter.get_aim_dir()
	body.global_position = origin + dir * 0.5
	body.linear_velocity = dir * 14.0 + Vector3(0.0, 4.0, 0.0) + fighter.velocity * 0.5
	body.angular_velocity = Vector3(randf(), randf(), randf()) * 6.0
	game.add_child(body)
	var entry := {"body": body, "kind": kind, "fuse": 1.8 if kind != "fire" else 3.0, "thrower": fighter, "last_bounce": -1.0}
	active.append(entry)
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.body_entered.connect(_on_grenade_contact.bind(entry))


func _on_grenade_contact(_body: Node, entry: Dictionary) -> void:
	if not active.has(entry):
		return
	if entry["kind"] == "fire":
		entry["fuse"] = minf(float(entry["fuse"]), 0.05)
	elif game.time - float(entry["last_bounce"]) > 0.08:
		entry["last_bounce"] = game.time
		var body := entry["body"] as RigidBody3D
		if is_instance_valid(body):
			AudioEngine.play_3d(&"grenade_bounce", body.global_position, -10.0)


func _process(delta: float) -> void:
	for entry in active.duplicate():
		entry["fuse"] = float(entry["fuse"]) - delta
		var body := entry["body"] as RigidBody3D
		if not is_instance_valid(body):
			active.erase(entry)
			continue
		if float(entry["fuse"]) <= 0.0 or body.global_position.y < -10.0:
			active.erase(entry)
			var pos := body.global_position
			body.queue_free()
			explode(entry["kind"], pos, entry["thrower"])
	for field in fields.duplicate():
		field["timer"] = float(field["timer"]) - delta
		if float(field["timer"]) <= 0.0:
			_free_field(field)
			fields.erase(field)
			continue
		if field["kind"] == "fire":
			field["tick"] = float(field["tick"]) - delta
			if float(field["tick"]) <= 0.0:
				field["tick"] = 0.5
				_fire_tick(field)


func _fire_tick(field: Dictionary) -> void:
	var pos: Vector3 = field["pos"]
	for f in game.fighters:
		var fighter := f as PlayerController
		if not fighter.alive:
			continue
		if fighter.global_position.distance_to(pos) < 2.6:
			game.apply_damage(fighter, 12, "body", field["thrower"], "fire", false)


func explode(kind: String, pos: Vector3, thrower: PlayerController) -> void:
	AudioEngine.play_3d(&"explode" if kind == "he" else (&"smoke_hiss" if kind == "smoke" else (&"flash_ring" if kind == "flash" else &"fire_loop")), pos)
	match kind:
		"he":
			_explode_he(pos, thrower)
		"flash":
			_explode_flash(pos, thrower)
		"smoke":
			_make_smoke(pos)
		"fire":
			_make_fire(pos, thrower)


func _explode_he(pos: Vector3, thrower: PlayerController) -> void:
	_spawn_burst(pos, Color(1.0, 0.6, 0.2), 40)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.light_energy = 8.0
	light.omni_range = 12.0
	light.position = pos
	game.add_child(light)
	var tween := game.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.4)
	tween.tween_callback(light.queue_free)
	var space := game.get_world_3d().direct_space_state
	for f in game.fighters:
		var fighter := f as PlayerController
		if not fighter.alive:
			continue
		var to_target: Vector3 = fighter.get_center() - pos
		var dist := to_target.length()
		if dist > 9.0:
			continue
		var hit := PhysicsHelper.ray(space, pos + Vector3(0.0, 0.3, 0.0), fighter.get_center(), PhysicsHelper.LAYER_WORLD)
		if not hit.is_empty():
			continue
		var dmg := int(180.0 * (1.0 - dist / 9.0))
		game.apply_damage(fighter, dmg, "body", thrower, "he", false)
	if game.local_player != null and is_instance_valid(game.local_player):
		var ld: float = game.local_player.global_position.distance_to(pos)
		if ld < 15.0:
			game.hud.shake_camera(clampf(1.0 - ld / 15.0, 0.0, 1.0))


func _explode_flash(pos: Vector3, thrower: PlayerController) -> void:
	_spawn_burst(pos, Color(1.0, 1.0, 0.9), 24)
	var space := game.get_world_3d().direct_space_state
	for f in game.fighters:
		var fighter := f as PlayerController
		if not fighter.alive:
			continue
		var to_fighter: Vector3 = fighter.get_center() - pos
		var dist := to_fighter.length()
		if dist > 18.0:
			continue
		var hit := PhysicsHelper.ray(space, pos, fighter.get_center(), PhysicsHelper.LAYER_WORLD)
		if not hit.is_empty():
			continue
		var view_dir: Vector3 = -fighter.get_aim_dir()
		var facing := clampf(view_dir.dot(to_fighter.normalized()) * 0.5 + 0.5, 0.0, 1.0)
		var duration := clampf((1.0 - dist / 18.0) * facing * 6.0, 0.0, 6.0)
		if duration <= 0.2:
			continue
		if fighter.is_local:
			game.hud.flash_screen(duration)
		else:
			fighter.apply_blind(duration)


func _make_smoke(pos: Vector3) -> void:
	for field in fields.duplicate():
		if field["kind"] == "fire" and (field["pos"] as Vector3).distance_to(pos) < 4.0:
			_free_field(field)
			fields.erase(field)
	var area := Area3D.new()
	area.position = pos + Vector3(0.0, 2.0, 0.0)
	area.collision_layer = PhysicsHelper.LAYER_SMOKE
	area.collision_mask = 0
	area.monitoring = false
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 3.0
	cs.height = 4.5
	shape.shape = cs
	area.add_child(shape)
	game.add_child(area)
	var particles := _make_particles(Color(0.72, 0.72, 0.72, 0.55), 48, 8.0, Vector3(0.0, 0.6, 0.0), 1.5, 3.0, 2.5)
	particles.position = Vector3(0.0, -1.0, 0.0)
	area.add_child(particles)
	fields.append({"kind": "smoke", "pos": pos, "timer": 15.0, "area": area})


func _make_fire(pos: Vector3, thrower: PlayerController) -> void:
	var ground := pos
	var space := game.get_world_3d().direct_space_state
	var hit := PhysicsHelper.ray(space, pos + Vector3(0.0, 1.0, 0.0), pos + Vector3(0.0, -3.0, 0.0), PhysicsHelper.LAYER_WORLD)
	if not hit.is_empty():
		ground = hit["position"]
	var area := Area3D.new()
	area.position = ground + Vector3(0.0, 0.5, 0.0)
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	game.add_child(area)
	var particles := _make_particles(Color(1.0, 0.45, 0.1, 0.9), 36, 1.2, Vector3(0.0, 3.0, 0.0), 2.0, 4.0, 1.2)
	area.add_child(particles)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 3.0
	light.omni_range = 7.0
	area.add_child(light)
	fields.append({"kind": "fire", "pos": ground, "timer": 7.0, "tick": 0.0, "area": area, "thrower": thrower})


func _make_particles(color: Color, amount: int, lifetime: float, gravity: Vector3, vel_min: float, vel_max: float, scale_max: float) -> CPUParticles3D:
	var quality := int(SettingsManager.get_value("particles"))
	var p := CPUParticles3D.new()
	p.amount = int(amount * (0.5 + quality * 0.5))
	p.lifetime = lifetime
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 180.0
	p.gravity = gravity
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.scale_amount_min = 0.4
	p.scale_amount_max = scale_max
	p.color = color
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.material = mat
	p.mesh = sm
	p.emitting = true
	return p


func _spawn_burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := _make_particles(color, amount, 0.6, Vector3(0.0, -9.8, 0.0), 5.0, 11.0, 0.5)
	p.one_shot = true
	p.explosiveness = 1.0
	p.position = pos
	game.add_child(p)
	p.emitting = true
	var tween := game.create_tween()
	tween.tween_interval(1.2)
	tween.tween_callback(p.queue_free)


func _free_field(field: Dictionary) -> void:
	var area := field["area"] as Node
	if is_instance_valid(area):
		area.queue_free()


func clear_all() -> void:
	for entry in active:
		var body := entry["body"] as Node
		if is_instance_valid(body):
			body.queue_free()
	active.clear()
	for field in fields:
		_free_field(field)
	fields.clear()

class_name PlayerController
extends CharacterBody3D
## Character body shared by the local player and BotAI. Owns the external chess
## model, zoned hitboxes, camera, inventory and ballistic damage entry points.

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.15
const GRAVITY := 19.6

var game: GameEngine
var is_local := false
var team := 0
var figure_kind := "pawn"
var display_name := "Игрок"
var alive := true
var health := 100
var armor := 0
var has_helmet := false
var has_defuse_kit := false
var grenades: Dictionary = {"smoke": 0, "flash": 0, "he": 0, "fire": 0}
var current_grenade := "smoke"
var weapons: WeaponSystem
var figure: Node3D
var visual: Node3D
var camera: Camera3D
var spring_arm: SpringArm3D
var hitboxes: Dictionary = {}
var kills := 0
var deaths := 0
var assists := 0
var score := 0
var blind_timer := 0.0
var crouching := false
var walking := false
var third_person := false
var yaw := 0.0
var pitch := 0.0
var move_input := Vector2.ZERO
var look_input := Vector2.ZERO
var fire_held := false
var fire_pressed := false
var jump_requested := false
var crouch_requested := false
var walk_requested := false
var interaction_held := false
var interaction_pressed := false
var touch_interaction_held := false
var touch_crouch_held := false
var touch_walk_held := false
var _aimbot_next := 0.0
var heavy_attack := false
var _trigger_was_held := false
var _step_timer := 0.0
var _step_cooldown := 0.0
var _float_time := 0.0
var _crouch_amount := 0.0
var _death_effect_done := false
var _last_surface := "stone"
var _capsule_shape: CapsuleShape3D
var _collision_shape: CollisionShape3D


func setup(game_ref: GameEngine, team_ref: int, local_ref: bool, kind_ref: String, name_ref: String, spawn_position: Vector3) -> void:
	game = game_ref
	team = team_ref
	is_local = local_ref
	figure_kind = kind_ref
	display_name = name_ref
	global_position = spawn_position
	name = "Fighter_" + name_ref
	collision_layer = PhysicsHelper.LAYER_PLAYER
	collision_mask = PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	_collision_shape = CollisionShape3D.new()
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = 0.34
	_capsule_shape.height = STAND_HEIGHT
	_collision_shape.shape = _capsule_shape
	_collision_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(_collision_shape)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	figure = AssetManager.instantiate_figure(figure_kind, team)
	visual.add_child(figure)
	_create_hitboxes()
	_create_camera()
	weapons = WeaponSystem.new()
	add_child(weapons)
	weapons.setup(self)
	weapons.give_weapon("knife")
	if is_local:
		third_person = int(SettingsManager.get_value("default_view")) == 1
		_apply_camera_mode()


func _create_hitboxes() -> void:
	_add_hitbox("head", Vector3(0.0, 1.62, 0.0), Vector3(0.42, 0.34, 0.42))
	_add_hitbox("body", Vector3(0.0, 1.0, 0.0), Vector3(0.62, 0.72, 0.42))
	_add_hitbox("legs", Vector3(0.0, 0.35, 0.0), Vector3(0.5, 0.55, 0.4))


func _add_hitbox(zone: String, offset: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Hitbox_" + zone
	area.position = offset
	area.collision_layer = PhysicsHelper.LAYER_HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("fighter", self)
	area.set_meta("zone", zone)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	add_child(area)
	hitboxes[zone] = area


func _create_camera() -> void:
	spring_arm = SpringArm3D.new()
	spring_arm.name = "CameraSpring"
	spring_arm.position = Vector3(0.0, 1.5, 0.0)
	spring_arm.spring_length = 3.5
	spring_arm.margin = 0.15
	add_child(spring_arm)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = float(SettingsManager.get_value("fov"))
	camera.far = float(SettingsManager.get_value("draw_distance"))
	camera.near = 0.05
	spring_arm.add_child(camera)
	camera.current = is_local
	if is_local:
		camera.make_current()


func _apply_camera_mode() -> void:
	if spring_arm == null or camera == null:
		return
	spring_arm.spring_length = 3.5 if third_person else 0.0
	spring_arm.position.y = 1.5 if third_person else 1.62
	camera.position = Vector3.ZERO if third_person else Vector3(0.0, 0.0, -0.05)
	if weapons != null:
		weapons.update_world_weapon_visibility()


func switch_camera() -> void:
	third_person = not third_person
	_apply_camera_mode()


func get_aim_origin() -> Vector3:
	if is_local and camera != null and camera.is_inside_tree():
		return camera.global_position
	return global_position + Vector3(0.0, 1.55 - _crouch_amount * 0.45, 0.0)


func get_aim_dir() -> Vector3:
	if is_local and camera != null and camera.is_inside_tree():
		return -camera.global_transform.basis.z
	return Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD


func get_center() -> Vector3:
	return global_position + Vector3(0.0, 1.0 - _crouch_amount * 0.35, 0.0)


func get_weapon_socket() -> Node3D:
	if figure == null:
		return null
	return figure.find_child("WeaponSocket", true, false) as Node3D


func add_look_delta(delta: Vector2) -> void:
	if not is_local or not alive:
		return
	var sensitivity := float(SettingsManager.get_value("sens_x")) * 0.0022
	var sensitivity_y := float(SettingsManager.get_value("sens_y")) * 0.0022
	if weapons != null and weapons.zoom_active:
		sensitivity *= float(SettingsManager.get_value("zoom_sens"))
		sensitivity_y *= float(SettingsManager.get_value("zoom_sens"))
	yaw -= delta.x * sensitivity
	pitch -= delta.y * sensitivity_y * (-1.0 if bool(SettingsManager.get_value("invert_y")) else 1.0)
	pitch = clampf(pitch, -1.45, 1.45)


func apply_recoil(recoil: Vector2) -> void:
	yaw -= recoil.x * 0.012
	pitch -= recoil.y * 0.012
	pitch = clampf(pitch, -1.45, 1.45)


func apply_blind(duration: float) -> void:
	blind_timer = maxf(blind_timer, duration)


func toggle_crouch() -> void:
	crouch_requested = not crouch_requested


func noise(_pos: Vector3, radius: float) -> void:
	if game != null:
		game.noise(global_position, radius, self)


func fire_bullet(origin: Vector3, direction: Vector3, weapon_def: Dictionary, _aim_origin: Vector3) -> void:
	var dir := direction.normalized()
	var space := get_world_3d().direct_space_state
	var max_distance := float(weapon_def.get("range", 100.0))
	var trace := PhysicsHelper.shot_trace(space, origin, origin + dir * max_distance, int(weapon_def.get("penetration", 0)))
	var trace_end: Vector3 = trace["end"]
	var query := PhysicsRayQueryParameters3D.create(origin, trace_end, PhysicsHelper.LAYER_HITBOX)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var excluded: Array[RID] = [get_rid()]
	for area in hitboxes.values():
		excluded.append((area as Area3D).get_rid())
	query.exclude = excluded
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var area := hit.get("collider") as Area3D
		if area != null and area.has_meta("fighter"):
			var target := area.get_meta("fighter") as PlayerController
			var zone := str(area.get_meta("zone", "body"))
			if target != null and target != self and target.alive:
				var friendly := target.team == team
				if not friendly or bool(SettingsManager.get_value("friendly_fire")):
					var zone_mult := 1.0
					var headshot := zone == "head"
					if headshot:
						zone_mult = 4.0
					elif zone == "legs":
						zone_mult = 0.75
					var damage := int(float(weapon_def.get("damage", 10)) * zone_mult * float(trace["damage_mult"]))
					game.apply_damage(target, damage, zone, self, str(weapon_def.get("name", "weapon")), headshot)
					AudioEngine.play_3d(&"headshot" if headshot else &"hit", target.get_center(), -3.0)
					if is_local and game.hud != null:
						game.hud.show_hitmarker(headshot)
	if game != null:
		game.spawn_tracer(origin, trace_end)
		if trace["hit"] and trace_end.distance_to(origin) > 0.2:
			game.spawn_impact(trace_end, trace["normal"], trace["surface"])


func receive_damage(amount: int, attacker: PlayerController, zone: String) -> void:
	if not alive or amount <= 0:
		return
	var incoming := amount
	if armor > 0:
		var absorbed := mini(armor, int(incoming * 0.5))
		armor -= absorbed
		incoming -= absorbed
	if zone == "head" and has_helmet:
		incoming = int(incoming * 0.75)
	health = maxi(health - incoming, 0)
	if is_local and game.hud != null and attacker != null:
		game.hud.show_damage_direction(attacker.global_position - global_position)
	if health <= 0:
		die(attacker)


func die(killer: PlayerController) -> void:
	if not alive:
		return
	alive = false
	deaths += 1
	collision_layer = 0
	collision_mask = 0
	fire_held = false
	if visual != null:
		visual.visible = false
	for area in hitboxes.values():
		(area as Area3D).collision_layer = 0
	if weapons != null:
		weapons.drop_current()
	if game != null:
		game.on_fighter_died(self, killer)


func grenade_count() -> int:
	var total := 0
	for value in grenades.values():
		total += int(value)
	return total


func throw_selected_grenade() -> void:
	if weapons == null or not alive:
		return
	game.grenades.throw_grenade(self, current_grenade)


func cycle_grenade(direction: int) -> void:
	var keys: Array = grenades.keys()
	var index := keys.find(current_grenade)
	for i in keys.size():
		index = posmod(index + direction, keys.size())
		if int(grenades[keys[index]]) > 0:
			current_grenade = keys[index]
			return


func drop_weapon() -> void:
	if weapons != null:
		weapons.drop_current()


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	if blind_timer > 0.0:
		blind_timer = maxf(blind_timer - delta, 0.0)
	if game.state != GameEngine.GameState.LIVE:
		velocity = Vector3.ZERO
		interaction_pressed = false
		fire_pressed = false
		return
	if is_local:
		_read_local_input()
	var direction := Vector3.ZERO
	if move_input.length() > 0.05:
		direction = (transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()
	walking = walk_requested or touch_walk_held or (is_local and Input.is_action_pressed("walk"))
	crouching = crouch_requested or touch_crouch_held
	var speed := 5.6
	if walking:
		speed = 2.4
	if crouching:
		speed = 2.8
	if weapons != null and weapons.current_id in ["knife", "knife_gold"]:
		speed *= float(weapons.def().get("speed_mult", 1.0))
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5
	if jump_requested and is_on_floor():
		velocity.y = 6.2
		AudioEngine.play_3d(&"step_stone", global_position, -18.0)
	jump_requested = false
	_try_step_up(delta)
	move_and_slide()
	_update_crouch(delta)
	_update_footsteps(delta, direction)
	_update_weapon_fire()
	_update_visual(delta)
	interaction_pressed = false


func _try_step_up(delta: float) -> void:
	_step_cooldown = maxf(_step_cooldown - delta, 0.0)
	if _step_cooldown > 0.0 or not is_on_floor() or move_input.length() < 0.1:
		return
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.001 or not test_move(global_transform, motion):
		return
	var probe := motion.normalized() * 0.45
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.58, 0.0) + probe,
		global_position + Vector3(0.0, -0.08, 0.0) + probe,
		PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE,
		[get_rid()]
	)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var floor_y := (hit["position"] as Vector3).y
	var rise := floor_y - global_position.y
	if rise <= 0.06 or rise > 0.48:
		return
	var raised := global_transform
	raised.origin.y = floor_y + 0.025
	if test_move(raised, motion):
		return
	global_position.y = raised.origin.y
	velocity.y = 0.0
	_step_cooldown = 0.12


func _read_local_input() -> void:
	var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	move_input = (keyboard + move_input).limit_length(1.0)
	if Input.is_action_just_pressed("jump"):
		jump_requested = true
	var crouch_toggle := bool(SettingsManager.get_value("crouch_toggle"))
	if Input.is_action_just_pressed("crouch"):
		if crouch_toggle:
			toggle_crouch()
		else:
			crouch_requested = true
	elif not crouch_toggle:
		crouch_requested = Input.is_action_pressed("crouch")
	if touch_crouch_held:
		crouch_requested = true
	walk_requested = Input.is_action_pressed("walk") or touch_walk_held
	if Input.is_action_just_pressed("reload") and weapons != null:
		weapons.start_reload()
	if Input.is_action_just_pressed("zoom") and weapons != null:
		weapons.toggle_zoom()
	if Input.is_action_just_pressed("inspect") and weapons != null:
		weapons.inspect()
	if Input.is_action_just_pressed("camera"):
		switch_camera()
	if Input.is_action_just_pressed("grenade"):
		throw_selected_grenade()
	if Input.is_action_just_pressed("drop"):
		drop_weapon()
	if Input.is_action_just_pressed("interact"):
		interaction_pressed = true
	interaction_held = Input.is_action_pressed("interact") or touch_interaction_held
	if Input.is_action_just_pressed("next_weapon"):
		weapons.next_weapon(1)
	if Input.is_action_just_pressed("previous_weapon"):
		weapons.next_weapon(-1)
	if Input.is_action_pressed("fire"):
		fire_held = true
	elif not _touch_fire_held():
		fire_held = false


func _touch_fire_held() -> bool:
	return fire_held and not Input.is_action_pressed("fire")


func _update_weapon_fire() -> void:
	if weapons == null:
		return
	if is_local and bool(SettingsManager.get_value("aimbot")) and not fire_held and game.time >= _aimbot_next:
		var assisted_target := game.find_aim_target(self, get_aim_dir(), 100.0)
		if assisted_target != null:
			_aimbot_next = game.time + float(SettingsManager.get_value("aimbot_delay")) / 1000.0
			weapons.try_fire(get_aim_dir())
	var automatic := bool(weapons.def().get("automatic", false))
	if fire_held and (automatic or fire_pressed or not _trigger_was_held):
		weapons.try_fire(get_aim_dir())
		heavy_attack = false
	_trigger_was_held = fire_held
	fire_pressed = false


func _update_crouch(delta: float) -> void:
	var target := 1.0 if crouching else 0.0
	_crouch_amount = move_toward(_crouch_amount, target, delta * 5.0)
	var height := lerpf(STAND_HEIGHT, CROUCH_HEIGHT, _crouch_amount)
	_capsule_shape.height = height
	_collision_shape.position.y = height * 0.5
	if hitboxes.has("head"):
		(hitboxes["head"] as Area3D).position.y = 1.62 - _crouch_amount * 0.45
	if hitboxes.has("body"):
		(hitboxes["body"] as Area3D).position.y = 1.0 - _crouch_amount * 0.25
	if spring_arm != null:
		spring_arm.position.y = (1.5 if third_person else 1.62) - _crouch_amount * 0.45


func _update_footsteps(delta: float, direction: Vector3) -> void:
	if direction.length() < 0.1 or not is_on_floor() or walking:
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.42 if not crouching else 0.65
		var surface := "stone"
		if is_on_floor() and get_last_slide_collision() != null:
			surface = PhysicsHelper.surface_of(get_last_slide_collision().get_collider())
		_last_surface = surface
		AudioEngine.play_3d(StringName("step_" + surface), global_position, -14.0 if crouching else -8.0)


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	_float_time += delta
	visual.position.y = sin(_float_time * 2.2) * 0.045
	var target_roll := clampf(-velocity.x * 0.012, -0.12, 0.12)
	var target_pitch := clampf(velocity.z * 0.008, -0.08, 0.08)
	visual.rotation.z = lerp_angle(visual.rotation.z, target_roll, delta * 5.0)
	visual.rotation.x = lerp_angle(visual.rotation.x, target_pitch, delta * 5.0)
	rotation.y = yaw
	if spring_arm != null:
		spring_arm.rotation.x = pitch


func _process(delta: float) -> void:
	if not is_local or camera == null:
		return
	if bool(SettingsManager.get_value("gyro")):
		var gyro := Input.get_gyroscope()
		if gyro.length() > 0.05:
			add_look_delta(Vector2(gyro.y, gyro.x) * delta * 24.0)
	if blind_timer > 0.0 and game.hud != null:
		game.hud.set_blind_overlay(clampf(blind_timer / 3.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or not alive:
		return
	if event is InputEventMouseMotion:
		add_look_delta((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			fire_held = mouse.pressed
			fire_pressed = mouse.pressed
	elif event is InputEventKey and not event.pressed:
		var released_key := event as InputEventKey
		if released_key.physical_keycode == KEY_H:
			heavy_attack = false
			fire_held = false
		elif released_key.physical_keycode == KEY_TAB and game.hud != null:
			game.hud.toggle_scoreboard(false)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.physical_keycode:
			KEY_1:
				_select_slot(1)
			KEY_2:
				_select_slot(2)
			KEY_3:
				_select_slot(3)
			KEY_4:
				cycle_grenade(1)
			KEY_5:
				weapons.switch_to("knife")
			KEY_H:
				heavy_attack = true
				fire_pressed = true
				fire_held = true
			KEY_B:
				if game.hud != null:
					game.hud.toggle_buy_menu()
			KEY_ESCAPE:
				if game.hud != null:
					game.hud.toggle_pause()


func _input(event: InputEvent) -> void:
	if is_local and event is InputEventKey and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_TAB and game.hud != null:
			game.hud.toggle_scoreboard(event.pressed)


func _select_slot(slot: int) -> void:
	if weapons == null:
		return
	for id in weapons.owned:
		if int(WeaponSystem.WEAPONS[id]["slot"]) == slot:
			weapons.switch_to(id)
			return

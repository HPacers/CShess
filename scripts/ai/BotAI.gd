class_name BotAI
extends PlayerController
## Bot controller. Uses the map AStar graph, raycast perception with smoke
## occlusion, burst fire, hearing, blindness and bomb-site objectives.

var difficulty := 1
var target: PlayerController
var objective := "mid"
var objective_position := Vector3.ZERO
var path := PackedVector3Array()
var path_index := 0
var think_timer := 0.0
var path_timer := 0.0
var reaction_timer := 0.0
var burst_time := 0.0
var burst_cooldown := 0.0
var strafe_direction := 1.0
var strafe_timer := 0.0
var investigate_position := Vector3.ZERO
var investigate_timer := 0.0
var hold_position := Vector3.ZERO
var radio_mode := "advance"
var callout_cooldown := 0.0
var _last_seen_position := Vector3.ZERO
var _has_target_memory := false


func configure_ai(level: int) -> void:
	difficulty = clampi(level, 0, 3)
	think_timer = randf_range(0.0, 0.25)
	path_timer = 0.0
	reaction_timer = randf_range(0.1, 0.5)
	burst_cooldown = randf_range(0.1, 0.5)
	if not weapons.has_weapon("p250") and not weapons.has_weapon("glock") and not weapons.has_weapon("usp"):
		var initial_weapon := "glock" if team == 0 else "p250"
		weapons.give_weapon(initial_weapon)
		weapons.switch_to(initial_weapon)


func buy_round_loadout() -> void:
	if game == null or game.economy == null:
		return
	var preferred := "ak47" if team == 0 else "m4a4"
	var secondary := "mp9" if team == 0 else "mac10"
	if game.economy.can_buy(self, preferred):
		game.economy.buy(self, preferred)
	elif game.economy.can_buy(self, secondary):
		game.economy.buy(self, secondary)
	if game.economy.can_buy(self, "vest_helm"):
		game.economy.buy(self, "vest_helm")
	elif game.economy.can_buy(self, "vest"):
		game.economy.buy(self, "vest")
	for grenade in ["smoke", "flash", "he"]:
		if grenade_count() < 3 and game.economy.can_buy(self, grenade):
			game.economy.buy(self, grenade)


func set_objective(point_name: String) -> void:
	objective = point_name
	radio_mode = "advance"
	path_timer = 0.0
	match point_name:
		"A", "a":
			objective_position = _site_position("A")
		"B", "b":
			objective_position = _site_position("B")
		"mid", "M":
			objective_position = _callout_position("D4")
		"bomb":
			objective_position = game.planted_bomb.global_position if game.planted_bomb != null else _site_position("A")
		_:
			objective_position = _callout_position(point_name)


func _site_position(site: String) -> Vector3:
	if game.map_builder != null and game.map_builder.sites.has(site):
		return (game.map_builder.sites[site]["pos"] as Vector3) + Vector3(0.0, 0.1, 0.0)
	return Vector3.ZERO


func _callout_position(callout_name: String) -> Vector3:
	if game.map_builder != null:
		for callout in game.map_builder.callouts:
			if str(callout["name"]).begins_with(callout_name):
				return callout["pos"] as Vector3
	return Vector3.ZERO


func receive_radio(command: String) -> void:
	radio_mode = command
	match command:
		"A", "B":
			set_objective(command)
		"hold":
			hold_position = global_position
			radio_mode = "hold"
		"follow":
			radio_mode = "follow"
			path_timer = 0.0
		"help":
			investigate_position = game.local_player.global_position if game.local_player != null else global_position
			investigate_timer = 8.0
	callout_cooldown = 0.0


func hear_noise(position: Vector3, radius: float) -> void:
	if not alive or global_position.distance_to(position) > radius:
		return
	investigate_position = position
	investigate_timer = 4.0
	if target == null:
		path_timer = 0.0


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	if game.state != GameEngine.GameState.LIVE:
		super._physics_process(delta)
		return
	think_timer -= delta
	path_timer -= delta
	reaction_timer -= delta
	burst_cooldown -= delta
	callout_cooldown -= delta
	strafe_timer -= delta
	investigate_timer -= delta
	if think_timer <= 0.0:
		think_timer = lerpf(0.35, 0.12, float(difficulty) / 3.0)
		_think()
	if blind_timer > 0.0:
		move_input = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		fire_held = false
		yaw += randf_range(-2.0, 2.0) * delta
		super._physics_process(delta)
		return
	_update_aim(delta)
	_update_movement(delta)
	_update_shooting(delta)
	_update_bomb_behavior()
	super._physics_process(delta)


func _think() -> void:
	var previous_target := target
	target = _find_visible_enemy()
	if target != null:
		_last_seen_position = target.global_position
		_has_target_memory = true
		if target != previous_target:
			reaction_timer = lerpf(0.55, 0.08, float(difficulty) / 3.0) + randf_range(0.0, 0.18)
		if callout_cooldown <= 0.0 and randf() < 0.22:
			callout_cooldown = randf_range(5.0, 10.0)
			game.bot_callout(self, _spotting_line())
	elif _has_target_memory and global_position.distance_to(_last_seen_position) > 3.0:
		investigate_position = _last_seen_position
		investigate_timer = 3.0
	if health < 35 and target != null:
		radio_mode = "retreat"
	elif radio_mode == "retreat" and health > 65:
		radio_mode = "advance"


func _find_visible_enemy() -> PlayerController:
	var best: PlayerController = null
	var best_distance := 1e20
	var eye := global_position + Vector3(0.0, 1.55, 0.0)
	var space := get_world_3d().direct_space_state
	for candidate in game.fighters:
		var enemy := candidate as PlayerController
		if enemy == null or enemy == self or not enemy.alive or enemy.team == team:
			continue
		var to_enemy: Vector3 = enemy.get_center() - eye
		var distance := to_enemy.length()
		var view_range: float = [24.0, 34.0, 46.0, 60.0][difficulty]
		if distance > view_range or distance >= best_distance:
			continue
		var forward := Basis.from_euler(Vector3(0.0, yaw, 0.0)) * Vector3.FORWARD
		if forward.dot(to_enemy.normalized()) < lerpf(-0.2, 0.35, float(difficulty) / 3.0):
			continue
		var hit := PhysicsHelper.ray(space, eye, enemy.get_center(), PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE)
		if not hit.is_empty():
			continue
		if PhysicsHelper.smoke_between(space, eye, enemy.get_center()):
			continue
		best = enemy
		best_distance = distance
	return best


func _update_aim(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var to_target: Vector3 = target.get_center() - get_aim_origin()
	var horizontal := Vector2(to_target.x, to_target.z).length()
	var desired_yaw := atan2(-to_target.x, -to_target.z)
	var desired_pitch := atan2(to_target.y, horizontal)
	var error := lerpf(0.22, 0.015, float(difficulty) / 3.0)
	desired_yaw += randf_range(-error, error)
	desired_pitch += randf_range(-error, error) * 0.5
	var turn_speed := lerpf(3.0, 10.0, float(difficulty) / 3.0)
	yaw = lerp_angle(yaw, desired_yaw, clampf(delta * turn_speed, 0.0, 1.0))
	pitch = lerpf(pitch, desired_pitch, clampf(delta * turn_speed, 0.0, 1.0))


func _update_movement(delta: float) -> void:
	if radio_mode == "hold" and hold_position != Vector3.ZERO:
		objective_position = hold_position
	if radio_mode == "follow" and game.local_player != null and is_instance_valid(game.local_player):
		objective_position = game.local_player.global_position
	if game.planted_bomb != null:
		if team == 1:
			objective_position = game.planted_bomb.global_position
		elif bomb_carrier_is_self():
			objective_position = _site_position("A") if objective != "B" else _site_position("B")
	if investigate_timer > 0.0 and target == null:
		objective_position = investigate_position
	if target != null and global_position.distance_to(target.global_position) < 18.0:
		if strafe_timer <= 0.0:
			strafe_timer = randf_range(0.5, 1.4)
			strafe_direction *= -1.0
		var to_target := (target.global_position - global_position).normalized()
		var side := Vector3(-to_target.z, 0.0, to_target.x) * strafe_direction
		move_input = Vector2(side.dot(transform.basis.x), side.dot(transform.basis.z))
		if health < 30:
			move_input = -move_input
		walk_requested = false
		return
	if path_timer <= 0.0 or path.is_empty():
		path_timer = 1.0
		path = game.map_builder.find_path(global_position, objective_position)
		path_index = 0
	if path.is_empty() or path_index >= path.size():
		move_input = Vector2.ZERO
		return
	var point := path[path_index]
	var flat_target := Vector3(point.x, global_position.y, point.z)
	if global_position.distance_to(flat_target) < 1.2:
		path_index += 1
		return
	var direction := (flat_target - global_position).normalized()
	move_input = Vector2(direction.dot(transform.basis.x), direction.dot(transform.basis.z))
	if move_input.length() > 1.0:
		move_input = move_input.normalized()


func _update_shooting(delta: float) -> void:
	fire_pressed = false
	if target == null or not is_instance_valid(target) or not target.alive or reaction_timer > 0.0:
		fire_held = false
		return
	if weapons.ammo_in_mag() <= 0 and weapons.current_id not in ["knife", "knife_gold"]:
		weapons.start_reload()
		fire_held = false
		return
	var aim_error := absf(angle_difference(yaw, atan2(-(target.get_center() - get_aim_origin()).x, -(target.get_center() - get_aim_origin()).z)))
	if aim_error > lerpf(0.3, 0.08, float(difficulty) / 3.0):
		fire_held = false
		return
	if burst_time > 0.0:
		burst_time -= delta
		fire_held = true
		fire_pressed = true
	else:
		fire_held = false
		if burst_cooldown <= 0.0:
			burst_time = randf_range(0.12, 0.35) + float(difficulty) * 0.04
			burst_cooldown = randf_range(0.35, 0.9) - float(difficulty) * 0.08


func _update_bomb_behavior() -> void:
	interaction_held = false
	interaction_pressed = false
	if game.planted_bomb != null:
		if team == 1 and global_position.distance_to(game.planted_bomb.global_position) < 2.0:
			interaction_held = true
			interaction_pressed = true
		else:
			interaction_held = false
	elif team == 0 and bomb_carrier_is_self():
		var site: String = game.map_builder.site_at(global_position)
		if not site.is_empty():
			interaction_held = true
			interaction_pressed = true
		else:
			interaction_held = false


func bomb_carrier_is_self() -> bool:
	return game.bomb_carrier == self


func _spotting_line() -> String:
	var figure_names := {"pawn": "Пешка", "knight": "Конь", "bishop": "Слон", "rook": "Ладья", "queen": "Ферзь", "king": "Король"}
	var figure_name: String = figure_names.get(figure_kind, "Фигура")
	var place := objective
	if target != null and is_instance_valid(target) and game.map_builder != null:
		var callout := game.map_builder.current_callout(target.global_position)
		if not callout.is_empty():
			place = callout
	var lines := [
		"%s на %s!" % [figure_name, place],
		"Прикройте %s!" % figure_name,
		"Вижу фигуру, держим!",
		"Нужна помощь на %s!" % place
	]
	return lines[randi() % lines.size()]


func angle_difference(a: float, b: float) -> float:
	return wrapf(a - b, -PI, PI)

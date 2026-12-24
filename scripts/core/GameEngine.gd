class_name GameEngine
extends Node3D
## Main match controller. Builds the world at runtime, owns match state, rounds,
## C4, pickups, pooled combat effects and communication with HUD/AI.

enum GameState { MENU, FREEZE, LIVE, ROUND_END, MATCH_END, PAUSED }

const MODE_COMPETITIVE := "competitive"
const MODE_DUO := "duo"
const MODE_DEATHMATCH := "deathmatch"
const MODE_ARMS_RACE := "arms_race"
const FIGURE_KINDS := ["pawn", "knight", "bishop", "rook", "queen", "king"]
const TEAM_NAMES := ["ЧЁРНЫЕ", "БЕЛЫЕ"]

var state: int = GameState.MENU
var time := 0.0
var fighters: Array = []
var local_player: PlayerController
var hud: HUDManager
var economy: EconomySystem
var grenades: GrenadeSystem
var map_builder: MapBuilder
var current_map := "de_inferno"
var game_mode := MODE_COMPETITIVE
var local_team := 0
var side_swap := false
var bot_count := 4
var score: Array[int] = [0, 0]
var round_number := 1
var round_time := 115.0
var freeze_time := 5.0
var bomb_timer := 40.0
var planted_bomb: Node3D
var bomb_carrier: PlayerController
var bomb_site := ""
var round_winner := -1
var match_winner := -1
var menu_camera: Camera3D
var menu_pivot: Node3D
var world_environment: WorldEnvironment
var sun: DirectionalLight3D

var _state_before_pause := GameState.LIVE
var _bomb_exploding := false
var _round_end_timer := 0.0
var _slowmo_until := 0
var _beep_timer := 0.0
var _interact_progress: Dictionary = {}
var _interact_mode: Dictionary = {}
var _pickups: Array = []
var _effects: Array = []
var _tracer_pool: Array[MeshInstance3D] = []
var _tracer_index := 0
var _tracer_life: Array[float] = []
var _impact_pool: Array[MeshInstance3D] = []
var _impact_index := 0
var _impact_life: Array[float] = []
var _menu_angle := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_setup_input()
	_setup_environment()
	economy = EconomySystem.new()
	add_child(economy)
	economy.setup(self)
	grenades = GrenadeSystem.new()
	add_child(grenades)
	grenades.setup(self)
	hud = HUDManager.new()
	add_child(hud)
	hud.setup(self)
	show_main_menu()


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("crouch", KEY_CTRL)
	_add_key_action("walk", KEY_SHIFT)
	_add_key_action("reload", KEY_R)
	_add_key_action("inspect", KEY_I)
	_add_key_action("camera", KEY_V)
	_add_key_action("grenade", KEY_G)
	_add_key_action("drop", KEY_X)
	_add_key_action("interact", KEY_E)
	_add_key_action("next_weapon", KEY_Q)
	_add_key_action("previous_weapon", KEY_Z)
	_add_key_action("fire", KEY_F)
	_add_key_action("zoom", KEY_C)
	_add_mouse_action("fire", MOUSE_BUTTON_LEFT)
	_add_mouse_action("zoom", MOUSE_BUTTON_RIGHT)


func _add_key_action(action: String, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _add_mouse_action(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func _setup_environment() -> void:
	world_environment = WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.42, 0.75)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.9)
	sky_material.ground_bottom_color = Color(0.25, 0.23, 0.2)
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.ssao_enabled = false
	world_environment.environment = environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -0.45, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	apply_graphics_settings()


func apply_graphics_settings() -> void:
	var shadow_quality := int(SettingsManager.get_value("shadows"))
	sun.shadow_enabled = shadow_quality > 0
	var shadow_sizes := [0, 512, 1024, 2048]
	var shadow_size: int = shadow_sizes[clampi(shadow_quality, 0, 3)]
	if shadow_quality > 0:
		RenderingServer.directional_shadow_atlas_set_size(shadow_size, shadow_size)
	var msaa_values := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
	get_viewport().msaa_3d = msaa_values[clampi(int(SettingsManager.get_value("msaa")), 0, 2)]
	get_viewport().scaling_3d_scale = float(SettingsManager.get_value("scale_3d"))
	var fps_values := [30, 60, 0]
	Engine.max_fps = fps_values[clampi(int(SettingsManager.get_value("fps_limit")), 0, 2)]
	ProjectSettings.set_setting("rendering/textures/default_filters/use_mipmaps", bool(SettingsManager.get_value("mipmaps")))
	ProjectSettings.set_setting("rendering/textures/default_filters/anisotropic_filtering_level", int(SettingsManager.get_value("anisotropy")))
	for fighter in fighters:
		if is_instance_valid(fighter) and fighter.camera != null:
			fighter.camera.far = float(SettingsManager.get_value("draw_distance"))
			fighter.camera.fov = float(SettingsManager.get_value("fov"))


func _clear_match() -> void:
	grenades.clear_all()
	for fighter in fighters:
		if is_instance_valid(fighter):
			fighter.queue_free()
	fighters.clear()
	local_player = null
	bomb_carrier = null
	planted_bomb = null
	bomb_site = ""
	for pickup in _pickups:
		if is_instance_valid(pickup.get("area")):
			(pickup["area"] as Node).queue_free()
	_pickups.clear()
	for effect in _effects:
		if is_instance_valid(effect):
			(effect as Node).queue_free()
	_effects.clear()
	for tracer in _tracer_pool:
		tracer.visible = false
	for impact in _impact_pool:
		impact.visible = false
	_tracer_life.clear()
	_impact_life.clear()
	_tracer_life.resize(_tracer_pool.size())
	_impact_life.resize(_impact_pool.size())
	if map_builder != null and is_instance_valid(map_builder):
		map_builder.queue_free()
	map_builder = null
	if menu_pivot != null and is_instance_valid(menu_pivot):
		menu_pivot.queue_free()
	menu_pivot = null
	if menu_camera != null and is_instance_valid(menu_camera):
		menu_camera.queue_free()
	menu_camera = null
	_interact_progress.clear()
	_interact_mode.clear()


func show_main_menu() -> void:
	_clear_match()
	state = GameState.MENU
	Engine.time_scale = 1.0
	get_tree().paused = false
	_build_map(current_map)
	menu_pivot = Node3D.new()
	add_child(menu_pivot)
	for i in 4:
		var figure := AssetManager.instantiate_figure(FIGURE_KINDS[i], i % 2)
		figure.position = Vector3(-3.0 + i * 2.0, 0.1, 4.0)
		menu_pivot.add_child(figure)
	menu_camera = Camera3D.new()
	menu_camera.fov = 55.0
	menu_camera.far = 250.0
	add_child(menu_camera)
	menu_camera.position = Vector3(14.0, 10.0, 18.0)
	menu_camera.look_at(Vector3(0.0, 1.0, 0.0))
	menu_camera.current = true
	hud.show_main_menu()


func start_match(config: Dictionary) -> void:
	current_map = str(config.get("map", current_map))
	game_mode = str(config.get("mode", MODE_COMPETITIVE))
	local_team = int(config.get("team", 0))
	side_swap = false
	Engine.time_scale = 1.0
	_slowmo_until = 0
	get_tree().paused = false
	bot_count = int(config.get("bots", 4))
	_clear_match()
	_build_map(current_map)
	score = [0, 0]
	round_number = 1
	match_winner = -1
	round_winner = -1
	var starting_money := int(SettingsManager.get_value("start_money"))
	var total_fighters := clampi((bot_count + 1) * 2, 4, 10)
	if game_mode == MODE_DUO:
		total_fighters = 4
	elif game_mode in [MODE_DEATHMATCH, MODE_ARMS_RACE]:
		total_fighters = 6
	for i in total_fighters:
		var is_human := i == 0
		var fighter_team := local_team if is_human else (1 - local_team if i % 2 == 1 else local_team)
		if game_mode == MODE_DUO:
			fighter_team = local_team if i < 2 else 1 - local_team
		var kind: String = "king" if is_human else FIGURE_KINDS[(i + 1) % FIGURE_KINDS.size()]
		var fighter: PlayerController
		if is_human:
			fighter = PlayerController.new()
		else:
			fighter = BotAI.new()
		add_child(fighter)
		var spawn_list: Array = map_builder.spawns["T" if fighter_team == 0 else "CT"]
		var spawn := Vector3(0.0, 0.2, 18.0 if fighter_team == 0 else -18.0)
		if not spawn_list.is_empty():
			spawn = spawn_list[i % spawn_list.size()]
		fighter.setup(self, fighter_team, is_human, kind, "ГЕЙМЕР" if is_human else "Бот_" + str(i), spawn)
		if is_human:
			local_player = fighter
		fighters.append(fighter)
		economy.register_fighter(fighter, starting_money)
		fighter.weapons.give_weapon("p250" if fighter_team == 1 else "glock")
		fighter.weapons.switch_to("p250" if fighter_team == 1 else "glock")
		if not is_human:
			(fighter as BotAI).configure_ai(int(SettingsManager.get_value("bot_difficulty")))
			(fighter as BotAI).set_objective("A" if i % 2 == 0 else "B")
	state = GameState.FREEZE
	freeze_time = 5.0
	round_time = float(SettingsManager.get_value("round_time"))
	_start_round(true)
	hud.show_game()


func _build_map(map_id: String) -> void:
	map_builder = MapBuilder.new()
	add_child(map_builder)
	map_builder.build(map_id, int(SettingsManager.get_value("tex_quality")))


func _start_round(first_round: bool = false) -> void:
	grenades.clear_all()
	for fighter in fighters:
		var carried: Node = fighter.find_child("CarriedC4", true, false)
		if carried != null:
			carried.queue_free()
	bomb_carrier = null
	_clear_pickups()
	if planted_bomb != null and is_instance_valid(planted_bomb):
		planted_bomb.queue_free()
	planted_bomb = null
	bomb_site = ""
	bomb_timer = 40.0
	round_winner = -1
	_interact_progress.clear()
	_interact_mode.clear()
	for fighter in fighters:
		_revive_fighter(fighter)
		if fighter is BotAI:
			(fighter as BotAI).buy_round_loadout()
	if game_mode in [MODE_COMPETITIVE, MODE_DUO]:
		_assign_bomb()
	state = GameState.FREEZE
	freeze_time = 5.0
	round_time = float(SettingsManager.get_value("round_time"))
	if not first_round:
		hud.add_chat("Система", "Раунд %d" % round_number, false)


func _spawn_position_for(fighter: PlayerController) -> Vector3:
	var spawn_key := "T" if fighter.team == 0 else "CT"
	if side_swap:
		spawn_key = "CT" if fighter.team == 0 else "T"
	var candidates: Array = map_builder.spawns[spawn_key]
	if candidates.is_empty():
		return Vector3(0.0, 0.2, 18.0 if fighter.team == 0 else -18.0)
	var best: Vector3 = candidates[0]
	var best_clearance := -1.0
	for candidate in candidates:
		var clearance := 999.0
		var candidate_position: Vector3 = candidate
		for other in fighters:
			if other == fighter or not other.alive:
				continue
			clearance = minf(clearance, candidate_position.distance_to(other.global_position))
		if clearance > best_clearance:
			best_clearance = clearance
			best = candidate
	return best


func _revive_fighter(fighter: PlayerController, reset_equipment: bool = false) -> void:
	fighter.alive = true
	fighter.health = 100
	if reset_equipment:
		fighter.armor = 0
		fighter.has_helmet = false
		fighter.has_defuse_kit = false
	fighter.collision_layer = PhysicsHelper.LAYER_PLAYER
	fighter.collision_mask = PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE
	fighter.velocity = Vector3.ZERO
	fighter.fire_held = false
	fighter.fire_pressed = false
	fighter.move_input = Vector2.ZERO
	fighter.crouching = false
	fighter.crouch_requested = false
	fighter.touch_crouch_held = false
	fighter.touch_walk_held = false
	fighter.blind_timer = 0.0
	fighter.weapons.reloading = false
	fighter.weapons.zoom_active = false
	fighter.global_position = _spawn_position_for(fighter) + Vector3(0.0, 0.15, 0.0)
	if fighter.visual != null:
		fighter.visual.visible = true
	for area in fighter.hitboxes.values():
		(area as Area3D).collision_layer = PhysicsHelper.LAYER_HITBOX
	if not fighter.weapons.has_weapon("knife"):
		fighter.weapons.give_weapon("knife")
	if fighter.weapons.owned.size() == 1:
		fighter.weapons.give_weapon("p250" if fighter.team == 1 else "glock")
		fighter.weapons.switch_to("p250" if fighter.team == 1 else "glock")


func _assign_bomb() -> void:
	var carriers: Array = []
	for fighter in fighters:
		if fighter.alive and fighter.team == 0:
			carriers.append(fighter)
	if carriers.is_empty():
		return
	bomb_carrier = carriers[randi() % carriers.size()]
	var visual := AssetManager.instantiate_bomb()
	visual.name = "CarriedC4"
	visual.scale = Vector3.ONE * 0.55
	visual.position = Vector3(0.0, 0.8, 0.35)
	bomb_carrier.add_child(visual)


func _process(delta: float) -> void:
	time += delta
	if _slowmo_until > 0 and Time.get_ticks_msec() >= _slowmo_until:
		Engine.time_scale = 1.0
		_slowmo_until = 0
	_update_effect_pools(delta)
	if state == GameState.MENU:
		_menu_angle += delta * 0.08
		if menu_camera != null:
			menu_camera.position = Vector3(cos(_menu_angle) * 18.0, 10.0, sin(_menu_angle) * 18.0)
			menu_camera.look_at(Vector3(0.0, 1.0, 0.0))
		return
	if state == GameState.PAUSED:
		return
	match state:
		GameState.FREEZE:
			freeze_time -= delta
			if freeze_time <= 0.0:
				state = GameState.LIVE
		GameState.LIVE:
			round_time -= delta
			_update_interactions(delta)
			_update_bomb(delta)
			_update_pickups()
			_check_round_conditions()
			_check_score_mode()
		GameState.ROUND_END:
			_round_end_timer -= delta
			if _round_end_timer <= 0.0:
				_advance_after_round()
	if hud != null:
		hud.update_hud()


func _check_round_conditions() -> void:
	if game_mode == MODE_DEATHMATCH or game_mode == MODE_ARMS_RACE:
		return
	var alive_t := 0
	var alive_ct := 0
	for fighter in fighters:
		if fighter.alive:
			if fighter.team == 0:
				alive_t += 1
			else:
				alive_ct += 1
	if planted_bomb == null:
		if alive_t == 0 and alive_ct == 0:
			end_round(1, "draw")
		elif alive_t == 0 and alive_ct > 0:
			end_round(1, "elimination")
		elif alive_ct == 0 and alive_t > 0:
			end_round(0, "elimination")
		elif round_time <= 0.0:
			end_round(1, "time")


func end_round(winner: int, reason: String) -> void:
	if _bomb_exploding:
		winner = 0
		reason = "bomb"
	if state != GameState.LIVE:
		return
	state = GameState.ROUND_END
	round_winner = winner
	score[winner] += 1
	_round_end_timer = 5.0
	economy.round_end(winner, fighters)
	var mvp := _mvp()
	hud.show_round_end(winner, reason, mvp)
	AudioEngine.play_2d(&"round_win" if local_player != null and local_player.team == winner else &"round_lose", "UI_Music", -3.0)
	if score[winner] >= int(SettingsManager.get_value("rounds_to_win")):
		match_winner = winner


func _mvp() -> PlayerController:
	var best: PlayerController = null
	var best_score := -1
	for fighter in fighters:
		if fighter.score > best_score:
			best = fighter
			best_score = fighter.score
	return best


func _advance_after_round() -> void:
	if match_winner >= 0:
		state = GameState.MATCH_END
		economy.match_end(match_winner, local_player)
		hud.show_match_end(match_winner)
		return
	round_number += 1
	if round_number == int(SettingsManager.get_value("rounds_to_win")):
		_swap_sides()
	_start_round()


func _swap_sides() -> void:
	side_swap = not side_swap


func on_fighter_died(victim: PlayerController, killer: PlayerController) -> void:
	var weapon_name := "knife"
	var headshot := false
	if killer != null and killer.weapons != null:
		weapon_name = str(killer.weapons.def()["name"])
	headshot = victim.has_meta("last_hit_zone") and str(victim.get_meta("last_hit_zone")) == "head"
	if killer != null and killer != victim:
		killer.kills += 1
		killer.score += 100
		economy.on_kill(killer, victim, killer.weapons.current_id, headshot)
		hud.add_killfeed(killer, victim, weapon_name, headshot)
		if game_mode == MODE_ARMS_RACE:
			_advance_arms_race(killer)
		if game_mode == MODE_DEATHMATCH and killer.kills >= 25:
			_finish_score_mode(killer.team)
	spawn_death_effect(victim)
	if bomb_carrier == victim:
		drop_bomb(victim.global_position)
	if game_mode == MODE_DEATHMATCH:
		_respawn_deathmatch(victim)
	elif game_mode == MODE_ARMS_RACE:
		_respawn_arms_race(victim)
	else:
		_check_round_conditions()
	if killer != null and killer.is_local:
		_slowmo_until = Time.get_ticks_msec() + 2000
		Engine.time_scale = 0.3


func _advance_arms_race(fighter: PlayerController) -> void:
	if fighter.weapons.current_id == "knife_gold":
		_finish_score_mode(fighter.team)
		return
	var progression := ["glock", "usp", "p250", "mp9", "ak47", "m4a4", "awp", "knife_gold"]
	var index := progression.find(fighter.weapons.current_id)
	if index < 0 or index >= progression.size() - 1:
		return
	if fighter.kills % 2 == 0:
		var next_id: String = progression[index + 1]
		fighter.weapons.give_weapon(next_id)
		fighter.weapons.switch_to(next_id)


func _check_score_mode() -> void:
	if state != GameState.LIVE or game_mode not in [MODE_DEATHMATCH, MODE_ARMS_RACE] or round_time > 0.0:
		return
	_finish_score_mode(_leading_team())


func _leading_team() -> int:
	var team_kills := [0, 0]
	for fighter in fighters:
		team_kills[fighter.team] += fighter.kills
	return 0 if team_kills[0] >= team_kills[1] else 1


func _finish_score_mode(winner: int) -> void:
	if state != GameState.LIVE:
		return
	match_winner = winner
	state = GameState.MATCH_END
	economy.match_end(winner, local_player)
	hud.show_match_end(winner)
	AudioEngine.play_2d(&"round_win", "UI_Music", -3.0)


func _respawn_deathmatch(fighter: PlayerController) -> void:
	var timer := get_tree().create_timer(1.5)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(fighter) and state == GameState.LIVE:
			_revive_fighter(fighter, true)
	)


func _respawn_arms_race(fighter: PlayerController) -> void:
	_respawn_deathmatch(fighter)


func apply_damage(target: PlayerController, amount: int, zone: String, attacker: PlayerController, _weapon_name: String, _headshot: bool) -> void:
	if target == null or not target.alive or state != GameState.LIVE:
		return
	if attacker != null and attacker != target and attacker.team == target.team and not bool(SettingsManager.get_value("friendly_fire")):
		return
	target.set_meta("last_hit_zone", zone)
	target.receive_damage(amount, attacker, zone)


func noise(position: Vector3, radius: float, source: PlayerController = null) -> void:
	for fighter in fighters:
		if fighter is BotAI and fighter.alive and fighter != source:
			if source != null and fighter.team == source.team:
				continue
			(fighter as BotAI).hear_noise(position, radius)


func find_aim_target(shooter: PlayerController, direction: Vector3, max_distance: float) -> PlayerController:
	var origin := shooter.get_aim_origin()
	var best: PlayerController = null
	var best_distance := max_distance
	for candidate in fighters:
		var target := candidate as PlayerController
		if target == null or target == shooter or not target.alive or target.team == shooter.team:
			continue
		var to_target: Vector3 = target.get_center() - origin
		var space := get_world_3d().direct_space_state
		if not PhysicsHelper.ray(space, origin, target.get_center(), PhysicsHelper.LAYER_WORLD | PhysicsHelper.LAYER_PENETRABLE).is_empty():
			continue
		if PhysicsHelper.smoke_between(space, origin, target.get_center()):
			continue
		var projection := to_target.dot(direction)
		if projection <= 0.0 or projection >= best_distance:
			continue
		var closest := origin + direction * projection
		if closest.distance_to(target.get_center()) < 1.1:
			best = target
			best_distance = projection
	return best


func get_enemies(fighter: PlayerController) -> Array:
	var result: Array = []
	for candidate in fighters:
		if candidate != fighter and candidate.team != fighter.team and candidate.alive:
			result.append(candidate)
	return result


func get_teammates(fighter: PlayerController) -> Array:
	var result: Array = []
	for candidate in fighters:
		if candidate != fighter and candidate.team == fighter.team and candidate.alive:
			result.append(candidate)
	return result


func bot_callout(fighter: PlayerController, text: String) -> void:
	hud.add_chat(fighter.display_name + " [VOICE]", text, true)
	AudioEngine.play_2d(&"radio_click", "Radio", -8.0)


func radio_command(command: String) -> void:
	if local_player == null:
		return
	for fighter in fighters:
		if fighter is BotAI and fighter.team == local_player.team and fighter.alive:
			(fighter as BotAI).receive_radio(command)
	var labels := {"A": "Идём на A", "B": "Идём на B", "follow": "За мной", "hold": "Держать позицию", "help": "Нужна помощь"}
	hud.add_chat(local_player.display_name + " [RADIO]", str(labels.get(command, command)), true)
	AudioEngine.play_2d(&"radio_click", "Radio", -5.0)


func request_buy(item_id: String) -> void:
	if local_player == null or not local_player.alive:
		return
	if game_mode == MODE_DEATHMATCH and state == GameState.LIVE:
		economy.buy(local_player, item_id)
		return
	if state == GameState.FREEZE:
		economy.buy(local_player, item_id)
		return
	if state != GameState.LIVE or map_builder == null:
		return
	var spawn_key := "T" if local_player.team == 0 else "CT"
	if side_swap:
		spawn_key = "CT" if local_player.team == 0 else "T"
	for spawn in map_builder.spawns[spawn_key]:
		if local_player.global_position.distance_to(spawn) < 5.0:
			economy.buy(local_player, item_id)
			return


func spawn_tracer(from: Vector3, to: Vector3) -> void:
	if not bool(SettingsManager.get_value("tracers")) or from.distance_to(to) < 0.5:
		return
	if _tracer_pool.is_empty():
		for i in 32:
			var mi := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.012
			mesh.bottom_radius = 0.012
			mesh.height = 1.0
			mesh.radial_segments = 4
			mi.mesh = mesh
			mi.material_override = AssetManager.flat_material(Color(1.0, 0.8, 0.25), 0.0, 0.4)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.visible = false
			_tracer_pool.append(mi)
			_tracer_life.append(0.0)
	var index := _tracer_index
	_tracer_index = (_tracer_index + 1) % _tracer_pool.size()
	var mi := _tracer_pool[index]
	var direction := (to - from).normalized()
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)), (from + to) * 0.5)
	mi.scale = Vector3(1.0, from.distance_to(to), 1.0)
	mi.visible = true
	_tracer_life[index] = 0.08


func spawn_impact(position: Vector3, normal: Vector3, _surface: String) -> void:
	if _impact_pool.is_empty():
		for i in 24:
			var mi := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.12, 0.12)
			mi.mesh = quad
			mi.material_override = AssetManager.flat_material(Color(0.08, 0.07, 0.06), 0.0, 1.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.visible = false
			_impact_pool.append(mi)
			_impact_life.append(0.0)
	var index := _impact_index
	_impact_index = (_impact_index + 1) % _impact_pool.size()
	var mi := _impact_pool[index]
	mi.position = position + normal * 0.015
	var normal_dir := normal.normalized()
	var up := Vector3.UP
	if absf(normal_dir.dot(up)) > 0.95:
		up = Vector3.FORWARD
	if absf(normal_dir.dot(up)) > 0.95:
		up = Vector3.RIGHT
	mi.look_at(position + normal_dir, up)
	mi.visible = true
	_impact_life[index] = 5.0


func _update_effect_pools(delta: float) -> void:
	for i in _tracer_pool.size():
		if _tracer_life[i] > 0.0:
			_tracer_life[i] -= delta
			if _tracer_life[i] <= 0.0:
				_tracer_pool[i].visible = false
	for i in _impact_pool.size():
		if _impact_life[i] > 0.0:
			_impact_life[i] -= delta
			if _impact_life[i] <= 0.0:
				_impact_pool[i].visible = false


func spawn_death_effect(fighter: PlayerController) -> void:
	var color := Color(0.12, 0.075, 0.045) if fighter.team == 0 else Color(0.9, 0.89, 0.86)
	var amount: int = [6, 10, 16][clampi(int(SettingsManager.get_value("particles")), 0, 2)]
	spawn_shards(fighter.get_center(), color, amount)
	AudioEngine.play_3d(&"shatter", fighter.get_center())


func spawn_bomb_shards(position: Vector3) -> void:
	spawn_shards(position + Vector3(0.0, 0.5, 0.0), Color(0.35, 0.3, 0.25), 24)


func spawn_shards(center: Vector3, color: Color, amount: int) -> void:
	for i in amount:
		var body := RigidBody3D.new()
		body.collision_layer = PhysicsHelper.LAYER_WORLD
		body.collision_mask = PhysicsHelper.LAYER_WORLD
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.35
		var mi := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.12, 0.16, 0.12)
		mi.mesh = prism
		mi.material_override = AssetManager.flat_material(color, 0.1, 0.65)
		body.add_child(mi)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.12, 0.12, 0.12)
		shape.shape = box
		body.add_child(shape)
		body.position = center + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.5), randf_range(-0.3, 0.3))
		body.linear_velocity = Vector3(randf_range(-5.0, 5.0), randf_range(2.0, 7.0), randf_range(-5.0, 5.0))
		add_child(body)
		_effects.append(body)
		var tween := create_tween()
		tween.tween_interval(4.0)
		tween.tween_callback(body.queue_free)


func spawn_pickup(position: Vector3, weapon_id: String, mag: int, reserve_ammo: int, owner: PlayerController = null) -> void:
	var area := Area3D.new()
	area.position = position
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	var model_id := str(WeaponSystem.MODEL_FILES.get(weapon_id, weapon_id))
	var model := AssetManager.instantiate_weapon(model_id)
	model.scale = Vector3.ONE * 0.65
	area.add_child(model)
	add_child(area)
	_pickups.append({"area": area, "weapon": weapon_id, "mag": mag, "reserve": reserve_ammo, "bomb": false, "owner": owner, "created": Time.get_ticks_msec()})


func _clear_pickups() -> void:
	for pickup in _pickups:
		if is_instance_valid(pickup["area"]):
			(pickup["area"] as Node).queue_free()
	_pickups.clear()


func _update_pickups() -> void:
	for pickup in _pickups.duplicate():
		var area := pickup["area"] as Area3D
		if not is_instance_valid(area):
			_pickups.erase(pickup)
			continue
		for fighter in fighters:
			if not fighter.alive or fighter.global_position.distance_to(area.global_position) > 1.4:
				continue
			if pickup["bomb"] and fighter.team != 0:
				continue
			if pickup.has("owner") and pickup["owner"] == fighter and Time.get_ticks_msec() - int(pickup["created"]) < 1000:
				continue
			if fighter.is_local and not fighter.interaction_pressed and not bool(SettingsManager.get_value("auto_pickup")):
				continue
			if pickup["bomb"]:
				_pickup_bomb(fighter)
			else:
				fighter.weapons.give_weapon(pickup["weapon"], false)
				fighter.weapons.mag_ammo[pickup["weapon"]] = int(pickup["mag"])
				fighter.weapons.reserve_ammo[pickup["weapon"]] = int(pickup["reserve"])
				fighter.weapons.switch_to(pickup["weapon"])
			area.queue_free()
			_pickups.erase(pickup)
			break


func drop_bomb(position: Vector3) -> void:
	if planted_bomb != null:
		return
	bomb_carrier = null
	for fighter in fighters:
		var carried: Node = fighter.find_child("CarriedC4", true, false)
		if carried != null:
			carried.queue_free()
	var area := Area3D.new()
	area.position = position + Vector3(0.0, 0.2, 0.0)
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	var model := AssetManager.instantiate_bomb()
	model.scale = Vector3.ONE * 0.6
	area.add_child(model)
	add_child(area)
	_pickups.append({"area": area, "weapon": "c4", "mag": 0, "reserve": 0, "bomb": true})


func _pickup_bomb(fighter: PlayerController) -> void:
	if bomb_carrier != null:
		return
	bomb_carrier = fighter
	var visual := AssetManager.instantiate_bomb()
	visual.name = "CarriedC4"
	visual.scale = Vector3.ONE * 0.55
	visual.position = Vector3(0.0, 0.8, 0.35)
	fighter.add_child(visual)
	hud.add_chat("Система", fighter.display_name + " поднял C4", false)


func _update_interactions(delta: float) -> void:
	var local_progress := 0.0
	var local_text := ""
	for fighter in fighters:
		if not fighter.alive:
			continue
		var id: int = fighter.get_instance_id()
		var mode := ""
		var duration := 0.0
		if fighter.team == 0 and bomb_carrier == fighter:
			var site := map_builder.site_at(fighter.global_position)
			if not site.is_empty() and (game_mode != MODE_DUO or site == "A"):
				mode = "plant"
				duration = 3.2
		elif fighter.team == 1 and planted_bomb != null and is_instance_valid(planted_bomb):
			if fighter.global_position.distance_to(planted_bomb.global_position) < 2.2:
				mode = "defuse"
				duration = 5.0 if fighter.has_defuse_kit else 10.0
		if mode.is_empty() or not fighter.interaction_held:
			_interact_progress.erase(id)
			_interact_mode.erase(id)
			continue
		if _interact_mode.get(id, "") != mode:
			_interact_mode[id] = mode
			_interact_progress[id] = 0.0
		_interact_progress[id] = float(_interact_progress[id]) + delta
		var progress := float(_interact_progress[id]) / duration
		if fighter.is_local:
			local_progress = progress
			local_text = "Установка C4" if mode == "plant" else "Разминирование"
		if progress >= 1.0:
			if mode == "plant":
				plant_bomb(fighter, map_builder.site_at(fighter.global_position))
			else:
				defuse_bomb(fighter)
			_interact_progress.erase(id)
			_interact_mode.erase(id)
	if hud != null:
		hud.set_interaction_progress(local_progress, local_text)


func plant_bomb(fighter: PlayerController, site: String) -> void:
	if planted_bomb != null or bomb_carrier != fighter:
		return
	bomb_site = site
	bomb_carrier = null
	for child in fighter.get_children():
		if child.name == "CarriedC4":
			child.queue_free()
	planted_bomb = AssetManager.instantiate_bomb()
	planted_bomb.position = fighter.global_position + Vector3(0.0, 0.1, 0.0)
	add_child(planted_bomb)
	bomb_timer = 40.0
	_beep_timer = 0.0
	economy.on_plant(fighter)
	AudioEngine.play_3d(&"plant", fighter.global_position)
	hud.add_chat("Система", "Бомба установлена на " + site, false)
	for bot in fighters:
		if bot is BotAI and bot.team == 1:
			(bot as BotAI).set_objective("bomb")


func _update_bomb(delta: float) -> void:
	if planted_bomb == null or not is_instance_valid(planted_bomb):
		return
	bomb_timer -= delta
	var led := planted_bomb.find_child("LedLight", true, false) as OmniLight3D
	if led != null:
		led.light_energy = 1.0 + sin(time * lerpf(4.0, 30.0, 1.0 - bomb_timer / 40.0)) * 0.8
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_beep_timer = clampf(bomb_timer / 40.0, 0.08, 1.0)
		AudioEngine.play_3d(&"c4_beep", planted_bomb.global_position, -2.0)
	if bomb_timer <= 0.0:
		explode_bomb()


func explode_bomb() -> void:
	if planted_bomb == null:
		return
	var position := planted_bomb.global_position
	_bomb_exploding = true
	grenades.explode("he", position, null)
	_bomb_exploding = false
	spawn_bomb_shards(position)
	if is_instance_valid(planted_bomb):
		planted_bomb.queue_free()
	planted_bomb = null
	end_round(0, "bomb")


func defuse_bomb(fighter: PlayerController) -> void:
	if planted_bomb == null or fighter == null:
		return
	fighter.has_defuse_kit = false
	economy.on_defuse(fighter)
	if is_instance_valid(planted_bomb):
		planted_bomb.queue_free()
	planted_bomb = null
	end_round(1, "defuse")


func toggle_pause() -> void:
	if state == GameState.PAUSED:
		state = _state_before_pause
		get_tree().paused = false
	elif state in [GameState.FREEZE, GameState.LIVE, GameState.ROUND_END]:
		_state_before_pause = state
		state = GameState.PAUSED
		get_tree().paused = true


func return_to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	show_main_menu()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false

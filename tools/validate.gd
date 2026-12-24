extends SceneTree

const STATE_MENU := 0
const STATE_FREEZE := 1
const STATE_LIVE := 2
const STATE_ROUND_END := 3

var main
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("VALIDATION: " + message)


func pump(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func start(map_id: String, mode: String) -> void:
	main.start_match({"map": map_id, "mode": mode, "team": 0, "bots": 2})
	main.freeze_time = 0.0
	await pump()


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await pump()
	check(main.state == STATE_MENU, "main menu did not open")
	check(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 4, "orientation must be Sensor Landscape")
	check(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items", "stretch mode must be canvas_items")
	var script_paths: Array[String] = [
		"res://scripts/core/GameEngine.gd",
		"res://scripts/core/AssetManager.gd",
		"res://scripts/core/SettingsManager.gd",
		"res://scripts/core/AudioEngine.gd",
		"res://scripts/world/MapBuilder.gd",
		"res://scripts/world/PhysicsHelper.gd",
		"res://scripts/combat/WeaponSystem.gd",
		"res://scripts/combat/GrenadeSystem.gd",
		"res://scripts/combat/EconomySystem.gd",
		"res://scripts/ai/BotAI.gd",
		"res://scripts/ui/HUDManager.gd",
		"res://scripts/player/PlayerController.gd"
	]
	for path in script_paths:
		var script = load(path)
		check(script != null and script.can_instantiate(), "cannot compile " + path)
	for map_id in ["de_inferno", "de_dust2", "de_mirage", "de_nuke"]:
		await start(map_id, "duo")
		check(main.map_builder != null, "map was not built: " + map_id)
		if main.map_builder != null:
			check(main.map_builder.map_id == map_id, "wrong map id: " + map_id)
			check(main.map_builder.astar.get_point_count() > 0, "empty nav graph: " + map_id)
			check(main.map_builder.sites.has("A") and main.map_builder.sites.has("B"), "missing bomb sites: " + map_id)
			check(not main.map_builder.spawns["T"].is_empty() and not main.map_builder.spawns["CT"].is_empty(), "missing spawns: " + map_id)
		check(main.fighters.size() == 4, "duo must have four fighters: " + map_id)
	for mode in ["competitive", "duo", "deathmatch", "arms_race"]:
		await start("de_inferno", mode)
		check(main.fighters.size() > 0, "mode has no fighters: " + mode)
	await start("de_inferno", "competitive")
	check(main.state == STATE_LIVE, "competitive round did not become live")
	main.end_round(0, "validation")
	check(main.state == STATE_ROUND_END, "round did not end")
	main._round_end_timer = 0.0
	await pump()
	check(main.round_number == 2, "round did not advance")
	main.freeze_time = 0.0
	await pump()
	if main.state == STATE_LIVE:
		main.bomb_carrier = main.local_player
		main.local_player.global_position = main.map_builder.sites["A"]["pos"]
		main.plant_bomb(main.local_player, "A")
		check(main.planted_bomb != null, "C4 was not planted")
		main.bomb_timer = 0.0
		await pump()
		check(main.round_winner == 0, "C4 explosion did not award T")
	await start("de_dust2", "competitive")
	if main.state == STATE_LIVE:
		var ct = null
		for fighter in main.fighters:
			if fighter.team == 1:
				ct = fighter
				break
		main.bomb_carrier = main.local_player
		main.local_player.global_position = main.map_builder.sites["A"]["pos"]
		main.plant_bomb(main.local_player, "A")
		main.defuse_bomb(ct)
		check(main.round_winner == 1, "defuse did not award CT")
	await start("de_mirage", "deathmatch")
	var player = main.local_player
	var money: int = main.economy.get_money(player)
	main.request_buy("awp")
	check(player.weapons.has_weapon("awp"), "Deathmatch did not grant AWP")
	check(main.economy.get_money(player) == money, "Deathmatch weapon cost money")
	player.grenades["he"] = 1
	player.throw_selected_grenade()
	if not main.grenades.active.is_empty():
		main.grenades.active[0]["fuse"] = 0.0
	await pump()
	await start("de_nuke", "duo")
	if main.map_builder != null and main.map_builder.nav_nodes.has("t") and main.map_builder.nav_nodes.has("b_lower"):
		var path: PackedVector3Array = main.map_builder.find_path(main.map_builder.nav_nodes["t"], main.map_builder.nav_nodes["b_lower"])
		check(not path.is_empty(), "Nuke navigation path is empty")
	Engine.time_scale = 1.0
	paused = false
	main.queue_free()
	await pump()
	if failures.is_empty():
		print("CSSHESS_VALIDATION_OK")
		quit(0)
	else:
		print("CSSHESS_VALIDATION_FAILED: ", failures)
		quit(1)

class_name EconomySystem
extends Node
## CS-style economy: money, kill rewards, loss bonus, buy menu items and gear.

const GEAR := {
	"vest": {"name": "Бронежилет", "price": 650},
	"vest_helm": {"name": "Броня + Шлем", "price": 1000},
	"defuse_kit": {"name": "Набор сапёра", "price": 400},
	"smoke": {"name": "Дымовая граната", "price": 300},
	"flash": {"name": "Светошумовая", "price": 200},
	"he": {"name": "Осколочная Граната", "price": 300},
	"fire": {"name": "Молотов", "price": 400}
}

var game: GameEngine
var _money: Dictionary = {}
var _loss_streak: Dictionary = {}


func setup(game_ref: GameEngine) -> void:
	game = game_ref
	name = "EconomySystem"


func register_fighter(fighter: PlayerController, starting_money: int) -> void:
	_money[fighter.get_instance_id()] = starting_money
	_loss_streak[fighter.get_instance_id()] = 0


func get_money(fighter: PlayerController) -> int:
	return int(_money.get(fighter.get_instance_id(), 0))


func add_money(fighter: PlayerController, amount: int) -> void:
	_money[fighter.get_instance_id()] = get_money(fighter) + amount


func spend(fighter: PlayerController, amount: int) -> bool:
	if get_money(fighter) < amount:
		return false
	_money[fighter.get_instance_id()] = get_money(fighter) - amount
	return true


func can_buy(fighter: PlayerController, item_id: String) -> bool:
	if item_id == "knife_gold":
		return false
	if item_id in WeaponSystem.WEAPONS:
		if game != null and game.game_mode == GameEngine.MODE_DEATHMATCH:
			return true
		var d: Dictionary = WeaponSystem.WEAPONS[item_id]
		if d.has("teams") and not (fighter.team in d["teams"]):
			return false
		if fighter.weapons.has_weapon(item_id):
			return false
		return get_money(fighter) >= int(d["price"])
	if item_id in GEAR:
		if item_id in ["smoke", "flash", "he", "fire"]:
			return fighter.grenade_count() < 4 and get_money(fighter) >= int(GEAR[item_id]["price"])
		return get_money(fighter) >= int(GEAR[item_id]["price"])
	return false


func buy(fighter: PlayerController, item_id: String) -> bool:
	if not can_buy(fighter, item_id):
		return false
	if item_id in WeaponSystem.WEAPONS:
		var d: Dictionary = WeaponSystem.WEAPONS[item_id]
		if (game == null or game.game_mode != GameEngine.MODE_DEATHMATCH) and not spend(fighter, int(d["price"])):
			return false
		fighter.weapons.give_weapon(item_id)
		fighter.weapons.switch_to(item_id)
	elif item_id in GEAR:
		if not spend(fighter, int(GEAR[item_id]["price"])):
			return false
		match item_id:
			"vest":
				fighter.armor = 100
			"vest_helm":
				fighter.armor = 100
				fighter.has_helmet = true
			"defuse_kit":
				fighter.has_defuse_kit = true
			"smoke", "flash", "he", "fire":
				fighter.grenades[item_id] = int(fighter.grenades.get(item_id, 0)) + 1
	if fighter.is_local:
		AudioEngine.play_2d(&"buy", "UI_Music", -4.0)
		game.hud.refresh_buy_menu()
	return true


func on_kill(killer: PlayerController, victim: PlayerController, weapon_id: String, headshot: bool) -> void:
	if killer == null or killer == victim:
		return
	var reward := 300
	if WeaponSystem.WEAPONS.has(weapon_id):
		reward = int(WeaponSystem.WEAPONS[weapon_id]["reward"])
	if weapon_id == "knife" or weapon_id == "knife_gold":
		reward = 1500
	add_money(killer, reward)
	_loss_streak[victim.get_instance_id()] = int(_loss_streak.get(victim.get_instance_id(), 0)) + 1
	if killer.is_local:
		SettingsManager.add_stat("kills")
		if headshot:
			SettingsManager.add_stat("headshots")
	if victim.is_local:
		SettingsManager.add_stat("deaths")


func on_plant(fighter: PlayerController) -> void:
	add_money(fighter, 300)
	if fighter.is_local:
		SettingsManager.add_stat("plants")


func on_defuse(fighter: PlayerController) -> void:
	add_money(fighter, 300)
	if fighter.is_local:
		SettingsManager.add_stat("defuses")


func round_end(winner_team: int, fighters: Array) -> void:
	for f in fighters:
		var fighter := f as PlayerController
		var id := fighter.get_instance_id()
		if fighter.team == winner_team:
			add_money(fighter, 3250)
			_loss_streak[id] = 0
		else:
			var streak := int(_loss_streak.get(id, 0))
			var bonus := clampi(1400 + streak * 500, 1400, 3400)
			add_money(fighter, bonus)


func match_end(winner_team: int, local_player: PlayerController) -> void:
	SettingsManager.add_stat("matches")
	if local_player != null and local_player.team == winner_team:
		SettingsManager.add_stat("wins")

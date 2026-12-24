extends Node
## Autoload. Persistent settings and player statistics stored in user://settings.cfg.

const SAVE_PATH := "user://settings.cfg"

var data: Dictionary = {}

const DEFAULTS := {
	"scale_3d": 1.0,
	"shadows": 2,
	"tex_quality": 1,
	"mipmaps": true,
	"anisotropy": 4.0,
	"draw_distance": 250.0,
	"particles": 1,
	"msaa": 0,
	"fov": 90.0,
	"fps_limit": 1,
	"show_fps": false,
	"default_view": 0,
	"left_handed": false,
	"sens_x": 1.0,
	"sens_y": 1.0,
	"zoom_sens": 0.4,
	"aim_assist": 0.0,
	"aimbot": false,
	"aimbot_delay": 150,
	"joystick_type": 0,
	"crouch_toggle": false,
	"dual_fire_button": false,
	"invert_y": false,
	"gyro": false,
	"crosshair": {
		"dynamic": true, "length": 8.0, "thickness": 2.0, "gap": 4.0,
		"dot": true, "outline": true, "color": Color(0.2, 1.0, 0.35, 1.0)
	},
	"bot_difficulty": 1,
	"rounds_to_win": 13,
	"round_time": 115,
	"start_money": 800,
	"friendly_fire": false,
	"tracers": true,
	"show_callouts": true,
	"auto_pickup": true,
	"volumes": {"Master": 1.0, "SFX": 1.0, "Radio": 0.9, "UI_Music": 0.7},
	"hud_layout": {},
	"stats": {"kills": 0, "deaths": 0, "wins": 0, "matches": 0, "headshots": 0, "plants": 0, "defuses": 0}
}


func _ready() -> void:
	load_settings()


func _deep_merge(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		if target.get(key) is Dictionary and source[key] is Dictionary:
			_deep_merge(target[key], source[key])
		else:
			target[key] = source[key]


func load_settings() -> void:
	data = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for section in cfg.get_sections():
			for key in cfg.get_section_keys(section):
				var value: Variant = cfg.get_value(section, key)
				if section == "settings" and data.has(key):
					if data[key] is Dictionary and value is Dictionary:
						_deep_merge(data[key], value)
					else:
						data[key] = value
				elif section == "stats" and data["stats"].has(key):
					data["stats"][key] = value


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		if key == "stats":
			continue
		if data[key] is Dictionary:
			cfg.set_value("settings", key, data[key])
		else:
			cfg.set_value("settings", key, data[key])
	for key in data["stats"].keys():
		cfg.set_value("stats", key, data["stats"][key])
	cfg.save(SAVE_PATH)


func get_value(key: String) -> Variant:
	return data.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant, save: bool = true) -> void:
	data[key] = value
	if save:
		save_settings()


func get_crosshair() -> Dictionary:
	return data["crosshair"]


func set_crosshair(value: Dictionary) -> void:
	data["crosshair"] = value
	save_settings()


func get_volume(bus: String) -> float:
	return float(data["volumes"].get(bus, 1.0))


func set_volume(bus: String, linear: float) -> void:
	data["volumes"][bus] = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(linear, 0.0001)))
	save_settings()


func apply_audio_volumes() -> void:
	for bus in data["volumes"].keys():
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			var linear: float = data["volumes"][bus]
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))


func get_stat(key: String) -> int:
	return int(data["stats"].get(key, 0))


func add_stat(key: String, amount: int = 1) -> void:
	data["stats"][key] = get_stat(key) + amount
	save_settings()


func reset_all() -> void:
	data = DEFAULTS.duplicate(true)
	save_settings()
	apply_audio_volumes()

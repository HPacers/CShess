extends Node
## Autoload. Pooled playback of real audio assets loaded by AssetManager.
## Missing sound files intentionally produce silence and one warning, never a crash.

const POOL_3D := 24
const POOL_2D := 8

const SOUND_MANIFEST := {
	"shot_ak": [["weapons", "ak47"]],
	"shot_awp": [["weapons", "awp"]],
	"shot_m4": [["weapons", "m4a4"]],
	"shot_silenced": [["weapons", "m4a1s"], ["weapons", "usps"]],
	"shot_pistol": [["weapons", "p250"], ["weapons", "glock18"], ["weapons", "usps"]],
	"shot_deagle": [["weapons", "deagle"]],
	"shot_smg": [["weapons", "mp9"], ["weapons", "mac10"], ["weapons", "p90"]],
	"shot_shotgun": [["weapons", "nova"]],
	"shot_knife": [["weapons", "knife"]],
	"draw": [["weapons", "draw"], ["weapons", "equip"]],
	"zoom": [["weapons", "awp_zoom"], ["weapons", "zoom"]],
	"grenade_bounce": [["grenades", "bounce"], ["grenades", "grenade_bounce"]],
	"hit": [["combat", "hit"], ["combat", "body"]],
	"headshot": [["combat", "headshot"], ["combat", "dink"]],
	"shatter": [["combat", "shatter"], ["combat", "destroy"]],
	"step_stone": [["footsteps", "stone"], ["footsteps", "cobblestone"]],
	"step_sand": [["footsteps", "sand"], ["footsteps", "sandstone"]],
	"step_metal": [["footsteps", "metal"]],
	"step_wood": [["footsteps", "wood"]],
	"reload": [["weapons", "reload"]],
	"explode": [["grenades", "explosion"], ["grenades", "he"], ["c4_ui", "explosion"]],
	"smoke_hiss": [["grenades", "smoke"], ["grenades", "smoke_hiss"]],
	"flash_ring": [["grenades", "flash"], ["grenades", "ring"]],
	"fire_loop": [["grenades", "fire"], ["grenades", "molotov"]],
	"c4_beep": [["c4_ui", "beep"], ["c4_ui", "c4_beep"]],
	"radio_click": [["c4_ui", "radio"], ["c4_ui", "radio_click"]],
	"round_win": [["c4_ui", "round_win"], ["c4_ui", "victory"]],
	"round_lose": [["c4_ui", "round_lose"], ["c4_ui", "defeat"]],
	"buy": [["c4_ui", "buy"], ["c4_ui", "purchase"]],
	"ui_click": [["c4_ui", "click"], ["c4_ui", "ui_click"]],
	"empty": [["weapons", "empty"], ["c4_ui", "empty"]],
	"plant": [["c4_ui", "plant"], ["c4_ui", "code"]],
	"defuse": [["c4_ui", "defuse"]]
}

var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _next_3d := 0
var _next_2d := 0
var _variant_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in POOL_3D:
		var player := AudioStreamPlayer3D.new()
		player.bus = "SFX"
		player.max_polyphony = 2
		add_child(player)
		_pool_3d.append(player)
	for i in POOL_2D:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool_2d.append(player)
	SettingsManager.apply_audio_volumes()


func _setup_buses() -> void:
	for bus_name in ["SFX", "Radio", "UI_Music"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


func set_bus_volume(bus_name: String, linear: float) -> void:
	SettingsManager.set_volume(bus_name, linear)


func _variants(sound: StringName) -> Array:
	var key := str(sound)
	if _variant_cache.has(key):
		return _variant_cache[key]
	var result: Array = []
	if SOUND_MANIFEST.has(key):
		for entry in SOUND_MANIFEST[key]:
			var variants := AssetManager.audio_variants(entry[0], entry[1])
			if not variants.is_empty():
				result = variants
				break
	_variant_cache[key] = result
	return result


func play_3d(sound: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var variants := _variants(sound)
	if variants.is_empty() or _pool_3d.is_empty():
		return
	var player := _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	player.stream = variants[randi() % variants.size()]
	player.global_position = pos
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.play()


func play_2d(sound: StringName, bus: String = "SFX", volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var variants := _variants(sound)
	if variants.is_empty() or _pool_2d.is_empty():
		return
	var player := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	player.stream = variants[randi() % variants.size()]
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.97, 1.03)
	player.play()


func stop_all_3d() -> void:
	for player in _pool_3d:
		player.stop()


func clear_cache() -> void:
	_variant_cache.clear()

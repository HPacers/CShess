class_name HUDManager
extends CanvasLayer
## Complete runtime UI: main menu, match HUD, multi-touch controls, buy menu,
## settings tabs, crosshair editor and draggable HUD layout editor.

var game: GameEngine
var root: Control
var main_menu: Control
var play_panel: Panel
var stats_panel: Panel
var game_hud: Control
var touch_root: Control
var settings_panel: Panel
var settings_tabs: TabContainer
var buy_panel: Panel
var buy_grid: GridContainer
var pause_panel: Panel
var radio_panel: Panel
var layout_panel: Panel
var orientation_overlay: Control
var flash_overlay: ColorRect
var blind_overlay: ColorRect
var scope_overlay: Control
var viewmodel_display: TextureRect
var scoreboard: Panel
var score_grid: GridContainer
var round_banner: Label
var match_banner: Label
var interaction_bar: ProgressBar
var interaction_label: Label
var radar: Control
var crosshair: Control
var killfeed: VBoxContainer
var chat: VBoxContainer
var hp_label: Label
var armor_label: Label
var money_label: Label
var ammo_label: Label
var slots_label: Label
var timer_label: Label
var score_label: Label
var team_label: Label
var callout_label: Label
var fps_label: Label
var joystick_base: Panel
var joystick_knob: Panel
var touch_buttons: Array = []
var layout_editor := false
var layout_selected := 0
var _map_option: OptionButton
var _mode_option: OptionButton
var _team_option: OptionButton
var _bots_option: OptionButton
var _layout_action: OptionButton
var _layout_size: HSlider
var _layout_alpha: HSlider
var _move_touch := -1
var _look_touch := -1
var _joystick_center := Vector2.ZERO
var _joystick_vector := Vector2.ZERO
var _look_last := Vector2.ZERO
var _touch_actions: Dictionary = {}
var _layout_drag_action := ""
var _hitmarker_time := 0.0
var _hitmarker_headshot := false
var _damage_time := 0.0
var _damage_direction := Vector2.ZERO
var _flash_time := 0.0
var _shake := 0.0
var _chat_entries: Array = []
var _kill_entries: Array = []
var _crosshair_colors := [Color(0.2, 1.0, 0.35), Color(0.2, 0.9, 1.0), Color(1.0, 0.9, 0.2), Color(1.0, 0.25, 0.2), Color.WHITE, Color(0.8, 0.3, 1.0)]


func setup(game_ref: GameEngine) -> void:
	game = game_ref
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_main_menu()
	_build_game_hud()
	_build_touch_controls()
	_build_buy_menu()
	_build_settings()
	_build_pause_menu()
	_build_overlays()
	show_main_menu()


func _full_control(parent: Control = null) -> Control:
	var control := Control.new()
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(control)
	else:
		root.add_child(control)
	return control


func _panel(parent: Control, rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.04, 0.055, 0.94)
	style.border_color = Color(0.35, 0.38, 0.45, 0.8)
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _label(parent: Control, text: String, rect: Rect2, font_size: int = 20) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _build_main_menu() -> void:
	main_menu = _full_control()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.025, 0.04, 0.38)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_menu.add_child(shade)
	_label(main_menu, "CSHESS", Rect2(70, 70, 600, 100), 54)
	_label(main_menu, "Тактические шахматы. 3D-шутер для телефона", Rect2(75, 165, 700, 40), 22)
	_button(main_menu, "Играть", Rect2(75, 240, 300, 58), _on_play_pressed)
	_button(main_menu, "Настройки", Rect2(75, 315, 300, 58), _open_settings)
	_button(main_menu, "Статистика", Rect2(75, 390, 300, 58), _show_stats)
	_button(main_menu, "Выход", Rect2(75, 465, 300, 58), func() -> void: get_tree().quit())
	play_panel = _panel(main_menu, Rect2(430, 90, 760, 540))
	play_panel.visible = false
	_label(play_panel, "Новый матч", Rect2(25, 18, 500, 40), 28)
	_map_option = _menu_option(play_panel, "Карта", MapBuilder.MAP_IDS, MapBuilder.MAP_NAMES, 30)
	_mode_option = _menu_option(play_panel, "Режим", ["competitive", "duo", "deathmatch", "arms_race"], {"competitive": "Соревновательный 5x5", "duo": "Напарники 2x2", "deathmatch": "Бой насмерть", "arms_race": "Гонка вооружений"}, 90)
	_team_option = _menu_option(play_panel, "Сторона", [0, 1], {0: "Чёрные (T)", 1: "Белые (CT)"}, 150)
	_bots_option = _menu_option(play_panel, "Боты", [2, 4], {2: "3 на команду", 4: "5 на команду"}, 210)
	_button(play_panel, "Начать матч", Rect2(25, 285, 300, 58), _on_start_pressed)
	_button(play_panel, "Сбросить настройки", Rect2(350, 285, 300, 58), func() -> void: SettingsManager.reset_all(); game.apply_graphics_settings())
	stats_panel = _panel(main_menu, Rect2(430, 90, 760, 540))
	stats_panel.visible = false
	_label(stats_panel, "Статистика", Rect2(25, 18, 500, 40), 28)
	_label(stats_panel, _stats_text(), Rect2(25, 85, 690, 350), 22)
	_button(stats_panel, "Назад", Rect2(25, 450, 200, 52), func() -> void: stats_panel.visible = false)


func _menu_option(parent: Control, title: String, values: Array, names: Dictionary, y: float) -> OptionButton:
	_label(parent, title, Rect2(25, y, 180, 36), 20)
	var option := OptionButton.new()
	option.position = Vector2(210, y)
	option.size = Vector2(480, 40)
	for i in values.size():
		option.add_item(str(names.get(values[i], str(values[i]))), i)
	parent.add_child(option)
	return option


func _stats_text() -> String:
	return "Убийства: %d\nСмерти: %d\nХедшоты: %d\nПобеды: %d\nМатчи: %d\nУстановки C4: %d\nРазминирования: %d" % [
		SettingsManager.get_stat("kills"), SettingsManager.get_stat("deaths"), SettingsManager.get_stat("headshots"),
		SettingsManager.get_stat("wins"), SettingsManager.get_stat("matches"), SettingsManager.get_stat("plants"), SettingsManager.get_stat("defuses")
	]


func _on_play_pressed() -> void:
	play_panel.visible = not play_panel.visible
	stats_panel.visible = false


func _on_start_pressed() -> void:
	var map_ids: Array = MapBuilder.MAP_IDS
	var modes: Array = ["competitive", "duo", "deathmatch", "arms_race"]
	var teams: Array = [0, 1]
	var bots: Array = [2, 4]
	var config := {
		"map": map_ids[_map_option.selected],
		"mode": modes[_mode_option.selected],
		"team": teams[_team_option.selected],
		"bots": bots[_bots_option.selected]
	}
	play_panel.visible = false
	game.start_match(config)


func _show_stats() -> void:
	stats_panel.visible = true
	play_panel.visible = false


func _build_game_hud() -> void:
	game_hud = _full_control()
	game_hud.visible = false
	radar = Control.new()
	radar.position = Vector2(20, 20)
	radar.size = Vector2(180, 180)
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.draw.connect(_draw_radar.bind(radar))
	game_hud.add_child(radar)
	_label(game_hud, "Радар", Rect2(28, 202, 160, 25), 15)
	timer_label = _label(game_hud, "1:55", Rect2(540, 18, 200, 42), 30)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label = _label(game_hud, "0 : 0", Rect2(540, 58, 200, 32), 24)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	team_label = _label(game_hud, "", Rect2(400, 92, 480, 60), 16)
	team_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	killfeed = VBoxContainer.new()
	killfeed.position = Vector2(960, 20)
	killfeed.size = Vector2(300, 220)
	killfeed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.add_child(killfeed)
	crosshair = _full_control(game_hud)
	crosshair.draw.connect(_draw_crosshair.bind(crosshair))
	viewmodel_display = TextureRect.new()
	viewmodel_display.position = Vector2(760, 350)
	viewmodel_display.size = Vector2(480, 270)
	viewmodel_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewmodel_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	viewmodel_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.add_child(viewmodel_display)
	hp_label = _label(game_hud, "HP 100", Rect2(24, 610, 220, 38), 26)
	armor_label = _label(game_hud, "Броня 0", Rect2(24, 650, 220, 30), 18)
	money_label = _label(game_hud, "$800", Rect2(24, 680, 220, 30), 22)
	callout_label = _label(game_hud, "A2 — Арка", Rect2(220, 205, 300, 28), 17)
	chat = VBoxContainer.new()
	chat.position = Vector2(24, 445)
	chat.size = Vector2(520, 150)
	chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.add_child(chat)
	ammo_label = _label(game_hud, "30 / 90", Rect2(1050, 620, 210, 42), 28)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slots_label = _label(game_hud, "1 2 3 4 5", Rect2(1010, 665, 250, 30), 17)
	slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	interaction_bar = ProgressBar.new()
	interaction_bar.position = Vector2(440, 565)
	interaction_bar.size = Vector2(400, 24)
	interaction_bar.max_value = 1.0
	interaction_bar.visible = false
	game_hud.add_child(interaction_bar)
	interaction_label = _label(game_hud, "", Rect2(440, 535, 400, 28), 18)
	interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_banner = _label(game_hud, "", Rect2(240, 250, 800, 100), 38)
	round_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_banner.visible = false
	match_banner = _label(game_hud, "", Rect2(240, 250, 800, 100), 38)
	match_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match_banner.visible = false
	fps_label = _label(game_hud, "", Rect2(1080, 90, 180, 30), 16)
	scoreboard = _panel(game_hud, Rect2(290, 120, 700, 450))
	scoreboard.visible = false
	score_grid = GridContainer.new()
	score_grid.columns = 7
	score_grid.position = Vector2(20, 55)
	score_grid.size = Vector2(660, 360)
	scoreboard.add_child(score_grid)
	_label(scoreboard, "TAB — счёт матча", Rect2(20, 15, 500, 30), 22)


func _build_touch_controls() -> void:
	touch_root = _full_control()
	touch_root.visible = false
	joystick_base = Panel.new()
	joystick_base.position = Vector2(35, 510)
	joystick_base.size = Vector2(150, 150)
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.25, 0.3, 0.25)
	style.set_corner_radius_all(75)
	joystick_base.add_theme_stylebox_override("panel", style)
	touch_root.add_child(joystick_base)
	joystick_knob = Panel.new()
	joystick_knob.size = Vector2(60, 60)
	joystick_knob.position = joystick_base.position + joystick_base.size * 0.5 - joystick_knob.size * 0.5
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.7, 0.8, 0.9, 0.5)
	knob_style.set_corner_radius_all(30)
	joystick_knob.add_theme_stylebox_override("panel", knob_style)
	touch_root.add_child(joystick_knob)
	_touch_button("fire", "ОГОНЬ", Rect2(1080, 500, 150, 100))
	_touch_button("fire_left", "ОГОНЬ", Rect2(210, 350, 120, 80))
	_touch_button("zoom", "ЗУМ", Rect2(1080, 400, 110, 70))
	_touch_button("reload", "ПЕРЕЗАРЯДКА", Rect2(900, 590, 160, 60))
	_touch_button("crouch", "ПРИСЕСТЬ", Rect2(900, 510, 160, 60))
	_touch_button("jump", "ПРЫЖОК", Rect2(730, 610, 140, 60))
	_touch_button("grenade", "ГРАНАТА", Rect2(730, 530, 140, 60))
	_touch_button("walk", "ТИХИЙ ШАГ", Rect2(400, 470, 140, 50))
	_touch_button("drop", "ВЫБРОС", Rect2(560, 470, 150, 50))
	_touch_button("interact", "ДЕЙСТВИЕ", Rect2(560, 610, 150, 60))
	_touch_button("buy", "ЗАКУПКА", Rect2(560, 530, 150, 60))
	_touch_button("inspect", "ОСМОТР", Rect2(400, 610, 140, 60))
	_touch_button("radio", "РАДИО", Rect2(400, 530, 140, 60))
	_touch_button("heavy", "СИЛЬНЫЙ УДАР", Rect2(250, 530, 140, 60))
	_touch_button("camera", "1/3 ЛИЦО", Rect2(250, 610, 140, 60))
	_touch_button("pause", "ПАУЗА", Rect2(1160, 20, 100, 50))
	_apply_hud_layout()


func _touch_button(action: String, text: String, rect: Rect2) -> void:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.modulate = Color(1, 1, 1, 0.48)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_theme_font_size_override("font_size", 15)
	touch_root.add_child(button)
	touch_buttons.append({"action": action, "button": button})
	if action == "fire_left":
		button.visible = bool(SettingsManager.get_value("dual_fire_button"))


func _build_buy_menu() -> void:
	buy_panel = _panel(root, Rect2(180, 80, 920, 560))
	buy_panel.visible = false
	_label(buy_panel, "Закупка — доступна на спавне / фриз-тайме", Rect2(20, 15, 850, 35), 23)
	buy_grid = GridContainer.new()
	buy_grid.columns = 3
	buy_grid.position = Vector2(20, 65)
	buy_grid.size = Vector2(880, 440)
	buy_panel.add_child(buy_grid)
	_button(buy_panel, "Закрыть (B)", Rect2(20, 500, 220, 45), toggle_buy_menu)


func _build_settings() -> void:
	settings_panel = _panel(root, Rect2(150, 45, 980, 630))
	settings_panel.visible = false
	_label(settings_panel, "Настройки", Rect2(20, 12, 400, 35), 26)
	settings_tabs = TabContainer.new()
	settings_tabs.position = Vector2(20, 55)
	settings_tabs.size = Vector2(940, 510)
	settings_panel.add_child(settings_tabs)
	_build_graphics_tab()
	_build_controls_tab()
	_build_crosshair_tab()
	_build_gameplay_tab()
	_build_audio_tab()
	_button(settings_panel, "Закрыть", Rect2(790, 575, 160, 42), _close_settings)


func _tab(title: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = title
	settings_tabs.add_child(tab)
	return tab


func _row(parent: Control, title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(330, 32)
	row.add_child(label)
	control.custom_minimum_size = Vector2(520, 32)
	row.add_child(control)


func _setting_value(key: String) -> Variant:
	if key.begins_with("crosshair."):
		return SettingsManager.get_crosshair().get(key.trim_prefix("crosshair."), null)
	if key.begins_with("volume_"):
		return SettingsManager.get_volume(key.trim_prefix("volume_"))
	return SettingsManager.get_value(key)


func _slider(parent: Control, title: String, key: String, min_value: float, max_value: float, step: float) -> void:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = float(_setting_value(key))
	slider.value_changed.connect(_on_slider_changed.bind(key))
	_row(parent, title, slider)


func _check(parent: Control, title: String, key: String) -> void:
	var check := CheckBox.new()
	check.text = "Включено"
	check.button_pressed = bool(_setting_value(key))
	check.toggled.connect(_on_check_changed.bind(key))
	_row(parent, title, check)


func _option(parent: Control, title: String, key: String, names: Array) -> void:
	var option := OptionButton.new()
	for name in names:
		option.add_item(str(name))
	option.selected = clampi(int(SettingsManager.get_value(key)), 0, names.size() - 1)
	option.item_selected.connect(_on_option_changed.bind(key))
	_row(parent, title, option)


func _build_graphics_tab() -> void:
	var tab := _tab("Графика")
	_slider(tab, "Масштаб 3D-разрешения", "scale_3d", 0.5, 1.5, 0.05)
	_option(tab, "Качество теней", "shadows", ["Выкл", "Низкое 512", "Среднее 1024", "Высокое 2048"])
	_option(tab, "Качество текстур", "tex_quality", ["Низкое 128", "Среднее 256", "Высокое 512"])
	_check(tab, "Мипмапы", "mipmaps")
	_slider(tab, "Анизотропия", "anisotropy", 1.0, 16.0, 1.0)
	_slider(tab, "Дальность прорисовки", "draw_distance", 50.0, 500.0, 10.0)
	_option(tab, "Частицы и осколки", "particles", ["Низкое", "Среднее", "Высокое"])
	_option(tab, "Сглаживание", "msaa", ["Выкл", "2x", "4x"])
	_slider(tab, "FOV", "fov", 60.0, 110.0, 1.0)
	_option(tab, "Лимит FPS", "fps_limit", ["30", "60", "Без лимита"])
	_check(tab, "Счётчик FPS / Frame Time", "show_fps")
	_option(tab, "Вид камеры", "default_view", ["От первого лица", "От третьего лица"])
	_check(tab, "Оружие в левой руке", "left_handed")


func _build_controls_tab() -> void:
	var tab := _tab("Управление")
	_slider(tab, "Чувствительность X", "sens_x", 0.1, 3.0, 0.05)
	_slider(tab, "Чувствительность Y", "sens_y", 0.1, 3.0, 0.05)
	_slider(tab, "Чувствительность в зуме", "zoom_sens", 0.05, 1.0, 0.05)
	_slider(tab, "Аим-ассист", "aim_assist", 0.0, 100.0, 1.0)
	_check(tab, "Авто-стрельба по наведению", "aimbot")
	_slider(tab, "Задержка авто-стрельбы, мс", "aimbot_delay", 0.0, 500.0, 10.0)
	_option(tab, "Тип джойстика", "joystick_type", ["Плавающий", "Фиксированный"])
	_check(tab, "Присед — переключатель", "crouch_toggle")
	_check(tab, "Вторая кнопка огня слева", "dual_fire_button")
	_check(tab, "Инверсия Y", "invert_y")
	_check(tab, "Прицеливание гироскопом", "gyro")
	_button(tab, "Редактор раскладки HUD", Rect2(0, 0, 330, 40), _open_layout_editor)


func _build_crosshair_tab() -> void:
	var tab := _tab("Прицел")
	_check(tab, "Динамический разброс", "crosshair.dynamic")
	_slider(tab, "Длина линий", "crosshair.length", 1.0, 30.0, 1.0)
	_slider(tab, "Толщина", "crosshair.thickness", 1.0, 6.0, 0.5)
	_slider(tab, "Зазор", "crosshair.gap", 0.0, 30.0, 1.0)
	_check(tab, "Центральная точка", "crosshair.dot")
	_check(tab, "Чёрная обводка", "crosshair.outline")
	var colors := OptionButton.new()
	for i in _crosshair_colors.size():
		colors.add_item(["Зелёный", "Голубой", "Жёлтый", "Красный", "Белый", "Фиолетовый"][i])
	colors.item_selected.connect(_on_crosshair_color)
	_row(tab, "Цвет", colors)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(520, 130)
	preview.draw.connect(_draw_crosshair_preview.bind(preview))
	_row(tab, "Живое превью", preview)


func _build_gameplay_tab() -> void:
	var tab := _tab("Матч")
	_option(tab, "Сложность ботов", "bot_difficulty", ["Лёгкая", "Средняя", "Сложная", "Киберспорт"])
	_slider(tab, "Раунды до победы", "rounds_to_win", 3.0, 25.0, 2.0)
	_slider(tab, "Длительность раунда", "round_time", 60.0, 300.0, 5.0)
	_slider(tab, "Стартовые деньги", "start_money", 800.0, 10000.0, 100.0)
	_check(tab, "Дружественный огонь", "friendly_fire")
	_check(tab, "Трассеры пуль", "tracers")
	_check(tab, "Чат коллаутов", "show_callouts")
	_check(tab, "Автоподбор оружия", "auto_pickup")


func _build_audio_tab() -> void:
	var tab := _tab("Звук")
	for bus in ["Master", "SFX", "Radio", "UI_Music"]:
		_slider(tab, "Громкость " + bus, "volume_" + bus, 0.0, 1.0, 0.01)


func _build_pause_menu() -> void:
	pause_panel = _panel(root, Rect2(440, 170, 400, 360))
	pause_panel.visible = false
	_label(pause_panel, "Пауза", Rect2(20, 20, 350, 45), 30)
	_button(pause_panel, "Продолжить", Rect2(20, 90, 350, 52), _resume)
	_button(pause_panel, "Настройки", Rect2(20, 155, 350, 52), _open_settings)
	_button(pause_panel, "В главное меню", Rect2(20, 220, 350, 52), _to_menu)
	radio_panel = _panel(root, Rect2(390, 180, 500, 350))
	radio_panel.visible = false
	_label(radio_panel, "Радио-команды", Rect2(20, 15, 450, 35), 24)
	var commands := [["A", "Идём на A"], ["B", "Идём на B"], ["follow", "За мной"], ["hold", "Держать позицию"], ["help", "Нужна помощь"]]
	for i in commands.size():
		_button(radio_panel, commands[i][1], Rect2(20, 65 + i * 52, 450, 42), _on_radio_command.bind(commands[i][0]))
	layout_panel = _panel(root, Rect2(350, 100, 580, 500))
	layout_panel.visible = false
	_label(layout_panel, "Редактор раскладки: перетаскивайте кнопки пальцем", Rect2(20, 15, 540, 55), 20)
	_layout_action = OptionButton.new()
	_layout_action.position = Vector2(20, 80)
	_layout_action.size = Vector2(530, 40)
	for entry in touch_buttons:
		_layout_action.add_item(entry["action"])
	_layout_action.item_selected.connect(_on_layout_action_selected)
	layout_panel.add_child(_layout_action)
	_label(layout_panel, "Размер", Rect2(20, 140, 150, 30), 18)
	_layout_size = HSlider.new()
	_layout_size.position = Vector2(180, 140)
	_layout_size.size = Vector2(370, 30)
	_layout_size.min_value = 0.5
	_layout_size.max_value = 2.0
	_layout_size.step = 0.05
	_layout_size.value_changed.connect(_on_layout_size)
	layout_panel.add_child(_layout_size)
	_label(layout_panel, "Прозрачность", Rect2(20, 190, 150, 30), 18)
	_layout_alpha = HSlider.new()
	_layout_alpha.position = Vector2(180, 190)
	_layout_alpha.size = Vector2(370, 30)
	_layout_alpha.min_value = 0.1
	_layout_alpha.max_value = 1.0
	_layout_alpha.step = 0.05
	_layout_alpha.value = 0.5
	_layout_alpha.value_changed.connect(_on_layout_alpha)
	layout_panel.add_child(_layout_alpha)
	_button(layout_panel, "Сохранить", Rect2(20, 250, 250, 48), _save_layout)
	_button(layout_panel, "Сбросить", Rect2(290, 250, 250, 48), _reset_layout)
	_button(layout_panel, "Готово", Rect2(20, 315, 250, 48), _close_layout_editor)


func _build_overlays() -> void:
	orientation_overlay = _full_control()
	var orientation_bg := ColorRect.new()
	orientation_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	orientation_bg.color = Color(0.02, 0.02, 0.03, 0.98)
	orientation_overlay.add_child(orientation_bg)
	_label(orientation_overlay, "Поверни телефон", Rect2(200, 300, 880, 100), 42).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash_overlay = ColorRect.new()
	flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_overlay.color = Color(1, 1, 1, 0)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_overlay)
	blind_overlay = ColorRect.new()
	blind_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blind_overlay.color = Color(0, 0, 0, 0)
	blind_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(blind_overlay)
	scope_overlay = _full_control()
	var scope_bg := ColorRect.new()
	scope_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope_bg.color = Color(0, 0, 0, 0.88)
	scope_overlay.add_child(scope_bg)
	_label(scope_overlay, "AWP  |  2.5x / 5x", Rect2(440, 330, 400, 50), 28).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scope_overlay.visible = false


func show_main_menu() -> void:
	main_menu.visible = true
	game_hud.visible = false
	touch_root.visible = false
	settings_panel.visible = false
	buy_panel.visible = false
	pause_panel.visible = false
	play_panel.visible = false
	stats_panel.visible = false
	scoreboard.visible = false
	scope_overlay.visible = false
	viewmodel_display.visible = false
	layout_panel.visible = false
	radio_panel.visible = false
	layout_editor = false
	flash_overlay.color.a = 0.0
	blind_overlay.color.a = 0.0


func show_game() -> void:
	main_menu.visible = false
	game_hud.visible = true
	touch_root.visible = true
	round_banner.visible = false
	match_banner.visible = false
	refresh_buy_menu()


func update_hud() -> void:
	if game == null or game.local_player == null or not is_instance_valid(game.local_player):
		return
	var player := game.local_player
	if buy_panel.visible and (not player.alive or game.state not in [GameEngine.GameState.FREEZE, GameEngine.GameState.LIVE] or (game.game_mode != GameEngine.MODE_DEATHMATCH and game.state == GameEngine.GameState.LIVE and game.map_builder != null and not game.map_builder.in_spawn_zone(player.team, player.global_position, game.side_swap))):
		buy_panel.visible = false
	hp_label.text = "HP %d" % player.health
	armor_label.text = "Броня %d%s" % [player.armor, " + Шлем" if player.has_helmet else ""]
	money_label.text = "$%d" % game.economy.get_money(player)
	if player.weapons != null:
		ammo_label.text = "%d / %d" % [player.weapons.ammo_in_mag(), player.weapons.reserve()]
		slots_label.text = _slots_text(player)
	timer_label.text = "%d:%02d" % [int(maxf(game.round_time, 0.0)) / 60, int(maxf(game.round_time, 0.0)) % 60]
	score_label.text = "%d : %d" % [game.score[0], game.score[1]]
	team_label.text = _team_status_text()
	callout_label.text = game.map_builder.current_callout(player.global_position) if game.map_builder != null else ""
	fps_label.visible = bool(SettingsManager.get_value("show_fps"))
	if fps_label.visible:
		fps_label.text = "%d FPS  %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)]
	scope_overlay.visible = player.weapons != null and player.weapons.zoom_active and player.weapons.current_id == "awp"
	crosshair.visible = not scope_overlay.visible
	if player.weapons != null:
		var viewport := player.weapons.get_viewmodel_viewport()
		if viewport != null:
			viewmodel_display.texture = viewport.get_texture()
	viewmodel_display.visible = player.weapons != null and not player.third_person and not scope_overlay.visible
	radar.queue_redraw()
	crosshair.queue_redraw()
	if scoreboard.visible:
		_refresh_scoreboard()


func _slots_text(player: PlayerController) -> String:
	var result := ""
	for id in player.weapons.owned:
		result += "%s " % str(WeaponSystem.WEAPONS[id]["slot"])
	return result


func _team_status_text() -> String:
	var t := ""
	var ct := ""
	for fighter in game.fighters:
		if fighter.team == 0:
			t += "%s %d  " % [fighter.figure_kind, fighter.health] if fighter.alive else ""
		else:
			ct += "%s %d  " % [fighter.figure_kind, fighter.health] if fighter.alive else ""
	return "ЧЁРНЫЕ: " + t + "\nБЕЛЫЕ: " + ct


func _radar_point(center: Vector2, world: Vector2, bounds: Rect2, scale_factor: float, radius: float) -> Vector2:
	var point := center + (world - bounds.get_center()) * scale_factor
	var offset := point - center
	if offset.length() > radius:
		point = center + offset.normalized() * radius
	return point


func _draw_radar(control: Control) -> void:
	var center := control.size * 0.5
	var radius := minf(center.x, center.y) - 4.0
	control.draw_circle(center, radius, Color(0.03, 0.08, 0.06, 0.85))
	control.draw_arc(center, radius, 0.0, TAU, 64, Color(0.4, 0.8, 0.5), 2.0)
	if game.map_builder == null:
		return
	var bounds: Rect2 = game.map_builder.radar_bounds
	var scale_factor := minf((radius * 2.0) / bounds.size.x, (radius * 2.0) / bounds.size.y)
	for rect in game.map_builder.radar_rects:
		var pos: Vector2 = rect["pos"]
		var size: Vector2 = rect["size"]
		var top_left := center + (pos - bounds.get_center() - size * 0.5) * scale_factor
		var rect_size := size * scale_factor
		var corners := [top_left, top_left + Vector2(rect_size.x, 0.0), top_left + rect_size, top_left + Vector2(0.0, rect_size.y)]
		var inside := true
		for corner in corners:
			if corner.distance_to(center) > radius:
				inside = false
				break
		if inside:
			control.draw_rect(Rect2(top_left, rect_size), Color(0.35, 0.5, 0.4, 0.8), true)
	for site in game.map_builder.sites.keys():
		var site_pos: Vector3 = game.map_builder.sites[site]["pos"]
		var point := _radar_point(center, Vector2(site_pos.x, site_pos.z), bounds, scale_factor, radius)
		control.draw_circle(point, 9.0, Color(0.9, 0.75, 0.2, 0.8))
		control.draw_string(ThemeDB.fallback_font, point + Vector2(-5, 5), site, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if game.local_player == null:
		return
	var player := game.local_player
	var player_point := _radar_point(center, Vector2(player.global_position.x, player.global_position.z), bounds, scale_factor, radius)
	var forward := Vector2(-sin(player.yaw), -cos(player.yaw))
	var side := Vector2(forward.y, -forward.x)
	control.draw_colored_polygon(PackedVector2Array([player_point + forward * 10.0, player_point - forward * 5.0 + side * 5.0, player_point - forward * 5.0 - side * 5.0]), Color(0.3, 1.0, 0.4))
	for fighter in game.fighters:
		if fighter == player or not fighter.alive:
			continue
		var distance := player.global_position.distance_to(fighter.global_position)
		if fighter.team != player.team and (distance > 25.0 or ((player.walking or player.crouching) and distance > 8.0)):
			continue
		var point := _radar_point(center, Vector2(fighter.global_position.x, fighter.global_position.z), bounds, scale_factor, radius)
		control.draw_circle(point, 4.0, Color(0.3, 1.0, 0.4) if fighter.team == player.team else Color(1.0, 0.25, 0.2))
	if game.planted_bomb != null and is_instance_valid(game.planted_bomb):
		var bomb_pos: Vector3 = game.planted_bomb.global_position
		var point := _radar_point(center, Vector2(bomb_pos.x, bomb_pos.z), bounds, scale_factor, radius)
		control.draw_circle(point, 6.0, Color.RED)


func _draw_crosshair(control: Control) -> void:
	var settings: Dictionary = SettingsManager.get_crosshair()
	var center := control.size * 0.5
	var gap := float(settings["gap"])
	if bool(settings["dynamic"]) and game.local_player != null:
		gap += clampf(game.local_player.velocity.length() * 0.7, 0.0, 14.0)
	var length := float(settings["length"])
	var thickness := float(settings["thickness"])
	var color: Color = settings["color"]
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var from: Vector2 = center + direction * gap
		var to: Vector2 = center + direction * (gap + length)
		if bool(settings["outline"]):
			control.draw_line(from, to, Color.BLACK, thickness + 2.0)
		control.draw_line(from, to, color, thickness)
	if bool(settings["dot"]):
		control.draw_circle(center, thickness * 0.65, color)
	if _hitmarker_time > 0.0:
		var hit_color := Color(1.0, 0.2, 0.2) if _hitmarker_headshot else Color.WHITE
		for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			control.draw_line(center + direction * 8.0, center + direction * 18.0, hit_color, 3.0)
	if _damage_time > 0.0 and game.local_player != null:
		var forward := Vector2(-sin(game.local_player.yaw), -cos(game.local_player.yaw))
		var angle := _damage_direction.angle() - forward.angle() - PI * 0.5
		control.draw_arc(center, 100.0, angle - 0.35, angle + 0.35, 20, Color(1, 0.1, 0.1, _damage_time), 6.0)


func _draw_crosshair_preview(control: Control) -> void:
	var settings: Dictionary = SettingsManager.get_crosshair()
	var center := control.size * 0.5
	var color: Color = settings["color"]
	var gap := float(settings["gap"])
	var length := float(settings["length"])
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		control.draw_line(center + direction * gap, center + direction * (gap + length), color, float(settings["thickness"]))
	if bool(settings["dot"]):
		control.draw_circle(center, 2.0, color)


func add_killfeed(killer: PlayerController, victim: PlayerController, weapon_name: String, headshot: bool) -> void:
	var text := "%s [%s%s] %s" % [killer.display_name, weapon_name, " HEAD" if headshot else "", victim.display_name]
	var label := _label(killfeed, text, Rect2(0, 0, 300, 26), 16)
	_kill_entries.append(label)
	while _kill_entries.size() > 5:
		var old: Label = _kill_entries.pop_front()
		old.queue_free()
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		if is_instance_valid(label):
			label.queue_free()
		_kill_entries.erase(label)
	)


func add_chat(sender: String, text: String, voice: bool) -> void:
	if not bool(SettingsManager.get_value("show_callouts")) and voice:
		return
	var prefix := "🎤 " if voice else ""
	var label := _label(chat, prefix + sender + ": " + text, Rect2(0, 0, 520, 24), 16)
	_chat_entries.append(label)
	while _chat_entries.size() > 5:
		_chat_entries.pop_front().queue_free()
	get_tree().create_timer(7.0).timeout.connect(func() -> void:
		if is_instance_valid(label):
			label.queue_free()
		_chat_entries.erase(label)
	)


func show_hitmarker(headshot: bool) -> void:
	_hitmarker_time = 0.18
	_hitmarker_headshot = headshot


func show_damage_direction(direction: Vector3) -> void:
	_damage_direction = Vector2(direction.x, direction.z)
	_damage_time = 1.0


func flash_screen(duration: float) -> void:
	_flash_time = maxf(_flash_time, duration)
	flash_overlay.visible = true


func set_blind_overlay(value: float) -> void:
	blind_overlay.color.a = clampf(value, 0.0, 1.0) * 0.88


func shake_camera(amount: float) -> void:
	_shake = maxf(_shake, amount)


func set_interaction_progress(value: float, text: String) -> void:
	interaction_bar.visible = value > 0.0
	interaction_bar.value = value
	interaction_label.text = text
	interaction_label.visible = value > 0.0


func show_round_end(winner: int, reason: String, mvp: PlayerController) -> void:
	var mvp_text := ""
	if mvp != null:
		mvp_text = "\nMVP: %s — %d очков" % [mvp.display_name, mvp.score]
	round_banner.text = "ROUND WIN — %s ПОБЕДИЛИ\n%s%s" % [GameEngine.TEAM_NAMES[winner], reason, mvp_text]
	round_banner.visible = true


func show_match_end(winner: int) -> void:
	match_banner.text = "МАТЧ ЗАВЕРШЁН — %s" % GameEngine.TEAM_NAMES[winner]
	match_banner.visible = true


func toggle_buy_menu() -> void:
	if game.state not in [GameEngine.GameState.FREEZE, GameEngine.GameState.LIVE]:
		return
	buy_panel.visible = not buy_panel.visible
	if buy_panel.visible:
		refresh_buy_menu()


func refresh_buy_menu() -> void:
	if buy_grid == null:
		return
	for child in buy_grid.get_children():
		child.queue_free()
	for id in WeaponSystem.WEAPONS.keys():
		if id == "knife_gold":
			continue
		var weapon: Dictionary = WeaponSystem.WEAPONS[id]
		var button := Button.new()
		button.text = "%s\n$%d" % [weapon["name"], weapon["price"]]
		button.custom_minimum_size = Vector2(275, 62)
		button.disabled = not game.economy.can_buy(game.local_player, id) if game.local_player != null else true
		button.pressed.connect(_on_buy_item.bind(id))
		buy_grid.add_child(button)
	for id in EconomySystem.GEAR.keys():
		var gear: Dictionary = EconomySystem.GEAR[id]
		var button := Button.new()
		button.text = "%s\n$%d" % [gear["name"], gear["price"]]
		button.custom_minimum_size = Vector2(275, 62)
		button.disabled = not game.economy.can_buy(game.local_player, id) if game.local_player != null else true
		button.pressed.connect(_on_buy_item.bind(id))
		buy_grid.add_child(button)


func _on_buy_item(id: String) -> void:
	game.request_buy(id)
	refresh_buy_menu()


func toggle_scoreboard(show: bool) -> void:
	scoreboard.visible = show
	if show:
		_refresh_scoreboard()


func _refresh_scoreboard() -> void:
	for child in score_grid.get_children():
		child.queue_free()
	for title in ["Игрок", "Фигура", "K", "D", "A", "Счёт", "Деньги"]:
		_label(score_grid, title, Rect2(0, 0, 90, 25), 16)
	for fighter in game.fighters:
		for value in [fighter.display_name, fighter.figure_kind, str(fighter.kills), str(fighter.deaths), str(fighter.assists), str(fighter.score), str(game.economy.get_money(fighter))]:
			_label(score_grid, str(value), Rect2(0, 0, 90, 25), 16)


func toggle_pause() -> void:
	game.toggle_pause()
	pause_panel.visible = game.state == GameEngine.GameState.PAUSED


func _resume() -> void:
	if game.state == GameEngine.GameState.PAUSED:
		game.toggle_pause()
	pause_panel.visible = false


func _to_menu() -> void:
	game.return_to_menu()
	show_main_menu()


func _open_settings() -> void:
	settings_panel.visible = true


func _close_settings() -> void:
	settings_panel.visible = false


func _on_slider_changed(value: float, key: String) -> void:
	if key.begins_with("volume_"):
		SettingsManager.set_volume(key.trim_prefix("volume_"), value)
	elif key.begins_with("crosshair."):
		var crosshair_settings: Dictionary = SettingsManager.get_crosshair().duplicate(true)
		crosshair_settings[key.trim_prefix("crosshair.")] = value
		SettingsManager.set_crosshair(crosshair_settings)
		crosshair.queue_redraw()
	else:
		SettingsManager.set_value(key, value)
		if key in ["scale_3d", "shadows", "msaa", "fps_limit", "draw_distance", "fov", "anisotropy"]:
			game.apply_graphics_settings()


func _on_check_changed(pressed: bool, key: String) -> void:
	if key.begins_with("crosshair."):
		var crosshair_settings: Dictionary = SettingsManager.get_crosshair().duplicate(true)
		crosshair_settings[key.trim_prefix("crosshair.")] = pressed
		SettingsManager.set_crosshair(crosshair_settings)
		crosshair.queue_redraw()
	else:
		SettingsManager.set_value(key, pressed)
		if key == "dual_fire_button":
			for entry in touch_buttons:
				if entry["action"] == "fire_left":
					entry["button"].visible = pressed
		if key in ["mipmaps", "anisotropy"]:
			game.apply_graphics_settings()
		if key == "left_handed" and game.local_player != null and game.local_player.weapons != null:
			game.local_player.weapons._rebuild_viewmodel()


func _on_option_changed(index: int, key: String) -> void:
	var values := {
		"shadows": [0, 1, 2, 3], "tex_quality": [0, 1, 2], "particles": [0, 1, 2],
		"msaa": [0, 1, 2], "fps_limit": [0, 1, 2], "default_view": [0, 1],
		"joystick_type": [0, 1], "bot_difficulty": [0, 1, 2, 3]
	}
	if values.has(key):
		SettingsManager.set_value(key, values[key][index])
	if key in ["shadows", "msaa", "fps_limit"]:
		game.apply_graphics_settings()
	if key == "default_view" and game.local_player != null:
		game.local_player.third_person = index == 1
		game.local_player._apply_camera_mode()


func _on_crosshair_color(index: int) -> void:
	var crosshair_settings: Dictionary = SettingsManager.get_crosshair().duplicate(true)
	crosshair_settings["color"] = _crosshair_colors[index]
	SettingsManager.set_crosshair(crosshair_settings)
	crosshair.queue_redraw()


func _on_radio_command(command: String) -> void:
	game.radio_command(command)
	radio_panel.visible = false


func _open_layout_editor() -> void:
	layout_editor = true
	settings_panel.visible = false
	pause_panel.visible = false
	if game.state == GameEngine.GameState.MENU:
		main_menu.visible = false
		game_hud.visible = true
		touch_root.visible = true
	layout_panel.visible = true


func _close_layout_editor() -> void:
	layout_editor = false
	layout_panel.visible = false
	if game.state == GameEngine.GameState.MENU:
		game_hud.visible = false
		touch_root.visible = false
		main_menu.visible = true


func _on_layout_action_selected(index: int) -> void:
	layout_selected = index
	var entry: Dictionary = touch_buttons[index]
	_layout_size.set_value_no_signal(float(entry["button"].size.x) / 150.0)
	_layout_alpha.set_value_no_signal(entry["button"].modulate.a)


func _on_layout_size(value: float) -> void:
	if layout_selected >= touch_buttons.size():
		return
	var button: Button = touch_buttons[layout_selected]["button"]
	button.size = Vector2(150.0 * value, 60.0 * value)


func _on_layout_alpha(value: float) -> void:
	if layout_selected >= touch_buttons.size():
		return
	(touch_buttons[layout_selected]["button"] as Button).modulate.a = value


func _save_layout() -> void:
	var layout: Dictionary = {}
	for entry in touch_buttons:
		var button: Button = entry["button"]
		layout[entry["action"]] = {"pos": button.position, "size": button.size, "alpha": button.modulate.a}
	SettingsManager.set_value("hud_layout", layout)
	layout_editor = false
	layout_panel.visible = false


func _reset_layout() -> void:
	SettingsManager.set_value("hud_layout", {})
	_apply_hud_layout()


func _apply_hud_layout() -> void:
	var layout: Dictionary = SettingsManager.get_value("hud_layout")
	for entry in touch_buttons:
		var action := str(entry["action"])
		if not layout.has(action):
			continue
		var data: Dictionary = layout[action]
		var button: Button = entry["button"]
		button.position = data["pos"]
		button.size = data["size"]
		button.modulate.a = float(data["alpha"])


func _process(delta: float) -> void:
	if root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	orientation_overlay.visible = viewport_size.y > viewport_size.x
	if _hitmarker_time > 0.0:
		_hitmarker_time -= delta
	if _damage_time > 0.0:
		_damage_time -= delta
	if _flash_time > 0.0:
		_flash_time = maxf(_flash_time - delta, 0.0)
		flash_overlay.color.a = clampf(_flash_time, 0.0, 1.0) * 0.85
		if _flash_time <= 0.0:
			flash_overlay.visible = false
	if game != null and game.local_player != null and is_instance_valid(game.local_player):
		if game.local_player.blind_timer <= 0.0:
			blind_overlay.color.a = 0.0
		if _shake > 0.0 and game.local_player.camera != null:
			_shake = maxf(_shake - delta * 2.0, 0.0)
			game.local_player.camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.08
			game.local_player.camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.08


func _input(event: InputEvent) -> void:
	if not _touch_game_active():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touch_start(touch)
		else:
			_touch_end(touch)
	elif event is InputEventScreenDrag:
		_touch_drag(event as InputEventScreenDrag)


func _touch_game_active() -> bool:
	if game == null or not game_hud.visible or buy_panel.visible or settings_panel.visible or pause_panel.visible or radio_panel.visible:
		return false
	if layout_panel.visible and not layout_editor:
		return false
	return layout_editor or game.state in [GameEngine.GameState.FREEZE, GameEngine.GameState.LIVE]


func _touch_start(touch: InputEventScreenTouch) -> void:
	if layout_editor:
		for entry in touch_buttons:
			var button: Button = entry["button"]
			if button.get_global_rect().has_point(touch.position):
				_layout_drag_action = str(entry["action"])
				return
	for entry in touch_buttons:
		var button: Button = entry["button"]
		if button.visible and button.get_global_rect().has_point(touch.position):
			_touch_actions[touch.index] = str(entry["action"])
			_set_touch_action(str(entry["action"]), true)
			return
	var viewport_size := get_viewport().get_visible_rect().size
	if touch.position.x < viewport_size.x * 0.45:
		var floating := int(SettingsManager.get_value("joystick_type")) == 0
		if floating or joystick_base.get_global_rect().has_point(touch.position):
			_move_touch = touch.index
			_joystick_center = touch.position if floating else joystick_base.position + joystick_base.size * 0.5
			_update_joystick(touch.position)
			return
	if touch.position.x > viewport_size.x * 0.35:
		_look_touch = touch.index
		_look_last = touch.position


func _touch_drag(event: InputEventScreenDrag) -> void:
	if not _layout_drag_action.is_empty():
		for entry in touch_buttons:
			if entry["action"] == _layout_drag_action:
				(entry["button"] as Button).position += event.relative
				return
	if event.index == _move_touch:
		_update_joystick(event.position)
	elif event.index == _look_touch and game.local_player != null:
		game.local_player.add_look_delta((event.position - _look_last) * 1.15)
		_look_last = event.position


func _touch_end(touch: InputEventScreenTouch) -> void:
	if _touch_actions.has(touch.index):
		_set_touch_action(str(_touch_actions[touch.index]), false)
		_touch_actions.erase(touch.index)
	if touch.index == _move_touch:
		_move_touch = -1
		_joystick_vector = Vector2.ZERO
		if game.local_player != null:
			game.local_player.move_input = Vector2.ZERO
		_reset_joystick_knob()
	if touch.index == _look_touch:
		_look_touch = -1
	_layout_drag_action = ""


func _update_joystick(position: Vector2) -> void:
	_joystick_vector = ((position - _joystick_center) / 65.0).limit_length(1.0)
	if game.local_player != null:
		game.local_player.move_input = _joystick_vector
	joystick_knob.position = _joystick_center + _joystick_vector * 45.0 - joystick_knob.size * 0.5


func _reset_joystick_knob() -> void:
	joystick_knob.position = joystick_base.position + joystick_base.size * 0.5 - joystick_knob.size * 0.5


func _set_touch_action(action: String, pressed: bool) -> void:
	var player := game.local_player
	if player == null:
		return
	match action:
		"fire", "fire_left":
			player.fire_held = pressed
			if pressed:
				player.fire_pressed = true
		"heavy":
			player.fire_held = pressed
			if pressed:
				player.heavy_attack = true
				player.fire_pressed = true
			else:
				player.heavy_attack = false
		"interact":
			player.touch_interaction_held = pressed
			player.interaction_held = pressed
			if pressed:
				player.interaction_pressed = true
		"crouch":
			if bool(SettingsManager.get_value("crouch_toggle")):
				if pressed:
					player.toggle_crouch()
			else:
				player.touch_crouch_held = pressed
				player.crouch_requested = pressed
		"walk":
			player.touch_walk_held = pressed
			player.walk_requested = pressed
		"drop":
			if pressed:
				player.drop_weapon()
		"jump":
			if pressed:
				player.jump_requested = true
		"reload":
			if pressed:
				player.weapons.start_reload()
		"zoom":
			if pressed:
				player.weapons.toggle_zoom()
		"grenade":
			if pressed:
				player.throw_selected_grenade()
		"inspect":
			if pressed:
				player.weapons.inspect()
		"camera":
			if pressed:
				player.switch_camera()
		"buy":
			if pressed:
				toggle_buy_menu()
		"radio":
			if pressed:
				radio_panel.visible = true
		"pause":
			if pressed:
				toggle_pause()

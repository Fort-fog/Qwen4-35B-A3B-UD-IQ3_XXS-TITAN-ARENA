extends CanvasLayer
## Глобальный UI: HUD, пауза, настройки, экраны победы/поражения.

var game: Node = null
var hud: Control
var flash: ColorRect
var hp_text: Label
var hp_fill: ColorRect
var ar_text: Label
var ar_fill: ColorRect
var ammo_text: Label
var wave_text: Label
var enemies_text: Label
var lives_text: Label
var menu_panel: Control
var settings_panel: Control
var pause_panel: Control
var end_panel: Control
var end_title: Label
var end_stats: Label
var sens_slider: HSlider
var vol_slider: HSlider
var quality_btn: OptionButton

func _ready() -> void:
	hud = $HUD
	flash = $HUD/Flash
	hp_text = $HUD/BottomLeft/HpText
	hp_fill = $HUD/BottomLeft/HpBarBg/HpBarFill
	ar_text = $HUD/BottomLeft/ArText
	ar_fill = $HUD/BottomLeft/ArBarBg/ArBarFill
	ammo_text = $HUD/BottomRight/AmmoText
	wave_text = $HUD/TopCenter/WaveText
	enemies_text = $HUD/TopCenter/EnemiesText
	lives_text = $HUD/TopCenter/LivesText
	menu_panel = $HUD/MenuPanel
	settings_panel = $HUD/SettingsPanel
	pause_panel = $HUD/PausePanel
	end_panel = $HUD/EndPanel
	end_title = $HUD/EndPanel/EndBox/EndTitle
	end_stats = $HUD/EndPanel/EndBox/EndStats
	sens_slider = $HUD/SettingsPanel/SettingsBox/SensSlider
	vol_slider = $HUD/SettingsPanel/SettingsBox/VolSlider
	quality_btn = $HUD/SettingsPanel/SettingsBox/QualityBtn
	for i in 3:
		quality_btn.add_item(["НИЗКОЕ", "СРЕДНЕЕ", "ВЫСОКОЕ"][i])
	quality_btn.selected = int(Manager.settings["quality"])
	hud.visible = false
	hide_all_panels()
	$HUD/MenuPanel/MenuBox/BtnPlay.pressed.connect(_on_play)
	$HUD/MenuPanel/MenuBox/BtnSettings.pressed.connect(_show_settings)
	$HUD/MenuPanel/MenuBox/BtnQuit.pressed.connect(_on_quit)
	$HUD/SettingsPanel/SettingsBox/BackBtn.pressed.connect(_hide_settings)
	$HUD/PausePanel/PauseBox/BtnResume.pressed.connect(_resume)
	$HUD/PausePanel/PauseBox/BtnSettings2.pressed.connect(_show_settings)
	$HUD/PausePanel/PauseBox/BtnRestart.pressed.connect(_restart)
	$HUD/PausePanel/PauseBox/BtnMenu.pressed.connect(_to_menu)
	$HUD/EndPanel/EndBox/BtnRestart2.pressed.connect(_restart)
	$HUD/EndPanel/EndBox/BtnMenu2.pressed.connect(_to_menu)
	sens_slider.value = float(Manager.settings["sens"])
	vol_slider.value = float(Manager.settings["volume"])
	for b in [$HUD/MenuPanel/MenuBox/BtnPlay, $HUD/MenuPanel/MenuBox/BtnSettings,
			$HUD/MenuPanel/MenuBox/BtnQuit, $HUD/SettingsPanel/SettingsBox/BackBtn,
			$HUD/PausePanel/PauseBox/BtnResume, $HUD/PausePanel/PauseBox/BtnSettings2,
			$HUD/PausePanel/PauseBox/BtnRestart, $HUD/PausePanel/PauseBox/BtnMenu,
			$HUD/EndPanel/EndBox/BtnRestart2, $HUD/EndPanel/EndBox/BtnMenu2]:
		b.pressed.connect(func(): Manager.play_ui("click"))
	sens_slider.value_changed.connect(func(v):
		Manager.settings["sens"] = v
		Manager.save_settings())
	vol_slider.value_changed.connect(func(v):
		Manager.settings["volume"] = v
		Manager.apply_settings()
		Manager.save_settings())
	quality_btn.item_selected.connect(func(i):
		Manager.settings["quality"] = i
		Manager.apply_settings()
		Manager.save_settings())
	Manager.load_settings()
	if OS.get_environment("TITAN_SHOT") != "":
		_shot_timer()
	if OS.get_environment("TITAN_UISHOT") != "":
		_uishot_timer()
	if OS.get_environment("TITAN_ENDSHOT") != "":
		_endshot_timer()

func _shot_timer() -> void:
	await get_tree().create_timer(float(OS.get_environment("TITAN_SHOT_AT")) if OS.get_environment("TITAN_SHOT_AT") != "" else 4.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TITAN_SHOT")
	img.save_png(path)
	print("[SHOT] saved ", path)

func attach_game(g: Node) -> void:
	game = g
	hud.visible = true
	hide_all_panels()
	g.wave_started.connect(func(w): wave_text.text = "ВОЛНА %d / %d" % [w, g.total_waves])
	g.enemies_left.connect(func(c): enemies_text.text = "ВРАГИ: %d" % c)
	g.lives_changed.connect(func(l): lives_text.text = "ЖИЗНИ: %d" % l)
	g.victory.connect(func(): show_end(true))
	g.defeat.connect(func(): show_end(false))
	var p: Node = g.player
	p.health_changed.connect(func(hp, mx):
		hp_text.text = "%d" % int(hp)
		hp_fill.size.x = 316.0 * hp / mx)
	p.armor_changed.connect(func(ar, mx):
		ar_text.text = "%d" % int(ar)
		ar_fill.size.x = 316.0 * ar / mx)
	p.ammo_changed.connect(func(c): ammo_text.text = "%d" % c)
	p.hit_flash.connect(_flash_damage)
	p.respawned.connect(func(): pass)

func _flash_damage() -> void:
	var tw := flash.create_tween()
	tw.tween_property(flash, "color", Color(1.0, 0.1, 0.1, 0.32), 0.04)
	tw.tween_property(flash, "color", Color(1.0, 0.1, 0.1, 0.0), 0.3)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if game == null:
			return
		if end_panel.visible:
			return
		if get_tree().paused:
			_resume()
		else:
			_pause()

func _pause() -> void:
	get_tree().paused = true
	pause_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume() -> void:
	get_tree().paused = false
	pause_panel.visible = false
	settings_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func hide_all_panels() -> void:
	for p in [menu_panel, settings_panel, pause_panel, end_panel]:
		p.visible = false

func _show_settings() -> void:
	settings_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _hide_settings() -> void:
	settings_panel.visible = false

func _on_play() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _on_quit() -> void:
	get_tree().quit()

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func show_end(win: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_panel.visible = false
	settings_panel.visible = false
	end_title.text = "ПОБЕДА" if win else "ПОРАЖЕНИЕ"
	end_title.add_theme_color_override("font_color",
		Color(0.3, 1.0, 0.6) if win else Color(1.0, 0.25, 0.3))
	end_stats.text = ("Арена зачищена. Волна %d пройдена." % game.wave) if win else ("Вы пали в бою. Волна %d." % game.wave)
	end_panel.visible = true

func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("[SHOT] saved ", path)

func _uishot_timer() -> void:
	await get_tree().create_timer(3.0).timeout
	_pause()
	await get_tree().create_timer(0.6).timeout
	_save("/tmp/titan_pause.png")

func _endshot_timer() -> void:
	await get_tree().create_timer(3.0).timeout
	show_end(true)
	await get_tree().create_timer(0.6).timeout
	_save("/tmp/titan_end.png")

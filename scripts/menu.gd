extends Node3D
## Главное меню: камера облетает арену, кнопки запуска.

var t := 0.0

@onready var cam: Camera3D = $Camera3D

func _ready() -> void:
	cam.make_current()
	var ar := $Arena
	var tot := 0
	var vis := 0
	for n in ar.find_children("*", "MeshInstance3D"):
		tot += 1
		if n.is_visible_in_tree():
			vis += 1
	print("[MENUDBG] arena children=", ar.get_child_count(), " meshes=", tot, " vis=", vis,
		" cam=", $Camera3D.global_position, " env=", get_tree().current_scene.find_child("WorldEnvironment", true, false))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$MenuUI/BtnPlay.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/game.tscn"))
	$MenuUI/BtnQuit.pressed.connect(func(): get_tree().quit())
	if OS.get_environment("TITAN_MENUTEST") == "1":
		Manager.run_menutest()
	if OS.get_environment("TITAN_MENUSHOT") != "":
		_shot_timer()

func _shot_timer() -> void:
	await get_tree().create_timer(2.5).timeout
	var vc := get_viewport().get_camera_3d()
	print("[MENUSHOT] vc=", (vc.name if vc != null else "NONE"), " pos=", (vc.global_position if vc != null else Vector3.ZERO),
		" orbitcam=", cam.global_position, " current=", cam.is_current())
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("TITAN_SHOT"))
	print("[MENUSHOT] saved")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()

func _process(delta: float) -> void:
	t += delta
	var a := t * 0.1
	cam.global_position = Vector3(sin(a) * 44.0, 17.0 + sin(t * 0.27) * 3.5, cos(a) * 44.0)
	cam.look_at(Vector3(0, 6, 0))

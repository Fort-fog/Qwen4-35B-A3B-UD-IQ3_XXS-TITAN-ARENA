extends Node
## Глобальный менеджер: эффекты, звук, настройки, вспомогательные функции.

var _streams := {}
var _music: AudioStreamPlayer

func _ready() -> void:
	for n in ["blaster", "beam", "ebolt", "explosion", "pickup", "portal", "hurt", "wave", "click"]:
		_streams[n] = load("res://audio/%s.wav" % n)
	_music = AudioStreamPlayer.new()
	_music.stream = load("res://audio/pad.wav")
	_music.volume_db = -9.0
	add_child(_music)
	_music.play()

func spawn_impact(at: Vector3, color: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 12.0
	l.omni_range = 7.0
	add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.2)
	tw.tween_callback(l.queue_free)

func play_sfx(name: String, pos: Vector3 = Vector3.ZERO) -> void:
	if not _streams.has(name):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[name]
	p.unit_size = 6.0
	p.max_distance = 140.0
	add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

func play_ui(name: String) -> void:
	if not _streams.has(name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[name]
	p.volume_db = -4.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _make_beam_visual(a: Vector3, b: Vector3) -> void:
	var m := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = 0.05
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 8
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = StandardMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.35, 0.9, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.35, 0.9)
	mat.emission_energy_multiplier = 3.0
	m.material_override = mat
	add_child(m)
	var mid := (a + b) * 0.5
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	m.global_transform.basis = Basis(x, y, z)
	m.global_position = mid
	var tw := m.create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.albedo_color = Color(1.0, 0.35, 0.9, v * 0.85), 0.85, 0.0, 0.14)
	tw.tween_callback(m.queue_free)

func spawn_enemy_bolt(from: Vector3, dir: Vector3, damage: float, speed: float, owner_node: Node) -> void:
	var p := preload("res://scenes/projectile.tscn").instantiate()
	p.velocity = dir * speed
	p.damage = damage
	p.owner_node = owner_node
	p.collision_mask = 5  # мир + игрок
	get_tree().current_scene.add_child(p)
	p.global_position = from
	var mesh := p.get_node("Mesh") as MeshInstance3D
	var mat := (mesh.material_override as StandardMaterial3D).duplicate()
	mat.albedo_color = Color(1.0, 0.3, 0.8, 1)
	mat.emission = Color(1.0, 0.3, 0.8)
	mesh.material_override = mat
	var light := p.get_node("Light") as OmniLight3D
	light.light_color = Color(1.0, 0.3, 0.8, 1)

# ---------- настройки ----------
var settings := {"sens": 1.0, "volume": 0.8, "quality": 2}

func load_settings() -> void:
	var cf := ConfigFile.new()
	if not FileAccess.file_exists("user://titan_settings.cfg"):
		apply_settings()
		return
	if cf.load("user://titan_settings.cfg") == OK:
		settings["sens"] = cf.get_value("gfx", "sens", settings["sens"])
		settings["volume"] = cf.get_value("audio", "volume", settings["volume"])
		settings["quality"] = cf.get_value("gfx", "quality", settings["quality"])
	apply_settings()

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("gfx", "sens", settings["sens"])
	cf.set_value("gfx", "quality", settings["quality"])
	cf.set_value("audio", "volume", settings["volume"])
	cf.save("user://titan_settings.cfg")

func apply_settings() -> void:
	var v: float = clampf(settings["volume"], 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(maxf(v, 0.0001)))
	var q: int = int(settings["quality"])
	get_tree().root.content_scale_factor = [0.6, 0.85, 1.0][q]
	var env := get_tree().current_scene.find_child("WorldEnvironment", true, false)
	if env and env is WorldEnvironment and env.environment:
		env.environment.glow_enabled = q >= 1

func run_menutest() -> void:
	var tr := get_tree()
	await tr.create_timer(1.5).timeout
	var sc = tr.current_scene
	if sc != null:
		sc.get_node("MenuUI/BtnPlay").pressed.emit()
	await tr.create_timer(2.5).timeout
	var cs = tr.current_scene
	print("[TEST5] scene_after_play=", cs.name if cs != null else "null")
	tr.quit()

extends Node3D
## Корень игрового уровня: оружие игрока, волны врагов, пикапы, порталы, HUD.

const PROJ := preload("res://scenes/projectile.tscn")
const ENEMY := preload("res://scenes/enemy.tscn")

signal wave_started(wave: int)
signal enemies_left(count: int)
signal victory
signal defeat
signal lives_changed(lives: int)

@export var total_waves := 5
@export var lives := 3

var wave := 0
var enemies_alive := 0
var state := "combat"
var _intermission := 0.0

var player: CharacterBody3D = null

const PICK := preload("res://scenes/pickup.tscn")

var _portals: Array = []
var _pickup_points: Array = []
var _pickup_nodes: Array = []
var _pickup_timers: Array = []

func _ready() -> void:
	player = $Player
	# ShotCam в сцене перехватывает камеру вьюпорта при загрузке —
	# явно возвращаем камеру игрока
	player.get_node("Camera3D").make_current()
	if OS.get_environment("TITAN_GUNDBG") != "":
		var i := 0
		for c in player.get_node("Camera3D/GunRig").get_children():
			var mi := c as MeshInstance3D
			if mi == null:
				continue
			var mm := StandardMaterial3D.new()
			var hue := fposmod(float(i) / 26.0, 1.0)
			mm.albedo_color = Color.from_hsv(hue, 0.9, 0.9)
			mm.emission_enabled = true
			mm.emission = Color.from_hsv(hue, 0.9, 0.9)
			mm.emission_energy_multiplier = 1.0
			mi.material_override = mm
			print("[GUNDBG] ", i, " ", c.get_name())
			i += 1
	if OS.get_environment("TITAN_GUNDUMP"):
		var rig := player.get_node("Camera3D/GunRig")
		print("[GUNDUMP] rig pos=", rig.global_position, " scale=", rig.scale,
			" rig_children=", rig.get_child_count(),
			" cam_children=", player.get_node("Camera3D").get_child_count())
		for c in rig.get_children():
			var mi := c as MeshInstance3D
			var ext: Array = []
			if mi and mi.mesh:
				ext.append(mi.mesh.get_aabb())
			print("[GUNDUMP] ", c.get_name(), " gp=", c.global_position, " vis=", c.visible, " aabb=", ext)
	player.fire_blaster.connect(_on_fire_blaster)
	player.fire_beam.connect(_on_fire_beam)
	player.died.connect(_on_player_died)
	lives_changed.emit(lives)
	_setup_portals()
	_setup_pickups()
	UI.attach_game(self)
	if OS.get_environment("TITAN_AUTOTEST") == "1":
		_autotest()
	elif OS.get_environment("TITAN_PLAYTEST") == "1":
		_start_wave(1)
		_playtest()
	elif OS.get_environment("TITAN_WAVETEST") == "1":
		total_waves = 1
		_start_wave(1)
		_wavetest()
	else:
		_start_wave(1)

func _start_wave(n: int) -> void:
	wave = n
	state = "combat"
	var count := 2 + 2 * n
	var spawns := _spawn_points()
	spawns.shuffle()
	for i in count:
		var e: CharacterBody3D = ENEMY.instantiate()
		e.max_health = 40.0 + n * 12.0
		e.health = e.max_health
		e.speed = 5.5 + n * 0.5
		e.fire_cd = maxf(0.6, 1.6 - n * 0.18)
		e.damage = 7.0 + n * 2.0
		e.bolt_speed = 24.0 + n * 2.0
		e.add_to_group("enemy")
		e.died.connect(_on_enemy_died)
		add_child(e)
		e.global_position = spawns[i % spawns.size()]
		enemies_alive += 1
		Manager.spawn_impact(e.global_position, Color(1.0, 0.3, 0.8))
	wave_started.emit(wave)
	enemies_left.emit(enemies_alive)
	Manager.play_sfx("wave", Vector3.ZERO)

func _spawn_points() -> Array:
	return [
		Vector3(18, 6, 0), Vector3(-18, 6, 0), Vector3(0, 6, 18), Vector3(0, 6, -18),
		Vector3(12, 8, 12), Vector3(-12, 8, 12), Vector3(12, 8, -12), Vector3(-12, 8, -12),
		Vector3(28, 5, 8), Vector3(-28, 5, -8), Vector3(8, 10, 28), Vector3(-8, 10, -28),
	]

var kills := 0
var _dbg_beam := 0
var _dbg_last := -1

func _on_enemy_died(_e: Node3D) -> void:
	kills += 1
	enemies_alive -= 1
	enemies_left.emit(enemies_alive)

func _on_player_died() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		state = "defeat"
		defeat.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_update_pickups(delta)
	if state == "combat" and enemies_alive <= 0:
		_intermission -= delta
		if _intermission <= 0.0:
			if wave >= total_waves:
				state = "victory"
				victory.emit()
				return
			_start_wave(wave + 1)
			_intermission = 4.0
	elif state == "combat":
		_intermission = 4.0

func _on_fire_blaster(pos: Vector3, dir: Vector3) -> void:
	var p := PROJ.instantiate()
	p.velocity = dir * 55.0
	p.owner_node = player
	p.collision_mask = 3  # мир + враги
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	Manager.play_sfx("blaster", pos)

func _on_fire_beam(pos: Vector3, dir: Vector3) -> void:
	if OS.get_environment("TITAN_PLAYTEST") == "1" and _dbg_beam < 6:
		_dbg_beam += 1
		print("[DBG] beam dir=", dir, " pos=", pos)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(pos, pos + dir * 250.0, 3, [player.get_rid()])
	var hit := space.intersect_ray(query)
	var end := pos + dir * 250.0
	if hit:
		end = hit.position
		var col = hit.get("collider")
		if col is Node3D and col.has_method("take_damage"):
			col.take_damage(35.0)
	Manager._make_beam_visual(pos, end)
	if hit:
		Manager.spawn_impact(end, Color(1.0, 0.35, 0.9))
	Manager.play_sfx("beam", pos)

func _autotest() -> void:
	var e: CharacterBody3D = ENEMY.instantiate()
	e.max_health = 80.0
	e.health = 80.0
	e.speed = 2.0
	e.fire_cd = 99.0
	e.add_to_group("enemy")
	add_child(e)
	e.global_position = Vector3(0, 2.5, -4)
	enemies_alive = 1
	await get_tree().create_timer(1.0).timeout
	print("[TEST2] enemy_hp_before=", e.health, " pos=", e.global_position)
	var muz: Vector3 = player.get_node("Camera3D/Muzzle").global_position
	player.fire_beam.emit(muz, (e.global_position - muz).normalized())
	await get_tree().create_timer(0.4).timeout
	print("[TEST2] enemy_hp_after_beam=", e.health, " alive=", e.alive)
	if is_instance_valid(e):
		var muz2: Vector3 = player.get_node("Camera3D/Muzzle").global_position
		player.fire_blaster.emit(muz2, (e.global_position - muz2).normalized())
	await get_tree().create_timer(0.8).timeout
	print("[TEST2] enemy_after_bolt alive=", is_instance_valid(e) and e.alive, " enemies_alive=", enemies_alive)
	# портал
	var z1: Area3D = $Arena/Portals/Portal1/PortalZone
	var before_tp := player.global_position
	player.global_position = z1.global_position + Vector3(0, -3.0, 0)
	await get_tree().create_timer(0.4).timeout
	print("[TEST3] portal_before=", before_tp, " after_tp=", player.global_position)
	# пикап
	player.health = 50.0
	var pk := PICK.instantiate()
	pk.kind = 0
	add_child(pk)
	pk.global_position = player.global_position + Vector3(0, 0.5, 0)
	await get_tree().create_timer(0.4).timeout
	print("[TEST3] health_after_pickup=", player.health)
	# TEST7: камера, порталы пешком, падение с арены
	player.global_position = Vector3(0, 1.6, 16)
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.3).timeout
	print("[TEST7] player_cam_is_current=", get_viewport().get_camera_3d() == player.get_node("Camera3D"))
	print("[TEST7] cameras_in_scene=", get_tree().get_nodes_in_group("camera").size())
	player.global_position = Vector3(0, 1.6, 20)
	player.rotation = Vector3(0, PI, 0)
	Input.action_press("move_f")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.4).timeout
	print("[TEST7] portal1_walk tp=", player.global_position)
	player.global_position = Vector3(0, 1.6, -20)
	player.rotation = Vector3.ZERO
	Input.action_press("move_f")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.4).timeout
	print("[TEST7] portal2_walk tp=", player.global_position)
	player.global_position = Vector3(45, 2.0, 0)
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(5.5).timeout
	print("[TEST7] fall_respawn alive=", player.alive, " pos=", player.global_position, " hp=", player.health)
	# TEST9: проход обоих мостов пешком
	for bi in range(2):
		var A := Vector3(23, 1.6, 8.45) if bi == 0 else Vector3(-16.7, 1.6, 17.9)
		var B := Vector3(33.8, 8.84, 12.5) if bi == 0 else Vector3(-24.9, 12.1, 26.7)
		player.global_position = A
		player.velocity = Vector3.ZERO
		var d := B - A
		player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		Input.action_press("move_f")
		await get_tree().create_timer(2.6).timeout
		Input.action_release("move_f")
		var dist := player.global_position.distance_to(A)
		print("[TEST9] bridge", bi + 1, " walked=", dist, " need=", d.length(),
			" pos=", player.global_position, " on_floor=", player.is_on_floor())
		if dist < d.length() * 0.8 and player.get_slide_collision_count() > 0:
			var col := player.get_slide_collision(0)
			print("[TEST9] bridge", bi + 1, " blocked_by=", col.get_collider().get_name(),
				" at=", col.get_collider().global_position)
	# TEST8: захват мыши и стрельба по оси камеры (прицел)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().create_timer(0.1).timeout
	print("[TEST8] capture_requested_by_player=", player.capture_requested_at > 0,
		" mouse_mode_captured=", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var cam: Camera3D = player.get_node("Camera3D")
	var target: Node3D = null
	for e2: Node3D in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e2):
			target = e2
			break
	if target != null:
		var d3: Vector3 = target.global_position - cam.global_position
		player.rotation = Vector3(0.0, atan2(-d3.x, -d3.z), 0.0)
		cam.rotation.x = clampf(atan2(d3.y, Vector2(d3.x, d3.z).length()), -1.4, 1.4)
		await get_tree().create_timer(0.1).timeout
		var dir := -cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + dir * 80.0, 3)
		q.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		print("[TEST8] crosshair_hits_enemy=", (not hit.is_empty()) and hit.get("collider").is_in_group("enemy"),
			" dir=", dir)
	# TEST10: мостовой портал с платформы 1 на платформу 3
	player.global_position = Vector3(34.5, 8.6, 15.5)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3(0, atan2(-(38 - 34.5), -(14 - 15.5)), 0)
	Input.action_press("move_f")
	await get_tree().create_timer(0.5).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.2).timeout
	print("[TEST10] bridge_portal tp=", player.global_position,
		" near_platform3=", player.global_position.y > 10.0
		and player.global_position.distance_to(Vector3(-28, player.global_position.y, 30)) < 5.0)
	print("[TEST2] DONE")
	get_tree().quit()

# ---------- порталы ----------
@onready var _cam_shot: Camera3D = $Arena/ShotCam

var _shot_f := 0
var _shot_done := false

var _dump_f := 0
var _dump_done := false

func _process_dump(_delta: float) -> void:
	if OS.get_environment("TITAN_DUMP") == "" or _dump_done:
		return
	_dump_f += 1
	if _dump_f < 60:
		return
	_dump_done = true
	var cam := player.get_node("Camera3D") as Camera3D
	print("[DUMP] player=", player.global_position, " cam=", cam.global_position,
		" cam_rot=", cam.rotation, " cam_global_rot=", cam.global_rotation)
	var dir := -cam.global_transform.basis.z
	var f := FileAccess.open("res://dump_out.txt", FileAccess.WRITE)
	f.store_line("player=" + str(player.global_position))
	f.store_line("cam=" + str(cam.global_position) + " rot=" + str(cam.rotation))
	f.store_line("fwd=" + str(dir))
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + dir * 200.0, 4294967295)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	f.store_line("ray_fwd_hit=" + (str(hit.get("collider")) if not hit.is_empty() else "NONE"))
	var q2 := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + Vector3(0, -60, 0), 4294967295)
	q2.exclude = [player.get_rid()]
	var hit2 := get_world_3d().direct_space_state.intersect_ray(q2)
	f.store_line("ray_down_hit=" + (str(hit2.get("collider")) if not hit2.is_empty() else "NONE"))
	var arena := get_node("Arena")
	f.store_line("arena_pos=" + str(arena.global_position) + " children=" + str(arena.get_child_count()))
	var vis := 0
	var tot := 0
	for n in arena.find_children("*", "MeshInstance3D"):
		tot += 1
		if n.is_visible_in_tree():
			vis += 1
	f.store_line("meshes total=" + str(tot) + " visible=" + str(vis))
	f.close()
	get_tree().quit.call_deferred()

var _live_f := 0
var _guncam_done := false

func _process(_delta: float) -> void:
	_process_dump(_delta)
	if OS.get_environment("TITAN_GUNCAM") != "" and not _guncam_done:
		_guncam_done = true
		var rig0 := player.get_node("Camera3D/GunRig")
		var gc := Camera3D.new()
		add_child(gc)
		gc.current = true
		gc.fov = 45.0
		var off := Vector3(0.5, 0.15, 0.2)
		if OS.get_environment("TITAN_GC_POS") != "":
			var pv: PackedFloat64Array = []
			for tok in OS.get_environment("TITAN_GC_POS").split(","):
				pv.append(float(tok))
			if pv.size() == 3:
				off = Vector3(pv[0], pv[1], pv[2])
		gc.global_position = rig0.global_position + off
		gc.look_at(rig0.global_position)
		await get_tree().process_frame
		var cam3: Camera3D = get_viewport().get_camera_3d()
		var rel_m: Vector3 = cam3.global_transform.affine_inverse() * rig0.get_node("MuzzleCore").global_position
		var rel_g: Vector3 = cam3.global_transform.affine_inverse() * rig0.get_node("GripCapB").global_position
		var rel_s: Vector3 = cam3.global_transform.affine_inverse() * rig0.get_node("SlideCapF").global_position
		var rel_r: Vector3 = cam3.global_transform.affine_inverse() * rig0.global_position
		print("[GUNPROJ] cam=", cam3.global_position, " muzzle_rel=", rel_m, " gripB_rel=", rel_g, " slideF_rel=", rel_s, " rig_rel=", rel_r)
	if OS.get_environment("TITAN_LIVEDUMP") == "":
		return
	_live_f += 1
	if _live_f == 1:
		print("[CAMDBG] ready vc=", get_viewport().get_camera_3d())
	if _live_f % 120 != 0:
		return
	var vc := get_viewport().get_camera_3d()
	var f := FileAccess.open("res://live_dump.txt", FileAccess.WRITE)
	f.store_line("frame=" + str(_live_f))
	f.store_line("viewport_cam=" + (vc.name if vc != null else "NONE") + " pos=" + str(vc.global_position if vc != null else Vector3.ZERO) + " rot=" + str(vc.global_rotation if vc != null else Vector3.ZERO))
	f.store_line("player_cam=" + str(player.get_node("Camera3D").global_position) + " rot=" + str(player.get_node("Camera3D").global_rotation))
	f.close()
	var shot := OS.get_environment("TITAN_SHOT")
	if shot == "" or _shot_done:
		return
	_shot_f += 1
	if _shot_f < 90:
		return
	_shot_done = true
	var mode := OS.get_environment("TITAN_SHOT_MODE")
	if mode == "orbit" and _cam_shot != null:
		_cam_shot.current = true
		get_viewport().camera = _cam_shot
	elif mode == "top" and _cam_shot != null:
		_cam_shot.current = true
		_cam_shot.global_position = Vector3(0, 90, 0.1)
		_cam_shot.rotation = Vector3(-PI / 2, 0, 0)
		get_viewport().camera = _cam_shot
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot)
	get_tree().quit.call_deferred()

func _setup_portals() -> void:
	_portals.clear()
	for pair: Array in [["Portal1", "Portal2"], ["Portal3", "Portal4"]]:
		for pname: String in pair:
			var p := $Arena/Portals.get_node(pname) as Node3D
			var z := p.get_node("PortalZone") as Area3D
			z.body_entered.connect(_on_portal_zone.bind(z, p, pair))
			_portals.append([z, p])

func _on_portal_zone(body: Node3D, zone: Area3D, portal: Node3D, pair: Array) -> void:
	if not body.is_in_group("player"):
		return
	var target: Node3D = $Arena/Portals.get_node(
		pair[1] if pair[0] == portal.name else pair[0]) as Node3D
	var tp: Vector3 = target.global_position
	var to_center := (Vector3.ZERO - tp)
	to_center.y = 0.0
	to_center = to_center.normalized()
	body.global_position = tp + to_center * 2.2 + Vector3(0, 0.9, 0)
	if body is CharacterBody3D:
		body.velocity = to_center * 5.0
	Manager.spawn_impact(body.global_position, Color(0.7, 0.3, 1.0))
	Manager.spawn_impact(tp + to_center * 2.0, Color(0.7, 0.3, 1.0))
	Manager.play_sfx("portal", tp)

# ---------- пикапы ----------
func _setup_pickups() -> void:
	_pickup_points = [
		Vector3(6, 1.7, 6), Vector3(-6, 1.7, 6), Vector3(6, 1.7, -6), Vector3(-6, 1.7, -6),
		Vector3(0, 1.7, 20), Vector3(0, 1.7, -20), Vector3(20, 1.7, 0), Vector3(-20, 1.7, 0),
		Vector3(16, 4.3, 16), Vector3(-16, 4.3, 16), Vector3(16, 4.3, -16), Vector3(-16, 4.3, -16),
		Vector3(38, 8.6, 14), Vector3(-28, 12.1, 30), Vector3(28.4, 4.8, 10.5), Vector3(-20.8, 6.4, 22.3),
	]
	_pickup_nodes.clear()
	_pickup_timers.clear()
	for pt: Vector3 in _pickup_points:
		_pickup_nodes.append(_spawn_pickup(pt))
		_pickup_timers.append(-1.0)

func _spawn_pickup(pt: Vector3) -> Node3D:
	var pk := PICK.instantiate()
	pk.kind = [0, 1, 2].pick_random()
	add_child(pk)
	pk.global_position = pt
	return pk

func _update_pickups(delta: float) -> void:
	for i in _pickup_points.size():
		var node_ref = _pickup_nodes[i]
		if node_ref != null and is_instance_valid(node_ref):
			continue
		if _pickup_timers[i] < 0.0:
			_pickup_timers[i] = 14.0
			continue
		_pickup_timers[i] -= delta
		if _pickup_timers[i] <= 0.0:
			_pickup_nodes[i] = _spawn_pickup(_pickup_points[i])
			_pickup_timers[i] = -1.0
			Manager.spawn_impact(_pickup_points[i], Color(0.4, 1.0, 0.6))

func _wavetest() -> void:
	await get_tree().create_timer(2.0).timeout
	print("[TEST4] wave=", wave, " alive=", enemies_alive)
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e):
			e.take_damage(9999.0)
	await get_tree().create_timer(6.5).timeout
	print("[TEST4] state=", state, " wave=", wave)
	print("[TEST4] DONE")
	get_tree().quit()

func _playtest() -> void:
	var t := 0.0
	Input.action_press("beam")
	while t < 120.0 and state != "victory" and state != "defeat":
		await get_tree().create_timer(0.4).timeout
		t += 0.4
		var best: Node3D = null
		var bd := 1e9
		for e: Node3D in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e):
				var d := e.global_position.distance_to(player.global_position)
				if d < bd:
					bd = d
					best = e
		if best != null and player.alive:
			var d2: Vector3 = best.global_position - player.global_position
			player.rotation = Vector3(0.0, atan2(-d2.x, -d2.z), 0.0)
			var dh := Vector2(d2.x, d2.z).length()
			player.get_node("Camera3D").rotation.x = clampf(atan2(d2.y, dh), -1.4, 1.4)
		if int(t) % 10 == 0 and _dbg_last != int(t):
			_dbg_last = int(t)
			print("[DBG] t=", t, " cells=", player.cells, " alive=", player.alive,
				" enemies=", get_tree().get_nodes_in_group("enemy").size(),
				" best=", best.global_position if best != null else Vector3.ZERO,
				" ppos=", player.global_position)
	print("[TEST6] state=", state, " wave=", wave, " kills=", kills, " lives=", lives,
		" hp=", int(player.health), " t=", t)
	Input.action_release("beam")
	print("[TEST6] DONE")
	get_tree().quit()

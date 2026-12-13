extends CharacterBody3D
## Игрок: движение от первого лица, прыжок, гравитация, коллизии,
## энергетическое оружие (бластер/луч), здоровье/броня/боезапас, смерть и респавн.

signal health_changed(hp: float, max_hp: float)
signal armor_changed(ar: float, max_ar: float)
signal ammo_changed(cells: int)
signal died
signal respawned
signal fire_blaster(pos: Vector3, dir: Vector3)
signal fire_beam(pos: Vector3, dir: Vector3)
signal hit_flash

const SPEED := 9.0
const GRAVITY := 24.0
const JUMP_VELOCITY := 8.6
const ACCEL_GROUND := 70.0
const ACCEL_AIR := 14.0
const MOUSE_SENS := 0.0022
const PITCH_LIMIT := deg_to_rad(88.0)
const FALL_KILL_Y := -45.0

@export var max_health := 100.0
@export var max_armor := 150.0
@export var max_cells := 150
@export var start_cells := 60

enum Weapon { BLASTER, BEAM }

var health := max_health
var armor := 0.0
var cells := start_cells
var alive := true
var weapon: Weapon = Weapon.BLASTER
var _cd := 0.0
var capture_requested_at := 0
var _respawn_timer := 0.0
var _invuln := 0.0

@onready var cam: Camera3D = $Camera3D
@onready var muzzle: Node3D = $Camera3D/Muzzle
@onready var muzzle_light: OmniLight3D = $Camera3D/Muzzle/MuzzleLight
@onready var gun_rig: Node3D = $Camera3D/GunRig
var _gun_rest := Vector3.ZERO

func _ready() -> void:
	_setup_actions()
	add_to_group("player")
	respawn()
	if OS.get_environment("TITAN_AUTOTEST") == "1":
		_autotest()

func _autotest() -> void:
	print("[TEST] spawn=", position)
	await get_tree().create_timer(0.8).timeout
	var p0 := position
	Input.action_press("move_f")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("move_f")
	print("[TEST] forward_moved=", p0.distance_to(position), " pos=", position)
	Input.action_press("jump")
	await get_tree().create_timer(0.1).timeout
	Input.action_release("jump")
	await get_tree().create_timer(0.6).timeout
	print("[TEST] after_jump_y=", position.y, " on_floor=", is_on_floor())
	var c0 := cells
	Input.action_press("attack")
	await get_tree().create_timer(0.5).timeout
	Input.action_release("attack")
	print("[TEST] fired_ammo=", cells, " before=", c0)
	print("[TEST] DONE")

func _setup_actions() -> void:
	var keys := {"move_f": 87, "move_b": 83, "move_l": 65, "move_r": 68, "jump": 32}
	for act: String in keys:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[act]
			InputMap.action_add_event(act, ev)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", ev)
	if not InputMap.has_action("beam"):
		InputMap.add_action("beam")
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("beam", ev)

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS * Manager.settings.get("sens", 1.0))
		cam.rotation.x = clampf(cam.rotation.x - event.relative.y * MOUSE_SENS * Manager.settings.get("sens", 1.0), -PITCH_LIMIT, PITCH_LIMIT)
	elif event is InputEventMouseButton and event.pressed:
		if (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT) \
				and alive and not get_tree().paused \
				and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			capture_requested_at = Time.get_ticks_msec()
	elif event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_1:
				weapon = Weapon.BLASTER
			KEY_2:
				weapon = Weapon.BEAM

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if not alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			respawn()
		return
	_cd = maxf(0.0, _cd - delta)
	_invuln = maxf(0.0, _invuln - delta)

	var input_dir := Vector2.ZERO
	if Input.is_action_pressed("move_f"):
		input_dir.y -= 1.0
	if Input.is_action_pressed("move_b"):
		input_dir.y += 1.0
	if Input.is_action_pressed("move_l"):
		input_dir.x -= 1.0
	if Input.is_action_pressed("move_r"):
		input_dir.x += 1.0
	var wish := Vector3.ZERO
	if input_dir.length_squared() > 0.0:
		wish = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var accel := ACCEL_GROUND if is_on_floor() else ACCEL_AIR
	velocity.x = move_toward(velocity.x, wish.x * SPEED, accel * delta)
	velocity.z = move_toward(velocity.z, wish.z * SPEED, accel * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	if alive:
		if Input.is_action_pressed("attack") and weapon == Weapon.BLASTER:
			_try_fire(Weapon.BLASTER)
		elif Input.is_action_pressed("beam"):
			_try_fire(Weapon.BEAM)

	move_and_slide()

	if position.y < FALL_KILL_Y:
		_die("fall")

func _try_fire(kind: Weapon) -> void:
	if _cd > 0.0:
		return
	if kind == Weapon.BLASTER:
		if cells < 1:
			return
		cells -= 1
		_cd = 0.16
		_muzzle_pulse(0.5)
		ammo_changed.emit(cells)
		fire_blaster.emit(muzzle.global_position, -cam.global_transform.basis.z)
	else:
		if cells < 4:
			return
		cells -= 4
		_cd = 0.85
		_muzzle_pulse(1.2)
		ammo_changed.emit(cells)
		fire_beam.emit(muzzle.global_position, -cam.global_transform.basis.z)

func _muzzle_pulse(strength: float) -> void:
	muzzle_light.light_energy = 14.0 * strength
	var tw := create_tween()
	tw.tween_property(muzzle_light, "light_energy", 0.0, 0.12)
	if gun_rig != null:
		if _gun_rest == Vector3.ZERO:
			_gun_rest = gun_rig.position
		var kick := Vector3(0.0, 0.012 * strength, 0.09 * strength)
		var base_rot_x := gun_rig.rotation.x
		var tw2 := create_tween()
		tw2.tween_property(gun_rig, "position", _gun_rest + kick, 0.04)
		tw2.tween_property(gun_rig, "rotation:x", base_rot_x - 0.05 * strength, 0.04)
		tw2.tween_property(gun_rig, "position", _gun_rest, 0.10)
		tw2.tween_property(gun_rig, "rotation:x", base_rot_x, 0.10)

func take_damage(amount: float) -> void:
	if not alive or _invuln > 0.0:
		return
	if armor > 0.0:
		var absorbed := minf(armor, amount * 0.6)
		armor -= absorbed
		amount -= absorbed
		armor_changed.emit(armor, max_armor)
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	_invuln = 0.15
	hit_flash.emit()
	Manager.play_sfx("hurt", global_position)
	if health <= 0.0:
		_die("damage")

func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)

func add_armor(amount: float) -> void:
	armor = minf(max_armor, armor + amount)
	armor_changed.emit(armor, max_armor)

func add_cells(amount: int) -> void:
	cells = mini(max_cells, cells + amount)
	ammo_changed.emit(cells)

func _die(_reason: String) -> void:
	if not alive:
		return
	alive = false
	velocity = Vector3.ZERO
	hide()
	died.emit()
	_respawn_timer = 2.5

func respawn(spawn: Vector3 = Vector3.ZERO) -> void:
	position = spawn if spawn.length_squared() > 0.0 else Vector3(0, 1.8, 16)
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	health = max_health
	armor = armor
	cells = maxi(cells, 40)
	alive = true
	_invuln = 1.0
	_respawn_timer = 0.0
	show()
	set_physics_process(true)
	health_changed.emit(health, max_health)
	armor_changed.emit(armor, max_armor)
	ammo_changed.emit(cells)
	respawned.emit()

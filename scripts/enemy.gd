extends CharacterBody3D
## Бот-дрон: парение, преследование, уклонение, стрельба по игроку, урон и смерть.

signal died(enemy: Node3D)

@export var max_health := 45.0
@export var speed := 6.5
@export var fire_cd := 1.5
@export var damage := 9.0
@export var bolt_speed := 26.0
@export var keep_distance := 11.0

var health := max_health
var alive := true
var _cd := 1.0
var _strafe_dir := 1.0
var _strafe_timer := 0.0
var _t := randf() * 10.0
var player: Node3D = null

@onready var ring: MeshInstance3D = $Ring
@onready var core: MeshInstance3D = $Core

func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	core.material_override = core.material_override.duplicate()
	ring.material_override = ring.material_override.duplicate()

func take_damage(amount: float) -> void:
	if not alive:
		return
	health -= amount
	_flash()
	if health <= 0.0:
		_die()

func _flash() -> void:
	var tw := create_tween()
	tw.tween_property(self, "self_modulate", Color(3.0, 1.2, 1.2), 0.05)
	tw.tween_property(self, "self_modulate", Color.WHITE, 0.12)

func _die() -> void:
	alive = false
	Manager.spawn_impact(global_position, Color(1.0, 0.4, 0.8))
	Manager.spawn_impact(global_position + Vector3(0, 0.5, 0), Color(0.4, 0.9, 1.0))
	Manager.play_sfx("explosion", global_position)
	died.emit(self)
	queue_free()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	_t += delta
	_cd -= delta
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_dir = [-1.0, 1.0].pick_random()
		_strafe_timer = randf_range(1.2, 2.8)

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	var to_player: Vector3 = player.global_position - global_position
	var dist := to_player.length()
	var dir_h := Vector3(to_player.x, 0.0, to_player.z)
	var dist_h := dir_h.length()
	dir_h = dir_h.normalized() if dist_h > 0.01 else dir_h

	# желаемая точка: держать дистанцию и стрейфовать
	var right := Vector3(-dir_h.z, 0.0, dir_h.x)
	var target := global_position
	if dist_h > keep_distance + 2.0:
		target += dir_h * 4.0
	elif dist_h < keep_distance - 2.0:
		target -= dir_h * 3.0
	target += right * _strafe_dir * 3.0 * delta * 10.0
	# высота: чуть выше игрока, покачивание
	var desired_y := player.global_position.y + 2.2 + sin(_t * 1.3) * 1.2
	target.y = desired_y
	# обход колонн и ядра
	for other: Vector3 in _obstacles():
		var off: Vector3 = global_position - other
		off.y = 0.0
		if off.length() < 4.5:
			target += off.normalized() * (4.5 - off.length()) * 2.0
	target.y = maxf(target.y, 2.6)

	var seek := (target - global_position)
	seek.y *= 0.6
	if seek.length() > 0.2:
		seek = seek.normalized()
	velocity = velocity.lerp(seek * speed, 6.0 * delta)
	move_and_slide()
	ring.rotate_y(delta * 2.0)
	ring.rotate_x(delta * 0.7)

	# атака: прямая видимость и дистанция
	if _cd <= 0.0 and dist < 48.0 and _los_to_player():
		_cd = fire_cd * randf_range(0.8, 1.2)
		_shoot()

func _obstacles() -> Array[Vector3]:
	return [Vector3.ZERO, Vector3(10.9, 0, 26.3), Vector3(-10.9, 0, 26.3),
		Vector3(26.3, 0, 10.9), Vector3(-26.3, 0, 10.9),
		Vector3(26.3, 0, -10.9), Vector3(-26.3, 0, -10.9),
		Vector3(10.9, 0, -26.3), Vector3(-10.9, 0, -26.3)]

func _los_to_player() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, player.global_position + Vector3(0, 0.7, 0), 1, [get_rid()])
	var hit := space.intersect_ray(q)
	return hit.is_empty()

func _shoot() -> void:
	var from := global_position + (player.global_position - global_position).normalized() * 1.2
	var dir := (player.global_position + Vector3(0, 0.8, 0) - global_position).normalized()
	dir += Vector3(randf_range(-0.05, 0.05), randf_range(-0.03, 0.05), randf_range(-0.05, 0.05))
	Manager.spawn_enemy_bolt(from, dir.normalized(), damage, bolt_speed, self)
	Manager.play_sfx("ebolt", from)

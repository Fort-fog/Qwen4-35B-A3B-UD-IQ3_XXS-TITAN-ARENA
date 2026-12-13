extends Area3D
## Энергетический болт: летит прямо, при столкновении наносит урон и исчезает.

var velocity := Vector3.ZERO
var damage := 12.0
var owner_node: Node = null
var life := 3.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_impact(global_position, false)
		return
	var move := velocity * delta
	var exclude: Array[RID] = []
	if owner_node != null and is_instance_valid(owner_node):
		exclude = [owner_node.get_rid()]
	var hit: Dictionary = {}
	if move.length() > 0.01:
		hit = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(
				global_position, global_position + move,
				collision_mask, exclude))
	if not hit.is_empty():
		global_position = hit.position
		_impact(hit.position, true, hit)
		return
	global_position += move

func _on_body_entered(body: Node3D) -> void:
	if body == owner_node:
		return
	_impact(global_position, true, {}, body)

func _impact(at: Vector3, with_hit: bool, hit: Dictionary = {}, body: Node3D = null) -> void:
	if body != null and body != owner_node and is_instance_valid(owner_node):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		Manager.spawn_impact(at, Color(0.3, 0.9, 1.0))
	elif hit.has("collider"):
		var col = hit.collider
		if col.has_method("take_damage") and col != owner_node:
			col.take_damage(damage)
		Manager.spawn_impact(at, Color(0.3, 0.9, 1.0))
	else:
		Manager.spawn_impact(at, Color(0.3, 0.9, 1.0))
	queue_free()

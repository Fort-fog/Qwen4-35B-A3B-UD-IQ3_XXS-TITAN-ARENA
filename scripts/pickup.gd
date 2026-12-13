extends Area3D
## Пикап: здоровье / броня / ячейки энергии. Вращается, подбирается игроком.

enum Kind { HEALTH, ARMOR, CELLS }

@export var kind: Kind = Kind.HEALTH
@export var amount := 30.0

@onready var visual: Node3D = $Visual

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var emis: Color
	var title: String
	match kind:
		Kind.HEALTH:
			emis = Color(0.2, 1.0, 0.45)
			title = "ЛЕЧЕНИЕ"
			amount = 35.0
		Kind.ARMOR:
			emis = Color(0.25, 0.6, 1.0)
			title = "БРОНЯ"
			amount = 50.0
		Kind.CELLS:
			emis = Color(1.0, 0.7, 0.2)
			title = "ЭНЕРГИЯ"
			amount = 25.0
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.02, 0.03, 0.04, 1)
	core_mat.metallic = 0.4
	core_mat.roughness = 0.2
	core_mat.emission_enabled = true
	core_mat.emission = emis
	core_mat.emission_energy_multiplier = 3.0
	$Visual/Core.material_override = core_mat
	var shell_mat := StandardMaterial3D.new()
	shell_mat.transparency = 1
	shell_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shell_mat.albedo_color = Color(0, 0, 0, 0)
	shell_mat.emission_enabled = true
	shell_mat.emission = emis
	shell_mat.emission_energy_multiplier = 0.35
	shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell_mat.roughness = 1.0
	$Visual/Shell.material_override = shell_mat
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.5, 0.55, 0.6, 1)
	ring_mat.metallic = 1.0
	ring_mat.roughness = 0.25
	ring_mat.emission_enabled = true
	ring_mat.emission = emis
	ring_mat.emission_energy_multiplier = 0.8
	$Visual/Ring.material_override = ring_mat
	$Visual/Light.light_color = emis
	$Label.text = "%s +%d" % [title, int(amount)]
	$Label.modulate = emis.lerp(Color.WHITE, 0.35)

func _physics_process(delta: float) -> void:
	visual.rotate_y(delta * 1.6)
	var bob := sin(float(Time.get_ticks_msec()) / 400.0) * 0.25
	visual.position.y = bob
	$Label.position.y = 1.05 + bob

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	match kind:
		Kind.HEALTH:
			body.heal(amount)
			Manager.play_sfx("pickup", global_position)
		Kind.ARMOR:
			body.add_armor(amount)
			Manager.play_sfx("pickup", global_position)
		Kind.CELLS:
			body.add_cells(int(amount))
			Manager.play_sfx("pickup", global_position)
	Manager.spawn_impact(global_position, Color(0.4, 1.0, 0.6))
	queue_free()

extends Node3D
## Лёгкая декоративная анимация арены: вращение колец, пульсация света.

@export var spin_speed := 0.15
@export var bob_amplitude := 0.35
@export var bob_speed := 0.6
@export var pulse_min := 0.6
@export var pulse_max := 1.4
@export var pulse_speed := 1.2

var _t := randf() * TAU
var _base_pos := Vector3.ZERO
var _lights: Array[Light3D] = []

func _ready() -> void:
	_base_pos = position
	for child in find_children("*", "Light3D", false, false):
		if child is Light3D:
			_lights.append(child)
			_lights[-1].set_meta("base_energy", child.light_energy)

func _process(delta: float) -> void:
	_t += delta
	rotation.y += spin_speed * delta
	position.y = _base_pos.y + sin(_t * bob_speed) * bob_amplitude
	var pulse := lerpf(pulse_min, pulse_max, 0.5 + 0.5 * sin(_t * pulse_speed))
	for light in _lights:
		light.light_energy = light.get_meta("base_energy") * pulse

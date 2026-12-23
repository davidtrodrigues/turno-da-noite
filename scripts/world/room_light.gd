class_name RoomLight
extends OmniLight3D
## Luz de divisão com falhas ocasionais (candeeiro a morrer).

@export var flicker: float = 0.0     # 0 = estável, 1 = muito instável
@export var powered: bool = true : set = set_powered

var base_energy: float = 1.0
var _dip: float = 0.0

func _ready() -> void:
	base_energy = light_energy

## Falha momentânea (sinal visual de que algo passou por aqui).
func dip(seconds: float = 0.25) -> void:
	_dip = maxf(_dip, seconds)

func set_powered(v: bool) -> void:
	powered = v
	visible = v

func _process(delta: float) -> void:
	if not powered:
		return
	if _dip > 0.0:
		_dip -= delta
		light_energy = base_energy * randf_range(0.0, 0.45)
	else:
		light_energy = base_energy
		if flicker > 0.0 and randf() < flicker * 0.4 * delta:
			_dip = randf_range(0.05, 0.3)

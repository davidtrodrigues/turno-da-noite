class_name Interactable
extends StaticBody3D
## Corpo físico interativo (camada 2). Deteção por raycast em corpos, nunca em Area3D.

signal interacted(player: Node)

@export var prompt: String = "Interagir"
@export var enabled: bool = true
## > 0: tem de se manter E premido este tempo (em segundos) para interagir.
@export var hold_time: float = 0.0
## true: enquanto E estiver premido e o jogador olhar para aqui, está "ativo" (ex.: escutar numa grelha).
@export var continuous: bool = false
signal hold_started
signal hold_ended

func interact(player: Node) -> void:
	if enabled:
		interacted.emit(player)

func get_prompt() -> String:
	return prompt

## Cria um interativo com caixa de colisão já configurada.
static func make(pos: Vector3, size: Vector3, text: String) -> Interactable:
	var it := Interactable.new()
	it.collision_layer = 2
	it.collision_mask = 0
	it.prompt = text
	it.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	it.add_child(cs)
	return it

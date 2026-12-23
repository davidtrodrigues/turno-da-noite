class_name Blind
extends Node3D
## Estore de metal: só se baixa com a janela já fechada. É o único que gasta energia (enquanto fechado)
## e bloqueia a Visita de vez; levantado deixa ver (e ser visto).

signal state_changed(closed: bool)

var blind_id: String = ""
var room: String = ""
var closed: bool = false
var pivot: Node3D
var trigger: Interactable
var _tween: Tween
var _height: float = 1.3

## win: {pos, normal, width, height, room} (registo criado pelo Building).
func setup(id: String, win: Dictionary) -> void:
	blind_id = id
	room = win["room"]
	name = "Estore_" + id
	var w: float = win["width"]
	_height = win["height"]
	var normal: Vector3 = win["normal"]
	var top := (win["pos"] as Vector3) + normal * 0.12 + Vector3(0, _height * 0.5, 0)
	pivot = Node3D.new()
	pivot.position = top
	add_child(pivot)
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 0.08, _height, 0.03)
	slab.mesh = bm
	slab.material_override = Mats.get_mat("blind", Color(0.55, 0.5, 0.4), 1.0)
	slab.position.y = -_height * 0.5
	pivot.add_child(slab)
	# Caixa do estore (sempre visível no topo)
	var box := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(w + 0.14, 0.1, 0.1)
	box.mesh = cm
	box.material_override = Mats.get_mat("metal", Color(0.3, 0.28, 0.25))
	box.position = top + Vector3(0, 0.02, 0)
	add_child(box)
	# Alvo de interação: cobre sempre a janela inteira, mesmo com o estore levantado
	trigger = Interactable.make((win["pos"] as Vector3) + normal * 0.1, Vector3(w, _height, 0.1), "Fechar estore")
	trigger.name = "AlvoEstore"
	trigger.interacted.connect(func(_p: Node) -> void: toggle())
	add_child(trigger)
	pivot.scale.y = 0.12
	Power.tripped.connect(force_open)
	Game.night_started.connect(func(_n: int) -> void: force_open(true))

func toggle() -> void:
	if closed:
		_set_closed(false)
		return
	var pane: WindowPane = (get_parent() as Building).window_panes.get(room)
	if pane != null and not pane.closed:
		Game.toast.emit("Fecha primeiro a janela para baixar o estore.")
		return
	if Power.set_load("blind_" + blind_id, Config.BLIND_COST):
		_set_closed(true)

func _set_closed(v: bool, instant: bool = false) -> void:
	closed = v
	trigger.prompt = "Levantar estore" if closed else "Fechar estore"
	var target := 1.0 if closed else 0.12
	if _tween:
		_tween.kill()
	if instant:
		pivot.scale.y = target
	else:
		_tween = create_tween()
		_tween.tween_property(pivot, "scale:y", target, 0.5).set_trans(Tween.TRANS_SINE)
		Sound.play_at("estore", pivot.global_position, -4.0)
	if not closed:
		Power.set_load("blind_" + blind_id, 0.0)
	state_changed.emit(closed)

func force_open(instant: bool = false) -> void:
	if closed:
		_set_closed(false, instant)

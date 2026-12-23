class_name Grille
extends Node3D
## Grelha de conduta: dá para escutar (manter E) e para a fechar com a alavanca por baixo.

signal closed_changed(closed: bool)
signal listen_started
signal listen_ended

var grille_id: String = ""
var closed: bool = false
var normal: Vector3 = Vector3.FORWARD
var vent: Interactable
var latch: Interactable
var cover: MeshInstance3D
var lever: MeshInstance3D
var listening: bool = false
var _tween: Tween

## pos: centro da grelha na superfície da parede; normal: para dentro da divisão.
func setup(id: String, pos: Vector3, n: Vector3) -> void:
	grille_id = id
	normal = n
	name = "Grelha_" + id
	position = pos
	rotation.y = atan2(n.x, n.z)              # o +Z local aponta para a divisão
	var metal := Mats.get_mat("metal", Color(0.35, 0.37, 0.4))
	var dark := Mats.plain(Color(0.02, 0.02, 0.025))
	_box(Vector3(0.66, 0.41, 0.03), Vector3(0, 0, 0.015), metal)            # moldura
	_box(Vector3(0.58, 0.33, 0.034), Vector3(0, 0, 0.016), dark)            # interior escuro
	for i in 6:
		_box(Vector3(0.58, 0.022, 0.02), Vector3(0, -0.13 + i * 0.052, 0.03), metal)
	# Placa que tapa a grelha quando fechada (cresce a partir de cima)
	cover = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.6, 0.35, 0.02)
	cover.mesh = cm
	cover.material_override = Mats.get_mat("metal", Color(0.22, 0.24, 0.27))
	cover.position = Vector3(0, 0.175, 0.045)
	var cover_pivot := Node3D.new()
	cover_pivot.name = "PivotTampa"
	add_child(cover_pivot)
	cover_pivot.position = Vector3(0, 0.175, 0)
	cover.position = Vector3(0, -0.175, 0.045)
	cover_pivot.add_child(cover)
	cover_pivot.scale.y = 0.01
	cover.set_meta("pivot", cover_pivot)
	# Alavanca por baixo
	_box(Vector3(0.16, 0.12, 0.03), Vector3(0, -0.5, 0.015), metal)
	lever = _box(Vector3(0.04, 0.09, 0.04), Vector3(0, -0.5, 0.05), Mats.emissive(Color(0.2, 1.0, 0.3), 1.2))
	# Interativos
	vent = Interactable.make(Vector3(0, 0, 0.06), Vector3(0.7, 0.45, 0.12), "Encostar o ouvido (manter E)")
	vent.name = "Ouvido"
	vent.continuous = true
	vent.hold_started.connect(_on_listen_start)
	vent.hold_ended.connect(_on_listen_end)
	add_child(vent)
	latch = Interactable.make(Vector3(0, -0.5, 0.05), Vector3(0.2, 0.16, 0.1), "Fechar grelha")
	latch.name = "Alavanca"
	latch.interacted.connect(func(_p: Node) -> void: toggle())
	add_child(latch)
	Power.tripped.connect(force_open)
	Game.night_started.connect(func(_n: int) -> void: force_open(true))

func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _on_listen_start() -> void:
	listening = true
	listen_started.emit()

func _on_listen_end() -> void:
	listening = false
	listen_ended.emit()

func toggle() -> void:
	if closed:
		_set_closed(false)
	elif Power.set_load("grille_" + grille_id, Config.GRILLE_COST):
		_set_closed(true)

func _set_closed(v: bool, instant: bool = false) -> void:
	closed = v
	latch.prompt = "Abrir grelha" if closed else "Fechar grelha"
	lever.material_override = Mats.emissive(Color(1.0, 0.25, 0.2) if closed else Color(0.2, 1.0, 0.3), 1.2)
	var pv := cover.get_meta("pivot") as Node3D
	var target := 1.0 if closed else 0.01
	if _tween:
		_tween.kill()
	if instant:
		pv.scale.y = target
	else:
		_tween = create_tween()
		_tween.tween_property(pv, "scale:y", target, 0.35)
		Sound.play_at("grelha", global_position, -4.0)
	if not closed:
		Power.set_load("grille_" + grille_id, 0.0)
	closed_changed.emit(closed)

func force_open(instant: bool = false) -> void:
	if closed:
		_set_closed(false, instant)

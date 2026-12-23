class_name Door
extends Node3D
## Porta de ferro de correr: desliza para dentro da parede (nunca fica no caminho, abre sempre do lado certo).
## Fechada gasta energia, bloqueia o jogador e as criaturas. Abre sozinha quando o quadro dispara.

signal state_changed(closed: bool)

const WIDTH := 1.3
const HEIGHT := 2.15
const SLIDE_TIME := 0.7

var door_id: String = ""
var closed: bool = false
var leaf: Interactable      # alvo de interação (só camada 2): cobre sempre o vão, aberta ou fechada
var pivot: Node3D           # a folha de ferro (visual + colisão) que desliza
var _tween: Tween
var _closed_pos: Vector3
var _open_pos: Vector3
var _center: Vector3
var _axis: Vector3

## pos: centro da porta no plano da parede, ao nível do chão.
## hinge_sign: para que lado do eixo da parede a folha desliza ao abrir.
## swing_dir: mantido por compatibilidade (a porta de correr não abre para nenhum dos lados).
func setup(id: String, pos: Vector3, along_x: bool, hinge_sign: float, _swing_dir: float) -> void:
	door_id = id
	name = "Porta_" + id
	_axis = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	_center = pos
	_closed_pos = pos
	_open_pos = pos + _axis * hinge_sign * (WIDTH - 0.02)
	pivot = Node3D.new()
	pivot.position = _open_pos          # as noites começam com tudo aberto
	add_child(pivot)
	# Folha sólida (colide com o jogador; não é interativa)
	var body := StaticBody3D.new()
	body.name = "FolhaFerro"
	body.collision_layer = 1
	var size := Vector3(WIDTH - 0.04, HEIGHT, 0.06) if along_x else Vector3(0.06, HEIGHT, WIDTH - 0.04)
	body.position = Vector3(0, HEIGHT * 0.5, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	pivot.add_child(body)
	_build_visual(body, size, along_x)
	# Alvo de interação do vão
	var tsize := Vector3(WIDTH - 0.1, HEIGHT, 0.34) if along_x else Vector3(0.34, HEIGHT, WIDTH - 0.1)
	leaf = Interactable.make(pos + Vector3(0, HEIGHT * 0.5, 0), tsize, "Fechar porta")
	leaf.name = "AlvoPorta"
	leaf.interacted.connect(func(_p: Node) -> void: toggle())
	add_child(leaf)
	Power.tripped.connect(force_open)
	Game.night_started.connect(func(_n: int) -> void: force_open(true))

func _build_visual(body: Node3D, size: Vector3, along_x: bool) -> void:
	var iron := Mats.get_mat("metal", Color(0.2, 0.22, 0.24))
	var dark := Mats.get_mat("metal", Color(0.11, 0.12, 0.13))
	var rust := Mats.get_mat("metal", Color(0.36, 0.2, 0.12))
	var warn := Mats.plain(Color(0.78, 0.6, 0.08))
	var sheet := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	sheet.mesh = bm
	sheet.material_override = iron
	body.add_child(sheet)
	var long_axis: float = size.x if along_x else size.z
	for side in [-1.0, 1.0]:
		var off: float = side * (size.z * 0.5 + 0.015 if along_x else size.x * 0.5 + 0.015)
		# Nervuras horizontais e quatro filas de rebites em cada face
		for ry in [-0.6, 0.0, 0.6]:
			var rib := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(long_axis * 0.88, 0.1, 0.03) if along_x else Vector3(0.03, 0.1, long_axis * 0.88)
			rib.mesh = rm
			rib.material_override = dark
			rib.position = Vector3(0, ry, off) if along_x else Vector3(off, ry, 0)
			body.add_child(rib)
		for i in 7:
			var u: float = -long_axis * 0.4 + i * (long_axis * 0.8 / 6.0)
			for ry in [-0.97, 0.97]:
				var rv := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.025
				sm.height = 0.05
				sm.radial_segments = 6
				sm.rings = 3
				rv.mesh = sm
				rv.material_override = rust
				rv.position = Vector3(u, ry, off) if along_x else Vector3(off, ry, u)
				body.add_child(rv)
		# Faixa amarela de aviso no topo e roda do trinco
		var strip := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(long_axis * 0.88, 0.06, 0.02) if along_x else Vector3(0.02, 0.06, long_axis * 0.88)
		strip.mesh = stm
		strip.material_override = warn
		strip.position = Vector3(0, 0.88, off + side * 0.002) if along_x else Vector3(off + side * 0.002, 0.88, 0)
		body.add_child(strip)
		var wheel := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.07
		tm.outer_radius = 0.1
		tm.rings = 8
		tm.ring_segments = 4
		wheel.mesh = tm
		wheel.material_override = rust
		var wu: float = long_axis * 0.32
		if along_x:
			wheel.position = Vector3(wu, -0.05, off + side * 0.03)
			wheel.rotation.x = PI * 0.5
		else:
			wheel.position = Vector3(off + side * 0.03, -0.05, wu)
			wheel.rotation.z = PI * 0.5
		body.add_child(wheel)

func toggle() -> void:
	if closed:
		_set_closed(false)
		return
	# Não fecha com o jogador parado no vão (a folha fechada apanhava-o)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl != null:
		var c := _closed_center()
		if Vector2(pl.global_position.x, pl.global_position.z).distance_to(Vector2(c.x, c.z)) < 0.85:
			Game.toast.emit("Estás no caminho da porta.")
			return
	for c in get_tree().get_nodes_in_group("creature"):
		var cn := c as Node3D
		if cn.visible:
			var cc := _closed_center()
			if Vector2(cn.global_position.x, cn.global_position.z).distance_to(Vector2(cc.x, cc.z)) < 1.0:
				Game.toast.emit("Há algo na porta!")
				return
	if not Power.set_load("door_" + door_id, Config.DOOR_COST):
		return
	_set_closed(true)

## Sacode a folha (alguém a tentar entrar): pancadas no ferro.
func shake() -> void:
	if not closed:
		return
	var tw := create_tween()
	tw.tween_property(pivot, "position", _closed_pos + _axis * 0.03, 0.04)
	tw.tween_property(pivot, "position", _closed_pos - _axis * 0.025, 0.06)
	tw.tween_property(pivot, "position", _closed_pos, 0.05)

## Centro do vão (com a porta fechada).
func _closed_center() -> Vector3:
	return global_position + _center

func _set_closed(v: bool, instant: bool = false) -> void:
	closed = v
	leaf.prompt = "Abrir porta de ferro" if closed else "Fechar porta de ferro"
	var target := _closed_pos if closed else _open_pos
	if _tween:
		_tween.kill()
	if instant:
		pivot.position = target
	else:
		_tween = create_tween()
		_tween.tween_property(pivot, "position", target, SLIDE_TIME).set_trans(Tween.TRANS_SINE)
		if closed:
			Sound.play_at("porta_ferro_fechar", _center + Vector3(0, 1.0, 0), 2.0)
		else:
			Sound.play_at("porta_ferro_abrir", _center + Vector3(0, 1.0, 0), -2.0)
	if not closed:
		Power.set_load("door_" + door_id, 0.0)
	state_changed.emit(closed)

func force_open(instant: bool = false) -> void:
	if closed:
		_set_closed(false, instant)
	else:
		leaf.prompt = "Fechar porta de ferro"

class_name WindowPane
extends Node3D
## Janela de abrir: fechada atrasa a Visita (tem de a forçar, com muito barulho). Não gasta energia.
## Aberta arejaria a sala mas deixa a Visita entrar em silêncio. Só se abre com o estore levantado.
## Abre sozinha quando há apagão.

signal state_changed(closed: bool)

var window_id: String = ""
var room: String = ""
var closed: bool = false
var latch: Interactable
var pane: MeshInstance3D
var _tween: Tween
var _base_pos: Vector3

func setup(id: String, win: Dictionary) -> void:
	window_id = id
	room = win["room"]
	name = "Janela_" + id
	var w: float = win["width"]
	var h: float = win["height"]
	var normal: Vector3 = win["normal"]
	var c: Vector3 = win["pos"]
	# Folha de vidro: sobe e desce (aberta = quase toda recolhida)
	pane = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w - 0.06, h - 0.06, 0.03)
	pane.mesh = bm
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.75, 0.95, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	pane.material_override = glass
	_base_pos = c + normal * 0.05
	pane.position = _base_pos - Vector3(0, (h - 0.06) * 0.48, 0)
	pane.scale = Vector3(1, 0.04, 1)
	add_child(pane)
	# Trinco: uma barra de metal na parte baixa da janela
	var bar := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.34, 0.06, 0.05)
	bar.mesh = lm
	bar.material_override = Mats.get_mat("metal", Color(0.55, 0.5, 0.35))
	var lp := c + normal * 0.2 + Vector3(0, -h * 0.5 + 0.28, 0)
	bar.position = lp
	add_child(bar)
	latch = Interactable.make(lp, Vector3(0.7, 0.4, 0.14), "Fechar janela")
	latch.name = "TrincoJanela"
	latch.interacted.connect(func(_p: Node) -> void: toggle())
	add_child(latch)
	Power.tripped.connect(force_open)
	Game.night_started.connect(func(_n: int) -> void: force_open(true))

func toggle() -> void:
	if closed:
		var blind: Blind = (get_parent() as Building).blinds.get(room)
		if blind != null and blind.closed:
			Game.toast.emit("Levanta primeiro o estore para abrir a janela.")
			return
		_set_closed(false)
	else:
		_set_closed(true)

func _set_closed(v: bool, instant: bool = false) -> void:
	closed = v
	latch.prompt = "Abrir janela" if closed else "Fechar janela"
	var s := 1.0 if closed else 0.04
	var pos_y := 0.0 if closed else -(pane.mesh as BoxMesh).size.y * 0.48
	var target_pos := Vector3(_base_pos.x, _base_pos.y + pos_y, _base_pos.z)
	if _tween:
		_tween.kill()
	if instant:
		pane.scale.y = s
		pane.position = target_pos
	else:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(pane, "scale:y", s, 0.4).set_trans(Tween.TRANS_SINE)
		_tween.tween_property(pane, "position", target_pos, 0.4).set_trans(Tween.TRANS_SINE)
		Sound.play_at("janela_fechar" if closed else "janela_abrir", _base_pos, -2.0)
	state_changed.emit(closed)

## Pancadas: alguém a forçar a janela.
func rattle() -> void:
	var tw := create_tween()
	tw.tween_property(pane, "position:z", _base_pos.z + 0.02, 0.04)
	tw.tween_property(pane, "position:z", _base_pos.z - 0.02, 0.06)
	tw.tween_property(pane, "position:z", _base_pos.z, 0.05)

func force_open(instant: bool = false) -> void:
	if closed:
		_set_closed(false, instant)

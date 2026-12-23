class_name WallClocks
extends Node3D
## Três relógios de parede sincronizados com a noite, cada um com o seu estilo:
##   escritório: digital (LED vermelho, caixa preta)
##   receção:    digital (LCD verde-cinza, caixa clara) - desenho diferente do do escritório
##   copa:       analógico, de ponteiros
## Todos mostram a hora de jogo (00:00 -> 06:00) e quanto falta para as 06:00, que é o fim da noite.

var building: Building
var _office_time: Label3D
var _office_left: Label3D
var _recep_time: Label3D
var _recep_left: Label3D
var _hour_hand: Node3D
var _min_hand: Node3D
var _last: String = ""

func _ready() -> void:
	name = "RelogiosDeParede"
	_build_office()
	_build_reception()
	_build_kitchen()
	_update(true)

func _process(_delta: float) -> void:
	_update(false)

func _label(pos: Vector3, text: String, size: float, color: Color, rot_y: float) -> Label3D:
	var l := building.label3d(self, pos, text, size, color, rot_y)
	l.shaded = false
	l.outline_size = 0
	l.double_sided = false
	return l

## Escritório (parede oeste, vira para +X): LED vermelho num painel preto.
func _build_office() -> void:
	var black := Mats.plain(Color(0.03, 0.03, 0.035))
	building.box(self, Vector3(-10.93, 2.3, -4.5), Vector3(0.06, 0.5, 1.0), black, false)
	building.box(self, Vector3(-10.9, 2.3, -4.5), Vector3(0.02, 0.44, 0.94), Mats.plain(Color(0.08, 0.01, 0.01)), false)
	_office_time = _label(Vector3(-10.885, 2.36, -4.5), "00:00", 0.0042, Color(1.0, 0.12, 0.08), PI * 0.5)
	_office_left = _label(Vector3(-10.885, 2.18, -4.5), "faltam 6:00", 0.0016, Color(1.0, 0.45, 0.2), PI * 0.5)

## Receção (parede norte, vira para +Z): LCD de caixa clara, letras escuras.
func _build_reception() -> void:
	var shell := Mats.plain(Color(0.78, 0.78, 0.7))
	building.box(self, Vector3(-9.5, 2.3, 1.64), Vector3(0.84, 0.4, 0.07), shell, false)
	building.box(self, Vector3(-9.5, 2.3, 1.68), Vector3(0.74, 0.3, 0.02), Mats.plain(Color(0.62, 0.72, 0.55)), false)
	_recep_time = _label(Vector3(-9.5, 2.34, 1.695), "00:00", 0.0036, Color(0.1, 0.16, 0.1), 0.0)
	_recep_left = _label(Vector3(-9.5, 2.19, 1.695), "FALTAM 6:00", 0.0015, Color(0.12, 0.2, 0.12), 0.0)

## Copa (parede norte, vira para +Z): relógio de ponteiros.
func _build_kitchen() -> void:
	var c := Vector3(3.8, 2.3, 1.66)
	var frame := building.cyl(self, c, 0.36, 0.06, Mats.get_mat("wood", Color(0.2, 0.13, 0.08)), false)
	frame.rotation.x = PI * 0.5
	var face := building.cyl(self, c + Vector3(0, 0, 0.035), 0.32, 0.03, Mats.plain(Color(0.9, 0.88, 0.8)), false)
	face.rotation.x = PI * 0.5
	var tick := Mats.plain(Color(0.08, 0.06, 0.05))
	for i in 12:
		var a := TAU * i / 12.0
		var big := i % 3 == 0
		var t := building.box(self, c + Vector3(sin(a) * 0.27, cos(a) * 0.27, 0.055), Vector3(0.03 if big else 0.018, 0.07 if big else 0.04, 0.01), tick, false)
		t.rotation.z = -a
	_hour_hand = _hand(c, 0.17, 0.035, Color(0.06, 0.05, 0.05))
	_min_hand = _hand(c, 0.26, 0.022, Color(0.06, 0.05, 0.05))
	building.cyl(self, c + Vector3(0, 0, 0.09), 0.025, 0.02, Mats.plain(Color(0.06, 0.05, 0.05)), false).rotation.x = PI * 0.5

func _hand(center: Vector3, length: float, width: float, color: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = center + Vector3(0, 0, 0.06 + length * 0.05)
	add_child(pivot)
	building.box(pivot, Vector3(0, length * 0.5 - 0.02, 0), Vector3(width, length, 0.012), Mats.plain(color), false)
	return pivot

func _update(force: bool) -> void:
	var mins_f := Game.night_time / Config.NIGHT_REAL_SECONDS * 360.0
	# Ponteiros: anda suavemente
	_hour_hand.rotation.z = -(mins_f / 720.0) * TAU
	_min_hand.rotation.z = -(fmod(mins_f, 60.0) / 60.0) * TAU
	var t := Game.clock_string()
	if not force and t == _last:
		return
	_last = t
	var left := Game.remaining_string()
	_office_time.text = t
	_office_left.text = "faltam %s" % left
	_recep_time.text = t
	_recep_left.text = "FALTAM %s" % left

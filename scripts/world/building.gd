class_name Building
extends Node3D
## Edifício de escritórios gerado por código: 7 divisões, mobília low-poly e luz própria por divisão.

const H := 3.0          # altura do teto
const T := 0.2          # espessura das paredes
const DOOR_H := 2.2

# Divisões: Rect2(x, z, largura, profundidade)
const ROOMS := {
	"escritorio": Rect2(-11, -8, 8, 6.5),
	"arquivo": Rect2(-3, -8, 8, 6.5),
	"tecnica": Rect2(5, -8, 6, 6.5),
	"corredor": Rect2(-11, -1.5, 22, 3),
	"rececao": Rect2(-11, 1.5, 10, 6.5),
	"copa": Rect2(-1, 1.5, 6, 6.5),
	"wc": Rect2(5, 1.5, 6, 6.5),
}
const NAMES_PT := {
	"escritorio": "Escritório", "arquivo": "Arquivo", "tecnica": "Sala técnica",
	"corredor": "Corredor", "rececao": "Receção", "copa": "Copa", "wc": "Casa de banho",
}
# Cor da luz de cada divisão (para as distinguir logo à primeira vista)
const LIGHT_COLORS := {
	"escritorio": Color(1.0, 0.76, 0.42),
	"corredor": Color(0.78, 0.95, 0.82),
	"rececao": Color(1.0, 0.5, 0.58),
	"arquivo": Color(0.55, 0.72, 1.0),
	"copa": Color(1.0, 0.95, 0.5),
	"wc": Color(0.6, 1.0, 1.0),
	"tecnica": Color(1.0, 0.3, 0.25),
}
const LIGHT_FLICKER := {"corredor": 0.5, "arquivo": 0.25, "wc": 0.35, "tecnica": 0.15}

var wall_mats: Dictionary = {}
var floor_mats: Dictionary = {}
var ext_mat: Material
var room_lights: Dictionary = {}    # nome -> Array[RoomLight]
var windows: Array[Dictionary] = [] # {pos, normal, width, height, room}
var spawn_point := Vector3(-8.6, 0.05, -4.5)
var monitor_it: Interactable        # monitor das câmaras
var shop_it: Interactable           # computador da loja
var panel_it: Interactable          # quadro elétrico
var panel_label: Label3D
var panel_led: MeshInstance3D
var fixture_mats: Array[StandardMaterial3D] = []
var doors: Dictionary = {}          # id -> Door
var blinds: Dictionary = {}         # sala -> Blind
var window_panes: Dictionary = {}   # sala -> WindowPane
var grilles: Dictionary = {}        # sala -> Grille
var hide_spots: Array[Vector3] = []

func _ready() -> void:
	_make_materials()
	_build_base()
	_build_walls()
	_build_floors_ceilings()
	_build_lights()
	_build_street()
	_furnish_office()
	_furnish_corridor()
	_furnish_reception()
	_furnish_archive()
	_furnish_kitchen()
	_furnish_bathroom()
	_furnish_tech()
	_build_doors()
	_build_blinds()
	_build_ducts()
	_build_hide_spots()

## Dois esconderijos: uma cabine da casa de banho e o espaço atrás do balcão da receção.
func _build_hide_spots() -> void:
	var p := room_node("esconderijos")
	var defs := [
		[Vector3(9.7, 0.0, 4.6), Vector3(1.0, 1.8, 1.2), PI * 0.5, "Esconder-se na cabine"],
		[Vector3(-6.0, 0.0, 6.9), Vector3(3.0, 1.8, 0.8), 0.0, "Esconder-se atrás do balcão"],
	]
	for d: Array in defs:
		var pos: Vector3 = d[0]
		var spot := Interactable.make(pos + Vector3(0, 0.9, 0), d[1], d[3])
		spot.name = "Esconderijo_%d" % hide_spots.size()
		var yaw_: float = d[2]
		spot.interacted.connect(func(pl: Node) -> void: (pl as Player).hide_in(pos + Vector3(0, 0.05, 0), yaw_))
		p.add_child(spot)
		hide_spots.append(pos)

## Liga/desliga todas as luzes do edifício (apagão do quadro).
func set_lights(on: bool) -> void:
	for n: String in room_lights:
		for l: RoomLight in room_lights[n]:
			l.powered = on
	for m in fixture_mats:
		m.emission_energy_multiplier = 1.6 if on else 0.0
		m.albedo_color = m.emission if on else Color(0.05, 0.05, 0.05)

func room_center(name: String) -> Vector3:
	var r: Rect2 = ROOMS[name]
	var c := r.get_center()
	return Vector3(c.x, 0.0, c.y)

## Divisão em que está um ponto do mundo ("" se estiver fora).
func room_at(p: Vector3) -> String:
	for n: String in ROOMS:
		if (ROOMS[n] as Rect2).has_point(Vector2(p.x, p.z)):
			return n
	return ""

# ---------------------------------------------------------------- materiais
func _make_materials() -> void:
	ext_mat = Mats.get_mat("concrete", Color(0.16, 0.16, 0.18))
	wall_mats = {
		"escritorio": Mats.get_mat("wallpaper", Color(0.55, 0.47, 0.32)),
		"corredor": Mats.get_mat("plaster", Color(0.38, 0.5, 0.42)),
		"rececao": Mats.get_mat("wallpaper", Color(0.55, 0.3, 0.35)),
		"arquivo": Mats.get_mat("plaster", Color(0.34, 0.42, 0.56)),
		"copa": Mats.get_mat("plaster", Color(0.6, 0.56, 0.32)),
		"wc": Mats.get_mat("tile", Color(0.45, 0.62, 0.62)),
		"tecnica": Mats.get_mat("concrete", Color(0.42, 0.4, 0.42)),
	}
	floor_mats = {
		"escritorio": Mats.get_mat("carpet", Color(0.3, 0.22, 0.18)),
		"corredor": Mats.get_mat("tile", Color(0.34, 0.34, 0.3)),
		"rececao": Mats.get_mat("carpet", Color(0.34, 0.14, 0.18)),
		"arquivo": Mats.get_mat("concrete", Color(0.34, 0.34, 0.38)),
		"copa": Mats.get_mat("tile", Color(0.62, 0.55, 0.38)),
		"wc": Mats.get_mat("tile", Color(0.4, 0.52, 0.52)),
		"tecnica": Mats.get_mat("metal", Color(0.26, 0.26, 0.3)),
	}

# ---------------------------------------------------------------- primitivas
func box(parent: Node, pos: Vector3, size: Vector3, mat: Material, collide: bool = true, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func cyl(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func sphere(parent: Node, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func label3d(parent: Node, pos: Vector3, text: String, size: float, color: Color, rot_y: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = size
	l.modulate = color
	l.outline_size = 4
	l.position = pos
	l.rotation.y = rot_y
	parent.add_child(l)
	return l

func room_node(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Props_" + name
	add_child(n)
	return n

# ---------------------------------------------------------------- estrutura
func _build_base() -> void:
	# Laje escura sob o edifício + colisão do chão
	box(self, Vector3(0, -0.06, 0), Vector3(23, 0.08, 17), ext_mat, false)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 1, 80)
	cs.shape = bs
	cs.position.y = -0.5
	sb.add_child(cs)
	add_child(sb)

func _build_walls() -> void:
	var W := wall_mats
	var win := [1.0, 2.3]
	# Fachada norte (A = exterior, B = interior)
	wall(Vector2(-11, -8), Vector2(-3, -8), ext_mat, W["escritorio"], [[3.0, 6.0, win[0], win[1]]])
	wall(Vector2(-3, -8), Vector2(5, -8), ext_mat, W["arquivo"])
	wall(Vector2(5, -8), Vector2(11, -8), ext_mat, W["tecnica"], [[3.0, 5.0, win[0], win[1]]])
	# Fachada sul (A = interior, B = exterior)
	wall(Vector2(-11, 8), Vector2(-1, 8), W["rececao"], ext_mat, [[3.0, 7.0, win[0], win[1]]])
	wall(Vector2(-1, 8), Vector2(5, 8), W["copa"], ext_mat, [[1.0, 4.0, win[0], win[1]]])
	wall(Vector2(5, 8), Vector2(11, 8), W["wc"], ext_mat)
	# Topo oeste
	wall(Vector2(-11, -8), Vector2(-11, -1.5), ext_mat, W["escritorio"])
	wall(Vector2(-11, -1.5), Vector2(-11, 1.5), ext_mat, W["corredor"])
	wall(Vector2(-11, 1.5), Vector2(-11, 8), ext_mat, W["rececao"])
	# Topo este
	wall(Vector2(11, -8), Vector2(11, -1.5), W["tecnica"], ext_mat)
	wall(Vector2(11, -1.5), Vector2(11, 1.5), W["corredor"], ext_mat)
	wall(Vector2(11, 1.5), Vector2(11, 8), W["wc"], ext_mat)
	# Corredor, lado norte (A = divisão, B = corredor)
	wall(Vector2(-11, -1.5), Vector2(-3, -1.5), W["escritorio"], W["corredor"], [[3.35, 4.65, 0.0, DOOR_H]])
	wall(Vector2(-3, -1.5), Vector2(5, -1.5), W["arquivo"], W["corredor"], [[3.35, 4.65, 0.0, DOOR_H]])
	wall(Vector2(5, -1.5), Vector2(11, -1.5), W["tecnica"], W["corredor"], [[2.35, 3.65, 0.0, DOOR_H]])
	# Corredor, lado sul (A = corredor, B = divisão)
	wall(Vector2(-11, 1.5), Vector2(-1, 1.5), W["corredor"], W["rececao"], [[4.35, 5.65, 0.0, DOOR_H]])
	wall(Vector2(-1, 1.5), Vector2(5, 1.5), W["corredor"], W["copa"], [[2.35, 3.65, 0.0, DOOR_H]])
	wall(Vector2(5, 1.5), Vector2(11, 1.5), W["corredor"], W["wc"], [[2.35, 3.65, 0.0, DOOR_H]])
	# Divisórias internas
	wall(Vector2(-3, -8), Vector2(-3, -1.5), W["escritorio"], W["arquivo"])
	wall(Vector2(5, -8), Vector2(5, -1.5), W["arquivo"], W["tecnica"], [[2.35, 3.65, 0.0, DOOR_H]])
	wall(Vector2(-1, 1.5), Vector2(-1, 8), W["rececao"], W["copa"])
	wall(Vector2(5, 1.5), Vector2(5, 8), W["copa"], W["wc"])
	# Janelas: molduras, vidro e registo (para estores e vigilância)
	_window(Vector2(-11, -8), Vector2(1, 0), 3.0, 6.0, win[0], win[1], "escritorio", Vector3(0, 0, 1))
	_window(Vector2(-11, 8), Vector2(1, 0), 3.0, 7.0, win[0], win[1], "rececao", Vector3(0, 0, -1))
	_window(Vector2(-1, 8), Vector2(1, 0), 1.0, 4.0, win[0], win[1], "copa", Vector3(0, 0, -1))
	_window(Vector2(5, -8), Vector2(1, 0), 3.0, 5.0, win[0], win[1], "tecnica", Vector3(0, 0, 1))     # sala do quadro: 4 janelas no total

## Parede alinhada a X ou Z entre a e b. Lado A = menor coordenada perpendicular.
## openings: [t0, t1, y0, y1] em metros ao longo da parede.
func wall(a: Vector2, b: Vector2, mat_a: Material, mat_b: Material, openings: Array = []) -> void:
	var along_x := is_equal_approx(a.y, b.y)
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var t := 0.0
	for o: Array in openings:
		if o[0] > t:
			_piece(body, a, dir, along_x, t, o[0], 0.0, H, mat_a, mat_b)
		if o[2] > 0.0:
			_piece(body, a, dir, along_x, o[0], o[1], 0.0, o[2], mat_a, mat_b)
		if o[3] < H:
			_piece(body, a, dir, along_x, o[0], o[1], o[3], H, mat_a, mat_b)
		t = o[1]
	if t < length:
		_piece(body, a, dir, along_x, t, length, 0.0, H, mat_a, mat_b)

func _piece(body: StaticBody3D, a: Vector2, dir: Vector2, along_x: bool, t0: float, t1: float, y0: float, y1: float, mat_a: Material, mat_b: Material) -> void:
	var mid := a + dir * (t0 + t1) * 0.5
	var seg := t1 - t0
	var size := Vector3(seg, y1 - y0, T) if along_x else Vector3(T, y1 - y0, seg)
	var center := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)
	# Visual: duas lajes, uma por lado, cada uma com o material da sua divisão
	var half := size
	if along_x:
		half.z = T * 0.5
	else:
		half.x = T * 0.5
	for side in 2:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = half
		mi.mesh = bm
		mi.material_override = mat_a if side == 0 else mat_b
		var o := T * 0.25 * (-1.0 if side == 0 else 1.0)
		mi.position = center + (Vector3(0, 0, o) if along_x else Vector3(o, 0, 0))
		add_child(mi)

func _window(a: Vector2, dir: Vector2, t0: float, t1: float, y0: float, y1: float, room: String, normal: Vector3) -> void:
	var mid := a + dir * (t0 + t1) * 0.5
	var w := t1 - t0
	var h := y1 - y0
	var frame := Mats.get_mat("wood", Color(0.2, 0.15, 0.1))
	var c := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var th := T + 0.06
	box(self, c + Vector3(0, h * 0.5, 0), Vector3(w + 0.1, 0.06, th), frame, false)
	box(self, c - Vector3(0, h * 0.5, 0), Vector3(w + 0.1, 0.06, th + 0.12), frame, false)
	box(self, c + Vector3(w * 0.5, 0, 0), Vector3(0.06, h, th), frame, false)
	box(self, c - Vector3(w * 0.5, 0, 0), Vector3(0.06, h, th), frame, false)
	box(self, c, Vector3(0.04, h, th), frame, false)           # montante central
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.7, 0.9, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	box(self, c, Vector3(w, h, 0.02), glass, false)
	windows.append({"pos": c, "normal": normal, "width": w, "height": h, "room": room})

func _build_floors_ceilings() -> void:
	var ceil_mat := Mats.get_mat("plaster", Color(0.3, 0.3, 0.3))
	for n: String in ROOMS:
		var r: Rect2 = ROOMS[n]
		var c := r.get_center()
		var sz := Vector3(r.size.x - T, 0.04, r.size.y - T)
		box(self, Vector3(c.x, -0.02, c.y), sz, floor_mats[n], false)
		box(self, Vector3(c.x, H + 0.03, c.y), Vector3(sz.x, 0.06, sz.z), ceil_mat, false)

func _build_lights() -> void:
	for n: String in ROOMS:
		var r: Rect2 = ROOMS[n]
		var count := 3 if n == "corredor" else 1
		var arr: Array[RoomLight] = []
		for i in count:
			var c := r.get_center()
			if count > 1:
				c.x = r.position.x + r.size.x * (i + 0.5) / count
			var l := RoomLight.new()
			l.name = "Luz_%s_%d" % [n, i]
			l.light_color = LIGHT_COLORS[n]
			l.light_energy = 1.3 if count == 1 else 1.0
			l.omni_range = 9.0
			l.omni_attenuation = 1.2
			l.shadow_enabled = true
			l.flicker = LIGHT_FLICKER.get(n, 0.0)
			l.position = Vector3(c.x, H - 0.45, c.y)
			add_child(l)
			arr.append(l)
			# Armação do candeeiro
			var fm := Mats.emissive(LIGHT_COLORS[n] * 1.0, 1.6)
			fixture_mats.append(fm)
			box(self, Vector3(c.x, H - 0.08, c.y), Vector3(1.0, 0.06, 0.25), fm, false)
		room_lights[n] = arr

func _build_street() -> void:
	# Chão da rua e passeio
	box(self, Vector3(0, -0.12, 0), Vector3(120, 0.1, 120), Mats.get_mat("concrete", Color(0.1, 0.1, 0.12)), false)
	var side := Mats.get_mat("concrete", Color(0.22, 0.22, 0.24))
	box(self, Vector3(0, -0.07, -10.5), Vector3(40, 0.1, 5), side, false)
	box(self, Vector3(0, -0.07, 10.5), Vector3(40, 0.1, 5), side, false)
	# Prédios em silhueta do outro lado da rua, com janelas acesas ao acaso
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for s: int in [-1, 1]:
		var x := -30.0
		while x < 30.0:
			var w := rng.randf_range(5.0, 9.0)
			var h := rng.randf_range(10.0, 22.0)
			var z := 26.0 * s
			var bm := Mats.get_mat("concrete", Color(0.08, 0.08, 0.11))
			box(self, Vector3(x + w * 0.5, h * 0.5, z), Vector3(w, h, 8), bm, false)
			for wy in range(2, int(h) - 1, 3):
				for wx in range(0, int(w) - 1, 2):
					if rng.randf() < 0.12:
						var tone := Color(1.0, 0.8, 0.45) if rng.randf() < 0.7 else Color(0.5, 0.8, 1.0)
						var zz := z - 4.02 * s
						box(self, Vector3(x + 1.0 + wx, wy, zz), Vector3(0.9, 1.2, 0.05), Mats.emissive(tone, 1.2), false)
			x += w + rng.randf_range(0.5, 2.0)
	# Candeeiros de rua
	for pos: Vector3 in [Vector3(-6.5, 0, -12.5), Vector3(4.0, 0, 12.5), Vector3(-5.0, 0, 12.5)]:
		var pole := Mats.get_mat("metal", Color(0.15, 0.15, 0.17))
		cyl(self, pos + Vector3(0, 2.5, 0), 0.07, 5.0, pole, false)
		box(self, pos + Vector3(0, 5.0, 0), Vector3(0.7, 0.1, 0.3), Mats.emissive(Color(1.0, 0.65, 0.3), 3.0), false)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.65, 0.3)
		l.light_energy = 2.2
		l.omni_range = 14.0
		l.position = pos + Vector3(0, 4.8, 0)
		add_child(l)

# ---------------------------------------------------------------- mobília
func _furnish_office() -> void:
	var p := room_node("escritorio")
	var wood := Mats.get_mat("wood", Color(0.38, 0.24, 0.13))
	var dark := Mats.get_mat("wood", Color(0.22, 0.14, 0.09))
	var metal := Mats.get_mat("metal", Color(0.3, 0.32, 0.35))
	var fabric := Mats.get_mat("carpet", Color(0.12, 0.2, 0.18))
	# Tapete
	box(p, Vector3(-8.6, 0.012, -4.5), Vector3(3.2, 0.02, 2.8), Mats.get_mat("carpet", Color(0.4, 0.12, 0.1)), false)
	# Secretária principal (encostada à parede oeste)
	box(p, Vector3(-10.0, 0.75, -4.5), Vector3(1.1, 0.06, 2.4), wood, false)
	box(p, Vector3(-10.0, 0.37, -5.6), Vector3(1.0, 0.72, 0.08), dark, false)
	box(p, Vector3(-10.0, 0.37, -3.4), Vector3(1.0, 0.72, 0.08), dark, false)
	box(p, Vector3(-10.5, 0.37, -4.5), Vector3(0.05, 0.72, 2.3), dark, false)
	box(p, Vector3(-10.0, 0.4, -4.5), Vector3(1.1, 0.78, 2.4), wood, true).visible = false
	# Monitor das câmaras (o ecrã é substituído por um SubViewport na fase 3)
	box(p, Vector3(-10.35, 1.08, -4.5), Vector3(0.14, 0.7, 0.98), Mats.get_mat("metal", Color(0.12, 0.12, 0.13)), false)
	box(p, Vector3(-10.35, 0.78, -4.5), Vector3(0.3, 0.04, 0.3), Mats.get_mat("metal", Color(0.12, 0.12, 0.13)), false)
	var screen := box(p, Vector3(-10.27, 1.08, -4.5), Vector3(0.02, 0.64, 0.92), Mats.plain(Color(0.01, 0.01, 0.012)), false)
	screen.name = "MonitorScreen"        # o CctvSystem põe a imagem por cima
	var mon := Interactable.make(Vector3(-10.3, 1.08, -4.5), Vector3(0.3, 0.75, 1.05), "Mudar de câmara (ou prime 1-9)")
	mon.name = "MonitorCameras"
	monitor_it = mon
	p.add_child(mon)
	# Tabuleiros de papel (entrada e saída) e candeeiro de secretária
	# (tabuleiros, documentos e carimbo são criados por DeskWork)
	cyl(p, Vector3(-10.3, 0.82, -3.7), 0.08, 0.05, metal, false)
	box(p, Vector3(-10.3, 1.0, -3.7), Vector3(0.04, 0.35, 0.04), metal, false)
	box(p, Vector3(-10.1, 1.18, -3.7), Vector3(0.3, 0.05, 0.14), Mats.emissive(Color(1.0, 0.85, 0.5), 1.5), false)
	# Cadeira
	cyl(p, Vector3(-8.9, 0.25, -4.5), 0.05, 0.5, metal, false)
	box(p, Vector3(-8.9, 0.5, -4.5), Vector3(0.5, 0.08, 0.5), fabric, false)
	box(p, Vector3(-8.65, 0.82, -4.5), Vector3(0.07, 0.55, 0.48), fabric, false)
	box(p, Vector3(-8.9, 0.04, -4.5), Vector3(0.55, 0.05, 0.08), metal, false)
	box(p, Vector3(-8.9, 0.04, -4.5), Vector3(0.08, 0.05, 0.55), metal, false)
	# Computador da loja (secretária pequena junto à parede este)
	box(p, Vector3(-3.7, 0.74, -3.2), Vector3(0.7, 0.06, 1.3), wood, true)
	box(p, Vector3(-3.7, 0.37, -3.2), Vector3(0.6, 0.72, 1.2), dark, false)
	box(p, Vector3(-3.55, 0.99, -3.2), Vector3(0.08, 0.4, 0.55), Mats.get_mat("metal", Color(0.14, 0.14, 0.15)), false)
	box(p, Vector3(-3.6, 0.95, -3.2), Vector3(0.02, 0.34, 0.5), Mats.emissive(Color(0.35, 0.6, 1.0), 1.3), false)
	label3d(p, Vector3(-3.61, 0.97, -3.2), "LOJA", 0.004, Color(0.8, 0.9, 1.0), -PI * 0.5)
	var shop := Interactable.make(Vector3(-3.7, 1.0, -3.2), Vector3(0.7, 0.5, 0.8), "Abrir a loja")
	shop.name = "ComputadorLoja"
	shop_it = shop
	p.add_child(shop)
	# Estante com livros e arquivadores
	box(p, Vector3(-10.75, 1.0, -2.3), Vector3(0.4, 2.0, 1.6), dark, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for shelf in 4:
		var x := -10.5
		for i in 6:
			var bw := rng.randf_range(0.05, 0.1)
			var col := Color.from_hsv(rng.randf(), 0.5, rng.randf_range(0.25, 0.5))
			box(p, Vector3(-10.52, 0.35 + shelf * 0.45, -2.95 + i * 0.25), Vector3(0.22, 0.32, bw), Mats.plain(col), false)
			x += 0.1
	# Lixo, planta, relógio de parede
	cyl(p, Vector3(-9.4, 0.22, -2.0), 0.18, 0.44, metal, false)
	cyl(p, Vector3(-3.6, 0.2, -7.4), 0.22, 0.4, Mats.get_mat("concrete", Color(0.4, 0.2, 0.15)), false)
	for i in 5:
		sphere(p, Vector3(-3.6 + rng.randf_range(-0.2, 0.2), 0.7 + i * 0.12, -7.4 + rng.randf_range(-0.2, 0.2)), 0.2, Mats.plain(Color(0.1, 0.35, 0.15)))
	# (os relógios de parede do escritório, receção e copa estão em WallClocks)
	# Porta (moldura simples; a porta móvel vem na fase 3)
	_door_frame(Vector3(-7.0, 0, -1.5), true)

func _furnish_corridor() -> void:
	var p := room_node("corredor")
	var metal := Mats.get_mat("metal", Color(0.25, 0.3, 0.3))
	# Bancos junto à parede e extintor
	box(p, Vector3(-2.0, 0.25, -1.1), Vector3(1.6, 0.08, 0.4), Mats.get_mat("wood", Color(0.3, 0.2, 0.12)), true)
	box(p, Vector3(-2.0, 0.12, -1.1), Vector3(1.4, 0.24, 0.3), metal, false)
	cyl(p, Vector3(-10.4, 0.8, -1.2), 0.1, 0.5, Mats.plain(Color(0.7, 0.1, 0.1)), false)
	# Cartaz de saída
	box(p, Vector3(-10.9, 2.5, 0.0), Vector3(0.05, 0.25, 0.6), Mats.emissive(Color(0.2, 1.0, 0.4), 1.5), false)
	# Máquina de café fora de uso
	box(p, Vector3(9.9, 0.9, 1.15), Vector3(0.9, 1.8, 0.5), Mats.get_mat("metal", Color(0.4, 0.15, 0.15)), true)
	box(p, Vector3(9.9, 1.3, 0.88), Vector3(0.6, 0.5, 0.02), Mats.emissive(Color(1.0, 0.7, 0.3), 0.8), false)
	# Candeeiros de teto sujos e marcas no chão
	for i in 6:
		box(p, Vector3(-8.0 + i * 3.2, 0.012, randf_range(-0.8, 0.8)), Vector3(0.5, 0.01, 0.3), Mats.plain(Color(0.08, 0.06, 0.05)), false)

func _furnish_reception() -> void:
	var p := room_node("rececao")
	var wood := Mats.get_mat("wood", Color(0.3, 0.17, 0.12))
	var leather := Mats.get_mat("carpet", Color(0.35, 0.1, 0.1))
	# Balcão
	box(p, Vector3(-6.0, 0.55, 5.8), Vector3(3.6, 1.1, 0.7), wood, true)
	box(p, Vector3(-6.0, 1.12, 5.8), Vector3(3.8, 0.06, 0.85), Mats.get_mat("concrete", Color(0.1, 0.1, 0.12)), false)
	box(p, Vector3(-5.2, 1.4, 5.8), Vector3(0.4, 0.35, 0.05), Mats.emissive(Color(1.0, 0.5, 0.6), 0.6), false)
	label3d(p, Vector3(-1.12, 2.1, 5.0), "RECEÇÃO", 0.01, Color(0.95, 0.8, 0.6), -PI * 0.5)
	# Sofá e mesa baixa
	box(p, Vector3(-9.8, 0.3, 5.5), Vector3(0.9, 0.5, 2.4), leather, true)
	box(p, Vector3(-10.25, 0.7, 5.5), Vector3(0.2, 0.6, 2.4), leather, false)
	box(p, Vector3(-8.7, 0.25, 5.5), Vector3(0.7, 0.05, 1.2), wood, true)
	box(p, Vector3(-8.7, 0.3, 5.5), Vector3(0.3, 0.02, 0.4), Mats.get_mat("paper", Color(0.75, 0.7, 0.6)), false, 0.4)
	# Plantas e quadro
	cyl(p, Vector3(-2.0, 0.25, 7.2), 0.28, 0.5, Mats.get_mat("concrete", Color(0.4, 0.2, 0.15)), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 6:
		sphere(p, Vector3(-2.0 + rng.randf_range(-0.25, 0.25), 0.8 + i * 0.14, 7.2 + rng.randf_range(-0.25, 0.25)), 0.25, Mats.plain(Color(0.08, 0.3, 0.12)))
	box(p, Vector3(-10.93, 1.9, 6.2), Vector3(0.05, 0.9, 1.4), Mats.plain(Color(0.15, 0.1, 0.1)), false)
	box(p, Vector3(-10.9, 1.9, 6.2), Vector3(0.03, 0.7, 1.2), Mats.plain(Color(0.35, 0.28, 0.4)), false)
	_door_frame(Vector3(-6.0, 0, 1.5), true)

func _furnish_archive() -> void:
	var p := room_node("arquivo")
	var shelf := Mats.get_mat("metal", Color(0.3, 0.34, 0.4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Três filas de estantes metálicas com pastas
	for row in 3:
		var z := -7.0 + row * 1.45
		for seg in 2:
			var x := -1.4 + seg * 4.5     # deixa um corredor de 1,5 m entre os dois blocos
			box(p, Vector3(x, 1.1, z), Vector3(3.0, 2.2, 0.55), shelf, true)
			for level in 5:
				for i in 11:
					var col := Color.from_hsv(rng.randf_range(0.05, 0.15), 0.4, rng.randf_range(0.35, 0.65))
					box(p, Vector3(x - 1.3 + i * 0.26, 0.3 + level * 0.42, z + 0.28), Vector3(0.18, 0.3, 0.04), Mats.plain(col), false)
	# Caixas empilhadas e candeeiro tombado
	for i in 4:
		box(p, Vector3(4.2, 0.2 + i * 0.4, -2.3), Vector3(0.7, 0.4, 0.6), Mats.get_mat("paper", Color(0.5, 0.42, 0.3)), true, i * 0.2)
	box(p, Vector3(-2.2, 0.4, -2.2), Vector3(0.6, 0.8, 0.6), shelf, true)
	_door_frame(Vector3(1.0, 0, -1.5), true)
	_door_frame(Vector3(5.0, 0, -5.0), false)

func _furnish_kitchen() -> void:
	var p := room_node("copa")
	var counter := Mats.get_mat("tile", Color(0.7, 0.7, 0.65))
	var wood := Mats.get_mat("wood", Color(0.35, 0.25, 0.15))
	# Bancada com lava-loiça ao longo da parede sul
	box(p, Vector3(2.0, 0.45, 7.55), Vector3(4.6, 0.9, 0.7), wood, true)
	box(p, Vector3(2.0, 0.92, 7.55), Vector3(4.7, 0.06, 0.8), counter, false)
	box(p, Vector3(2.8, 0.88, 7.55), Vector3(0.6, 0.06, 0.45), Mats.get_mat("metal", Color(0.5, 0.5, 0.52)), false)
	cyl(p, Vector3(2.8, 1.15, 7.8), 0.025, 0.4, Mats.get_mat("metal", Color(0.6, 0.6, 0.62)), false)
	# Frigorífico e micro-ondas
	box(p, Vector3(4.4, 0.95, 3.0), Vector3(0.8, 1.9, 0.8), Mats.get_mat("metal", Color(0.7, 0.72, 0.7)), true)
	box(p, Vector3(4.0, 1.1, 3.0), Vector3(0.03, 0.8, 0.05), Mats.get_mat("metal", Color(0.2, 0.2, 0.2)), false)
	box(p, Vector3(0.9, 1.15, 7.55), Vector3(0.5, 0.3, 0.4), Mats.get_mat("metal", Color(0.15, 0.15, 0.17)), false)
	box(p, Vector3(0.9, 1.15, 7.34), Vector3(0.3, 0.2, 0.02), Mats.emissive(Color(1.0, 0.9, 0.4), 0.5), false)
	# Mesa com cadeiras
	box(p, Vector3(1.4, 0.74, 4.2), Vector3(1.6, 0.06, 1.0), wood, true)
	for sx in [-0.7, 0.7]:
		for sz in [-0.4, 0.4]:
			box(p, Vector3(1.4 + sx, 0.37, 4.2 + sz), Vector3(0.06, 0.74, 0.06), wood, false)
	for i in 3:
		box(p, Vector3(0.8 + i * 0.6, 0.45, 3.4), Vector3(0.4, 0.05, 0.4), wood, false)
		box(p, Vector3(0.8 + i * 0.6, 0.65, 3.2), Vector3(0.4, 0.4, 0.04), wood, false)
	# Canecas na mesa
	for i in 3:
		cyl(p, Vector3(1.0 + i * 0.4, 0.82, 4.2), 0.05, 0.1, Mats.plain(Color(0.85, 0.85, 0.8)), false)
	_door_frame(Vector3(2.0, 0, 1.5), true)

func _furnish_bathroom() -> void:
	var p := room_node("wc")
	var tile := Mats.get_mat("tile", Color(0.8, 0.85, 0.85))
	var stall := Mats.get_mat("metal", Color(0.25, 0.4, 0.45))
	# Três cabines ao longo da parede este
	for i in 3:
		var z := 3.0 + i * 1.6
		box(p, Vector3(9.9, 1.0, z - 0.75), Vector3(2.0, 2.0, 0.05), stall, true)
		box(p, Vector3(10.5, 0.35, z), Vector3(0.45, 0.7, 0.4), tile, false)
		box(p, Vector3(10.4, 0.8, z), Vector3(0.1, 0.4, 0.4), tile, false)
	box(p, Vector3(9.9, 1.0, 7.85), Vector3(2.0, 2.0, 0.05), stall, true)
	# Lavatórios e espelho junto à parede oeste
	for i in 2:
		var z := 4.0 + i * 1.8
		box(p, Vector3(5.45, 0.85, z), Vector3(0.5, 0.1, 0.6), tile, true)
		box(p, Vector3(5.4, 0.45, z), Vector3(0.1, 0.8, 0.12), tile, false)
		box(p, Vector3(5.15, 1.7, z), Vector3(0.03, 0.9, 0.8), Mats.plain(Color(0.6, 0.75, 0.8), 0.05), false)
	# Poça no chão
	box(p, Vector3(7.5, 0.011, 5.0), Vector3(1.4, 0.01, 1.0), Mats.plain(Color(0.05, 0.1, 0.12), 0.05), false, 0.4)
	_door_frame(Vector3(8.0, 0, 1.5), true)

func _furnish_tech() -> void:
	var p := room_node("tecnica")
	var metal := Mats.get_mat("metal", Color(0.3, 0.32, 0.36))
	var red := Mats.plain(Color(0.5, 0.08, 0.08))
	# Quadro elétrico na parede este (a interação vem na fase 3)
	box(p, Vector3(10.85, 1.5, -5.0), Vector3(0.25, 1.6, 1.4), metal, true)
	box(p, Vector3(10.7, 1.5, -5.0), Vector3(0.03, 1.4, 1.2), Mats.get_mat("metal", Color(0.18, 0.2, 0.22)), false)
	for i in 6:
		box(p, Vector3(10.67, 1.9 - (i % 3) * 0.35, -5.4 + (i / 3) * 0.8), Vector3(0.05, 0.2, 0.1), red, false)
	var panel := Interactable.make(Vector3(10.6, 1.5, -5.0), Vector3(0.5, 1.6, 1.4), "Quadro elétrico")
	panel.name = "QuadroEletrico"
	panel_it = panel
	p.add_child(panel)
	panel_label = label3d(p, Vector3(10.665, 2.12, -5.0), "CONSUMO 0.0", 0.0022, Color(0.4, 1.0, 0.5), -PI * 0.5)
	panel_led = box(p, Vector3(10.67, 1.1, -5.0), Vector3(0.04, 0.1, 0.1), Mats.emissive(Color(0.2, 1.0, 0.3), 2.0), false)
	# Racks de servidores com LEDs
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 2:
		var z := -7.2 + k * 1.1
		box(p, Vector3(7.0, 1.0, z), Vector3(0.9, 2.0, 0.8), metal, true)
		for i in 10:
			var col := Color(0.2, 1.0, 0.3) if rng.randf() < 0.7 else Color(1.0, 0.3, 0.2)
			box(p, Vector3(6.54, 0.3 + i * 0.17, z - 0.25 + rng.randf_range(0.0, 0.5)), Vector3(0.02, 0.04, 0.04), Mats.emissive(col, 2.5), false)
	# Canos no teto e no chão
	var pipe := Mats.get_mat("metal", Color(0.4, 0.25, 0.15))
	cyl(p, Vector3(8.0, 2.3, -4.0), 0.1, 6.0, pipe, false).rotation.x = PI * 0.5
	cyl(p, Vector3(9.0, 2.15, -4.0), 0.07, 6.0, pipe, false).rotation.x = PI * 0.5
	for i in 4:
		cyl(p, Vector3(5.4, 1.25, -7.4 + i * 1.6), 0.08, 2.5, pipe, false)
	# Mesa de trabalho e caixa de ferramentas
	box(p, Vector3(9.6, 0.5, -2.6), Vector3(1.6, 1.0, 0.7), metal, true)
	box(p, Vector3(9.2, 1.07, -2.6), Vector3(0.5, 0.15, 0.3), red, false)
	_door_frame(Vector3(8.0, 0, -1.5), true)

## Portas móveis em todas as aberturas (id, centro, eixo da parede, lado da dobradiça, lado para onde abre).
func _build_doors() -> void:
	var defs := [
		["escritorio", Vector3(-7, 0, -1.5), true, -1.0, -1.0],
		["arquivo", Vector3(1, 0, -1.5), true, -1.0, -1.0],
		["tecnica", Vector3(8, 0, -1.5), true, -1.0, -1.0],
		["rececao", Vector3(-6, 0, 1.5), true, -1.0, 1.0],
		["copa", Vector3(2, 0, 1.5), true, -1.0, 1.0],
		["wc", Vector3(8, 0, 1.5), true, -1.0, 1.0],
		["arquivo_tecnica", Vector3(5, 0, -5), false, -1.0, 1.0],
	]
	for d: Array in defs:
		var door := Door.new()
		add_child(door)
		door.setup(d[0], d[1], d[2], d[3], d[4])
		doors[d[0]] = door

func _build_blinds() -> void:
	for w: Dictionary in windows:
		var b := Blind.new()
		add_child(b)
		b.setup(w["room"], w)
		blinds[w["room"]] = b
		var wp := WindowPane.new()
		add_child(wp)
		wp.setup(w["room"], w)
		window_panes[w["room"]] = wp

## Condutas sobre o escritório, o arquivo e a sala técnica, com grelha na ponta de cada troço.
func _build_ducts() -> void:
	var metal := Mats.get_mat("metal", Color(0.42, 0.44, 0.48))
	var z := -6.3
	var segs := [[-10.9, -3.0], [-3.0, 5.0], [5.0, 10.9]]
	var holder := room_node("condutas")
	for s: Array in segs:
		var cx: float = (s[0] + s[1]) * 0.5
		var len_x: float = s[1] - s[0]
		box(holder, Vector3(cx, 2.75, z), Vector3(len_x, 0.4, 0.5), metal, false)
		var x: float = s[0] + 1.0
		while x < s[1] - 0.4:
			box(holder, Vector3(x, 2.75, z), Vector3(0.08, 0.46, 0.56), Mats.get_mat("metal", Color(0.3, 0.32, 0.35)), false)
			x += 2.0
	var defs := [
		["escritorio", Vector3(-10.88, 2.35, z), Vector3(1, 0, 0)],
		["arquivo", Vector3(4.88, 2.35, z), Vector3(-1, 0, 0)],
		["tecnica", Vector3(10.88, 2.35, z), Vector3(-1, 0, 0)],
	]
	for d: Array in defs:
		var g := Grille.new()
		add_child(g)
		g.setup(d[0], d[1], d[2])
		grilles[d[0]] = g

## Aro da porta.
func _door_frame(pos: Vector3, along_x: bool) -> void:
	var m := Mats.get_mat("wood", Color(0.18, 0.12, 0.08))
	var w := 1.3
	var th := T + 0.08
	if along_x:
		box(self, pos + Vector3(-w * 0.5, DOOR_H * 0.5, 0), Vector3(0.08, DOOR_H, th), m, false)
		box(self, pos + Vector3(w * 0.5, DOOR_H * 0.5, 0), Vector3(0.08, DOOR_H, th), m, false)
		box(self, pos + Vector3(0, DOOR_H, 0), Vector3(w + 0.08, 0.08, th), m, false)
	else:
		box(self, pos + Vector3(0, DOOR_H * 0.5, -w * 0.5), Vector3(th, DOOR_H, 0.08), m, false)
		box(self, pos + Vector3(0, DOOR_H * 0.5, w * 0.5), Vector3(th, DOOR_H, 0.08), m, false)
		box(self, pos + Vector3(0, DOOR_H, 0), Vector3(th, 0.08, w + 0.08), m, false)

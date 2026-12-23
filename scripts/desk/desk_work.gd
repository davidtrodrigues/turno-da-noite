class_name DeskWork
extends Node3D
## Trabalho na secretária: pegar documento, carimbar, assinar (manter E) e arquivar no tabuleiro certo.
## Nunca bloqueia o jogador: tudo é feito por interativos 3D e dá para largar a secretária a qualquer momento.

signal document_filed(correct: bool)

enum State { NONE, HAS_DOC, STAMPED, SIGNED }

const TYPES := ["fatura", "contrato", "relatorio"]
const INFO := {
	"fatura": {"nome": "FATURA", "tabuleiro": "FATURAS", "cor": Color(0.95, 0.78, 0.2)},
	"contrato": {"nome": "CONTRATO", "tabuleiro": "CONTRATOS", "cor": Color(0.4, 0.65, 1.0)},
	"relatorio": {"nome": "RELATÓRIO", "tabuleiro": "RELATÓRIOS", "cor": Color(0.5, 0.9, 0.55)},
}
const SIGN_TEXT := "x ~ Turno da Noite ~"
const IN_TRAY_POS := Vector3(-9.65, 0.805, -3.75)
const DOC_REST := Vector3(-9.8, 0.786, -4.5)
const STAMP_REST := Vector3(-9.55, 0.78, -5.5)
const RACK_X := -10.35
const RACK_Z := -5.25
const RACK_Y0 := 0.8
const RACK_STEP := 0.17

var building: Building
var state: State = State.NONE
var busy: bool = false
var doc_type: String = ""
var forced_type: String = ""        # só para testes
var sign_time: float = 4.0
var in_tray: Interactable
var stamp_it: Interactable
var doc_it: Interactable
var trays: Dictionary = {}          # tipo -> Interactable (só o contrato fica na secretária)
var deliver_its: Dictionary = {}    # tipo -> tabuleiro de entrega noutra divisão
var doc_node: Node3D
var doc_title: Label3D
var doc_ref: Label3D
var doc_header: MeshInstance3D
var stamp_mark: Label3D
var sign_label: Label3D
var stamp_node: Node3D

func _ready() -> void:
	_build()
	_refresh()
	Game.night_started.connect(func(_n: int) -> void: reset())

## Limpa a secretária (nova noite ou noite repetida).
func reset() -> void:
	state = State.NONE
	busy = false
	doc_node.visible = false
	stamp_node.position = STAMP_REST
	stamp_node.scale = Vector3.ONE
	_refresh()

func _build() -> void:
	var paper := Mats.plain(Color(0.86, 0.84, 0.74), 0.95)
	var metal := Mats.get_mat("metal", Color(0.22, 0.23, 0.26))
	var rubber := Mats.plain(Color(0.08, 0.08, 0.09), 0.7)
	# Tabuleiro de entrada com pilha de papéis
	building.box(self, IN_TRAY_POS, Vector3(0.34, 0.05, 0.44), metal, false)
	for i in 6:
		building.box(self, IN_TRAY_POS + Vector3(0, 0.035 + i * 0.012, 0), Vector3(0.3, 0.012, 0.4), paper, false, i * 0.05)
	in_tray = Interactable.make(IN_TRAY_POS + Vector3(0, 0.1, 0), Vector3(0.36, 0.2, 0.46), "Pegar documento")
	in_tray.name = "TabuleiroEntrada"
	in_tray.interacted.connect(_on_pick)
	add_child(in_tray)
	# Estante com os três tabuleiros de saída
	# Em escada: o tabuleiro mais baixo fica mais à frente, para nenhum tapar outro
	building.box(self, Vector3(-10.47, 1.0, RACK_Z), Vector3(0.02, 0.5, 0.4), metal, false)
	for i in TYPES.size():
		var t: String = TYPES[i]
		if t != "contrato":
			continue       # faturas e relatórios entregam-se noutras divisões (ver _build_delivery)
		var info: Dictionary = INFO[t]
		var y := RACK_Y0 + i * RACK_STEP
		var x := tier_x(i)
		building.box(self, Vector3(x, y, RACK_Z), Vector3(0.3, 0.02, 0.4), metal, false)
		building.box(self, Vector3(x + 0.14, y + 0.04, RACK_Z), Vector3(0.02, 0.07, 0.4), Mats.plain(info["cor"] * 0.8), false)
		building.label3d(self, Vector3(x + 0.152, y + 0.04, RACK_Z), info["tabuleiro"], 0.0006, Color(0.05, 0.05, 0.05), PI * 0.5)
		var it := Interactable.make(Vector3(x, y + 0.05, RACK_Z), Vector3(0.32, 0.1, 0.42), "Arquivar em " + str(info["tabuleiro"]))
		it.name = "Tabuleiro_" + t
		it.interacted.connect(_on_file.bind(t))
		add_child(it)
		trays[t] = it
	# Carimbo e almofada de tinta
	building.box(self, Vector3(STAMP_REST.x, 0.79, STAMP_REST.z + 0.22), Vector3(0.1, 0.02, 0.14), Mats.plain(Color(0.45, 0.05, 0.05)), false)
	stamp_node = Node3D.new()
	stamp_node.name = "Carimbo"
	stamp_node.position = STAMP_REST
	add_child(stamp_node)
	building.box(stamp_node, Vector3(0, 0.015, 0), Vector3(0.1, 0.03, 0.07), Mats.plain(Color(0.35, 0.05, 0.05)), false)
	building.cyl(stamp_node, Vector3(0, 0.07, 0), 0.025, 0.08, Mats.get_mat("wood", Color(0.25, 0.14, 0.08)), false)
	building.sphere(stamp_node, Vector3(0, 0.125, 0), 0.04, rubber)
	stamp_it = Interactable.make(STAMP_REST + Vector3(0, 0.07, 0), Vector3(0.14, 0.18, 0.12), "Carimbar")
	stamp_it.name = "CarimboInterativo"
	stamp_it.interacted.connect(_on_stamp)
	add_child(stamp_it)
	# Documento (invisível até haver um)
	doc_node = Node3D.new()
	doc_node.name = "Documento"
	doc_node.visible = false
	add_child(doc_node)
	var page := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.012, 0.46)
	page.mesh = bm
	page.material_override = paper
	doc_node.add_child(page)
	doc_header = MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.34, 0.004, 0.06)
	doc_header.mesh = hm
	doc_header.position = Vector3(0, 0.007, -0.2)
	doc_node.add_child(doc_header)
	doc_title = _flat_label("", Vector3(0, 0.008, -0.1), 64, 0.0006, Color(0.08, 0.08, 0.1))
	doc_ref = _flat_label("", Vector3(0, 0.008, -0.02), 40, 0.0006, Color(0.25, 0.25, 0.28))
	stamp_mark = _flat_label("APROVADO", Vector3(0.05, 0.009, 0.07), 52, 0.0006, Color(0.75, 0.08, 0.08))
	stamp_mark.rotation_degrees.y = 12.0
	sign_label = _flat_label("x ________", Vector3(0, 0.008, 0.17), 40, 0.0006, Color(0.35, 0.35, 0.4))
	doc_it = Interactable.make(DOC_REST + Vector3(0, 0.04, 0), Vector3(0.34, 0.08, 0.46), "Assinar (manter E)")
	doc_it.name = "DocumentoInterativo"
	doc_it.interacted.connect(func(p: Node) -> void:
		if state == State.STAMPED:
			_on_sign(p)
		else:
			_on_take(p))     # documento assinado que não é um contrato: leva-se à divisão certa
	add_child(doc_it)
	_build_delivery()

## Tabuleiros de entrega fora da secretária: faturas na Receção, relatórios no Arquivo.
func _build_delivery() -> void:
	var metal := Mats.get_mat("metal", Color(0.22, 0.23, 0.26))
	var wood := Mats.get_mat("wood", Color(0.3, 0.2, 0.12))
	var defs := [
		{"tipo": "fatura", "pos": Vector3(-6.9, 1.16, 5.55), "rot": 0.0, "texto": "FATURAS", "sala": "Receção"},
		{"tipo": "relatorio", "pos": Vector3(-0.6, 0.83, -2.5), "rot": 0.0, "texto": "RELATÓRIOS", "sala": "Arquivo"},
	]
	# Mesa de apoio no arquivo (a da receção é o próprio balcão)
	building.box(self, Vector3(-0.6, 0.4, -2.5), Vector3(1.2, 0.8, 0.6), wood, true)
	for d: Dictionary in defs:
		var t: String = d["tipo"]
		var info: Dictionary = INFO[t]
		var p: Vector3 = d["pos"]
		building.box(self, p, Vector3(0.5, 0.05, 0.36), metal, false)
		building.box(self, p + Vector3(0, 0.05, -0.17), Vector3(0.5, 0.1, 0.03), Mats.plain((info["cor"] as Color) * 0.8), false)
		for k in 3:
			building.box(self, p + Vector3(0, 0.04 + k * 0.012, 0), Vector3(0.3, 0.012, 0.4 * 0.8), Mats.plain(Color(0.8, 0.78, 0.7)), false, k * 0.07)
		var lab := building.label3d(self, p + Vector3(0, 0.12, -0.2), str(d["texto"]), 0.0035, Color(0.95, 0.9, 0.7))
		lab.rotation.x = -0.3
		var it := Interactable.make(p + Vector3(0, 0.08, 0), Vector3(0.55, 0.2, 0.42), "Entregar aqui")
		it.name = "Entrega_" + t
		it.enabled = false
		it.interacted.connect(_on_deliver.bind(t))
		add_child(it)
		deliver_its[t] = it

static func tier_x(i: int) -> float:
	return RACK_X + 0.35 - i * 0.13

## Texto deitado sobre a página; o "cima" do texto aponta para -Z local.
func _flat_label(text: String, pos: Vector3, font_size: int, px: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees.x = -90.0
	doc_node.add_child(l)
	return l

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var free_hands := Game.carrying == ""
	in_tray.enabled = state == State.NONE and not busy and free_hands
	in_tray.prompt = "Pegar documento" if free_hands else "Tens as mãos ocupadas"
	stamp_it.enabled = state == State.HAS_DOC and not busy
	var is_contract := doc_type == "contrato"
	var can_take := state == State.SIGNED and not is_contract and free_hands
	doc_it.enabled = (state == State.STAMPED or can_take) and not busy
	var sign_mult := (Config.COFFEE_SIGN_FACTOR if Game.coffee_left > 0.0 else 1.0) * (Config.HEAT_SIGN_FACTOR if Game.heat >= Config.HEAT_BAD else 1.0)
	doc_it.hold_time = sign_time * sign_mult if state == State.STAMPED else 0.0
	if state == State.STAMPED:
		doc_it.prompt = "Assinar (manter E)"
	elif doc_type != "":
		doc_it.prompt = "Levar %s à %s" % [str(INFO[doc_type]["nome"]).to_lower(), _dest_name(doc_type)]
	for t: String in trays:
		(trays[t] as Interactable).enabled = state == State.SIGNED and not busy and is_contract
	for t: String in deliver_its:
		(deliver_its[t] as Interactable).enabled = Game.carrying == "fatura" or Game.carrying == "relatorio"
		(deliver_its[t] as Interactable).prompt = "Entregar %s aqui" % Game.carrying

func _dest_name(t: String) -> String:
	return {"rececao": "Receção", "arquivo": "Arquivo", "escritorio": "Escritório"}.get(Config.DOC_DEST[t], "?")

## Chamado com o progresso de "manter E": revela a assinatura aos poucos.
func on_hold(ratio: float) -> void:
	if state != State.STAMPED:
		return
	if ratio > 0.0:
		sign_label.text = SIGN_TEXT.substr(0, maxi(1, int(ceil(SIGN_TEXT.length() * ratio))))
		sign_label.modulate = Color(0.1, 0.15, 0.45)
	else:
		sign_label.text = "x ________"
		sign_label.modulate = Color(0.35, 0.35, 0.4)

# ---------------------------------------------------------------- passos
func _on_pick(_p: Node) -> void:
	if busy or state != State.NONE:
		return
	busy = true
	_refresh()
	Sound.play_at("papel", IN_TRAY_POS, -8.0)
	doc_type = forced_type if forced_type != "" else TYPES[randi() % TYPES.size()]
	Economy.doc_counter += 1
	var info: Dictionary = INFO[doc_type]
	doc_title.text = info["nome"]
	doc_ref.text = "N.º %04d" % (Game.night * 1000 + Economy.doc_counter)
	var hm := doc_header.mesh as BoxMesh
	var col: Color = info["cor"]
	hm.material = Mats.plain(col * 0.9)
	stamp_mark.visible = false
	sign_label.text = "x ________"
	sign_label.modulate = Color(0.35, 0.35, 0.4)
	sign_time = randf_range(Config.SIGN_TIME_MIN, Config.SIGN_TIME_MAX)
	doc_node.position = IN_TRAY_POS + Vector3(0, 0.12, 0)
	doc_node.rotation = Vector3(0, PI * 0.5 + 0.35, 0)
	doc_node.scale = Vector3.ONE
	doc_node.visible = true
	var tw := create_tween()
	tw.tween_property(doc_node, "position", (IN_TRAY_POS + DOC_REST) * 0.5 + Vector3(0, 0.15, 0), 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(doc_node, "position", DOC_REST, 0.25).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(doc_node, "rotation:y", PI * 0.5, 0.35)
	tw.tween_callback(func() -> void:
		state = State.HAS_DOC
		busy = false
		_refresh())

func _on_stamp(_p: Node) -> void:
	if busy or state != State.HAS_DOC:
		return
	busy = true
	_refresh()
	var target := doc_node.to_global(Vector3(0.05, 0.006, 0.07))
	var hover := target + Vector3(0, 0.2, 0)
	var tw := create_tween()
	tw.tween_property(stamp_node, "position", STAMP_REST + Vector3(0, 0.16, 0), 0.15).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp_node, "position", hover, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(stamp_node, "position", target, 0.09).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		stamp_mark.visible = true
		Sound.play_at("carimbo", target, -2.0)
		Game.make_noise(target, Config.NOISE_STAMP))
	tw.tween_property(stamp_node, "scale:y", 0.8, 0.05)
	tw.tween_property(stamp_node, "scale:y", 1.0, 0.08)
	tw.tween_interval(0.12)
	tw.tween_property(stamp_node, "position", hover, 0.15)
	tw.tween_property(stamp_node, "position", STAMP_REST + Vector3(0, 0.16, 0), 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(stamp_node, "position", STAMP_REST, 0.15).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		state = State.STAMPED
		busy = false
		_refresh())

func _on_sign(_p: Node) -> void:
	if busy or state != State.STAMPED:
		return
	sign_label.text = SIGN_TEXT
	sign_label.modulate = Color(0.1, 0.15, 0.45)
	state = State.SIGNED
	_refresh()

## Pega num documento assinado (fatura ou relatório) para o levar à divisão certa.
func _on_take(_p: Node) -> void:
	if busy or state != State.SIGNED or doc_type == "contrato" or Game.carrying != "":
		return
	Sound.play_at("papel", DOC_REST, -8.0)
	doc_node.visible = false
	Game.carrying = doc_type
	state = State.NONE
	Game.toast.emit("Leva a %s à %s." % [str(INFO[doc_type]["nome"]).to_lower(), _dest_name(doc_type)])
	_refresh()

## Entrega do que se leva num tabuleiro de outra divisão. Tabuleiro errado = penalização.
func _on_deliver(_p: Node, tray: String) -> void:
	if Game.carrying != "fatura" and Game.carrying != "relatorio":
		return
	var carried := Game.carrying
	Game.carrying = ""
	Sound.play_at("papel", (deliver_its[tray] as Node3D).global_position, -6.0)
	var r := Economy.file_document(carried, tray)
	var delta: int = r["delta"]
	if r["correct"]:
		var extra := "  (série x%d)" % r["streak"] if r["streak"] > 1 else ""
		Game.toast.emit("+%s%s" % [Economy.fmt(delta), extra])
	else:
		Game.toast.emit("Tabuleiro errado!  %s" % Economy.fmt(delta))
	document_filed.emit(r["correct"])
	_refresh()

func _on_file(_p: Node, tray: String) -> void:
	if busy or state != State.SIGNED:
		return
	busy = true
	_refresh()
	var idx := TYPES.find("contrato")
	Sound.play_at("papel", Vector3(RACK_X, 0.9, RACK_Z), -8.0)
	var dest := Vector3(tier_x(idx), RACK_Y0 + idx * RACK_STEP + 0.03, RACK_Z)
	var tw := create_tween()
	tw.tween_property(doc_node, "position", doc_node.position + Vector3(-0.1, 0.12, 0), 0.15)
	tw.tween_property(doc_node, "position", dest, 0.25).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(doc_node, "scale", Vector3.ONE * 0.5, 0.25)
	tw.tween_callback(func() -> void:
		doc_node.visible = false
		var r := Economy.file_document(doc_type, tray)
		var delta: int = r["delta"]
		if r["correct"]:
			var extra := "  (série x%d)" % r["streak"] if r["streak"] > 1 else ""
			Game.toast.emit("+%s%s" % [Economy.fmt(delta), extra])
		else:
			Game.toast.emit("Tabuleiro errado!  %s" % Economy.fmt(delta))
		document_filed.emit(r["correct"])
		state = State.NONE
		busy = false
		_refresh())

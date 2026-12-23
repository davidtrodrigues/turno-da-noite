class_name RoomExtras
extends Node3D
## O que dá uma função a cada divisão: placas nas portas, a entrada das encomendas (receção), a mesa onde
## se abrem (escritório) e a máquina de café (copa). Também simula o calor (janelas e estores).
## As faturas vão à receção e os relatórios ao arquivo (DeskWork).
## Tudo o que se compra na loja chega aqui numa encomenda: é preciso verificar a etiqueta. Se vier trocada,
## pode ser uma bomba (ouve-se um tique-taque).

var building: Building
var parcel_pos := Vector3(-10.35, 0.86, 3.15)        # caixa na mesa de entregas
var parcel_it: Interactable
var return_it: Interactable
var open_it: Interactable
var coffee_it: Interactable
var parcel_node: Node3D
var parcel_label: Label3D
var waiting: bool = false
var waiting_parcel: Dictionary = {}
var _next_in: float = 9999.0
var _expire_in: float = 0.0
var _tick_t: float = 0.0
var _hot_warned: bool = false

func _ready() -> void:
	_build_signs()
	_build_entrance()
	_build_open_table()
	_build_coffee()
	Game.night_started.connect(_on_night_started)

func _on_night_started(_n: int) -> void:
	waiting = false
	waiting_parcel = {}
	parcel_node.visible = false
	_next_in = Config.PARCEL_FIRST if Game.orders.is_empty() else minf(Config.PARCEL_FIRST, 30.0)
	_expire_in = 0.0
	_hot_warned = false
	_refresh()

# ---------------------------------------------------------------- placas
func _build_signs() -> void:
	var defs := [
		["ESCRITÓRIO\ncontratos", -7.0, -1.5, true], ["ARQUIVO\nrelatórios", 1.0, -1.5, true],
		["SALA TÉCNICA\nenergia", 8.0, -1.5, true], ["RECEÇÃO\nfaturas e encomendas", -6.0, 1.5, false],
		["COPA\ncafé", 2.0, 1.5, false], ["CASA DE BANHO\nesconderijo", 8.0, 1.5, false],
	]
	for d: Array in defs:
		var north: bool = d[3]
		var z: float = float(d[2]) + (0.115 if north else -0.115)
		building.box(self, Vector3(d[1], 2.62, z), Vector3(1.5, 0.5, 0.03), Mats.plain(Color(0.07, 0.07, 0.08)), false)
		var l := building.label3d(self, Vector3(d[1], 2.62, z + (0.02 if north else -0.02)), d[0], 0.0042, Color(0.85, 0.82, 0.6), 0.0 if north else PI)
		l.outline_size = 2

# ---------------------------------------------------------------- entrada e encomendas
func _build_entrance() -> void:
	var iron := Mats.get_mat("metal", Color(0.18, 0.2, 0.22))
	var warn := Mats.plain(Color(0.78, 0.6, 0.08))
	var wood := Mats.get_mat("wood", Color(0.3, 0.2, 0.12))
	# Porta de ferro da rua, colada à parede oeste da receção (fica fechada: as entregas vêm pela ranhura)
	building.box(self, Vector3(-10.9, 1.1, 3.15), Vector3(0.08, 2.2, 1.3), Mats.get_mat("metal", Color(0.1, 0.1, 0.11)), false)
	building.box(self, Vector3(-10.86, 1.08, 3.15), Vector3(0.05, 2.1, 1.15), iron, false)
	for ry in [0.4, 1.1, 1.8]:
		building.box(self, Vector3(-10.83, ry, 3.15), Vector3(0.03, 0.1, 1.0), Mats.get_mat("metal", Color(0.1, 0.11, 0.12)), false)
	building.box(self, Vector3(-10.82, 1.2, 3.15), Vector3(0.03, 0.06, 0.5), Mats.plain(Color(0.02, 0.02, 0.02)), false)   # ranhura
	building.box(self, Vector3(-10.82, 1.78, 3.15), Vector3(0.03, 0.05, 0.9), warn, false)
	building.label3d(self, Vector3(-10.8, 2.5, 3.15), "ENTRADA\nENCOMENDAS", 0.0045, Color(0.95, 0.85, 0.5), PI * 0.5)
	building.box(self, Vector3(-10.84, 1.35, 3.95), Vector3(0.04, 0.12, 0.12), Mats.emissive(Color(1.0, 0.7, 0.2), 1.0), false)   # campainha
	# Mesa de entregas
	building.box(self, Vector3(-10.35, 0.78, 3.15), Vector3(0.7, 0.06, 1.1), wood, true)
	building.box(self, Vector3(-10.35, 0.38, 3.15), Vector3(0.6, 0.76, 1.0), Mats.get_mat("wood", Color(0.2, 0.13, 0.08)), false)
	# A caixa, com a etiqueta do que diz ter lá dentro
	parcel_node = Node3D.new()
	parcel_node.position = parcel_pos
	parcel_node.visible = false
	add_child(parcel_node)
	building.box(parcel_node, Vector3.ZERO, Vector3(0.45, 0.32, 0.38), Mats.get_mat("paper", Color(0.55, 0.42, 0.26)), false, 0.0)
	building.box(parcel_node, Vector3(0, 0.0, 0), Vector3(0.1, 0.33, 0.39), Mats.plain(Color(0.85, 0.8, 0.6)), false, 0.0)
	building.box(parcel_node, Vector3(0.231, 0.0, 0.0), Vector3(0.01, 0.2, 0.3), Mats.plain(Color(0.92, 0.92, 0.85)), false)
	parcel_label = building.label3d(parcel_node, Vector3(0.24, 0.0, 0.0), "", 0.0016, Color(0.05, 0.05, 0.05), PI * 0.5)
	parcel_label.outline_size = 0
	parcel_label.font_size = 30
	parcel_label.shaded = false
	parcel_it = Interactable.make(parcel_pos, Vector3(0.6, 0.45, 0.55), "Pegar encomenda")
	parcel_it.name = "Encomenda"
	parcel_it.interacted.connect(_on_pickup)
	add_child(parcel_it)
	# Ranhura para devolver a encomenda (quando é a errada)
	return_it = Interactable.make(Vector3(-10.75, 1.2, 3.15), Vector3(0.2, 0.4, 0.8), "Devolver encomenda")
	return_it.name = "DevolverEncomenda"
	return_it.enabled = false
	return_it.interacted.connect(_on_return)
	add_child(return_it)

func _build_open_table() -> void:
	var wood := Mats.get_mat("wood", Color(0.34, 0.22, 0.12))
	building.box(self, Vector3(-6.5, 0.4, -7.45), Vector3(1.6, 0.8, 0.7), wood, true)
	building.box(self, Vector3(-6.5, 0.82, -7.45), Vector3(1.7, 0.05, 0.8), Mats.get_mat("wood", Color(0.2, 0.13, 0.08)), false)
	building.label3d(self, Vector3(-6.5, 1.35, -7.8), "ENCOMENDAS", 0.0045, Color(0.9, 0.8, 0.5))
	open_it = Interactable.make(Vector3(-6.5, 1.0, -7.45), Vector3(0.9, 0.5, 0.7), "Abrir encomenda (manter E)")
	open_it.name = "AbrirEncomenda"
	open_it.hold_time = 2.5
	open_it.enabled = false
	open_it.interacted.connect(_on_open)
	add_child(open_it)

func _build_coffee() -> void:
	var metal := Mats.get_mat("metal", Color(0.16, 0.16, 0.18))
	building.box(self, Vector3(3.6, 1.2, 7.55), Vector3(0.5, 0.55, 0.4), metal, false)
	building.box(self, Vector3(3.6, 1.35, 7.34), Vector3(0.3, 0.12, 0.02), Mats.emissive(Color(1.0, 0.45, 0.1), 1.3), false)
	building.cyl(self, Vector3(3.6, 1.0, 7.4), 0.05, 0.08, Mats.plain(Color(0.9, 0.9, 0.85)), false)
	coffee_it = Interactable.make(Vector3(3.6, 1.2, 7.55), Vector3(0.6, 0.6, 0.55), "Tomar café")
	coffee_it.name = "MaquinaCafe"
	coffee_it.interacted.connect(_on_coffee)
	add_child(coffee_it)

# ---------------------------------------------------------------- lógica
func _process(delta: float) -> void:
	if not Game.night_active or Game.tutorial_active:
		return
	_update_heat(delta)
	if not waiting and Game.carrying != "encomenda":
		_next_in -= delta
		if _next_in <= 0.0:
			_arrive()
	elif waiting:
		_expire_in -= delta
		if _expire_in <= 0.0:
			waiting = false
			waiting_parcel = {}
			parcel_node.visible = false
			_next_in = _interval()
			Game.toast.emit("Levaram a encomenda de volta.")
	# Bomba: tique-taque na caixa (na mesa ou nas mãos)
	var bomb: Dictionary = Game.parcel if Game.carrying == "encomenda" else waiting_parcel
	if not bomb.is_empty() and bool(bomb.get("bomb", false)):
		_tick_t -= delta
		if _tick_t <= 0.0:
			_tick_t = 1.1
			var at := parcel_pos
			if Game.carrying == "encomenda":
				var pl := get_tree().get_first_node_in_group("player") as Node3D
				if pl != null:
					at = pl.global_position + Vector3(0, 1.0, 0)
			Sound.play_at("tic", at, -3.0)
	_refresh()

func _interval() -> float:
	if Game.orders.is_empty():
		return randf_range(Config.PARCEL_EVERY_MIN, Config.PARCEL_EVERY_MAX)
	return randf_range(35.0, 55.0)

## Calor por zona (escritório e sala do quadro): sobe sempre; estore ou janela fechados sobem-no mais;
## a janela aberta (com o estore levantado) arrefece. Acima de HEAT_BAD (o limite X) assinar demora mais
## e o quadro gasta mais bateria; a 100 o jogador desmaia.
func _update_heat(delta: float) -> void:
	var worst := 0.0
	for room: String in Game.heats:
		var pane: WindowPane = building.window_panes.get(room)
		var blind: Blind = building.blinds.get(room)
		var rate := Config.HEAT_RISE
		if blind != null and blind.closed:
			rate += Config.HEAT_RISE_BLIND
		elif pane != null and pane.closed:
			rate += Config.HEAT_RISE_WINDOW
		else:
			rate -= Config.HEAT_COOL_PER_OPEN
		Game.heats[room] = clampf(float(Game.heats[room]) + rate * delta, 0.0, 100.0)
		worst = maxf(worst, float(Game.heats[room]))
		if float(Game.heats[room]) >= 100.0:
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			Game.end_night(false, "O calor", (pl.global_position + Vector3(0, -1.0, 0)) if pl != null else Vector3.ZERO)
			return
	if worst >= Config.HEAT_WARN and not _hot_warned:
		_hot_warned = true
		Game.toast.emit("Está a ficar muito quente (escritório ou quadro)! Abre a janela, com o estore levantado.")
	elif worst < Config.HEAT_WARN - 15.0:
		_hot_warned = false


## Uma encomenda de uma compra da loja (pode vir trocada) ou correspondência (dá dinheiro).
func make_parcel() -> Dictionary:
	if Game.orders.is_empty():
		return {"kind": "mail", "ordered": "", "label": "correio", "bomb": false}
	var ordered: String = str(Game.orders[0])
	var label := ordered
	var bomb := false
	if randf() < Config.WRONG_PARCEL_CHANCE:
		var others: Array = []
		for id: String in Config.SHOP:
			if id != ordered:
				others.append(id)
		label = str(others[randi() % others.size()])
		bomb = randf() < Config.BOMB_CHANCE_WRONG
	return {"kind": "order", "ordered": ordered, "label": label, "bomb": bomb}

func label_text(p: Dictionary) -> String:
	if p["kind"] == "mail":
		return "CORRESPONDÊNCIA"
	return str(Config.SHOP[str(p["label"])]["nome"]).to_upper()

func _arrive(forced: Dictionary = {}) -> void:
	waiting = true
	waiting_parcel = forced if not forced.is_empty() else make_parcel()
	_expire_in = Config.PARCEL_EXPIRE
	parcel_node.visible = true
	parcel_label.text = label_text(waiting_parcel).replace(": ", ":\n").replace(" DE ", "\n").replace(" ", "\n")
	Sound.play_at("campainha", Vector3(-10.8, 1.4, 3.15), 4.0)
	Sound.play_at("caixa", parcel_pos, -2.0)
	Game.make_noise(parcel_pos, 0.3)
	Game.toast.emit("Chegou uma encomenda à receção. Verifica a etiqueta!")

func _refresh() -> void:
	parcel_it.enabled = waiting and Game.carrying == ""
	open_it.enabled = Game.carrying == "encomenda"
	return_it.enabled = Game.carrying == "encomenda"
	coffee_it.prompt = "Tomar café" if Game.coffee_cool <= 0.0 else "A máquina está a aquecer"

func _on_pickup(_p: Node) -> void:
	if not waiting or Game.carrying != "":
		return
	var p := waiting_parcel
	waiting = false
	waiting_parcel = {}
	parcel_node.visible = false
	Game.parcel = p
	Game.carrying = "encomenda"
	Sound.play_at("caixa", parcel_pos, -4.0)
	if p["kind"] == "mail":
		Game.toast.emit("Correspondência. Leva-a ao escritório e abre-a.")
	else:
		var asked := str(Config.SHOP[str(p["ordered"])]["nome"])
		if p["label"] == p["ordered"]:
			Game.toast.emit("Etiqueta certa: %s. Leva-a ao escritório." % asked)
		else:
			Game.toast.emit("A etiqueta diz \"%s\" mas pediste \"%s\". Está trocada! Devolve-a pela ranhura da porta." % [str(Config.SHOP[str(p["label"])]["nome"]), asked])

## Devolver pela ranhura: o pedido continua à espera, sem risco.
func _on_return(_p: Node) -> void:
	if Game.carrying != "encomenda":
		return
	Game.parcel = {}
	Game.carrying = ""
	_next_in = _interval()
	Sound.play_at("caixa", return_it.global_position, -4.0)
	Game.toast.emit("Encomenda devolvida. O pedido continua a caminho.")

func _on_open(_p: Node) -> void:
	if Game.carrying != "encomenda":
		return
	var p := Game.parcel
	Game.parcel = {}
	Game.carrying = ""
	_next_in = _interval()
	var at := open_it.global_position
	Sound.play_at("caixa", at, 0.0)
	Game.make_noise(at, 0.5)
	if p.is_empty():
		return
	if p["kind"] == "mail":
		Economy.add_bonus(Config.PARCEL_PAY)
		Game.toast.emit("+%s  (correspondência)" % Economy.fmt(Config.PARCEL_PAY))
		return
	if p["label"] != p["ordered"]:
		if bool(p["bomb"]):
			Sound.play_ui("explosao", 4.0)
			Game.toast.emit("Era uma bomba!")
			Game.end_night(false, "A bomba", at)
		else:
			Game.toast.emit("Era a encomenda errada e não servia para nada. O teu pedido continua a caminho.")
		return
	var id: String = str(p["ordered"])
	Game.orders.erase(id)
	if id.begins_with("cam_"):
		Game.stock[id] = int(Game.stock.get(id, 0)) + 1
		Game.toast.emit("Chegou: %s. Instala-a no suporte da divisão." % str(Config.SHOP[id]["nome"]))
	else:
		Game.add_upgrade(id)
		Game.toast.emit("%s instalado." % str(Config.SHOP[id]["nome"]))
	SaveGame.save()

func _on_coffee(_p: Node) -> void:
	if Game.coffee_cool > 0.0:
		Game.toast.emit("A máquina de café ainda está a aquecer.")
		return
	Game.coffee_left = Config.COFFEE_DURATION
	Game.coffee_cool = Config.COFFEE_COOLDOWN
	Sound.play_at("cafe", coffee_it.global_position, 0.0)
	Game.make_noise(coffee_it.global_position, 0.35)
	Game.toast.emit("Café! Assinas mais depressa durante um minuto.")

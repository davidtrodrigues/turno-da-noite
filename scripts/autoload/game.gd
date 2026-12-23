extends Node
## Estado global do jogo, relógio da noite e barramento de sinais.

signal noise_made(position: Vector3, loudness: float)
signal toast(text: String)
signal night_started(night: int)
signal night_ended(won: bool)
signal creature_sound(kind: String, position: Vector3)   # para o som (fase 6) e dicas visuais
signal banner(text: String, seconds: float)              # aviso grande a meio do ecrã (ex.: fim do tutorial)

var last_cause: String = ""              # quem apanhou o jogador
var last_cause_pos: Vector3 = Vector3.ZERO
var _snap_money: int = 0
var _snap_upgrades: Dictionary = {}
var _snap_orders: Array = []
var _snap_stock: Dictionary = {}
var _snap_cam_place: Dictionary = {}

var night: int = 1
var mouse_sens: float = 1.0
var brightness: float = 1.0
var night_active: bool = false
var night_time: float = 0.0          # segundos reais desde as 00:00
var debug_mult: float = 1.0
var carrying: String = ""            # o que o jogador leva nas mãos: "", "fatura", "relatorio" ou "encomenda"
var orders: Array = []               # ids comprados que ainda não chegaram (um por encomenda)
var stock: Dictionary = {}           # inventário: id -> n.º de itens (câmaras) recebidos e ainda por colocar
var holding_cam: String = ""         # câmara do inventário que o jogador segura para colocar ("" = nenhuma)
var cam_place: Dictionary = {}       # câmara colocada pelo jogador: id -> {"pos": Vector3, "look": Vector3}
var parcel: Dictionary = {}          # encomenda que se leva: {kind, ordered, label, bomb}
var heats: Dictionary = {"escritorio": 20.0, "tecnica": 20.0}   # temperatura por zona (0..100): escritório e sala do quadro
## A mais quente das zonas (escrever põe todas).
var heat: float:
	get:
		return maxf(float(heats["escritorio"]), float(heats["tecnica"]))
	set(v):
		for k: String in heats:
			heats[k] = v

func heat_zone(room: String) -> float:
	return float(heats.get(room, Config.HEAT_START))

var tutorial_done: bool = true       # o menu põe false num jogo novo
var tutorial_active: bool = false    # enquanto dura o tutorial não há monstros nem relógio
var coffee_left: float = 0.0         # segundos de café (assina mais depressa)
var coffee_cool: float = 0.0
signal upgrades_changed
## Upgrades permanentes (nível por id). Só as câmaras da receção e do corredor vêm de início.
var upgrades: Dictionary = {"cam_rececao": 1, "cam_corredor": 1}

## Sítio onde está uma câmara: o que o jogador escolheu ou, se nunca a colocou (gravações antigas, testes),
## o sítio por omissão da sua divisão.
func cam_spot(id: String) -> Dictionary:
	if cam_place.has(id):
		return cam_place[id]
	return CctvSystem.DEFAULT_SPOTS.get(id, {})

func upgrade_level(id: String) -> int:
	return upgrades.get(id, 0)

func has_upgrade(id: String) -> bool:
	return upgrade_level(id) > 0

func add_upgrade(id: String) -> void:
	upgrades[id] = upgrade_level(id) + 1
	upgrades_changed.emit()

## Quantas unidades do item já existem, estão encomendadas ou à espera de instalação.
func owned_total(id: String) -> int:
	return upgrade_level(id) + orders.count(id) + int(stock.get(id, 0))

## A loja não instala nada: encomenda-se e o item chega à receção (ver RoomExtras).
func place_order(id: String) -> void:
	orders.append(id)

## Põe uma câmara do inventário num sítio à escolha (pos = onde fica, look = para onde olha).
func install_from_stock(id: String, pos: Vector3 = Vector3.INF, look: Vector3 = Vector3.INF) -> bool:
	if int(stock.get(id, 0)) <= 0:
		return false
	stock[id] = int(stock[id]) - 1
	if pos != Vector3.INF:
		cam_place[id] = {"pos": pos, "look": look}
	add_upgrade(id)
	return true

## Volta a pôr a câmara no inventário (para a mudar de sítio).
func recall_camera(id: String) -> bool:
	if upgrade_level(id) <= 0 or id in ["cam_rececao", "cam_corredor"]:
		return false
	upgrades[id] = upgrade_level(id) - 1
	if upgrades[id] <= 0:
		upgrades.erase(id)
	cam_place.erase(id)
	stock[id] = int(stock.get(id, 0)) + 1
	upgrades_changed.emit()
	return true

## Itens do inventário que se podem colocar (câmaras), pela ordem da loja.
func inventory() -> Array:
	var out: Array = []
	for id: String in Config.SHOP_ORDER:
		if id.begins_with("cam_") and int(stock.get(id, 0)) > 0:
			out.append(id)
	return out

func _ready() -> void:
	_register_inputs()

## Regista as ações de input por código (evita editar o project.godot à mão).
func _register_inputs() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"sprint": KEY_SHIFT, "crouch": KEY_CTRL, "flashlight": KEY_F, "interact": KEY_E,
		"pause": KEY_ESCAPE, "inventory": KEY_Q,
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)

func _unhandled_input(event: InputEvent) -> void:
	if not Config.DEBUG or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F9:
		debug_mult = Config.DEBUG_TIME_MULT if debug_mult == 1.0 else 1.0
		toast.emit("DEBUG: tempo x%d" % int(debug_mult))
	elif event.physical_keycode == KEY_F8 and night_active:
		night_time = Config.NIGHT_REAL_SECONDS - 3.0

## Repetir a noite: volta ao dinheiro e aos upgrades que tinha no início dela.
func retry_night() -> void:
	Economy.money = _snap_money
	Economy.money_changed.emit(Economy.money)
	upgrades = _snap_upgrades.duplicate()
	orders = _snap_orders.duplicate()
	stock = _snap_stock.duplicate()
	cam_place = _snap_cam_place.duplicate(true)
	upgrades_changed.emit()
	start_night(night)

func start_night(n: int) -> void:
	_snap_money = Economy.money
	_snap_upgrades = upgrades.duplicate()
	_snap_orders = orders.duplicate()
	_snap_stock = stock.duplicate()
	_snap_cam_place = cam_place.duplicate(true)
	holding_cam = ""
	night = n
	night_time = 0.0
	night_active = true
	tutorial_active = n == 1 and not tutorial_done
	heat = Config.HEAT_START
	parcel = {}
	carrying = ""
	coffee_left = 0.0
	coffee_cool = 0.0
	Economy.begin_night()
	Power.reset_night()
	night_started.emit(n)

## Termina a noite. Em caso de derrota, cause/at dizem quem apanhou o jogador e onde.
func end_night(won: bool, cause: String = "", at: Vector3 = Vector3.ZERO) -> void:
	if not night_active:
		return
	if tutorial_active and not won:
		return        # durante o tutorial nada pode matar o jogador
	night_active = false
	if OS.get_cmdline_user_args().size() > 0:
		print("# fim da noite: venceu=%s causa='%s' hora=%s" % [won, cause, clock_string()])
	last_cause = cause
	last_cause_pos = at
	night_ended.emit(won)

func _process(delta: float) -> void:
	if not night_active:
		return
	if tutorial_active:
		return        # o relógio só anda quando o tutorial acaba
	night_time += delta * debug_mult
	coffee_left = maxf(0.0, coffee_left - delta)
	coffee_cool = maxf(0.0, coffee_cool - delta)
	if night_time >= Config.NIGHT_REAL_SECONDS:
		night_time = Config.NIGHT_REAL_SECONDS
		end_night(true)

## Tempo de jogo que falta para as 06:00, "H:MM".
func remaining_string() -> String:
	var mins := 360 - int(night_time / Config.NIGHT_REAL_SECONDS * 360.0)
	return "%d:%02d" % [mins / 60, mins % 60]

## Hora de jogo "HH:MM" (00:00 -> 06:00).
func clock_string() -> String:
	var mins := int(night_time / Config.NIGHT_REAL_SECONDS * 360.0)
	return "%02d:%02d" % [mins / 60, mins % 60]

## Qualquer coisa que faça barulho avisa as criaturas por aqui.
func make_noise(pos: Vector3, loudness: float) -> void:
	noise_made.emit(pos, loudness)

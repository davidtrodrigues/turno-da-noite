extends Node
## Energia: portas, estores fechados, grelhas e o monitor gastam enquanto ativos (a janela fechada não gasta).
## Não há limite de cargas: cada item ligado a mais encarece o consumo de todos. O que acaba é a bateria;
## a zero (ou ao cortar a energia à mão) vem o apagão, em que tudo abre e a bateria carrega.

signal tripped
signal restored
signal load_changed(total: float, rate: float)

var loads: Dictionary = {}
var is_tripped: bool = false
var battery: float = Config.BATTERY_MAX
var _low_warned: bool = false

## A bateria descarrega com a energia ligada e só carrega às escuras (apagão cortado à mão ou disparado).
func _process(delta: float) -> void:
	if not Game.night_active or Game.tutorial_active:
		return
	if is_tripped:
		battery = minf(Config.BATTERY_MAX, battery + Config.BATTERY_CHARGE * delta)
		_low_warned = false
		return
	battery -= (Config.BATTERY_BASE_DRAIN + rate() * Config.BATTERY_LOAD_DRAIN) * heat_drain() * delta
	if battery <= Config.BATTERY_LOW and not _low_warned:
		_low_warned = true
		Game.toast.emit("Bateria fraca! Corta a energia no quadro para a carregar.")
	if battery <= 0.0:
		battery = 0.0
		trip("A bateria acabou! O quadro vai carregar-se às escuras.")

## Poupança do gerador (0.85, 0.70...).
func efficiency() -> float:
	return maxf(0.4, 1.0 - Config.GENERATOR_SAVING * Game.upgrade_level("generator"))

## Consumo efetivo: a soma dos itens ligados, agravada por cada item além do primeiro.
func rate() -> float:
	var n := loads.size()
	if n == 0:
		return 0.0
	return total() * (1.0 + Config.POWER_PROGRESSIVE * (n - 1)) * efficiency()

## Quadro a sobreaquecer (sala técnica quente demais) gasta mais bateria.
func heat_drain() -> float:
	return 1.6 if Game.heat_zone("tecnica") >= Config.HEAT_BAD else 1.0

func total() -> float:
	var t := 0.0
	for k: String in loads:
		t += loads[k]
	return t

## Define o consumo de um item. Devolve false se não houver energia (quadro disparado).
func set_load(id: String, amount: float) -> bool:
	if amount <= 0.0:
		if loads.erase(id):
			load_changed.emit(total(), rate())
		return true
	if is_tripped:
		return false
	loads[id] = amount
	load_changed.emit(total(), rate())
	return true

func trip(msg: String = "O QUADRO DISPAROU! Vai à sala técnica religá-lo.") -> void:
	if is_tripped:
		return
	is_tripped = true
	loads.clear()
	tripped.emit()
	Sound.play_ui("quadro_desarme", -2.0)
	load_changed.emit(0.0, 0.0)
	Game.toast.emit(msg)

## Apagão cortado pelo jogador (interruptor geral): é assim que se carrega a bateria.
func manual_cut() -> void:
	trip("Energia cortada: a bateria está a carregar. Volta a ligar o quadro quando quiseres.")

func restore() -> void:
	if not is_tripped:
		return
	if battery < Config.BATTERY_MIN_RESTORE:
		Game.toast.emit("Bateria demasiado fraca para ligar. Espera que carregue.")
		return
	is_tripped = false
	restored.emit()
	Sound.play_ui("quadro_liga", -2.0)
	Game.toast.emit("Energia reposta.")

## Chamado no início de cada noite.
func reset_night() -> void:
	battery = Config.BATTERY_MAX
	_low_warned = false
	loads.clear()
	if is_tripped:
		is_tripped = false
		restored.emit()
	load_changed.emit(0.0, 0.0)

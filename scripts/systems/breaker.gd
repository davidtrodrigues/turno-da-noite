class_name Breaker
extends Node
## Quadro elétrico da sala técnica: mostra o consumo e a bateria. É o interruptor geral:
## cortar a energia provoca um apagão (a bateria carrega); depois religa-se mantendo E.

var building: Building
var panel: Interactable
var _shown: String = ""

func _ready() -> void:
	panel = building.panel_it
	panel.interacted.connect(_on_interact)
	Power.tripped.connect(_refresh)
	Power.restored.connect(_refresh)
	Power.load_changed.connect(func(_t: float, _r: float) -> void: _refresh())
	_refresh()

func _on_interact(_p: Node) -> void:
	if Power.is_tripped:
		Power.restore()
	else:
		Power.manual_cut()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var tripped := Power.is_tripped
	panel.hold_time = Config.BREAKER_HOLD if tripped else 1.0
	panel.prompt = "Religar o quadro (manter E)" if tripped else "Cortar a energia para carregar a bateria (manter E)"
	var ratio := clampf(Power.rate() / 6.0, 0.0, 1.0)
	var text := ("SEM ENERGIA  BATERIA %d%%" % int(Power.battery)) if tripped else "CONSUMO %.1f  BATERIA %d%%" % [Power.rate(), int(Power.battery)]
	if text != _shown:
		_shown = text
		building.panel_label.text = text
	var col := Color(1.0, 0.2, 0.15) if tripped else Color(0.2, 1.0, 0.3).lerp(Color(1.0, 0.7, 0.1), clampf(ratio * 1.2 - 0.3, 0.0, 1.0))
	building.panel_label.modulate = col
	var led := building.panel_led.material_override as StandardMaterial3D
	led.albedo_color = col
	led.emission = col

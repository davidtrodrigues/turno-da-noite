class_name OptionsPanel
extends MenuBase
## Opções: volume, sensibilidade do rato e brilho. Aplica ao vivo e grava ao fechar.

signal changed
signal closed

func _ready() -> void:
	layer = 60
	_build_base(0.93)
	_text("OPÇÕES", 40, Color(0.55, 0.78, 1.0))
	_spacer(8)
	_slider("Volume", 0.0, 1.0, Sound.master_volume, func(v: float) -> void:
		Sound.master_volume = v
		Sound.apply_master()
		changed.emit())
	_slider("Sensibilidade do rato", 0.3, 2.5, Game.mouse_sens, func(v: float) -> void:
		Game.mouse_sens = v
		changed.emit())
	_slider("Brilho", 0.6, 1.8, Game.brightness, func(v: float) -> void:
		Game.brightness = v
		changed.emit())
	_spacer(12)
	var back := _button("Voltar", close)
	back.grab_focus()

func _slider(label: String, lo: float, hi: float, value: float, on_change: Callable) -> void:
	var l := _text("", 18)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(300, 24)
	var upd := func(v: float) -> void:
		l.text = "%s: %d%%" % [label, int(round(v * 100.0))]
	s.value_changed.connect(func(v: float) -> void:
		upd.call(v)
		on_change.call(v))
	box.add_child(s)
	upd.call(value)

func close() -> void:
	SaveGame.save_settings()
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()

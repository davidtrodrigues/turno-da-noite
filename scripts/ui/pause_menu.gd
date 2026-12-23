class_name PauseMenu
extends MenuBase
## Menu de pausa (Esc): o jogo fica parado enquanto está aberto.

signal resume_pressed
signal options_pressed
signal menu_pressed

func _ready() -> void:
	layer = 45
	_build_base(0.8)
	_text("PAUSA", 44, Color(0.9, 0.9, 0.85))
	_spacer(14)
	var r := _button("Continuar", func() -> void: resume_pressed.emit())
	_button("Opções", func() -> void: options_pressed.emit())
	_button("Menu principal", func() -> void: menu_pressed.emit())
	r.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()

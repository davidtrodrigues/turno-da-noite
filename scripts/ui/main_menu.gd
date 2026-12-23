class_name MainMenu
extends MenuBase
## Menu principal: continuar, novo jogo, opções e sair.

signal continue_pressed
signal new_game_pressed
signal options_pressed
signal quit_pressed

func _ready() -> void:
	layer = 50
	_build_base(0.82)
	_text("TURNO DA NOITE", 56, Color(0.95, 0.85, 0.55))
	_text("Aguenta até às 06:00.", 20, Color(0.7, 0.72, 0.75))
	_spacer(24)
	var first: Button = null
	if SaveGame.exists():
		first = _button("Continuar", func() -> void: continue_pressed.emit())
	var nb := _button("Novo jogo", func() -> void: new_game_pressed.emit())
	_button("Opções", func() -> void: options_pressed.emit())
	_button("Sair", func() -> void: quit_pressed.emit())
	(first if first != null else nb).grab_focus()

class_name NightSummary
extends CanvasLayer
## Ecrã de fim de noite com o resumo do dinheiro.

signal continue_pressed
signal shop_pressed

func show_summary(night: int, last: bool) -> void:
	layer = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	_line(box, "06:00", 64, Color(0.95, 0.85, 0.55))
	_line(box, "Noite %d concluída" % night, 32, Color(0.9, 0.9, 0.85))
	_line(box, "", 12, Color.WHITE)
	_line(box, "Documentos certos: %d" % Economy.docs_ok, 22, Color(0.7, 0.9, 0.7))
	_line(box, "Documentos errados: %d" % Economy.docs_bad, 22, Color(0.95, 0.6, 0.55))
	_line(box, "Ganho nesta noite: %s" % Economy.fmt(Economy.night_earned), 22, Color(0.95, 0.85, 0.5))
	_line(box, "Dinheiro total: %s" % Economy.fmt(Economy.money), 26, Color(0.95, 0.95, 0.9))
	_line(box, "", 12, Color.WHITE)
	if not last:
		var s := Button.new()
		s.text = "Abrir a loja"
		s.custom_minimum_size = Vector2(260, 44)
		s.pressed.connect(func() -> void: shop_pressed.emit())
		box.add_child(s)
	var b := Button.new()
	b.text = "Terminar o jogo" if last else "Começar a noite %d" % (night + 1)
	b.custom_minimum_size = Vector2(260, 48)
	b.pressed.connect(func() -> void: continue_pressed.emit())
	box.add_child(b)
	b.grab_focus()

func _line(parent: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

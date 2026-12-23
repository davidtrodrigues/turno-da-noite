class_name DefeatScreen
extends CanvasLayer
## Ecrã de derrota: quem apanhou o jogador e botão para repetir a noite.

signal retry_pressed

func show_defeat(night: int, cause: String) -> void:
	layer = 40
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.0, 0.0, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	box.modulate.a = 0.0
	add_child(box)
	var title := "FOSTE APANHADO"
	var text := "%s apanhou-te." % cause if cause != "" else "Algo apanhou-te."
	if cause == "A bomba":
		title = "BOOM"
		text = "A encomenda trocada era uma bomba. Verifica sempre a etiqueta."
	elif cause == "O calor":
		title = "DESMAIASTE"
		text = "O calor foi demais. Abre uma janela (com o estore levantado) para arejar."
	_line(box, title, 56, Color(0.85, 0.15, 0.12))
	_line(box, text, 26, Color(0.9, 0.85, 0.8))
	_line(box, "", 10, Color.WHITE)
	_line(box, "Voltas ao início da noite %d, com o dinheiro e os upgrades de antes." % night, 18, Color(0.7, 0.7, 0.7))
	_line(box, "", 10, Color.WHITE)
	var b := Button.new()
	b.text = "Repetir a noite %d" % night
	b.custom_minimum_size = Vector2(260, 48)
	b.pressed.connect(func() -> void: retry_pressed.emit())
	box.add_child(b)
	b.grab_focus()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.93, 0.8)
	tw.tween_property(box, "modulate:a", 1.0, 0.8)

func _line(parent: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

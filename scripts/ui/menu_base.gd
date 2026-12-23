class_name MenuBase
extends CanvasLayer
## Base dos menus: fundo escuro, coluna central e auxiliares de texto/botões (tudo em PT-PT).

var box: VBoxContainer
var dim: ColorRect

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # funciona com o jogo em pausa

func _build_base(dim_alpha: float = 0.88) -> void:
	dim = ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, dim_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(380, 0)
	box.add_theme_constant_override("separation", 12)
	add_child(box)

func _text(text: String, size: int, color: Color = Color(0.9, 0.9, 0.85)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)
	return l

func _button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 46)
	b.pressed.connect(func() -> void:
		Sound.play_ui("clique", -6.0)
		callback.call())
	box.add_child(b)
	return b

func _spacer(h: float = 12.0) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	box.add_child(c)

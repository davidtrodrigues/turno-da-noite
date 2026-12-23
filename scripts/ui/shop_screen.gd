class_name ShopScreen
extends CanvasLayer
## Loja do computador do escritório. NÃO pausa o jogo: a noite continua enquanto se escolhe.
## Também é aberta entre noites a partir do resumo.

signal closed

var _money_label: Label
var _list: VBoxContainer
var _buttons: Dictionary = {}
var _note: Label

func _ready() -> void:
	layer = 35
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(760, 0)
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var title := Label.new()
	title.text = "LOJA DO ESCRITÓRIO"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.55, 0.78, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_money_label = Label.new()
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 24)
	box.add_child(_money_label)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	box.add_child(_list)
	for id: String in Config.SHOP_ORDER:
		_add_row(id)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override("font_color", Color(0.9, 0.7, 0.5))
	box.add_child(_note)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.custom_minimum_size = Vector2(220, 44)
	close.pressed.connect(close_shop)
	box.add_child(close)
	close.grab_focus()
	_refresh()

func _add_row(id: String) -> void:
	var info: Dictionary = Config.SHOP[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(ShopIcon.new(id))
	var name_l := Label.new()
	name_l.text = "%s\n%s" % [info["nome"], info["desc"]]
	name_l.custom_minimum_size = Vector2(400, 0)
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_l.add_theme_font_size_override("font_size", 16)
	row.add_child(name_l)
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 44)
	b.pressed.connect(func() -> void: buy(id))
	row.add_child(b)
	_buttons[id] = b
	_list.add_child(row)

func _refresh() -> void:
	_money_label.text = "Dinheiro: %s" % Economy.fmt(Economy.money)
	for id: String in _buttons:
		var info: Dictionary = Config.SHOP[id]
		var b: Button = _buttons[id]
		var lvl := Game.upgrade_level(id)
		if Game.owned_total(id) >= int(info["max"]):
			b.text = "Comprado" if lvl >= int(info["max"]) else "A caminho"
			b.disabled = true
		else:
			var price := price_of(id)
			b.text = "Encomendar  %s" % Economy.fmt(price)
			b.disabled = not Economy.can_afford(price)

func price_of(id: String) -> int:
	return int(Config.SHOP[id]["preco"]) * (Game.owned_total(id) + 1)

## Compra um upgrade (usa-se também nos testes). Devolve true se comprou.
func buy(id: String) -> bool:
	var info: Dictionary = Config.SHOP[id]
	if Game.owned_total(id) >= int(info["max"]):
		return false
	if not Economy.spend(price_of(id)):
		_note.text = "Dinheiro insuficiente."
		return false
	# Nada aparece sozinho: o pedido chega mais tarde à entrada da receção, dentro de uma encomenda
	Game.place_order(id)
	SaveGame.save()
	_note.text = "%s encomendado. Vai chegar à receção." % info["nome"]
	_refresh()
	return true

func close_shop() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_shop()

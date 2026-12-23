class_name Hud
extends CanvasLayer
## HUD mínimo: mira, indicação de interação, barra de "manter E", hora, dinheiro e avisos curtos.

var prompt_label: Label
var toast_label: Label
var info_label: Label
var hold_bg: ColorRect
var hold_fill: ColorRect
var listen_veil: ColorRect
var heat_tint: ColorRect
var listen_label: Label
var banner_label: Label
var _banner_t: float = 0.0
var _listen: bool = false
var _toast_t: float = 0.0

func _ready() -> void:
	layer = 10
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.55)
	dot.size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position -= Vector2(2, 2)
	add_child(dot)
	prompt_label = _make_label(Control.PRESET_CENTER_BOTTOM, -150, 22)
	toast_label = _make_label(Control.PRESET_CENTER_TOP, 60, 20)
	toast_label.modulate.a = 0.0
	# Barra de progresso por baixo da indicação
	hold_bg = ColorRect.new()
	hold_bg.color = Color(0, 0, 0, 0.6)
	hold_bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hold_bg.offset_left = -100
	hold_bg.offset_right = 100
	hold_bg.offset_top = -115
	hold_bg.offset_bottom = -107
	hold_bg.visible = false
	hold_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hold_bg)
	hold_fill = ColorRect.new()
	hold_fill.color = Color(0.9, 0.85, 0.6)
	hold_fill.position = Vector2(1, 1)
	hold_fill.size = Vector2(0, 6)
	hold_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_bg.add_child(hold_fill)
	# Hora, noite e dinheiro no canto
	info_label = Label.new()
	info_label.position = Vector2(24, 18)
	info_label.add_theme_font_size_override("font_size", 20)
	info_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.8))
	info_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	info_label.add_theme_constant_override("outline_size", 6)
	add_child(info_label)
	# Véu escuro enquanto o jogador está de ouvido na grelha (deixa de ver o que se passa)
	heat_tint = ColorRect.new()
	heat_tint.color = Color(1.0, 0.15, 0.05, 0.0)
	heat_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	heat_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(heat_tint)
	listen_veil = ColorRect.new()
	listen_veil.color = Color(0, 0, 0, 0.0)
	listen_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	listen_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(listen_veil)
	listen_label = _make_label(Control.PRESET_CENTER, 0, 28)
	listen_label.text = "A escutar..."
	listen_label.modulate.a = 0.0
	# Aviso grande a meio do ecrã (fim do tutorial, etc.)
	banner_label = _make_label(Control.PRESET_CENTER, -140, 44)
	banner_label.modulate.a = 0.0
	banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Game.toast.connect(show_toast)
	Game.banner.connect(show_banner)

func _make_label(preset: Control.LayoutPreset, y: float, font_size: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.offset_top = y
	l.offset_left = -400
	l.offset_right = 400
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l

func set_prompt(text: String) -> void:
	prompt_label.text = "" if text == "" else "[E]  " + text

func set_hold(ratio: float) -> void:
	hold_bg.visible = ratio > 0.0
	hold_fill.size.x = 198.0 * ratio

func show_toast(text: String) -> void:
	toast_label.text = text
	_toast_t = 3.5

func show_banner(text: String, seconds: float) -> void:
	banner_label.text = text
	_banner_t = seconds

func _deg(heat: float) -> int:
	return int(20.0 + heat * 0.2)

func set_listening(on: bool) -> void:
	_listen = on

func _process(delta: float) -> void:
	var power_txt := "SEM ENERGIA" if Power.is_tripped else "Consumo %.1f  (x%.2f por itens ligados)" % [Power.rate(), 1.0 + Config.POWER_PROGRESSIVE * maxi(Power.loads.size() - 1, 0)]
	info_label.text = "NOITE %d   %s  (faltam %s)\n%s\n%s" % [Game.night, Game.clock_string(), Game.remaining_string(), Economy.fmt(Economy.money), power_txt]
	info_label.text += "\nBateria %d%%" % int(Power.battery)
	info_label.text += "\nEscritório %d°   Quadro %d°   (limite %d°)" % [_deg(Game.heat_zone("escritorio")), _deg(Game.heat_zone("tecnica")), _deg(Config.HEAT_BAD)]
	heat_tint.color.a = clampf((Game.heat - Config.HEAT_WARN) / (100.0 - Config.HEAT_WARN), 0.0, 1.0) * 0.28
	if not Game.orders.is_empty():
		var names: Array = []
		for o: Variant in Game.orders:
			names.append(str(Config.SHOP[str(o)]["nome"]))
		info_label.text += "\nEncomendado: " + ", ".join(names)
	var inv: Array = Game.inventory()
	if not inv.is_empty():
		var names2: Array = []
		for id: Variant in inv:
			names2.append("%s x%d" % [str(Config.SHOP[str(id)]["nome"]), int(Game.stock[str(id)])])
		info_label.text += "\nInventário: " + ", ".join(names2) + "   [Q] pegar"
	if Game.holding_cam != "":
		info_label.text += "\nA SEGURAR: %s   [E] colocar (parede ou teto)   [Q] trocar/guardar" % str(Config.SHOP[Game.holding_cam]["nome"])
	if Game.carrying != "":
		var dest := {"fatura": "Receção", "relatorio": "Arquivo", "encomenda": "Escritório"}
		info_label.text += "\nA levar: %s  ->  %s" % [str(Game.carrying).to_upper(), dest.get(Game.carrying, "?")]
	if Game.coffee_left > 0.0:
		info_label.text += "\nCafé  %ds" % int(ceil(Game.coffee_left))
	var a := listen_veil.color.a
	listen_veil.color.a = move_toward(a, 0.93 if _listen else 0.0, delta * 4.0)
	listen_label.modulate.a = move_toward(listen_label.modulate.a, 0.7 if _listen else 0.0, delta * 4.0)
	if _banner_t > 0.0:
		_banner_t -= delta
		banner_label.modulate.a = clampf(_banner_t, 0.0, 1.0)
	if _toast_t > 0.0:
		_toast_t -= delta
		toast_label.modulate.a = clampf(_toast_t, 0.0, 1.0)

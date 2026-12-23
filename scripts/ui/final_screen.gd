class_name FinalScreen
extends MenuBase
## Ecrã final: sobreviveste às cinco noites.

signal menu_pressed

func show_final(total_money: int) -> void:
	layer = 55
	_build_base(0.95)
	_text("06:00", 72, Color(0.95, 0.85, 0.55))
	_text("Sobreviveste às cinco noites.", 30)
	_spacer(8)
	_text("O edifício ficou em silêncio. Por agora.", 20, Color(0.7, 0.72, 0.75))
	_spacer(8)
	_text("Dinheiro final: %s" % Economy.fmt(total_money), 24, Color(0.95, 0.85, 0.5))
	_spacer(20)
	_button("Menu principal", func() -> void: menu_pressed.emit()).grab_focus()

class_name ShopIcon
extends Control
## Ícone desenhado por código para cada item da loja (sem ficheiros de imagem).

var kind: String = ""
var accent := Color(0.55, 0.78, 1.0)

func _init(k: String = "") -> void:
	kind = k
	custom_minimum_size = Vector2(56, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# Moldura
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.1), true)
	draw_rect(Rect2(Vector2.ZERO, size), accent * 0.7, false, 2.0)
	var c := size * 0.5
	match kind:
		"cam_arquivo", "cam_copa", "cam_wc", "cam_tecnica":
			_camera(c)
			# Letra da divisão no canto, para distinguir as câmaras
			var letter: String = {"cam_arquivo": "3", "cam_copa": "4", "cam_wc": "5", "cam_tecnica": "6"}[kind]
			draw_string(ThemeDB.fallback_font, Vector2(6, size.y - 6), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.9, 0.9, 0.6))
		"sensor":
			_sensor(c)
		"alarme":
			_alarm(c)
		"generator":
			_generator(c)
		"lanterna":
			_flashlight(c)

func _camera(c: Vector2) -> void:
	var body := Color(0.7, 0.75, 0.78)
	draw_rect(Rect2(c + Vector2(-24, -14), Vector2(40, 24)), body, true)
	draw_rect(Rect2(c + Vector2(-24, -14), Vector2(40, 24)), Color(0.2, 0.22, 0.25), false, 2.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(16, -8), c + Vector2(28, -14), c + Vector2(28, 10), c + Vector2(16, 4)]), Color(0.5, 0.55, 0.6))
	draw_circle(c + Vector2(-8, -2), 8.0, Color(0.05, 0.08, 0.12))
	draw_circle(c + Vector2(-8, -2), 4.0, Color(0.3, 0.7, 1.0))
	draw_circle(c + Vector2(-8, -4), 1.5, Color(1, 1, 1, 0.8))
	draw_rect(Rect2(c + Vector2(-4, 10), Vector2(8, 10)), Color(0.4, 0.42, 0.45), true)
	draw_rect(Rect2(c + Vector2(-14, 18), Vector2(28, 4)), Color(0.4, 0.42, 0.45), true)
	draw_circle(c + Vector2(10, -9), 2.0, Color(1.0, 0.2, 0.2))

func _sensor(c: Vector2) -> void:
	# Olho com ondas: deteta movimento
	var pts := PackedVector2Array()
	for i in 21:
		var x := -26.0 + i * 2.6
		pts.append(c + Vector2(x, -sin(float(i) / 20.0 * PI) * 14.0))
	for i in 21:
		var x := 26.0 - i * 2.6
		pts.append(c + Vector2(x, sin(float(i) / 20.0 * PI) * 14.0))
	draw_colored_polygon(pts, Color(0.12, 0.14, 0.18))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.8, 0.85, 0.9), 2.0)
	draw_circle(c, 8.0, Color(0.9, 0.15, 0.12))
	draw_circle(c, 3.0, Color(0.05, 0.02, 0.02))
	draw_arc(c, 18.0, -0.5, 0.5, 8, Color(0.9, 0.2, 0.2, 0.7), 2.0)
	draw_arc(c, 18.0, PI - 0.5, PI + 0.5, 8, Color(0.9, 0.2, 0.2, 0.7), 2.0)

func _alarm(c: Vector2) -> void:
	# Campainha de alarme com ondas
	var bell := PackedVector2Array([c + Vector2(-16, 14), c + Vector2(-12, -6), c + Vector2(-6, -14), c + Vector2(6, -14), c + Vector2(12, -6), c + Vector2(16, 14)])
	draw_colored_polygon(bell, Color(0.95, 0.75, 0.15))
	draw_polyline(bell + PackedVector2Array([bell[0]]), Color(0.4, 0.3, 0.05), 2.0)
	draw_circle(c + Vector2(0, 17), 4.0, Color(0.95, 0.75, 0.15))
	draw_arc(c, 26.0, -2.5, -0.64, 10, Color(1.0, 0.4, 0.3, 0.8), 2.0)
	draw_arc(c, 26.0, PI + 0.64, PI + 2.5, 10, Color(1.0, 0.4, 0.3, 0.8), 2.0)
	draw_rect(Rect2(c + Vector2(-3, -20), Vector2(6, 6)), Color(0.9, 0.9, 0.9), true)

func _generator(c: Vector2) -> void:
	draw_rect(Rect2(c + Vector2(-26, -18), Vector2(52, 36)), Color(0.18, 0.4, 0.22), true)
	draw_rect(Rect2(c + Vector2(-26, -18), Vector2(52, 36)), Color(0.05, 0.15, 0.08), false, 2.0)
	draw_rect(Rect2(c + Vector2(-22, 18), Vector2(8, 5)), Color(0.1, 0.1, 0.1), true)
	draw_rect(Rect2(c + Vector2(14, 18), Vector2(8, 5)), Color(0.1, 0.1, 0.1), true)
	var bolt := PackedVector2Array([c + Vector2(3, -14), c + Vector2(-9, 2), c + Vector2(-1, 2), c + Vector2(-5, 14), c + Vector2(10, -4), c + Vector2(2, -4)])
	draw_colored_polygon(bolt, Color(1.0, 0.9, 0.2))

func _flashlight(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(4, -6), c + Vector2(30, -20), c + Vector2(30, 20), c + Vector2(4, 6)]), Color(1.0, 0.95, 0.6, 0.35))
	draw_rect(Rect2(c + Vector2(-26, -6), Vector2(26, 12)), Color(0.25, 0.27, 0.3), true)
	draw_rect(Rect2(c + Vector2(-26, -6), Vector2(26, 12)), Color(0.55, 0.58, 0.62), false, 1.5)
	draw_rect(Rect2(c + Vector2(-4, -9), Vector2(10, 18)), Color(0.35, 0.37, 0.4), true)
	draw_rect(Rect2(c + Vector2(6, -8), Vector2(3, 16)), Color(1.0, 0.95, 0.6), true)
	draw_rect(Rect2(c + Vector2(-16, -9), Vector2(6, 3)), Color(0.9, 0.3, 0.2), true)

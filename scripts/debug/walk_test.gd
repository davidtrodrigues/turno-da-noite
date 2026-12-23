class_name WalkTest
extends Node
## Teste automático de colisões: percorre as portas de todas as divisões e tenta atravessar paredes.
## Uso: godot --headless --path . -- --walktest

var player: Player
var failures: int = 0

func run(p: Player) -> void:
	player = p
	# 1) Percurso por portas: tem de chegar a cada ponto sem ficar preso
	var route := [
		Vector2(-7.0, -3.0), Vector2(-7.0, -0.5), Vector2(-6.0, 0.5), Vector2(-6.0, 3.0), Vector2(-6.0, 0.0),
		Vector2(2.0, 0.0), Vector2(2.0, 3.5), Vector2(2.0, 0.0), Vector2(8.0, 0.0), Vector2(8.0, 3.5),
		Vector2(8.0, 0.0), Vector2(8.0, -3.0), Vector2(6.0, -5.0), Vector2(3.5, -5.0), Vector2(1.0, -4.0),
		Vector2(1.0, 0.0), Vector2(-7.0, 0.0), Vector2(-7.0, -3.0),
	]
	player.teleport(Vector3(-7.0, 0.05, -4.0), 0.0)
	for w: Vector2 in route:
		var ok := await _walk_to(w, 12.0)
		print("percurso -> (%.1f, %.1f): %s" % [w.x, w.y, "ok" if ok else "FALHOU"])
		if not ok:
			failures += 1
	# 2) Paredes: andar contra paredes sem porta não pode atravessá-las
	var walls := [
		["parede norte do corredor", Vector3(-5.0, 0.05, 0.0), Vector2(-5.0, -3.0), "z", -1.3, true],
		["parede sul do corredor", Vector3(-9.0, 0.05, 0.0), Vector2(-9.0, 4.0), "z", 1.3, false],
		["fachada norte do escritório", Vector3(-9.0, 0.05, -5.0), Vector2(-9.0, -12.0), "z", -7.6, true],
		["parede oeste do corredor", Vector3(-9.0, 0.05, 0.0), Vector2(-14.0, 0.0), "x", -10.6, true],
		["parede escritório/arquivo", Vector3(-5.0, 0.05, -5.0), Vector2(0.0, -5.0), "x", -3.3, false],
	]
	for w: Array in walls:
		player.teleport(w[1], 0.0)
		await _walk_to(w[2], 4.0)
		var v: float = player.global_position.z if w[3] == "z" else player.global_position.x
		var limit: float = w[4]
		var inside: bool = (v >= limit - 0.05) if w[5] else (v <= limit + 0.05)
		print("parede '%s': pos=%.2f limite=%.2f %s" % [w[0], v, limit, "ok" if inside else "ATRAVESSOU"])
		if not inside:
			failures += 1
	print("WALKTEST ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

## Anda em direção a um ponto (XZ) até lá chegar ou esgotar o tempo.
func _walk_to(target: Vector2, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		var pos := Vector2(player.global_position.x, player.global_position.z)
		var d := target - pos
		if d.length() < 0.35:
			Input.action_release("move_forward")
			return true
		player.yaw = atan2(-d.x, -d.y)
		Input.action_press("move_forward")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	Input.action_release("move_forward")
	return false

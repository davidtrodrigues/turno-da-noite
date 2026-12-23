class_name TestBase
extends Node
## Auxiliares comuns dos testes automáticos (input real: raycast + tecla E).

var player: Player
var failures: int = 0

func _aim(target: Vector3) -> void:
	var d := target - player.camera.global_position
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await _wait(0.1)

func _press(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = down
	Input.parse_input_event(ev)

func _tap() -> void:
	_press(true)
	await _wait(0.1)
	_press(false)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _check(ok: bool, what: String) -> void:
	print("  ", "ok     " if ok else "FALHOU ", what)
	if not ok:
		failures += 1

## Anda na direção (yaw) durante um tempo e devolve a posição final.
func _walk(yaw: float, sec: float) -> Vector3:
	player.yaw = yaw
	Input.action_press("move_forward")
	await _wait(sec)
	Input.action_release("move_forward")
	await _wait(0.2)
	return player.global_position

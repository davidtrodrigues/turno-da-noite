class_name DeskTest
extends Node
## Teste automático do trabalho de secretária e das funções das divisões, com o input real (raycast + tecla E).
## Uso: godot --headless --fixed-fps 60 --path . -- --desktest

var player: Player
var desk: DeskWork
var extras: RoomExtras
var failures: int = 0

const DESK_POS := Vector3(-9.1, 0.05, -4.5)

func run(p: Player, d: DeskWork, ex: RoomExtras) -> void:
	player = p
	desk = d
	extras = ex
	var main_node := get_parent()
	for c: String in ["archivist", "visita", "inquilino"]:
		(main_node.get(c) as Node).set_process(false)      # este teste não é sobre monstros
	player.teleport(DESK_POS, PI * 0.5)
	await _wait(0.3)
	var m0 := Economy.money
	desk.forced_type = "contrato"
	for i in 3:
		await _work_doc()
		await _file_contract()
	_check(Economy.money > m0, "dinheiro subiu após 3 contratos na secretária (%d -> %d)" % [m0, Economy.money])
	_check(Economy.streak == 3, "série de acertos = 3 (é %d)" % Economy.streak)
	# Fatura: assina-se na secretária e leva-se à Receção
	desk.forced_type = "fatura"
	await _work_doc()
	await _aim(desk.doc_it.global_position)
	await _tap()
	await _wait(0.3)
	_check(Game.carrying == "fatura", "pega na fatura assinada (leva: '%s')" % Game.carrying)
	_check(desk.state == DeskWork.State.NONE, "secretária livre depois de pegar no documento")
	await _aim(desk.in_tray.global_position)
	var hit0 := player.ray.get_collider()
	await _tap()
	await _wait(0.3)
	_check(desk.state == DeskWork.State.NONE, "com as mãos ocupadas não se pega noutro documento")
	var m1 := Economy.money
	player.teleport(Vector3(-6.9, 0.05, 4.6), PI)
	await _wait(0.2)
	await _aim((desk.deliver_its["fatura"] as Interactable).global_position)
	await _tap()
	await _wait(0.3)
	_check(Game.carrying == "" and Economy.money > m1, "entrega a fatura na Receção e recebe (%d -> %d)" % [m1, Economy.money])
	# Relatório entregue no sítio errado (Receção) penaliza
	player.teleport(DESK_POS, PI * 0.5)
	desk.forced_type = "relatorio"
	await _wait(0.2)
	await _work_doc()
	await _aim(desk.doc_it.global_position)
	await _tap()
	await _wait(0.3)
	_check(Game.carrying == "relatorio", "pega no relatório")
	var m2 := Economy.money
	player.teleport(Vector3(-6.9, 0.05, 4.6), PI)
	await _wait(0.2)
	await _aim((desk.deliver_its["fatura"] as Interactable).global_position)
	await _tap()
	await _wait(0.3)
	_check(Economy.money < m2 and Economy.streak == 0, "relatório no tabuleiro das faturas penaliza (%d -> %d)" % [m2, Economy.money])
	# Relatório certo no Arquivo
	player.teleport(DESK_POS, PI * 0.5)
	await _wait(0.2)
	await _work_doc()
	await _aim(desk.doc_it.global_position)
	await _tap()
	await _wait(0.3)
	var m3 := Economy.money
	player.teleport(Vector3(-0.6, 0.05, -1.95), 0.0)
	await _wait(0.2)
	await _aim((desk.deliver_its["relatorio"] as Interactable).global_position)
	await _tap()
	await _wait(0.3)
	_check(Game.carrying == "" and Economy.money > m3, "entrega o relatório no Arquivo (%d -> %d)" % [m3, Economy.money])
	# Encomenda: chega à receção, leva-se ao escritório e abre-se
	desk.forced_type = ""
	extras._arrive()
	await _wait(0.2)
	player.teleport(Vector3(-9.2, 0.05, 3.15), PI * 0.5)
	await _wait(0.2)
	await _aim(extras.parcel_it.global_position)
	await _tap()
	await _wait(0.3)
	_check(Game.carrying == "encomenda", "pega na encomenda da receção")
	var m4 := Economy.money
	player.teleport(Vector3(-6.5, 0.05, -6.4), 0.0)
	await _wait(0.2)
	await _aim(extras.open_it.global_position)
	_press(true)
	await _wait(extras.open_it.hold_time + 0.4)
	_press(false)
	await _wait(0.2)
	_check(Game.carrying == "" and Economy.money == m4 + Config.PARCEL_PAY, "abre a encomenda e recebe %d (%d -> %d)" % [Config.PARCEL_PAY, m4, Economy.money])
	# Café: assina mais depressa
	player.teleport(Vector3(3.6, 0.05, 6.5), PI)
	await _wait(0.2)
	await _aim(extras.coffee_it.global_position)
	await _tap()
	await _wait(0.2)
	_check(Game.coffee_left > 0.0, "o café dá efeito (%.0fs)" % Game.coffee_left)
	player.teleport(DESK_POS, PI * 0.5)
	desk.forced_type = "contrato"
	await _wait(0.2)
	await _aim(desk.in_tray.global_position)
	await _tap()
	await _wait(1.0)
	await _aim(desk.stamp_it.global_position)
	await _tap()
	await _wait(1.8)
	_check(desk.doc_it.hold_time < desk.sign_time - 0.05, "com café assina-se mais depressa (%.1fs < %.1fs)" % [desk.doc_it.hold_time, desk.sign_time])
	# Largar a secretária a meio: o documento fica à espera, sem bloquear nada
	player.teleport(Vector3(-7.0, 0.05, -3.0), 0.0)     # afasta-se logo
	await _wait(0.3)
	_check(desk.state == DeskWork.State.STAMPED and not desk.busy, "documento fica à espera quando o jogador sai")
	_check(not player.input_locked, "jogador nunca fica bloqueado pela secretária")
	# Fim de noite
	var ended := [false]
	Game.night_ended.connect(func(w: bool) -> void: ended[0] = w)
	Game.night_time = Config.NIGHT_REAL_SECONDS - 0.5
	await _wait(1.0)
	_check(ended[0], "a noite termina às 06:00 com vitória")
	_check(Game.clock_string() == "06:00", "relógio mostra 06:00 (é %s)" % Game.clock_string())
	print("DESKTEST ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

## Pega, carimba e assina um documento do tipo forçado (deixa-o assinado na secretária).
func _work_doc() -> void:
	await _aim(desk.in_tray.global_position)
	await _tap()
	await _wait(1.0)
	_check(desk.state == DeskWork.State.HAS_DOC, "documento na mesa")
	await _aim(desk.stamp_it.global_position)
	await _tap()
	await _wait(1.8)
	_check(desk.state == DeskWork.State.STAMPED, "carimbado")
	await _aim(desk.doc_it.global_position)
	_press(true)
	await _wait(desk.doc_it.hold_time + 0.4)
	_press(false)
	_check(desk.state == DeskWork.State.SIGNED, "assinado após manter E %.1fs" % desk.doc_it.hold_time)

func _file_contract() -> void:
	await _aim((desk.trays["contrato"] as Interactable).global_position)
	await _tap()
	await _wait(1.0)
	_check(desk.state == DeskWork.State.NONE, "contrato arquivado")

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

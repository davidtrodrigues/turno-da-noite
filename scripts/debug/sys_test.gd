class_name SysTest
extends TestBase
## Teste automático da fase 3: câmaras, portas, estores, grelhas, energia e quadro.
## Uso: godot --headless --fixed-fps 60 --path . -- --systest

var cctv: CctvSystem
var building: Building

func run(p: Player, c: CctvSystem, b: Building) -> void:
	player = p
	cctv = c
	building = b
	await _test_cameras()
	await _test_door()
	await _test_blind()
	await _test_grille()
	await _test_trip_and_restore()
	print("SYSTEST ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

func _test_cameras() -> void:
	print("# câmaras")
	player.teleport(Vector3(-9.1, 0.05, -4.5), PI * 0.5)
	await _wait(0.3)
	_check(cctv.index == 1 and cctv.mode == 1, "começa na câmara 1 (receção) com sinal")
	_check(is_equal_approx(Power.loads.get("camera", 0.0), Config.CAMERA_COST), "monitor ligado gasta energia")
	await _aim(building.monitor_it.global_position)
	await _tap()
	_check(cctv.index == 2 and cctv.mode == 1, "E no monitor passa ao corredor (com sinal)")
	_check(cctv.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "só a câmara com sinal é renderizada")
	_check(cctv.feeds.size() == 2, "só há as 2 câmaras de origem até colocares as compradas")
	await _tap()
	_check(cctv.index == 0 and cctv.mode == 0, "com 2 câmaras o ciclo desliga o monitor")
	_check(cctv.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "desligado não renderiza")
	Game.add_upgrade("cam_arquivo")
	_check(cctv.feeds.size() == 3, "uma câmara colocada passa a ser uma câmara do monitor")
	cctv.set_index(3)
	_check(cctv.mode == 1 and cctv.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "e dá imagem")
	_check((cctv.get_node("Camera_arquivo") as Node3D).visible, "a câmara aparece fisicamente no edifício")
	# Teclas 1-9: saltam direto
	cctv.select_feed(1)
	_check(cctv.index == 1, "tecla 1 salta para a câmara 1")
	cctv.select_feed(3)
	_check(cctv.index == 3, "tecla 3 salta para a câmara 3")
	cctv.select_feed(9)
	_check(cctv.index == 3, "uma tecla sem câmara não faz nada")
	cctv.set_index(0)
	_check(cctv.index == 0 and cctv.mode == 0, "0 desliga o monitor")
	_check(not Power.loads.has("camera"), "monitor desligado não gasta energia")
	await _tap()
	_check(cctv.index == 1, "volta à câmara 1")

func _test_door() -> void:
	print("# porta do escritório")
	var door: Door = building.doors["escritorio"]
	player.teleport(Vector3(-7.0, 0.05, -3.2), PI)
	await _wait(0.3)
	await _aim(door.leaf.global_position)
	await _tap()
	await _wait(0.8)
	_check(door.closed, "E fecha a porta")
	_check(is_equal_approx(Power.loads.get("door_escritorio", 0.0), Config.DOOR_COST), "porta fechada gasta energia")
	var end := await _walk(PI, 3.0)
	_check(end.z < -1.6, "porta fechada bloqueia o jogador (z=%.2f)" % end.z)
	await _aim(door.leaf.global_position)
	await _tap()
	await _wait(0.8)
	_check(not door.closed and not Power.loads.has("door_escritorio"), "E volta a abrir e deixa de gastar")
	player.teleport(Vector3(-7.0, 0.05, -3.2), PI)
	end = await _walk(PI, 3.0)
	_check(end.z > -1.2, "porta aberta deixa passar (z=%.2f)" % end.z)

func _test_blind() -> void:
	print("# estore")
	var blind: Blind = building.blinds["escritorio"]
	var pane: WindowPane = building.window_panes["escritorio"]
	player.teleport(Vector3(-6.5, 0.05, -6.2), 0.0)
	await _wait(0.3)
	await _aim(blind.trigger.global_position)
	await _tap()
	await _wait(0.8)
	_check(not blind.closed, "com a janela aberta o estore não baixa")
	pane.toggle()
	_check(pane.closed and not Power.loads.has("window_escritorio"), "a janela fecha-se e não gasta energia")
	await _aim(blind.trigger.global_position)
	await _tap()
	await _wait(0.8)
	_check(blind.closed and is_equal_approx(Power.loads.get("blind_escritorio", 0.0), Config.BLIND_COST), "fecha o estore e gasta energia")
	_check(blind.pivot.scale.y > 0.95, "o estore cobre a janela")
	await _tap()
	await _wait(0.8)
	_check(not blind.closed and blind.pivot.scale.y < 0.2, "levanta o estore")
	_check(pane.closed, "com o estore levantado a janela continua fechada")
	pane.toggle()
	_check(not pane.closed, "e agora já se pode abrir")

func _test_grille() -> void:
	print("# grelha")
	var g: Grille = building.grilles["escritorio"]
	player.teleport(Vector3(-10.0, 0.05, -6.3), PI * 0.5)
	await _wait(0.3)
	await _aim(g.latch.global_position)
	await _tap()
	await _wait(0.5)
	_check(g.closed and Power.loads.has("grille_escritorio"), "alavanca fecha a grelha e gasta energia")
	await _tap()
	await _wait(0.5)
	_check(not g.closed, "alavanca volta a abrir")
	await _aim(g.vent.global_position)
	var heard := [false]
	g.listen_started.connect(func() -> void: heard[0] = true)
	_press(true)
	await _wait(0.5)
	_check(player.listening == g.vent and g.listening and heard[0], "manter E a escutar ativa a escuta")
	var before := player.global_position
	Input.action_press("move_forward")
	await _wait(0.5)
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(before) < 0.1, "a escutar o jogador fica parado")
	_press(false)
	await _wait(0.3)
	_check(player.listening == null and not g.listening, "largar E acaba a escuta")

func _test_trip_and_restore() -> void:
	print("# quadro")
	player.teleport(Vector3(10.0, 0.05, -5.0), -PI * 0.5)
	await _wait(0.3)
	# Tudo fechado: já não dispara; o consumo sobe de forma progressiva
	var tripped := [false]
	Power.tripped.connect(func() -> void: tripped[0] = true)
	var rate_first := 0.0
	for k: String in building.window_panes:
		(building.window_panes[k] as WindowPane).toggle()
	for k: String in building.blinds:
		(building.blinds[k] as Blind).toggle()
		if rate_first == 0.0:
			rate_first = Power.rate()
	for k: String in building.grilles:
		(building.grilles[k] as Grille).toggle()
	for k: String in building.doors:
		(building.doors[k] as Door).toggle()
	await _wait(0.5)
	_check(not tripped[0] and not Power.is_tripped, "ligar tudo ao mesmo tempo NÃO faz disparar o quadro")
	_check(Power.total() > 10.0, "consumo bruto de tudo ligado (%.1f)" % Power.total())
	_check(Power.rate() > Power.total() * 1.5, "o consumo é progressivo: %.1f efetivo para %.1f bruto" % [Power.rate(), Power.total()])
	_check(rate_first > 0.0 and rate_first < Power.rate(), "o consumo vai subindo a cada item ligado (%.2f -> %.2f)" % [rate_first, Power.rate()])
	var b_before := Power.battery
	await _wait(1.0)
	_check(Power.battery < b_before - 0.2, "e gasta a bateria depressa (%.2f -> %.2f)" % [b_before, Power.battery])
	Power.manual_cut()
	await _wait(0.5)
	_check(Power.is_tripped, "cortar a energia no quadro provoca o apagão")
	var all_open := true
	for k: String in building.doors:
		all_open = all_open and not (building.doors[k] as Door).closed
	for k: String in building.blinds:
		all_open = all_open and not (building.blinds[k] as Blind).closed
	for k: String in building.grilles:
		all_open = all_open and not (building.grilles[k] as Grille).closed
	for k: String in building.window_panes:
		all_open = all_open and not (building.window_panes[k] as WindowPane).closed
	_check(all_open, "no apagão fica tudo aberto")
	var lights_off := true
	for n: String in building.room_lights:
		for l: RoomLight in building.room_lights[n]:
			lights_off = lights_off and not l.powered
	_check(lights_off, "ficam todas as luzes apagadas")
	_check(cctv.mode == 0, "o monitor apaga-se")
	(building.doors["escritorio"] as Door).toggle()
	_check(not (building.doors["escritorio"] as Door).closed, "sem energia não dá para fechar portas")
	_check(building.panel_it.hold_time > 0.0, "o quadro pede para manter E")
	await _aim(building.panel_it.global_position)
	_press(true)
	await _wait(Config.BREAKER_HOLD * 0.5)
	_check(Power.is_tripped, "a meio do tempo ainda não religou")
	await _wait(Config.BREAKER_HOLD * 0.5 + 0.6)
	_press(false)
	_check(not Power.is_tripped, "manter E no quadro repõe a energia")
	var lights_on := true
	for n: String in building.room_lights:
		for l: RoomLight in building.room_lights[n]:
			lights_on = lights_on and l.powered
	_check(lights_on, "as luzes voltam")
	await _wait(0.3)
	_check(not Power.loads.has("door_escritorio"), "depois de religar não há consumo residual")

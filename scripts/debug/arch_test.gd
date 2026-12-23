class_name ArchTest
extends TestBase
## Testes do Arquivista com o tempo acelerado.
## Uso: godot --headless --fixed-fps 60 --path . -- --archtest=kill|door|sight|hide|hidefound|retry

var arch: Archivist
var building: Building
var main_node: Node
var sim: float = 0.0
var _won: Array = [null]

func _process(delta: float) -> void:
	sim += delta
	Power.battery = Config.BATTERY_MAX       # estes testes não são sobre a bateria

func run(mode: String, p: Player, a: Archivist, b: Building) -> void:
	player = p
	arch = a
	building = b
	Game.night_ended.connect(func(w: bool) -> void: _won[0] = w)
	Engine.time_scale = 6.0
	player.teleport(Vector3(-8.6, 0.05, -4.5), PI * 0.5)
	await _wait(0.2)
	print("# archtest ", mode)
	match mode:
		"kill": await _kill()
		"door": await _door()
		"sight": await _sight()
		"hide": await _hide(false)
		"hidefound": await _hide(true)
		"retry": await _retry()
	Engine.time_scale = 1.0
	print("ARCHTEST ", mode, " ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

## Espera até a condição ser verdadeira ou esgotar o tempo (em segundos simulados).
func _until(cond: Callable, limit: float) -> bool:
	var t0 := sim
	while not cond.call() and sim - t0 < limit:
		await get_tree().process_frame
	return cond.call()

func _kill() -> void:
	# Ficar na secretária com a porta aberta e sem vigiar: tem de perder
	var t := {"tele": -1.0, "attack": -1.0}
	arch.telegraph_started.connect(func() -> void: t["tele"] = sim)
	arch.attack_started.connect(func(chasing: bool) -> void:
		if not chasing and t["attack"] < 0.0:
			t["attack"] = sim)
	var ok := await _until(func() -> bool: return _won[0] != null, 900.0)
	_check(ok and _won[0] == false, "ficar na secretária sem vigiar faz perder (aos %.0f s simulados)" % sim)
	_check(Game.last_cause == "O Arquivista", "a derrota diz quem apanhou o jogador")
	_check(t["tele"] >= 0.0 and t["attack"] >= 0.0, "houve aviso (ronda à porta) e depois ataque")
	var gap: float = t["attack"] - t["tele"]
	_check(gap >= 4.0, "pelo menos 4 s entre o primeiro sinal e o ataque (%.2f s)" % gap)
	_check(not Game.night_active, "a noite pára ao ser apanhado")

func _door() -> void:
	# Porta fechada o tempo todo: sobrevive até às 06:00, mesmo com o Arquivista a insistir
	var counts := {"tele": 0, "knock": 0, "caught": 0, "retreat": 0}
	arch.telegraph_started.connect(func() -> void: counts["tele"] += 1)
	arch.knocked.connect(func() -> void: counts["knock"] += 1)
	arch.caught_player.connect(func() -> void: counts["caught"] += 1)
	arch.retreated.connect(func() -> void: counts["retreat"] += 1)
	(building.doors["escritorio"] as Door).toggle()
	await _wait(0.5)
	_check((building.doors["escritorio"] as Door).closed, "porta do escritório fechada")
	var ok := await _until(func() -> bool: return _won[0] != null, 900.0)
	_check(ok and _won[0] == true, "chega às 06:00 com a porta fechada")
	_check(counts["tele"] >= 1, "o Arquivista tentou entrar (%d vezes)" % counts["tele"])
	_check(counts["knock"] >= 1, "bateu à porta (%d batidas)" % counts["knock"])
	_check(counts["retreat"] >= 1, "recuou depois de a porta o travar (%d vezes)" % counts["retreat"])
	_check(counts["caught"] == 0, "nunca apanhou o jogador")

func _place_arch(pos: Vector3) -> void:
	arch.global_position = pos
	arch.visible = true
	arch.state = Archivist.State.ROAM

func _sight() -> void:
	# Fora do escritório, à vista: persegue e apanha
	await _wait(0.1)
	_place_arch(Vector3(4.0, 0, 0))
	player.teleport(Vector3(-3.0, 0.05, 0.0), 0.0)
	var chased := [false]
	arch.attack_started.connect(func(c: bool) -> void: chased[0] = c)
	var ok := await _until(func() -> bool: return chased[0], 4.0)
	_check(ok, "vê o jogador no corredor e começa a perseguir")
	ok = await _until(func() -> bool: return _won[0] != null, 25.0)
	_check(ok and _won[0] == false and Game.last_cause == "O Arquivista", "persegue e apanha o jogador parado")

func _hide(found: bool) -> void:
	# O jogador esconde-se atrás do balcão da receção
	await _wait(0.1)
	_place_arch(Vector3(-6.0, 0, 0.0))
	player.hide_in(Vector3(-6.0, 0.05, 6.9), 0.0)
	await _wait(0.2)
	_check(player.hidden and player.crouching, "jogador escondido e agachado")
	_check(not arch._can_see_player(), "escondido, não é visto")
	var seen := Vector2(-6.0, 6.0) if found else Vector2(-6.0, 3.5)
	arch._last_seen = seen
	arch._begin_attack(true)
	if found:
		var ok := await _until(func() -> bool: return _won[0] != null, 40.0)
		_check(ok and _won[0] == false, "se se esconder mesmo ao lado do último sítio visto, é encontrado")
	else:
		var ok := await _until(func() -> bool: return arch.state == Archivist.State.RETREAT or arch.state == Archivist.State.INACTIVE, 40.0)
		_check(ok and _won[0] == null, "escondido longe do último sítio visto, ele desiste (%s)" % str(arch.state))
		player.input_locked = false
		Input.action_press("interact")
		await _wait(0.1)
		Input.action_release("interact")

func _retry() -> void:
	# Repetir a noite devolve o dinheiro e os upgrades do início dela
	Economy.money = 100
	Game.add_upgrade("cam_copa")
	Game.start_night(2)
	var had_lantern := Game.has_upgrade("lanterna")
	Economy.money = 350
	Game.add_upgrade("lanterna")
	Game.end_night(false, "O Arquivista", Vector3.ZERO)
	await _wait(0.2)
	Game.retry_night()
	_check(Economy.money == 100, "dinheiro volta ao do início da noite (%d)" % Economy.money)
	_check(not Game.has_upgrade("lanterna") and had_lantern == false, "upgrade comprado durante a noite perdido")
	_check(Game.has_upgrade("cam_copa"), "upgrade anterior mantido")
	_check(Game.night == 2 and Game.night_active, "volta à mesma noite")

class_name CreatureTest
extends TestBase
## Testes da Visita, do Inquilino, da loja e da gravação, com o tempo acelerado.
## Uso: godot --headless --fixed-fps 60 --path . -- --creaturetest=visita_kill|visita_blind|visita_light|inq_kill|inq_grille|shop|save

var m: Node
var building: Building
var archivist: Archivist
var visita: Visita
var inq: Inquilino
var sim: float = 0.0
var _won: Array = [null]

var _mode: String = ""

func _process(delta: float) -> void:
	sim += delta
	if _mode != "battery" and _mode != "heat":
		Power.battery = Config.BATTERY_MAX     # estes testes não são sobre a bateria

func run(mode: String, main_node: Node) -> void:
	m = main_node
	_mode = mode
	player = m.player
	building = m.building
	archivist = m.archivist
	visita = m.visita
	inq = m.inquilino
	Game.night_ended.connect(func(w: bool) -> void: _won[0] = w)
	print("# creaturetest ", mode)
	Engine.time_scale = 6.0
	match mode:
		"visita_kill": await _visita_kill()
		"visita_blind": await _visita_blind()
		"visita_light": await _visita_light()
		"visita_window": await _visita_window()
		"arch_roam": await _arch_roam()
		"orders": await _orders()
		"battery": await _battery()
		"heat": await _heat()
		"rules": await _rules()
		"police": await _police()
		"visita_loop": await _visita_loop()
		"visita_flash": await _visita_flash()
		"tutorial": await _tutorial()
		"inq_kill": await _inq_kill()
		"inq_grille": await _inq_grille()
		"shop": await _shop()
		"save": await _save()
	Engine.time_scale = 1.0
	print("CREATURETEST ", mode, " ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

func _until(cond: Callable, limit: float) -> bool:
	var t0 := sim
	while not cond.call() and sim - t0 < limit:
		await get_tree().process_frame
	return cond.call()

## Começa a noite n só com a criatura em teste ativa.
func _begin(n: int, only: String) -> void:
	Game.start_night(n)
	player.teleport(Vector3(-8.6, 0.05, -4.5), PI * 0.5)
	await _wait(0.2)
	archivist.set_process(only == "arch")
	visita.set_process(only == "visita")
	inq.set_process(only == "inq")

func _visita_kill() -> void:
	await _begin(2, "visita")
	var t := {"watch": -1.0, "break": -1.0, "room": ""}
	visita.at_window.connect(func(r: String) -> void:
		if t["watch"] < 0.0:
			t["watch"] = sim
			t["room"] = r)
	visita.broke_in.connect(func(_r: String) -> void:
		if t["break"] < 0.0:
			t["break"] = sim)
	var ok := await _until(func() -> bool: return _won[0] != null, 700.0)
	_check(ok and _won[0] == false, "com o estore aberto e sem reagir, a Visita apanha o jogador (aos %.0f s)" % sim)
	_check(Game.last_cause == "A Visita", "a derrota diz que foi A Visita")
	_check(t["watch"] >= 0.0 and t["break"] >= 0.0, "primeiro aparece à janela (%s) e só depois entra" % t["room"])
	var gap: float = t["break"] - t["watch"]
	_check(gap >= 4.0, "pelo menos 4 s entre aparecer à janela e entrar (%.2f s)" % gap)

func _visita_blind() -> void:
	await _begin(2, "visita")
	var c := {"watch": 0, "giveup": 0, "caught": 0, "closed": 0}
	visita.at_window.connect(func(r: String) -> void:
		c["watch"] += 1
		# O jogador reage: fecha o estore dessa janela (1 s depois de a ver)
		await get_tree().create_timer(1.0 / Engine.time_scale * 1.0).timeout
		var w: WindowPane = building.window_panes[r]
		var b: Blind = building.blinds[r]
		if not w.closed:
			w.toggle()                  # primeiro fecha a janela...
		if not b.closed:
			b.toggle()                  # ...e só depois baixa o estore
			c["closed"] += 1)
	visita.gave_up.connect(func() -> void:
		c["giveup"] += 1
		# Quando ela se vai embora, o jogador arreja a sala outra vez (senão o calor mata-o)
		var r := visita.target_room
		(building.blinds[r] as Blind).toggle() if (building.blinds[r] as Blind).closed else null
		(building.window_panes[r] as WindowPane).toggle() if (building.window_panes[r] as WindowPane).closed else null)
	visita.caught_player.connect(func() -> void: c["caught"] += 1)
	var ok := await _until(func() -> bool: return _won[0] != null, 700.0)
	_check(ok and _won[0] == true, "fechando o estore a tempo, chega às 06:00")
	_check(c["watch"] >= 1, "a Visita apareceu às janelas (%d vezes)" % c["watch"])
	_check(c["giveup"] >= 1, "desistiu por o estore estar fechado (%d vezes)" % c["giveup"])
	_check(c["caught"] == 0, "nunca apanhou o jogador")

## Janela fechada (estore aberto): a Visita tem de a forçar, o que demora mais e faz barulho que se ouve.
func _visita_window() -> void:
	await _begin(2, "visita")
	var c := {"watch": -1.0, "break": -1.0, "forced": 0, "closed": 0}
	Game.creature_sound.connect(func(kind: String, _p: Vector3) -> void:
		if kind == "visita_forcar":
			c["forced"] += 1)
	visita.at_window.connect(func(r: String) -> void:
		if c["watch"] < 0.0:
			c["watch"] = sim
		await get_tree().create_timer(0.5 / Engine.time_scale).timeout
		var w: WindowPane = building.window_panes[r]
		if not w.closed:
			w.toggle()
			c["closed"] += 1)
	visita.broke_in.connect(func(_r: String) -> void:
		if c["break"] < 0.0:
			c["break"] = sim)
	var ok := await _until(func() -> bool: return _won[0] != null, 700.0)
	var watch: float = float(Config.VISITA[2]["watch"])
	var gap: float = c["break"] - c["watch"]
	_check(c["closed"] >= 1, "o jogador fecha a janela (%d)" % c["closed"])
	_check(c["forced"] >= 2, "a Visita força a janela com barulho (%d pancadas)" % c["forced"])
	_check(ok and c["break"] >= 0.0 and gap >= watch / Config.VISITA_FORCE_RATE * 0.85, "com a janela fechada demora muito mais a entrar (%.1f s vs %.1f s)" % [gap, watch])
	_check(not Power.loads.has("window_escritorio"), "a janela fechada não gasta energia")

## O Arquivista não anda sempre lá dentro: ronda, vai-se embora e demora a voltar.
func _arch_roam() -> void:
	await _begin(1, "arch")
	player.hide_in(Vector3(9.7, 0.05, 4.6), PI * 0.5)
	var t := {"vis": 0.0, "total": 0.0, "left": 0}
	var was := [true]
	while sim < 260.0 and _won[0] == null:
		await get_tree().process_frame
		t["total"] += get_process_delta_time()
		if archivist.visible:
			t["vis"] += get_process_delta_time()
		if was[0] and not archivist.visible and archivist.state == Archivist.State.INACTIVE:
			t["left"] += 1
		was[0] = archivist.visible
	var frac: float = t["vis"] / maxf(t["total"], 0.001)
	_check(t["left"] >= 2, "sai do edifício e volta (%d saídas)" % t["left"])
	_check(frac < 0.6, "só está dentro %.0f%% do tempo (< 60%%)" % (frac * 100.0))

func _visita_light() -> void:
	await _begin(2, "visita")
	var base := visita._light_mult()
	player.teleport(Vector3(-8.0, 0.05, -4.5), PI * 0.5)
	player.flashlight.visible = true
	await _wait(0.1)
	var lit := visita._light_mult()
	player.flashlight.visible = false
	building.blinds["escritorio"]._set_closed(true, true)
	player.flashlight.visible = true
	await _wait(0.1)
	var blind := visita._light_mult()
	player.flashlight.visible = false
	_check(base == 1.0, "sem lanterna, paciência normal")
	_check(lit > 1.0, "lanterna acesa junto a uma janela aberta acelera-a (x%.1f)" % lit)
	_check(blind == 1.0, "com o estore fechado a luz já não a atrai")

func _inq_kill() -> void:
	await _begin(3, "inq")
	var t := {"warn": -1.0, "burst": -1.0, "room": ""}
	inq.warning_started.connect(func(r: String) -> void:
		t["warn"] = sim
		t["room"] = r)
	inq.burst.connect(func(_r: String) -> void: t["burst"] = sim)
	var ok := await _until(func() -> bool: return _won[0] != null, 500.0)
	_check(ok and _won[0] == false, "parado na secretária com a grelha aberta, o Inquilino apanha o jogador (aos %.0f s)" % sim)
	_check(Game.last_cause == "O Inquilino", "a derrota diz que foi O Inquilino")
	_check(t["room"] == "escritorio", "foi à grelha do escritório, onde estava o jogador (%s)" % t["room"])
	var gap: float = t["burst"] - t["warn"]
	_check(t["warn"] >= 0.0 and gap >= 4.0, "pelo menos 4 s de aviso (arranhar) antes de sair (%.2f s)" % gap)

func _inq_grille() -> void:
	await _begin(3, "inq")
	var c := {"warn": 0, "blocked": 0, "burst": 0}
	inq.warning_started.connect(func(r: String) -> void:
		c["warn"] += 1
		await get_tree().create_timer(1.5 / Engine.time_scale).timeout
		var g: Grille = building.grilles[r]
		if not g.closed:
			g.toggle())
	inq.blocked.connect(func(_r: String) -> void: c["blocked"] += 1)
	inq.burst.connect(func(_r: String) -> void: c["burst"] += 1)
	var ok := await _until(func() -> bool: return _won[0] != null, 700.0)
	_check(ok and _won[0] == true, "fechando a grelha certa a tempo, chega às 06:00")
	_check(c["warn"] >= 1 and c["blocked"] >= 1, "foi bloqueado (%d avisos, %d bloqueios)" % [c["warn"], c["blocked"]])
	_check(c["burst"] == 0, "nunca chegou a sair")

func _shop() -> void:
	await _begin(1, "none")
	Economy.money = 100
	var s := ShopScreen.new()
	m.add_child(s)
	await _wait(0.1)
	var before_cam: CctvSystem = m.cctv
	_check(not s.buy("cam_arquivo"), "sem dinheiro suficiente não compra")
	Economy.money = 400
	_check(Game.upgrade_level("cam_arquivo") == 0, "câmara do arquivo ainda não comprada")
	_check(s.buy("cam_arquivo"), "encomenda a câmara do arquivo")
	_check(Economy.money == 400 - int(Config.SHOP["cam_arquivo"]["preco"]), "paga o preço (%d)" % Economy.money)
	_check(not Game.has_upgrade("cam_arquivo") and Game.orders.has("cam_arquivo"), "fica encomendada, não aparece sozinha")
	_check(not s.buy("cam_arquivo"), "não encomenda duas vezes o que é de nível único")
	_check(before_cam.feeds.size() == 2, "sem a colocar só há as câmaras de origem")
	await _deliver("cam_arquivo")
	_check(int(Game.stock.get("cam_arquivo", 0)) == 1 and not Game.orders.has("cam_arquivo"), "a câmara chega e vai para o inventário")
	_check(Game.inventory() == ["cam_arquivo"], "o inventário mostra a câmara")
	# Colocar à mão: no corredor, virada para a parede norte
	player.teleport(Vector3(3.0, 0.05, 0.9), 0.0)
	await _wait(0.3)
	before_cam.cycle_holding()
	_check(Game.holding_cam == "cam_arquivo", "Q pega na câmara do inventário")
	_check(before_cam.try_place(), "E coloca-a na parede")
	await _wait(0.2)
	_check(Game.has_upgrade("cam_arquivo") and int(Game.stock.get("cam_arquivo", 0)) == 0 and Game.holding_cam == "", "fica colocada e sai do inventário")
	var spot: Dictionary = Game.cam_place["cam_arquivo"]
	_check(absf((spot["pos"] as Vector3).z + 1.23) < 0.1 and absf((spot["pos"] as Vector3).y - CctvSystem.MOUNT_HEIGHT) < 0.01, "ficou na parede norte do corredor, no alto (%s)" % str(spot["pos"]))
	_check(before_cam.feeds.size() == 3 and before_cam.feeds[2]["nome"] == "CORREDOR", "passa a ser a câmara 3, com o nome da divisão onde está")
	before_cam.set_index(3)
	await _wait(0.2)
	_check(before_cam.mode == 1, "dá imagem no monitor")
	_check(before_cam.cam.global_position.distance_to(spot["pos"]) < 0.01, "a imagem sai de onde a câmara foi colocada")
	_check(Game.recall_camera("cam_arquivo") and int(Game.stock.get("cam_arquivo", 0)) == 1 and before_cam.feeds.size() == 2, "recolher devolve-a ao inventário")
	# Sítios onde não dá: o chão
	player.teleport(Vector3(3.0, 0.05, 0.9), 0.0)
	player.pitch = -1.2
	await _wait(0.3)
	Game.holding_cam = "cam_arquivo"
	_check(not before_cam.try_place() and Game.has_upgrade("cam_arquivo") == false, "apontar ao chão não dá")
	player.pitch = 0.0
	Game.holding_cam = ""
	Economy.money = 2000
	var e0 := Power.efficiency()
	s.buy("generator")
	await _deliver("generator")
	_check(Power.efficiency() < e0, "gerador reduz o consumo (%.2f -> %.2f)" % [e0, Power.efficiency()])
	var p1 := s.price_of("generator")
	_check(p1 > int(Config.SHOP["generator"]["preco"]), "segundo nível do gerador custa mais (%d)" % p1)
	s.buy("lanterna")
	s.buy("sensor")
	s.buy("alarme")
	await _deliver("lanterna")
	await _deliver("sensor")
	await _deliver("alarme")
	await _wait(0.1)
	_check(player.flashlight.spot_range > 14.0, "lanterna melhor alcança mais longe")
	_check(m.visuals._generator.visible, "gerador aparece fisicamente na sala técnica")
	# Janela de compra não pausa o jogo
	var t0 := Game.night_time
	await _wait(0.5)
	_check(Game.night_time > t0, "a noite continua com a loja aberta")
	s.close_shop()

## Entrega à mão uma encomenda certa (como se o jogador a tivesse trazido e aberto).
func _deliver(id: String) -> void:
	var ex: RoomExtras = m.extras
	ex._arrive({"kind": "order", "ordered": id, "label": id, "bomb": false})
	ex._on_pickup(null)
	ex._on_open(null)
	await _wait(0.05)

## Encomendas: etiqueta certa instala; trocada sem bomba não serve; trocada com bomba mata; devolver é seguro.
func _orders() -> void:
	await _begin(2, "none")
	var ex: RoomExtras = m.extras
	Economy.money = 2000
	var s := ShopScreen.new()
	m.add_child(s)
	s.buy("cam_copa")
	_check(Game.orders == ["cam_copa"], "pedido registado")
	# Trocada e sem bomba
	ex._arrive({"kind": "order", "ordered": "cam_copa", "label": "alarme", "bomb": false})
	ex._on_pickup(null)
	_check(Game.carrying == "encomenda", "pega na encomenda")
	ex._on_open(null)
	_check(Game.orders == ["cam_copa"] and int(Game.stock.get("cam_copa", 0)) == 0 and Game.night_active, "trocada sem bomba: não serve, o pedido continua")
	# Trocada: devolver é seguro
	ex._arrive({"kind": "order", "ordered": "cam_copa", "label": "sensor", "bomb": true})
	ex._on_pickup(null)
	ex._on_return(null)
	_check(Game.carrying == "" and Game.night_active, "devolver uma encomenda com bomba é seguro")
	# O jogador só vê a etiqueta: a bomba ouve-se
	var ticks := [0]
	ex._arrive({"kind": "order", "ordered": "cam_copa", "label": "sensor", "bomb": true})
	_check(ex.parcel_label.text.contains("SENSOR"), "a caixa mostra a etiqueta trocada (%s)" % ex.parcel_label.text.replace("\n", " "))
	ex._on_pickup(null)
	# Bomba aberta: derrota
	ex._on_open(null)
	_check(not Game.night_active and Game.last_cause == "A bomba", "abrir a bomba termina a noite ('%s')" % Game.last_cause)
	# Certa: instala
	Game.night_active = true
	await _deliver("cam_copa")
	_check(int(Game.stock.get("cam_copa", 0)) == 1 and Game.orders.is_empty(), "etiqueta certa: câmara recebida")
	s.queue_free()

## A bateria só carrega às escuras.
func _battery() -> void:
	await _begin(2, "none")
	var b0 := Power.battery
	await _wait(1.0)
	_check(Power.battery < b0, "a bateria descarrega com a energia ligada (%.1f -> %.1f)" % [b0, Power.battery])
	Power.battery = 50.0
	Power.manual_cut()
	_check(Power.is_tripped, "cortar a energia à mão provoca o apagão")
	await _wait(1.0)
	_check(Power.battery > 50.0, "às escuras carrega (%.1f)" % Power.battery)
	Power.battery = 5.0
	Power.restore()
	_check(Power.is_tripped, "com bateria quase vazia o quadro não volta a ligar")
	Power.battery = 60.0
	Power.restore()
	_check(not Power.is_tripped, "com bateria suficiente volta a ligar")
	Power.battery = 0.2
	await _wait(1.0)
	_check(Power.is_tripped and Power.battery >= 0.0, "bateria a zero dispara o apagão sozinha")

## Calor por zona (escritório e sala do quadro): janela aberta areja, fechada aquece; a 100 desmaia.
func _heat() -> void:
	await _begin(2, "none")
	m.archivist.set_process(false)
	Game.heat = 50.0
	await _wait(1.0)
	_check(Game.heat_zone("escritorio") < 50.0 and Game.heat_zone("tecnica") < 50.0, "com as janelas abertas as duas zonas arrefecem (%.1f / %.1f)" % [Game.heat_zone("escritorio"), Game.heat_zone("tecnica")])
	(building.window_panes["escritorio"] as WindowPane)._set_closed(true, true)
	Game.heat = 50.0
	await _wait(1.0)
	_check(Game.heat_zone("escritorio") > 50.0, "janela do escritório fechada: o escritório aquece (%.1f)" % Game.heat_zone("escritorio"))
	_check(Game.heat_zone("tecnica") < 50.0, "e a sala do quadro, com a janela aberta, continua a arrefecer (%.1f)" % Game.heat_zone("tecnica"))
	var window_only: float = Game.heat_zone("escritorio")
	(building.blinds["escritorio"] as Blind)._set_closed(true, true)
	Game.heat = 50.0
	await _wait(1.0)
	var with_blind: float = Game.heat_zone("escritorio")
	_check(with_blind > window_only, "com o estore também fechado aquece ainda mais (%.2f > %.2f)" % [with_blind, window_only])
	(building.blinds["escritorio"] as Blind)._set_closed(false, true)
	(building.window_panes["escritorio"] as WindowPane)._set_closed(false, true)
	(building.window_panes["tecnica"] as WindowPane)._set_closed(true, true)
	Game.heats["tecnica"] = 99.99
	await _wait(0.5)
	_check(not Game.night_active and Game.last_cause == "O calor", "se a sala do quadro chega a 100, desmaia")

## Regras exatas: o estore só baixa com a janela fechada; só o estore gasta energia; 4 janelas pelo menos.
func _rules() -> void:
	await _begin(2, "none")
	_check(building.windows.size() >= 4, "o edifício tem pelo menos 4 janelas (%d)" % building.windows.size())
	_check(building.window_panes.has("escritorio") and building.window_panes.has("tecnica"), "há janela no escritório e na sala do quadro")
	var pane: WindowPane = building.window_panes["escritorio"]
	var blind: Blind = building.blinds["escritorio"]
	blind.toggle()
	_check(not blind.closed and not Power.loads.has("blind_escritorio"), "o estore não baixa com a janela aberta")
	pane.toggle()
	_check(pane.closed and not Power.loads.has("window_escritorio"), "janela fechada: não gasta energia")
	blind.toggle()
	_check(blind.closed and is_equal_approx(float(Power.loads.get("blind_escritorio", 0.0)), Config.BLIND_COST), "janela fechada: o estore baixa e só ele gasta energia")
	pane.toggle()
	_check(pane.closed, "com o estore baixado a janela não se abre")
	blind.toggle()
	pane.toggle()
	_check(not pane.closed and not blind.closed and not Power.loads.has("blind_escritorio"), "levantar o estore e abrir a janela deixa o consumo do estore a zero")
	Power.loads.erase("camera")      # o monitor liga-se sozinho no início da noite: só contam os estores
	# O consumo é progressivo e não há disparo por excesso
	for r: String in building.window_panes:
		(building.window_panes[r] as WindowPane).toggle()
	for r: String in building.blinds:
		(building.blinds[r] as Blind).toggle()
	var n := Power.loads.size()
	_check(n == building.blinds.size() and not Power.is_tripped, "%d estores ligados ao mesmo tempo não disparam o quadro (%d)" % [building.blinds.size(), n])
	var raw := Power.total()
	_check(is_equal_approx(Power.rate(), raw * (1.0 + Config.POWER_PROGRESSIVE * (n - 1)) * Power.efficiency()), "consumo progressivo: %.2f efetivo para %.2f bruto" % [Power.rate(), raw])
	_check(Power.rate() > raw, "mais itens ligados, mais gasto por item")

## Polícia: afasta a Visita só enquanto está na rua, gasta bateria e tem tempo de espera.
func _police() -> void:
	await _begin(2, "visita")
	var pol: Police = m.police
	_check(not pol.call_police(), "sem ninguém lá fora não chama (nem gasta)")
	_check(Power.battery >= Config.BATTERY_MAX - 0.5, "e não gasta bateria quando não há ninguém")
	visita._cfg = Config.VISITA[2]
	visita._enter_street()
	_check(visita.visible and visita.state == Visita.State.ROAM, "a Visita anda na rua")
	_check(pol.call_police(), "chamar a polícia com a Visita na rua resulta")
	_check(Power.battery <= Config.BATTERY_MAX - Config.POLICE_COST + 0.5, "custou bateria (%.1f)" % Power.battery)
	_check(visita.state == Visita.State.RETREAT, "a Visita foge")
	var ok := await _until(func() -> bool: return visita.state == Visita.State.INACTIVE and not visita.visible, 60.0)
	_check(ok, "e desaparece da rua")
	_check(visita._inactive_left >= float(Config.VISITA[2]["cool"]) + Config.POLICE_PEACE - 3.0, "demora mais a voltar (%.0f s)" % visita._inactive_left)
	visita._enter_street()
	_check(not pol.call_police(), "em tempo de espera não volta a chamar")
	pol.cooldown = 0.0
	Power.manual_cut()
	_check(not pol.call_police(), "sem energia o telefone não funciona")
	Power.restore()
	# Já dentro de casa a polícia não serve
	visita._street_z = Visita.STREET_N
	visita._target_win = building.windows[0]
	visita.target_room = building.windows[0]["room"]
	visita._break_in()
	_check(not pol.call_police() and visita.state == Visita.State.ATTACK, "com a Visita já dentro a polícia não serve (só a lanterna)")

## A Visita só aparece na rua: dá a volta à casa e nunca entra sem quebrar a janela.
func _visita_loop() -> void:
	await _begin(2, "visita")
	var cfg: Dictionary = Config.VISITA[2].duplicate()
	cfg["aggro_rate"] = 0.0
	visita._cfg = cfg
	visita._enter_street()
	var seen := {"e": false, "w": false, "n": false, "s": false, "inside": 0}
	var t0 := sim
	while visita.state == Visita.State.ROAM and sim - t0 < 400.0:
		await get_tree().process_frame
		var p := visita.global_position
		seen["e"] = seen["e"] or p.x > 13.0
		seen["w"] = seen["w"] or p.x < -13.0
		seen["n"] = seen["n"] or p.z < -9.0
		seen["s"] = seen["s"] or p.z > 9.0
		if building.room_at(p) != "":
			seen["inside"] += 1
	_check(seen["e"] and seen["w"] and seen["n"] and seen["s"], "dá a volta à casa: leste, oeste, norte e sul")
	_check(seen["inside"] == 0, "durante a ronda nunca está dentro do edifício")
	_check(visita.state == Visita.State.INACTIVE and not visita.visible, "e vai-se embora no fim da volta")
	# Vai da rua do lado até à janela certa (contornando a casa)
	visita._cfg = Config.VISITA[2]
	visita._enter_street()
	visita.global_position = Vector3(14.0, -0.02, 6.0)
	visita._loop_i = 2
	visita._loop_dir = 1
	var win: Dictionary = {}
	for w: Dictionary in building.windows:
		if w["room"] == "escritorio":
			win = w
	visita._target_win = win
	visita.target_room = "escritorio"
	var n: Vector3 = win["normal"]
	var wp: Vector3 = win["pos"]
	visita._stand = Vector2(wp.x - n.x * 0.95, wp.z - n.z * 0.95)
	visita._street_z = Visita.STREET_N
	visita._wps.clear()
	var p0 := visita.pos2()
	var cx := 14.0
	visita._wps.append(Vector2(cx, visita._street_z))
	visita._wps.append(Vector2(visita._stand.x, visita._street_z))
	visita._set_state(Visita.State.APPROACH)
	var got := await _until(func() -> bool: return visita.state == Visita.State.WATCH, 120.0)
	_check(got and visita.target_room == "escritorio", "contorna a casa e chega à janela do escritório")

## A Visita, depois de entrar, foge pela janela por onde entrou se lhe apontarem a lanterna.
func _visita_flash() -> void:
	await _begin(2, "none")
	visita.set_process(true)
	var win: Dictionary = building.windows[0]
	var room: String = win["room"]
	var n: Vector3 = win["normal"]
	var p: Vector3 = win["pos"]
	visita._cfg = Config.VISITA[2]
	visita._target_win = win
	visita.target_room = room
	visita._street_z = Visita.STREET_N if n.z > 0.0 else Visita.STREET_S
	visita._break_in()
	_check(visita._inside and visita.state == Visita.State.ATTACK, "entra pela janela")
	player.teleport(Vector3(p.x, 0.05, p.z + n.z * 5.5), PI if n.z > 0.0 else 0.0)
	await _wait(0.1)
	var to := visita.global_position + Vector3(0, 1.6, 0) - player.camera.global_position
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	player.flashlight.visible = true
	var ok := await _until(func() -> bool: return visita.state == Visita.State.RETREAT, 6.0)
	_check(ok, "com a lanterna apontada, recua")
	var gone := await _until(func() -> bool: return visita.state == Visita.State.INACTIVE and not visita.visible, 20.0)
	_check(gone and Game.night_active, "desaparece depois de sair pela janela")

## Tutorial: sem relógio nem monstros até acabar.
func _tutorial() -> void:
	Game.tutorial_done = false
	await _begin(1, "arch")
	_check(Game.tutorial_active, "a noite 1 de um jogo novo começa em modo tutorial")
	var t0 := Game.night_time
	await _wait(2.0)
	_check(is_equal_approx(Game.night_time, t0), "o relógio não anda durante o tutorial")
	await _wait(4.0)
	_check(not archivist.visible and archivist.state == Archivist.State.INACTIVE, "o Arquivista não aparece durante o tutorial")
	m.tutorial._finish()
	await _wait(1.0)
	_check(not Game.tutorial_active and Game.tutorial_done and Game.night_time > 0.0, "ao acabar, o relógio anda")
	Game.tutorial_done = true

func _save() -> void:
	await _begin(1, "none")
	SaveGame.enabled = true
	SaveGame.path = "user://teste_save.json"
	SaveGame.erase()
	_check(not SaveGame.exists(), "sem gravação no início")
	Game.night = 3
	Economy.money = 777
	Game.upgrades = {"cam_rececao": 1, "cam_corredor": 1, "cam_copa": 1, "generator": 2}
	SaveGame.save()
	_check(SaveGame.exists(), "ficheiro de gravação criado")
	Game.night = 1
	Economy.money = 0
	Game.upgrades = {"cam_rececao": 1, "cam_corredor": 1}
	var ok := SaveGame.load_into_game()
	_check(ok, "gravação carregada")
	_check(Game.night == 3, "noite recuperada (%d)" % Game.night)
	_check(Economy.money == 777, "dinheiro recuperado (%d)" % Economy.money)
	_check(Game.has_upgrade("cam_copa") and Game.upgrade_level("generator") == 2, "upgrades recuperados")
	# Apagar um ficheiro estragado não deve rebentar
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("isto nao e json")
	f.close()
	_check(not SaveGame.load_into_game(), "gravação estragada é ignorada sem erro")
	SaveGame.erase()
	SaveGame.enabled = false

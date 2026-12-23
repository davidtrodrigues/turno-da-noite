class_name FinalTest
extends TestBase
## Fase 7: jogo completo (menu -> fim da noite 5), bots de equilíbrio e medição de fps.
## Uso: --finaltest=full | bot:<noite>:<defend|idle> | fps

var m: Node
var building: Building
var sim: float = 0.0
var _won: Array = [null]

func _process(delta: float) -> void:
	sim += delta

func run(mode: String, main_node: Node) -> void:
	m = main_node
	player = m.player
	building = m.building
	Game.night_ended.connect(func(w: bool) -> void: _won[0] = w)
	print("# finaltest ", mode)
	var parts := mode.split(":")
	match parts[0]:
		"full":
			Engine.time_scale = 4.0
			await _full()
		"bot":
			Engine.time_scale = 6.0
			await _bot(int(parts[1]), parts[2] == "defend", float(parts[3]) if parts.size() > 3 else 1.0)
		"fps":
			await _fps()
	Engine.time_scale = 1.0
	print("FINALTEST ", mode, " ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

func _until(cond: Callable, limit: float) -> bool:
	var t0 := sim
	while not cond.call() and sim - t0 < limit:
		await get_tree().process_frame
	return cond.call()

# ---------------------------------------------------------------- jogo completo
func _full() -> void:
	SaveGame.enabled = true
	SaveGame.path = "user://teste_final.json"
	SaveGame.erase()
	Game.night_active = false
	m._show_main_menu()
	await _wait(0.2)
	_check(m.main_menu != null, "arranca no menu principal")
	m.main_menu.new_game_pressed.emit()
	await _wait(0.3)
	_check(Game.tutorial_active, "um jogo novo começa pelo tutorial (sem monstros)")
	m.tutorial._finish()
	for n in range(1, Config.NIGHTS + 1):
		_check(Game.night == n and Game.night_active, "noite %d a decorrer" % n)
		m.archivist.set_process(false)
		m.visita.set_process(false)
		m.inquilino.set_process(false)
		Economy.money += 700
		Economy.night_earned += 700
		Game.night_time = Config.NIGHT_REAL_SECONDS - 1.0
		var ok := await _until(func() -> bool: return m.summary != null and is_instance_valid(m.summary), 10.0)
		_check(ok, "chegou às 06:00 da noite %d e apareceu o resumo" % n)
		var saved := FileAccess.get_file_as_string(SaveGame.path)
		var want := mini(n + 1, Config.NIGHTS)
		_check(saved.contains("\"night\":%d" % want), "gravado: próxima noite %d" % want)
		if n == 2:
			# Fechar e reabrir o jogo: continua na noite 3 com o dinheiro e os upgrades
			var money_now := Economy.money
			Game.night = 1
			Economy.money = 0
			_check(SaveGame.load_into_game(), "Continuar lê a gravação")
			_check(Game.night == 3 and Economy.money == money_now, "Continuar volta à noite 3 com %d €" % money_now)
			Game.night = 2
		if n < Config.NIGHTS:
			m.summary.shop_pressed.emit()
			await _wait(0.2)
			var before := Economy.money
			var up := "lanterna" if n == 1 else ("generator" if n == 2 else "")
			if up != "":
				_check(m.shop.buy(up), "encomendou %s entre noites" % up)
				_check(Economy.money < before, "dinheiro desceu")
				_check(Game.orders.has(up), "ficou como encomenda por chegar")
				# Chega na noite seguinte: entrega certa, aberta à mão
				m.extras._arrive({"kind": "order", "ordered": up, "label": up, "bomb": false})
				m.extras._on_pickup(null)
				m.extras._on_open(null)
			m.shop.close_shop()
			await _wait(0.2)
		m.summary.continue_pressed.emit()
		await _wait(0.4)
	var final_found := false
	for c in m.get_children():
		if c is FinalScreen:
			final_found = true
	_check(final_found, "ecrã final depois da noite 5")
	_check(not SaveGame.exists(), "gravação apagada no fim do jogo")
	_check(Game.upgrade_level("lanterna") == 1 and Game.upgrade_level("generator") == 1, "upgrades comprados mantiveram-se até ao fim")
	SaveGame.enabled = false

# ---------------------------------------------------------------- bots de equilíbrio
var _ev := {"arq": 0, "visita": 0, "inq": 0, "trips": 0, "retreats": 0, "giveups": 0, "blocked": 0}

func _reaction(extra: float, skill: float) -> float:
	return (randf_range(1.0, 2.2) + extra) / skill

func _bot(n: int, defend: bool, skill: float) -> void:
	Economy.money = 0
	Game.night = n
	Game.upgrades = {"cam_rececao": 1, "cam_corredor": 1}
	Game.start_night(n)
	player.teleport(Vector3(-8.6, 0.05, -4.5), PI * 0.5)
	await _wait(0.2)
	var arch: Archivist = m.archivist
	var vis: Visita = m.visita
	var inq: Inquilino = m.inquilino
	var door: Door = building.doors["escritorio"]
	Power.tripped.connect(func() -> void: _ev["trips"] += 1)
	arch.telegraph_started.connect(func() -> void:
		_ev["arq"] += 1
		if defend:
			await get_tree().create_timer(_reaction(0.6, skill)).timeout
			if not door.closed and Game.night_active:
				door.toggle())
	arch.retreated.connect(func() -> void:
		_ev["retreats"] += 1
		if defend:
			await get_tree().create_timer(1.5).timeout
			if door.closed:
				door.toggle())
	vis.at_window.connect(func(r: String) -> void:
		_ev["visita"] += 1
		if defend:
			var dist := {"escritorio": 1.0, "rececao": 12.0, "copa": 16.0}.get(r, 10.0) as float
			await get_tree().create_timer(_reaction(dist / 5.0, skill)).timeout
			var b: Blind = building.blinds[r]
			var w: WindowPane = building.window_panes[r]
			if Game.night_active:
				if not w.closed:
					w.toggle()          # a janela primeiro...
				if not b.closed:
					b.toggle())         # ...e depois o estore
	vis.gave_up.connect(func() -> void:
		_ev["giveups"] += 1
		if defend:
			await get_tree().create_timer(2.0).timeout
			for b: Blind in building.blinds.values():
				if b.closed:
					b.toggle()
			for w: WindowPane in building.window_panes.values():
				if w.closed:
					w.toggle())      # arejar outra vez (o calor sobe)
	inq.warning_started.connect(func(r: String) -> void:
		_ev["inq"] += 1
		if defend:
			await get_tree().create_timer(_reaction(0.5, skill)).timeout
			var g: Grille = building.grilles[r]
			if not g.closed and Game.night_active:
				g.toggle())
	inq.blocked.connect(func(_r: String) -> void:
		_ev["blocked"] += 1
		if defend:
			await get_tree().create_timer(2.0).timeout
			for g: Grille in building.grilles.values():
				if g.closed:
					g.toggle())
	_desk_bot()
	_power_bot()
	var ok := await _until(func() -> bool: return _won[0] != null, 700.0)
	var res := "VENCEU" if _won[0] == true else ("PERDEU para %s aos %s" % [Game.last_cause, Game.clock_string()])
	print("BOT noite=%d modo=%s: %s | ganho=%d docs ok=%d mal=%d | cercos: arq=%d visita=%d inq=%d | recuos=%d desistencias=%d bloqueios=%d | quadro=%d" % [
		n, "defesa" if defend else "parado", res, Economy.night_earned, Economy.docs_ok, Economy.docs_bad,
		_ev["arq"], _ev["visita"], _ev["inq"], _ev["retreats"], _ev["giveups"], _ev["blocked"], _ev["trips"]])
	_check(ok, "a noite acabou")

## Gere a bateria: quando está baixa e nenhum monstro anda lá dentro, corta a energia a carregar e volta a ligar.
func _power_bot() -> void:
	var alert := 0.0
	while Game.night_active:
		await get_tree().create_timer(0.5).timeout
		var threat: bool = m.archivist.state in [Archivist.State.APPROACH, Archivist.State.ATTACK] or m.visita.state in [Visita.State.WATCH, Visita.State.ATTACK] or m.inquilino.state != Inquilino.State.INACTIVE
		if not Power.is_tripped and Power.battery < 35.0 and not threat and not m.archivist.visible:
			Power.manual_cut()
			alert = 0.0
		elif Power.is_tripped:
			# Às escuras: volta a ligar quando há bateria, ou à pressa se algo se aproxima (leva tempo a chegar ao quadro)
			alert = alert + 0.5 if threat else 0.0
			if Power.battery >= 70.0 or alert >= 5.0:
				Power.restore()

## Trabalha a secretária sem parar (o teto de ganho de um jogador que só trabalha).
func _desk_bot() -> void:
	var desk: DeskWork = m.desk
	while Game.night_active:
		if not desk.busy:
			match desk.state:
				DeskWork.State.NONE:
					desk._on_pick(null)
					await get_tree().create_timer(0.6).timeout
				DeskWork.State.HAS_DOC:
					desk._on_stamp(null)
					await get_tree().create_timer(1.5).timeout
				DeskWork.State.STAMPED:
					await get_tree().create_timer(desk.sign_time).timeout
					desk._on_sign(null)
				DeskWork.State.SIGNED:
					if desk.doc_type == "contrato":
						desk._on_file(null, desk.doc_type)
						await get_tree().create_timer(0.7).timeout
					else:
						# Fatura/relatório: sai da secretária e demora a ir e voltar (Receção ou Arquivo)
						var t := desk.doc_type
						desk._on_take(null)
						await get_tree().create_timer(10.0 if t == "fatura" else 12.0).timeout
						desk._on_deliver(null, t)
		await get_tree().process_frame

# ---------------------------------------------------------------- fps
func _fps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("GPU: ", RenderingServer.get_video_adapter_name(), " | ", DisplayServer.window_get_size())
	for id: String in Config.SHOP:
		for i in int(Config.SHOP[id]["max"]):
			Game.add_upgrade(id)
	Game.start_night(5)
	m.archivist.set_process(false)
	m.visita.set_process(false)
	m.inquilino.set_process(false)
	# Cena pesada: criaturas visíveis, monitor ligado, lanterna acesa
	m.visita.global_position = Vector3(-6.5, -0.02, -8.95)
	m.visita.visible = true
	m.archivist.global_position = Vector3(-2.0, 0.0, 0.0)
	m.archivist.visible = true
	m.cctv.set_index(2)
	player.flashlight.visible = true
	var stops := [[Vector3(-8.0, 0.05, -4.5), 0.0], [Vector3(-9.0, 0.05, 0.0), -PI * 0.5], [Vector3(-2.0, 0.05, 3.0), PI], [Vector3(6.0, 0.05, -3.0), -PI * 0.5]]
	var samples: Array[float] = []
	var worst := 9999.0
	for s: Array in stops:
		player.teleport(s[0], s[1])
		await get_tree().create_timer(1.0).timeout
		for i in 20:
			await get_tree().create_timer(0.1).timeout
			var f := Performance.get_monitor(Performance.TIME_FPS)
			samples.append(f)
			worst = minf(worst, f)
	var avg := 0.0
	for f in samples:
		avg += f
	avg /= samples.size()
	print("FPS médio=%.0f  pior=%.0f  (amostras=%d)" % [avg, worst, samples.size()])
	_check(avg >= 60.0, "média de fps >= 60 (%.0f)" % avg)

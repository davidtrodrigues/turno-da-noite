class_name UiTest
extends TestBase
## Testes da fase 6: sons, menus, pausa, opções, tutorial.
## Uso: godot --headless --fixed-fps 60 --path . -- --uitest

var m: Node

func _real_wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout

func run(main_node: Node) -> void:
	m = main_node
	player = m.player
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("# uitest")
	await _sound()
	await _menu_flow()
	await _mouse_look()
	await _pause()
	await _settings()
	await _tutorial()
	print("UITEST ", "PASSOU" if failures == 0 else "FALHOU (%d)" % failures)
	get_tree().quit(failures)

func _sound() -> void:
	var need := ["passo0", "passo_pesado", "carimbo", "papel", "porta_abrir", "porta_fechar", "estore", "grelha",
		"estatica", "quadro_desarme", "quadro_liga", "zumbido", "chuva", "arquivista_rosnar", "arquivista_bater",
		"visita_janela", "visita_bater", "visita_vidro", "inquilino_arrasto", "inquilino_arranhar",
		"inquilino_sair", "inquilino_bater", "alarme_janela", "captura", "clique", "vitoria"]
	var missing: Array = []
	for n: String in need:
		if not Sound.streams.has(n):
			missing.append(n)
	_check(missing.is_empty(), "todos os %d sons existem %s" % [need.size(), str(missing)])
	var empty: Array = []
	var peak_zero: Array = []
	for n: String in Sound.streams:
		var w: AudioStreamWAV = Sound.streams[n]
		if w.data.size() < 200:
			empty.append(n)
			continue
		var mx := 0
		for i in range(0, w.data.size() - 1, 2):
			mx = maxi(mx, absi(w.data.decode_s16(i)))
		if mx < 500:
			peak_zero.append(n)
	_check(empty.is_empty(), "nenhum som vazio %s" % str(empty))
	_check(peak_zero.is_empty(), "nenhum som mudo %s" % str(peak_zero))
	_check((Sound.streams["zumbido"] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "ambiente e chuva em laço")
	# Toca tudo uma vez: não pode dar erro
	for kind: String in ["arquivista_passo", "arquivista_rosnar", "visita_janela", "inquilino_arranhar", "alarme_janela"]:
		Game.creature_sound.emit(kind, Vector3(0, 1, 0))
	Sound.step(Vector3.ZERO, 1.0)
	await _wait(0.3)
	_check(true, "tocar sons de criaturas e passos sem erros")
	# Abafar ao escutar
	var db_before := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
	Sound.set_listening(true)
	await _wait(0.8)
	var db_listen := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
	var duct_listen := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Duct"))
	Sound.set_listening(false)
	await _wait(0.8)
	_check(db_listen < db_before - 8.0, "escutar abafa o resto (%.1f -> %.1f dB)" % [db_before, db_listen])
	_check(duct_listen > 0.0, "escutar amplifica a conduta (%.1f dB)" % duct_listen)
	# Reverb muda com a divisão
	player.teleport(Vector3(-8.6, 0.05, -4.5), 0.0)
	await _wait(0.2)
	var r_office: float = Sound._reverb.room_size
	player.teleport(Vector3(8.0, 0.05, 3.5), 0.0)
	await _wait(0.2)
	var r_wc: float = Sound._reverb.room_size
	_check(r_wc > r_office, "reverb maior na casa de banho que no escritório (%.2f > %.2f)" % [r_wc, r_office])

func _menu_flow() -> void:
	Game.night_active = false
	m._show_main_menu()
	await _wait(0.2)
	_check(m.main_menu != null and player.input_locked, "menu principal aberto com o jogador bloqueado")
	_check(not Game.night_active, "a noite não corre com o menu aberto")
	m.main_menu.new_game_pressed.emit()
	await _wait(0.3)
	_check(m.main_menu == null and Game.night_active, "Novo jogo começa a noite")
	_check(Game.night == 1 and Economy.money == 0, "Novo jogo põe a noite 1 e 0 €")
	_check(not player.input_locked, "jogador desbloqueado depois do menu")

## O rato tem de mexer a câmara com a mira (Control no centro) e o HUD no sítio.
func _mouse_look() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _wait(0.1)
	player.input_locked = false
	var y0 := player.yaw
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(640, 360)
	ev.global_position = ev.position
	ev.relative = Vector2(80, 0)
	Input.parse_input_event(ev)
	await _wait(0.2)
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "rato preso à janela")
	_check(absf(player.yaw - y0) > 0.05, "mexer o rato roda a câmara (%.3f rad)" % (player.yaw - y0))

func _pause() -> void:
	Game.tutorial_active = false      # com o tutorial o relógio nem anda
	var t0 := Game.night_time
	m._pause()
	await _real_wait(0.5)
	var t1 := Game.night_time
	_check(get_tree().paused, "pausa pára a árvore")
	_check(absf(t1 - t0) < 0.05, "o relógio da noite pára na pausa (%.2f s)" % (t1 - t0))
	_check(m.pause_menu != null and is_instance_valid(m.pause_menu), "menu de pausa aberto")
	m._resume()
	await _real_wait(0.5)
	_check(not get_tree().paused and Game.night_time > t1, "continuar retoma o relógio")

func _settings() -> void:
	SaveGame.enabled = true
	SaveGame.settings_path = "user://teste_opcoes.json"
	Sound.master_volume = 0.4
	Game.mouse_sens = 1.7
	Game.brightness = 1.3
	SaveGame.save_settings()
	Sound.master_volume = 0.8
	Game.mouse_sens = 1.0
	Game.brightness = 1.0
	SaveGame.load_settings()
	_check(is_equal_approx(Sound.master_volume, 0.4) and is_equal_approx(Game.mouse_sens, 1.7) and is_equal_approx(Game.brightness, 1.3),
		"opções gravadas e recarregadas")
	m._apply_settings()
	_check(is_equal_approx(m.env.adjustment_brightness, 1.3), "brilho aplicado ao ambiente")
	var master_db := AudioServer.get_bus_volume_db(0)
	_check(absf(master_db - linear_to_db(0.4)) < 0.1, "volume aplicado ao Master (%.1f dB)" % master_db)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.settings_path))
	SaveGame.enabled = false
	Sound.master_volume = 0.8
	Game.mouse_sens = 1.0
	Game.brightness = 1.0
	m._apply_settings()

func _tutorial() -> void:
	Game.tutorial_done = false
	Game.start_night(1)
	m.archivist.set_process(false)
	await _wait(0.2)
	var tut: Tutorial = m.tutorial
	_check(tut.active and tut._step == 0, "tutorial ativo na noite 1")
	player.teleport(Vector3(-5.0, 0.05, -4.5), 0.0)
	await _wait(0.2)
	_check(tut._step == 1, "dica 1 passa ao andar")
	m.desk.state = DeskWork.State.HAS_DOC
	await _wait(0.2)
	_check(tut._step == 2, "dica passa ao pegar no documento")
	m.desk.state = DeskWork.State.STAMPED
	await _wait(0.2)
	m.desk.state = DeskWork.State.SIGNED
	await _wait(0.2)
	Economy.docs_ok = 1
	await _wait(0.2)
	_check(tut._step == 5, "dicas seguem o trabalho de documentos (passo %d)" % tut._step)
	m.cctv.set_index(2)
	await _wait(0.2)
	_check(tut._step == 6, "dica passa ao mudar de câmara")
	m.building.doors["escritorio"].toggle()
	await _wait(0.2)
	_check(tut._step == 7, "dica passa ao fechar a porta")
	m.building.window_panes["escritorio"].toggle()
	await _wait(0.2)
	_check(tut._step == 8, "dica passa ao fechar uma janela")
	Power.manual_cut()
	await _wait(0.2)
	_check(tut._step == 9, "dica passa ao cortar a energia")
	Power.restore()
	m.building.window_panes["escritorio"]._set_closed(false, true)
	var banner := [""]
	Game.banner.connect(func(t: String, _s: float) -> void: banner[0] = t)
	_check(Game.clock_string() == "00:00", "durante o tutorial o relógio está parado nas 00:00")
	tut._step = 99
	await _wait(0.2)
	_check(not Game.tutorial_active and Game.tutorial_done, "o tutorial acaba e liberta o jogo")
	_check(banner[0].begins_with("TUTORIAL TERMINADO"), "aparece o aviso de fim do tutorial")
	_check(Game.night_time < 1.0, "o cronómetro só começa a contar depois do tutorial")
	# Relógios de parede sincronizados
	Game.night_time = Config.NIGHT_REAL_SECONDS * 0.25     # 01:30
	await _wait(0.3)
	var ck: WallClocks = m.clocks
	_check(ck._office_time.text == "01:30" and ck._recep_time.text == "01:30", "os relógios digitais do escritório e da receção marcam 01:30")
	_check(ck._office_left.text.contains("4:30") and ck._recep_left.text.contains("4:30"), "e mostram o que falta para o fim (4:30)")
	_check(absf(ck._min_hand.rotation.z + PI) < 0.05 and absf(ck._hour_hand.rotation.z + TAU * 90.0 / 720.0) < 0.05, "o relógio de ponteiros da copa também (ponteiros certos)")
	_check(ck._office_time.get_parent() == ck and ck._recep_time.position.z > 1.0 and ck._office_time.position.x < -10.0, "estão em divisões diferentes (escritório e receção)")
	Game.start_night(2)
	await _wait(0.2)
	_check(not tut.active, "sem tutorial a partir da noite 2")
	m.building.doors["escritorio"]._set_closed(false, true)

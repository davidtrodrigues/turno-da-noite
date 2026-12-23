extends Node3D
## Cena principal: monta o edifício, o jogador, o ambiente e o HUD.
## Modo de capturas para verificação: godot --path . -- --shots=<pasta>

var building: Building
var player: Player
var hud: Hud
var desk: DeskWork
var extras: RoomExtras
var summary: NightSummary
var defeat: DefeatScreen
var archivist: Archivist
var visita: Visita
var inquilino: Inquilino
var visuals: UpgradeVisuals
var shop: ShopScreen
var tutorial: Tutorial
var main_menu: MainMenu
var pause_menu: PauseMenu
var options: OptionsPanel
var cctv: CctvSystem
var breaker: Breaker
var clocks: WallClocks
var police: Police
var env: Environment
var _clock_text: String = ""
var _shadow_room: String = "?"

## Apagão: luzes fora e ambiente quase negro.
func _on_blackout() -> void:
	building.set_lights(false)
	create_tween().tween_property(env, "ambient_light_energy", 0.1, 0.4)

## Energia de volta: as luzes acendem a falhar.
func _on_power_back() -> void:
	building.set_lights(true)
	create_tween().tween_property(env, "ambient_light_energy", 0.35, 1.0)

func _process(_delta: float) -> void:
	_update_listen_hint()
	_update_light_shadows()

## Desempenho: só as luzes da divisão onde o jogador está projetam sombras (as outras ficam sem).
func _update_light_shadows() -> void:
	var room := building.room_at(player.global_position)
	if room == _shadow_room:
		return
	_shadow_room = room
	for n: String in building.room_lights:
		for l: RoomLight in building.room_lights[n]:
			l.shadow_enabled = n == room

## Escuta na grelha: texto provisório até o som direcional existir (fase 6).
func _update_listen_hint() -> void:
	if player.listening == null:
		return
	var g := player.listening.get_parent() as Grille
	if g == null:
		return
	var d := inquilino.section_distance(g.grille_id)
	var txt := "Silêncio..."
	if d == 0:
		txt = "Algo arrasta-se mesmo aqui!"
	elif d == 1:
		txt = "Um arrastar, ao longe..."
	hud.listen_label.text = txt

## Aplica as opções (brilho, volume). A sensibilidade é lida pelo jogador.
func _apply_settings() -> void:
	env.adjustment_enabled = true
	env.adjustment_brightness = Game.brightness
	Sound.apply_master()

# ---------------------------------------------------------------- menus
func _show_main_menu() -> void:
	Game.night_active = false       # o Game é um autoload: sobrevive ao recarregar a cena
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main_menu = MainMenu.new()
	add_child(main_menu)
	main_menu.continue_pressed.connect(func() -> void:
		SaveGame.load_into_game()
		_begin_game())
	main_menu.new_game_pressed.connect(func() -> void:
		SaveGame.erase()
		Game.night = 1
		Economy.money = 0
		Game.upgrades = {"cam_rececao": 1, "cam_corredor": 1}
		Game.orders = []
		Game.stock = {}
		Game.cam_place = {}
		Game.tutorial_done = false       # o jogo novo começa pelo tutorial, sem monstros
		_begin_game())
	main_menu.options_pressed.connect(_open_options)
	main_menu.quit_pressed.connect(func() -> void: get_tree().quit())

func _open_options() -> void:
	if options != null and is_instance_valid(options):
		return
	options = OptionsPanel.new()
	add_child(options)
	options.changed.connect(_apply_settings)

func _begin_game() -> void:
	if main_menu != null:
		main_menu.queue_free()
		main_menu = null
	Game.upgrades_changed.emit()
	player.input_locked = false
	player.teleport(building.spawn_point, PI * 0.5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.start_night(Game.night)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and Game.night_active and not player.input_locked \
			and (pause_menu == null or not is_instance_valid(pause_menu)):
		_pause()

func _pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resume_pressed.connect(_resume)
	pause_menu.options_pressed.connect(_open_options)
	pause_menu.menu_pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())

func _resume() -> void:
	if pause_menu != null and is_instance_valid(pause_menu):
		pause_menu.queue_free()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Fim do jogo: ecrã final; apaga a gravação (o próximo jogo é novo).
func _show_final() -> void:
	SaveGame.erase()
	Sound.play_ui("vitoria")
	var fs := FinalScreen.new()
	add_child(fs)
	fs.show_final(Economy.money)
	fs.menu_pressed.connect(func() -> void: get_tree().reload_current_scene())

## Abre a loja (do computador ou do resumo). Não pausa a noite; o jogador fica parado a olhar para o ecrã.
func open_shop() -> void:
	if shop != null and is_instance_valid(shop):
		return
	shop = ShopScreen.new()
	add_child(shop)
	var was_locked := player.input_locked
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	shop.closed.connect(func() -> void:
		player.input_locked = was_locked
		if not was_locked:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)

## Captura: o jogador vira-se para a criatura, a câmara treme, e depois aparece o ecrã de derrota.
func _on_caught() -> void:
	Sound.play_ui("captura")
	player.input_locked = true
	player.hidden = false
	player.look_at_point(Game.last_cause_pos + Vector3(0, 2.0, 0), 0.25)
	var flash := ColorRect.new()
	flash.color = Color(0.6, 0.0, 0.0, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash)
	var tw := create_tween()
	tw.tween_property(player.camera, "fov", 100.0, 0.25)
	tw.tween_property(flash, "color:a", 0.55, 0.15)
	for i in 8:
		tw.tween_property(player.camera, "position", Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), 0), 0.05)
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void:
		flash.queue_free()
		player.camera.position = Vector3.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		defeat = DefeatScreen.new()
		add_child(defeat)
		defeat.show_defeat(Game.night, Game.last_cause)
		defeat.retry_pressed.connect(_on_retry))

func _on_retry() -> void:
	defeat.queue_free()
	player.input_locked = false
	player.hidden = false
	player.camera.fov = 75.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.teleport(building.spawn_point, PI * 0.5)
	Game.retry_night()

func _on_night_ended(won: bool) -> void:
	if not won:
		_on_caught()
		return
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Grava já: se fechar o jogo aqui, volta ao início da noite seguinte com o dinheiro ganho
	SaveGame.save(mini(Game.night + 1, Config.NIGHTS))
	summary = NightSummary.new()
	add_child(summary)
	summary.show_summary(Game.night, Game.night >= Config.NIGHTS)
	summary.continue_pressed.connect(_on_summary_continue)
	summary.shop_pressed.connect(open_shop)

func _on_summary_continue() -> void:
	summary.queue_free()
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.night < Config.NIGHTS:
		player.teleport(building.spawn_point, PI * 0.5)
		Game.start_night(Game.night + 1)
		SaveGame.save()
	else:
		_show_final()

func _ready() -> void:
	building = Building.new()
	building.name = "Edificio"
	add_child(building)
	_setup_environment()
	_setup_look()
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	player.teleport(building.spawn_point, PI * 0.5)
	hud = Hud.new()
	add_child(hud)
	player.prompt_changed.connect(hud.set_prompt)
	player.hold_changed.connect(hud.set_hold)
	desk = DeskWork.new()
	desk.name = "Secretaria"
	desk.building = building
	add_child(desk)
	player.hold_changed.connect(desk.on_hold)
	extras = RoomExtras.new()
	extras.name = "Extras"
	extras.building = building
	add_child(extras)
	player.listen_changed.connect(hud.set_listening)
	clocks = WallClocks.new()
	clocks.building = building
	add_child(clocks)
	cctv = CctvSystem.new()
	cctv.name = "Cctv"
	cctv.building = building
	add_child(cctv)
	breaker = Breaker.new()
	breaker.name = "Quadro"
	breaker.building = building
	add_child(breaker)
	archivist = Archivist.new()
	archivist.building = building
	archivist.player = player
	add_child(archivist)
	visita = Visita.new()
	visita.building = building
	visita.player = player
	add_child(visita)
	police = Police.new()
	police.building = building
	police.visita = visita
	add_child(police)
	inquilino = Inquilino.new()
	inquilino.building = building
	inquilino.player = player
	add_child(inquilino)
	visuals = UpgradeVisuals.new()
	visuals.building = building
	visuals.player = player
	visuals.inquilino = inquilino
	visuals.visita = visita
	add_child(visuals)
	building.shop_it.interacted.connect(func(_p: Node) -> void: open_shop())
	Power.tripped.connect(_on_blackout)
	Power.restored.connect(_on_power_back)
	Game.night_ended.connect(_on_night_ended)
	Sound.player = player
	Sound.building = building
	player.listen_changed.connect(Sound.set_listening)
	tutorial = Tutorial.new()
	tutorial.player = player
	tutorial.desk = desk
	tutorial.cctv = cctv
	tutorial.building = building
	add_child(tutorial)
	# Testes e capturas nunca tocam na gravação do jogador e começam logo a noite
	if OS.get_cmdline_user_args().size() > 0:
		SaveGame.enabled = false
		_apply_settings()
		Game.start_night(Game.night)
	else:
		SaveGame.load_settings()
		_apply_settings()
		_show_main_menu()
	for a in OS.get_cmdline_user_args():
		if a == "--exportaudio":
			var n := SoundGen.export_all(ProjectSettings.globalize_path("res://audio"))
			print("sons exportados: ", n)
			get_tree().quit()
		elif a.begins_with("--shots="):
			_run_shots(a.substr(8))
		elif a.begins_with("--archtest="):
			var at := ArchTest.new()
			add_child(at)
			at.run(a.substr(11), player, archivist, building)
		elif a.begins_with("--finaltest="):
			var ft := FinalTest.new()
			add_child(ft)
			ft.run(a.substr(12), self)
		elif a == "--uitest":
			var ut := UiTest.new()
			add_child(ut)
			ut.run(self)
		elif a.begins_with("--creaturetest="):
			var ct := CreatureTest.new()
			add_child(ct)
			ct.run(a.substr(15), self)
		elif a == "--systest":
			var st := SysTest.new()
			add_child(st)
			st.run(player, cctv, building)
		elif a == "--desktest":
			var dt := DeskTest.new()
			add_child(dt)
			dt.run(player, desk, extras)
		elif a == "--walktest":
			var wt := WalkTest.new()
			add_child(wt)
			wt.run(player)

## Aspeto: grão e vinheta por cima do 3D, e chuva lá fora (vê-se pelas janelas).
func _setup_look() -> void:
	var film_layer := CanvasLayer.new()
	film_layer.layer = 5
	add_child(film_layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/film.gdshader") as Shader
	r.material = sm
	film_layer.add_child(r)
	# Chuva dos dois lados do edifício
	for z: float in [-11.5, 11.5]:
		var p := CPUParticles3D.new()
		p.name = "Chuva"
		p.amount = 450
		p.lifetime = 0.7
		p.preprocess = 1.0
		p.position = Vector3(-2.0, 9.0, z)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(22.0, 0.1, 3.2)
		p.direction = Vector3(0.12, -1.0, 0.0)
		p.spread = 2.0
		p.initial_velocity_min = 16.0
		p.initial_velocity_max = 20.0
		p.gravity = Vector3.ZERO
		var drop := BoxMesh.new()
		drop.size = Vector3(0.012, 0.55, 0.012)
		drop.material = Mats.emissive(Color(0.55, 0.65, 0.8), 0.6)
		p.mesh = drop
		add_child(p)

func _setup_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.28, 0.4)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.01
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.045
	env.volumetric_fog_albedo = Color(0.7, 0.75, 0.85)
	env.volumetric_fog_length = 40.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

# ---------------------------------------------------------------- capturas de teste
## [nome, posição dos pés, ponto para onde olha]
const SHOT_POINTS := [
	["escritorio", Vector3(-3.5, 0, -2.3), Vector3(-9, 1.0, -5.5)],
	["escritorio_secretaria", Vector3(-8.9, 0, -4.5), Vector3(-10.1, 0.8, -4.7)],
	["documento_perto", Vector3(-9.3, 0, -4.5), Vector3(-9.8, 0.79, -4.5)],
	["escritorio_loja", Vector3(-7.5, 0, -4.0), Vector3(-3.7, 0.9, -3.2)],
	["corredor", Vector3(-10.0, 0, 0.0), Vector3(10, 1.5, 0)],
	["rececao", Vector3(-2.0, 0, 2.6), Vector3(-8, 1.0, 5.5)],
	["arquivo", Vector3(4.5, 0, -2.6), Vector3(-1, 1.2, -6)],
	["copa", Vector3(2.6, 0, 2.4), Vector3(2.0, 1.0, 6)],
	["wc", Vector3(6.0, 0, 2.4), Vector3(9.5, 1.0, 6)],
	["tecnica", Vector3(6.0, 0, -2.5), Vector3(10, 1.5, -5.5)],
	["exterior", Vector3(-1.0, 0, -13.0), Vector3(-7, 2.0, -8)],
]

func _run_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	player.input_locked = true
	# Deixa um documento carimbado na secretária para aparecer nas capturas
	await get_tree().create_timer(1.0).timeout
	desk._on_pick(null)
	await get_tree().create_timer(1.2).timeout
	desk._on_stamp(null)
	await get_tree().create_timer(2.0).timeout
	print("estado secretária: ", desk.state, " marca visível: ", desk.stamp_mark.visible)
	for s: Array in SHOT_POINTS:
		var d: Vector3 = (s[2] as Vector3) - ((s[1] as Vector3) + Vector3(0, 1.65, 0))
		player.teleport(s[1], atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		for i in 8:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [dir, s[0]])
		print("captura: ", s[0])
	await _extra_shots(dir)
	get_tree().quit()

func _shot(dir: String, nome: String, pos: Vector3, alvo: Vector3, espera: float = 0.6) -> void:
	var d: Vector3 = alvo - (pos + Vector3(0, 1.65, 0))
	player.teleport(pos, atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await get_tree().create_timer(espera).timeout
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nome])
	print("captura: ", nome)

func _pose_arch(pos: Vector3, face_to: Vector3, attack: bool, moving: bool) -> void:
	archivist.set_process(false)
	archivist.visible = true
	archivist.global_position = pos
	var d := face_to - pos
	archivist.rotation.y = atan2(-d.x, -d.z)
	archivist.state = Archivist.State.ATTACK if attack else Archivist.State.ROAM
	archivist._react = 0.0
	archivist._moving = moving
	archivist._phase = 1.2
	for i in 40:
		archivist._animate(0.05)

## Capturas do Arquivista e do ecrã de derrota.
func _arch_shots(dir: String) -> void:
	_pose_arch(Vector3(-1.0, 0, 0.0), Vector3(-9, 0, 0), false, true)
	await _shot(dir, "arquivista_corredor", Vector3(-9.0, 0, 0.0), Vector3(-1.0, 1.4, 0.0), 0.6)
	_pose_arch(Vector3(-7.0, 0, -0.4), Vector3(-7, 0, -1.5), false, false)
	archivist._telegraphing = true
	for i in 30:
		archivist._animate(0.05)
	await _shot(dir, "arquivista_porta", Vector3(-8.2, 0, -3.8), Vector3(-7.0, 1.3, -0.4), 0.6)
	_pose_arch(Vector3(-3.0, 0, 0.0), Vector3(-9, 0, 0), false, true)
	cctv.set_index(2)
	await _shot(dir, "arquivista_camera", Vector3(-9.75, 0, -4.5), Vector3(-10.26, 0.92, -4.5), 0.8)
	cctv.set_index(1)
	archivist._telegraphing = false
	_pose_arch(Vector3(-7.6, 0, -3.6), Vector3(-8.8, 0, -5.0), true, true)
	await _shot(dir, "arquivista_ataque", Vector3(-9.4, 0, -5.4), Vector3(-7.6, 1.5, -3.6), 0.6)
	Game.last_cause = "O Arquivista"
	Game.last_cause_pos = archivist.global_position
	_on_caught()
	await get_tree().create_timer(2.8).timeout
	get_viewport().get_texture().get_image().save_png("%s/derrota.png" % dir)
	print("captura: derrota")
	defeat.queue_free()
	player.input_locked = true
	player.camera.fov = 75.0
	archivist.visible = false

## Capturas dos menus (principal, opções, pausa, final).
func _menu_shots(dir: String) -> void:
	_show_main_menu()
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("%s/menu_principal.png" % dir)
	main_menu.queue_free()
	main_menu = null
	_open_options()
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("%s/menu_opcoes.png" % dir)
	options.queue_free()
	var fs := FinalScreen.new()
	add_child(fs)
	fs.show_final(Economy.money)
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("%s/ecra_final.png" % dir)
	fs.queue_free()
	print("captura: menus")
	Game.night_active = true
	player.input_locked = true

## Capturas da Visita, do Inquilino, da loja e dos upgrades físicos.
func _phase5_shots(dir: String) -> void:
	archivist.set_process(false)
	visita.set_process(false)
	inquilino.set_process(false)
	Economy.money = 650
	# Visita à janela do escritório, vista de dentro
	visita.visible = true
	visita.global_position = Vector3(-6.5, -0.02, -8.95)
	visita.rotation.y = PI
	visita.state = Visita.State.WATCH
	for i in 30:
		visita._animate(0.05)
	await _shot(dir, "visita_janela", Vector3(-6.5, 0, -4.6), Vector3(-6.5, 1.7, -8.0), 0.6)
	# ... e na câmara da receção/rua vista de fora
	await _shot(dir, "visita_fora", Vector3(-6.5, 0, -15.0), Vector3(-6.5, 1.5, -8.9), 0.6)
	visita.visible = false
	# Inquilino a sair da grelha da sala técnica
	var g: Grille = building.grilles["tecnica"]
	inquilino.global_position = Vector3(10.2, 0.0, -6.3)
	inquilino.rotation.y = atan2(1.0, 0.0)
	inquilino.visible = true
	inquilino.state = Inquilino.State.ATTACK
	for i in 30:
		inquilino._animate(0.05)
	await _shot(dir, "inquilino_ataque", Vector3(7.0, 0, -3.8), Vector3(10.2, 1.0, -6.3), 0.6)
	inquilino.visible = false
	# Upgrades físicos
	for id: String in ["cam_arquivo", "sensor", "alarme", "generator"]:
		if not Game.has_upgrade(id):
			Game.add_upgrade(id)
	await get_tree().create_timer(0.3).timeout
	await _shot(dir, "upgrade_gerador", Vector3(5.8, 0, -4.2), Vector3(6.6, 0.6, -2.4), 0.6)
	# Loja
	open_shop()
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("%s/loja.png" % dir)
	print("captura: loja")
	shop.close_shop()
	player.input_locked = true

## Capturas da ronda de melhorias: portas de ferro, placas, encomendas, café, janela e loja com ícones.
func _phase8_shots(dir: String) -> void:
	Game.night_active = true
	player.input_locked = true
	building.doors["escritorio"]._set_closed(true, true)
	await _shot(dir, "porta_ferro_fechada", Vector3(-7.0, 0, -4.0), Vector3(-7.0, 1.2, -1.5), 0.7)
	building.doors["escritorio"]._set_closed(false, true)
	await _shot(dir, "porta_ferro_aberta", Vector3(-7.0, 0, -4.0), Vector3(-7.0, 1.2, -1.5), 0.7)
	await _shot(dir, "corredor_placas", Vector3(-9.5, 0, 0.0), Vector3(-3.0, 2.0, -1.5), 0.8)
	extras._arrive()
	await _shot(dir, "entrada_encomendas", Vector3(-7.5, 0, 4.4), Vector3(-10.5, 1.0, 3.15), 0.8)
	await _shot(dir, "mesa_encomendas", Vector3(-6.5, 0, -5.4), Vector3(-6.5, 0.9, -7.45), 0.8)
	await _shot(dir, "cafe_copa", Vector3(2.5, 0, 5.4), Vector3(3.6, 1.2, 7.55), 0.8)
	await _shot(dir, "tabuleiro_rececao", Vector3(-6.9, 0, 4.0), Vector3(-6.9, 1.1, 5.55), 0.8)
	building.window_panes["escritorio"]._set_closed(true, true)
	await _shot(dir, "janela_fechada", Vector3(-6.5, 0, -5.0), Vector3(-6.5, 1.5, -8.0), 0.8)
	building.window_panes["escritorio"]._set_closed(false, true)
	Economy.money = 650
	open_shop()
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("%s/loja_icones.png" % dir)
	shop.close_shop()
	player.input_locked = true
	cctv.set_index(1)
	await _shot(dir, "monitor_limpo", Vector3(-9.3, 0, -4.5), Vector3(-10.26, 0.92, -4.5))
	# Encomenda trocada, suporte de câmara com stock, calor e bateria
	Game.orders = ["cam_copa"]
	extras._arrive({"kind": "order", "ordered": "cam_copa", "label": "sensor", "bomb": true})
	await _shot(dir, "encomenda_trocada", Vector3(-9.0, 0, 3.15), Vector3(-10.35, 0.9, 3.15), 0.5)
	extras.waiting = false
	extras.parcel_node.visible = false
	Game.orders = []
	Game.heat = 85.0
	Power.battery = 28.0
	await _shot(dir, "calor_bateria", Vector3(-9.3, 0, -4.5), Vector3(-5.0, 1.2, -4.5), 0.6)
	Game.heat = Config.HEAT_START
	Power.battery = Config.BATTERY_MAX
	print("captura: fase 8")

## Capturas da ronda 3 de pedidos: relógios, telefone da polícia, janela do quadro, monitor grande, colocar câmara, aviso.
func _phase9_shots(dir: String) -> void:
	Game.night_active = true
	player.input_locked = true
	Game.night_time = Config.NIGHT_REAL_SECONDS * 0.25
	await _shot(dir, "relogio_escritorio", Vector3(-8.6, 0, -4.5), Vector3(-10.9, 2.3, -4.5), 0.5)
	await _shot(dir, "relogio_rececao", Vector3(-9.5, 0, 4.0), Vector3(-9.5, 2.3, 1.64), 0.5)
	await _shot(dir, "relogio_copa", Vector3(3.8, 0, 3.6), Vector3(3.8, 2.3, 1.66), 0.5)
	await _shot(dir, "telefone_policia", Vector3(-6.0, 0, -5.8), Vector3(-3.1, 1.4, -5.8), 0.5)
	await _shot(dir, "janela_quadro", Vector3(9.0, 0, -4.5), Vector3(9.0, 1.7, -8.0), 0.5)
	cctv.set_index(1)
	await _shot(dir, "monitor_grande", Vector3(-9.2, 0, -4.5), Vector3(-10.26, 1.08, -4.5), 0.5)
	Game.stock = {"cam_copa": 1}
	Game.holding_cam = "cam_copa"
	await _shot(dir, "colocar_camara", Vector3(3.0, 0, 0.9), Vector3(3.0, 2.2, -1.5), 0.6)
	Game.holding_cam = ""
	Game.stock = {}
	Game.banner.emit("TUTORIAL TERMINADO\nO relógio começa agora. Os monstros entram em jogo.", 8.0)
	await _shot(dir, "aviso_fim_tutorial", Vector3(-8.6, 0, -4.5), Vector3(-10.9, 1.5, -4.5), 0.6)
	print("captura: fase 9")

## Capturas dos sistemas da fase 3 (monitor, estore, porta, grelha, apagão).
func _extra_shots(dir: String) -> void:
	var desk_pos := Vector3(-9.3, 0, -4.5)
	var screen := Vector3(-10.26, 1.08, -4.5)
	cctv.set_index(2)
	await _shot(dir, "monitor_corredor", desk_pos, screen)
	cctv.set_index(1)
	await _shot(dir, "monitor_rececao", desk_pos, screen)
	await _shot(dir, "monitor_perto", Vector3(-9.75, 0, -4.5), screen)
	Game.add_upgrade("cam_arquivo")
	cctv.set_index(3)
	await _shot(dir, "monitor_arquivo_comprada", desk_pos, screen)
	building.blinds["escritorio"]._set_closed(true, true)
	await _shot(dir, "estore_fechado", Vector3(-6.5, 0, -5.0), Vector3(-6.5, 1.6, -8.0), 0.8)
	building.blinds["escritorio"]._set_closed(false, true)
	await _shot(dir, "estore_aberto", Vector3(-6.5, 0, -5.0), Vector3(-6.5, 1.6, -8.0), 0.8)
	building.doors["escritorio"]._set_closed(true, true)
	await _shot(dir, "porta_fechada", Vector3(-7.0, 0, -4.5), Vector3(-7.0, 1.1, -1.5), 0.8)
	building.doors["escritorio"]._set_closed(false, true)
	await _shot(dir, "grelha_escritorio", Vector3(-9.8, 0, -6.3), Vector3(-10.88, 2.2, -6.3), 0.8)
	await _shot(dir, "conduta_arquivo", Vector3(1.0, 0, -4.3), Vector3(4.88, 2.4, -6.3), 0.8)
	await _arch_shots(dir)
	await _phase5_shots(dir)
	await _menu_shots(dir)
	await _phase8_shots(dir)
	await _phase9_shots(dir)
	Power.trip()
	await _shot(dir, "apagao_escritorio", Vector3(-8.0, 0, -3.0), Vector3(-10.0, 0.9, -4.5), 1.2)
	await _shot(dir, "apagao_corredor", Vector3(-10.0, 0, 0.0), Vector3(10, 1.5, 0), 0.8)
	Power.restore()
	await get_tree().create_timer(0.5).timeout

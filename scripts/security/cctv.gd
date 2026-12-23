class_name CctvSystem
extends Node3D
## Monitor de câmaras: um único SubViewport e uma única Camera3D que salta entre as câmaras,
## por isso só a câmara selecionada é renderizada.
## Há 2 câmaras de origem (receção e corredor). As compradas chegam numa encomenda, vão para o inventário
## (Q para pegar numa) e o jogador coloca-as onde quiser (E numa parede ou no teto). E na câmara recolhe-a.
## Monitor: E no ecrã passa à seguinte; as teclas 1-9 saltam direto para a câmara; 0 desliga.

const BASE_FEEDS := [
	{"id": "cam_rececao", "nome": "RECEÇÃO", "pos": Vector3(-1.35, 2.7, 7.65), "look": Vector3(-8.0, 0.6, 3.2)},
	{"id": "cam_corredor", "nome": "CORREDOR", "pos": Vector3(10.7, 2.7, 0.0), "look": Vector3(-8.0, 1.0, 0.0)},
]
## Onde ficam por omissão as câmaras compradas se o jogador nunca as colocou (gravações antigas, testes).
const DEFAULT_SPOTS := {
	"cam_arquivo": {"pos": Vector3(-2.7, 2.7, -1.8), "look": Vector3(3.0, 0.6, -6.0)},
	"cam_copa": {"pos": Vector3(4.7, 2.7, 1.8), "look": Vector3(0.0, 0.8, 6.5)},
	"cam_wc": {"pos": Vector3(5.3, 2.7, 1.8), "look": Vector3(9.5, 0.8, 6.5)},
	"cam_tecnica": {"pos": Vector3(10.7, 2.7, -1.8), "look": Vector3(6.0, 1.0, -6.5)},
}
const SCREEN_POS := Vector3(-10.2575, 1.08, -4.5)
const SCREEN_SIZE := Vector2(0.86, 0.6)
const PLACE_REACH := 4.2
const MOUNT_HEIGHT := 2.55

var building: Building
var viewport: SubViewport
var cam: Camera3D
var screen_mat: ShaderMaterial
var label_cam: Label3D
var label_nosignal: Label3D
var label_list: Label3D
var index: int = 0               # 0 = desligado, 1..N = câmara
var mode: int = 0                # 0 desligado, 1 com sinal
var feeds: Array = []            # câmaras com sinal: {id, nome, pos, look}
var ghost: MeshInstance3D
var ghost_ok: bool = false
var _last_index: int = 1
var _models: Dictionary = {}     # id -> Node3D (câmara física no edifício)
var _clock_text: String = ""
var _player: Player

func _ready() -> void:
	# Viewport pequeno (retro e barato)
	viewport = SubViewport.new()
	viewport.size = Vector2i(320, 240)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.audio_listener_enable_3d = false
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	cam = Camera3D.new()
	cam.fov = 85.0
	cam.near = 0.1
	cam.cull_mask = 0xFFFFD      # tudo menos a camada 2 (modelos das câmaras)
	# Ambiente próprio: mais claro e sem nevoeiro volumétrico (legível e mais barato)
	var cam_env := Environment.new()
	cam_env.background_mode = Environment.BG_COLOR
	cam_env.background_color = Color(0.02, 0.02, 0.03)
	cam_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam_env.ambient_light_color = Color(0.8, 0.85, 0.9)
	cam_env.ambient_light_energy = 0.9
	cam_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = cam_env
	viewport.add_child(cam)
	# Ecrã com o shader de CCTV
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = SCREEN_SIZE
	quad.mesh = qm
	screen_mat = ShaderMaterial.new()
	screen_mat.shader = load("res://shaders/cctv.gdshader")
	screen_mat.set_shader_parameter("feed", viewport.get_texture())
	quad.material_override = screen_mat
	quad.position = SCREEN_POS
	quad.rotation.y = PI * 0.5
	quad.name = "EcraCCTV"
	add_child(quad)
	label_cam = _make_label(0.23, 0.41, 46, Color(0.7, 1.0, 0.8), true)
	label_nosignal = _make_label(0.0, 0.0, 80, Color(0.85, 1.0, 0.9), false)
	label_nosignal.text = "SEM SINAL"
	label_list = _make_label(-0.25, 0.41, 34, Color(0.7, 1.0, 0.8), true)
	# Câmara fantasma verde: mostra onde a câmara do inventário vai ficar (só aparece onde dá para a pôr)
	ghost = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.16, 0.14, 0.3)
	ghost.mesh = gm
	ghost.layers = 2
	ghost.visible = false
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.2, 1.0, 0.4, 0.55)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = gmat
	add_child(ghost)
	building.monitor_it.interacted.connect(func(_p: Node) -> void: next())
	Game.upgrades_changed.connect(_on_upgrades_changed)
	Power.tripped.connect(_on_tripped)
	Game.night_started.connect(func(_n: int) -> void: set_index(1))
	_rebuild_feeds()
	set_index(1)

## Texto sobre o ecrã (olha para +X). dz > 0 desloca para a esquerda de quem está sentado.
func _make_label(y: float, dz: float, font: int, color: Color, left: bool) -> Label3D:
	var l := Label3D.new()
	l.font_size = font
	l.pixel_size = 0.0005
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color(0, 0.05, 0.02)
	l.position = SCREEN_POS + Vector3(0.002, y, dz)
	l.rotation.y = PI * 0.5
	if left:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.double_sided = false
	add_child(l)
	return l

# ---------------------------------------------------------------- câmaras e modelos
func _rebuild_feeds() -> void:
	feeds = []
	for f: Dictionary in BASE_FEEDS:
		feeds.append(f)
	for id: String in Config.SHOP_ORDER:
		if id.begins_with("cam_") and Game.has_upgrade(id):
			var s: Dictionary = Game.cam_spot(id)
			if s.is_empty():
				continue
			var p: Vector3 = s["pos"]
			var l: Vector3 = s["look"]
			var room := building.room_at(p + (l - p).normalized() * 0.6)
			var nome := str(Building.NAMES_PT.get(room, "CÂMARA")).to_upper()
			feeds.append({"id": id, "nome": nome, "pos": p, "look": l})
	for k: String in _models.keys():
		(_models[k] as Node).queue_free()
	_models.clear()
	for f: Dictionary in feeds:
		_models[f["id"]] = _build_model(f)
	if index > feeds.size():
		index = feeds.size()

func _build_model(f: Dictionary) -> Node3D:
	var id: String = f["id"]
	var metal := Mats.get_mat("metal", Color(0.18, 0.19, 0.2))
	var n := Node3D.new()
	n.name = "Camera_" + id.trim_prefix("cam_")
	add_child(n)
	n.look_at_from_position(f["pos"], f["look"])
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.14, 0.3)
	body.mesh = bm
	body.material_override = metal
	n.add_child(body)
	var lens := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = 0.04
	cm.radial_segments = 8
	lens.mesh = cm
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(0, 0, -0.16)
	lens.material_override = Mats.plain(Color(0.02, 0.02, 0.05), 0.1)
	n.add_child(lens)
	var led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.015
	lm.height = 0.03
	lm.radial_segments = 6
	lm.rings = 3
	led.mesh = lm
	led.position = Vector3(0.05, 0.05, -0.15)
	led.material_override = Mats.emissive(Color(1, 0.1, 0.05), 3.0)
	n.add_child(led)
	# Os modelos só existem para o jogador (camada 2): a câmara do monitor não os vê (era a "bola" na imagem)
	for part in [body, lens, led]:
		(part as MeshInstance3D).layers = 2
	# As câmaras compradas recolhem-se (para as mudar de sítio); as de origem estão fixas
	if not (id in ["cam_rececao", "cam_corredor"]):
		var it := Interactable.make(f["pos"], Vector3(0.55, 0.5, 0.55), "Recolher câmara")
		it.name = "RecolherCamera_" + id
		it.interacted.connect(func(_p: Node) -> void: _recall(id))
		add_child(it)
		n.tree_exiting.connect(it.queue_free)
	return n

func _recall(id: String) -> void:
	if Game.recall_camera(id):
		Sound.play_ui("papel", -4.0)
		Game.toast.emit("Câmara guardada no inventário. Prime Q para a pegar e voltar a colocá-la.")
		SaveGame.save()

func _on_upgrades_changed() -> void:
	_rebuild_feeds()
	if index > 0:
		_apply()

# ---------------------------------------------------------------- inventário e colocação
func _get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player

## Q: pega na câmara seguinte do inventário (e, passadas todas, guarda-a).
func cycle_holding() -> void:
	var inv: Array = Game.inventory()
	if inv.is_empty():
		Game.holding_cam = ""
		Game.toast.emit("O inventário não tem câmaras. Compra-as na loja e recolhe a encomenda.")
		return
	var i := inv.find(Game.holding_cam)
	if i == inv.size() - 1:
		Game.holding_cam = ""
		Game.toast.emit("Câmara guardada.")
	else:
		Game.holding_cam = str(inv[i + 1])
		Game.toast.emit("A segurar: %s. Aponta para uma parede ou o teto e prime E." % str(Config.SHOP[Game.holding_cam]["nome"]))

## Onde ficaria a câmara se o jogador a pusesse agora: {pos, look} ou {} se não der.
func aim_spot() -> Dictionary:
	var pl := _get_player()
	if pl == null:
		return {}
	var from := pl.camera.global_position
	var dir := -pl.camera.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * PLACE_REACH, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var col := hit["collider"] as Node
	if col != null and (col.get_parent() is Door or col.get_parent() is Blind):
		return {}                  # portas e estores mexem-se
	var n: Vector3 = hit["normal"]
	var p: Vector3 = hit["position"]
	var pos: Vector3
	var look: Vector3
	if n.y < -0.7:                 # teto: olha para onde o jogador olha
		pos = p + n * 0.18
		var fwd := Vector3(dir.x, 0.0, dir.z).normalized()
		look = pos + fwd * 4.0 + Vector3(0, -2.2, 0)
	elif absf(n.y) < 0.3:          # parede: sobe até ao alto e olha para dentro da sala
		var hn := Vector3(n.x, 0.0, n.z).normalized()
		pos = Vector3(p.x, MOUNT_HEIGHT, p.z) + hn * 0.17
		var back := PhysicsRayQueryParameters3D.create(pos, pos - hn * 0.5, 1)
		if space.intersect_ray(back).is_empty():
			return {}              # não há parede até lá cima (móvel baixo)
		look = pos + hn * 4.0 + Vector3(0, -1.9, 0)
	else:
		return {}
	var room := building.room_at(pos + (look - pos).normalized() * 0.6)
	if room == "":
		return {}
	return {"pos": pos, "look": look, "room": room}

func try_place() -> bool:
	var id := Game.holding_cam
	if id == "":
		return false
	var spot := aim_spot()
	if spot.is_empty():
		Game.toast.emit("Aí não dá. Aponta para uma parede ou o teto, dentro do edifício.")
		return false
	if not Game.install_from_stock(id, spot["pos"], spot["look"]):
		return false
	Sound.play_at("papel", spot["pos"], -2.0)
	Game.toast.emit("Câmara colocada: %s." % str(Building.NAMES_PT.get(spot["room"], "")))
	var inv: Array = Game.inventory()
	Game.holding_cam = str(inv[0]) if not inv.is_empty() else ""
	SaveGame.save()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not Game.night_active or not (event is InputEventKey or event is InputEventAction or event is InputEventMouseButton):
		return
	var pl := _get_player()
	if pl == null or pl.input_locked:
		return
	if event.is_action_pressed("inventory"):
		cycle_holding()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and Game.holding_cam != "":
		try_place()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			select_feed(k - KEY_0)
		elif k == KEY_0:
			set_index(0)

## Teclas 1-9: salta direto para a câmara (se existir).
func select_feed(i: int) -> void:
	if Power.is_tripped:
		Game.toast.emit("Sem energia.")
		return
	if i >= 1 and i <= feeds.size():
		set_index(i)

# ---------------------------------------------------------------- monitor
## Passa à câmara seguinte: desligado -> 1 -> ... -> N -> desligado.
func next() -> void:
	if Power.is_tripped:
		Game.toast.emit("Sem energia.")
		return
	set_index((index + 1) % (feeds.size() + 1))

func set_index(i: int) -> void:
	if i > 0 and not Power.set_load("camera", Config.CAMERA_COST):
		return
	index = clampi(i, 0, feeds.size())
	Sound.play_ui("estatica", -10.0)
	if index > 0:
		_last_index = index
	else:
		Power.set_load("camera", 0.0)
	_apply()

func _apply() -> void:
	if index == 0 or index > feeds.size():
		mode = 0
	else:
		mode = 1
		var f: Dictionary = feeds[index - 1]
		cam.global_transform = Transform3D.IDENTITY
		cam.look_at_from_position(f["pos"], f["look"])
	# Só renderiza quando há imagem para mostrar
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode == 1 else SubViewport.UPDATE_DISABLED
	screen_mat.set_shader_parameter("mode", mode)
	label_nosignal.visible = false
	label_cam.visible = mode != 0
	label_list.visible = mode != 0
	_update_label()

func _update_label() -> void:
	if index == 0 or index > feeds.size():
		return
	var f: Dictionary = feeds[index - 1]
	_clock_text = Game.clock_string()
	label_cam.text = "CAM %d  %s\n%s" % [index, f["nome"], _clock_text]
	var parts: Array = []
	for i in feeds.size():
		parts.append(("[%d]" if i + 1 == index else " %d ") % (i + 1))
	label_list.text = "".join(parts) + "   (1-%d  E: seguinte  0: desligar)" % feeds.size()

func _process(_delta: float) -> void:
	if index > 0 and Game.clock_string() != _clock_text:
		_update_label()
	_update_ghost()

func _update_ghost() -> void:
	if Game.holding_cam == "" or not Game.night_active:
		ghost.visible = false
		return
	var spot := aim_spot()
	ghost_ok = not spot.is_empty()
	ghost.visible = ghost_ok
	if ghost_ok:
		ghost.look_at_from_position(spot["pos"], spot["look"])

func _on_tripped() -> void:
	index = 0
	mode = 0
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	screen_mat.set_shader_parameter("mode", 0)
	label_nosignal.visible = false
	label_cam.visible = false
	label_list.visible = false

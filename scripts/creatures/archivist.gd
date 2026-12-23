class_name Archivist
extends Node3D
## O Arquivista: alto, curvado, com uma caixa de arquivo por cabeça.
## Reage a BARULHO (correr, carimbar). Vem por divisões e corredor, e a porta do escritório fechada trava-o.
## Estados: inativo, a rondar, a aproximar-se, a atacar e a recuar.
## Justiça: antes de entrar no escritório fica ARCH_TELEGRAPH_BY_NIGHT segundos (>= 4) a rondar a porta, visível na câmara
## do corredor, com ruído de passos e luzes a falhar.

signal state_changed(new_state: int)
signal telegraph_started
signal attack_started(chasing: bool)
signal knocked
signal retreated
signal caught_player

enum State { INACTIVE, ROAM, APPROACH, ATTACK, RETREAT }

const NAME_PT := "O Arquivista"
const ROAM_NODES := ["R_rec2", "R_arq2", "R_copa", "R_wc", "R_tec", "S6", "S0", "R_rec", "R_arq1", "S3"]
const DEN := "R_arq2"

var building: Building
var player: Player
var graph := NavGraph.new()
var state: State = State.INACTIVE
var aggro: float = 0.0

var _cfg: Dictionary = {}
var _inactive_left: float = 0.0
var _path: Array[int] = []
var _path_i: int = 0
var _pause: float = 0.0
var _telegraphing: bool = false
var _telegraph_t: float = 0.0
var _knocking_t: float = 0.0
var _blocked_t: float = 0.0
var _knock_tick: float = 0.0
var _committed: bool = false          # entrou pela porta do escritório: já não perde o jogador
var _react: float = 0.0
var _lost_t: float = 0.0
var _last_seen: Vector2 = Vector2.ZERO
var _search_t: float = -1.0
var _repath: float = 0.0
var _flicker_t: float = 2.0
var _step_acc: float = 0.0
var _phase: float = 0.0
var _moving: bool = false
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _body: Node3D
var _head: Node3D
var _papers: Array[Node3D] = []
var _blocked_door: Door = null

func _ready() -> void:
	add_to_group("creature")
	name = "Arquivista"
	_build_model()
	Game.noise_made.connect(_on_noise)
	Game.night_started.connect(_on_night_started)
	visible = false

# ---------------------------------------------------------------- ciclo de vida
var _roam_left: float = 9999.0

func _on_night_started(_n: int) -> void:
	_cfg = Config.ARCHIVIST[clampi(Game.night, 1, Config.NIGHTS)]
	state = State.INACTIVE
	_inactive_left = _cfg["start_delay"]
	aggro = 0.0
	_reset_chase()
	visible = false

func _reset_chase() -> void:
	_path.clear()
	_path_i = 0
	_pause = 0.0
	_telegraphing = false
	_knocking_t = 0.0
	_blocked_t = 0.0
	_committed = false
	_react = 0.0
	_lost_t = 0.0
	_search_t = -1.0
	_blocked_door = null

func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)

func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func my_room() -> String:
	return building.room_at(global_position)

func _process(delta: float) -> void:
	if not Game.night_active or Game.tutorial_active or _cfg.is_empty():
		return
	_moving = false
	match state:
		State.INACTIVE:
			_inactive_left -= delta
			if _inactive_left <= 0.0:
				_spawn_and_roam()
		State.ROAM:
			_roam(delta)
		State.APPROACH:
			_approach(delta)
		State.ATTACK:
			_attack(delta)
		State.RETREAT:
			_retreat(delta)
	if state == State.ROAM or state == State.APPROACH:
		_check_sight()
	_cues(delta)
	_animate(delta)

func _spawn_and_roam() -> void:
	var den := graph.pos(graph.id_of(DEN))
	global_position = Vector3(den.x, 0.0, den.y)
	visible = true
	aggro = maxf(aggro, 0.0)
	_roam_left = float(_cfg.get("roam", 9999.0))
	_set_state(State.ROAM)

# ---------------------------------------------------------------- movimento
## Anda em linha reta até target. Devolve true ao chegar.
func _step_to(target: Vector2, speed: float, delta: float) -> bool:
	var d := target - pos2()
	var dist := d.length()
	if dist < 0.06:
		return true
	var step := minf(speed * delta, dist)
	var dir := d / dist
	global_position.x += dir.x * step
	global_position.z += dir.y * step
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.y), clampf(delta * 8.0, 0.0, 1.0))
	_moving = true
	_phase += step * 2.4
	_step_acc += step
	return dist - step < 0.06

## Segue o caminho atual. 0 = a andar, 1 = chegou, 2 = travado por uma porta fechada.
func _follow(speed: float, delta: float) -> int:
	if _path_i >= _path.size():
		return 1
	var id := _path[_path_i]
	var node_pos := graph.pos(id)
	if graph.door_of.has(id):
		var door: Door = building.doors[graph.door_of[id]]
		if door.closed and pos2().distance_to(node_pos) < 1.2:
			_blocked_door = door
			return 2
	if _step_to(node_pos, speed, delta):
		_path_i += 1
		_blocked_door = null
		if _path_i >= _path.size():
			return 1
	return 0

func _set_path_to(target: Vector2, target_room: String) -> void:
	_path = graph.path_ids(pos2(), my_room(), target, target_room)
	_path_i = 0
	# Se já estou mais perto do 2.º nó do que o 1.º está, salta o 1.º
	if _path.size() >= 2:
		var p0 := graph.pos(_path[0])
		var p1 := graph.pos(_path[1])
		if pos2().distance_to(p1) < p0.distance_to(p1):
			_path_i = 1

func _knock(delta: float) -> void:
	_knock_tick -= delta
	if _knock_tick <= 0.0:
		_knock_tick = 0.7
		if _blocked_door != null:
			_blocked_door.shake()
		Game.creature_sound.emit("arquivista_bater", global_position)
		knocked.emit()

# ---------------------------------------------------------------- estados
func _roam(delta: float) -> void:
	aggro += _cfg["aggro_rate"] * delta
	if aggro >= 100.0:
		_begin_approach()
		return
	# Não fica sempre lá dentro: depois de rondar um bocado, vai-se embora e demora a voltar
	_roam_left -= delta
	if _roam_left <= 0.0:
		aggro *= 0.7           # esquece-se um pouco, mas nunca por completo: volta mais impaciente
		_path.clear()
		_set_state(State.RETREAT)
		_set_path_to(graph.pos(graph.id_of(DEN)), "arquivo")
		return
	if _pause > 0.0:
		_pause -= delta
		return
	if _path.is_empty() or _path_i >= _path.size():
		var dest: String = ROAM_NODES[randi() % ROAM_NODES.size()]
		_set_path_to(graph.pos(graph.id_of(dest)), graph.rooms[graph.id_of(dest)])
	match _follow(_cfg["speed"], delta):
		1:
			_pause = randf_range(2.0, 6.0)
			_path.clear()
		2:
			_blocked_t += delta
			_knock(delta)
			if _blocked_t > 2.5:
				_blocked_t = 0.0
				_path.clear()
				_pause = 1.0
		_:
			_blocked_t = 0.0

func _begin_approach() -> void:
	_reset_chase()
	_set_state(State.APPROACH)
	_set_path_to(graph.pos(graph.id_of("S1")), "corredor")

func _approach(delta: float) -> void:
	if _knocking_t > 0.0:
		# Porta fechada: bate durante um tempo e desiste
		_knocking_t -= delta
		_face_door(delta)
		_knock(delta)
		var door: Door = building.doors["escritorio"]
		if not door.closed:
			_begin_attack(false)
		elif _knocking_t <= 0.0:
			_begin_retreat()
		return
	if _telegraphing:
		_telegraph_t -= delta
		_face_door(delta)
		_knock(delta)
		if _telegraph_t <= 0.0:
			_telegraphing = false
			if (building.doors["escritorio"] as Door).closed:
				_blocked_door = building.doors["escritorio"]
				_knocking_t = Config.ARCH_KNOCK_TIME
			else:
				_begin_attack(false)
		return
	match _follow(_cfg["speed"] * 1.15, delta):
		1:
			_telegraphing = true
			_telegraph_t = float(Config.ARCH_TELEGRAPH_BY_NIGHT[clampi(Game.night, 1, Config.NIGHTS)])
			_blocked_door = building.doors["escritorio"]
			telegraph_started.emit()
			Game.creature_sound.emit("arquivista_rosnar", global_position)
		2:
			pass

func _face_door(delta: float) -> void:
	var d := Vector2(-7.0, -1.5) - pos2()
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.y), clampf(delta * 6.0, 0.0, 1.0))

func _begin_attack(chasing: bool) -> void:
	var was_attacking := state == State.ATTACK
	_telegraphing = false
	_knocking_t = 0.0
	_committed = not chasing
	_react = Config.ARCH_REACTION if chasing else 0.0
	_lost_t = 0.0
	_search_t = -1.0
	_blocked_t = 0.0
	_path.clear()
	if not was_attacking:
		_set_state(State.ATTACK)
	attack_started.emit(chasing)
	Game.creature_sound.emit("arquivista_rosnar", global_position)

func _attack(delta: float) -> void:
	if _react > 0.0:
		_react -= delta
		return
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var speed: float = _cfg["chase"]
	var sees := _can_see_player()
	if sees:
		_last_seen = p2
		_lost_t = 0.0
		if _search_t >= 0.0:
			_search_t = -1.0
			_react = 0.3
			return
	else:
		_lost_t += delta
	if _search_t < 0.0 and (player.hidden or (not _committed and _lost_t > 5.0)):
		_search_t = 0.0
		_set_path_to(_last_seen, building.room_at(Vector3(_last_seen.x, 0, _last_seen.y)))
	if _search_t >= 0.0:
		_search(speed, delta)
		return
	var dist := pos2().distance_to(p2)
	var pl_room := building.room_at(player.global_position)
	if my_room() == pl_room or (sees and dist < 3.0):
		if dist < Config.ARCH_CATCH_DIST:
			_catch()
		else:
			_step_to(p2, speed, delta)
		return
	_repath -= delta
	if _path.is_empty() or _repath <= 0.0:
		_repath = 0.5
		_set_path_to(p2, pl_room)
	match _follow(speed, delta):
		2:
			_blocked_t += delta
			_knock(delta)
			if _blocked_t > 2.5:
				_begin_retreat()
		_:
			_blocked_t = 0.0

## Perdeu o jogador de vista: vai ao último sítio onde o viu e verifica à volta.
func _search(speed: float, delta: float) -> void:
	if _path_i < _path.size():
		match _follow(speed, delta):
			2:
				_begin_retreat()
		return
	if not _step_to(_last_seen, speed, delta):
		return
	_search_t += delta
	# Se o jogador está escondido mesmo ali ao pé, encontra-o
	if player.hidden and pos2().distance_to(Vector2(player.global_position.x, player.global_position.z)) < 1.6 and _search_t > 1.0:
		_catch()
		return
	if _search_t > 3.5:
		_begin_retreat()

func _begin_retreat() -> void:
	_telegraphing = false
	_knocking_t = 0.0
	_search_t = -1.0
	_committed = false
	_blocked_t = 0.0
	aggro = 20.0
	var den := graph.pos(graph.id_of(DEN))
	_set_state(State.RETREAT)
	_set_path_to(den, "arquivo")
	retreated.emit()

func _retreat(delta: float) -> void:
	match _follow(_cfg["speed"] * 1.4, delta):
		1:
			visible = false
			_inactive_left = _cfg["cool"]
			_set_state(State.INACTIVE)
		2:
			_blocked_t += delta
			if _blocked_t > 3.0:
				visible = false
				_inactive_left = _cfg["cool"]
				_set_state(State.INACTIVE)
		_:
			_blocked_t = 0.0

func _catch() -> void:
	if state != State.ATTACK or not Game.night_active:
		return
	caught_player.emit()
	Game.end_night(false, NAME_PT, global_position)

# ---------------------------------------------------------------- perceção
## Vê o jogador? Só fora do escritório (ou já em ataque ao escritório), com linha de vista, e não escondido.
func _can_see_player() -> bool:
	if player.hidden:
		return false
	var in_office := building.room_at(player.global_position) == "escritorio"
	if in_office and not _committed:
		return false
	var eye := global_position + Vector3(0, 1.9, 0)
	var head := player.global_position + Vector3(0, 0.9 if player.crouching else 1.5, 0)
	var rng: float = _cfg["sight"]
	if player.crouching and not player.flashlight.visible:
		rng *= 0.55
	elif player.flashlight.visible:
		rng *= 1.4
	if eye.distance_to(head) > rng:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, head, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _check_sight() -> void:
	if _can_see_player():
		_begin_attack(true)

func _on_noise(at: Vector3, loudness: float) -> void:
	if state == State.INACTIVE or _cfg.is_empty():
		return
	var dist := at.distance_to(global_position)
	var eff := loudness * float(_cfg["noise"]) * maxf(0.0, 1.0 - dist / 18.0)
	if state != State.ROAM:
		return
	aggro += eff * 35.0
	var room := building.room_at(at)
	if eff > 0.3 and room != "escritorio" and room != "":
		# Vai ver de onde veio o barulho
		var id := graph.nearest(Vector2(at.x, at.z), room)
		_set_path_to(graph.pos(id), graph.rooms[id])
		_pause = 0.0

# ---------------------------------------------------------------- sinais para o jogador
func _cues(delta: float) -> void:
	if not visible:
		return
	if _step_acc >= 1.3:
		_step_acc = 0.0
		Game.creature_sound.emit("arquivista_passo", global_position)
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		_flicker_t = randf_range(1.5, 3.5)
		var room := my_room()
		if building.room_lights.has(room):
			for l: RoomLight in building.room_lights[room]:
				l.dip(0.3)

# ---------------------------------------------------------------- modelo e animação
func _build_model() -> void:
	var coat := Mats.get_mat("plaster", Color(0.17, 0.17, 0.2), 1.0)
	var coat_dark := Mats.get_mat("plaster", Color(0.1, 0.1, 0.13), 1.0)
	var cardboard := Mats.get_mat("paper", Color(0.62, 0.5, 0.32), 2.0)
	var skin := Mats.get_mat("paper", Color(0.55, 0.52, 0.45), 2.0)
	var eye := Mats.emissive(Color(1.0, 0.78, 0.25), 3.5)
	_body = Node3D.new()
	_body.position.y = 1.0
	_body.rotation.x = -0.18                       # curvado para a frente
	add_child(_body)
	_part(_body, Vector3(0, 0.48, 0), Vector3(0.52, 0.95, 0.28), coat)     # tronco
	_part(_body, Vector3(0, -0.05, 0), Vector3(0.58, 0.55, 0.34), coat_dark) # sobretudo
	_part(_body, Vector3(0, 0.95, 0), Vector3(0.85, 0.12, 0.3), coat)      # ombros
	_head = Node3D.new()
	_head.position = Vector3(0, 1.2, -0.04)
	_body.add_child(_head)
	_part(_head, Vector3.ZERO, Vector3(0.32, 0.42, 0.32), cardboard)       # caixa de arquivo
	_part(_head, Vector3(0, 0.22, 0), Vector3(0.36, 0.04, 0.36), cardboard) # tampa
	_part(_head, Vector3(0, 0.05, -0.165), Vector3(0.22, 0.035, 0.02), eye) # fenda luminosa
	_part(_head, Vector3(0, -0.06, -0.165), Vector3(0.1, 0.12, 0.015), Mats.plain(Color(0.2, 0.15, 0.1))) # etiqueta
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.46, 0.95, 0)
		_body.add_child(arm)
		_part(arm, Vector3(0, -0.68, 0), Vector3(0.1, 1.36, 0.1), coat_dark)
		_part(arm, Vector3(0, -1.4, 0), Vector3(0.12, 0.16, 0.08), skin)
		for f in 3:
			_part(arm, Vector3((f - 1) * 0.04, -1.62, 0), Vector3(0.018, 0.26, 0.018), skin)
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.14, 0.0, 0)
		add_child(leg)
		leg.position.y = 1.0
		_part(leg, Vector3(0, -0.5, 0), Vector3(0.14, 1.0, 0.16), coat_dark)
		_part(leg, Vector3(0, -0.97, -0.07), Vector3(0.16, 0.07, 0.3), Mats.plain(Color(0.05, 0.05, 0.06)))
		_legs.append(leg)
	# Papéis espetados nas costas
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 6:
		var p := Node3D.new()
		p.position = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.2, 0.9), 0.17)
		_body.add_child(p)
		var sheet := _part(p, Vector3(0, 0, 0.14), Vector3(0.26, 0.01, 0.34), Mats.plain(Color(0.8, 0.78, 0.68)))
		sheet.rotation.x = rng.randf_range(-0.5, 0.5)
		p.rotation.z = rng.randf_range(-0.6, 0.6)
		_papers.append(p)

func _part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _animate(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var swing := 0.0
	if _moving:
		swing = sin(_phase)
	var attack := state == State.ATTACK and _react <= 0.0
	_legs[0].rotation.x = swing * 0.55
	_legs[1].rotation.x = -swing * 0.55
	var arm_base := -0.05
	if attack:
		arm_base = -1.35                              # braços esticados para a frente
	elif _telegraphing or _knocking_t > 0.0:
		arm_base = -0.7 + sin(t * 9.0) * 0.12         # a mexer na porta
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, arm_base - swing * 0.3, delta * 8.0)
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, arm_base + swing * 0.3, delta * 8.0)
	_body.rotation.x = lerpf(_body.rotation.x, -0.45 if attack else -0.18, delta * 6.0)
	_body.position.y = 1.0 + absf(sin(_phase)) * 0.04
	_head.rotation.z = sin(t * 1.7) * 0.08 + (sin(t * 11.0) * 0.06 if attack else 0.0)
	_head.rotation.x = 0.25 if _telegraphing else 0.0
	for i in _papers.size():
		_papers[i].rotation.x = sin(t * 3.0 + i) * 0.18 + (0.5 if _moving else 0.0)

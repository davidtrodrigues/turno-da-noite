class_name Visita
extends Node3D
## A Visita: figura pálida e muito alta que só aparece na rua: dá a volta à casa e pára às janelas a tentar forçá-las.
## Atraída pela luz (lanterna perto de uma janela, divisão com o jogador). Fecha o estore a tempo e ela desiste.
## Estados: inativa, a rondar a rua, a aproximar-se da janela, à janela (aviso), a atacar e a recuar.
## Justiça: fica `watch` segundos (>= 4) à janela, com batidas no vidro e luzes a falhar, antes de entrar.

signal state_changed(new_state: int)
signal at_window(room: String)
signal broke_in(room: String)
signal gave_up
signal caught_player

enum State { INACTIVE, ROAM, APPROACH, WATCH, ATTACK, RETREAT }

const NAME_PT := "A Visita"
const STREET_N := -9.9               # passeio do lado norte (janela do escritório)
const STREET_S := 9.9                # passeio do lado sul (receção e copa)
const DEN := Vector2(-26.0, 12.0)    # onde se "desvanece" ao desistir
# Circuito à volta da casa (passeios norte e sul + ruas dos lados), percorrido num sentido ou no outro.
const LOOP := [Vector2(-14.0, -9.9), Vector2(14.0, -9.9), Vector2(14.0, 9.9), Vector2(-14.0, 9.9)]
const LOOP_STEPS := 5                # troços do circuito antes de se ir embora (cerca de uma volta)

var building: Building
var player: Player
var graph := NavGraph.new()
var state: State = State.INACTIVE
var aggro: float = 0.0
var target_room: String = ""

var _cfg: Dictionary = {}
var _inactive_left: float = 0.0
var _target_win: Dictionary = {}
var _street_z: float = STREET_S
var _loop_i: int = 0
var _loop_dir: int = 1
var _loop_steps: int = 0
var _wps: Array[Vector2] = []        # pontos a seguir até à janela
var _police_bonus: float = 0.0       # sossego extra depois de a polícia a afastar
var _stand: Vector2 = Vector2.ZERO
var _watch_left: float = 0.0
var _giveup_t: float = 0.0
var _tap_t: float = 0.0
var _force_t: float = 0.0
var _exit: Vector2 = Vector2.ZERO     # ponto junto à janela por onde entrou (e por onde sai)
var _exiting: bool = false
var _retreat_t: float = 0.0
var _flash_t: float = 0.0
var _flash_cool: float = 0.0
var _path: Array[int] = []
var _path_i: int = 0
var _search_t: float = -1.0
var _chase_t: float = 0.0
var _phase: float = 0.0
var _moving: bool = false
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _head: Node3D
var _body: Node3D
var _inside: bool = false

func _ready() -> void:
	add_to_group("creature")
	name = "Visita"
	_build_model()
	Game.night_started.connect(_on_night_started)
	visible = false

func _on_night_started(_n: int) -> void:
	_cfg = Config.VISITA.get(Game.night, {})
	state = State.INACTIVE
	visible = false
	_inside = false
	aggro = 0.0
	_inactive_left = float(_cfg.get("start_delay", 9999.0))
	_target_win = {}

func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)

func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func _blind_of(room: String) -> Blind:
	return building.blinds.get(room)

func _process(delta: float) -> void:
	if not Game.night_active or Game.tutorial_active or _cfg.is_empty():
		return
	_moving = false
	match state:
		State.INACTIVE:
			_inactive_left -= delta
			if _inactive_left <= 0.0:
				_enter_street()
		State.ROAM:
			_roam(delta)
		State.APPROACH:
			_approach(delta)
		State.WATCH:
			_watch(delta)
		State.ATTACK:
			_attack(delta)
		State.RETREAT:
			_retreat(delta)
	_animate(delta)

# ---------------------------------------------------------------- rua
func _enter_street() -> void:
	_loop_dir = 1 if randf() < 0.5 else -1
	_loop_i = randi() % LOOP.size()
	_loop_steps = 0
	var start: Vector2 = LOOP[_loop_i]
	_street_z = start.y
	global_position = Vector3(start.x, -0.02, start.y)
	visible = true
	_inside = false
	_set_state(State.ROAM)

func _walk_to(target: Vector2, speed: float, delta: float) -> bool:
	var d := target - pos2()
	var dist := d.length()
	if dist < 0.05:
		return true
	var step := minf(speed * delta, dist)
	var dir := d / dist
	global_position.x += dir.x * step
	global_position.z += dir.y * step
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.y), clampf(delta * 6.0, 0.0, 1.0))
	_moving = true
	_phase += step * 2.0
	return dist - step < 0.05

## A luz atrai-a: lanterna acesa perto de uma janela com o estore aberto.
func _light_mult() -> float:
	if player.flashlight.visible:
		var room := building.room_at(player.global_position)
		for w: Dictionary in building.windows:
			if w["room"] == room and not _blind_of(room).closed:
				return float(_cfg["light_mult"])
	return 1.0

func _roam(delta: float) -> void:
	aggro += float(_cfg["aggro_rate"]) * _light_mult() * delta
	# Anda à volta da casa, de canto em canto, à procura de uma janela
	var nxt := (_loop_i + _loop_dir + LOOP.size()) % LOOP.size()
	if _walk_to(LOOP[nxt], float(_cfg["walk"]), delta):
		_loop_i = nxt
		_loop_steps += 1
		if _loop_steps >= LOOP_STEPS:
			visible = false
			_inactive_left = float(_cfg["cool"]) * 0.5
			_set_state(State.INACTIVE)
			return
	if aggro >= 100.0:
		_begin_approach()

func _pick_window() -> Dictionary:
	# Mais peso à divisão do jogador e a janelas com o estore aberto
	var best := {}
	var best_score := -1.0
	var proom := building.room_at(player.global_position)
	for w: Dictionary in building.windows:
		var s := randf() * 2.0
		if w["room"] == proom:
			s += 2.0
		if player.flashlight.visible and w["room"] == proom:
			s += 3.0
		if not _blind_of(w["room"]).closed:
			s += 1.0
		var wpn: WindowPane = building.window_panes.get(w["room"])
		if wpn != null and not wpn.closed:
			s += 0.7
		if s > best_score:
			best_score = s
			best = w
	return best

func _begin_approach() -> void:
	aggro = 0.0
	_target_win = _pick_window()
	target_room = _target_win["room"]
	var n: Vector3 = _target_win["normal"]
	var p: Vector3 = _target_win["pos"]
	_stand = Vector2(p.x - n.x * 0.95, p.z - n.z * 0.95)
	_street_z = STREET_N if n.z > 0.0 else STREET_S
	# Caminho até à janela: se está noutro lado da casa, contorna-a pelo canto
	_wps.clear()
	var p0 := pos2()
	if absf(p0.y - _street_z) > 1.0:
		var cx := 14.0 if p0.x >= 0.0 else -14.0
		if absf(p0.x) < 12.5:
			_wps.append(Vector2(cx, p0.y))
		_wps.append(Vector2(cx, _street_z))
	_wps.append(Vector2(_stand.x, _street_z))
	_set_state(State.APPROACH)

func _approach(delta: float) -> void:
	# Primeiro pelos passeios até à altura da janela, depois encosta-se a ela
	if not _wps.is_empty():
		if _walk_to(_wps[0], float(_cfg["walk"]) * 1.6, delta):
			_wps.remove_at(0)
		return
	if _walk_to(_stand, float(_cfg["walk"]) * 1.2, delta):
		_begin_watch()

func _begin_watch() -> void:
	_set_state(State.WATCH)
	_watch_left = float(_cfg["watch"])
	_giveup_t = 0.0
	_tap_t = 0.5
	var n: Vector3 = _target_win["normal"]
	rotation.y = atan2(-n.x, -n.z)     # de frente para a janela (a frente do modelo é -Z)
	at_window.emit(target_room)
	# Janela aberta e estore levantado: ela entra sem fazer barulho (só se vê e as luzes falham)
	var pane: WindowPane = building.window_panes.get(target_room)
	var open_way := (pane == null or not pane.closed) and not _blind_of(target_room).closed
	if not open_way:
		Game.creature_sound.emit("visita_janela", global_position)

func _watch(delta: float) -> void:
	var blind := _blind_of(target_room)
	_tap_t -= delta
	if _tap_t <= 0.0:
		_tap_t = 1.1
		if blind.closed:
			Game.creature_sound.emit("visita_bater", global_position)    # bate no estore
		if building.room_lights.has(target_room):
			for l: RoomLight in building.room_lights[target_room]:
				l.dip(0.25)
	if blind.closed:
		# Estore fechado a tempo: fica a olhar um bocado e desiste
		_giveup_t += delta
		if _giveup_t >= Config.VISITA_GIVEUP:
			_begin_retreat()
		return
	_giveup_t = 0.0
	var pane: WindowPane = building.window_panes.get(target_room)
	if pane != null and pane.closed:
		# Janela fechada: tem de a forçar (mais devagar) e faz um barulho que se ouve em todo o edifício
		_watch_left -= delta * Config.VISITA_FORCE_RATE
		_force_t -= delta
		if _force_t <= 0.0:
			_force_t = 1.6
			Game.creature_sound.emit("visita_forcar", global_position)
			Game.toast.emit("Estão a forçar a janela!")
			pane.rattle()
	else:
		_watch_left -= delta
	if _watch_left <= 0.0:
		_break_in()

func _break_in() -> void:
	broke_in.emit(target_room)
	Game.creature_sound.emit("visita_vidro", global_position)
	var n: Vector3 = _target_win["normal"]
	var p: Vector3 = _target_win["pos"]
	global_position = Vector3(p.x + n.x * 0.5, 0.0, p.z + n.z * 0.5)
	_inside = true
	_exit = Vector2(p.x + n.x * 0.5, p.z + n.z * 0.5)       # sai por onde entrou
	_flash_t = 0.0
	_retreat_t = 0.0
	_exiting = false
	_path.clear()
	_search_t = -1.0
	_chase_t = 0.0
	_set_state(State.ATTACK)
	Game.toast.emit("A Visita entrou! Ilumina-a com a lanterna (F) para a mandar embora pela janela.")

# ---------------------------------------------------------------- ataque (já dentro do edifício)
func _can_see_player() -> bool:
	if player.hidden:
		return false
	var eye := global_position + Vector3(0, 2.0, 0)
	var head := player.global_position + Vector3(0, 0.9 if player.crouching else 1.5, 0)
	if eye.distance_to(head) > 14.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, head, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _my_room() -> String:
	return building.room_at(global_position)

## A luz da lanterna em cheio na Visita (lá dentro) obriga-a a fugir pela janela por onde entrou.
func _lit_by_flash() -> bool:
	if not player.flashlight.visible:
		return false
	var cam := player.camera
	var to := (global_position + Vector3(0, 1.6, 0)) - cam.global_position
	if to.length() > 10.0:
		return false
	var fwd := -cam.global_transform.basis.z
	if fwd.angle_to(to.normalized()) > deg_to_rad(18.0):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, global_position + Vector3(0, 1.6, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _attack(delta: float) -> void:
	_flash_cool = maxf(0.0, _flash_cool - delta)
	if _inside and _flash_cool <= 0.0:
		if _lit_by_flash():
			_flash_t += delta
		else:
			_flash_t = maxf(0.0, _flash_t - delta * 2.0)
		if _flash_t >= Config.FLASH_REPEL_TIME:
			_flash_t = 0.0
			_flash_cool = Config.FLASH_REPEL_COOLDOWN
			Game.toast.emit("A Visita foge da luz!")
			_begin_retreat()
			return
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var speed := float(_cfg["chase"])
	var sees := _can_see_player()
	if sees:
		_search_t = -1.0
		_chase_t = 0.0
	else:
		_chase_t += delta
	var dist := pos2().distance_to(p2)
	if player.hidden and not sees:
		# O jogador escondeu-se: vai ao sítio e procura
		if _search_t < 0.0:
			_search_t = 0.0
		_search_t += delta
		if dist < 1.6 and _search_t > 1.0:
			_catch()
			return
		if _search_t > 5.0:
			_begin_retreat()
			return
		if dist > 1.5:
			_follow_to(p2, speed, delta)
		return
	if _my_room() == building.room_at(player.global_position) or dist < 3.0:
		if dist < Config.VISITA_CATCH_DIST:
			_catch()
		else:
			_walk_to(p2, speed, delta)
		return
	_follow_to(p2, speed, delta)
	if _chase_t > 12.0:
		_begin_retreat()

func _follow_to(p2: Vector2, speed: float, delta: float) -> void:
	if _path.is_empty() or _path_i >= _path.size() or Engine.get_process_frames() % 20 == 0:
		_path = graph.path_ids(pos2(), _my_room(), p2, building.room_at(Vector3(p2.x, 0, p2.y)))
		_path_i = 0
		if _path.size() >= 2:
			var a := graph.pos(_path[0])
			var b := graph.pos(_path[1])
			if pos2().distance_to(b) < a.distance_to(b):
				_path_i = 1
	if _path_i >= _path.size():
		return
	var id := _path[_path_i]
	var node_pos := graph.pos(id)
	if graph.door_of.has(id):
		var door: Door = building.doors[graph.door_of[id]]
		if door.closed and pos2().distance_to(node_pos) < 1.2:
			_chase_t += delta * 2.0
			door.shake()
			return
	if _walk_to(node_pos, speed, delta):
		_path_i += 1

func _catch() -> void:
	if state != State.ATTACK or not Game.night_active:
		return
	caught_player.emit()
	Game.end_night(false, NAME_PT, global_position)

func _begin_retreat() -> void:
	_retreat_t = 0.0
	_exiting = false
	_path.clear()
	_set_state(State.RETREAT)
	gave_up.emit()

func _retreat(delta: float) -> void:
	if _inside:
		# Sai pela janela por onde entrou (se ficar presa, dissolve-se)
		_retreat_t += delta
		if not _exiting:
			if pos2().distance_to(_exit) < 0.45:
				_exiting = true
			elif _retreat_t > 14.0:
				scale = scale.lerp(Vector3(0.01, 1.0, 0.01), delta * 3.0)
				if scale.x < 0.05:
					_vanish()
			else:
				_follow_to(_exit, float(_cfg["chase"]) * 1.1, delta)
			return
		if _walk_to(Vector2(pos2().x, _street_z), float(_cfg["walk"]) * 1.8, delta) or absf(pos2().y) > absf(_street_z):
			_vanish()
		return
	# Afasta-se da casa pela rua
	var away := pos2().normalized() if pos2().length() > 0.1 else Vector2(0, 1)
	if _walk_to(pos2() + away * 14.0, float(_cfg["walk"]) * 1.8, delta) or pos2().length() > 26.0:
		_vanish()

func _vanish() -> void:
	visible = false
	scale = Vector3.ONE
	_inside = false
	_inactive_left = float(_cfg["cool"]) + _police_bonus
	_police_bonus = 0.0
	_set_state(State.INACTIVE)

## Chamada a polícia: se ela está na rua (a rondar, a chegar ou à janela) foge e demora mais a voltar.
func scare() -> bool:
	if not visible or _inside or not (state in [State.ROAM, State.APPROACH, State.WATCH]):
		return false
	_police_bonus = Config.POLICE_PEACE
	_begin_retreat()
	return true

# ---------------------------------------------------------------- modelo e animação
func _build_model() -> void:
	var skin := Mats.get_mat("plaster", Color(0.78, 0.76, 0.72), 1.0)
	var dress := Mats.get_mat("plaster", Color(0.45, 0.42, 0.5), 1.0)
	var eye := Mats.emissive(Color(0.8, 0.95, 1.0), 3.0)
	_body = Node3D.new()
	_body.position.y = 1.15
	add_child(_body)
	# Luz fria e fraca à volta dela: é assim que se nota na rua escura
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.85, 1.0)
	glow.light_energy = 1.1
	glow.omni_range = 4.0
	glow.position = Vector3(0, 1.6, -0.8)
	glow.shadow_enabled = false
	add_child(glow)
	_part(_body, Vector3(0, 0.55, 0), Vector3(0.34, 1.1, 0.2), dress)          # tronco comprido
	_part(_body, Vector3(0, -0.35, 0), Vector3(0.5, 0.8, 0.3), dress)          # vestido
	_head = Node3D.new()
	_head.position = Vector3(0, 1.3, 0)
	_body.add_child(_head)
	_part(_head, Vector3.ZERO, Vector3(0.24, 0.34, 0.22), skin)                # cabeça sem rosto
	_part(_head, Vector3(-0.055, 0.02, -0.115), Vector3(0.035, 0.05, 0.01), eye)
	_part(_head, Vector3(0.055, 0.02, -0.115), Vector3(0.035, 0.05, 0.01), eye)
	_part(_head, Vector3(0, 0.22, 0.03), Vector3(0.3, 0.22, 0.3), Mats.plain(Color(0.04, 0.04, 0.05)))  # cabelo escuro
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.24, 1.05, 0)
		_body.add_child(arm)
		_part(arm, Vector3(0, -0.8, 0), Vector3(0.06, 1.6, 0.06), skin)         # braços compridos demais
		for f in 4:
			_part(arm, Vector3((f - 1.5) * 0.025, -1.72, 0), Vector3(0.012, 0.22, 0.012), skin)
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.1, 1.15, 0)
		add_child(leg)
		_part(leg, Vector3(0, -0.55, 0), Vector3(0.07, 1.1, 0.07), skin)
		_legs.append(leg)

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
	var swing := sin(_phase) if _moving else 0.0
	_legs[0].rotation.x = swing * 0.4
	_legs[1].rotation.x = -swing * 0.4
	var reach := state == State.WATCH or state == State.ATTACK
	var arm_base := -0.05
	if state == State.WATCH:
		arm_base = -1.5 + sin(t * 7.0) * 0.12      # mãos no vidro
	elif state == State.ATTACK:
		arm_base = -1.3
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, arm_base - swing * 0.2, delta * 8.0)
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, arm_base + swing * 0.2, delta * 8.0)
	_head.rotation.z = sin(t * 1.3) * 0.12 + (0.25 if reach else 0.0)   # cabeça inclinada
	_body.position.y = 1.15 + absf(sin(_phase)) * 0.03

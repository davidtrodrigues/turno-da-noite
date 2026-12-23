class_name Inquilino
extends Node3D
## O Inquilino: vive nas condutas por cima do escritório, do arquivo e da sala técnica. Só se ouve.
## Repara em quem fica muito tempo parado no mesmo sítio e vai à grelha dessa divisão.
## Fecha a grelha certa a tempo e ele bate e desiste; se estiver aberta, sai e apanha o jogador.
## Estados: inativo, a rondar, a aproximar-se (arranha, aviso), a atacar, a recuar.
## Justiça: arranha a grelha `warn` segundos (>= 4) antes de sair.

signal state_changed(new_state: int)
signal warning_started(room: String)
signal burst(room: String)
signal blocked(room: String)
signal caught_player

enum State { INACTIVE, ROAM, APPROACH, ATTACK, RETREAT }

const NAME_PT := "O Inquilino"
const SECTIONS := ["escritorio", "arquivo", "tecnica"]     # o troço da conduta liga-se em cadeia
const ADJ := {"escritorio": ["arquivo"], "arquivo": ["escritorio", "tecnica"], "tecnica": ["arquivo"]}

var building: Building
var player: Player
var state: State = State.INACTIVE
var section: String = "arquivo"
var target: String = ""

var _cfg: Dictionary = {}
var _inactive_left: float = 0.0
var _move_t: float = 0.0
var _scratch_t: float = 0.0
var _warn_left: float = 0.0
var _bang_left: float = 0.0
var _ref_pos: Vector2 = Vector2(999, 999)
var _still: float = 0.0
var _lunge: float = 0.0
var _model: Node3D
var _arms: Array[Node3D] = []
var _head: Node3D

func _ready() -> void:
	add_to_group("creature")
	name = "Inquilino"
	_build_model()
	Game.night_started.connect(_on_night_started)
	visible = false

func _on_night_started(_n: int) -> void:
	_cfg = Config.INQUILINO.get(Game.night, {})
	state = State.INACTIVE
	visible = false
	section = SECTIONS[randi() % SECTIONS.size()]
	_inactive_left = float(_cfg.get("start_delay", 9999.0))
	_still = 0.0
	_ref_pos = Vector2(999, 999)

func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)

func grille() -> Grille:
	return building.grilles[section]

## Está na conduta e perto da grelha de `room`? (para sensor e escuta)
func in_section(room: String) -> bool:
	return state != State.INACTIVE and section == room

## Distância em troços até à divisão (0 = mesmo troço).
func section_distance(room: String) -> int:
	if state == State.INACTIVE:
		return 99
	return absi(SECTIONS.find(section) - SECTIONS.find(room))

func _process(delta: float) -> void:
	if not Game.night_active or Game.tutorial_active or _cfg.is_empty():
		return
	_track_player(delta)
	match state:
		State.INACTIVE:
			_inactive_left -= delta
			if _inactive_left <= 0.0:
				_set_state(State.ROAM)
				_move_t = 3.0
		State.ROAM:
			_roam(delta)
		State.APPROACH:
			_approach(delta)
		State.ATTACK:
			_attack(delta)
		State.RETREAT:
			_retreat(delta)
	_animate(delta)

## Quanto tempo o jogador está dentro do mesmo raio (secretária, por exemplo).
func _track_player(delta: float) -> void:
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	if p2.distance_to(_ref_pos) > Config.INQ_STILL_RADIUS:
		_ref_pos = p2
		_still = 0.0
	else:
		_still += delta

# ---------------------------------------------------------------- estados
func _roam(delta: float) -> void:
	_move_t -= delta
	_scratch_t -= delta
	if _scratch_t <= 0.0:
		_scratch_t = randf_range(3.0, 6.0)
		Game.creature_sound.emit("inquilino_arrasto", grille().global_position)
	# Repara em quem fica parado
	if _still >= float(_cfg["still_time"]):
		var room := building.room_at(player.global_position)
		if room in SECTIONS:
			_begin_approach(room)
			return
	if _move_t <= 0.0:
		_move_t = float(_cfg["move"]) * randf_range(0.7, 1.3)
		var opts: Array = ADJ[section]
		section = opts[randi() % opts.size()]

func _begin_approach(room: String) -> void:
	target = room
	_warn_left = float(_cfg["warn"])
	_scratch_t = 0.0
	_set_state(State.APPROACH)

func _approach(delta: float) -> void:
	# Primeiro desloca-se até ao troço certo (em ~2 s por troço), depois arranha a grelha
	if section != target:
		_move_t -= delta
		if _move_t <= 0.0:
			_move_t = 1.8
			var i := SECTIONS.find(section)
			var j := SECTIONS.find(target)
			section = SECTIONS[i + signi(j - i)]
			Game.creature_sound.emit("inquilino_arrasto", grille().global_position)
		return
	if _warn_left == float(_cfg["warn"]):
		warning_started.emit(target)
		var in_room := building.room_at(player.global_position) == target
		if in_room:
			Game.toast.emit("Algo arranha dentro da conduta...")
	_warn_left -= delta
	_scratch_t -= delta
	if _scratch_t <= 0.0:
		_scratch_t = 0.6
		Game.creature_sound.emit("inquilino_arranhar", grille().global_position)
	if _warn_left <= 0.0:
		var g := grille()
		if g.closed:
			_bang_left = float(_cfg["bang"])
			_set_state(State.RETREAT)
			blocked.emit(target)
		else:
			_burst()

func _burst() -> void:
	burst.emit(target)
	Game.creature_sound.emit("inquilino_sair", grille().global_position)
	var g := grille()
	global_position = g.global_position + g.normal * 0.5 - Vector3(0, 1.8, 0)
	global_position.y = 0.0
	# Orienta-se para o jogador
	visible = true
	_lunge = 0.0
	_bang_left = 0.0
	_set_state(State.ATTACK)

func _attack(delta: float) -> void:
	var g := grille()
	if g.closed:
		# Fechou a grelha mesmo na hora: fica preso lá dentro, bate e desiste
		_bang_left = float(_cfg["bang"])
		visible = false
		_set_state(State.RETREAT)
		blocked.emit(target)
		return
	var p := player.global_position
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var dist := d.length()
	if not player.hidden or dist < 2.0:
		var dir := d / maxf(dist, 0.01)
		rotation.y = atan2(-dir.x, -dir.z)
		global_position += dir * 3.8 * delta
		_lunge = minf(_lunge + delta * 2.0, 1.0)
	if building.room_at(player.global_position) != target and dist > 6.0:
		# Já não tem alcance: volta para dentro da conduta
		visible = false
		_set_state(State.RETREAT)
		return
	if dist < 0.95:
		caught_player.emit()
		Game.end_night(false, NAME_PT, global_position)

func _retreat(delta: float) -> void:
	if state == State.RETREAT and _bang_left > 0.0:
		_bang_left -= delta
		_scratch_t -= delta
		if _scratch_t <= 0.0:
			_scratch_t = 0.5
			Game.creature_sound.emit("inquilino_bater", grille().global_position)
			if section in building.grilles:
				var g := grille()
				var tw := create_tween()
				tw.tween_property(g, "rotation:z", 0.03, 0.04)
				tw.tween_property(g, "rotation:z", 0.0, 0.05)
		return
	visible = false
	_still = 0.0
	_ref_pos = Vector2(999, 999)
	_inactive_left = float(_cfg["cool"])
	_set_state(State.INACTIVE)

# ---------------------------------------------------------------- modelo
func _build_model() -> void:
	var skin := Mats.get_mat("plaster", Color(0.3, 0.3, 0.27), 1.0)
	var dark := Mats.plain(Color(0.03, 0.03, 0.03))
	var eye := Mats.emissive(Color(1.0, 0.25, 0.15), 3.0)
	_model = Node3D.new()
	add_child(_model)
	var torso := Node3D.new()
	torso.position.y = 0.8
	_model.add_child(torso)
	_part(torso, Vector3(0, 0, 0), Vector3(0.5, 0.9, 0.3), skin)             # corpo encolhido
	_head = Node3D.new()
	_head.position = Vector3(0, 0.75, -0.15)
	torso.add_child(_head)
	_part(_head, Vector3.ZERO, Vector3(0.36, 0.3, 0.3), skin)
	_part(_head, Vector3(0, -0.08, -0.155), Vector3(0.2, 0.08, 0.01), dark)     # boca
	_part(_head, Vector3(-0.08, 0.05, -0.155), Vector3(0.05, 0.04, 0.01), eye)
	_part(_head, Vector3(0.08, 0.05, -0.155), Vector3(0.05, 0.04, 0.01), eye)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.3, 0.35, 0)
		torso.add_child(arm)
		_part(arm, Vector3(0, -0.55, 0), Vector3(0.08, 1.1, 0.08), skin)
		for f in 5:
			_part(arm, Vector3((f - 2) * 0.03, -1.15, 0), Vector3(0.012, 0.3, 0.012), skin)
		_arms.append(arm)
		_part(_model, Vector3(side * 0.18, 0.3, 0.1), Vector3(0.14, 0.6, 0.16), skin)  # pernas dobradas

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
	if not visible:
		return
	var t := Time.get_ticks_msec() * 0.001
	var reach := -1.5 + sin(t * 14.0) * 0.1
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, reach, delta * 10.0)
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, reach, delta * 10.0)
	_head.rotation.z = sin(t * 9.0) * 0.15
	_model.position.y = absf(sin(t * 9.0)) * 0.05

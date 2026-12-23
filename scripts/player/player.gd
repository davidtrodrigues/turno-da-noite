class_name Player
extends CharacterBody3D
## Jogador em primeira pessoa: movimento com aceleração, balanço, agachar, lanterna e interação.

signal prompt_changed(text: String)
signal flashlight_toggled(on: bool)
signal hold_changed(ratio: float)    # progresso de uma interação em que se mantém E
signal listen_changed(active: bool)  # a escutar numa grelha: vista tapada

const GRAVITY := 20.0
const EYE_STAND := 1.65
const EYE_CROUCH := 1.0
const REACH := 2.4

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var ray: RayCast3D
var body_shape: CollisionShape3D
var capsule: CapsuleShape3D

var yaw: float = 0.0
var pitch: float = 0.0
var input_locked: bool = false
var crouching: bool = false
var sprinting: bool = false
var _bob_t: float = 0.0
var _step_acc: float = 0.0
var _eye_h: float = EYE_STAND
var _target: Node = null
var _last_prompt: String = ""
var _hold_t: float = 0.0
var _hold_last: float = 0.0
var _hold_wait_release: bool = false
var listening: Interactable = null   # grelha em que o jogador está a escutar
var hidden: bool = false             # escondido (as criaturas não o veem)

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	# Cápsula do corpo
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	body_shape = CollisionShape3D.new()
	body_shape.shape = capsule
	body_shape.position.y = 0.9
	add_child(body_shape)
	# Cabeça, câmara, lanterna e raio de interação
	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.current = true
	head.add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.spot_range = 14.0
	flashlight.spot_angle = 32.0
	flashlight.spot_attenuation = 0.8
	flashlight.light_energy = 3.0
	flashlight.light_color = Color(1.0, 0.95, 0.8)
	flashlight.shadow_enabled = true
	flashlight.visible = false
	camera.add_child(flashlight)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 3          # mundo + interativos
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	ray.add_exception(self)
	camera.add_child(ray)
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## O olhar com o rato lê-se em _input (antes da interface), para nenhum Control no centro do ecrã o engolir.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not input_locked and listening == null:
		var s := Config.MOUSE_SENS * Game.mouse_sens
		yaw -= event.relative.x * s
		pitch = clampf(pitch - event.relative.y * s, -1.45, 1.45)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight") and not input_locked and not hidden:
		flashlight.visible = not flashlight.visible
		flashlight_toggled.emit(flashlight.visible)
	elif event.is_action_pressed("interact") and not input_locked and hidden:
		hidden = false
	elif event.is_action_pressed("interact") and not input_locked and Game.holding_cam == "":
		if _target is Interactable and (_target as Interactable).hold_time <= 0.0:
			(_target as Interactable).interact(self)

func _physics_process(delta: float) -> void:
	# Durante a noite, com o jogador a jogar, o rato tem de estar preso (volta a prendê-lo se algo o soltou)
	if Game.night_active and not input_locked and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	rotation.y = yaw
	head.rotation.x = pitch
	var iv := Vector2.ZERO
	if not input_locked and listening == null and not hidden:
		iv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	crouching = (Input.is_action_pressed("crouch") and not input_locked) or hidden
	sprinting = Input.is_action_pressed("sprint") and not crouching and iv.y < 0.1 and iv != Vector2.ZERO
	var speed := Config.WALK_SPEED
	if crouching:
		speed = Config.CROUCH_SPEED
	elif sprinting:
		speed = Config.RUN_SPEED
	var dir := (transform.basis * Vector3(iv.x, 0, iv.y)).normalized()
	var h := Vector3(velocity.x, 0, velocity.z)
	var rate := Config.ACCEL if dir != Vector3.ZERO else Config.DECEL
	h = h.move_toward(dir * speed, rate * delta)
	velocity.x = h.x
	velocity.z = h.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	_update_view(delta, h.length(), iv)
	_update_steps(delta, h.length())
	_update_target()
	_update_hold(delta)

## Interações de manter E: só avançam enquanto se olha para o alvo.
func _update_hold(delta: float) -> void:
	var it := _target as Interactable
	var holding := Input.is_action_pressed("interact") and not input_locked and Game.holding_cam == ""
	if not holding:
		_hold_wait_release = false
	# Interações contínuas (escutar): ativas enquanto se mantém E a olhar para o alvo
	if listening != null and (not holding or it != listening):
		var old := listening
		listening = null
		old.hold_ended.emit()
		listen_changed.emit(false)
	elif listening == null and holding and it != null and it.continuous:
		listening = it
		it.hold_started.emit()
		listen_changed.emit(true)
	if it != null and it.hold_time > 0.0 and holding and not _hold_wait_release:
		_hold_t += delta
		if _hold_t >= it.hold_time:
			_hold_t = 0.0
			_hold_wait_release = true
			it.interact(self)
	else:
		_hold_t = 0.0
	var ratio := 0.0 if it == null or it.hold_time <= 0.0 else clampf(_hold_t / it.hold_time, 0.0, 1.0)
	if not is_equal_approx(ratio, _hold_last):
		_hold_last = ratio
		hold_changed.emit(ratio)

## Altura dos olhos, balanço e inclinação lateral da câmara.
func _update_view(delta: float, hspeed: float, iv: Vector2) -> void:
	var target_eye := EYE_CROUCH if crouching else EYE_STAND
	_eye_h = lerpf(_eye_h, target_eye, delta * 10.0)
	capsule.height = lerpf(capsule.height, 1.1 if crouching else 1.8, delta * 10.0)
	body_shape.position.y = capsule.height * 0.5
	var moving := hspeed > 0.3 and is_on_floor()
	if moving:
		_bob_t += delta * hspeed * 2.4
	var amp := clampf(hspeed / Config.WALK_SPEED, 0.0, 1.8)
	head.position.y = _eye_h + (sin(_bob_t * 2.0) * 0.035 * amp if moving else 0.0)
	camera.position.x = lerpf(camera.position.x, cos(_bob_t) * 0.02 * amp if moving else 0.0, delta * 8.0)
	camera.rotation.z = lerpf(camera.rotation.z, -iv.x * 0.025, delta * 6.0)
	camera.fov = lerpf(camera.fov, 52.0 if listening != null else 75.0, delta * 6.0)

## Passos: emitem ruído global proporcional à forma de andar.
func _update_steps(delta: float, hspeed: float) -> void:
	if not is_on_floor() or hspeed < 0.3:
		return
	_step_acc += hspeed * delta
	if _step_acc >= Config.STEP_STRIDE:
		_step_acc = 0.0
		var loud := Config.NOISE_WALK
		if crouching:
			loud = Config.NOISE_CROUCH
		elif sprinting:
			loud = Config.NOISE_RUN
		Game.make_noise(global_position, loud)
		Sound.step(global_position, loud)

func _update_target() -> void:
	ray.force_raycast_update()
	var c := ray.get_collider() as Node
	var text := ""
	_target = null
	if hidden:
		text = "Sair do esconderijo"
	elif c is Interactable and (c as Interactable).enabled:
		_target = c
		text = (c as Interactable).get_prompt()
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)

## Esconde o jogador num ponto: agachado, lanterna apagada, sem andar até carregar E.
func hide_in(pos: Vector3, new_yaw: float) -> void:
	teleport(pos, new_yaw)
	hidden = true
	flashlight.visible = false
	flashlight_toggled.emit(false)

## Vira a câmara para um ponto do mundo ao longo de t segundos (cena de captura).
func look_at_point(point: Vector3, t: float) -> void:
	var d := point - camera.global_position
	var ty := atan2(-d.x, -d.z)
	var tp := atan2(d.y, Vector2(d.x, d.z).length())
	var y0 := yaw
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: yaw = lerp_angle(y0, ty, v), 0.0, 1.0, t)
	tw.tween_property(self, "pitch", clampf(tp, -1.2, 1.2), t)

func teleport(pos: Vector3, new_yaw: float, new_pitch: float = 0.0) -> void:
	global_position = pos
	yaw = new_yaw
	pitch = new_pitch
	velocity = Vector3.ZERO

class_name UpgradeVisuals
extends Node3D
## Faz aparecer no edifício o que o jogador compra: gerador, sensor nas grelhas, alarme nas janelas, lanterna.
## (As câmaras aparecem pelo CctvSystem.)

var building: Building
var player: Player
var inquilino: Inquilino
var visita: Visita

var _generator: Node3D
var _gen_leds: Array[MeshInstance3D] = []
var _sensors: Dictionary = {}       # divisão -> MeshInstance3D (LED)
var _alarms: Dictionary = {}        # divisão -> MeshInstance3D (luz)
var _alarm_t: float = 0.0

func _ready() -> void:
	name = "UpgradeVisuals"
	_build_generator()
	_build_sensors()
	_build_alarms()
	Game.upgrades_changed.connect(refresh)
	Game.night_started.connect(func(_n: int) -> void: refresh())
	refresh()

func refresh() -> void:
	_generator.visible = Game.upgrade_level("generator") > 0
	for i in _gen_leds.size():
		_gen_leds[i].visible = Game.upgrade_level("generator") > i
	for r: String in _sensors:
		(_sensors[r] as MeshInstance3D).visible = Game.has_upgrade("sensor")
	for r: String in _alarms:
		(_alarms[r] as Node3D).get_parent().visible = Game.has_upgrade("alarme")
	if player != null:
		var better := Game.has_upgrade("lanterna")
		player.flashlight.spot_range = 20.0 if better else 14.0
		player.flashlight.light_energy = 4.5 if better else 3.0
		player.flashlight.spot_angle = 48.0 if better else 40.0

func _build_generator() -> void:
	_generator = Node3D.new()
	_generator.name = "Gerador"
	add_child(_generator)
	_generator.position = Vector3(6.6, 0.0, -2.4)
	var metal := Mats.get_mat("metal", Color(0.28, 0.3, 0.33))
	var orange := Mats.plain(Color(0.75, 0.38, 0.1))
	building.box(_generator, Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.6), orange, true)
	building.box(_generator, Vector3(0, 0.85, 0), Vector3(0.9, 0.06, 0.6), metal, false)
	building.cyl(_generator, Vector3(-0.3, 1.05, 0), 0.05, 0.35, metal, false)
	building.label3d(_generator, Vector3(0, 0.55, -0.305), "GERADOR", 0.003, Color(0.1, 0.1, 0.1), PI)
	for i in 2:
		var led := building.box(_generator, Vector3(-0.15 + i * 0.3, 0.72, -0.31), Vector3(0.1, 0.06, 0.02), Mats.emissive(Color(0.3, 1.0, 0.3), 2.0), false)
		_gen_leds.append(led)

func _build_sensors() -> void:
	for room: String in building.grilles:
		var g: Grille = building.grilles[room]
		var led := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, 0.04)
		led.mesh = bm
		led.material_override = Mats.emissive(Color(0.15, 0.02, 0.02), 1.0)
		led.position = Vector3(0.45, 0.28, 0.03)
		g.add_child(led)
		_sensors[room] = led

func _build_alarms() -> void:
	for w: Dictionary in building.windows:
		var holder := Node3D.new()
		add_child(holder)
		var n: Vector3 = w["normal"]
		var p: Vector3 = w["pos"]
		holder.position = p + n * 0.14 + Vector3(0, (w["height"] as float) * 0.5 + 0.28, 0)
		var light := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 0.1, 0.1)
		light.mesh = bm
		light.material_override = Mats.emissive(Color(0.15, 0.02, 0.02), 1.0)
		holder.add_child(light)
		_alarms[w["room"]] = light

## Liga/desliga um LED mudando só o material que já tem.
func _led(mi: MeshInstance3D, on: bool, energy: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := Color(1.0, 0.12, 0.06) if on else Color(0.15, 0.02, 0.02)
	m.albedo_color = c
	m.emission = c
	m.emission_energy_multiplier = energy if on else 0.8

func _process(delta: float) -> void:
	# Sensor: LED acende quando o Inquilino está nesse troço
	if inquilino != null and Game.has_upgrade("sensor"):
		var blink := 1.0 if int(Time.get_ticks_msec() / 250) % 2 == 0 else 0.3
		for room: String in _sensors:
			_led(_sensors[room], inquilino.in_section(room), 3.5 * blink)
	# Alarme: luz pisca e avisa quando a Visita está à janela
	if visita != null and Game.has_upgrade("alarme"):
		var active := visita.state == Visita.State.WATCH and visita.visible
		var blink2 := 1.0 if int(Time.get_ticks_msec() / 200) % 2 == 0 else 0.2
		for room: String in _alarms:
			_led(_alarms[room], active and visita.target_room == room, 4.0 * blink2)
		if active:
			_alarm_t -= delta
			if _alarm_t <= 0.0:
				_alarm_t = 1.2
				Game.creature_sound.emit("alarme_janela", visita.global_position)
		else:
			_alarm_t = 0.0

extends Node
## Som do jogo: gera os WAV por código, toca sons 3D com atenuação e muda o reverb conforme a divisão.
## Escutar numa grelha abafa tudo e amplifica o que vem da conduta (o Inquilino).

const BUS_SFX := "SFX"
const BUS_DUCT := "Duct"

# Reverb por divisão: [tamanho da sala, mistura]
const REVERB := {
	"escritorio": [0.25, 0.10], "corredor": [0.75, 0.28], "rececao": [0.5, 0.18], "arquivo": [0.55, 0.22],
	"copa": [0.35, 0.14], "wc": [0.9, 0.4], "tecnica": [0.6, 0.25], "": [0.3, 0.1],
}
const ROOMS_WITH_WINDOW := ["escritorio", "rececao", "copa"]

var player: Player
var building: Building
var streams: Dictionary = {}
var master_volume: float = 0.8          # 0..1
var _hum: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter
var _room: String = "?"
var _listening: bool = false
var _creak_t: float = 20.0

func _ready() -> void:
	streams = SoundGen.build_all()
	_setup_buses()
	_hum = _loop("zumbido", -24.0)
	_rain = _loop("chuva", -26.0)
	Game.creature_sound.connect(_on_creature_sound)
	apply_master()

func _loop(id: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = streams[id]
	p.volume_db = db
	p.bus = BUS_SFX
	add_child(p)
	p.play()
	return p

func _setup_buses() -> void:
	for n: String in [BUS_SFX, BUS_DUCT]:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Master")
	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.3
	_reverb.wet = 0.1
	_reverb.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(BUS_SFX), _reverb)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(BUS_SFX), _lowpass)

func apply_master() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))

## Toca um som sem posição (interface, quadro, captura).
func play_ui(id: String, db: float = 0.0) -> void:
	if not streams.has(id):
		return
	var p := AudioStreamPlayer.new()
	p.stream = streams[id]
	p.volume_db = db
	p.bus = BUS_SFX
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

## Toca um som 3D numa posição do mundo. Através de paredes (outra divisão) fica abafado.
func play_at(id: String, pos: Vector3, db: float = 0.0, bus: String = BUS_SFX, pitch: float = 1.0) -> void:
	if not streams.has(id):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[id]
	p.bus = bus
	p.pitch_scale = pitch
	p.unit_size = 4.0
	p.max_distance = 40.0
	p.volume_db = db
	if player != null and building != null and building.room_at(pos) != building.room_at(player.global_position):
		p.attenuation_filter_cutoff_hz = 900.0
		p.volume_db -= 4.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.play()

## Passos do jogador (3 variações).
func step(pos: Vector3, loudness: float) -> void:
	var db := -22.0 if loudness < 0.2 else (-13.0 if loudness < 0.8 else -6.0)
	play_at("passo%d" % (randi() % 3), pos, db, BUS_SFX, randf_range(0.9, 1.1))

func set_listening(on: bool) -> void:
	_listening = on

func _on_creature_sound(kind: String, pos: Vector3) -> void:
	match kind:
		"arquivista_passo":
			play_at("passo_pesado", pos, -4.0)
		"arquivista_rosnar":
			play_at("arquivista_rosnar", pos, 0.0)
		"arquivista_bater":
			play_at("arquivista_bater", pos, -2.0)
		"visita_janela":
			play_at("visita_janela", pos, -2.0)
		"visita_bater":
			play_at("visita_bater", pos, 0.0)
		"visita_vidro":
			play_at("visita_vidro", pos, 2.0)
		"visita_forcar":
			play_at("visita_forcar", pos, 8.0)
			play_ui("visita_forcar", -10.0)       # ouve-se em todo o edifício
		"alarme_janela":
			play_ui("alarme_janela", -8.0)
		_:
			if kind.begins_with("inquilino_"):
				# Vem pela conduta: no barramento "Duct", que se amplifica ao escutar na grelha
				play_at(kind, pos, 2.0, BUS_DUCT)

func _process(delta: float) -> void:
	# Escutar: abafa o resto, amplifica a conduta
	var duct := AudioServer.get_bus_index(BUS_DUCT)
	var sfx := AudioServer.get_bus_index(BUS_SFX)
	var duct_db := lerpf(AudioServer.get_bus_volume_db(duct), 8.0 if _listening else -10.0, delta * 8.0)
	var sfx_db := lerpf(AudioServer.get_bus_volume_db(sfx), -16.0 if _listening else 0.0, delta * 8.0)
	AudioServer.set_bus_volume_db(duct, duct_db)
	AudioServer.set_bus_volume_db(sfx, sfx_db)
	_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, 500.0 if _listening else 20000.0, delta * 6.0)
	if player == null or building == null:
		return
	var room := building.room_at(player.global_position)
	if room != _room:
		_room = room
		var r: Array = REVERB.get(room, REVERB[""])
		_reverb.room_size = r[0]
		_reverb.wet = r[1]
	# Chuva mais alta perto das janelas
	var rain_target := -14.0 if room in ROOMS_WITH_WINDOW else -26.0
	_rain.volume_db = lerpf(_rain.volume_db, rain_target, delta * 2.0)
	# Rangidos de edifício velho, de vez em quando
	if Game.night_active:
		_creak_t -= delta
		if _creak_t <= 0.0:
			_creak_t = randf_range(18.0, 40.0)
			var pos := player.global_position + Vector3(randf_range(-8, 8), 1.5, randf_range(-6, 6))
			play_at("rangido", pos, -10.0)

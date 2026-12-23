class_name Police
extends Node3D
## Telefone na parede do escritório: chamar a polícia afasta a Visita enquanto ela está na rua.
## Custa bateria (Config.POLICE_COST) e só se pode voltar a chamar passado o tempo de espera.
## Não serve com a Visita já dentro de casa: aí só a lanterna a manda embora pela janela.

var building: Building
var visita: Visita
var phone: Interactable
var cooldown: float = 0.0
var calls: int = 0
var _led: MeshInstance3D

func _ready() -> void:
	name = "Policia"
	var x := -3.0 - Building.T * 0.5 - 0.03       # parede entre o escritório e o arquivo, lado do escritório
	var z := -5.8
	var dark := Mats.get_mat("metal", Color(0.08, 0.08, 0.1))
	building.box(self, Vector3(x, 1.4, z), Vector3(0.06, 0.34, 0.2), dark, false)
	building.box(self, Vector3(x - 0.05, 1.5, z - 0.12), Vector3(0.08, 0.06, 0.07), dark, false)     # auscultador
	building.box(self, Vector3(x - 0.05, 1.5, z + 0.12), Vector3(0.08, 0.06, 0.07), dark, false)
	building.box(self, Vector3(x - 0.05, 1.5, z), Vector3(0.05, 0.04, 0.3), dark, false)
	_led = building.box(self, Vector3(x - 0.035, 1.3, z), Vector3(0.01, 0.03, 0.03), Mats.emissive(Color(0.2, 1.0, 0.3), 2.0), false)
	var l := building.label3d(self, Vector3(x - 0.04, 1.68, z), "POLÍCIA", 0.0028, Color(0.5, 0.7, 1.0), -PI * 0.5)
	l.shaded = false
	phone = Interactable.make(Vector3(x - 0.25, 1.4, z), Vector3(0.5, 0.55, 0.6), "Chamar a polícia (-%d%% bateria)" % int(Config.POLICE_COST))
	phone.name = "TelefonePolicia"
	phone.hold_time = 0.8
	phone.interacted.connect(func(_p: Node) -> void: call_police())
	add_child(phone)
	Game.night_started.connect(func(_n: int) -> void:
		cooldown = 0.0
		calls = 0)

func _process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	var ready := cooldown <= 0.0 and not Power.is_tripped
	var m := _led.material_override as StandardMaterial3D
	var col := Color(0.2, 1.0, 0.3) if ready else Color(1.0, 0.2, 0.1)
	m.albedo_color = col
	m.emission = col
	phone.prompt = "Chamar a polícia (-%d%% bateria)" % int(Config.POLICE_COST) if cooldown <= 0.0 else "Polícia ocupada (%ds)" % int(ceil(cooldown))

func call_police() -> bool:
	if Power.is_tripped:
		Game.toast.emit("Sem energia: o telefone não funciona.")
		return false
	if cooldown > 0.0:
		Game.toast.emit("A polícia acabou de vir. Espera %d s." % int(ceil(cooldown)))
		return false
	if visita == null or not (visita.visible and not visita._inside and visita.state in [Visita.State.ROAM, Visita.State.APPROACH, Visita.State.WATCH]):
		Game.toast.emit("Não há ninguém lá fora.")
		return false
	if Power.battery < Config.POLICE_COST:
		Game.toast.emit("Bateria insuficiente para chamar a polícia.")
		return false
	Power.battery -= Config.POLICE_COST
	cooldown = Config.POLICE_COOLDOWN
	calls += 1
	Sound.play_ui("campainha", -2.0)
	Game.toast.emit("A polícia vai a caminho: a Visita foge! (-%d%% bateria)" % int(Config.POLICE_COST))
	return visita.scare()

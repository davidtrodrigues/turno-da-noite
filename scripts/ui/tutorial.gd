class_name Tutorial
extends CanvasLayer
## Dicas curtas da noite 1. Cada dica espera pela ação do jogador (não por tempo) e desaparece sozinha.

var player: Player
var desk: DeskWork
var cctv: CctvSystem
var building: Building

var _label: Label
var _step: int = 0
var _t: float = 0.0
var _start_pos: Vector3
var _door: Door
var active: bool = false

const STEPS := [
	"Anda com W A S D e olha com o rato.",
	"Vai à secretária (encosta à parede esquerda) e carrega E no tabuleiro de entrada.",
	"Carrega E no carimbo para carimbar o documento.",
	"Mantém E no documento para o assinar.",
	"Arquiva-o no tabuleiro com o nome do documento. Certo paga, errado desconta.",
	"Carrega E no monitor para mudar de câmara (ou prime 1-9 para saltar direto). Não percas o corredor de vista!",
	"Fecha a porta de ferro do escritório (E). Gasta energia, mas trava o Arquivista.",
	"Janelas: fecha uma no trinco (E) e só depois baixa o estore de metal. A janela fechada não gasta energia, o estore sim. Aberta areja (o calor sobe!) mas deixa a Visita entrar sem barulho.",
	"A bateria só carrega às escuras: no quadro da sala técnica mantém E para cortar a energia, e depois volta a ligá-la.",
	"As encomendas chegam à receção: verifica a etiqueta! Se estiver trocada, devolve-a pela ranhura da porta (pode ser uma bomba).",
	"As câmaras que compras vão para o inventário: Q pega numa, E coloca-a numa parede ou no teto, onde quiseres. E numa câmara colocada recolhe-a.",
	"O telefone na parede do escritório chama a polícia: afasta a Visita que ande na rua, mas gasta bateria. Se ela já entrou, só a lanterna a manda embora.",
	"Shift corre (faz barulho!), Ctrl agacha, F lanterna. Agora começa o turno a sério. Boa sorte.",
]

func _ready() -> void:
	layer = 8
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.position = Vector2(24, -70)
	_label.size = Vector2(700, 40)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 6)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	Game.night_started.connect(_on_night_started)

func _on_night_started(_n: int) -> void:
	active = Game.tutorial_active
	_step = 0
	_t = 0.0
	_start_pos = player.global_position
	_door = building.doors["escritorio"]
	_label.text = ""

func _done_step() -> bool:
	match _step:
		0: return player.global_position.distance_to(_start_pos) > 2.5 or _t > 25.0
		1: return desk.state != DeskWork.State.NONE
		2: return desk.state == DeskWork.State.STAMPED or desk.state == DeskWork.State.SIGNED
		3: return desk.state == DeskWork.State.SIGNED or Economy.docs_ok + Economy.docs_bad > 0
		4: return Economy.docs_ok + Economy.docs_bad > 0
		5: return cctv.index != 1 and cctv.index != 0
		6: return _door.closed or _t > 30.0
		7: return _any_window_closed() or _t > 25.0
		8: return Power.is_tripped or _t > 25.0
		9: return _t > 12.0
		10: return _t > 10.0
		11: return _t > 10.0
		12: return _t > 9.0
	return true

## O tutorial acaba: a partir daqui o relógio anda e os monstros entram em jogo.
func _finish() -> void:
	if not Game.tutorial_active:
		return
	Game.tutorial_active = false
	Game.tutorial_done = true
	Game.night_time = 0.0
	Power.battery = Config.BATTERY_MAX
	if Power.is_tripped:
		Power.restore()
	Game.heat = Config.HEAT_START
	Game.banner.emit("TUTORIAL TERMINADO\nO relógio começa agora. Os monstros entram em jogo.", 6.0)
	Sound.play_ui("campainha", -4.0)
	SaveGame.save()

func _any_window_closed() -> bool:
	for w: WindowPane in building.window_panes.values():
		if w.closed:
			return true
	return false

func _process(delta: float) -> void:
	if not active or not Game.night_active:
		_label.text = ""
		return
	_t += delta
	if _step >= STEPS.size():
		active = false
		_label.text = ""
		_finish()
		return
	# Os passos de documentos só aparecem depois de a pessoa se ter mexido um pouco
	_label.text = STEPS[_step]
	if _done_step():
		_step += 1
		_t = 0.0

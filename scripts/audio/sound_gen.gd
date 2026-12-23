class_name SoundGen
extends RefCounted
## Gera todos os sons do jogo por código (WAV de 16 bits, mono). Sem ficheiros externos.
## `export_all(pasta)` grava-os como .wav em audio/ para se poderem ouvir fora do jogo.

const SR := 22050
static var _rng := RandomNumberGenerator.new()

static func _buf(dur: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(dur * SR))
	return a

## Soma um seno com glissando de f0 a f1; decay = quão depressa se apaga; vib = vibrato.
static func _tone(a: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, vol: float, decay: float, vib: float = 0.0) -> void:
	var s0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	for i in n:
		if s0 + i >= a.size():
			break
		var t := float(i) / SR
		var f := lerpf(f0, f1, float(i) / n) * (1.0 + vib * sin(TAU * 6.0 * t))
		ph += TAU * f / SR
		a[s0 + i] += sin(ph) * vol * exp(-t * decay)

## Soma ruído filtrado (smooth baixo = grave; hp = passa-alto).
static func _noise(a: PackedFloat32Array, start: float, dur: float, smooth: float, vol: float, decay: float, hp: bool = false) -> void:
	var s0 := int(start * SR)
	var n := int(dur * SR)
	var y := 0.0
	for i in n:
		if s0 + i >= a.size():
			break
		var t := float(i) / SR
		var x := _rng.randf_range(-1.0, 1.0)
		y += (x - y) * smooth
		a[s0 + i] += (x - y if hp else y) * vol * exp(-t * decay)

static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

static func build_all() -> Dictionary:
	_rng.seed = 2026
	var s := {}
	var a: PackedFloat32Array
	# --- Passos
	for v in 3:
		a = _buf(0.15)
		_noise(a, 0.0, 0.15, 0.22 + v * 0.06, 1.7, 28.0)
		s["passo%d" % v] = _wav(a)
	a = _buf(0.28)
	_noise(a, 0.0, 0.25, 0.15, 2.0, 16.0)
	_tone(a, 0.0, 0.22, 60.0, 38.0, 0.9, 13.0)
	s["passo_pesado"] = _wav(a)
	# --- Secretária
	a = _buf(0.25)
	_tone(a, 0.0, 0.2, 95.0, 58.0, 1.0, 16.0)
	_noise(a, 0.0, 0.08, 0.5, 0.8, 40.0)
	s["carimbo"] = _wav(a)
	a = _buf(0.3)
	_noise(a, 0.0, 0.3, 0.7, 0.5, 12.0, true)
	s["papel"] = _wav(a)
	# --- Portas, estores, grelhas
	a = _buf(0.7)
	_tone(a, 0.0, 0.7, 150.0, 110.0, 0.25, 2.0, 0.03)
	_tone(a, 0.0, 0.7, 300.0, 220.0, 0.1, 2.0, 0.03)
	_noise(a, 0.0, 0.7, 0.05, 2.0, 2.0)
	s["porta_abrir"] = _wav(a)
	a = _buf(0.35)
	_tone(a, 0.0, 0.3, 80.0, 48.0, 1.0, 12.0)
	_noise(a, 0.0, 0.1, 0.4, 0.7, 30.0)
	s["porta_fechar"] = _wav(a)
	# Portas de ferro: ranger grave a abrir, pancada pesada com eco metálico a fechar
	a = _buf(1.0)
	_tone(a, 0.0, 0.8, 95.0, 70.0, 0.3, 2.5, 0.04)
	_tone(a, 0.05, 0.7, 210.0, 150.0, 0.14, 3.0, 0.05)
	_noise(a, 0.0, 0.8, 0.04, 1.2, 2.5)
	_tone(a, 0.7, 0.3, 640.0, 600.0, 0.3, 14.0)       # trinco a abrir
	_noise(a, 0.7, 0.04, 0.5, 0.6, 40.0, true)
	s["porta_ferro_abrir"] = _wav(a)
	a = _buf(1.1)
	_tone(a, 0.0, 0.35, 70.0, 38.0, 1.0, 9.0)
	_noise(a, 0.0, 0.12, 0.35, 0.9, 22.0)
	for f: float in [310.0, 520.0, 910.0, 1270.0]:
		_tone(a, 0.0, 1.0, f, f * 0.99, 0.16, 4.5)    # ressonância do ferro
	_tone(a, 0.45, 0.25, 700.0, 680.0, 0.3, 16.0)     # trinco a fechar
	s["porta_ferro_fechar"] = _wav(a)
	# Janela: trinco e deslize
	a = _buf(0.4)
	_noise(a, 0.0, 0.3, 0.08, 0.5, 6.0)
	_tone(a, 0.28, 0.1, 900.0, 800.0, 0.3, 30.0)
	s["janela_fechar"] = _wav(a)
	a = _buf(0.4)
	_tone(a, 0.0, 0.08, 800.0, 900.0, 0.3, 30.0)
	_noise(a, 0.08, 0.3, 0.08, 0.5, 6.0)
	s["janela_abrir"] = _wav(a)
	# Alguém a forçar a janela: pancadas secas, vidro a vibrar e a madeira a estalar
	a = _buf(0.9)
	for i in 3:
		_tone(a, i * 0.28, 0.2, 130.0, 60.0, 1.0, 12.0)
		_noise(a, i * 0.28, 0.06, 0.4, 0.9, 30.0)
		_tone(a, i * 0.28, 0.4, 2600.0, 2500.0, 0.1, 9.0)
		_noise(a, i * 0.28 + 0.05, 0.1, 0.9, 0.35, 18.0, true)
	s["visita_forcar"] = _wav(a)
	# Campainha da entrada e caixas
	a = _buf(1.2)
	_tone(a, 0.0, 1.0, 880.0, 880.0, 0.3, 3.0)
	_tone(a, 0.0, 1.0, 1320.0, 1320.0, 0.15, 3.0)
	_tone(a, 0.4, 0.8, 660.0, 660.0, 0.3, 3.0)
	s["campainha"] = _wav(a)
	a = _buf(0.4)
	_noise(a, 0.0, 0.35, 0.3, 0.6, 9.0, true)
	_tone(a, 0.0, 0.1, 120.0, 90.0, 0.5, 20.0)
	s["caixa"] = _wav(a)
	# Relógio da bomba: tique seco e agudo
	a = _buf(0.12)
	_tone(a, 0.0, 0.05, 2400.0, 2000.0, 0.45, 60.0)
	_noise(a, 0.0, 0.015, 0.4, 0.9, 120.0, true)
	s["tic"] = _wav(a)
	# Explosão
	a = _buf(2.0)
	_noise(a, 0.0, 1.6, 0.9, 0.6, 2.4)
	_tone(a, 0.0, 1.5, 70.0, 28.0, 1.0, 2.2, 0.05)
	_tone(a, 0.0, 0.5, 140.0, 50.0, 0.7, 5.0)
	s["explosao"] = _wav(a)
	a = _buf(1.0)
	_noise(a, 0.0, 0.9, 0.2, 0.5, 2.0)
	_tone(a, 0.0, 0.9, 300.0, 120.0, 0.15, 2.0, 0.08)
	_tone(a, 0.6, 0.3, 1400.0, 1400.0, 0.2, 8.0)
	s["cafe"] = _wav(a)
	a = _buf(0.55)
	for i in 8:
		_noise(a, i * 0.06, 0.03, 0.6, 0.6, 40.0, true)
	s["estore"] = _wav(a)
	a = _buf(0.5)
	for f: float in [420.0, 670.0, 1130.0]:
		_tone(a, 0.0, 0.45, f, f * 0.98, 0.3, 9.0)
	_noise(a, 0.0, 0.03, 0.7, 0.5, 40.0, true)
	s["grelha"] = _wav(a)
	# --- Monitor e quadro
	a = _buf(0.3)
	_noise(a, 0.0, 0.3, 0.9, 3.0, 5.0, true)
	s["estatica"] = _wav(a)
	a = _buf(0.8)
	_noise(a, 0.0, 0.15, 0.5, 0.9, 20.0)
	_tone(a, 0.0, 0.7, 400.0, 40.0, 0.6, 4.0)
	s["quadro_desarme"] = _wav(a)
	a = _buf(0.9)
	_tone(a, 0.0, 0.8, 60.0, 300.0, 0.5, 2.5)
	_noise(a, 0.5, 0.2, 0.4, 0.3, 8.0)
	s["quadro_liga"] = _wav(a)
	# --- Ambiente (laços)
	a = _buf(2.0)
	for h: Array in [[50.0, 0.25], [100.0, 0.15], [150.0, 0.07]]:
		_tone(a, 0.0, 2.0, h[0], h[0], h[1], 0.0)
	_noise(a, 0.0, 2.0, 0.02, 0.35, 0.0)
	s["zumbido"] = _wav(a, true)
	a = _buf(3.0)
	_noise(a, 0.0, 3.0, 0.35, 0.45, 0.0)
	_noise(a, 0.0, 3.0, 0.06, 0.6, 0.0)
	s["chuva"] = _wav(a, true)
	a = _buf(1.4)
	_tone(a, 0.0, 1.3, 200.0, 140.0, 0.2, 1.5, 0.02)
	_noise(a, 0.0, 1.3, 0.06, 0.6, 2.0)
	s["rangido"] = _wav(a)
	# --- O Arquivista
	a = _buf(1.1)
	_tone(a, 0.0, 1.1, 75.0, 50.0, 0.7, 1.5, 0.12)
	_noise(a, 0.0, 1.1, 0.05, 1.5, 0.8)
	s["arquivista_rosnar"] = _wav(a)
	a = _buf(0.3)
	_tone(a, 0.0, 0.25, 110.0, 70.0, 1.0, 14.0)
	_noise(a, 0.0, 0.05, 0.4, 0.7, 40.0)
	s["arquivista_bater"] = _wav(a)
	# --- A Visita
	a = _buf(1.6)
	_tone(a, 0.0, 1.6, 880.0, 880.0, 0.25, 1.5, 0.01)
	_tone(a, 0.1, 1.5, 1318.0, 1300.0, 0.15, 1.5, 0.015)
	_tone(a, 0.2, 1.4, 1760.0, 1760.0, 0.07, 1.5, 0.02)
	s["visita_janela"] = _wav(a)
	a = _buf(0.2)
	_tone(a, 0.0, 0.1, 2300.0, 2100.0, 0.6, 45.0)
	_noise(a, 0.0, 0.04, 0.6, 0.6, 60.0, true)
	s["visita_bater"] = _wav(a)
	a = _buf(1.0)
	_noise(a, 0.0, 0.5, 0.8, 1.0, 5.0, true)
	for i in 8:
		_tone(a, _rng.randf() * 0.3, 0.5, _rng.randf_range(2000.0, 6000.0), _rng.randf_range(2000.0, 6000.0), 0.15, 8.0)
	s["visita_vidro"] = _wav(a)
	# --- O Inquilino
	a = _buf(1.0)
	_noise(a, 0.0, 1.0, 0.12, 1.2, 0.5)
	_tone(a, 0.0, 1.0, 45.0, 40.0, 0.3, 1.0)
	s["inquilino_arrasto"] = _wav(a)
	a = _buf(0.6)
	for i in 5:
		_noise(a, i * 0.11, 0.08, 0.45, 0.8, 22.0, true)
	s["inquilino_arranhar"] = _wav(a)
	a = _buf(1.2)
	_tone(a, 0.0, 0.3, 70.0, 40.0, 1.0, 6.0)
	_noise(a, 0.0, 0.3, 0.2, 1.0, 8.0)
	_tone(a, 0.2, 1.0, 300.0, 120.0, 0.35, 2.0, 0.05)
	s["inquilino_sair"] = _wav(a)
	a = _buf(0.9)
	for i in 3:
		_tone(a, i * 0.3, 0.2, 90.0, 55.0, 0.9, 14.0)
		_noise(a, i * 0.3, 0.04, 0.5, 0.6, 40.0)
	s["inquilino_bater"] = _wav(a)
	# --- Alarmes, captura, interface
	a = _buf(0.5)
	_tone(a, 0.0, 0.12, 1200.0, 1200.0, 0.5, 5.0)
	_tone(a, 0.2, 0.12, 1200.0, 1200.0, 0.5, 5.0)
	s["alarme_janela"] = _wav(a)
	a = _buf(1.0)
	_noise(a, 0.0, 0.8, 0.5, 1.0, 4.0)
	_tone(a, 0.0, 0.9, 300.0, 60.0, 0.7, 3.0)
	_tone(a, 0.0, 0.9, 310.0, 70.0, 0.5, 3.0)
	s["captura"] = _wav(a)
	a = _buf(0.06)
	_tone(a, 0.0, 0.05, 1500.0, 900.0, 0.4, 60.0)
	s["clique"] = _wav(a)
	a = _buf(0.9)
	_tone(a, 0.0, 0.5, 520.0, 520.0, 0.3, 4.0)
	_tone(a, 0.15, 0.7, 780.0, 780.0, 0.3, 4.0)
	s["vitoria"] = _wav(a)
	return s

## Grava cada som como audio/<nome>.wav.
static func export_all(dir: String) -> int:
	DirAccess.make_dir_recursive_absolute(dir)
	var all := build_all()
	for n: String in all:
		(all[n] as AudioStreamWAV).save_to_wav("%s/%s.wav" % [dir, n])
	return all.size()

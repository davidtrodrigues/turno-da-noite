class_name SaveGame
extends RefCounted
## Gravação em user://save.json: noite a jogar, dinheiro, upgrades e opções.
## Os testes automáticos desligam-na (enabled = false) para não mexer no ficheiro do jogador.

static var path: String = "user://save.json"
static var enabled: bool = true

static func exists() -> bool:
	return enabled and FileAccess.file_exists(path)

## Grava o estado atual. `night` é a noite que o jogador vai jogar a seguir.
static func save(night: int = -1) -> void:
	if not enabled:
		return
	var data := {
		"version": 1,
		"night": Game.night if night < 0 else night,
		"money": Economy.money,
		"upgrades": Game.upgrades,
		"orders": Game.orders,
		"stock": Game.stock,
		"cams": _cams_to_json(),
		"tutorial_done": Game.tutorial_done,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

## Carrega para Game/Economy. Devolve true se havia gravação válida.
static func load_into_game() -> bool:
	if not exists():
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return false
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	Game.night = clampi(int(d.get("night", 1)), 1, Config.NIGHTS)
	Economy.money = maxi(0, int(d.get("money", 0)))
	var ups: Dictionary = {"cam_rececao": 1, "cam_corredor": 1}
	var saved: Variant = d.get("upgrades", {})
	if saved is Dictionary:
		for k: String in saved:
			ups[k] = int(saved[k])
	Game.upgrades = ups
	Game.orders = []
	var so: Variant = d.get("orders", [])
	if so is Array:
		for o: Variant in so:
			if Config.SHOP.has(str(o)):
				Game.orders.append(str(o))
	Game.stock = {}
	var ss: Variant = d.get("stock", {})
	if ss is Dictionary:
		for k: String in ss:
			if Config.SHOP.has(k):
				Game.stock[k] = int(ss[k])
	Game.cam_place = {}
	var sc: Variant = d.get("cams", {})
	if sc is Dictionary:
		for k: String in sc:
			var v: Variant = sc[k]
			if Config.SHOP.has(k) and v is Array and (v as Array).size() == 6:
				var a: Array = v
				Game.cam_place[k] = {"pos": Vector3(a[0], a[1], a[2]), "look": Vector3(a[3], a[4], a[5])}
	Game.tutorial_done = bool(d.get("tutorial_done", Game.night > 1))
	return true

static func _cams_to_json() -> Dictionary:
	var out := {}
	for k: String in Game.cam_place:
		var p: Vector3 = Game.cam_place[k]["pos"]
		var l: Vector3 = Game.cam_place[k]["look"]
		out[k] = [p.x, p.y, p.z, l.x, l.y, l.z]
	return out

## Opções (volume, sensibilidade, brilho) ficam num ficheiro à parte: "Novo jogo" não as apaga.
static var settings_path: String = "user://opcoes.json"

static func save_settings() -> void:
	if not enabled:
		return
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"volume": Sound.master_volume, "sens": Game.mouse_sens, "brilho": Game.brightness}))

static func load_settings() -> void:
	if not enabled or not FileAccess.file_exists(settings_path):
		return
	var f := FileAccess.open(settings_path, FileAccess.READ)
	var json := JSON.new()
	if f == null or json.parse(f.get_as_text()) != OK or not (json.data is Dictionary):
		return
	var d: Dictionary = json.data
	Sound.master_volume = clampf(float(d.get("volume", 0.8)), 0.0, 1.0)
	Game.mouse_sens = clampf(float(d.get("sens", 1.0)), 0.3, 2.5)
	Game.brightness = clampf(float(d.get("brilho", 1.0)), 0.6, 1.8)
	Sound.apply_master()

static func erase() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

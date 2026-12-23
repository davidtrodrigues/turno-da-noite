class_name NavGraph
extends RefCounted
## Grafo de pontos de passagem do edifício (as criaturas andam por aqui, sem NavMesh).
## Os nós de porta sabem a que porta pertencem, para as portas fechadas os travarem.

var astar := AStar2D.new()
var ids: Dictionary = {}        # nome -> id
var positions: Dictionary = {}  # id -> Vector2 (x, z)
var rooms: Dictionary = {}      # id -> divisão
var door_of: Dictionary = {}    # id -> id da porta

func _init() -> void:
	# Espinha do corredor
	_add("S0", Vector2(-9.5, 0.0), "corredor")
	_add("S1", Vector2(-7.0, -0.4), "corredor")     # à frente da porta do escritório
	_add("S2", Vector2(-6.0, 0.0), "corredor")
	_add("S3", Vector2(1.0, 0.0), "corredor")
	_add("S4", Vector2(2.0, 0.0), "corredor")
	_add("S5", Vector2(8.0, 0.0), "corredor")
	_add("S6", Vector2(10.0, 0.0), "corredor")
	# Portas
	_add("D_esc", Vector2(-7.0, -1.5), "corredor", "escritorio")
	_add("D_rec", Vector2(-6.0, 1.5), "corredor", "rececao")
	_add("D_arq", Vector2(1.0, -1.5), "corredor", "arquivo")
	_add("D_copa", Vector2(2.0, 1.5), "corredor", "copa")
	_add("D_tec", Vector2(8.0, -1.5), "corredor", "tecnica")
	_add("D_wc", Vector2(8.0, 1.5), "corredor", "wc")
	_add("D_at", Vector2(5.0, -5.0), "arquivo", "arquivo_tecnica")
	# Interiores
	_add("R_esc", Vector2(-7.0, -3.2), "escritorio")
	_add("R_rec", Vector2(-6.0, 3.0), "rececao")
	_add("R_rec2", Vector2(-4.0, 3.5), "rececao")
	_add("R_arq1", Vector2(1.0, -3.0), "arquivo")
	_add("R_arq2", Vector2(1.0, -5.0), "arquivo")
	_add("A_at", Vector2(3.5, -5.0), "arquivo")
	_add("T_at", Vector2(6.2, -5.0), "tecnica")
	_add("R_tec", Vector2(8.0, -3.2), "tecnica")
	_add("R_copa", Vector2(3.2, 3.0), "copa")
	_add("R_wc", Vector2(7.5, 3.5), "wc")
	for pair: Array in [
		["S0", "S1"], ["S1", "S2"], ["S2", "S3"], ["S3", "S4"], ["S4", "S5"], ["S5", "S6"],
		["S1", "D_esc"], ["D_esc", "R_esc"], ["S2", "D_rec"], ["D_rec", "R_rec"], ["R_rec", "R_rec2"],
		["S3", "D_arq"], ["D_arq", "R_arq1"], ["R_arq1", "R_arq2"], ["R_arq2", "A_at"], ["A_at", "D_at"],
		["D_at", "T_at"], ["T_at", "R_tec"], ["S4", "D_copa"], ["D_copa", "R_copa"],
		["S5", "D_tec"], ["D_tec", "R_tec"], ["S5", "D_wc"], ["D_wc", "R_wc"],
	]:
		astar.connect_points(ids[pair[0]], ids[pair[1]])

func _add(node_name: String, pos: Vector2, room: String, door: String = "") -> void:
	var id := ids.size()
	ids[node_name] = id
	positions[id] = pos
	rooms[id] = room
	astar.add_point(id, pos)
	if door != "":
		door_of[id] = door

func pos(id: int) -> Vector2:
	return positions[id]

func id_of(node_name: String) -> int:
	return ids[node_name]

## Nó mais próximo dentro da divisão dada (para não atravessar paredes). Sem divisão: o mais próximo de todos.
func nearest(p: Vector2, room: String) -> int:
	var best := -1
	var best_d := INF
	for id: int in positions:
		if room != "" and rooms[id] != room and not (room == "arquivo" and rooms[id] == "arquivo"):
			continue
		var d := (positions[id] as Vector2).distance_to(p)
		if d < best_d:
			best_d = d
			best = id
	if best == -1:
		return astar.get_closest_point(p)
	return best

## Caminho (lista de ids) entre dois pontos do mundo.
func path_ids(from: Vector2, from_room: String, to: Vector2, to_room: String) -> Array[int]:
	var a := nearest(from, from_room)
	var b := nearest(to, to_room)
	var out: Array[int] = []
	for i in astar.get_id_path(a, b):
		out.append(i)
	return out

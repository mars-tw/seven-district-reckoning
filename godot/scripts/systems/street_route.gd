class_name StreetRoute
extends RefCounted
## 走得到的路線：把房子、牆當成不能走的格子，箭頭指的是下一個轉彎，不是直直穿牆。

const CELL := 4.0
const AHEAD := 26.0
var _grid := AStarGrid2D.new()
var _reach := 400.0
var _ready := false
var _path := PackedVector2Array()
var _goal := Vector2.INF
var _from := Vector2.INF
var _clock := 0.0
var length := 0.0


func build(blocks: Array[AABB], radius: float) -> void:
	_reach = radius
	var cells := int(ceilf(radius / CELL))
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(-cells, -cells, cells * 2 + 1, cells * 2 + 1)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for block: AABB in blocks:
		# 很薄的地板和踩得過去的邊不算障礙。
		if block.size.y < 0.6 or block.position.y > 2.2: continue
		var low := Vector2i(ceili((block.position.x - 0.7) / CELL), ceili((block.position.z - 0.7) / CELL))
		var high := Vector2i(floori((block.end.x + 0.7) / CELL), floori((block.end.z + 0.7) / CELL))
		if high.x < low.x or high.y < low.y: continue
		var area := Rect2i(low, high - low + Vector2i.ONE).intersection(_grid.region)
		if area.has_area(): _grid.fill_solid_region(area, true)
	_ready = true
	_goal = Vector2.INF


## 回傳現在該往哪走；照路走還有多遠放在 length。
func next_point(from: Vector3, to: Vector3, delta: float) -> Vector3:
	var here := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	length = here.distance_to(goal)
	if not _ready or length < AHEAD * 0.6: return to
	_clock -= delta
	if _goal.distance_to(goal) > 3.0 or _clock <= 0.0 and _from.distance_to(here) > 3.0:
		_clock = 0.6
		_goal = goal
		_from = here
		var start := _open_cell(here)
		var finish := _open_cell(goal)
		_path = _grid.get_point_path(start, finish, true) if _grid.is_in_boundsv(start) and _grid.is_in_boundsv(finish) else PackedVector2Array()
	if _path.size() < 3: return to
	var nearest := 0
	var best := INF
	for index: int in _path.size():
		var gap := here.distance_squared_to(_path[index])
		if gap < best:
			best = gap
			nearest = index
	var total := here.distance_to(_path[nearest])
	var aim := goal
	var found := false
	for index: int in range(nearest, _path.size() - 1):
		total += _path[index].distance_to(_path[index + 1])
		if not found and total >= AHEAD:
			aim = _path[index + 1]
			found = true
	length = maxf(length, total + _path[-1].distance_to(goal))
	return Vector3(aim.x, to.y, aim.y)


## 站在房子邊緣時，格子可能算在房子裡；找旁邊最近的空格。
func _open_cell(point: Vector2) -> Vector2i:
	var cell := Vector2i(roundi(point.x / CELL), roundi(point.y / CELL))
	if not _grid.is_in_boundsv(cell) or not _grid.is_point_solid(cell): return cell
	for ring: int in range(1, 6):
		var best := cell
		var gap := INF
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring: continue
				var other := cell + Vector2i(x, y)
				if not _grid.is_in_boundsv(other) or _grid.is_point_solid(other): continue
				var distance := (Vector2(other) * CELL).distance_squared_to(point)
				if distance < gap:
					gap = distance
					best = other
		if gap < INF: return best
	return cell


## 地圖上要畫的路線。
func path() -> PackedVector2Array:
	return _path if length >= AHEAD * 0.6 else PackedVector2Array()

extends Node

## Liquid / surface system: a cell grid with priority reactions.
## Water + Electricity -> electrified puddle (2 s), Oil/Poison + Fire ->
## whole-puddle ignition, Fire + Water -> steam, Poison + Fire -> explosion.

signal explosion_at(pos: Vector2, radius: float)
signal steam_at(pos: Vector2)
signal cells_ignited(cells: Array)

const CELL := 32.0
const BURN_LIFE := 3.0
const ELECTRO_LIFE := 2.0
const BURN_DPS := 32.0
const ELECTRO_DPS := 48.0

enum Type { NONE, WATER, OIL, POISON, FIRE }

var cells := {}
var _tick_accum := 0.0

func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))

func cell_to_world(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)

func _cell(c: Vector2i) -> Dictionary:
	return cells.get(c, {"type": Type.NONE, "burning": false, "electrified_t": 0.0, "life": 0.0})

func pour(pos: Vector2, type: int, radius := 1) -> void:
	var origin := world_to_cell(pos)
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := origin + Vector2i(dx, dy)
			var prev := _cell(c)
			if prev["type"] == Type.FIRE and type == Type.WATER:
				cells[c] = {"type": Type.NONE, "burning": false, "electrified_t": 0.0, "life": 0.0}
				steam_at.emit(cell_to_world(c))
				continue
			cells[c] = {"type": type, "burning": false, "electrified_t": 0.0, "life": 0.0}
			if type == Type.WATER and prev["electrified_t"] > 0.0:
				cells[c]["electrified_t"] = ELECTRO_LIFE
	_react_with_neighbors(origin, type)

func ignite(pos: Vector2) -> void:
	var origin := world_to_cell(pos)
	var puddle := _flood_same_liquid(origin)
	if puddle.is_empty():
		return
	var t: int = _cell(origin)["type"]
	if t == Type.POISON:
		for c in puddle:
			cells.erase(c)
		explosion_at.emit(cell_to_world(origin), CELL * puddle.size() * 0.25)
		Sfx.play(self, 120.0, 0.25, 0.5)
		return
	var ignited: Array = []
	for c in puddle:
		var cell := _cell(c)
		if cell["type"] in [Type.OIL, Type.FIRE]:
			cell["burning"] = true
			cell["life"] = BURN_LIFE
			cells[c] = cell
			ignited.append(c)
	if not ignited.is_empty():
		cells_ignited.emit(ignited)
		Sfx.play(self, 400.0, 0.2, 0.35)

func electrify(pos: Vector2) -> void:
	var origin := world_to_cell(pos)
	var puddle := _flood_same_liquid(origin)
	for c in puddle:
		if _cell(c)["type"] == Type.WATER:
			var cell := _cell(c)
			cell["electrified_t"] = ELECTRO_LIFE
			cells[c] = cell

func splash_water(pos: Vector2, radius := 1) -> void:
	pour(pos, Type.WATER, radius)

func _flood_same_liquid(origin: Vector2i) -> Array:
	var start := _cell(origin)
	if start["type"] == Type.NONE:
		return []
	var visited: Array = []
	var queue: Array = [origin]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if visited.has(c):
			continue
		visited.append(c)
		for n in [c + Vector2i(1, 0), c + Vector2i(-1, 0), c + Vector2i(0, 1), c + Vector2i(0, -1)]:
			if not visited.has(n) and _cell(n)["type"] == start["type"]:
				queue.append(n)
	return visited

## Priority reactions when a new liquid touches neighbours.
func _react_with_neighbors(origin: Vector2i, type: int) -> void:
	for n in [origin + Vector2i(1, 0), origin + Vector2i(-1, 0), origin + Vector2i(0, 1), origin + Vector2i(0, -1)]:
		var nb := _cell(n)
		if type == Type.FIRE and nb["type"] in [Type.OIL, Type.POISON]:
			ignite(cell_to_world(n))
		elif type in [Type.OIL, Type.POISON] and nb["type"] == Type.FIRE and nb["burning"]:
			ignite(cell_to_world(origin))
		elif type == Type.WATER and nb["burning"]:
			cells[n] = {"type": Type.NONE, "burning": false, "electrified_t": 0.0, "life": 0.0}
			steam_at.emit(cell_to_world(n))

func _process(delta: float) -> void:
	_tick_accum += delta
	if _tick_accum < 0.25:
		return
	var step := _tick_accum
	_tick_accum = 0.0
	var to_erase: Array = []
	for c in cells:
		var cell := _cell(c)
		var world_pos := cell_to_world(c)
		if cell["burning"]:
			cell["life"] -= step
			_damage_enemies_at(world_pos, CELL * 0.7, BURN_DPS * step)
			if cell["life"] <= 0.0:
				cell["burning"] = false
		if cell["electrified_t"] > 0.0:
			cell["electrified_t"] -= step
			_damage_enemies_at(world_pos, CELL * 0.7, ELECTRO_DPS * step)
		if cell["type"] == Type.FIRE and not cell["burning"]:
			to_erase.append(c)
		elif cell["type"] != Type.NONE or cell["burning"] or cell["electrified_t"] > 0.0:
			cells[c] = cell
	for c in to_erase:
		cells.erase(c)

func _damage_enemies_at(pos: Vector2, radius: float, amount: float) -> void:
	if amount <= 0.0:
		return
	var shape := CircleShape2D.new()
	shape.radius = radius
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, pos)
	params.collision_mask = 4
	params.collide_with_bodies = true
	var hits := get_tree().get_world_2d().direct_space_state.intersect_shape(params, 16)
	for h in hits:
		var col = h.collider
		if col and col.is_in_group("enemies") and col.has_method("take_damage"):
			col.take_damage(amount)

func burning_at(pos: Vector2) -> bool:
	return _cell(world_to_cell(pos))["burning"]

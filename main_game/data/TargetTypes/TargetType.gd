@tool
extends Resource

class_name TargetType

enum TargetCategory { SELF, ENEMY, ALLY, EMPTY_HEX, ANY_HEX, UNIT }
enum AreaType { SINGLE, LINE, RING, RADIUS, CONE, ALL_IN_RANGE }

@export var allowed_targets: int = 32
@export var tiles: Array = []
@export var type: int = TargetCategory.SELF
@export var area_type: int = AreaType.SINGLE
@export var cell_range: int = 1
@export var size: int = 0
@export var movement: bool = false

func get_highlight_kind() -> StringName:
	if movement or type == TargetCategory.EMPTY_HEX:
		return &"move"
	if type == TargetCategory.ENEMY:
		return &"attack"
	return &"self"

func get_valid_cells(caster: Unit, board: HexField, range_override: int = -1) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if caster == null or board == null:
		return result
	var effective_range := range_override if range_override >= 0 else cell_range

	if movement or type == TargetCategory.EMPTY_HEX:
		return board.get_reachable_empty_cells(caster.board_pos, effective_range)

	match type:
		TargetCategory.SELF:
			result.append(caster.board_pos)
		TargetCategory.ENEMY:
			if area_type != AreaType.SINGLE:
				# AoE attacks can be aimed at any ground hex within range (not just occupied enemy hexes)
				result = board.get_cells_in_range(caster.board_pos, effective_range)
			else:
				for c in board.get_cells_in_range(caster.board_pos, effective_range):
					var u := board.get_unit_at(c)
					if u is Unit and u.is_player != caster.is_player:
						result.append(c)
		TargetCategory.ALLY:
			result.append(caster.board_pos)
			for c in board.get_cells_in_range(caster.board_pos, effective_range):
				var u := board.get_unit_at(c)
				if u is Unit and u.is_player:
					result.append(c)
		TargetCategory.UNIT:
			for c in board.get_cells_in_range(caster.board_pos, effective_range):
				if board.is_cell_occupied(c):
					result.append(c)
		TargetCategory.ANY_HEX:
			result = board.get_cells_in_range(caster.board_pos, effective_range)
	return result

func get_affected_cells(origin: Vector2i, target: Vector2i, board: HexField) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if board == null:
		return result
	match area_type:
		AreaType.SINGLE:
			if board.has_cell(target):
				result.append(target)
		AreaType.RADIUS:
			var rad: int = maxi(0, size)
			for c in board.cells.keys():
				if board.hex_distance(target, c) <= rad:
					result.append(c)
		AreaType.RING:
			var rad: int = maxi(1, size)
			for c in board.cells.keys():
				if board.hex_distance(origin, c) == rad:
					result.append(c)
		AreaType.LINE:
			var dist := board.hex_distance(origin, target)
			if dist <= 0:
				result.append(target)
			else:
				var max_len: int = maxi(dist, size)
				var step_vec := (board.axial_to_local(target) - board.axial_to_local(origin)) / float(dist)
				var seen: Dictionary = {}
				for i in range(1, max_len + 1):
					var p := board.axial_to_local(origin) + step_vec * float(i)
					var cell := board.local_to_axial(p)
					if board.has_cell(cell) and not seen.has(cell):
						seen[cell] = true
						result.append(cell)
		AreaType.CONE:
			if board.has_cell(target):
				result.append(target)
				for d in HexField.DIRS:
					var adj := target + d
					if board.has_cell(adj) and adj != origin and board.hex_distance(origin, adj) <= board.hex_distance(origin, target) + 1:
						if board.hex_distance(origin, adj) == board.hex_distance(origin, target):
							result.append(adj)
		AreaType.ALL_IN_RANGE:
			var max_r: int = maxi(1, size)
			for c in board.cells.keys():
				var d := board.hex_distance(origin, c)
				if d > 0 and d <= max_r:
					result.append(c)
	return result

static func make_self() -> TargetType:
	var t := TargetType.new()
	t.allowed_targets = 1
	t.type = TargetCategory.SELF
	t.cell_range = 0
	t.movement = false
	return t

static func make_enemy(r: int = 1, area: int = AreaType.SINGLE, area_size: int = 0) -> TargetType:
	var t := TargetType.new()
	t.allowed_targets = 2
	t.type = TargetCategory.ENEMY
	t.cell_range = r
	t.area_type = area
	t.size = area_size
	t.movement = false
	return t

static func make_move(steps: int = 3) -> TargetType:
	var t := TargetType.new()
	t.allowed_targets = 32
	t.type = TargetCategory.EMPTY_HEX
	t.cell_range = steps
	t.movement = true
	return t

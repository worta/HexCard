extends Node2D

class_name HexField

enum TileObject { NONE, EMBER_PIT, CRACKED_PILLAR, CURSED_MIRE, SOUL_URN, MIRROR_SHARD, BELL_OF_ASH, ABYSS_PIT, BOMB_KEG, GOLD_BAG }

signal cell_clicked(cell: Vector2i)
signal cell_hovered(cell: Vector2i)

@export var board_radius: int = 3
@export var hex_size: float = 58.0

var cells: Dictionary = {} # Vector2i -> bool
var occupants: Dictionary = {} # Vector2i -> Node (Unit)
var tile_objects: Dictionary = {} # Vector2i -> TileObject
var telegraphed_cells: Dictionary = {} # Vector2i -> int (pending damage)
var cracking_cells: Dictionary = {} # Vector2i -> bool (collapses next turn)
var highlighted_move: Dictionary = {}
var highlighted_attack: Dictionary = {}
var highlighted_self: Dictionary = {}
var highlighted_aoe: Dictionary = {}
var enemy_range_preview: Dictionary = {}
var active_turn_cells: Dictionary = {} # Vector2i -> bool
var _pings: Array[Dictionary] = [] # {cell, color, label, time_left}
var hovered_cell: Vector2i = Vector2i(999, 999)
var show_coords: bool = false
var theme_accent: Color = Color(0.88, 0.25, 0.6)
var _fx_time: float = 0.0
var _hazard_fx_root: Node2D = null
var _hazard_lights: Array[PointLight2D] = []

const SLAB_DEPTH: float = 7.0
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

func _ready():
	_hazard_fx_root = Node2D.new()
	_hazard_fx_root.z_index = 2
	add_child(_hazard_fx_root)
	generate_board(board_radius)
	set_process(true)

func add_ping(cell: Vector2i, col: Color, label: String = "") -> void:
	_pings.append({"cell": cell, "color": col, "label": label, "time_left": 2.6})
	queue_redraw()

func _process(delta: float) -> void:
	_fx_time += delta
	for i in range(_hazard_lights.size() - 1, -1, -1):
		var lt := _hazard_lights[i]
		if not is_instance_valid(lt):
			_hazard_lights.remove_at(i)
		else:
			lt.energy = 0.72 + sin(_fx_time * 8.5 + float(i) * 1.9) * 0.16
	var need_redraw := false
	if not _pings.is_empty():
		for i in range(_pings.size() - 1, -1, -1):
			_pings[i]["time_left"] = float(_pings[i]["time_left"]) - delta
			if float(_pings[i]["time_left"]) <= 0.0:
				_pings.remove_at(i)
		need_redraw = true
	if not telegraphed_cells.is_empty() or not highlighted_aoe.is_empty() or not cracking_cells.is_empty() or not active_turn_cells.is_empty() or _has_animated_tile_object():
		need_redraw = true
	if need_redraw:
		queue_redraw()

func _has_animated_tile_object() -> bool:
	for obj in tile_objects.values():
		var t := int(obj)
		if t == TileObject.ABYSS_PIT or t == TileObject.EMBER_PIT or t == TileObject.BOMB_KEG:
			return true
	return false

func sync_hazard_fx() -> void:
	if _hazard_fx_root == null or DisplayServer.get_name() == "headless":
		return
	for c in _hazard_fx_root.get_children():
		c.queue_free()
	_hazard_lights.clear()

	for cell_k in tile_objects.keys():
		if not (cell_k is Vector2i) or not has_cell(cell_k):
			continue
		var pos := axial_to_local(cell_k)
		var obj := int(tile_objects[cell_k])
		match obj:
			TileObject.EMBER_PIT:
				var fire := CPUParticles2D.new()
				fire.position = pos + Vector2(0, 2)
				fire.amount = 14
				fire.lifetime = 0.68
				fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
				fire.emission_sphere_radius = 12.0
				fire.direction = Vector2(0, -1)
				fire.spread = 24.0
				fire.gravity = Vector2(0, -32.0)
				fire.initial_velocity_min = 18.0
				fire.initial_velocity_max = 46.0
				fire.scale_amount_min = 2.5
				fire.scale_amount_max = 5.5
				var fg := Gradient.new()
				fg.offsets = PackedFloat32Array([0.0, 0.35, 0.78, 1.0])
				fg.colors = PackedColorArray([Color(1.0, 0.96, 0.55, 0.95), Color(1.0, 0.48, 0.12, 0.9), Color(0.85, 0.16, 0.06, 0.45), Color(0.2, 0.08, 0.06, 0.0)])
				fire.color_ramp = fg
				fire.emitting = true
				_hazard_fx_root.add_child(fire)

				var lt := PointLight2D.new()
				lt.texture = Unit.get_shared_radial_light_texture()
				lt.position = pos
				lt.color = Color(1.0, 0.52, 0.18)
				lt.energy = 0.75
				lt.texture_scale = 1.45
				_hazard_fx_root.add_child(lt)
				_hazard_lights.append(lt)
			TileObject.BOMB_KEG:
				var fuse := CPUParticles2D.new()
				fuse.position = pos + Vector2(6, -18)
				fuse.amount = 10
				fuse.lifetime = 0.32
				fuse.direction = Vector2(0.3, -1.0)
				fuse.spread = 55.0
				fuse.gravity = Vector2(0, 65.0)
				fuse.initial_velocity_min = 22.0
				fuse.initial_velocity_max = 55.0
				fuse.scale_amount_min = 1.8
				fuse.scale_amount_max = 3.6
				var sg := Gradient.new()
				sg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
				sg.colors = PackedColorArray([Color(1.0, 0.98, 0.80, 1.0), Color(1.0, 0.55, 0.14, 0.9), Color(0.8, 0.2, 0.05, 0.0)])
				fuse.color_ramp = sg
				fuse.emitting = true
				_hazard_fx_root.add_child(fuse)

				var klt := PointLight2D.new()
				klt.texture = Unit.get_shared_radial_light_texture()
				klt.position = pos + Vector2(6, -16)
				klt.color = Color(1.0, 0.62, 0.22)
				klt.energy = 0.55
				klt.texture_scale = 0.95
				_hazard_fx_root.add_child(klt)
				_hazard_lights.append(klt)
			TileObject.CURSED_MIRE:
				var bub := CPUParticles2D.new()
				bub.position = pos
				bub.amount = 8
				bub.lifetime = 0.95
				bub.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
				bub.emission_sphere_radius = 14.0
				bub.direction = Vector2(0, -1)
				bub.spread = 18.0
				bub.gravity = Vector2(0, -14.0)
				bub.initial_velocity_min = 8.0
				bub.initial_velocity_max = 22.0
				bub.scale_amount_min = 2.0
				bub.scale_amount_max = 4.5
				var bg := Gradient.new()
				bg.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
				bg.colors = PackedColorArray([Color(0.58, 0.42, 0.96, 0.75), Color(0.38, 0.85, 0.62, 0.55), Color(0.38, 0.85, 0.62, 0.0)])
				bub.color_ramp = bg
				bub.emitting = true
				_hazard_fx_root.add_child(bub)
			TileObject.ABYSS_PIT:
				var bh := CPUParticles2D.new()
				bh.position = pos
				bh.amount = 18
				bh.lifetime = 0.72
				bh.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
				bh.emission_ring_radius = hex_size * 0.68
				bh.emission_ring_inner_radius = hex_size * 0.42
				bh.gravity = Vector2.ZERO
				bh.radial_accel_min = -135.0
				bh.radial_accel_max = -90.0
				bh.tangential_accel_min = 55.0
				bh.tangential_accel_max = 90.0
				bh.scale_amount_min = 2.2
				bh.scale_amount_max = 4.6
				var bhg := Gradient.new()
				bhg.offsets = PackedFloat32Array([0.0, 0.45, 0.85, 1.0])
				bhg.colors = PackedColorArray([Color(0.75, 0.35, 1.0, 0.0), Color(0.78, 0.32, 1.0, 0.92), Color(1.0, 0.28, 0.55, 0.75), Color(0.05, 0.01, 0.08, 0.0)])
				bh.color_ramp = bhg
				bh.emitting = true
				_hazard_fx_root.add_child(bh)

				var blt := PointLight2D.new()
				blt.texture = Unit.get_shared_radial_light_texture()
				blt.position = pos
				blt.color = Color(0.68, 0.24, 0.96)
				blt.energy = 0.78
				blt.texture_scale = 1.5
				_hazard_fx_root.add_child(blt)
				_hazard_lights.append(blt)

	for tcell in telegraphed_cells.keys():
		if not (tcell is Vector2i) or not has_cell(tcell):
			continue
		var tp := axial_to_local(tcell)
		var warn := CPUParticles2D.new()
		warn.position = tp
		warn.amount = 10
		warn.lifetime = 0.7
		warn.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		warn.emission_sphere_radius = hex_size * 0.48
		warn.direction = Vector2(0, -1)
		warn.spread = 20.0
		warn.gravity = Vector2(0, -28.0)
		warn.initial_velocity_min = 14.0
		warn.initial_velocity_max = 34.0
		warn.scale_amount_min = 2.2
		warn.scale_amount_max = 4.4
		warn.color = Color(1.0, 0.25, 0.18, 0.85)
		warn.emitting = true
		_hazard_fx_root.add_child(warn)

	for ccell in cracking_cells.keys():
		if not (ccell is Vector2i) or not has_cell(ccell):
			continue
		var cp := axial_to_local(ccell)
		var dust := CPUParticles2D.new()
		dust.position = cp + Vector2(0, 6)
		dust.amount = 8
		dust.lifetime = 0.85
		dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		dust.emission_sphere_radius = hex_size * 0.45
		dust.direction = Vector2(0, 1)
		dust.spread = 35.0
		dust.gravity = Vector2(0, 75.0)
		dust.initial_velocity_min = 6.0
		dust.initial_velocity_max = 22.0
		dust.scale_amount_min = 2.0
		dust.scale_amount_max = 4.2
		dust.color = Color(0.95, 0.52, 0.20, 0.78)
		dust.emitting = true
		_hazard_fx_root.add_child(dust)

func _spawn_keg_explosion(local_pos: Vector2) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles2D.new()
	p.position = local_pos
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = 34
	p.lifetime = 0.55
	p.spread = 180.0
	p.gravity = Vector2(0, -30.0)
	p.initial_velocity_min = 55.0
	p.initial_velocity_max = 185.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 10.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.96, 0.65, 1.0), Color(1.0, 0.45, 0.12, 0.95), Color(0.65, 0.12, 0.06, 0.5), Color(0.12, 0.08, 0.08, 0.0)])
	p.color_ramp = g
	p.emitting = true
	p.z_index = 25
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.75)
	tw.tween_callback(p.queue_free)

func generate_board(radius: int) -> void:
	board_radius = radius
	cells.clear()
	tile_objects.clear()
	telegraphed_cells.clear()
	cracking_cells.clear()
	for q in range(-radius, radius + 1):
		var r1: int = max(-radius, -q - radius)
		var r2: int = min(radius, -q + radius)
		for r in range(r1, r2 + 1):
			cells[Vector2i(q, r)] = true
	sync_hazard_fx()
	queue_redraw()

func is_removal_connected(candidate: Vector2i) -> bool:
	if not has_cell(candidate) or cells.size() <= 1:
		return false
	var start := Vector2i(999, 999)
	for c in cells.keys():
		if c != candidate:
			start = c
			break
	if start.x == 999:
		return false
	var visited: Dictionary = {start: true}
	var q: Array[Vector2i] = [start]
	while q.size() > 0:
		var cur: Vector2i = q.pop_front()
		for d in DIRS:
			var n: Vector2i = cur + d
			if n != candidate and has_cell(n) and not visited.has(n):
				visited[n] = true
				q.append(n)
	return visited.size() == cells.size() - 1

func pick_next_cracking_cell(min_cells: int = 14) -> Vector2i:
	if cells.size() - cracking_cells.size() <= min_cells:
		return Vector2i(999, 999)
	var best_score := -999999
	var best_cands: Array[Vector2i] = []
	for c in cells.keys():
		if cracking_cells.has(c):
			continue
		if get_unit_at(c) != null:
			continue
		if not is_removal_connected(c):
			continue
		var dist := hex_distance(Vector2i.ZERO, c)
		var nb := get_neighbors(c).size()
		# Prefer outermost edge hexes (high dist, low neighbor count) and empty tiles
		var score := dist * 100 - nb * 15 + (10 if get_tile_object(c) == TileObject.NONE else 0)
		if score > best_score:
			best_score = score
			best_cands = [c]
		elif score == best_score:
			best_cands.append(c)
	if best_cands.is_empty():
		return Vector2i(999, 999)
	return best_cands[randi() % best_cands.size()]

func add_cracking_cell(cell: Vector2i) -> void:
	if cell.x == 999 or not has_cell(cell):
		return
	cracking_cells[cell] = true
	sync_hazard_fx()
	queue_redraw()

func collapse_cracking_cells(only_cells: Array = []) -> Array[Vector2i]:
	var targets: Array = only_cells if not only_cells.is_empty() else cracking_cells.keys().duplicate()
	var collapsed: Array[Vector2i] = []
	for raw_c in targets:
		if not (raw_c is Vector2i):
			continue
		var c: Vector2i = raw_c
		cracking_cells.erase(c)
		if not has_cell(c):
			continue
		if get_unit_at(c) != null:
			continue
		if not is_removal_connected(c):
			continue
		var local_p := axial_to_local(c)
		cells.erase(c)
		tile_objects.erase(c)
		telegraphed_cells.erase(c)
		_spawn_crumble_fx(local_p)
		collapsed.append(c)
	if not collapsed.is_empty() or not targets.is_empty():
		sync_hazard_fx()
		queue_redraw()
	return collapsed

func _spawn_crumble_fx(local_pos: Vector2) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles2D.new()
	p.position = local_pos
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 20
	p.lifetime = 0.65
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = hex_size * 0.45
	p.direction = Vector2(0, 1)
	p.spread = 80.0
	p.gravity = Vector2(0, 220.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 95.0
	p.scale_amount_min = 3.5
	p.scale_amount_max = 8.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0.95, 0.58, 0.24, 0.95), Color(0.32, 0.26, 0.30, 0.85), Color(0.10, 0.08, 0.12, 0.0)])
	p.color_ramp = g
	p.emitting = true
	p.z_index = 22
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.85)
	tw.tween_callback(p.queue_free)

func is_edge_cell(cell: Vector2i) -> bool:
	return hex_distance(Vector2i.ZERO, cell) >= board_radius

func is_blocking_object(cell: Vector2i) -> bool:
	return int(tile_objects.get(cell, TileObject.NONE)) == TileObject.CRACKED_PILLAR

func get_tile_object(cell: Vector2i) -> int:
	return int(tile_objects.get(cell, TileObject.NONE))

func apply_map_layout(layout: Dictionary, reserved_cells: Array[Vector2i], player_count: int = 1) -> void:
	tile_objects.clear()
	var removed: Array = layout.get("removed_cells", [])
	if player_count >= 3:
		if layout.has("removed_cells_mp34"):
			removed = layout.get("removed_cells_mp34", [])
		elif not removed.is_empty():
			# Auto-widen tight 1-2p carved arenas for 3-4 players by keeping inner ring (dist <= 2) intact
			var relaxed: Array = []
			for rc in removed:
				if rc is Vector2i and hex_distance(Vector2i.ZERO, rc) >= 3:
					relaxed.append(rc)
			removed = relaxed
	for rc in removed:
		if rc is Vector2i and not (rc in reserved_cells):
			cells.erase(rc)
	var objs: Dictionary = layout.get("objects", {})
	for cell_k in objs.keys():
		if cell_k is Vector2i and has_cell(cell_k) and not (cell_k in reserved_cells):
			tile_objects[cell_k] = int(objs[cell_k])
	sync_hazard_fx()
	queue_redraw()

func generate_hazards(count: int, reserved_cells: Array[Vector2i]) -> void:
	tile_objects.clear()
	var candidates: Array[Vector2i] = []
	for c in cells.keys():
		if c in reserved_cells:
			continue
		candidates.append(c)
	candidates.shuffle()
	var pool: Array[int] = [
		TileObject.EMBER_PIT,
		TileObject.CRACKED_PILLAR,
		TileObject.CURSED_MIRE,
		TileObject.SOUL_URN,
		TileObject.MIRROR_SHARD,
		TileObject.BELL_OF_ASH,
	]
	pool.shuffle()
	for i in range(mini(count, mini(candidates.size(), pool.size()))):
		tile_objects[candidates[i]] = pool[i]
	sync_hazard_fx()
	queue_redraw()

func set_telegraph(target_cells: Array[Vector2i], dmg: int) -> void:
	for c in target_cells:
		if has_cell(c):
			telegraphed_cells[c] = dmg
	sync_hazard_fx()
	queue_redraw()

func detonate_telegraphs() -> void:
	if telegraphed_cells.is_empty():
		return
	for c in telegraphed_cells.keys():
		var dmg: int = int(telegraphed_cells[c])
		var u := get_unit_at(c)
		if u != null and is_instance_valid(u) and u.has_method("take_damage"):
			u.take_damage(dmg)
	telegraphed_cells.clear()
	sync_hazard_fx()
	queue_redraw()

func has_cell(cell: Vector2i) -> bool:
	return cells.has(cell)

func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in DIRS:
		var n: Vector2i = cell + d
		if has_cell(n):
			res.append(n)
	return res

func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq := a.x - b.x
	var dr := a.y - b.y
	var ds := (-a.x - a.y) - (-b.x - b.y)
	return (abs(dq) + abs(dr) + abs(ds)) / 2

func axial_to_local(cell: Vector2i) -> Vector2:
	# Pointy-top axial coordinates
	var x := hex_size * sqrt(3.0) * (float(cell.x) + float(cell.y) * 0.5)
	var y := hex_size * 1.5 * float(cell.y)
	return Vector2(x, y)

func local_to_axial(pos: Vector2) -> Vector2i:
	var qf := (sqrt(3.0) / 3.0 * pos.x - 1.0 / 3.0 * pos.y) / hex_size
	var rf := (2.0 / 3.0 * pos.y) / hex_size
	return _axial_round(qf, rf)

func _axial_round(qf: float, rf: float) -> Vector2i:
	var sf := -qf - rf
	var q := roundi(qf)
	var r := roundi(rf)
	var s := roundi(sf)
	var q_diff := absf(float(q) - qf)
	var r_diff := absf(float(r) - rf)
	var s_diff := absf(float(s) - sf)
	if q_diff > r_diff and q_diff > s_diff:
		q = -r - s
	elif r_diff > s_diff:
		r = -q - s
	return Vector2i(q, r)

func map_to_global_center(cell: Vector2i) -> Vector2:
	return global_position + axial_to_local(cell)

func register_unit(unit: Node, cell: Vector2i) -> void:
	for k in occupants.keys():
		var existing = occupants[k]
		if not is_instance_valid(existing) or existing == unit:
			occupants.erase(k)
	if unit != null and unit.has_method("get_footprint_cells"):
		for fc in unit.get_footprint_cells(cell):
			if has_cell(fc):
				occupants[fc] = unit
	else:
		occupants[cell] = unit

func can_unit_occupy(unit: Node, anchor: Vector2i) -> bool:
	var fcells: Array = unit.get_footprint_cells(anchor) if (unit != null and unit.has_method("get_footprint_cells")) else [anchor]
	for fc in fcells:
		if not has_cell(fc):
			return false
		if is_blocking_object(fc):
			return false
		var occ = get_unit_at(fc)
		if occ != null and occ != unit:
			return false
	return true

func unregister_unit(unit: Node) -> void:
	for k in occupants.keys():
		var existing = occupants[k]
		if not is_instance_valid(existing) or existing == unit:
			occupants.erase(k)

func get_unit_at(cell: Vector2i) -> Node:
	if not occupants.has(cell):
		return null
	var u = occupants[cell]
	if not is_instance_valid(u):
		occupants.erase(cell)
		return null
	return u

func is_cell_occupied(cell: Vector2i) -> bool:
	return get_unit_at(cell) != null or is_blocking_object(cell)

func get_reachable_empty_cells(start: Vector2i, max_steps: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var visited: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	while queue.size() > 0:
		var curr: Vector2i = queue.pop_front()
		var dist: int = visited[curr]
		if dist >= max_steps:
			continue
		for d in DIRS:
			var n: Vector2i = curr + d
			if not has_cell(n):
				continue
			if is_cell_occupied(n):
				continue
			if not visited.has(n):
				visited[n] = dist + 1
				queue.append(n)
				result.append(n)
	return result

func get_cells_in_range(start: Vector2i, max_range: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in cells.keys():
		var d := hex_distance(start, cell)
		if d > 0 and d <= max_range:
			result.append(cell)
	return result

func clear_highlights() -> void:
	highlighted_move.clear()
	highlighted_attack.clear()
	highlighted_self.clear()
	highlighted_aoe.clear()
	queue_redraw()

func set_enemy_range_preview(cells_arr: Array[Vector2i]) -> void:
	enemy_range_preview.clear()
	for c in cells_arr:
		enemy_range_preview[c] = true
	queue_redraw()

func set_aoe_preview(aoe_cells: Array[Vector2i]) -> void:
	highlighted_aoe.clear()
	for c in aoe_cells:
		highlighted_aoe[c] = true
	queue_redraw()

func set_active_turn_cells(cells_arr: Array[Vector2i]) -> void:
	active_turn_cells.clear()
	for c in cells_arr:
		active_turn_cells[c] = true
	queue_redraw()

func set_highlights(moves: Array[Vector2i], attacks: Array[Vector2i], self_cells: Array[Vector2i]) -> void:
	highlighted_move.clear()
	highlighted_attack.clear()
	highlighted_self.clear()
	for c in moves:
		highlighted_move[c] = true
	for c in attacks:
		highlighted_attack[c] = true
	for c in self_cells:
		highlighted_self[c] = true
	queue_redraw()

func push_unit(unit: Node, from_cell: Vector2i, distance: int) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var target_pos: Vector2i = unit.board_pos
	var diff: Vector2i = target_pos - from_cell
	var best_dir := DIRS[0]
	var best_dot := -9999.0
	var dv := Vector2(axial_to_local(diff))
	if dv.length_squared() < 0.01:
		return
	for d in DIRS:
		var lv := axial_to_local(d)
		var dot := lv.normalized().dot(dv.normalized())
		if dot > best_dot:
			best_dot = dot
			best_dir = d
	var curr: Vector2i = unit.board_pos
	var moved_any := false
	var hit_hazard_or_wall := false
	for _i in range(distance):
		if not is_instance_valid(unit) or unit.hp <= 0:
			break
		var nxt := curr + best_dir
		if has_cell(nxt) and not is_cell_occupied(nxt):
			curr = nxt
			moved_any = true
			if int(tile_objects.get(curr, TileObject.NONE)) in [TileObject.EMBER_PIT, TileObject.CURSED_MIRE, TileObject.ABYSS_PIT, TileObject.BOMB_KEG]:
				hit_hazard_or_wall = true
			if unit.has_method("move_to_cell"):
				unit.move_to_cell(curr)
				_apply_hazard_on_entry(unit, curr)
		elif has_cell(nxt) and is_blocking_object(nxt):
			hit_hazard_or_wall = true
			# Shatter Cracked Pillar for heavy collision + rubble AoE!
			tile_objects.erase(nxt)
			if unit.has_method("take_damage"):
				unit.take_damage(6)
			for d2 in DIRS:
				var adj := get_unit_at(nxt + d2)
				if adj != null and is_instance_valid(adj) and adj != unit and adj.has_method("take_damage"):
					adj.take_damage(2)
			queue_redraw()
			break
		else:
			hit_hazard_or_wall = true
			if unit.has_method("take_damage"):
				unit.take_damage(3) # Wall/unit collision bonus!
			break
	if (moved_any or hit_hazard_or_wall) and is_instance_valid(unit) and unit.hp > 0:
		_apply_gravity_anchor_slam(unit, hit_hazard_or_wall)

func pull_unit(unit: Node, toward_cell: Vector2i, distance: int) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var curr: Vector2i = unit.board_pos
	var moved_any := false
	var hit_hazard := false
	for _i in range(distance):
		if not is_instance_valid(unit) or unit.hp <= 0:
			break
		var best_step := curr
		var best_d := hex_distance(curr, toward_cell)
		for d in DIRS:
			var n := curr + d
			if not has_cell(n) or is_cell_occupied(n) or is_blocking_object(n):
				continue
			var nd := hex_distance(n, toward_cell)
			if nd < best_d:
				best_d = nd
				best_step = n
		if best_step == curr:
			break
		curr = best_step
		moved_any = true
		if int(tile_objects.get(curr, TileObject.NONE)) in [TileObject.EMBER_PIT, TileObject.CURSED_MIRE, TileObject.ABYSS_PIT, TileObject.BOMB_KEG]:
			hit_hazard = true
		if unit.has_method("move_to_cell"):
			unit.move_to_cell(curr)
			_apply_hazard_on_entry(unit, curr)
	if moved_any and is_instance_valid(unit) and unit.hp > 0:
		_apply_gravity_anchor_slam(unit, hit_hazard)

var active_gravity_anchor_override: int = -1 # -1 = local GameStateNode, 0 = false, 1 = true

func _apply_gravity_anchor_slam(unit: Node, hit_hazard_or_wall: bool) -> void:
	if unit == null or not is_instance_valid(unit) or unit.get("is_player") == true:
		return
	var has_anchor := (active_gravity_anchor_override == 1) if active_gravity_anchor_override >= 0 else GameStateNode.has_relic(&"gravity_anchor")
	if not has_anchor:
		return
	var dmg := 8 if hit_hazard_or_wall else 4
	if unit.has_method("_spawn_floating_text"):
		unit._spawn_floating_text("ANCHOR -%d" % dmg, Color(0.68, 0.58, 0.96))
	if unit.has_method("take_damage"):
		unit.take_damage(dmg)

func swap_units(a: Node, b: Node) -> void:
	if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
		return
	var pos_a: Vector2i = a.board_pos
	var pos_b: Vector2i = b.board_pos
	occupants.erase(pos_a)
	occupants.erase(pos_b)
	a.move_to_cell(pos_b)
	b.move_to_cell(pos_a)
	_apply_hazard_on_entry(a, pos_b)
	_apply_hazard_on_entry(b, pos_a)

func _apply_hazard_on_entry(unit: Node, cell: Vector2i) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var obj := get_tile_object(cell)
	match obj:
		TileObject.EMBER_PIT:
			var cleats: bool = unit.get("is_player") == true and GameStateNode.has_relic(&"iron_cleats")
			if not cleats and unit.has_method("take_damage"):
				unit.take_damage(3)
			if not cleats and unit.has_method("add_burn") and unit.hp > 0:
				unit.add_burn(2)
		TileObject.SOUL_URN:
			tile_objects.erase(cell)
			if unit.has_method("heal"):
				unit.heal(5)
			sync_hazard_fx()
			queue_redraw()
		TileObject.BELL_OF_ASH:
			tile_objects.erase(cell)
			for c in cells.keys():
				if hex_distance(cell, c) > 0 and hex_distance(cell, c) <= 2:
					var u := get_unit_at(c)
					if u != null and is_instance_valid(u):
						push_unit(u, cell, 1)
			sync_hazard_fx()
			queue_redraw()
		TileObject.ABYSS_PIT:
			if unit.has_method("_spawn_floating_text"):
				unit._spawn_floating_text("ABYSS!", Color(0.76, 0.44, 1.0))
			unit.shield = 0
			unit.temp_hp = 0
			if unit.has_method("take_damage"):
				unit.take_damage(maxi(999, unit.hp + 1))
			queue_redraw()
		TileObject.BOMB_KEG:
			tile_objects.erase(cell)
			_spawn_keg_explosion(axial_to_local(cell))
			for c in cells.keys():
				if hex_distance(cell, c) <= 1:
					var u := get_unit_at(c)
					if u != null and is_instance_valid(u) and u.has_method("take_damage"):
						u.take_damage(14)
						if u.has_method("add_burn") and u.hp > 0:
							u.add_burn(2)
			sync_hazard_fx()
			queue_redraw()

func _event_to_axial(event: InputEventMouse) -> Vector2i:
	var world_pos: Vector2 = get_canvas_transform().affine_inverse() * event.position
	return local_to_axial(to_local(world_pos))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := _event_to_axial(event)
		if cell != hovered_cell:
			hovered_cell = cell
			if has_cell(cell):
				cell_hovered.emit(cell)
				EventBus.hex_hovered.emit(cell)
			else:
				cell_hovered.emit(Vector2i(999, 999))
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := _event_to_axial(event)
		if has_cell(cell):
			cell_clicked.emit(cell)
			EventBus.hex_clicked.emit(cell)

func _tile_tone_offset(cell: Vector2i) -> float:
	# Deterministic subtle luminance variation for carved slate slabs
	var h := int(abs((cell.x * 73856093) ^ (cell.y * 19349663))) % 9
	return (float(h) - 4.0) * 0.008

func _draw() -> void:
	var project_theme := ThemeDB.get_project_theme()
	var font: Font = project_theme.default_font if (project_theme != null and project_theme.default_font != null) else ThemeDB.fallback_font

	# Soft ambient shadow / stage glow behind the board (skip big circle on carved non-round maps so the silhouette stays crisp)
	var full_board_count := 1 + 3 * board_radius * (board_radius + 1)
	if cells.size() >= full_board_count:
		var stage_r := hex_size * (float(board_radius) * 1.95 + 1.0)
		draw_circle(Vector2(0, SLAB_DEPTH + 10.0), stage_r, Color(0.02, 0.01, 0.03, 0.50))
		draw_circle(Vector2(0, 0), stage_r * 0.88, Color(theme_accent.r, theme_accent.g, theme_accent.b, 0.055))
	else:
		# Per-tile soft drop shadow so carved crosses, bridges, and rings float over the abyss
		for c_sh in cells.keys():
			var sc := axial_to_local(c_sh)
			draw_circle(sc + Vector2(0, SLAB_DEPTH + 12.0), hex_size * 0.92, Color(0.02, 0.01, 0.03, 0.42))

	# Draw back-to-front by axial r so 2.5D slab lips overlap naturally
	var sorted_cells: Array = cells.keys()
	sorted_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)

	var brass_inlay := theme_accent.lerp(Color(0.62, 0.50, 0.30), 0.62)

	for cell in sorted_cells:
		var center := axial_to_local(cell)
		var outer_r := hex_size - 2.5
		var top_pts := _hex_polygon(center, outer_r)
		var lip_pts := _hex_polygon(center + Vector2(0, SLAB_DEPTH), outer_r)

		# 2.5D extruded dark basalt lip
		var lip_col := Color(0.05, 0.04, 0.06, 0.96)
		draw_colored_polygon(lip_pts, lip_col)

		# Carved slate top color with subtle per-tile jitter
		var tone := _tile_tone_offset(cell)
		var base_col := Color(0.13 + tone, 0.11 + tone * 0.85, 0.14 + tone * 1.1, 0.97)
		var border_col := brass_inlay
		var border_w := 1.8
		var inner_ring_col := Color(0, 0, 0, 0)
		var is_move := highlighted_move.has(cell)
		var is_attack := highlighted_attack.has(cell)
		var is_self := highlighted_self.has(cell)
		var obj := get_tile_object(cell)

		# Ground-integrate terrain hazards directly into the hex surface so they don't look like pickup items
		if obj == TileObject.EMBER_PIT:
			base_col = base_col.lerp(Color(0.34, 0.09, 0.04, 0.98), 0.75)
			border_col = Color(1.0, 0.48, 0.14, 0.95)
		elif obj == TileObject.CURSED_MIRE:
			base_col = base_col.lerp(Color(0.13, 0.09, 0.28, 0.98), 0.75)
			border_col = Color(0.56, 0.42, 0.92, 0.90)
		elif obj == TileObject.ABYSS_PIT:
			var ap := 0.5 + 0.5 * sin(_fx_time * 4.5)
			base_col = Color(0.02, 0.01, 0.03, 0.99)
			border_col = Color(0.76, 0.26 + ap * 0.14, 0.96, 0.98)
			border_w = 2.6

		if is_move:
			base_col = Color(0.11, 0.24, 0.33, 0.96)
			border_col = Color(0.45, 0.86, 1.0, 0.95)
			inner_ring_col = Color(0.50, 0.88, 1.0, 0.42)
			border_w = 2.6
		elif is_attack:
			base_col = Color(0.32, 0.10, 0.12, 0.96)
			border_col = Color(1.0, 0.36, 0.26, 0.98)
			inner_ring_col = Color(1.0, 0.42, 0.30, 0.55)
			border_w = 2.8
		elif is_self:
			base_col = Color(0.28, 0.22, 0.10, 0.96)
			border_col = Color(1.0, 0.84, 0.36, 0.98)
			inner_ring_col = Color(1.0, 0.86, 0.40, 0.50)
			border_w = 2.8

		if cell == hovered_cell:
			base_col = base_col.lightened(0.14)
			border_col = Color(1.0, 0.95, 0.78, 1.0)
			border_w = 3.2

		draw_colored_polygon(top_pts, base_col)

		# Subtle top bevel highlight along upper edges (index 3 -> 4 -> 5 -> 0)
		var bevel_col := Color(1.0, 0.94, 0.84, 0.12)
		var bevel_pts := PackedVector2Array([top_pts[3], top_pts[4], top_pts[5], top_pts[0]])
		draw_polyline(bevel_pts, bevel_col, 1.5, true)

		# Crisp inner geometric inlay hairline
		var inlay_pts := _hex_polygon(center, outer_r - 7.5)
		inlay_pts.append(inlay_pts[0])
		draw_polyline(inlay_pts, inner_ring_col if inner_ring_col.a > 0.0 else Color(brass_inlay.r, brass_inlay.g, brass_inlay.b, 0.22), 1.2 if inner_ring_col.a == 0.0 else 1.8, true)

		# Subtle attack crosshair ticks for colorblind-friendly targeting
		if is_attack:
			var tick := 9.0
			var c_col := Color(1.0, 0.52, 0.38, 0.75)
			draw_line(center + Vector2(-tick, -tick), center + Vector2(-tick + 5, -tick), c_col, 1.6)
			draw_line(center + Vector2(-tick, -tick), center + Vector2(-tick, -tick + 5), c_col, 1.6)
			draw_line(center + Vector2(tick, -tick), center + Vector2(tick - 5, -tick), c_col, 1.6)
			draw_line(center + Vector2(tick, -tick), center + Vector2(tick, -tick + 5), c_col, 1.6)
			draw_line(center + Vector2(-tick, tick), center + Vector2(-tick + 5, tick), c_col, 1.6)
			draw_line(center + Vector2(-tick, tick), center + Vector2(-tick, tick - 5), c_col, 1.6)
			draw_line(center + Vector2(tick, tick), center + Vector2(tick - 5, tick), c_col, 1.6)
			draw_line(center + Vector2(tick, tick), center + Vector2(tick, tick - 5), c_col, 1.6)

		# Outer brass/highlight border
		var closed := top_pts.duplicate()
		closed.append(top_pts[0])
		draw_polyline(closed, border_col, border_w, true)

		# Active-turn unit tile highlight (pulsing golden-white frame)
		if active_turn_cells.has(cell):
			var apulse := 0.5 + 0.5 * sin(_fx_time * 5.2)
			draw_colored_polygon(_hex_polygon(center, outer_r - 2.0), Color(1.0, 0.88, 0.30, 0.16 + apulse * 0.14))
			var a_closed := _hex_polygon(center, outer_r - 1.0)
			a_closed.append(a_closed[0])
			draw_polyline(a_closed, Color(1.0, 0.92, 0.42, 0.85 + apulse * 0.15), 3.4 + apulse * 1.0, true)
			var a_inner := _hex_polygon(center, outer_r - 6.0)
			a_inner.append(a_inner[0])
			draw_polyline(a_inner, Color(1.0, 0.96, 0.65, 0.55 + apulse * 0.25), 1.8, true)

		# Non-destructive hovered enemy range preview (works even during movement!)
		if enemy_range_preview.has(cell):
			draw_colored_polygon(_hex_polygon(center, outer_r - 3.5), Color(0.95, 0.22, 0.18, 0.22))
			var er_closed := _hex_polygon(center, outer_r - 4.0)
			er_closed.append(er_closed[0])
			draw_polyline(er_closed, Color(1.0, 0.38, 0.28, 0.88), 2.4, true)

		# Cracking hex telegraph (collapses into the void next turn!)
		if cracking_cells.has(cell):
			var cpulse := 0.5 + 0.5 * sin(_fx_time * 7.0)
			draw_colored_polygon(_hex_polygon(center, outer_r - 3.5), Color(0.85, 0.32, 0.10, 0.22 + cpulse * 0.18))
			var c_closed := _hex_polygon(center, outer_r - 3.5)
			c_closed.append(c_closed[0])
			draw_polyline(c_closed, Color(1.0, 0.62, 0.18, 0.72 + cpulse * 0.28), 2.4 + cpulse * 1.0, true)
			# Jagged glowing fracture lines radiating from hex center
			for k in range(3):
				var ang := deg_to_rad(float(k) * 120.0 + 18.0)
				var mid := center + Vector2(cos(ang + 0.18), sin(ang + 0.18)) * (outer_r * 0.42)
				var tip := center + Vector2(cos(ang - 0.08), sin(ang - 0.08)) * (outer_r * 0.82)
				draw_line(center, mid, Color(0.06, 0.03, 0.04, 0.92), 3.6)
				draw_line(mid, tip, Color(0.06, 0.03, 0.04, 0.92), 2.8)
				draw_line(center, mid, Color(1.0, 0.58, 0.16, 0.75 + cpulse * 0.25), 1.6)
				draw_line(mid, tip, Color(1.0, 0.42, 0.12, 0.65 + cpulse * 0.25), 1.3)

		# Telegraphed enemy danger zone overlay (pulsing crimson arcane border)
		if telegraphed_cells.has(cell):
			var tpulse := 0.5 + 0.5 * sin(_fx_time * 6.5)
			draw_colored_polygon(_hex_polygon(center, outer_r - 4.0), Color(0.95, 0.16, 0.14, 0.22 + tpulse * 0.16))
			var t_closed := _hex_polygon(center, outer_r - 4.0)
			t_closed.append(t_closed[0])
			draw_polyline(t_closed, Color(1.0, 0.28, 0.22, 0.65 + tpulse * 0.35), 2.6 + tpulse * 1.2, true)
			draw_arc(center, outer_r * (0.42 + tpulse * 0.08), _fx_time * 1.4, _fx_time * 1.4 + TAU * 0.72, 18, Color(1.0, 0.48, 0.34, 0.72), 1.8, true)

		# Live AoE blast-zone preview overlay when aiming an AoE card (pulsing outline)
		if highlighted_aoe.has(cell):
			var apulse := 0.5 + 0.5 * sin(_fx_time * 7.5)
			draw_colored_polygon(_hex_polygon(center, outer_r - 3.0), Color(1.0, 0.56, 0.12, 0.26 + apulse * 0.16))
			var aoe_closed := _hex_polygon(center, outer_r - 3.0)
			aoe_closed.append(aoe_closed[0])
			draw_polyline(aoe_closed, Color(1.0, 0.82, 0.26, 0.80 + apulse * 0.20), 2.6 + apulse * 1.0, true)

		# Multi-hex boss footprint underlay
		var occ_u = get_unit_at(cell)
		if occ_u != null and occ_u.has_method("is_large_boss") and occ_u.is_large_boss():
			draw_colored_polygon(_hex_polygon(center, outer_r - 3.5), Color(0.95, 0.24, 0.18, 0.18))
			var b_closed := top_pts.duplicate()
			b_closed.append(top_pts[0])
			draw_polyline(b_closed, Color(1.0, 0.45, 0.25, 0.72), 2.4, true)
			var warn_pts := _hex_polygon(center, outer_r - 9.0)
			warn_pts.append(warn_pts[0])
			draw_polyline(warn_pts, Color(1.0, 0.32, 0.22, 0.9), 2.2, true)

		# Procedural TileObject hazard / interactable surface & grounded props
		if obj != TileObject.NONE:
			_draw_tile_object(center, obj, outer_r)

		if show_coords and font != null:
			draw_string(font, center + Vector2(-16, 5), "%d,%d" % [cell.x, cell.y], HORIZONTAL_ALIGNMENT_CENTER, 32, 11, Color(0.8, 0.75, 0.7, 0.55))

	# Draw pulsing co-op hex pings
	for pg in _pings:
		var pc := axial_to_local(pg["cell"] as Vector2i)
		var t_left: float = float(pg["time_left"])
		var alpha := clampf(t_left / 0.8, 0.0, 1.0)
		var pulse := 1.0 - fmod(t_left * 1.4, 1.0)
		var r_ring := hex_size * (0.35 + pulse * 0.65)
		var pcol: Color = pg["color"]
		draw_arc(pc, r_ring, 0, TAU, 28, Color(pcol.r, pcol.g, pcol.b, alpha * 0.95), 3.6, true)
		draw_circle(pc, 7.0, Color(pcol.r, pcol.g, pcol.b, alpha * 0.85))
		var plbl: String = str(pg.get("label", ""))
		if font != null and plbl != "":
			draw_string_outline(font, pc + Vector2(-50, -hex_size * 0.45), plbl, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, 3, Color(0.05, 0.03, 0.06, alpha))
			draw_string(font, pc + Vector2(-50, -hex_size * 0.45), plbl, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, Color(pcol.r, pcol.g, pcol.b, alpha))

func _draw_tile_object(c: Vector2, obj: int, outer_r: float = 52.0) -> void:
	match obj:
		TileObject.EMBER_PIT:
			# Full-hex scorched magma bed + glowing lava cracks
			var inner_hex := _hex_polygon(c, outer_r - 7.0)
			draw_colored_polygon(inner_hex, Color(0.22, 0.05, 0.03, 0.88))
			var pulse := 0.5 + 0.5 * sin(_fx_time * 5.2)
			for k in range(5):
				var ang := float(k) * TAU / 5.0 + 0.3
				var mid := c + Vector2(cos(ang + 0.2), sin(ang + 0.2)) * (outer_r * 0.36)
				var tip := c + Vector2(cos(ang - 0.1), sin(ang - 0.1)) * (outer_r * 0.72)
				draw_line(c, mid, Color(1.0, 0.44, 0.10, 0.75 + pulse * 0.25), 3.0)
				draw_line(mid, tip, Color(1.0, 0.72, 0.20, 0.65 + pulse * 0.25), 1.8)
			draw_circle(c, 11.0, Color(1.0, 0.52, 0.12, 0.80 + pulse * 0.18))
		TileObject.CRACKED_PILLAR:
			# Grounded stone pedestal shadow + cracked monolith
			draw_circle(c + Vector2(0, 10), 18.0, Color(0.03, 0.02, 0.04, 0.68))
			draw_rect(Rect2(c + Vector2(-16, 4), Vector2(32, 10)), Color(0.16, 0.13, 0.17, 0.98))
			draw_rect(Rect2(c + Vector2(-13, -21), Vector2(26, 30)), Color(0.24, 0.20, 0.25, 0.98))
			draw_rect(Rect2(c + Vector2(-15, -24), Vector2(30, 7)), Color(0.36, 0.31, 0.36, 0.98))
			draw_line(c + Vector2(-4, -15), c + Vector2(5, 3), Color(0.95, 0.74, 0.32, 0.85), 1.8)
			draw_line(c + Vector2(5, 3), c + Vector2(-2, 9), Color(0.95, 0.74, 0.32, 0.80), 1.5)
		TileObject.CURSED_MIRE:
			# Full-hex sunken bog surface with slow ripples
			var mire_hex := _hex_polygon(c, outer_r - 6.5)
			draw_colored_polygon(mire_hex, Color(0.10, 0.07, 0.22, 0.86))
			var mp := fmod(_fx_time * 0.55, 1.0)
			draw_arc(c, outer_r * (0.28 + mp * 0.38), 0, TAU, 20, Color(0.56, 0.44, 0.92, (1.0 - mp) * 0.72), 1.8, true)
			draw_arc(c, outer_r * 0.42, 0.3, PI - 0.3, 12, Color(0.42, 0.84, 0.62, 0.58), 1.8, true)
			draw_arc(c, outer_r * 0.42, PI + 0.3, TAU - 0.3, 12, Color(0.42, 0.84, 0.62, 0.58), 1.8, true)
		TileObject.SOUL_URN:
			draw_circle(c + Vector2(0, 8), 14.0, Color(0.03, 0.02, 0.04, 0.65))
			draw_circle(c + Vector2(0, 2), 11.0, Color(0.88, 0.64, 0.20, 0.95))
			draw_rect(Rect2(c + Vector2(-5, -13), Vector2(10, 7)), Color(0.96, 0.80, 0.38, 0.95))
			draw_circle(c + Vector2(0, 2), 5.0, Color(1.0, 0.96, 0.75, 0.90))
			draw_line(c + Vector2(-3, 2), c + Vector2(3, 2), Color(0.45, 0.26, 0.05, 0.9), 1.6)
			draw_line(c + Vector2(0, -1), c + Vector2(0, 5), Color(0.45, 0.26, 0.05, 0.9), 1.6)
		TileObject.MIRROR_SHARD:
			draw_circle(c + Vector2(0, 12), 13.0, Color(0.03, 0.02, 0.04, 0.62))
			var pts := PackedVector2Array([c + Vector2(0, -17), c + Vector2(11, 0), c + Vector2(0, 17), c + Vector2(-11, 0)])
			draw_colored_polygon(pts, Color(0.22, 0.74, 0.62, 0.86))
			draw_line(c + Vector2(0, -13), c + Vector2(0, 13), Color(0.88, 1.0, 0.96, 0.86), 1.6)
			draw_line(c + Vector2(-6, -4), c + Vector2(6, 4), Color(0.88, 1.0, 0.96, 0.68), 1.4)
		TileObject.BELL_OF_ASH:
			draw_circle(c + Vector2(0, 10), 15.0, Color(0.03, 0.02, 0.04, 0.65))
			var bell := PackedVector2Array([c + Vector2(-7, -11), c + Vector2(7, -11), c + Vector2(13, 10), c + Vector2(-13, 10)])
			draw_colored_polygon(bell, Color(0.76, 0.56, 0.24, 0.95))
			draw_circle(c + Vector2(0, 12), 4.0, Color(0.95, 0.80, 0.40))
			draw_line(c + Vector2(-9, 10), c + Vector2(9, 10), Color(1.0, 0.90, 0.62, 0.85), 1.6)
		TileObject.ABYSS_PIT:
			# Dramatic full-hex Black Hole / Event Horizon (unmistakably lethal!)
			var abyss_r := outer_r - 6.0
			var bh_pulse := 0.5 + 0.5 * sin(_fx_time * 5.0)
			draw_colored_polygon(_hex_polygon(c, abyss_r), Color(0.01, 0.0, 0.02, 0.99))
			draw_arc(c, abyss_r * 0.92, 0, TAU, 28, Color(0.76, 0.24, 0.96, 0.72 + bh_pulse * 0.28), 3.0, true)
			draw_arc(c, abyss_r * 0.72, 0, TAU, 24, Color(1.0, 0.28, 0.55, 0.55 + bh_pulse * 0.30), 2.0, true)
			# 4 rotating inward-spiraling accretion arms
			for arm in range(4):
				var base_a := _fx_time * 2.8 + TAU * float(arm) / 4.0
				var spiral := PackedVector2Array()
				for s in range(8):
					var f := float(s) / 7.0
					var r := lerpf(4.0, abyss_r * 0.88, f)
					var a := base_a + f * 2.4
					spiral.append(c + Vector2(cos(a), sin(a)) * r)
				draw_polyline(spiral, Color(0.72, 0.32, 0.98, 0.82), 2.2, true)
			# Singularity core + bright photon ring
			draw_circle(c, abyss_r * 0.36, Color(0.0, 0.0, 0.0, 1.0))
			draw_arc(c, abyss_r * 0.36, 0, TAU, 20, Color(0.96, 0.65, 1.0, 0.85 + bh_pulse * 0.15), 1.8, true)
		TileObject.BOMB_KEG:
			draw_circle(c + Vector2(0, 10), 15.0, Color(0.03, 0.02, 0.04, 0.68))
			draw_circle(c + Vector2(0, 2), 13.0, Color(0.68, 0.14, 0.12, 0.98))
			draw_arc(c + Vector2(0, 2), 13.0, 0, TAU, 16, Color(0.20, 0.16, 0.18, 0.95), 2.0, true)
			draw_line(c + Vector2(-11, -2), c + Vector2(11, -2), Color(0.24, 0.20, 0.22), 2.0)
			draw_line(c + Vector2(-11, 6), c + Vector2(11, 6), Color(0.24, 0.20, 0.22), 2.0)
			draw_line(c + Vector2(0, -11), c + Vector2(5, -17), Color(0.95, 0.82, 0.50), 2.0)
			draw_circle(c + Vector2(6, -18), 3.2, Color(1.0, 0.58, 0.16))
		TileObject.GOLD_BAG:
			var gp := 0.5 + 0.5 * sin(_fx_time * 4.2)
			draw_colored_polygon(_hex_polygon(c, outer_r - 7.0), Color(0.28, 0.20, 0.04, 0.42 + gp * 0.22))
			draw_arc(c, outer_r * 0.68, 0, TAU, 24, Color(1.0, 0.86, 0.28, 0.62 + gp * 0.32), 2.6, true)
			draw_circle(c + Vector2(0, 12), 16.0, Color(0.03, 0.02, 0.04, 0.65))
			# Golden leather treasure sack
			draw_circle(c + Vector2(0, 4), 14.0, Color(0.76, 0.52, 0.16, 0.98))
			draw_arc(c + Vector2(0, 4), 14.0, 0, TAU, 18, Color(1.0, 0.86, 0.36, 0.95), 2.0, true)
			var neck := PackedVector2Array([c + Vector2(-7, -14), c + Vector2(7, -14), c + Vector2(4, -7), c + Vector2(-4, -7)])
			draw_colored_polygon(neck, Color(0.84, 0.60, 0.20, 0.98))
			draw_line(c + Vector2(-6, -7), c + Vector2(6, -7), Color(0.92, 0.24, 0.20, 0.98), 2.8)
			# Gleaming gold coins in front of the bag
			draw_circle(c + Vector2(-10, 12), 4.5, Color(1.0, 0.86, 0.24, 0.98))
			draw_circle(c + Vector2(10, 11), 4.5, Color(1.0, 0.86, 0.24, 0.98))
			draw_circle(c + Vector2(4, 14), 4.0, Color(1.0, 0.94, 0.52, 0.98))

func _hex_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var angle := deg_to_rad(60.0 * i - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts
